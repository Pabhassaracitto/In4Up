import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import '../features/vocab_image/vocab_image_picker.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import 'package:provider/provider.dart';

import '../models/vocab_context.dart';
import '../models/vocabulary_type.dart';
import '../models/word_entry.dart';
import '../providers/vocabulary_bridge.dart';
import '../providers/vocabulary_provider.dart';
import '../services/vocabulary/vocab_context_link.dart';
import 'vocab_related_word_picker.dart';
import '../services/vocab_batch/vocab_batch_extractor.dart';
import '../services/vocab_batch/vocab_batch_models.dart';
import 'difficulty_level_chips.dart';
import 'vocab_batch_candidate_editor.dart';
import 'vocab_quick_save_sheet.dart';
import 'vocab_entry_meta.dart';
import 'vocabulary_type_selector.dart';

/// ═══════════════════════════════════════════════════════════════
/// SELECTION SAVE SHEET — lưu đoạn chọn vào WordList
/// (READ-630-01 + READ-630-04)
///
/// Dùng chung cho tab Đọc: PDF (bôi chọn nhiều dòng ở mode không
/// màu) + Web (đoạn chọn).
///
///  * Chế độ 1 — "Lưu nguyên cụm/câu": cả đoạn chọn thành 1 entry
///    (từ/cụm/câu tự phân loại), kèm chọn/tạo CHỦ ĐỀ + NGÔN NGỮ.
///  * Chế độ 2 — "Lưu thông minh (hàng loạt)": trích nhiều
///    từ/cụm/câu từ đoạn (extractor dùng chung), tick chọn từng
///    mục, làm giàu local (nghĩa + IPA), 1 lần áp topic + language
///    cho TẤT CẢ → nhập cùng lúc.
///
/// Entry đã tồn tại: chỉ BỔ SUNG ngữ cảnh + tag topic/language —
/// không ghi đè nghĩa/IPA có sẵn, không mất dữ liệu.
/// ═══════════════════════════════════════════════════════════════
class SelectionSaveSheet {
  static Future<void> show(
    BuildContext context, {
    required String text,
    required String sourceLabel,
    String? sourceDetail,
    VocabContext Function(String sampleText)? contextBuilder,
    bool batchMode = false,
    bool Function()? canCommit,
    ValueChanged<int>? onSaved,
  }) {
    return showAppGlassModalSheet<void>(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: SelectionSaveSheetView(
          text: text,
          sourceLabel: sourceLabel,
          sourceDetail: sourceDetail,
          contextBuilder: contextBuilder,
          batchMode: batchMode,
          canCommit: canCommit,
          onSaved: onSaved,
        ),
      ),
    );
  }
}

class SelectionSaveSheetView extends StatefulWidget {
  final String text;
  final String sourceLabel;
  final String? sourceDetail;
  final VocabContext Function(String sampleText)? contextBuilder;
  final bool batchMode;
  final bool Function()? canCommit;
  final ValueChanged<int>? onSaved;

  const SelectionSaveSheetView({
    super.key,
    required this.text,
    required this.sourceLabel,
    this.sourceDetail,
    this.contextBuilder,
    this.batchMode = false,
    this.canCommit,
    this.onSaved,
  });

  @override
  State<SelectionSaveSheetView> createState() => _SelectionSaveSheetViewState();
}

class _SelectionSaveSheetViewState extends State<SelectionSaveSheetView> {
  bool _batchMode = false;
  bool _didCommit = false;

  /// Đang chờ ghi Hive thật (`flushPendingWordSaves`) — chống double-tap
  /// ghi hai lần trong khoảng chờ bất đồng bộ (VOCAB-SAVE-AUDIT-001 +
  /// phản hồi HUB 251e: snackbar thành công chỉ hiện sau khi ghi bền).
  bool _saving = false;
  bool get _canCommit => !_didCommit && (widget.canCommit?.call() ?? true);

  // VOCAB-SAVE-AUDIT-001 (THƯ-29): các handler tách bạch `_didCommit`
  // (đã lưu rồi — im lặng khi bấm thừa) khỏi phiên nguồn hết hạn
  // (`!_canCommit` khi chưa commit: vd PDF đổi trang/tài liệu khi sheet
  // đang mở) để trường hợp sau báo lỗi rõ ràng thay vì rơi vào
  // `if (!_canCommit) return;` im lặng như "bấm lưu không thấy phản ứng".

  /// Phản hồi thất bại dùng chuỗi đã có trong catalog dịch
  /// ('Chưa lưu được vào WordList') — sheet giữ nguyên để thử lại.
  void _showSaveFailed() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText('Chưa lưu được vào WordList')),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Chủ đề đang gõ trong ô "Tạo chủ đề mới…" mà chưa Enter vẫn được tính
  /// khi bấm Lưu (trước đây chỉ onSubmitted mới chọn — gõ xong bấm Lưu là
  /// mất chủ đề im lặng). Trả về chủ đề hiệu lực và ghi vào [_selectedTopic].
  String? _adoptTypedTopic() {
    final typed = _newTopicCtrl.text.trim();
    if (typed.isNotEmpty) _selectedTopic = typed;
    return _selectedTopic;
  }
  bool _isEnriching = false;
  double _enrichProgress = 0;
  List<WebExtractionCandidate> _candidates = const [];
  String? _selectedTopic;
  String? _imageUrl;
  String _selectedLanguage = 'en';
  late VocabularyType _selectedType;
  bool _typeChanged = false;
  final TextEditingController _newTopicCtrl = TextEditingController();
  final TextEditingController _newLangCtrl = TextEditingController();
  bool _showNewLangInput = false;
  String? _langError;

  /// VOCAB-CONTEXT-LINK-001: gợi ý từ trong câu. Không chọn sẵn.
  List<VocabRelatedSpan> _relatedSpans = const [];
  final Set<String> _selectedRelated = <String>{};
  bool _relatedTruncated = false;

  @override
  void dispose() {
    _newTopicCtrl.dispose();
    _newLangCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final existing = VocabularyBridge.resolveSurfaceForm(widget.text);
    _selectedType = existing?.vocabType ??
        suggestVocabularyType(widget.text).type;
    _refreshRelatedSpans();
    // Chế độ lưu hàng loạt: mở ngay chế độ thông minh và chọn toàn bộ mục
    // mà không cần bấm nút thứ hai.
    if (widget.batchMode) {
      _enterBatchMode(selectAll: true);
    }
  }

  void _submitCustomLanguage() {
    final raw = _newLangCtrl.text;
    final err = validateCustomLanguageCode(raw);
    if (err != null) {
      setState(() => _langError = context.uiText(err));
      return;
    }
    final normalized = normalizeCustomLanguageCode(raw)!;
    final provider = context.read<VocabularyProvider>();
    unawaited(provider.addCustomLanguage(normalized, select: false));
    setState(() {
      _selectedLanguage = normalized;
      _langError = null;
      _showNewLangInput = false;
      _newLangCtrl.clear();
      _refreshRelatedSpans();
    });
  }

  void _refreshRelatedSpans() {
    final all = VocabContextLink.suggest(
      widget.text,
      language: _selectedLanguage,
    );
    _relatedTruncated = all.length > VocabContextLink.maxSuggestions;
    _relatedSpans = _relatedTruncated
        ? all.take(VocabContextLink.maxSuggestions).toList(growable: false)
        : all;
    final keys = _relatedSpans.map(VocabContextLink.selectionKey).toSet();
    _selectedRelated.removeWhere((key) => !keys.contains(key));
  }

  void _toggleRelated(VocabRelatedSpan span) {
    setState(() {
      final key = VocabContextLink.selectionKey(span);
      if (!_selectedRelated.add(key)) _selectedRelated.remove(key);
    });
  }

  List<VocabRelatedSpan> get _chosenRelated => _relatedSpans
      .where((span) =>
          _selectedRelated.contains(VocabContextLink.selectionKey(span)))
      .toList();

  List<WordEntry> _linkChosen(
    VocabularyProvider provider,
    WordEntry saved,
    String text,
    VocabContext? parentContext,
  ) {
    final selected = _chosenRelated;
    if (selected.isEmpty) return const [];
    return provider.linkSelectedRelatedWords(
      parentId: saved.id,
      sentence: text,
      selected: selected,
      parentContext: parentContext,
      language: _selectedLanguage,
      topic: _selectedTopic,
    );
  }

  void _enterBatchMode({bool selectAll = false}) {
    final candidates = VocabBatchExtractor.extract(
      widget.text,
      minLength: 3,
      maxItems: 60,
      includePhrases: true,
      allowSingleMentionPhrases: true,
      pageTitle: widget.sourceLabel,
    );
    // Làm giàu local ngay (offline, nhanh)
    for (final c in candidates) {
      VocabBatchExtractor.enrichCandidateLocally(
        c,
        pageTitle: widget.sourceLabel,
      );
    }
    // Chế độ hàng loạt một-tap: chọn toàn bộ mục ngay khi mở.
    if (selectAll) {
      for (final c in candidates) {
        c.selected = true;
      }
    }
    setState(() {
      _batchMode = true;
      _candidates = candidates;
    });
  }

  int get _classifiedCount =>
      _candidates.where((candidate) => candidate.difficulty != null).length;

  void _applyDifficultyToSelected(DifficultyLevel level) {
    final selected = _candidates.where((candidate) => candidate.selected).toList();
    if (selected.isEmpty) return;
    final previous = <WebExtractionCandidate, DifficultyLevel?>{
      for (final candidate in selected) candidate: candidate.difficulty,
    };
    for (final candidate in selected) {
      candidate.difficulty = level;
    }
    setState(() {});
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText('Đã gán độ khó cho mục đã chọn')),
        action: SnackBarAction(
          label: context.uiText('Hoàn tác'),
          onPressed: () {
            for (final entry in previous.entries) {
              entry.key.difficulty = entry.value;
            }
            if (mounted) setState(() {});
          },
        ),
      ),
    );
  }

  Future<void> _enrichSelectedFromDictionary() async {
    final targets = _candidates.where((candidate) => candidate.selected).toList();
    if (targets.isEmpty || _isEnriching) return;
    setState(() {
      _isEnriching = true;
      _enrichProgress = 0;
    });

    try {
      for (var index = 0; index < targets.length; index++) {
        try {
          await VocabBatchExtractor.enrichCandidateFromDictionary(
            targets[index],
            pageTitle: widget.sourceLabel,
          );
        } catch (_) {
          // A single lookup failure must not stop the remaining candidates.
        }
        if (!mounted) return;
        setState(() => _enrichProgress = (index + 1) / targets.length);
      }
    } finally {
      if (mounted) setState(() => _isEnriching = false);
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText('Đã kiểm tra từ điển cho mục đã chọn')),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _editCandidate(WebExtractionCandidate candidate) async {
    final changed = await VocabBatchCandidateEditor.show(
      context,
      candidate: candidate,
    );
    if (changed && mounted) setState(() {});
  }

  Future<void> _saveWholeSelection() async {
    if (_didCommit || _saving) return;
    if (!_canCommit) {
      _showSaveFailed();
      return;
    }
    final text = widget.text.trim();
    if (text.isEmpty) {
      _showSaveFailed();
      return;
    }
    _adoptTypedTopic();
    final type = _selectedType;

    final isNew = !VocabularyBridge.hasWord(text.toLowerCase());
    // IMG-WEB-001: KHÔNG gắn action "Thêm hình" ở đây — sheet bị pop ngay
    // sau khi lưu nên BuildContext đã chết; người dùng gán hình từ chính
    // trạng thái "đã lưu" của sheet tap PDF / Wordlist (context còn sống).
    final parentContext = widget.contextBuilder?.call(widget.text);
    final saved = VocabularyBridge.addContextual(
      text: text,
      meaning: '',
      example: text,
      forceType: type,
      applyTypeToExisting: _typeChanged,
      forceIndependent: type != VocabularyType.word,
      topic: _selectedTopic,
      language: _selectedLanguage,
      context: parentContext,
    );
    if (saved == null) {
      // Bridge chưa sẵn sàng / đoạn quá ngắn: báo rõ thay vì im lặng như
      // chưa từng bấm nút (VOCAB-SAVE-AUDIT-001).
      _showSaveFailed();
      return;
    }
    if (_imageUrl != null && _imageUrl!.isNotEmpty) {
      context.read<VocabularyProvider>().updateImageUrl(saved.id, _imageUrl);
    }
    final List<WordEntry> linked;
    try {
      linked = _linkChosen(
        context.read<VocabularyProvider>(),
        saved,
        text,
        parentContext,
      );
    } catch (_) {
      _showSaveFailed();
      return;
    }
    final linkedCount = linked.length;
    // VOCAB-SAVE-AUDIT-001 + phản hồi HUB (PR #380): chỉ báo thành công sau
    // khi lượt ghi của CHÍNH câu và các từ đã chọn hoàn tất THẬT. Ghi lỗi
    // thì giữ sheet mở để thử lại — không ghi đè hợp đồng chờ Hive.
    // Chuỗi `entryIds: [saved.id]` là khóa nguồn của THƯ-29 — giữ nguyên.
    _saving = true;
    final parentOk = await VocabularyBridge.flushPendingWordSaves(
      entryIds: [saved.id],
    );
    final linkedOk = linked.isEmpty
        ? true
        : await VocabularyBridge.flushPendingWordSaves(
            entryIds: linked.map((entry) => entry.id),
          );
    final persisted = parentOk && linkedOk;
    _saving = false;
    if (!mounted) return;
    if (!persisted) {
      _showSaveFailed();
      return;
    }
    _didCommit = true;
    widget.onSaved?.call(1 + linkedCount);
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          context.uiText('${isNew ? '✅ Đã lưu' : '✅ Đã bổ sung ngữ cảnh + tag'} '
          '"${text.length > 40 ? '${text.substring(0, 40)}…' : text}" '
          '${_selectedTopic != null ? '· #$_selectedTopic ' : ''}'
          '· ${labelForLanguage(_selectedLanguage)}'
          '${linkedCount > 0 ? ' · $linkedCount từ liên quan đã chọn' : ''}'),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1E5F3A),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _saveWholeSelectionWithDetails() async {
    final text = widget.text.trim();
    if (text.isEmpty) {
      _showSaveFailed();
      return;
    }
    final existing = VocabularyBridge.findByWord(text.toLowerCase());
    final details = await VocabQuickSaveSheet.show(
      context,
      word: text,
      meaning: existing?.meaning ?? '',
      phonetic: existing?.phonetic ?? '',
      example: (existing?.example ?? '').trim().isNotEmpty
          ? existing!.example!.trim()
          : text,
      sourceContext: text,
      language: _selectedLanguage,
      initialType: _selectedType,
    );
    if (details == null || !mounted) return;
    if (_didCommit) return;
    if (!_canCommit) {
      _showSaveFailed();
      return;
    }
    _adoptTypedTopic();

    final isNew = VocabularyBridge.findExactForm(
        details.canonicalText ?? text, language: _selectedLanguage) == null;
    final parentContext = widget.contextBuilder?.call(widget.text);
    final entry = VocabularyBridge.addContextual(
      text: text,
      canonicalText: details.canonicalText,
      forceType: details.type,
      applyTypeToExisting: _typeChanged || details.applyTypeToExisting,
      forceIndependent: details.type != VocabularyType.word,
      meaning: details.meaning,
      phonetic: details.phonetic.trim().isEmpty ? null : details.phonetic.trim(),
      example: details.example,
      topic: _selectedTopic,
      language: _selectedLanguage,
      context: parentContext,
    );
    if (entry == null) {
      _showSaveFailed();
      return;
    }
    if (details.imageUrl != null && details.imageUrl!.isNotEmpty) {
      context.read<VocabularyProvider>().updateImageUrl(entry.id, details.imageUrl);
    }
    final List<WordEntry> linked;
    try {
      linked = _linkChosen(
        context.read<VocabularyProvider>(),
        entry,
        text,
        parentContext,
      );
    } catch (_) {
      _showSaveFailed();
      return;
    }
    final linkedCount = linked.length;

    // Chờ ghi Hive thật trước khi báo thành công (xem _saveWholeSelection).
    // Chuỗi `entryIds: [entry.id]` là khóa nguồn của THƯ-29 — giữ nguyên.
    _saving = true;
    final parentOk = await VocabularyBridge.flushPendingWordSaves(
      entryIds: [entry.id],
    );
    final linkedOk = linked.isEmpty
        ? true
        : await VocabularyBridge.flushPendingWordSaves(
            entryIds: linked.map((item) => item.id),
          );
    final persisted = parentOk && linkedOk;
    _saving = false;
    if (!mounted) return;
    if (!persisted) {
      _showSaveFailed();
      return;
    }
    _didCommit = true;
    widget.onSaved?.call(1 + linkedCount);
    final message = context.uiText(isNew
        ? 'Đã lưu mục kèm IPA / ví dụ'
        : 'Đã bổ sung thông tin và ngữ cảnh');
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1E5F3A),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _importSelected() async {
    if (_didCommit || _saving) return;
    if (!_canCommit) {
      _showSaveFailed();
      return;
    }
    final topic = _adoptTypedTopic();
    // Áp topic + language đã chọn cho toàn bộ mục đã tick
    for (final c in _candidates) {
      if (!c.selected) continue;
      if (topic != null) c.topic = topic;
      c.language = _selectedLanguage;
    }
    final result = VocabBatchImporter.import(
      _candidates,
      contextBuilder: (sample, c) =>
          widget.contextBuilder?.call(sample) ??
          VocabContext.fromWeb(
            url: widget.sourceLabel,
            pageTitle: widget.sourceLabel,
            surroundingText: sample,
          ),
    );
    // Chờ ghi Hive thật trước khi báo thành công (xem _saveWholeSelection).
    _saving = true;
    final persisted = await VocabularyBridge.flushPendingWordSaves(
        entryIds: result.entryIds);
    _saving = false;
    if (!mounted) return;
    if (!persisted) {
      _showSaveFailed();
      return;
    }
    _didCommit = true;
    widget.onSaved?.call(result.addedCount + result.updatedCount);
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          context.uiText('📚 WordList: thêm mới ${result.addedCount}, '
          'bổ sung ngữ cảnh ${result.updatedCount}, '
          'bỏ qua ${result.skippedCount}'
          '${_selectedTopic != null ? ' · #$_selectedTopic' : ''}'),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1E5F3A),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  int get _selectedCount =>
      _candidates.where((c) => c.selected).length;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<VocabularyProvider>();
    final topicOptions = provider.allTopics.toList()..sort();
    final languageOptions =
        (provider.allLanguages.toList()..sort()).toSet()
          ..addAll(['en', 'vi', 'pali', 'my']);
    final sortedLangs = languageOptions.toList()..sort();

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return FractionallySizedBox(
      heightFactor: 0.96,
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 14, 18, 18 + bottomInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Lưu vào WordList',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _batchMode
                      ? () => setState(() {
                            _batchMode = false;
                            _candidates = const [];
                          })
                      : _enterBatchMode,
                  icon: Icon(
                    _batchMode
                        ? Icons.text_snippet_outlined
                        : Icons.auto_fix_high,
                    size: 17,
                  ),
                  label: Text(
                    _batchMode
                        ? 'Về lưu nguyên cụm'
                        : 'Lưu thông minh (hàng loạt)',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            RichText(
              text: TextSpan(
                text: '${widget.sourceLabel}${widget.sourceDetail != null ? ' · ${widget.sourceDetail!}' : ''}',
                style: const TextStyle(color: Colors.white38, fontSize: 12)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(10),
              ),
              child: RichText(
                text: TextSpan(text: widget.text, style: const TextStyle(
                  color: Colors.white70, fontSize: 13, height: 1.4)),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (!_batchMode) ...[
              const SizedBox(height: 8),
              Text(context.uiText('Ảnh ý nghĩa (không bắt buộc)')),
              Center(
                child: VocabImagePicker(
                  word: widget.text,
                  currentImageUrl: _imageUrl,
                  onImageChanged: (path) => setState(() => _imageUrl = path),
                  size: 120,
                ),
              ),
              const SizedBox(height: 4),
              Text(context.uiText('Loại mục (gợi ý theo vùng chữ; có thể đổi)')),
              VocabularyTypeSelector(
                value: _selectedType,
                onChanged: (type) => setState(() {
                  _selectedType = type;
                  _typeChanged = true;
                }),
              ),
              const SizedBox(height: 3),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _saveWholeSelectionWithDetails,
                  icon: const Icon(Icons.edit_note, size: 16),
                  label: Text(context.uiText('Lưu kèm IPA / ví dụ…')),
                ),
              ),
            ],
            const SizedBox(height: 10),

            // ── Chủ đề (chọn có sẵn / tạo mới) ─────────────
            Text(
              context.uiText('Chủ đề'),
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            if (topicOptions.isNotEmpty)
              SizedBox(
                height: 72,
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final t in topicOptions)
                        ChoiceChip(
                          label: Text(
                            t,
                            style: TextStyle(
                              color: _selectedTopic == t ? Colors.white : Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                          selected: _selectedTopic == t,
                          selectedColor: AppColors.warning,
                          backgroundColor: Colors.white.withValues(alpha: 0.04),
                          side: BorderSide(
                            color: _selectedTopic == t
                                ? AppColors.warning
                                : Colors.white.withValues(alpha: 0.1),
                          ),
                          onSelected: (value) => setState(() {
                            _selectedTopic = value
                                ? t
                                : (_selectedTopic == t ? null : _selectedTopic);
                          }),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
            TextField(
              controller: _newTopicCtrl,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: context.uiText('Tạo chủ đề mới… (Enter để chọn)'),
                hintStyle: TextStyle(
                  color: Colors.white.withValues(alpha: 0.3),
                  fontSize: 12,
                ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.04),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(9),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(9),
                  borderSide: const BorderSide(color: AppColors.warning),
                ),
              ),
              onSubmitted: (value) {
                final v = value.trim();
                if (v.isEmpty) return;
                setState(() => _selectedTopic = v);
                _newTopicCtrl.clear();
              },
            ),
            const SizedBox(height: 10),

            // ── Ngôn ngữ ───────────────────────────────────
            Text(
              context.uiText('Ngôn ngữ'),
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 72,
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final lang in sortedLangs)
                      ChoiceChip(
                        label: Text(
                          labelForLanguage(lang),
                          style: TextStyle(
                            color: _selectedLanguage == lang ? Colors.white : Colors.white54,
                            fontSize: 11,
                          ),
                        ),
                        selected: _selectedLanguage == lang,
                        selectedColor: const Color(0xFF42A5F5),
                        backgroundColor: Colors.white.withValues(alpha: 0.04),
                        side: BorderSide(
                          color: _selectedLanguage == lang
                              ? const Color(0xFF42A5F5)
                              : Colors.white.withValues(alpha: 0.1),
                        ),
                        onSelected: (value) {
                          if (!value) return;
                          setState(() {
                            _selectedLanguage = lang;
                            _showNewLangInput = false;
                            _langError = null;
                            _refreshRelatedSpans();
                          });
                        },
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 14, color: Color(0xFF42A5F5)),
                      label: Text(
                        context.uiText('＋ Thêm ngôn ngữ…'),
                        style: const TextStyle(
                          color: Color(0xFF42A5F5),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      backgroundColor: const Color(0xFF42A5F5).withValues(alpha: 0.08),
                      side: BorderSide(color: const Color(0xFF42A5F5).withValues(alpha: 0.3)),
                      onPressed: () => setState(() {
                        _showNewLangInput = !_showNewLangInput;
                        _langError = null;
                      }),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_showNewLangInput) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _newLangCtrl,
                      autofocus: true,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: context.uiText('Tạo ngôn ngữ mới… (Enter để chọn)'),
                        hintStyle: TextStyle(
                          color: Colors.white.withValues(alpha: 0.3),
                          fontSize: 12,
                        ),
                        errorText: _langError,
                        errorMaxLines: 2,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.04),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                          borderSide:
                              BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                          borderSide: const BorderSide(color: Color(0xFF42A5F5)),
                        ),
                      ),
                      onSubmitted: (_) => _submitCustomLanguage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.check, color: Color(0xFF42A5F5), size: 20),
                    onPressed: _submitCustomLanguage,
                    tooltip: context.uiText('Dùng'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),

            // ── Nội dung theo chế độ ────────────────────────
            Expanded(
              child: _batchMode
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            TextButton.icon(
                              onPressed: _isEnriching
                                  ? null
                                  : () => setState(() {
                                        for (final c in _candidates) {
                                          c.selected = !c.existed;
                                        }
                                      }),
                              icon: const Icon(Icons.refresh, size: 16),
                              label: Text(
                                context.uiText('Chỉ chọn mục mới'),
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              context.uiText('Đã chọn: $_selectedCount'),
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                context.uiText('Đánh giá nhanh mục đã chọn'),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              context.uiText('Đã phân loại $_classifiedCount / ${_candidates.length}'),
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        DifficultyLevelActionChips(
                          dense: true,
                          onSelected: _applyDifficultyToSelected,
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _selectedCount == 0 || _isEnriching
                                ? null
                                : _enrichSelectedFromDictionary,
                            icon: _isEnriching
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.auto_awesome, size: 16),
                            label: Text(context.uiText(_isEnriching
                                ? 'Đang tra từ điển...'
                                : 'Bổ sung từ điển (nghĩa / IPA)')),
                          ),
                        ),
                        if (_isEnriching)
                          LinearProgressIndicator(
                            value: _enrichProgress <= 0 ? null : _enrichProgress,
                            minHeight: 4,
                            backgroundColor: Colors.white10,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF64B5F6),
                            ),
                          ),
                        Expanded(child: _buildBatchList()),
                      ],
                    )
                  : ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        VocabRelatedWordPicker(
                          spans: _relatedSpans,
                          selectedKeys: _selectedRelated,
                          truncated: _relatedTruncated,
                          alreadySaved: VocabularyBridge.hasWord,
                          onToggle: _toggleRelated,
                        ),
                      ],
                    ),
            ),

            // ── Nút hành động ───────────────────────────────
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: const Text('Đóng'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _batchMode
                        ? (_selectedCount == 0 ? null : _importSelected)
                        : _saveWholeSelection,
                    icon: Icon(_batchMode
                        ? Icons.library_add_check
                        : Icons.bookmark_add),
                    label: Text(_batchMode
                        ? 'Nhập $_selectedCount mục cùng lúc'
                        : 'Lưu nguyên cụm/câu'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBatchList() {
    if (_candidates.isEmpty) {
      return const Center(
        child: Text(
          'Không tìm thấy từ/cụm nào đủ giá trị trong đoạn này.',
          style: TextStyle(color: Colors.white38, fontSize: 13),
        ),
      );
    }
    return ListView.separated(
      itemCount: _candidates.length,
      separatorBuilder: (_, __) => Divider(
        height: 1,
        color: Colors.white.withValues(alpha: 0.06),
      ),
      itemBuilder: (context, index) {
        final c = _candidates[index];
        final previewExample = (c.example ?? '').trim().isNotEmpty
            ? c.example!.trim()
            : c.sampleContext.trim();
        return CheckboxListTile(
          dense: true,
          value: c.selected,
          activeColor: const Color(0xFF42A5F5),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 2,
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  c.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
              if (c.isPhrase)
                _MiniBadge(
                  label: 'cụm ${c.wordCount}w',
                  color: const Color(0xFF64B5F6),
                ),
              _MiniBadge(
                label: c.existed ? 'đã có' : 'mới',
                color: c.existed ? Colors.orangeAccent : Colors.greenAccent,
              ),
              _MiniBadge(label: 'x${c.frequency}', color: Colors.blueAccent),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: context.uiText('Sửa thông tin mục'),
                onPressed: () => _editCandidate(c),
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 17,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (c.meaning.trim().isNotEmpty)
                  Text(
                    c.meaning.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.green[200],
                      fontSize: 11.5,
                      height: 1.3,
                    ),
                  ),
                if ((c.phonetic ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    c.phonetic!.trim(),
                    style: const TextStyle(
                      color: Color(0xFF90CAF9),
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                if (previewExample.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    previewExample,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                ],
                const SizedBox(height: 5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6, right: 6),
                      child: Text(
                        context.uiText('Độ khó'),
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    Expanded(
                      child: DifficultyLevelChips(
                        value: c.difficulty,
                        dense: true,
                        onChanged: (value) {
                          setState(() => c.difficulty = value);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          onChanged: (value) => setState(() => c.selected = value ?? false),
        );
      },
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 5),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

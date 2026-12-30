import 'dart:async';
// lib/screens/read_mode/widgets/floating_text_actions.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:in4up/core/platform/safe_haptics.dart';
import 'package:in4up/utils/system_insets.dart';

import '../../../models/vocab_context.dart';
import '../../../models/word_entry.dart';
import '../../../providers/text_provider.dart';
import '../../../providers/vocabulary_provider.dart';
import '../../../services/vocabulary/vocab_context_link.dart';
import '../../../widgets/vocab_entry_meta.dart';
import '../../../widgets/vocab_related_word_picker.dart';
import '../controllers/read_mode_controller.dart';
import '../services/read_text_action_runner.dart';
import '../sheets/create_segment_sheet.dart';
import 'read_text_action_hooks.dart';
import '../../../core/language/selection_text_trim.dart';
import '../../../core/theme/tab_palette.dart';
class FloatingTextActions {
  FloatingTextActions._();

  /// Hiện floating action bar cho text đã chọn
  static void show(BuildContext context, String selectedText, int lineIndex) {
    final controller = context.read<ReadModeController>();
    controller.removeFloatingMenu(); // Xóa menu cũ

    // TPI-LEARN-002 F9 (#22) — CẮT ký tự biên (`speak."` → `speak`) ngay cửa
    // ngõ: popup, Sao nhanh, Lưu đầy đủ, Sao chép, Dịch đều nhận chuỗi sạch;
    // chữ GIỮA từ (don't, well-known) giữ nguyên. Offset TextProvider giữ
    // nguyên — _saveQuick tự dời theo vết cắt.
    final cleanText = trimBoundaryPunct(selectedText);

    final entry = OverlayEntry(
      // SAFE-EDGE-001: overlay này gắn vào OVERLAY ROOT (ngoài `Scaffold`), nên
      // `MediaQuery.padding` của nó KHÔNG được `Scaffold` cắt bớt — phải chừa
      // vùng thanh điều hướng/bàn phím thật, nếu không thanh hành động nằm sau
      // gesture bar hoặc bàn phím khi đang sửa cụm từ ngay trên thanh.
      builder: (overlayContext) => Positioned(
        bottom: keyboardAwareBottomOffset(overlayContext, 100),
        left: 16,
        right: 16,
        child: _FloatingBar(
          selectedText: cleanText,
          lineIndex: lineIndex,
          onDismiss: () => controller.removeFloatingMenu(),
        ),
      ),
    );

    controller.showFloatingMenu(entry, context);
  }
}

class _FloatingBar extends StatefulWidget {
  final String selectedText;
  final int lineIndex;
  final VoidCallback onDismiss;

  const _FloatingBar({
    required this.selectedText,
    required this.lineIndex,
    required this.onDismiss,
  });

  @override
  State<_FloatingBar> createState() => _FloatingBarState();
}

class _FloatingBarState extends State<_FloatingBar> {
  /// F9 (#22) — ô xem trước CÓ THỂ SỬA: mọi hành động (Sao nhanh/Lưu đầy
  /// đủ/Sao chép/Dịch/TTS) đọc từ đây — user sửa `speak."` → `speak` hoặc
  /// gõ lại cụm NGAY trên popup trước khi lưu/tra.
  late final TextEditingController _editCtrl;

  @override
  void initState() {
    super.initState();
    _editCtrl = TextEditingController(text: widget.selectedText);
  }

  @override
  void dispose() {
    _editCtrl.dispose();
    super.dispose();
  }

  /// Chuỗi các hành động dùng (đã trim khoảng trắng; không ép cắt dấu câu —
  /// user có thể chủ đích giữ/hệ dấu ở giữa hoặc thêm từ).
  String get _text => _editCtrl.text.trim();

  String get selectedText => widget.selectedText;
  int get lineIndex => widget.lineIndex;
  VoidCallback get onDismiss => widget.onDismiss;

  /// Chỉ trả true khi lưu thật sự xong. Ô chữ bị xoá rỗng hoặc ghi thất bại
  /// giữ thanh nổi mở và báo rõ (VOCAB-SAVE-AUDIT-001) — trước đây chữ rỗng
  /// ném ArgumentError trong addWithAutoClassify, caller không tới được
  /// onDismiss và người dùng thấy bấm lưu "không phản ứng" với cụm/câu.
  ///
  /// ASYNC có chủ đích (HUB 251e, PR #380): `addWithAutoClassify` đồng bộ
  /// chỉ chứng minh entry đã vào bộ nhớ — chỉ khi `flushPendingWordSaves`
  /// xác nhận lượt ghi Hive hoàn tất thật mới báo "Đã lưu nhanh"; ghi lỗi
  /// thì giữ thanh nổi mở + báo lỗi, không khẳng định đã lưu.
  Future<bool> _saveQuick(BuildContext context) async {
    final vocabProvider = context.read<VocabularyProvider>();
    final tp = context.read<TextProvider>();

    final selectedInfo = tp.selectedTextInfo;
    final resolvedLineIndex = selectedInfo?.lineIndex ?? lineIndex;
    final title = tp.currentDocument?.title ?? 'Text Studio';
    final lineContent = resolvedLineIndex < tp.lines.length
        ? tp.lines[resolvedLineIndex].content
        : selectedText;

    // F9 (#22) — anchor là chuỗi các hành động dùng (đã cắt biên/sửa tay);
    // dời offset theo vết cắt để TextProvider vẫn trỏ đúng vùng chữ thật.
    final word = _text;
    if (word.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText('Chưa lưu được vào WordList')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return false;
    }
    var startOffset = selectedInfo?.startOffset;
    var endOffset = selectedInfo?.endOffset;
    if (selectedInfo != null && word.isNotEmpty) {
      final lead = selectedInfo.text.indexOf(word);
      if (lead >= 0) {
        startOffset = selectedInfo.startOffset + lead;
        endOffset = startOffset + word.length;
      }
    }

    final ctx = VocabContext.fromStory(
      storyTitle: title,
      lineIndex: resolvedLineIndex,
      surroundingText: lineContent,
      sourceRef: tp.contextSourceRefForLine(resolvedLineIndex),
      sourceRefType: tp.currentContextSourceRefType,
      anchorText: word,
      textStartOffset: startOffset,
      textEndOffset: endOffset,
    );

    final WordEntry savedEntry;
    try {
      savedEntry = vocabProvider.addWithAutoClassify(
        text: word,
        meaning: '',
        context: ctx,
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.uiText('Chưa lưu được vào WordList')),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return false;
    }

    // Lưu nhanh chỉ lưu đúng đoạn đang chọn — không tự lưu từ liên quan.
    // Chờ ghi Hive thật theo chính entry (HUB, PR #380).
    final messenger = ScaffoldMessenger.of(context);
    final persisted = await vocabProvider.flushPendingWordSaves(
        entryIds: [savedEntry.id]);
    if (!context.mounted) return false;
    if (!persisted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(context.uiText('Chưa lưu được vào WordList')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return false;
    }

    tp.clearSelection();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.bolt, color: AppColors.success, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.uiText('\"${word.length > 20 ? '${word.substring(0, 20)}...' : word}\" → Đã lưu nhanh'),
              ),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF2A2A3E),
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    return true;
  }

  void _saveFull(BuildContext context) {
    final text = _text;
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText('Chưa lưu được vào WordList')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    // Mở sheet TRƯỚC khi gỡ thanh nổi: context của _FloatingBar thuộc
    // OverlayEntry sắp bị remove — dùng nó sau remove có thể làm sheet
    // không mở được, người dùng thấy bấm lưu đầy đủ "không phản ứng"
    // (VOCAB-SAVE-AUDIT-001; cùng bẫy đã ghi ở read_selection_sheets.dart).
    showAppGlassModalSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _FullSaveSheet(
        selectedText: text,
        lineIndex: lineIndex,
      ),
    );
    onDismiss();
  }

  @override
  Widget build(BuildContext context) {
    final isPhrase = _text.split(RegExp(r'\s+')).length > 1;

    return Material(
      color: Colors.transparent,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutBack,
        builder: (context, value, child) {
          return Transform.translate(
            offset: Offset(0, 20 * (1 - value)),
            child: Opacity(
              opacity: value.clamp(0.0, 1.0),
              child: child,
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF2A2A3E),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              // F9 (#22) — ô xem trước CÓ THỂ SỬA ngay trên popup: user tinh
              // chỉnh chuỗi (bỏ dấu câu biên còn sót, gõ lại cụm) trước khi
              // Lưu nhanh/Lưu đầy đủ/Sao chép/Dịch.
              Flexible(
                child: TextField(
                  controller: _editCtrl,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                  maxLines: 1,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 4),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // TTS — F9 (#22): đọc chuỗi user sửa trên ô xem trước
              // (speakSelected() chỉ đọc selection gốc trong TextProvider).
              _ActionBtn(
                icon: Icons.volume_up,
                color: TabPalette.read.color,
                tooltip: context.uiText('Phát âm'),
                onTap: () {
                  SafeHaptics.lightImpact();
                  final tp = context.read<TextProvider>();
                  final text = _text;
                  onDismiss();
                  unawaited(tp.speak(text, lineIndex: lineIndex));
                },
              ),
              const SizedBox(width: 6),

              // Bookmark
              _ActionBtn(
                icon: Icons.bookmark_add,
                color: Colors.amber,
                tooltip: context.uiText('Lưu học'),
                onTap: () {
                  SafeHaptics.lightImpact();
                  onDismiss();
                  CreateSegmentSheet.show(context, lineIndex);
                },
              ),
              const SizedBox(width: 6),

              // Quick save (bolt) - luu nhanh
              _ActionBtn(
                icon: Icons.bolt,
                color: AppColors.success,
                tooltip: context.uiText('Lưu nhanh'),
                onTap: () async {
                  SafeHaptics.lightImpact();
                  // Chỉ đóng thanh nổi khi đã ghi bền (flush Hive xong);
                  // thất bại giữ thanh mở + đã báo lỗi trong _saveQuick.
                  if (await _saveQuick(context)) onDismiss();
                },
              ),
              const SizedBox(width: 6),

                      // Full save (+ nghĩa + gợi ý) - luu day du
                      _ActionBtn(
                        icon: Icons.edit_note,
                        color: TabPalette.read.color,
                        tooltip: isPhrase ? 'Lưu đủ (cụm/câu + gợi ý)' : 'Lưu đủ + nghĩa',
                        onTap: () {
                          SafeHaptics.mediumImpact();
                          _saveFull(context);
                        },
                      ),
                      const SizedBox(width: 6),

              // F9 (bonus) — Dịch: chạy ngay popup đang chọn (nhiều từ cũng
              // được) qua runner dùng chung của Tab Đọc.
              _ActionBtn(
                icon: Icons.translate,
                color: TabPalette.read.color,
                tooltip: context.uiText('Dịch'),
                onTap: () {
                  SafeHaptics.lightImpact();
                  final text = _text;
                  onDismiss();
                  unawaited(
                    ReadTextActionRunner.run(
                      context,
                      ReadTextAction.translate,
                      selectedText: text,
                    ),
                  );
                },
              ),
              const SizedBox(width: 6),

              // Copy
              _ActionBtn(
                icon: Icons.copy,
                color: Colors.grey,
                tooltip: context.uiText('Sao chép'),
                onTap: () {
                  SafeHaptics.lightImpact();
                  Clipboard.setData(ClipboardData(text: _text));
                  onDismiss();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('📋 Đã sao chép!'),
                      behavior: SnackBarBehavior.floating,
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
              ),
              const SizedBox(width: 6),

              // Close
              _ActionBtn(
                icon: Icons.close,
                color: Colors.grey[600]!,
                tooltip: context.uiText('Đóng'),
                onTap: () {
                  context.read<TextProvider>().clearSelection();
                  onDismiss();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FullSaveSheet extends StatefulWidget {
  final String selectedText;
  final int lineIndex;

  const _FullSaveSheet({required this.selectedText, required this.lineIndex});

  @override
  State<_FullSaveSheet> createState() => _FullSaveSheetState();
}

class _FullSaveSheetState extends State<_FullSaveSheet> {
  final _meaningCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _newTopicCtrl = TextEditingController();
  List<WordEntry> _related = [];
  List<VocabRelatedSpan> _linkSpans = const [];
  final Set<String> _selectedLinkKeys = <String>{};
  bool _linkTruncated = false;

  // READ-630 parity (txt source): chủ đề + ngôn ngữ như SelectionSaveSheet
  String? _selectedTopic;
  String _selectedLanguage = 'en';
  final TextEditingController _newLangCtrl = TextEditingController();
  bool _showNewLangInput = false;
  String? _langError;
  WordEntry? _existing;

  @override
  void initState() {
    super.initState();
    _refreshLinkSpans();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadRelated();
    });
  }

  @override
  void dispose() {
    _meaningCtrl.dispose();
    _noteCtrl.dispose();
    _newTopicCtrl.dispose();
    _newLangCtrl.dispose();
    super.dispose();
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
      _refreshLinkSpans();
    });
  }

  void _refreshLinkSpans() {
    final all = VocabContextLink.suggest(
      widget.selectedText,
      language: _selectedLanguage,
    );
    _linkTruncated = all.length > VocabContextLink.maxSuggestions;
    _linkSpans = _linkTruncated
        ? all.take(VocabContextLink.maxSuggestions).toList(growable: false)
        : all;
    final keys = _linkSpans.map(VocabContextLink.selectionKey).toSet();
    _selectedLinkKeys.removeWhere((key) => !keys.contains(key));
  }

  void _toggleLinkSpan(VocabRelatedSpan span) {
    setState(() {
      final key = VocabContextLink.selectionKey(span);
      if (!_selectedLinkKeys.add(key)) _selectedLinkKeys.remove(key);
    });
  }

  void _loadRelated() {
    try {
      final vocab = context.read<VocabularyProvider>();
      final selLower = widget.selectedText.toLowerCase().trim();
      final selWords = selLower.split(RegExp(r'\s+')).where((w) => w.length > 2).toSet();

      final candidates = vocab.allWords.where((entry) {
        final wLower = entry.word.toLowerCase();
        if (wLower == selLower) return false;
        if (selLower.contains(wLower) || wLower.contains(selLower)) return true;
        final entryWords = wLower.split(RegExp(r'\s+')).where((w) => w.length > 2).toSet();
        return selWords.intersection(entryWords).isNotEmpty;
      }).toList();

      candidates.sort((a, b) => b.encounterCount.compareTo(a.encounterCount));

      // Entry đã tồn tại → pre-fill nghĩa + note + tag (để update dễ)
      final existing = vocab.findByWord(selLower);

      setState(() {
        _related = candidates.take(8).toList();
        _existing = existing;
        if (existing != null) {
          if (existing.meaning.trim().isNotEmpty) {
            _meaningCtrl.text = existing.meaning;
          }
          if ((existing.personalNotes ?? '').trim().isNotEmpty) {
            _noteCtrl.text = existing.personalNotes!.trim();
          }
          if (existing.topics.isNotEmpty) {
            _selectedTopic = existing.topics.first;
          }
          if (existing.languages.isNotEmpty) {
            _selectedLanguage = existing.languages.first;
          } else if (existing.language.isNotEmpty) {
            _selectedLanguage = existing.language;
          }
        }
      });
    } catch (_) {}
  }

  /// Đang chờ ghi Hive thật — chống double-tap ghi hai lần (VOCAB-SAVE-
  /// AUDIT-001 + HUB 251e trên PR #380: snackbar thành công chỉ sau flush).
  bool _saving = false;

  Future<void> _doSave() async {
    if (_saving) return;
    final vocabProvider = context.read<VocabularyProvider>();
    final tp = context.read<TextProvider>();
    final selectedInfo = tp.selectedTextInfo;
    final resolvedLineIndex = selectedInfo?.lineIndex ?? widget.lineIndex;
    final title = tp.currentDocument?.title ?? 'Text Studio';
    final lineContent = resolvedLineIndex < tp.lines.length
        ? tp.lines[resolvedLineIndex].content
        : widget.selectedText;

    final ctx = VocabContext.fromStory(
      storyTitle: title,
      lineIndex: resolvedLineIndex,
      surroundingText: lineContent,
      sourceRef: tp.contextSourceRefForLine(resolvedLineIndex),
      sourceRefType: tp.currentContextSourceRefType,
      anchorText: (selectedInfo?.text ?? widget.selectedText).trim(),
      textStartOffset: selectedInfo?.startOffset,
      textEndOffset: selectedInfo?.endOffset,
    );

    final meaning = _meaningCtrl.text.trim();
    final note = _noteCtrl.text.trim();
    final text = widget.selectedText.trim();
    final existed = _existing != null;
    // Chủ đề vừa gõ mà chưa Enter vẫn tính khi bấm Lưu
    // (VOCAB-SAVE-AUDIT-001) — trước đây bị bỏ im lặng.
    final typedTopic = _newTopicCtrl.text.trim();
    final topic = typedTopic.isNotEmpty ? typedTopic : _selectedTopic;

    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText('Chưa lưu được vào WordList')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Topic + language áp giống SelectionSaveSheet (READ-630 parity):
    // entry mới → ghi tag; entry cũ → BỔ SUNG tag, không ghi đè nghĩa cũ
    // (smart-fill của addWithAutoClassify). Ghi lỗi ⇒ báo rõ và giữ sheet
    // để thử lại, thay vì đóng như đã lưu xong.
    final WordEntry savedEntry;
    List<WordEntry> linked = const [];
    try {
      savedEntry = vocabProvider.addWithAutoClassify(
        text: text,
        meaning: meaning,
        context: ctx,
        language: _selectedLanguage,
        topic: topic,
      );
      final selected = _linkSpans
          .where((span) =>
              _selectedLinkKeys.contains(VocabContextLink.selectionKey(span)))
          .toList();
      if (selected.isNotEmpty) {
        linked = vocabProvider.linkSelectedRelatedWords(
          parentId: savedEntry.id,
          sentence: text,
          selected: selected,
          parentContext: ctx,
          language: _selectedLanguage,
          topic: topic,
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.uiText('Chưa lưu được vào WordList')),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    if (note.isNotEmpty) {
      final entry = vocabProvider.findByWord(text);
      if (entry != null) {
        vocabProvider.updateNotes(entry.id, note);
      }
    }

    // Chờ ghi Hive thật của câu và các từ đã chọn (HUB, PR #380). Ghi lỗi
    // ⇒ giữ sheet mở để thử lại. Khóa nguồn THƯ-29: `entryIds: [savedEntry.id]`.
    _saving = true;
    final parentOk = await vocabProvider.flushPendingWordSaves(
      entryIds: [savedEntry.id],
    );
    final linkedOk = linked.isEmpty
        ? true
        : await vocabProvider.flushPendingWordSaves(
            entryIds: linked.map((item) => item.id),
          );
    final persisted = parentOk && linkedOk;
    _saving = false;
    if (!mounted) return;
    if (!persisted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText('Chưa lưu được vào WordList')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    tp.clearSelection();
    Navigator.pop(context);

    final shortText = text.length > 30 ? '${text.substring(0, 30)}…' : text;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.library_add_check, color: TabPalette.read.color, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                // Kèm chủ đề + ngôn ngữ đã lưu (VOCAB-SAVE-AUDIT-001):
                // trước đây snackbar của sheet này không nhắc gì để người
                // dùng xác nhận tag đã vào entry hay chưa.
                context.uiText(
                  '${existed ? '"$shortText" đã có — bổ sung ngữ cảnh + tag' : '"$shortText" đã lưu đầy đủ'}'
                  '${topic != null ? ' · #$topic' : ''} · ${labelForLanguage(_selectedLanguage)}',
                ),
              ),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF2A2A3E),
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPhrase = widget.selectedText.trim().split(RegExp(r'\s+')).length > 1;

    // READ-630 parity (txt source): chủ đề + ngôn ngữ như SelectionSaveSheet
    final vocabProvider = context.read<VocabularyProvider>();
    final topicOptions = vocabProvider.allTopics.toList()..sort();
    final languageOptions =
        (vocabProvider.allLanguages.toList()..sort()).toSet()
      ..addAll(['en', 'vi', 'pali', 'my']);
    final sortedLangs = languageOptions.toList()..sort();

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: TabPalette.read.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.edit_note, color: TabPalette.read.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isPhrase ? 'Lưu cụm/câu đầy đủ' : 'Lưu từ đầy đủ',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        context.uiText('\"${widget.selectedText}\"'),
                        style: TextStyle(color: Colors.grey[400], fontSize: 13),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _meaningCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: context.uiText('Nghĩa / dịch (tuỳ chọn)'),
                hintText: context.uiText(
                    isPhrase ? 'Nhập nghĩa cụm/câu...' : 'Nhập nghĩa từ...'),
                labelStyle: TextStyle(color: Colors.grey[400]),
                hintStyle: TextStyle(color: Colors.grey[600]),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: TabPalette.read.color),
                ),
              ),
              minLines: 1,
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                labelText: context.uiText('Ghi chú cá nhân'),
                hintText: context.uiText('Ví dụ, ngữ cảnh, mẹo nhớ...'),
                labelStyle: TextStyle(color: Colors.grey[400], fontSize: 13),
                hintStyle: TextStyle(color: Colors.grey[600], fontSize: 12),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.03),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              minLines: 1,
              maxLines: 2,
            ),
            const SizedBox(height: 16),

            // ── Entry đã có sẵn → người dùng biết (đủ thông tin để update) ──
            if (_existing != null) ...[
              VocabEntryMetaInfo(
                entry: _existing!,
                onEdit: () async {
                  await VocabEntryEditSheet.show(context, _existing!);
                  if (mounted) _loadRelated();
                },
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.25)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline,
                        size: 16, color: AppColors.warning),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Đã có trong WordList — nghĩa/ghi chú đã điền sẵn. '
                        'Lưu sẽ bổ sung ngữ cảnh + tag (không ghi đè nghĩa '
                        'đang có). Sửa IPA / chủ đề / ngôn ngữ bằng nút Sửa.',
                        style: TextStyle(
                            color: AppColors.warning, fontSize: 11.5, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // ── Chủ đề (chọn có sẵn / tạo mới) — parity với web/PDF ──
            const Text(
              'Chủ đề',
              style: TextStyle(
                  color: Colors.white54, fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in topicOptions)
                  ChoiceChip(
                    label: Text(
                      t,
                      style: TextStyle(
                          color: _selectedTopic == t ? Colors.white : Colors.white54,
                          fontSize: 11),
                    ),
                    selected: _selectedTopic == t,
                    selectedColor: AppColors.warning,
                    backgroundColor: Colors.white.withValues(alpha: 0.04),
                    side: BorderSide(
                        color: _selectedTopic == t
                            ? AppColors.warning
                            : Colors.white.withValues(alpha: 0.1)),
                    onSelected: (value) => setState(() {
                      _selectedTopic =
                          value ? t : (_selectedTopic == t ? null : _selectedTopic);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _newTopicCtrl,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: context.uiText('Tạo chủ đề mới… (Enter để chọn)'),
                hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 12),
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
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

            // ── Ngôn ngữ — parity với web/PDF ─────────────────────────
            const Text(
              'Ngôn ngữ',
              style: TextStyle(
                  color: Colors.white54, fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final lang in sortedLangs)
                  ChoiceChip(
                    label: Text(
                      labelForLanguage(lang),
                      style: TextStyle(
                          color: _selectedLanguage == lang ? Colors.white : Colors.white54,
                          fontSize: 11),
                    ),
                    selected: _selectedLanguage == lang,
                    selectedColor: const Color(0xFF42A5F5),
                    backgroundColor: Colors.white.withValues(alpha: 0.04),
                    side: BorderSide(
                        color: _selectedLanguage == lang
                            ? const Color(0xFF42A5F5)
                            : Colors.white.withValues(alpha: 0.1)),
                    onSelected: (value) {
                      if (value) {
                        setState(() {
                          _selectedLanguage = lang;
                          _showNewLangInput = false;
                          _langError = null;
                          _refreshLinkSpans();
                        });
                      }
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
                  side: BorderSide(
                    color: const Color(0xFF42A5F5).withValues(alpha: 0.3),
                  ),
                  onPressed: () {
                    setState(() {
                      _showNewLangInput = !_showNewLangInput;
                      _langError = null;
                    });
                  },
                ),
              ],
            ),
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
            const SizedBox(height: 16),
            VocabRelatedWordPicker(
              spans: _linkSpans,
              selectedKeys: _selectedLinkKeys,
              truncated: _linkTruncated,
              alreadySaved: (text) =>
                  context.read<VocabularyProvider>().hasWord(text),
              onToggle: _toggleLinkSpan,
            ),
            if (_related.isNotEmpty) ...[
              Row(
                children: [
                  Icon(Icons.hub_outlined, size: 16, color: AppColors.success),
                  const SizedBox(width: 6),
                  Text(
                    context.uiText('Cụm/từ liên đới (${_related.length})'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _related.map((e) {
                  return GestureDetector(
                    onTap: () {
                      if (e.meaning.trim().isNotEmpty) {
                        _meaningCtrl.text = e.meaning;
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: e.vocabType.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: e.vocabType.color.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // ★ FIX overflow sọc vàng-đen (48px): từ/cụm dài
                          // không bị chặn width → RenderFlex overflow. Chặn
                          // 140px + ellipsis (meaning chặn 100px bên cạnh).
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 140),
                            child: Text(
                              e.word,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: e.vocabType.color,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (e.meaning.trim().isNotEmpty) ...[
                            const SizedBox(width: 6),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 100),
                              child: Text(
                                e.meaning,
                                maxLines: 1,
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 11,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('Hủy'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.grey[400],
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _doSave,
                    icon: const Icon(Icons.save_alt, size: 18),
                    label: const Text('Lưu đầy đủ'),
                    style: FilledButton.styleFrom(
                      backgroundColor: TabPalette.read.color,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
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
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  const _ActionBtn({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.uiText(tooltip),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
      ),
    );
  }
}

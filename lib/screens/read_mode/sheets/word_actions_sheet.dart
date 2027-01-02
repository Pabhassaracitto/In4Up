// lib/screens/read_mode/sheets/word_actions_sheet.dart
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import 'package:in4up/core/platform/safe_haptics.dart';

import '../../../features/dictionary/models/dict_entry.dart';
import '../../../features/dictionary/services/dictionary_service.dart';
import '../../../features/dictionary/widgets/dict_entry_detail_sheet.dart';
import '../../../features/dictionary/widgets/dict_lookup_notice.dart';
import '../../../features/dictionary/widgets/dictionary_screen.dart';
import '../../../features/word_lookup/services/word_insight_service.dart';
import '../../../features/mascot/mascot_controller.dart';
import '../../../features/mascot/mascot_tutor.dart';
import '../../../features/mascot/widgets/mascot_chat_sheet.dart';
import '../../../screens/ai_chat/ai_chat_screen.dart';
import '../../../features/grammar/services/grammar_analysis_service.dart';
import '../../../features/grammar/widgets/structure_section.dart';
import '../../../features/word_lookup/widgets/word_pronunciation_row.dart';
import '../../../features/vocab_image/vocab_image_picker.dart';
import '../../../models/vocab_context.dart';
import '../../../models/word_analysis.dart';
import '../../../features/grammar/models/grammar_category.dart';
import '../../../providers/text_provider.dart';
import '../../../providers/vocabulary_provider.dart';
import '../../../services/ipa_resolver.dart';
import '../../../widgets/ipa_source_chip.dart';
import '../../../widgets/selection_save_sheet.dart';
import '../../../widgets/vocab_quick_save_sheet.dart';
import '../../../models/vocabulary_type.dart';
import '../../../widgets/unified_knowledge_sheet.dart';
import '../controllers/read_mode_controller.dart';
import '../../../core/theme/tab_palette.dart';
import '../../../core/navigation/shell_navigation_request.dart';
import '../../understand_mode/understand_provider.dart';
void _openFullSave(
  BuildContext context, {
  required String text,
  required int lineIndex,
  int? startOffset,
  int? endOffset,
}) {
  final tp = context.read<TextProvider>();
  final title = tp.currentDocument?.title ?? 'Đọc';
  final lineContent = lineIndex < tp.lines.length
      ? tp.lines[lineIndex].content
      : text;
  SelectionSaveSheet.show(
    context,
    text: text,
    sourceLabel: title,
    contextBuilder: (sample) => VocabContext.fromStory(
      storyTitle: title,
      lineIndex: lineIndex,
      surroundingText: lineContent,
      sourceRef: tp.contextSourceRefForLine(lineIndex),
      sourceRefType: tp.currentContextSourceRefType,
      anchorText: sample,
      textStartOffset: startOffset,
      textEndOffset: endOffset,
    ),
  );
}

class WordActionsSheet {
  WordActionsSheet._();

  static void show(
    BuildContext context,
    AnalyzedWord word,
    int lineIndex,
    int wordIndex, {
    List<DictEntry> initialDictionaryEntries = const <DictEntry>[],
    DictLookupReport? initialDictionaryReport,
  }) {
    SafeHaptics.mediumImpact();
    ReadModeController? readController;
    try {
      readController = Provider.of<ReadModeController>(context, listen: false);
    } catch (_) {
      readController = null;
    }
    readController?.setWordSheetOpen(true);

    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetContext) => AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
        ),
        child: SafeArea(
          top: false,
          child: FractionallySizedBox(
            heightFactor: 0.88,
            child: _WordActionsContent(
              word: word,
              lineIndex: lineIndex,
              wordIndex: wordIndex,
              initialDictionaryEntries: initialDictionaryEntries,
              initialDictionaryReport: initialDictionaryReport,
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      readController?.setWordSheetOpen(false);
    });
  }
}

class _WordActionsContent extends StatefulWidget {
  final AnalyzedWord word;
  final int lineIndex;
  final int wordIndex;
  final List<DictEntry> initialDictionaryEntries;
  final DictLookupReport? initialDictionaryReport;

  const _WordActionsContent({
    required this.word,
    required this.lineIndex,
    required this.wordIndex,
    this.initialDictionaryEntries = const <DictEntry>[],
    this.initialDictionaryReport,
  });

  @override
  State<_WordActionsContent> createState() => _WordActionsContentState();
}

class _WordActionsContentState extends State<_WordActionsContent> {
  List<DictEntry> _dictEntries = [];
  bool _dictLoading = true;
  DictLookupReport? _dictReport;

  /// IPA từ phân tích / dữ liệu đã có của AnalyzedWord (nguồn không rõ).
  String? get _ownIpa {
    final v = widget.word.phonetic?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  /// IPA pre-resolve từ kết quả MDX đang hiển thị (READ-IPA-002):
  /// DictEntry.phonetic hợp lệ → không có thì trích từ definition.
  String? get _dictIpa {
    for (final e in _dictEntries.take(5)) {
      final p = e.phonetic;
      if (p != null && IpaValidator.looksLikeIpa(p)) {
        final n = IpaValidator.normalize(p);
        if (n != null) return n;
      }
      final x = IpaDefinitionExtractor.extract(e.plainDefinition);
      if (x != null) return x;
    }
    return null;
  }


  @override
  void initState() {
    super.initState();
    _dictEntries = List<DictEntry>.of(widget.initialDictionaryEntries);
    _dictReport = widget.initialDictionaryReport;
    _lookupDict();
  }

  Future<void> _lookupDict() async {
    try {
      final report = await DictionaryService.instance.lookupWithReport(
        WordInsightService.normalizeWord(widget.word.word),
      );
      final entries = report.entries;
      if (mounted) {
        setState(() {
          _dictEntries = mergeDictionaryEntrySnapshots(_dictEntries, entries);
          _dictReport = report;
          _dictLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _dictLoading = false);
    }
  }

  ({int start, int end})? _resolveAnchorRange(String lineText) {
    if (lineText.trim().isEmpty) return null;
    final tokens = GrammarAnalysisService.instance.analyzeLine(lineText).tokens;
    final target = _cleanForAnchor(widget.word.word);
    if (widget.wordIndex >= 0 && widget.wordIndex < tokens.length) {
      final token = tokens[widget.wordIndex];
      final clean = _cleanForAnchor(token.surface);
      if (target.isEmpty || clean == target || token.surface == widget.word.word) {
        return (start: token.startOffset, end: token.endOffset);
      }
    }

    var seen = -1;
    for (final token in tokens) {
      final clean = _cleanForAnchor(token.surface);
      if (clean != target) continue;
      seen++;
      if (seen == widget.wordIndex || widget.wordIndex >= tokens.length) {
        return (start: token.startOffset, end: token.endOffset);
      }
    }

    final idx = lineText.toLowerCase().indexOf(widget.word.word.toLowerCase());
    if (idx >= 0) return (start: idx, end: idx + widget.word.word.length);
    return null;
  }

  String _cleanForAnchor(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r"^[^\p{L}\p{N}']+|[^\p{L}\p{N}']+$", unicode: true), '')
      .trim();

  @override
  Widget build(BuildContext context) {
    final tp = context.read<TextProvider>();
    final category = grammarCategoryForWord(widget.word);
    final grammarColor = tp.activeGrammarPalette.styleFor(category).color;
    final existingWord =
        context.read<VocabularyProvider>().findByWord(widget.word.word);

    String? bestMeaning = widget.word.meaning;
    for (final entry in _dictEntries) {
      final meaning = entry.compactDefinition.trim();
      if (meaning.isNotEmpty) {
        bestMeaning = meaning;
        break;
      }
    }
    final ownIpa = _ownIpa;
    final dictIpa = ownIpa == null ? _dictIpa : null;
    final shownIpa = ownIpa ?? dictIpa;
    final lineText = widget.lineIndex < tp.lines.length
        ? tp.lines[widget.lineIndex].content
        : widget.word.word;
    final anchorRange = _resolveAnchorRange(lineText);

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ===== DRAG HANDLE =====
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // ===== WORD HEADER =====
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: grammarColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: grammarColor.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  widget.word.word,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: grammarColor,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _Badge(
                          label: category.labelVi,
                          color: grammarColor,
                        ),
                        _Badge(
                          label: widget.word.cefrLevel.shortLabel,
                          color: widget.word.cefrLevel.color,
                        ),
                        if (widget.word.userDifficulty != null)
                          _Badge(
                            label: widget.word.userDifficulty!.label,
                            color: widget.word.userDifficulty!.color,
                          ),
                      ],
                    ),
                    if (bestMeaning != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        bestMeaning,
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 14,
                          height: 1.3,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              // PRON-002: thay "ngôn" một nút loa TTS bằng MỘT affordance phát
              // âm dùng chung — [▶ nguồn theo policy] + [🎧 YouGlish] (WebView
              // chỉ được dựng khi bấm 🎧 / khi policy ra YouGlish). Hành vi TTS
              // cũ giữ nguyên: `tp.speak(word)` không lineIndex.
              WordPronunciationRow(
                word: widget.word.word,
                mode: WordPronunciationRowMode.compact,
                buttonKey: const Key('word_actions_pronunciation_row'),
              ),
            ],
          ),

          if (anchorRange != null)
            StructureSection(
              lineText: lineText,
              anchorStart: anchorRange.start,
              anchorEnd: anchorRange.end,
            ),

          const SizedBox(height: 24),

          // ===== DICTIONARY RESULTS (MDX) =====
          if (_dictEntries.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: TabPalette.read.color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: TabPalette.read.color.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.menu_book,
                          size: 14, color: TabPalette.read.color),
                      const SizedBox(width: 6),
                      Text(
                        context.uiText(
                            'Từ điển MDX (${_dictEntries.length} kết quả)'),
                        style: TextStyle(
                          color: TabPalette.read.color,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...(_dictEntries.take(3).map((e) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          e.compactDefinition,
                          style: TextStyle(
                            color: Colors.grey[300],
                            fontSize: 13,
                            height: 1.4,
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ))),
                  TextButton.icon(
                    onPressed: () => DictEntryDetailSheet.show(
                      context,
                      word: widget.word.word,
                      entries: _dictEntries,
                      lookupReport: _dictReport,
                      ipa: shownIpa,
                      meaning: bestMeaning,
                    ),
                    icon: const Icon(Icons.menu_book, size: 16),
                    label: Text(context.uiText('Xem từ điển đầy đủ')),
                  ),
                  if (_dictEntries.length > 3)
                    Text(
                      context.uiText(
                          '+ ${_dictEntries.length - 3} kết quả khác...'),
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                ],
              ),
            ),
          ] else if (_dictLoading)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '\u0110ang tra t\u1EEB \u0111i\u1EC3n...',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  ),
                ],
              ),
            ),

          if (_dictReport != null) DictLookupNotice(report: _dictReport!,
            onOpenDictionary: () => DictionaryScreen.open(context,
              query: WordInsightService.normalizeWord(widget.word.word), source: 'read')),

          // ===== PHONETIC / EXAMPLE =====
          if (shownIpa != null || widget.word.example != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (shownIpa != null) ...[
                    Row(
                      children: [
                        Icon(Icons.record_voice_over,
                            size: 14, color: Colors.grey[500]),
                        const SizedBox(width: 6),
                        Text(
                          shownIpa,
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 14,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        if (dictIpa != null) ...[
                          const SizedBox(width: 6),
                          const IpaSourceChip(source: 'mdx'),
                        ],
                      ],
                    ),
                  ],
                  if (shownIpa != null &&
                      widget.word.example != null)
                    const SizedBox(height: 8),
                  if (widget.word.example != null) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.format_quote,
                            size: 14, color: Colors.grey[500]),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            widget.word.example!,
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

          if (existingWord != null) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  UnifiedKnowledgeSheet.show(context, word: existingWord);
                },
                icon: const Icon(Icons.hub_outlined, size: 18),
                label: const Text('M\u1EDF h\u1ED3 s\u01A1 tri th\u1EE9c h\u1EE3p nh\u1EA5t'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.success,
                  side: BorderSide(
                    color: AppColors.success.withValues(alpha: 0.35),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],

          // ===== MASCOT-007 — Gia sư: giải thích từ ĐANG MỞ qua Sara =====
          // (PLAN-053 §6.2): khối trích nguồn (từ + nghĩa gợi ý + câu chứa +
          // tiêu đề tài liệu) xếp hàng vào controller — lượt đầu tiên đi kèm;
          // giải thích trích đúng nguồn đang mở, hỏi ngược không làm hộ.
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                final word = widget.word.word;
                context.read<MascotController>().queueTutorBlock(
                      buildMascotTutorExplainBlock(
                        word: word,
                        meaningHint: bestMeaning,
                        sentence: lineText,
                        sourceTitle: tp.currentDocument?.title,
                      ),
                    );
                Navigator.pop(context);
                showMascotChatSheet(
                  context,
                  onOpenPalette: () {},
                  onOpenFullChat: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AiChatScreen()),
                    );
                  },
                  onHideBubble: () {},
                  initialQuestion:
                      context.uiText('Giải thích từ «{w}» giúp mình')
                          .replaceAll('{w}', word),
                );
              },
              icon: const Icon(Icons.eco_outlined, size: 18),
              label: Text(context.uiText('Hỏi Sara giải thích từ này')),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF53D6BD),
                side: BorderSide(
                  color: const Color(0xFF53D6BD).withValues(alpha: 0.35),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // ===== PLAN-063 (P2.2) · «Mở ở Hiểu — câu này» =====
          // Tab Đọc sơ sơ: ở đây chỉ giữ công tắc hiển thị (màu chữ, IPA).
          // Việc MỔ XẺ câu (cấu trúc, ngữ pháp, IPA từng từ) thuộc Tab Hiểu,
          // nên nút này đặt neo đúng dòng rồi nhờ shell đổi tab. Dùng lại hai
          // thứ đã có — `UnderstandProvider.requestInspectorAt` và kênh
          // `ShellNavigationRequest` — không mở thêm cơ chế mới.
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                final understand = context.read<UnderstandProvider>();
                final targetLine = widget.lineIndex;
                Navigator.pop(context);
                understand.requestInspectorAt(targetLine);
                ShellNavigationRequest.openUnderstand();
              },
              icon: const Icon(Icons.biotech_rounded, size: 18),
              label: Text(context.uiText('Mở ở Hiểu — câu này')),
              style: OutlinedButton.styleFrom(
                foregroundColor: TabPalette.understand.color,
                side: BorderSide(
                  color: TabPalette.understand.color.withValues(alpha: 0.38),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // ===== DIFFICULTY MARKING =====
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '\u0110\u00E1nh d\u1EA5u \u0111\u1ED9 kh\u00F3:',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(height: 12),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: DifficultyLevel.values.map((level) {
              final isSelected = widget.word.userDifficulty == level;
              return GestureDetector(
                onTap: () {
                  SafeHaptics.selectionClick();
                  tp.markWordDifficulty(
                      widget.lineIndex, widget.wordIndex, level);
                  Navigator.pop(context);

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          Icon(Icons.check_circle,
                              color: level.color, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            '"${widget.word.word}" \u2192 ${context.uiText(level.label)} (${level.repeatCount}x)',
                          ),
                        ],
                      ),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: const Color(0xFF2A2A3E),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? level.color
                        : level.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: level.color.withValues(
                        alpha: isSelected ? 1.0 : 0.4,
                      ),
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        level.label,
                        style: TextStyle(
                          color: isSelected ? Colors.white : level.color,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        context.uiText('${level.repeatCount}x l\u1EB7p'),
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white70
                              : level.color.withValues(alpha: 0.7),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 20),

          // ===== IMAGE PICKER =====
          if (existingWord != null) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'H\u00ECnh \u1EA3nh ghi nh\u1EDD:',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: VocabImagePicker(
                wordId: existingWord.id,
                // Từ khóa mặc định cho tab "Trên mạng" (IMG-WEB-001).
                word: existingWord.word,
                meaning: existingWord.meaning,
                currentImageUrl: existingWord.imageUrl,
                onImageChanged: (path) {},
                size: 140,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Ch\u1EA5m \u0111\u1EC3 ch\u1ECDn \u00B7 Gi\u1EE5 \u0111\u1EC3 x\u00F3a',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 11,
                fontStyle: FontStyle.italic,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
          ],

          // ===== QUICK ACTIONS =====
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(
                        ClipboardData(text: widget.word.word));
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('\uD83D\uDCCB \u0110\u00E3 sao ch\u00E9p!'),
                        behavior: SnackBarBehavior.floating,
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Sao ch\u00E9p'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.grey[300],
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.15),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SaveToWordlistButton(
                  word: widget.word,
                  lineIndex: widget.lineIndex,
                  dictIpa: _dictIpa,
                  onSaved: () => Navigator.pop(context),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                final selected = context.read<TextProvider>().selectedTextInfo;
                final sameSelectedWord = selected != null &&
                    selected.lineIndex == widget.lineIndex &&
                    normalizeVocabKey(selected.text) ==
                        normalizeVocabKey(widget.word.word);
                _openFullSave(
                  context,
                  text: widget.word.word,
                  lineIndex: widget.lineIndex,
                  startOffset: sameSelectedWord ? selected!.startOffset : null,
                  endOffset: sameSelectedWord ? selected!.endOffset : null,
                );
              },
              icon: const Icon(Icons.library_add_check, size: 18),
              label: const Text('L\u01B0u \u0111\u1EA7y \u0111\u1EE7 (ch\u1EE7 \u0111\u1EC1 \u00B7 ng\u00F4n ng\u1EEF)'),
              style: OutlinedButton.styleFrom(
                foregroundColor: TabPalette.read.color,
                side: BorderSide(
                  color: TabPalette.read.color.withValues(alpha: 0.45),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                final line = widget.lineIndex < tp.lines.length
                    ? tp.lines[widget.lineIndex].content
                    : widget.word.word;
                _openFullSave(
                  context,
                  text: line,
                  lineIndex: widget.lineIndex,
                  startOffset: 0,
                  endOffset: line.length,
                );
              },
              icon: const Icon(Icons.playlist_add, size: 18),
              label: const Text('L\u01B0u c\u1EA3 d\u00F2ng (nh\u01B0 ch\u1EBF \u0111\u1ED9 kh\u00F4ng m\u00E0u)'),
              style: OutlinedButton.styleFrom(
                foregroundColor: TabPalette.read.color,
                side: BorderSide(
                  color: TabPalette.read.color.withValues(alpha: 0.45),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // ===== WORD STATS =====
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _StatItem(
                  label: 'Xu\u1EA5t hi\u1EC7n',
                  value: '${widget.word.frequency ?? 1}x',
                  icon: Icons.repeat,
                ),
                Container(
                  width: 1,
                  height: 24,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
                _StatItem(
                  label: 'D\u00F2ng',
                  value: '${widget.lineIndex + 1}',
                  icon: Icons.format_list_numbered,
                ),
                Container(
                  width: 1,
                  height: 24,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
                _StatItem(
                  label: 'K\u00FD t\u1EF1',
                  value: '${widget.word.word.length}',
                  icon: Icons.text_fields,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ===== REUSABLE BADGE WIDGET =====
class _Badge extends StatelessWidget {
  final String label;
  final Color color;

  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withValues(alpha: 0.3),
          width: 0.5,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ===== STAT ITEM WIDGET =====
class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _StatItem({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: Colors.grey[500]),
            const SizedBox(width: 4),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(color: Colors.grey[600], fontSize: 11),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// SAVE TO WORDLIST BUTTON
// ═══════════════════════════════════════════════════════════════

class _SaveToWordlistButton extends StatefulWidget {
  final AnalyzedWord word;
  final int lineIndex;

  /// IPA pre-resolve từ MDX (READ-IPA-002) — cha (_WordActionsContent)
  /// đã tra từ điển; button chỉ ưu tiên [AnalyzedWord.phonetic] trước.
  final String? dictIpa;
  final VoidCallback onSaved;

  const _SaveToWordlistButton({
    required this.word,
    required this.lineIndex,
    this.dictIpa,
    required this.onSaved,
  });

  @override
  State<_SaveToWordlistButton> createState() =>
      _SaveToWordlistButtonState();
}

class _SaveToWordlistButtonState extends State<_SaveToWordlistButton> {
  bool _showMeaningInput = false;
  final _meaningCtrl = TextEditingController();

  @override
  void dispose() {
    _meaningCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vocabProvider = context.read<VocabularyProvider>();
    final alreadyExists = vocabProvider.hasWord(widget.word.word);

    if (alreadyExists) {
      return _buildExistsButton(vocabProvider);
    }

    if (_showMeaningInput) {
      return _buildMeaningInput(vocabProvider);
    }

    return _buildSaveButton(vocabProvider);
  }

  Widget _buildSaveButton(VocabularyProvider vocabProvider) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _openSaveSheet(vocabProvider),
            icon: const Icon(Icons.bolt, size: 16),
            label: const Text('L\u01B0u nhanh'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.success,
              side: const BorderSide(
                  color: AppColors.success, width: 0.8),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () =>
                setState(() => _showMeaningInput = true),
            icon: const Icon(Icons.edit_note, size: 16),
            label: const Text('+ Ngh\u0129a'),
            style: OutlinedButton.styleFrom(
              foregroundColor: TabPalette.read.color,
              side: BorderSide(
                  color: TabPalette.read.color, width: 0.8),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMeaningInput(VocabularyProvider vocabProvider) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 340;
        final actions = [
          GestureDetector(
            onTap: () => _saveWithMeaning(vocabProvider),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: TabPalette.read.color,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.check,
                  color: Colors.white, size: 18),
            ),
          ),
          GestureDetector(
            onTap: () =>
                setState(() => _showMeaningInput = false),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.close,
                  color: Colors.grey, size: 18),
            ),
          ),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (compact) ...[
              TextField(
                controller: _meaningCtrl,
                autofocus: true,
                style: const TextStyle(
                    color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: context.uiText(
                      'Nh\u1EADp ngh\u0129a ti\u1EBFng Vi\u1EC7t...'),
                  hintStyle: TextStyle(
                      color: Colors.grey[600], fontSize: 12),
                  filled: true,
                  fillColor:
                      Colors.white.withValues(alpha: 0.05),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(
                        color: TabPalette.read.color, width: 1.5),
                  ),
                ),
                onSubmitted: (_) =>
                    _saveWithMeaning(vocabProvider),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  actions[0],
                  const SizedBox(width: 4),
                  actions[1],
                ],
              ),
            ] else
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _meaningCtrl,
                      autofocus: true,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: context.uiText(
                            'Nh\u1EADp ngh\u0129a ti\u1EBFng Vi\u1EC7t...'),
                        hintStyle: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12),
                        filled: true,
                        fillColor: Colors.white
                            .withValues(alpha: 0.05),
                        isDense: true,
                        contentPadding:
                            const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(10),
                          borderSide: BorderSide(
                              color: TabPalette.read.color,
                              width: 1.5),
                        ),
                      ),
                      onSubmitted: (_) =>
                          _saveWithMeaning(vocabProvider),
                    ),
                  ),
                  const SizedBox(width: 8),
                  actions[0],
                  const SizedBox(width: 4),
                  actions[1],
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _buildExistsButton(VocabularyProvider vocabProvider) {
    return OutlinedButton.icon(
      onPressed: () => _openSaveSheet(vocabProvider),
      icon: const Icon(Icons.add_location_alt, size: 16),
      label: Text(context.uiText('Lưu kèm thông tin')),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.warning,
        side: const BorderSide(
            color: AppColors.warning, width: 0.8),
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  /// IPA đã có từ AnalyzedWord (nguồn không rõ) — trim, rỗng → null.
  String? get _ownIpa {
    final v = widget.word.phonetic?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  Future<void> _openSaveSheet(
    VocabularyProvider vocabProvider, {
    String? meaningOverride,
  }) async {
    final tp = context.read<TextProvider>();
    final ctx = _buildContext(tp);
    final existing = vocabProvider.resolveSurfaceForm(widget.word.word);
    final ownIpa = _ownIpa;
    final ipa = existing?.phonetic ?? ownIpa ?? widget.dictIpa;
    final initialMeaning = (meaningOverride ?? '').trim().isNotEmpty
        ? meaningOverride!.trim()
        : existing?.meaning ?? widget.word.meaning ?? '';
    final details = await VocabQuickSaveSheet.show(
      context,
      word: widget.word.word,
      meaning: initialMeaning,
      phonetic: ipa ?? '',
      example: existing?.example ?? ctx.surroundingText,
      sourceContext: ctx.surroundingText,
      initialType: existing?.vocabType,
    );
    if (details == null || !mounted) return;

    final savedEntry = vocabProvider.addWithAutoClassify(
      text: widget.word.word,
      canonicalText: details.canonicalText,
      forceType: details.type,
      applyTypeToExisting: details.applyTypeToExisting,
      forceIndependent: details.type != VocabularyType.word,
      meaning: details.meaning,
      phonetic: details.phonetic.trim().isEmpty ? null : details.phonetic.trim(),
      phoneticSource: details.phonetic.trim().isEmpty
          ? null
          : (ownIpa == null && ipa != null ? 'mdx' : 'user'),
      context: ctx,
    );
    // VOCAB-IMG-002: lưu ảnh người dùng chọn trong sheet (xem Cabin).
    if ((details.imageUrl ?? '').isNotEmpty) {
      vocabProvider.updateImageUrl(savedEntry.id, details.imageUrl);
    }

    tp.saveWord(widget.word);
    widget.onSaved();
    _showSavedSnack(context, widget.word.word);
  }

  void _saveWithMeaning(VocabularyProvider vocabProvider) {
    _openSaveSheet(vocabProvider, meaningOverride: _meaningCtrl.text.trim());
  }

  VocabContext _buildContext(TextProvider tp) {
    final title =
        tp.currentDocument?.title ?? 'Text Studio';
    final lineContent =
        widget.lineIndex < tp.lines.length
            ? tp.lines[widget.lineIndex].content
            : widget.word.word;
    final selectedInfo = tp.selectedTextInfo;
    // Cùng khoá chuẩn hoá với TextProvider.markWordDifficulty — hai đường cùng
    // quyết định "gắn anchor theo selection" phải đồng ý với nhau.
    final selectedNormalized =
        selectedInfo == null ? '' : normalizeVocabKey(selectedInfo.text);
    final wordNormalized = normalizeVocabKey(widget.word.word);
    final useSelectionAnchor = selectedInfo != null &&
        selectedInfo.lineIndex == widget.lineIndex &&
        selectedNormalized == wordNormalized;

    return VocabContext.fromStory(
      storyTitle: title,
      lineIndex: widget.lineIndex,
      surroundingText: lineContent,
      sourceRef: tp.contextSourceRefForLine(widget.lineIndex),
      sourceRefType: tp.currentContextSourceRefType,
      anchorText: widget.word.word,
      textStartOffset: useSelectionAnchor
          ? selectedInfo.startOffset
          : null,
      textEndOffset: useSelectionAnchor
          ? selectedInfo.endOffset
          : null,
    );
  }

  static void _showSavedSnack(
      BuildContext context, String word) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.bookmark_added,
                color: AppColors.success, size: 18),
            const SizedBox(width: 8),
            Text(context.uiText(
                '"$word" \u0111\u00E3 l\u01B0u v\u00E0o Wordlist')),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF2A2A3E),
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

// lib/screens/understand_mode/widgets/inline_sentence_inspector.dart
//
// ADR-0069 (D5) · PLAN-063 (P2.1 — UNDERSTAND-INSPECTOR-P2):
// Ngăn «Giải phẫu câu tại chỗ» (Inline Sentence Inspector) chuẩn Apple HIG
// Calm Bento neo ngay trong không gian Tab Hiểu:
//   1. Từ & Cụm : Chạm từ bất kỳ để xem nghĩa + IPA tức thì (không màn chắn
//                 modal) và gieo 1 chạm vào Vườn Nhớ kèm đoạn cắt âm thanh gốc
//                 `[audioStart..audioEnd]` + neo nguồn (Quy tắc vàng #3).
//   2. Ngữ pháp : Tích hợp `StructureSection` + `GrammarAnalysisService` từ
//                 `features/grammar` theo đúng từ đang chọn trong câu.
//   3. Hỏi Sara : Trả lời giải thích ngữ nghĩa – ngữ pháp trực tiếp tại chỗ
//                 không chuyển màn hình, kèm lối mở hội thoại đầy đủ khi cần.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:provider/provider.dart';

import '../../../features/grammar/models/grammar_category.dart';
import '../../../features/grammar/services/grammar_analysis_service.dart';
import 'understand_deep_sections.dart';
import '../../../features/grammar/widgets/structure_section.dart';
import '../../../features/tts/tts_service.dart';
import '../../../features/word_lookup/services/word_insight_service.dart';
import '../../../models/vocab_context.dart';
import '../../memory_mode/controllers/memory_controller.dart';
import '../../memory_mode/memory_provider.dart';
import '../../memory_mode/models/memory_context_audio_logic.dart';
import '../models/sentence_inspector_logic.dart';

class InlineSentenceInspector extends StatefulWidget {
  const InlineSentenceInspector({
    super.key,
    required this.sentence,
    required this.onClose,
    this.onPlaySentence,
    this.onPreviousSentence,
    this.onNextSentence,
    this.onOpenFullAiCoach,
    this.maxHeight,
    this.wordResolver,
    this.sentenceAnalyzer,
  });

  /// Seam tĩnh phục vụ kiểm thử tích hợp của `UnderstandModeScreen`.
  static Future<WordInsight> Function(String word)? wordResolverOverride;
  static Future<AiAnalysis> Function(String sentence)? sentenceAnalyzerOverride;

  final UnderstandInspectedSentence sentence;
  final VoidCallback onClose;
  final VoidCallback? onPlaySentence;
  final VoidCallback? onPreviousSentence;
  final VoidCallback? onNextSentence;
  final VoidCallback? onOpenFullAiCoach;

  /// Giới hạn chiều cao theo viewport thực tế của vùng lời thoại để không đẩy
  /// hoặc che khuất thanh điều khiển đáy trên màn hình nhỏ.
  final double? maxHeight;

  /// Seam cho kiểm thử widget định hướng tra từ / phân tích câu không chạm mạng.
  final Future<WordInsight> Function(String word)? wordResolver;
  final Future<AiAnalysis> Function(String sentence)? sentenceAnalyzer;

  @override
  State<InlineSentenceInspector> createState() =>
      _InlineSentenceInspectorState();
}

class _InlineSentenceInspectorState extends State<InlineSentenceInspector> {
  SentenceInspectorTab _activeTab = SentenceInspectorTab.words;
  late List<SentenceWordSpan> _wordSpans;
  int _selectedWordIndex = -1;

  WordInsight? _wordInsight;
  bool _loadingWord = false;
  int _wordRequestToken = 0;

  AiAnalysis? _saraAnalysis;
  bool _loadingSara = false;
  String? _saraAnalyzedText;

  @override
  void initState() {
    super.initState();
    _syncSentence(resetTab: false);
  }

  @override
  void didUpdateWidget(covariant InlineSentenceInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sentence.text != widget.sentence.text ||
        oldWidget.sentence.index != widget.sentence.index) {
      _syncSentence(resetTab: false);
    }
  }

  void _syncSentence({required bool resetTab}) {
    _wordSpans = tokenizeInspectableWords(widget.sentence.text);
    _selectedWordIndex = -1;
    _wordInsight = null;
    _loadingWord = false;
    _wordRequestToken++;
    if (_saraAnalyzedText != widget.sentence.text) {
      _saraAnalysis = null;
      _loadingSara = false;
    }
    if (resetTab) {
      _activeTab = SentenceInspectorTab.words;
    }
  }

  Future<void> _lookupWordAt(int index) async {
    if (index < 0 || index >= _wordSpans.length) return;
    final rawWord = _wordSpans[index].surface;
    final token = ++_wordRequestToken;
    setState(() {
      _selectedWordIndex = index;
      _loadingWord = true;
    });

    final customResolver =
        widget.wordResolver ?? InlineSentenceInspector.wordResolverOverride;
    if (customResolver != null) {
      final result = await customResolver(rawWord);
      if (!mounted || token != _wordRequestToken) return;
      setState(() {
        _wordInsight = result;
        _loadingWord = false;
      });
      return;
    }

    final service = WordInsightService();
    final local = await service.resolveLocal(rawWord);
    if (!mounted || token != _wordRequestToken) return;
    setState(() {
      _wordInsight = local;
      if (local.hasMeaning && local.hasIpa) {
        _loadingWord = false;
      }
    });

    final full = await service.resolve(rawWord);
    if (!mounted || token != _wordRequestToken) return;
    setState(() {
      _wordInsight = full;
      _loadingWord = false;
    });
  }

  Future<void> _askSaraInline() async {
    if (_loadingSara) return;
    final targetText = widget.sentence.text.trim();
    if (targetText.isEmpty) return;

    setState(() {
      _loadingSara = true;
      _saraAnalyzedText = targetText;
    });

    try {
      final analyzer = widget.sentenceAnalyzer ??
          InlineSentenceInspector.sentenceAnalyzerOverride;
      final analysis = analyzer != null
          ? await analyzer(targetText)
          : await AiServiceFacade().analyzeSentenceWithResult(targetText);
      if (!mounted || widget.sentence.text.trim() != targetText) return;
      setState(() {
        _saraAnalysis = analysis;
        _loadingSara = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saraAnalysis = AiAnalysis.fallback(
          targetText,
          errorReason: '$e',
          analysisType: AiAnalysisType.sentenceParse,
        );
        _loadingSara = false;
      });
    }
  }

  MemoryController _resolveMemoryController(BuildContext context) {
    return Provider.of<MemoryController?>(context, listen: false) ??
        MemoryProvider.controller;
  }

  VocabContext _buildSourceContext({String? anchorText, int? start, int? end}) {
    final s = widget.sentence;
    if (s.hasAudioClip) {
      return VocabContext.fromAudioClip(
        audioPath: s.audioPath!,
        sourceTitle: s.sourceTitle,
        start: s.audioStart,
        end: s.audioEnd,
        surroundingText: s.text,
        lineIndex: s.sourceLineIndex ?? s.index,
        anchorText: anchorText,
        textStartOffset: start,
        textEndOffset: end,
      );
    }
    return VocabContext.fromStory(
      storyTitle: (s.sourceTitle ?? '').trim().isNotEmpty
          ? s.sourceTitle!.trim()
          : 'Tab Hiểu',
      lineIndex: s.sourceLineIndex ?? s.index,
      surroundingText: s.text,
      sourceRef: s.sourceRef,
      sourceRefType: s.sourceRefType,
      anchorText: anchorText,
      textStartOffset: start,
      textEndOffset: end,
    );
  }

  void _plantSelectedWord(BuildContext context) {
    if (_selectedWordIndex < 0 || _selectedWordIndex >= _wordSpans.length) {
      return;
    }
    final span = _wordSpans[_selectedWordIndex];
    final insight = _wordInsight;
    final s = widget.sentence;
    final controller = _resolveMemoryController(context);
    HapticFeedback.mediumImpact();

    controller.plantOrEnrichWord(
      word: span.surface,
      meaning: insight?.meaning,
      phonetic: insight?.ipa,
      example: insight?.example,
      context: s.text,
      audioPath: s.audioPath,
      audioStart: s.audioStart,
      audioEnd: s.audioEnd,
      wordType: insight?.partOfSpeech,
      sourceFile: s.sourceTitle ?? s.sourceRef,
      sourceLine: s.sourceLineIndex ?? s.index,
      vocabContext: _buildSourceContext(
        anchorText: span.surface,
        start: span.startOffset,
        end: span.endOffset,
      ),
    );

    setState(() {});
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        content: Text(
          // THU-30 (quan sát 5): hai nút gieo trước đây cùng báo một câu
          // «Đã gieo vào Vườn Nhớ kèm ngữ cảnh câu» khiến chủ sở hữu tưởng
          // hai nút trùng chức năng. Phân biệt rõ: từ / cả câu.
          context.uiText('Đã gieo từ vào Vườn Nhớ kèm ngữ cảnh câu'),
        ),
      ),
    );
  }

  void _plantWholeSentence(BuildContext context) {
    final s = widget.sentence;
    if (s.text.trim().isEmpty) return;
    final controller = _resolveMemoryController(context);
    HapticFeedback.mediumImpact();

    controller.plantOrEnrichWord(
      word: s.text.trim(),
      meaning: s.translation,
      context: s.text.trim(),
      audioPath: s.audioPath,
      audioStart: s.audioStart,
      audioEnd: s.audioEnd,
      sourceFile: s.sourceTitle ?? s.sourceRef,
      sourceLine: s.sourceLineIndex ?? s.index,
      vocabContext: _buildSourceContext(anchorText: s.text.trim()),
    );

    setState(() {});
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        content: Text(
          // THU-30 (quan sát 5): thông báo riêng cho nút «Gieo cả câu» —
          // khác với thông báo gieo từ để hai nút không bị nhìn như trùng.
          context.uiText('Đã gieo cả câu vào Vườn Nhớ kèm ngữ cảnh'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final maxInspectorHeight = widget.maxHeight ??
        math.min(256.0, math.max(180.0, screenHeight * 0.36));
    final s = widget.sentence;
    final clipLabel = formatAudioClipRange(s.audioStart, s.audioEnd);

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxInspectorHeight),
        child: Material(
          key: const Key('understand-inline-inspector'),
          color: AppSurfaceTone.elevated,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: AppColors.accentUnderstand.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Thanh tiêu đề gọn (44pt touch targets) ──
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 2),
            child: Row(
              children: [
                Icon(
                  Icons.biotech_rounded,
                  size: 16,
                  color: AppColors.accentUnderstand,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    clipLabel != null
                        ? '${context.uiText('Giải phẫu câu')} ${s.index + 1}/${s.totalCount} · $clipLabel'
                        : '${context.uiText('Giải phẫu câu')} ${s.index + 1}/${s.totalCount}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (widget.onPreviousSentence != null ||
                    widget.onNextSentence != null) ...[
                  IconButton(
                    key: const Key('understand-inspector-prev'),
                    tooltip: context.uiText('Câu trước'),
                    onPressed: widget.onPreviousSentence,
                    icon: const Icon(Icons.chevron_left_rounded, size: 20),
                    color: Colors.white70,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40),
                  ),
                  IconButton(
                    key: const Key('understand-inspector-next'),
                    tooltip: context.uiText('Câu kế tiếp'),
                    onPressed: widget.onNextSentence,
                    icon: const Icon(Icons.chevron_right_rounded, size: 20),
                    color: Colors.white70,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40),
                  ),
                ],
                if (widget.onPlaySentence != null)
                  IconButton(
                    key: const Key('understand-inspector-play'),
                    tooltip: context.uiText(
                      s.hasAudioClip ? 'Nghe câu gốc' : 'Nghe phát âm',
                    ),
                    onPressed: widget.onPlaySentence,
                    icon: Icon(
                      s.hasAudioClip
                          ? Icons.graphic_eq_rounded
                          : Icons.volume_up_rounded,
                      size: 18,
                    ),
                    color: AppColors.accentUnderstand,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40),
                  ),
                IconButton(
                  key: const Key('understand-inspector-close'),
                  tooltip: context.uiText('Đóng'),
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  color: Colors.white54,
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 40, minHeight: 40),
                ),
              ],
            ),
          ),

          // ── Thanh chuyển 3 ngăn: Từ & Cụm | Ngữ pháp | Hỏi Sara ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  _buildModeSegment(
                    segmentKey: const Key('understand-inspector-mode-words'),
                    tab: SentenceInspectorTab.words,
                    icon: Icons.touch_app_rounded,
                    label: 'Từ & Cụm',
                  ),
                  _buildModeSegment(
                    segmentKey: const Key('understand-inspector-mode-grammar'),
                    tab: SentenceInspectorTab.grammar,
                    icon: Icons.account_tree_outlined,
                    label: 'Ngữ pháp',
                  ),
                  _buildModeSegment(
                    segmentKey: const Key('understand-inspector-mode-sara'),
                    tab: SentenceInspectorTab.sara,
                    icon: Icons.auto_awesome_rounded,
                    label: 'Hỏi Sara',
                  ),
                ],
              ),
            ),
          ),

          // ── Nội dung cuộn mượt theo ngăn đang chọn ──
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: switch (_activeTab) {
                SentenceInspectorTab.words => _buildWordsTab(context),
                SentenceInspectorTab.grammar => _buildGrammarTab(context),
                SentenceInspectorTab.sara => _buildSaraTab(context),
              },
            ),
          ),
        ],
      ),
        ),
      ),
    );
  }

  Widget _buildModeSegment({
    required Key segmentKey,
    required SentenceInspectorTab tab,
    required IconData icon,
    required String label,
  }) {
    final selected = _activeTab == tab;
    return Expanded(
      child: GestureDetector(
        key: segmentKey,
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _activeTab = tab);
          if (tab == SentenceInspectorTab.sara &&
              _saraAnalysis == null &&
              !_loadingSara) {
            unawaited(_askSaraInline());
          }
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.accentUnderstand.withValues(alpha: 0.22)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 13,
                  color: selected ? AppColors.accentUnderstand : Colors.white60,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? Colors.white : Colors.white70,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWordsTab(BuildContext context) {
    final controller = _resolveMemoryController(context);
    final selectedSpan = (_selectedWordIndex >= 0 &&
            _selectedWordIndex < _wordSpans.length)
        ? _wordSpans[_selectedWordIndex]
        : null;
    final wordAlreadyPlanted =
        selectedSpan != null && controller.hasWord(selectedSpan.surface);
    final sentenceAlreadyPlanted =
        controller.hasWord(widget.sentence.text.trim());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_wordSpans.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < _wordSpans.length; i++)
                _buildWordChip(i, _wordSpans[i]),
            ],
          )
        else
          Text(
            widget.sentence.text,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
        if ((widget.sentence.translation ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            widget.sentence.translation!,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ],
        if (selectedSpan != null) ...[
          const SizedBox(height: 8),
          Container(
            key: const Key('understand-inspector-word-card'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            selectedSpan.surface,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if ((_wordInsight?.ipa ?? '').trim().isNotEmpty)
                            Text(
                              _wordInsight!.ipa!,
                              style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          if ((_wordInsight?.partOfSpeech ?? '')
                              .trim()
                              .isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accentUnderstand
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                _wordInsight!.partOfSpeech!,
                                style: const TextStyle(
                                  color: AppColors.accentUnderstand,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const Key('understand-inspector-word-speak'),
                      tooltip: context.uiText('Nghe phát âm'),
                      onPressed: () {
                        unawaited(
                          TtsService().speak(
                            selectedSpan.surface,
                            language: 'auto',
                            matchVoiceLanguage: true,
                          ),
                        );
                      },
                      icon: const Icon(Icons.volume_up_rounded, size: 17),
                      color: Colors.white70,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 40, minHeight: 40),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                if (_loadingWord && !(_wordInsight?.hasMeaning ?? false))
                  const Text(
                    'Đang tra nghĩa từ...',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  )
                else
                  Text(
                    (_wordInsight?.meaning ?? '').trim().isNotEmpty
                        ? _wordInsight!.meaning!
                        : context.uiText('Chạm để lưu từ kèm câu ngữ cảnh'),
                    style: TextStyle(
                      color: (_wordInsight?.meaning ?? '').trim().isNotEmpty
                          ? const Color(0xFF81C784)
                          : Colors.white60,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    FilledButton.tonalIcon(
                      key: const Key('understand-inspector-plant-word'),
                      onPressed: () => _plantSelectedWord(context),
                      icon: Icon(
                        wordAlreadyPlanted
                            ? Icons.check_circle_rounded
                            : Icons.eco_rounded,
                        size: 15,
                      ),
                      label: Text(
                        wordAlreadyPlanted
                            ? 'Đã gieo vào Vườn'
                            : 'Gieo vào Vườn Nhớ',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            AppColors.accentRemember.withValues(alpha: 0.18),
                        foregroundColor: AppColors.accentRemember,
                        minimumSize: const Size(44, 36),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const Key('understand-inspector-plant-sentence'),
                      onPressed: () => _plantWholeSentence(context),
                      icon: Icon(
                        sentenceAlreadyPlanted
                            ? Icons.bookmark_added_rounded
                            : Icons.playlist_add_rounded,
                        size: 15,
                      ),
                      label: Text(
                        sentenceAlreadyPlanted
                            ? 'Đã lưu cả câu'
                            : 'Gieo cả câu',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: BorderSide(color: AppColors.borderSubtle),
                        minimumSize: const Size(44, 36),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Chạm từ bất kỳ ở trên để tra nghĩa & gieo vào Vườn Nhớ',
                style: TextStyle(color: Colors.white54, fontSize: 11.5),
              ),
              OutlinedButton.icon(
                key: const Key('understand-inspector-plant-sentence'),
                onPressed: () => _plantWholeSentence(context),
                icon: Icon(
                  sentenceAlreadyPlanted
                      ? Icons.bookmark_added_rounded
                      : Icons.playlist_add_rounded,
                  size: 15,
                ),
                label: Text(
                  sentenceAlreadyPlanted ? 'Đã lưu cả câu' : 'Gieo cả câu',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: BorderSide(color: AppColors.borderSubtle),
                  minimumSize: const Size(44, 36),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildWordChip(int index, SentenceWordSpan span) {
    final isSelected = index == _selectedWordIndex;
    return Material(
      color: isSelected
          ? AppColors.accentUnderstand.withValues(alpha: 0.22)
          : Colors.white.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: ValueKey('inspector-word-$index'),
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          HapticFeedback.selectionClick();
          unawaited(_lookupWordAt(index));
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? AppColors.accentUnderstand.withValues(alpha: 0.6)
                  : AppColors.borderSubtle,
            ),
          ),
          child: Text(
            span.surface,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.white70,
              fontSize: 12.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGrammarTab(BuildContext context) {
    final span = (_selectedWordIndex >= 0 &&
            _selectedWordIndex < _wordSpans.length)
        ? _wordSpans[_selectedWordIndex]
        : (_wordSpans.isNotEmpty ? _wordSpans.first : null);
    final posResult =
        GrammarAnalysisService.instance.analyzeLine(widget.sentence.text);
    final wordTokens = posResult.tokens
        .where(
          (t) =>
              t.category != GrammarCategory.punctuation &&
              t.category != GrammarCategory.unknown &&
              t.surface.trim().isNotEmpty,
        )
        .take(12)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (wordTokens.isNotEmpty) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final token in wordTokens)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Text(
                    '${token.surface} · ${context.uiText(token.category.labelVi)}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (span != null)
          StructureSection(
            lineText: widget.sentence.text,
            anchorStart: span.startOffset,
            anchorEnd: span.endOffset,
          )
        else
          Text(
            context.uiText('Chưa đủ tin cậy để phân tích'),
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
      ],
    );
  }

  Widget _buildSaraTab(BuildContext context) {
    final analysis = _saraAnalysis;
    final grammar = analysis?.grammar;

    return Column(
      key: const Key('understand-inspector-sara-panel'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_loadingSara)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.accentUnderstand,
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Sara đang phân tích câu này tại chỗ...',
                    style: TextStyle(color: Colors.white70, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          )
        else if (analysis != null && analysis.success) ...[
          if (analysis.summary.trim().isNotEmpty)
            Text(
              analysis.summary.trim(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          if (grammar != null && grammar.explanationVi.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              grammar.explanationVi.trim(),
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
          if (analysis.terms.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final term in analysis.terms.take(4))
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color:
                          AppColors.accentUnderstand.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${term.text}: ${term.definition}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ] else ...[
          Text(
            context.uiText(
              'Phân tích nhanh ý nghĩa và điểm ngữ pháp cốt lõi ngay tại đây mà không rời bài học.',
            ),
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            FilledButton.tonalIcon(
              key: const Key('understand-inspector-ask-sara-btn'),
              onPressed: _loadingSara ? null : _askSaraInline,
              icon: const Icon(Icons.auto_awesome_rounded, size: 15),
              label: Text(
                analysis != null && analysis.success
                    ? 'Phân tích lại'
                    : 'Giải thích tại chỗ',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor:
                    AppColors.accentUnderstand.withValues(alpha: 0.20),
                foregroundColor: AppColors.accentUnderstand,
                minimumSize: const Size(44, 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
              ),
            ),
            if (widget.onOpenFullAiCoach != null)
              OutlinedButton.icon(
                key: const Key('understand-inspector-open-full-chat'),
                onPressed: widget.onOpenFullAiCoach,
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 14),
                label: const Text(
                  'Mở hội thoại đầy đủ',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: BorderSide(color: AppColors.borderSubtle),
                  minimumSize: const Size(44, 36),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
              ),
          ],
        ),
        // «Chứng cứ» + «Kết tinh» — hai mục trước đây KHÔNG có trong code.
        // Không gọi thêm mạng: chỉ bày dữ liệu đã có + nguồn + chỗ chưa đo.
        UnderstandDeepSections(
          sentence: widget.sentence,
          grammarExplanation: analysis?.grammar?.explanationVi,
          wordLookedUp: _wordInsight != null,
        ),
      ],
    );
  }
}

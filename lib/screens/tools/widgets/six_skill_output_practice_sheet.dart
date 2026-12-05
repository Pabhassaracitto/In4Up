import 'dart:async';

import 'package:flutter/material.dart' as material;
import 'package:flutter/services.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/tab_palette.dart';

import '../../../features/shadowing/widgets/word_speak_check.dart';
import '../../../features/tts/tts_service.dart';
import '../../../knowledge/engine/adapters/speak_scorer.dart';
import '../../../knowledge/engine/adapters/use_cloze_engine.dart';
import '../../../knowledge/engine/adapters/write_scorer.dart';
import '../../../knowledge/integration/vocabulary_output_store.dart';
import '../../../knowledge/models/learning_state.dart' show SkillDimension;
import '../../../knowledge/models/use_sub_test.dart' show UseSubTestType;
import '../../../models/word_entry.dart';

/// Phòng luyện 3 kỹ năng đầu ra (`Dùng · Nói · Viết`) cho từng từ vựng
/// (`ADR-0015`, `ADR-0016`, `ADR-0018`, `ADR-0025`).
///
/// Ghi bằng chứng thực tế vào [VocabularyOutputStore] mà không chạm vào
/// 3 lịch SM-2 đầu vào (`Hiểu · Nghe · Đọc`).
class SixSkillOutputPracticeSheet extends StatefulWidget {
  final WordEntry word;
  final VocabularyOutputStore store;
  final SkillDimension initialSkill;
  final Future<void> Function(String text, String language)? pronounce;
  final Future<String> Function(String word, String language)? recognizeSpeech;

  const SixSkillOutputPracticeSheet({
    super.key,
    required this.word,
    required this.store,
    this.initialSkill = SkillDimension.use,
    this.pronounce,
    this.recognizeSpeech,
  });

  static Future<void> show(
    BuildContext context, {
    required WordEntry word,
    VocabularyOutputStore? store,
    SkillDimension initialSkill = SkillDimension.use,
    Future<void> Function(String text, String language)? pronounce,
    Future<String> Function(String word, String language)? recognizeSpeech,
  }) {
    final effectiveStore = store ?? VocabularyOutputStore.instance;
    if (store == null) {
      unawaited(effectiveStore.ensureLoaded());
    }
    return showAppGlassModalSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppSurfaceTone.modal,
      builder: (_) => SafeArea(
        top: false,
        child: SixSkillOutputPracticeSheet(
          word: word,
          store: effectiveStore,
          initialSkill: initialSkill,
          pronounce: pronounce,
          recognizeSpeech: recognizeSpeech,
        ),
      ),
    );
  }

  @override
  State<SixSkillOutputPracticeSheet> createState() =>
      _SixSkillOutputPracticeSheetState();
}

class _SixSkillOutputPracticeSheetState
    extends State<SixSkillOutputPracticeSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  // ── Dùng (Use) state ──
  final TextEditingController _useCtrl = TextEditingController();
  late UseSubTestType _useMode;
  bool _useHintShown = false;
  double? _lastUseScore;
  bool? _lastUseCorrect;
  String? _expectedUseAnswer;

  // ── Nói (Speak) state ──
  WordSpeakCheckController? _speakCtrl;
  bool _recognizingOverride = false;
  String? _recognizedTranscript;
  SpeakScoreResult? _speakScore;
  bool _speakSaved = false;
  bool _playingTts = false;

  // ── Viết (Write) state ──
  final TextEditingController _writeCtrl = TextEditingController();
  bool _writeHintShown = false;
  WriteScoreResult? _writeResult;
  double? _unicodeWriteScore;

  @override
  void initState() {
    super.initState();
    final initialIndex = switch (widget.initialSkill) {
      SkillDimension.use => 0,
      SkillDimension.speak => 1,
      SkillDimension.write => 2,
      _ => 0,
    };
    _tabCtrl = TabController(length: 3, vsync: this, initialIndex: initialIndex);
    _useMode = UseSubTestType.clozeSentence;
  }

  @override
  void dispose() {
    _useCtrl.dispose();
    _writeCtrl.dispose();
    _speakCtrl?.dispose();
    _tabCtrl.dispose();
    super.dispose();
  }

  List<String> get _confirmedVariants {
    final canonical = widget.word.word.trim().toLowerCase();
    return widget.word.surfaceForms
        .map((f) => f.trim())
        .where((f) => f.isNotEmpty && f.toLowerCase() != canonical)
        .toList();
  }

  ({String maskedSentence, String expectedAnswer, bool fromRealContext})
      _buildClozePrompt() {
    final candidates = <String>[
      ..._confirmedVariants,
      widget.word.word.trim(),
    ]..sort((a, b) => b.length.compareTo(a.length));

    final rawContexts = <String>[
      if ((widget.word.example ?? '').trim().isNotEmpty)
        widget.word.example!.trim(),
      if ((widget.word.latestContext?.surroundingText ?? '').trim().isNotEmpty)
        widget.word.latestContext!.surroundingText.trim(),
    ];

    for (final sentence in rawContexts) {
      for (final target in candidates) {
        if (target.isEmpty) continue;
        final escaped = RegExp.escape(target);
        final pattern = RegExp(escaped, caseSensitive: false, unicode: true);
        final match = pattern.firstMatch(sentence);
        if (match != null) {
          final actualForm = sentence.substring(match.start, match.end);
          final masked =
              sentence.replaceRange(match.start, match.end, '______');
          return (
            maskedSentence: masked,
            expectedAnswer: actualForm,
            fromRealContext: true,
          );
        }
      }
    }

    return (
      maskedSentence: '______',
      expectedAnswer: widget.word.word.trim(),
      fromRealContext: false,
    );
  }

  Future<void> _speakModelWord() async {
    if (_playingTts) return;
    setState(() => _playingTts = true);
    try {
      if (widget.pronounce != null) {
        await widget.pronounce!(widget.word.word, widget.word.language);
      } else {
        final tts = TtsService();
        await tts.speak(widget.word.word, language: widget.word.language);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              context.uiText(
                'Không phát được âm thanh. Hãy kiểm tra cài đặt giọng đọc.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _playingTts = false);
    }
  }

  static bool _matchesAnswer(String expected, String actual) {
    final asciiExpected =
        expected.toLowerCase().replaceAll(RegExp(r"[^a-z0-9']"), '').trim();
    if (asciiExpected.isNotEmpty) {
      final item = UseClozeEngine.createItem(
        word: expected,
        template: '___',
      );
      return UseClozeEngine.check(item: item, userAnswer: actual).isCorrect;
    }
    String normUnicode(String s) =>
        s.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
    final e = normUnicode(expected);
    final a = normUnicode(actual);
    return e.isNotEmpty && e == a;
  }

  static double _computeWriteSimilarity(String expected, String actual) {
    final res = WriteScorer.score(expected: expected, actual: actual);
    if (WriteScorer.tokenize(expected).isNotEmpty) {
      return res.score;
    }
    String clean(String s) =>
        s.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
    return WriteScorer.stringSimilarity(clean(expected), clean(actual));
  }

  Future<void> _submitUse() async {
    final typed = _useCtrl.text.trim();
    if (typed.isEmpty) return;
    HapticFeedback.lightImpact();

    final String expected;
    if (_useMode == UseSubTestType.inflection &&
        _confirmedVariants.isNotEmpty) {
      expected = _confirmedVariants.first;
    } else {
      expected = _buildClozePrompt().expectedAnswer;
    }

    final ok = _matchesAnswer(expected, typed);
    final score = ok ? 1.0 : 0.0;
    await widget.store.recordUse(
      unitId: widget.word.id,
      subTest: _useMode,
      scoreNor: score,
      assistance: _useHintShown ? 0.35 : 0.0,
    );
    if (!mounted) return;
    setState(() {
      _lastUseCorrect = ok;
      _lastUseScore = score;
      _expectedUseAnswer = expected;
    });
  }

  Future<void> _submitWrite() async {
    final typed = _writeCtrl.text.trim();
    if (typed.isEmpty) return;
    HapticFeedback.lightImpact();

    final expected = widget.word.word.trim();
    final rawResult = WriteScorer.score(expected: expected, actual: typed);
    final score = _computeWriteSimilarity(expected, typed);
    await widget.store.recordWrite(
      unitId: widget.word.id,
      scoreNor: score,
      assistance: _writeHintShown ? 0.35 : 0.0,
    );
    if (!mounted) return;
    setState(() {
      _writeResult = rawResult;
      _unicodeWriteScore = score;
    });
  }

  Future<void> _runSpeakCheck() async {
    if (widget.recognizeSpeech != null) {
      if (_recognizingOverride) return;
      setState(() {
        _recognizingOverride = true;
        _speakSaved = false;
      });
      try {
        final transcript = await widget.recognizeSpeech!(
          widget.word.word,
          widget.word.language,
        );
        if (!mounted) return;
        final scored = SpeakScorer.score(
          word: widget.word.word,
          recognizedText: transcript,
        );
        setState(() {
          _recognizedTranscript = transcript;
          _speakScore = scored;
        });
      } finally {
        if (mounted) setState(() => _recognizingOverride = false);
      }
      return;
    }

    final ctrl = _speakCtrl ??= WordSpeakCheckController(
      transcriptOnly: true,
      language: widget.word.language,
    )..addListener(_onNativeSpeakChanged);

    await ctrl.toggle(
      widget.word.word,
      beforeRecord: () async {
        await TtsService().stop();
      },
    );
  }

  void _onNativeSpeakChanged() {
    if (!mounted) return;
    final ctrl = _speakCtrl;
    if (ctrl == null) return;
    final transcript = ctrl.transcript;
    if (transcript != null && transcript.trim().isNotEmpty) {
      final scored = SpeakScorer.score(
        word: widget.word.word,
        recognizedText: transcript,
      );
      setState(() {
        _recognizedTranscript = transcript;
        _speakScore = scored;
        _speakSaved = false;
      });
    } else {
      setState(() {});
    }
  }

  Future<void> _saveSpeakEvidence() async {
    final scored = _speakScore;
    if (scored == null) return;
    HapticFeedback.mediumImpact();
    await widget.store.recordSpeak(
      unitId: widget.word.id,
      scoreNor: scored.score,
      confidence: 0.85,
    );
    if (!mounted) return;
    setState(() => _speakSaved = true);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final accent = TabPalette.remember.color;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.84,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
              child: Row(
                children: [
                  Icon(Icons.hexagon_outlined, color: accent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.uiText('Đánh giá kỹ năng đầu ra'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.uiText('Đóng'),
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40),
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            TabBar(
              controller: _tabCtrl,
              indicatorColor: const Color(0xFF66BB6A),
              labelColor: const Color(0xFF81C784),
              unselectedLabelColor: Colors.white60,
              tabs: [
                Tab(
                  key: const Key('output_tab_use'),
                  text: context.uiText('Dùng'),
                ),
                Tab(
                  key: const Key('output_tab_speak'),
                  text: context.uiText('Nói'),
                ),
                Tab(
                  key: const Key('output_tab_write'),
                  text: context.uiText('Viết'),
                ),
              ],
            ),
            Flexible(
              child: SizedBox(
                height: 360,
                child: TabBarView(
                  controller: _tabCtrl,
                  children: [
                    _buildUseTab(context),
                    _buildSpeakTab(context),
                    _buildWriteTab(context),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUseTab(BuildContext context) {
    final variants = _confirmedVariants;
    final cloze = _buildClozePrompt();
    final targetForHint = _useMode == UseSubTestType.inflection &&
            variants.isNotEmpty
        ? variants.first
        : cloze.expectedAnswer;
    final firstChar = targetForHint.isNotEmpty
        ? String.fromCharCode(targetForHint.runes.first)
        : '';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                key: const Key('output_use_mode_sentence'),
                label: Text(context.uiText('Điền vào câu')),
                selected: _useMode == UseSubTestType.clozeSentence,
                onSelected: (_) => setState(() {
                  _useMode = UseSubTestType.clozeSentence;
                  _lastUseCorrect = null;
                  _lastUseScore = null;
                  _useCtrl.clear();
                }),
              ),
              if (variants.isNotEmpty)
                ChoiceChip(
                  key: const Key('output_use_mode_form'),
                  label: Text(context.uiText('Biến thể từ')),
                  selected: _useMode == UseSubTestType.inflection,
                  onSelected: (_) => setState(() {
                    _useMode = UseSubTestType.inflection;
                    _lastUseCorrect = null;
                    _lastUseScore = null;
                    _useCtrl.clear();
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.uiText('Nghĩa gợi nhớ'),
                  style: const TextStyle(color: Colors.white60, fontSize: 11),
                ),
                const SizedBox(height: 4),
                material.Text(
                  widget.word.meaning.trim().isEmpty
                      ? '—'
                      : widget.word.meaning,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_useMode == UseSubTestType.clozeSentence &&
                    cloze.fromRealContext) ...[
                  const SizedBox(height: 10),
                  Text(
                    context.uiText('Ngữ cảnh'),
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                  ),
                  const SizedBox(height: 4),
                  material.Text(
                    cloze.maskedSentence,
                    style: const TextStyle(
                      color: Color(0xFFFFCC80),
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ] else if (_useMode == UseSubTestType.inflection) ...[
                  const SizedBox(height: 10),
                  Text(
                    context.uiText('Từ gốc'),
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                  ),
                  const SizedBox(height: 4),
                  material.Text(
                    widget.word.word,
                    style: const TextStyle(
                      color: Color(0xFF81C784),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (_useHintShown && firstChar.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  material.Text(
                    '💡 $firstChar… (${targetForHint.runes.length})',
                    style: const TextStyle(
                      color: AppColors.warning,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('output_use_input'),
            controller: _useCtrl,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            decoration: InputDecoration(
              hintText: context.uiText('Nhập từ đúng dạng trong ngữ cảnh'),
              hintStyle: const TextStyle(color: Colors.white54, fontSize: 13),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.06),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.white24),
              ),
            ),
            onSubmitted: (_) => _submitUse(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                key: const Key('output_use_hint'),
                onPressed: _useHintShown
                    ? null
                    : () => setState(() => _useHintShown = true),
                icon: const Icon(Icons.lightbulb_outline, size: 16),
                label: Text(context.uiText('Gợi ý chữ đầu')),
              ),
              ElevatedButton.icon(
                key: const Key('output_use_submit'),
                onPressed: _submitUse,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(120, 42),
                ),
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: Text(context.uiText('Chấm điểm')),
              ),
            ],
          ),
          if (_lastUseCorrect != null && _expectedUseAnswer != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('output_use_feedback'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (_lastUseCorrect! ? AppColors.success : AppColors.danger)
                    .withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.uiText(
                      _lastUseCorrect!
                          ? 'Chính xác! Đã lưu bằng chứng Dùng.'
                          : 'Chưa khớp. Đã ghi nhận kết quả luyện Dùng.',
                    ),
                    style: TextStyle(
                      color: _lastUseCorrect!
                          ? const Color(0xFFA5D6A7)
                          : const Color(0xFFFFAB91),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  material.Text(
                    '→ $_expectedUseAnswer (${((_lastUseScore ?? 0) * 100).round()}%)',
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSpeakTab(BuildContext context) {
    final nativeRecording = _speakCtrl?.isRecording == true;
    final nativeBusy = _speakCtrl?.isBusy == true || _recognizingOverride;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          material.Text(
            widget.word.word,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
            ),
          ),
          if ((widget.word.phonetic ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            material.Text(
              widget.word.phonetic!,
              style: const TextStyle(color: Colors.white70, fontSize: 15),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                key: const Key('output_speak_listen'),
                onPressed: _playingTts ? null : _speakModelWord,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  minimumSize: const Size(120, 42),
                ),
                icon: const Icon(Icons.volume_up_rounded, size: 18),
                label: Text(context.uiText('Nghe mẫu')),
              ),
              ElevatedButton.icon(
                key: const Key('output_speak_record'),
                onPressed: nativeBusy && !nativeRecording
                    ? null
                    : _runSpeakCheck,
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      nativeRecording ? AppColors.danger : AppColors.jade,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(140, 42),
                ),
                icon: Icon(
                  nativeRecording ? Icons.stop_rounded : Icons.mic_rounded,
                  size: 18,
                ),
                label: Text(
                  context.uiText(
                    nativeRecording ? 'Dừng ghi âm' : 'Thu âm phát âm',
                  ),
                ),
              ),
            ],
          ),
          if (_speakCtrl?.errorCode != null) ...[
            const SizedBox(height: 10),
            Text(
              context.uiText(
                'Chưa thu âm được trên thiết bị này. Kiểm tra quyền micro hoặc gói nhận dạng giọng nói.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.warning, fontSize: 12),
            ),
          ],
          if (_speakScore != null && _recognizedTranscript != null) ...[
            const SizedBox(height: 16),
            Container(
              key: const Key('output_speak_result'),
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                children: [
                  Text(
                    context.uiText('Văn bản nhận diện được:'),
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                  ),
                  const SizedBox(height: 4),
                  material.Text(
                    _recognizedTranscript!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  material.Text(
                    '${(_speakScore!.score * 100).round()}%',
                    key: const Key('output_speak_score'),
                    style: TextStyle(
                      color: _speakScore!.isCorrect
                          ? const Color(0xFF81C784)
                          : AppColors.warning,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    key: const Key('output_speak_save'),
                    onPressed: _speakSaved ? null : _saveSpeakEvidence,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(160, 42),
                    ),
                    icon: Icon(
                      _speakSaved ? Icons.check : Icons.save_alt_rounded,
                      size: 18,
                    ),
                    label: Text(
                      context.uiText(
                        _speakSaved
                            ? 'Đã lưu vào trục Nói'
                            : 'Lưu bằng chứng Nói',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWriteTab(BuildContext context) {
    final expected = widget.word.word.trim();
    final firstChar = expected.isNotEmpty
        ? String.fromCharCode(expected.runes.first)
        : '';
    final score = _unicodeWriteScore;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.uiText('Nghĩa gợi nhớ'),
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 4),
                          material.Text(
                            widget.word.meaning.trim().isEmpty
                                ? '—'
                                : widget.word.meaning,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const Key('output_write_listen'),
                      tooltip: context.uiText('Nghe mẫu'),
                      constraints:
                          const BoxConstraints(minWidth: 40, minHeight: 40),
                      onPressed: _playingTts ? null : _speakModelWord,
                      icon: const Icon(
                        Icons.volume_up_rounded,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
                if (_writeHintShown && firstChar.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  material.Text(
                    '💡 $firstChar… (${expected.runes.length})',
                    style: const TextStyle(
                      color: AppColors.warning,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('output_write_input'),
            controller: _writeCtrl,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(color: Colors.white, fontSize: 16),
            decoration: InputDecoration(
              hintText: context.uiText('Gõ chính xác từ hoặc cụm từ'),
              hintStyle: const TextStyle(color: Colors.white54, fontSize: 13),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.06),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.white24),
              ),
            ),
            onSubmitted: (_) => _submitWrite(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                key: const Key('output_write_hint'),
                onPressed: _writeHintShown
                    ? null
                    : () => setState(() => _writeHintShown = true),
                icon: const Icon(Icons.lightbulb_outline, size: 16),
                label: Text(context.uiText('Gợi ý chữ đầu')),
              ),
              ElevatedButton.icon(
                key: const Key('output_write_submit'),
                onPressed: _submitWrite,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(120, 42),
                ),
                icon: const Icon(Icons.spellcheck_rounded, size: 18),
                label: Text(context.uiText('Chấm chính tả')),
              ),
            ],
          ),
          if (score != null && _writeResult != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('output_write_feedback'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (score >= 0.8 ? AppColors.success : AppColors.warning)
                    .withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.uiText(
                      score >= 0.8
                          ? 'Chính tả chuẩn! Đã lưu bằng chứng Viết.'
                          : 'Đã chấm và lưu độ khớp chính tả.',
                    ),
                    style: TextStyle(
                      color: score >= 0.8
                          ? const Color(0xFFA5D6A7)
                          : const Color(0xFFFFCC80),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  material.Text(
                    '→ $expected · ${(score * 100).round()}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// PRON-DIFF-001 — "từ nào đúng, từ nào sai" ngay trong kết quả (không phải
// mở Lịch sử mới thấy). Dùng chung cho:
//   • tab Nói (ShadowingWidget — kết quả ngay sau khi ghi),
//   • tab Hiểu (PronunciationResultView),
//   • Lịch sử luyện nói (thẻ gọn + sheet chi tiết).
//
// Sư phạm (theo thứ tự người học cần):
//   1. NHÌN câu tô màu từng từ  → biết chỗ sai trong ngữ cảnh câu.
//   2. "Âm cần luyện" (≤ 3)    → tập trung vào lỗi lặp lại, không dàn trải.
//   3. Chạm một từ             → lỗi từng ký tự/âm vị + mẹo khẩu hình
//                                + nghe mẫu từ + ghi âm luyện riêng từ đó.
import 'package:in4up/core/language/localized_material.dart';

import '../../mascot/lipsync/services/mascot_lip_sync_settings.dart';
import '../../mascot/lipsync/services/tts_lip_sync_coordinator.dart';
import '../../mascot/lipsync/widgets/sara_lip_sync_stage.dart';
import '../../mascot/lipsync/widgets/sara_mic_vad_cue.dart';
import '../models/phoneme_models.dart';
import '../models/shadowing_result.dart';
import '../services/pronunciation_diff.dart';
import '../services/pronunciation_service.dart';
import '../services/pronunciation_tips.dart';
import '../services/shadowing_text_scorer.dart';
import 'pronunciation_diff_view.dart';
import 'word_speak_check.dart';

enum WordFeedbackStatus { correct, near, wrong, missing }

class WordFeedbackItem {
  const WordFeedbackItem({
    required this.expected,
    required this.heard,
    required this.status,
    required this.scorePercent,
  });

  final String expected;
  final String? heard;
  final WordFeedbackStatus status;
  final int scorePercent;

  bool get isCorrect => status == WordFeedbackStatus.correct;

  static WordFeedbackStatus _statusOf(String status, int scorePercent) {
    switch (status) {
      case 'correct':
        return WordFeedbackStatus.correct;
      case 'missed':
        return WordFeedbackStatus.missing;
      default:
        return scorePercent >= 60
            ? WordFeedbackStatus.near
            : WordFeedbackStatus.wrong;
    }
  }

  factory WordFeedbackItem.fromWordResult(WordResult w) => WordFeedbackItem(
        expected: w.expectedWord,
        heard: w.recognizedWord,
        status: _statusOf(w.status.name, w.scorePercent),
        scorePercent: w.scorePercent,
      );

  factory WordFeedbackItem.fromBreakdown(ShadowingWordBreakdown b) =>
      WordFeedbackItem(
        expected: b.expectedWord,
        heard: b.recognizedWord,
        status: _statusOf(b.status, b.scorePercent),
        scorePercent: b.scorePercent,
      );

  static List<WordFeedbackItem> fromResult(ShadowingResult r) =>
      r.wordResults.map(WordFeedbackItem.fromWordResult).toList();

  static List<WordFeedbackItem> fromHistory(ShadowingHistoryEntry e) =>
      e.wordBreakdown.map(WordFeedbackItem.fromBreakdown).toList();

  Color get color {
    switch (status) {
      case WordFeedbackStatus.correct:
        return kDiffCorrect;
      case WordFeedbackStatus.near:
        return kDiffNear;
      case WordFeedbackStatus.wrong:
        return kDiffWrong;
      case WordFeedbackStatus.missing:
        return kDiffMissing;
    }
  }
}

/// Một âm cần luyện, gom từ nhiều từ trong câu.
class FocusSound {
  FocusSound(this.phoneme, this.tip);

  final String phoneme;
  final String tip;
  int count = 0;
  final List<String> words = [];
}

class WordFeedbackAnalysis {
  WordFeedbackAnalysis._();

  /// Gom lỗi âm vị lặp lại trên cả câu ⇒ tối đa [limit] âm cần luyện (nhiều
  /// lần nhất trước). Tiếng Việt: gom lỗi dấu thanh thành một mục.
  static List<FocusSound> focusSounds(
    List<WordFeedbackItem> items, {
    required bool phonemeMode,
    int limit = 3,
  }) {
    final byKey = <String, FocusSound>{};
    for (final item in items) {
      if (item.isCorrect || item.heard == null) continue;
      if (phonemeMode) {
        final diff = PronunciationService.phonemeDiff(item.expected, item.heard);
        final lastExpected = diff.lastIndexWhere((d) => d.op != DiffOp.extra);
        for (var i = 0; i < diff.length; i++) {
          final seg = diff[i];
          if (seg.op == DiffOp.match || seg.op == DiffOp.extra) continue;
          final tip = PronunciationTips.forPhoneme(seg, isWordFinal: i == lastExpected);
          if (tip == null) continue;
          final key = seg.op == DiffOp.missing && i == lastExpected
              ? 'final:${seg.expected}'
              : seg.expected;
          final focus = byKey.putIfAbsent(key, () => FocusSound(seg.expected, tip));
          focus.count++;
          if (!focus.words.contains(item.expected)) focus.words.add(item.expected);
        }
      } else {
        final chars = PronunciationDiff.chars(item.expected, item.heard);
        if (chars.any((d) => d.op == DiffOp.near)) {
          final focus = byKey.putIfAbsent(
            'tone',
            () => FocusSound('', PronunciationTips.vietnameseToneTip),
          );
          focus.count++;
          if (!focus.words.contains(item.expected)) focus.words.add(item.expected);
        }
      }
    }
    final list = byKey.values.toList();
    // Ổn định: nhiều lần nhất trước, cùng số lần thì giữ thứ tự xuất hiện.
    final indexed = [for (var i = 0; i < list.length; i++) (i, list[i])];
    indexed.sort((a, b) {
      final byCount = b.$2.count.compareTo(a.$2.count);
      return byCount != 0 ? byCount : a.$1.compareTo(b.$1);
    });
    return indexed.take(limit).map((e) => e.$2).toList();
  }

  static bool phonemeModeFor(String originalText) =>
      PronunciationService.supportsPhonemes(originalText);
}

class WordFeedbackView extends StatefulWidget {
  const WordFeedbackView({
    super.key,
    required this.items,
    required this.phonemeMode,
    this.extraWordCount = 0,
    this.recognizedText,
    this.onSpeakWord,
    this.compact = false,
  });

  final List<WordFeedbackItem> items;
  final bool phonemeMode;
  final int extraWordCount;
  final String? recognizedText;

  /// Nghe mẫu MỘT từ (TTS). Null ⇒ ẩn nút loa trong thẻ chi tiết.
  final ValueChanged<String>? onSpeakWord;

  /// Thẻ lịch sử: chỉ câu tô màu, không chú giải/chi tiết.
  final bool compact;

  @override
  State<WordFeedbackView> createState() => _WordFeedbackViewState();
}

class _WordFeedbackViewState extends State<WordFeedbackView> {
  int? _selected;

  @override
  void didUpdateWidget(covariant WordFeedbackView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.items, widget.items) &&
        (_selected ?? -1) >= widget.items.length) {
      _selected = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();
    final hasIssues =
        items.any((w) => !w.isCorrect) || widget.extraWordCount > 0;
    final focus = widget.compact
        ? const <FocusSound>[]
        : WordFeedbackAnalysis.focusSounds(items, phonemeMode: widget.phonemeMode);
    final selected = _selected;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!widget.compact) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  context.uiText('Từng từ bạn nói'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                context.uiText(
                  '${items.where((w) => w.isCorrect).length}/${items.length} từ đúng',
                ),
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const DiffLegend(),
          const SizedBox(height: 10),
        ],
        Wrap(
          spacing: widget.compact ? 4 : 6,
          runSpacing: widget.compact ? 4 : 6,
          children: [
            for (var i = 0; i < items.length; i++)
              _WordChip(
                key: ValueKey('word-feedback-chip-$i'),
                item: items[i],
                compact: widget.compact,
                selected: selected == i,
                onTap: widget.compact
                    ? null
                    : () => setState(() => _selected = selected == i ? null : i),
              ),
            if (widget.extraWordCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: kDiffWrong.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  context.uiText('Thừa ${widget.extraWordCount} từ'),
                  style: const TextStyle(color: kDiffWrong, fontSize: 11),
                ),
              ),
          ],
        ),
        if (!widget.compact &&
            (widget.recognizedText ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            context.uiText('Máy nghe được: ${widget.recognizedText!.trim()}'),
            style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.4),
          ),
        ],
        if (!widget.compact && selected != null && selected < items.length) ...[
          const SizedBox(height: 10),
          WordDetailPanel(
            key: ValueKey('word-detail-${items[selected].expected}-$selected'),
            item: items[selected],
            phonemeMode: widget.phonemeMode,
            onSpeakWord: widget.onSpeakWord,
          ),
        ] else if (!widget.compact && hasIssues) ...[
          const SizedBox(height: 6),
          Text(
            context.uiText('Chạm vào một từ để xem lỗi từng âm và cách sửa.'),
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ],
        if (focus.isNotEmpty) ...[
          const SizedBox(height: 12),
          _FocusSoundsCard(focus: focus),
        ],
      ],
    );
  }
}

class _WordChip extends StatelessWidget {
  const _WordChip({
    super.key,
    required this.item,
    required this.compact,
    required this.selected,
    this.onTap,
  });

  final WordFeedbackItem item;
  final bool compact;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = item.color;
    final showHeard = !compact &&
        item.heard != null &&
        item.status != WordFeedbackStatus.correct &&
        item.heard != item.expected;
    final chip = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: item.isCorrect ? 0.10 : 0.18),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected ? Colors.white : color.withValues(alpha: 0.55),
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Nội dung câu mẫu là nội dung người dùng — không dịch.
          Text(
            item.expected,
            style: TextStyle(
              color: item.isCorrect ? Colors.white : color,
              fontSize: compact ? 12 : 15,
              fontWeight: FontWeight.w700,
              decoration: item.status == WordFeedbackStatus.missing
                  ? TextDecoration.lineThrough
                  : TextDecoration.none,
              decorationColor: color,
            ),
          ),
          if (showHeard)
            Text(
              '→ ${item.heard}',
              style: TextStyle(color: color, fontSize: 11),
            ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Align(widthFactor: 1, heightFactor: 1, child: chip),
      ),
    );
  }
}

/// Thẻ chi tiết một từ: ký tự lệch, âm vị lệch, mẹo, nghe mẫu, luyện riêng.
class WordDetailPanel extends StatefulWidget {
  const WordDetailPanel({
    super.key,
    required this.item,
    required this.phonemeMode,
    this.onSpeakWord,
  });

  final WordFeedbackItem item;
  final bool phonemeMode;
  final ValueChanged<String>? onSpeakWord;

  @override
  State<WordDetailPanel> createState() => _WordDetailPanelState();
}

class _WordDetailPanelState extends State<WordDetailPanel> {
  final WordSpeakCheckController _drill = WordSpeakCheckController();

  @override
  void dispose() {
    _drill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final chars = PronunciationDiff.chars(item.expected, item.heard);
    final phonemes = widget.phonemeMode
        ? PronunciationService.phonemeDiff(
            item.expected,
            // Từ đúng: hiện âm vị mẫu (tất cả xanh) để người học vẫn thấy IPA.
            item.isCorrect ? item.expected : item.heard,
          )
        : const <DiffSegment>[];
    final List<String> tips;
    if (item.isCorrect) {
      tips = const [];
    } else if (item.status == WordFeedbackStatus.missing) {
      tips = const [PronunciationTips.genericTip];
    } else if (widget.phonemeMode) {
      final found = PronunciationTips.forWord(phonemes);
      tips = found.isEmpty ? const [PronunciationTips.genericTip] : found;
    } else if (chars.any((d) => d.op == DiffOp.near)) {
      tips = const [PronunciationTips.vietnameseToneTip];
    } else {
      tips = const [PronunciationTips.genericTip];
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: item.color.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: CharDiffText(segments: chars, fontSize: 20)),
              if (widget.onSpeakWord != null)
                Tooltip(
                  message: context.uiText('Nghe mẫu từ này'),
                  child: InkWell(
                    onTap: () => widget.onSpeakWord!(item.expected),
                    borderRadius: BorderRadius.circular(999),
                    child: const SizedBox(
                      width: 40,
                      height: 40,
                      child: Icon(Icons.volume_up_rounded,
                          size: 20, color: Color(0xFF64B5F6)),
                    ),
                  ),
                ),
              WordSpeakCheckButton(controller: _drill, word: item.expected),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            item.status == WordFeedbackStatus.missing
                ? context.uiText('Từ này bị bỏ sót — máy không nghe thấy.')
                : item.isCorrect
                    ? context.uiText('Từ này đúng.')
                    : context.uiText('Máy nghe được: ${item.heard ?? ''}'),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          if (phonemes.isNotEmpty) ...[
            const SizedBox(height: 8),
            PhonemeDiffStrip(segments: phonemes),
          ],
          ListenableBuilder(
            listenable: MascotLipSyncSettings.instance,
            builder: (context, _) {
              if (!MascotLipSyncSettings.instance
                  .shouldShow(MascotLipSyncSurface.practice)) {
                return const SizedBox.shrink();
              }
              final mismatched = !item.isCorrect && phonemes.isNotEmpty
                  ? SaraTargetPhonemeReplay.extractMismatchedTargets(phonemes)
                  : const [];
              final mapped =
                  TtsLipSyncCoordinator.instance.previewPhonemes(item.expected);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (mismatched.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: SaraTargetPhonemeReplay(
                        segments: phonemes,
                        targetWord: item.expected,
                        onSpeakTargetWord: widget.onSpeakWord,
                      ),
                    ),
                  if (mapped.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: SaraLipSyncStage(
                        surface: MascotLipSyncSurface.practice,
                        size: 52,
                        allowModeToggle: true,
                        showScrubber: true,
                        staticPhonemes: mapped,
                      ),
                    ),
                ],
              );
            },
          ),
          for (final tip in tips) ...[
            const SizedBox(height: 8),
            PronunciationTipLine(tip: tip),
          ],
          WordSpeakCheckResultView(
            controller: _drill,
            onSpeakTargetWord: widget.onSpeakWord,
          ),
        ],
      ),
    );
  }
}

class _FocusSoundsCard extends StatelessWidget {
  const _FocusSoundsCard({required this.focus});

  final List<FocusSound> focus;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kDiffNear.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kDiffNear.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.center_focus_strong_rounded,
                  size: 16, color: kDiffNear),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.uiText('Âm cần luyện'),
                  style: const TextStyle(
                    color: kDiffNear,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          for (final f in focus) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (f.phoneme.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: kDiffWrong.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '/${f.phoneme}/',
                      style: const TextStyle(
                        color: kDiffWrong,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.uiText(f.tip),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          height: 1.45,
                        ),
                      ),
                      // Ví dụ là từ trong câu của người dùng — không dịch.
                      Text(
                        '× ${f.count} · ${f.words.take(3).join(', ')}',
                        style: const TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Tiện ích: chế độ âm vị cho một bản ghi lịch sử (không lưu cờ riêng).
bool historyPhonemeMode(ShadowingHistoryEntry entry) =>
    ShadowingTextScorer.detectNumberLanguage(entry.originalText) ==
        ShadowingNumberLanguage.english &&
    PronunciationService.supportsPhonemes(entry.originalText);

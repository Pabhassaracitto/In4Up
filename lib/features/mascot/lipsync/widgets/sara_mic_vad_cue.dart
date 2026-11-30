// lib/features/mascot/lipsync/widgets/sara_mic_vad_cue.dart
//
// LS-P1-1 — Cue thu âm VAD lúc người học đang nói + Thẻ Replay khẩu hình mẫu
// tại âm sai theo giới hạn minh bạch của ADR-0047 (PLAN-062 D7):
//   1. `SaraMicVadCue`: hiển thị sóng thu âm theo biên độ/VAD thực lúc người
//      học nói vào mic (`WordSpeakCheck` hoặc `MascotChatSheet`), tuyệt đối
//      KHÔNG bịa viseme miệng giả từ âm thu mic khi chưa có forced-alignment.
//   2. `SaraTargetPhonemeReplay`: gom các âm lệch (`DiffSegment` ≠ `match` từ
//      động cơ dùng chung ADR-0047), cho phép bấm replay khẩu hình mẫu (kèm
//      góc mặt cắt lưỡi – răng + nghe mẫu TTS nếu có) ngay tại âm sai.
//   3. Gắn nhãn minh bạch ADR-0047 ("Chẩn đoán từ bản chép lời STT — khẩu hình
//      mẫu để đối chiếu, không chấm điểm âm học GOP") và KHÔNG đụng lịch ôn
//      SM-2 (`VocabularyProvider`).
//
// File UI: chỉ import `localized_material.dart` (Quy tắc vàng #5).

import '../../../../core/language/localized_material.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../shadowing/services/pronunciation_diff.dart';
import '../domain/articulatory_rig.dart';
import '../domain/viseme_event.dart';
import '../services/phoneme_viseme.dart';
import '../services/phoneme_viseme_table.dart';
import 'sara_articulatory_painter.dart';

const Color _kJade = Color(0xFF53D6BD);
const Color _kGold = Color(0xFFF4C95D);
const Color _kIvory = Color(0xFFF8F4EA);

/// Cue trực quan khi người học đang thu âm (dựa trên trạng thái VAD + biên độ 0..1).
class SaraMicVadCue extends StatelessWidget {
  /// Biên độ chuẩn hóa `[0.0, 1.0]` từ recorder / VAD.
  final double amplitude;

  /// `true` khi VAD hoặc ngưỡng biên độ xác nhận đang có tiếng nói.
  final bool voiceDetected;

  const SaraMicVadCue({
    super.key,
    required this.amplitude,
    required this.voiceDetected,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = amplitude.clamp(0.0, 1.0);
    final active = voiceDetected || clamped >= 0.12;
    final accent = active ? _kJade : Colors.white54;
    final label = active
        ? context.uiText('Đang bắt giọng nói (VAD)')
        : context.uiText('Đang chờ giọng nói…');

    return Container(
      key: const ValueKey('sara-mic-vad-cue'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.38)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active ? Icons.graphic_eq_rounded : Icons.mic_none_rounded,
            size: 16,
            color: accent,
          ),
          const SizedBox(width: AppSpacing.xs),
          _VadBars(level: active ? (clamped < 0.18 ? 0.28 : clamped) : 0.08, color: accent),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: active ? _kIvory : Colors.white70,
                fontSize: 12,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VadBars extends StatelessWidget {
  final double level;
  final Color color;

  const _VadBars({required this.level, required this.color});

  @override
  Widget build(BuildContext context) {
    const weights = <double>[0.45, 0.85, 1.0, 0.7];
    return SizedBox(
      height: 16,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < weights.length; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Container(
              width: 3,
              height: (4.0 + 12.0 * level * weights[i]).clamp(4.0, 16.0),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Thẻ replay khẩu hình mẫu ngay tại các âm bị lệch (theo `PronunciationDiff`
/// của ADR-0047). Không chấm GOP âm học và không tác động lịch ôn SM-2.
class SaraTargetPhonemeReplay extends StatefulWidget {
  /// Các đoạn diff âm vị từ `PronunciationService.phonemeDiff` / `WordSpeakCheckResult`.
  final List<DiffSegment> segments;

  /// Từ mẫu đang luyện (tùy chọn — truyền cho callback phát tiếng mẫu).
  final String? targetWord;

  /// Callback phát lại tiếng mẫu từ (tùy chọn).
  final ValueChanged<String>? onSpeakTargetWord;

  const SaraTargetPhonemeReplay({
    super.key,
    required this.segments,
    this.targetWord,
    this.onSpeakTargetWord,
  });

  /// Trích các âm vị mục tiêu cần sửa (loại `match` và `extra` vì `extra` không
  /// có âm mẫu trong từ đích).
  static List<PhonemeViseme> extractMismatchedTargets(
    List<DiffSegment> segments,
  ) {
    final out = <PhonemeViseme>[];
    final seen = <String>{};
    for (final s in segments) {
      if (s.op == DiffOp.match || s.op == DiffOp.extra) continue;
      final ipa = s.expected.trim();
      if (ipa.isEmpty || !seen.add(ipa)) continue;
      final pv = phonemeVisemeForIpa(ipa);
      out.add(pv);
    }
    return out;
  }

  @override
  State<SaraTargetPhonemeReplay> createState() =>
      _SaraTargetPhonemeReplayState();
}

class _SaraTargetPhonemeReplayState extends State<SaraTargetPhonemeReplay> {
  int _selectedIndex = 0;
  SaraArticulatoryMode _mode = SaraArticulatoryMode.sagittal;

  @override
  void didUpdateWidget(covariant SaraTargetPhonemeReplay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final targets = SaraTargetPhonemeReplay.extractMismatchedTargets(
      widget.segments,
    );
    if (_selectedIndex >= targets.length) {
      _selectedIndex = 0;
    }
  }

  void _replayTarget(int index) {
    setState(() {
      _selectedIndex = index;
    });
    final word = widget.targetWord;
    if (word != null &&
        word.trim().isNotEmpty &&
        widget.onSpeakTargetWord != null) {
      widget.onSpeakTargetWord!(word);
    }
  }

  @override
  Widget build(BuildContext context) {
    final targets = SaraTargetPhonemeReplay.extractMismatchedTargets(
      widget.segments,
    );
    if (targets.isEmpty) return const SizedBox.shrink();

    final idx = _selectedIndex.clamp(0, targets.length - 1);
    final active = targets[idx];
    final labelIpa = active.ipa ?? active.source;

    return Container(
      key: const ValueKey('sara-target-phoneme-replay'),
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: const Color(0xFF06121E).withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kJade.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Tooltip(
                message: context.uiText(
                  _mode == SaraArticulatoryMode.front
                      ? 'Xem mặt cắt lưỡi – răng'
                      : 'Xem chính diện',
                ),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _mode = _mode == SaraArticulatoryMode.front
                          ? SaraArticulatoryMode.sagittal
                          : SaraArticulatoryMode.front;
                    });
                  },
                  borderRadius: BorderRadius.circular(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    child: Center(
                      child: SaraArticulatoryView(
                        rig: rigForViseme(active.viseme),
                        mode: _mode,
                        size: 48,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.uiText('Khẩu hình mẫu tại âm cần sửa'),
                      style: const TextStyle(
                        color: _kGold,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '/$labelIpa/ · ${active.viseme.jsonValue}',
                      style: const TextStyle(
                        color: _kIvory,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: context.uiText('Xem lại khẩu hình mẫu'),
                child: IconButton(
                  key: const ValueKey('sara-replay-target-btn'),
                  onPressed: () => _replayTarget(idx),
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  icon: const Icon(
                    Icons.replay_circle_filled_rounded,
                    color: _kJade,
                    size: 24,
                  ),
                ),
              ),
            ],
          ),
          if (targets.length > 1) ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < targets.length; i++)
                  _TargetPhonemeChip(
                    phoneme: targets[i],
                    selected: i == idx,
                    onTap: () => _replayTarget(i),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          // Nhãn minh bạch bắt buộc theo ADR-0047 & PLAN-062 LS-P1-1:
          // Chẩn đoán suy ra từ STT, không phải điểm GOP âm học, không đụng SM-2.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 13,
                color: Colors.white.withValues(alpha: 0.55),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  context.uiText(
                    'Chẩn đoán từ bản chép lời STT — khẩu hình mẫu để đối chiếu, không chấm điểm âm học (GOP).',
                  ),
                  key: const ValueKey('sara-adr0047-honesty-label'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TargetPhonemeChip extends StatelessWidget {
  final PhonemeViseme phoneme;
  final bool selected;
  final VoidCallback onTap;

  const _TargetPhonemeChip({
    required this.phoneme,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ipa = phoneme.ipa ?? phoneme.source;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: AppSpacing.minTouchTarget,
          minHeight: AppSpacing.minTouchTarget,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? _kJade.withValues(alpha: 0.22)
                : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? _kJade : Colors.white24,
            ),
          ),
          child: Text(
            '/$ipa/',
            style: TextStyle(
              color: selected ? _kIvory : Colors.white70,
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

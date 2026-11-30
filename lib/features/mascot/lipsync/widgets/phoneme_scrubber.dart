// lib/features/mascot/lipsync/widgets/phoneme_scrubber.dart
//
// LS-P0-4 — Thanh "Chạm từng âm" (Phoneme Scrubber) cho chế độ luyện từ
// (PLAN-062 D2/D8). Người học bấm từng âm để xem khẩu hình chuẩn 100% mà
// không phụ thuộc đồng hồ TTS (Tầng C) — đặc biệt khi chạy System TTS
// không có PCM/callback.
//
// File UI: chỉ import `localized_material.dart` (shim Text — rule #5).
// IPA/viseme là nội dung học (không dịch); tooltip nút là chrome (dịch).

import '../../../../core/language/localized_material.dart';
import '../../../../core/theme/app_spacing.dart';
import '../domain/viseme_event.dart';
import '../services/phoneme_viseme.dart';

/// Thanh chạm từng âm: nút trước/sau + nhãn âm hiện tại.
class PhonemeScrubber extends StatelessWidget {
  /// Danh sách âm vị (từ mapper LS-P0-2).
  final List<PhonemeViseme> phonemes;

  /// Chỉ số âm đang xem.
  final int index;

  /// Đổi âm (0-based).
  final ValueChanged<int> onChanged;

  const PhonemeScrubber({
    super.key,
    required this.phonemes,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (phonemes.isEmpty) return const SizedBox.shrink();
    final clamped = index.clamp(0, phonemes.length - 1);
    final current = phonemes[clamped];
    final label = current.ipa ?? current.source;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: context.uiText('Âm trước'),
          onPressed: clamped > 0 ? () => onChanged(clamped - 1) : null,
          icon: const Icon(Icons.skip_previous_rounded),
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '/$label/',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${current.viseme.jsonValue} · ${clamped + 1}/${phonemes.length}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        IconButton(
          tooltip: context.uiText('Âm sau'),
          onPressed: clamped < phonemes.length - 1
              ? () => onChanged(clamped + 1)
              : null,
          icon: const Icon(Icons.skip_next_rounded),
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
        ),
      ],
    );
  }
}

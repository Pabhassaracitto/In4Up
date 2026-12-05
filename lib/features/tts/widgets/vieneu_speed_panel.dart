// lib/features/tts/widgets/vieneu_speed_panel.dart
//
// PSRC-VIENEU-SPEED — hiện tốc độ tạo giọng THẬT của VieNeu trên máy này
// (số đo từ [VieneuSpeedStats]) và nói thẳng hệ quả: đọc trực tiếp có trơn
// không, hay nên "Tạo bản đọc" (render trước rồi nghe).

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';

import '../vieneu_speed_stats.dart';

class VieneuSpeedPanel extends StatelessWidget {
  const VieneuSpeedPanel({
    super.key,
    this.stats,
    this.onCreateRendering,
  });

  /// Mặc định [VieneuSpeedStats.instance]; truyền vào để test.
  final VieneuSpeedStats? stats;

  /// Mở màn "Tạo bản đọc". `null` ⇒ ẩn nút.
  final VoidCallback? onCreateRendering;

  static String _verdictText(VieneuSpeedVerdict verdict) {
    switch (verdict) {
      case VieneuSpeedVerdict.unknown:
        return 'Chưa có số đo — hãy đọc thử vài câu bằng VieNeu.';
      case VieneuSpeedVerdict.realtime:
        return 'Nhanh hơn tốc độ phát — đọc trực tiếp trơn tru.';
      case VieneuSpeedVerdict.borderline:
        return 'Sát tốc độ phát — có thể ngắt ngắn giữa các câu.';
      case VieneuSpeedVerdict.slow:
        return 'Chậm hơn tốc độ phát — đọc trực tiếp sẽ bị ngắt. Nên dùng «Tạo bản đọc».';
    }
  }

  static Color _verdictColor(VieneuSpeedVerdict verdict) {
    switch (verdict) {
      case VieneuSpeedVerdict.unknown:
        return AppColors.textMuted;
      case VieneuSpeedVerdict.realtime:
        return AppColors.jade;
      case VieneuSpeedVerdict.borderline:
        return AppColors.gold;
      case VieneuSpeedVerdict.slow:
        return AppColors.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = stats ?? VieneuSpeedStats.instance;
    return AnimatedBuilder(
      animation: source,
      builder: (context, _) {
        final verdict = source.verdict;
        final rtf = source.rtf;
        final color = _verdictColor(verdict);
        return Container(
          key: const Key('vieneu-speed-panel'),
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.speed_rounded, size: 18, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tốc độ tạo giọng trên máy này',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              if (rtf != null) ...[
                const SizedBox(height: 6),
                Text(
                  context
                      .uiText('Cần {value0} giây để tạo 1 giây âm thanh')
                      .replaceAll('{value0}', rtf.toStringAsFixed(1)),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  context
                      .uiText('{value0} lần đo gần nhất')
                      .replaceAll('{value0}', '${source.samples.length}'),
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Text(
                context.uiText(_verdictText(verdict)),
                style: TextStyle(fontSize: 12, color: color),
              ),
              if (onCreateRendering != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const Key('vieneu-open-render'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      foregroundColor: AppColors.jade,
                      side: const BorderSide(color: AppColors.borderJade),
                    ),
                    onPressed: onCreateRendering,
                    icon: const Icon(Icons.library_music_rounded, size: 18),
                    label: Text(context.uiText('Tạo bản đọc (MP3)')),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.uiText(
                    'Tạo sẵn file nghe từ văn bản, kèm phụ đề theo câu — thêm vào tab Nghe hoặc xuất ra ngoài.',
                  ),
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

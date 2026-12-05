import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:provider/provider.dart';
import '../../memory_mode/controllers/memory_controller.dart';
import '../../memory_mode/models/memory_stage.dart';

class MemoryGardenCard extends StatelessWidget {
  final VoidCallback onStartReview;
  const MemoryGardenCard({super.key, required this.onStartReview});

  @override
  Widget build(BuildContext context) {
    return Consumer<MemoryController>(
      builder: (context, controller, _) {
        final stats = controller.stats;

        // GLASS-SYNC-001: nền kính Sara (đại dương + ánh lục Bodhi giữ
        // nguyên sắc "vườn ký ức"), viền jade thay viền lục mờ.
        return AppleGlassSurface(
          layer: AppGlassLayer.card,
          solidColor: Color.alphaBlend(
            AppColors.success.withValues(alpha: 0.10),
            AppSurfaceTone.glassCard,
          ),
          accentTint: AppColors.success,
          glassAlpha: 0.86,
          padding: const EdgeInsets.all(20),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.borderJade),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'VƯỜN TRÍ NHỚ',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.grey,
                          letterSpacing: 1.2,
                        ),
                      ),
                      Text(
                        'Trạng thái sinh trưởng',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  _GardenSummary(distribution: stats.stageDistribution),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: _SimpleStat(
                      label: 'Cần ôn ngay',
                      value: '${stats.dueToday}',
                      icon: Icons.water_drop,
                      color: Colors.blueAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _SimpleStat(
                      label: 'Điểm mù',
                      value: '${_calculateBlindSpots(controller)}',
                      icon: Icons.visibility_off,
                      color: Colors.orangeAccent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: onStartReview,
                  icon: const Icon(Icons.auto_fix_high),
                  label: Text(context.uiText('TƯỚI NƯỚC (${stats.dueToday} TỪ)')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  int _calculateBlindSpots(MemoryController ctrl) {
    // Basic logic for blind spots: high usage but low accuracy or stage
    return ctrl.allItems
        .where((i) => i.stage == MemoryStage.seed && i.totalReviews > 2)
        .length;
  }
}

class _GardenSummary extends StatelessWidget {
  final Map<MemoryStage, int> distribution;
  const _GardenSummary({required this.distribution});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _StageIcon(MemoryStage.seed, distribution[MemoryStage.seed] ?? 0),
        const SizedBox(width: 8),
        _StageIcon(MemoryStage.bloom, distribution[MemoryStage.bloom] ?? 0),
      ],
    );
  }
}

class _StageIcon extends StatelessWidget {
  final MemoryStage stage;
  final int count;
  const _StageIcon(this.stage, this.count);

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color color;
    switch (stage) {
      case MemoryStage.seed:
        icon = Icons.eco;
        color = Colors.brown;
        break;
      case MemoryStage.bloom:
        icon = Icons.local_florist;
        color = Colors.pinkAccent;
        break;
      default:
        icon = Icons.park;
        color = Colors.green;
    }

    return Column(
      children: [
        Icon(icon, color: color.withValues(alpha: 0.8), size: 18),
        Text(
          context.uiText('$count'),
          style: const TextStyle(
              fontSize: 11, color: Colors.white70, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _SimpleStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _SimpleStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
                color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          Text(
            label,
            style: TextStyle(color: Colors.grey[600], fontSize: 11),
          ),
        ],
      ),
    );
  }
}

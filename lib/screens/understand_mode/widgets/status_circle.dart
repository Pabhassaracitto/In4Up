// lib/screens/understand_mode/widgets/status_circle.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

class StatusCircle extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isReady;
  final Color color;

  const StatusCircle({
    super.key,
    required this.icon,
    required this.label,
    required this.isReady,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: isReady
                ? color.withValues(alpha: 0.22)
                : AppSurfaceTone.elevated,
            shape: BoxShape.circle,
            border: Border.all(
              color: isReady ? color : AppColors.borderStrong,
              width: 2,
            ),
          ),
          child: Icon(
            icon,
            color: isReady ? color : AppColors.textSecondary,
            size: 28,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.uiText(label),
          style: TextStyle(
            color: isReady ? color : AppColors.textSecondary,
            fontSize: 12.5,
            fontWeight: isReady ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

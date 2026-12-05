// lib/screens/understand_mode/widgets/quick_button.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

class QuickButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const QuickButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final background = Color.alphaBlend(
      color.withValues(alpha: 0.16),
      AppSurfaceTone.elevated,
    );
    const foreground = AppColors.ivory;
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 20, color: onTap != null ? color : AppColors.textSecondary),
      label: Text(
        context.uiText(label),
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
        ),
      ),
      style: ElevatedButton.styleFrom(
        elevation: 0,
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: AppSurfaceTone.base,
        disabledForegroundColor: AppColors.textSecondary,
        minimumSize: const Size(224, 48),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: onTap != null
                ? color.withValues(alpha: 0.65)
                : AppColors.borderStrong,
            width: 1.2,
          ),
        ),
      ),
    );
  }
}

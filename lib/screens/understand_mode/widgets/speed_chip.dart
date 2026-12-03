// lib/screens/understand_mode/widgets/speed_chip.dart

import 'package:flutter/services.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';

class SpeedChip extends StatelessWidget {
  final double speed;
  final VoidCallback onTap;

  const SpeedChip({
    super.key,
    required this.speed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isNormal = (speed - 1.0).abs() < 0.01;
    final activeColor = AppColors.accentUnderstand;

    return Tooltip(
      message: context.uiText('Tốc độ phát'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              decoration: BoxDecoration(
                color: isNormal
                    ? Colors.white.withValues(alpha: 0.06)
                    : activeColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isNormal
                      ? AppColors.borderSubtle
                      : activeColor.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.speed_rounded,
                    size: 14,
                    color: isNormal ? Colors.white70 : activeColor,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      context.uiText('${speed.toStringAsFixed(1)}x'),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isNormal ? Colors.white70 : activeColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

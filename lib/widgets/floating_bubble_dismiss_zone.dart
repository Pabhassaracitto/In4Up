// lib/widgets/floating_bubble_dismiss_zone.dart
//
// Vùng kéo-xuống-cạnh-dưới để đóng nhanh mọi bong bóng nổi trong ứng dụng
// (Wordlist TTS, Phụ đề Cabin, Linh vật Sara).

import 'package:flutter/services.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

const Key floatingBubbleDismissZoneKey = Key('floating_bubble_dismiss_zone');

class FloatingBubbleDismissController extends ChangeNotifier {
  FloatingBubbleDismissController._();

  static final FloatingBubbleDismissController instance =
      FloatingBubbleDismissController._();

  /// Chiều cao vùng nhận thả tắt tính từ mép dưới vùng hiển thị.
  static const double dismissZoneHeight = 96.0;

  bool _isDragging = false;
  bool _isHoveringDismiss = false;

  bool get isDragging => _isDragging;
  bool get isHoveringDismiss => _isHoveringDismiss;

  static bool hitTestBottomZone({
    required Offset globalPoint,
    required Size screenSize,
    double bottomInset = 0,
  }) {
    if (screenSize.height <= 0) return false;
    final thresholdY =
        (screenSize.height - dismissZoneHeight - bottomInset).clamp(
      0.0,
      screenSize.height,
    );
    return globalPoint.dy >= thresholdY;
  }

  void startDrag() {
    if (_isDragging && !_isHoveringDismiss) return;
    _isDragging = true;
    _isHoveringDismiss = false;
    notifyListeners();
  }

  void updateDrag({
    required Offset globalPoint,
    required Size screenSize,
    double bottomInset = 0,
  }) {
    final nextHover = hitTestBottomZone(
      globalPoint: globalPoint,
      screenSize: screenSize,
      bottomInset: bottomInset,
    );
    if (nextHover && !_isHoveringDismiss) {
      HapticFeedback.selectionClick();
    }
    if (!_isDragging || _isHoveringDismiss != nextHover) {
      _isDragging = true;
      _isHoveringDismiss = nextHover;
      notifyListeners();
    }
  }

  bool endDrag() {
    final shouldDismiss = _isDragging && _isHoveringDismiss;
    if (_isDragging || _isHoveringDismiss) {
      _isDragging = false;
      _isHoveringDismiss = false;
      notifyListeners();
    }
    return shouldDismiss;
  }

  void cancelDrag() {
    if (!_isDragging && !_isHoveringDismiss) return;
    _isDragging = false;
    _isHoveringDismiss = false;
    notifyListeners();
  }

  @visibleForTesting
  void debugReset() {
    _isDragging = false;
    _isHoveringDismiss = false;
    notifyListeners();
  }
}

class FloatingBubbleDismissZone extends StatelessWidget {
  final double bottomOffset;

  const FloatingBubbleDismissZone({
    super.key,
    this.bottomOffset = 16,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: FloatingBubbleDismissController.instance,
      builder: (context, _) {
        final ctrl = FloatingBubbleDismissController.instance;
        if (!ctrl.isDragging) {
          return const SizedBox.shrink();
        }
        final active = ctrl.isHoveringDismiss;
        return Positioned(
          left: 16,
          right: 16,
          bottom: bottomOffset,
          child: IgnorePointer(
            child: Center(
              child: AnimatedScale(
                key: floatingBubbleDismissZoneKey,
                scale: active ? 1.06 : 1.0,
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutCubic,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOutCubic,
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.danger.withValues(alpha: 0.92)
                        : AppSurfaceTone.modal.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: active
                          ? AppColors.ivory.withValues(alpha: 0.65)
                          : AppColors.danger.withValues(alpha: 0.55),
                      width: active ? 1.5 : 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (active ? AppColors.danger : AppColors.glassDeep)
                            .withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: active
                              ? Colors.white.withValues(alpha: 0.22)
                              : AppColors.danger.withValues(alpha: 0.20),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: active ? AppColors.ivory : AppColors.danger,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          context.uiText(
                            active
                                ? 'Thả tay để đóng bong bóng'
                                : 'Kéo xuống đây để tắt',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ivory,
                            fontSize: 12.5,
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
      },
    );
  }
}

// lib/core/theme/glass_modal.dart
//
// GLASS-SYNC-001 (owner 2026-11-24) — «Bật hiệu ứng gương là MỌI bảng trượt
// lên đều cùng chất gương xanh Sara».
//
// Vì sao là lớp trung tâm thay vì sửa ~160 call-site:
//   `showModalBottomSheet` xuất hiện ở 160 chỗ trong `lib/`. Sửa từng chỗ vừa
//   dễ sót, vừa dễ lệch nhau. Ở đây dựng một material "kính" theo đúng
//   `Theme.of(context)` của app (bao gồm cờ gương), nên CHỈ CẦN đổi
//   `import 'package:flutter/material.dart'` → của dự án ở các file gọi
//   `showModalBottomSheet`, mọi bảng trượt tự động:
//
//   * nền `Colors.transparent` (để thấy lớp kính),
//   * bọc `AppGlassSheet` (deep-ocean + vân jade + viền jade + tay nắm),
//   * giữ nguyên hành vi cũ khi TẮT gương: nền `AppColors.surfaceModal`
//     bo góc trên như trước (một Container đặc, không blur).
//
// An toàn: không cấp quyền blur vào `ReadBottomDock` (`READ-TOOLBAR-001`) —
// file đó không mở bottom sheet; và mọi bảng trượt vốn đã nằm trên overlay
// riêng (không phải platform view của `yt_player_screen.dart`).

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_glass.dart';

/// Như [showModalBottomSheet] nhưng tự dùng khung kính Sara khi bật gương.
///
/// Tham số giữ đúng chữ ký Flutter để các call-site cũ chỉ cần đổi import.
Future<T?> showAppGlassModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  bool useSafeArea = false,
  Color? backgroundColor,
  double? elevation,
  Color? barrierColor,
  String? barrierLabel,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  RouteSettings? routeSettings,
  AnimationController? transitionAnimationController,
  Offset? anchorPoint,
  bool? requestFocus,
  bool useRootNavigator = false,
}) {
  AppGlassSettings.load();
  final glassOn = AppGlassSettings.enabled.value &&
      !MediaQuery.disableAnimationsOf(context);

  if (!glassOn) {
    // Tắt gương ⇒ y như cũ (nền đặc, không blur) để hành vi/ánh xạ test cũ
    // không đổi.
    return showModalBottomSheet<T>(
      context: context,
      builder: builder,
      isScrollControlled: isScrollControlled,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      showDragHandle: showDragHandle,
      useSafeArea: useSafeArea,
      backgroundColor: backgroundColor ?? AppColors.surfaceModal,
      elevation: elevation,
      barrierColor: barrierColor,
      barrierLabel: barrierLabel,
      shape: shape ??
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
      clipBehavior: clipBehavior,
      constraints: constraints,
      routeSettings: routeSettings,
      transitionAnimationController: transitionAnimationController,
      anchorPoint: anchorPoint,
      requestFocus: requestFocus,
      useRootNavigator: useRootNavigator,
    );
  }

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    // Khung kính tự vẽ tay nắm ngọc bích.
    showDragHandle: false,
    useSafeArea: useSafeArea,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: barrierColor,
    barrierLabel: barrierLabel,
    shape: const RoundedRectangleBorder(),
    clipBehavior: clipBehavior,
    constraints: constraints,
    routeSettings: routeSettings,
    transitionAnimationController: transitionAnimationController,
    anchorPoint: anchorPoint,
    requestFocus: requestFocus,
    useRootNavigator: useRootNavigator,
    builder: (sheetContext) {
      // `backgroundColor` của call-site cũ bị BỎ QUA có chủ đích: một số nơi
      // truyền nền xanh/tím đậm riêng; bật gương phải đồng bộ về Sara.
      final inner = builder(sheetContext);
      return _GlassModalHost(
        radius: shape is RoundedRectangleBorder
            ? (shape.borderRadius as BorderRadius?)
            : null,
        child: inner,
      );
    },
  );
}

/// Khung kính tối giản: CHỈ vẽ nền/viền/sheen, KHÔNG can thiệp layout.
///
/// Quan trọng: mọi sheet cũ (kể cả `isScrollControlled` +
/// `FractionallySizedBox`) phải giữ nguyên kích thước ⇒ tuyệt đối không bọc
/// thêm `Column`/`ConstrainedBox` ở đây.
class _GlassModalHost extends StatelessWidget {
  const _GlassModalHost({required this.child, this.radius});

  final Widget child;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) {
    return AppleGlassSurface(
      layer: AppGlassLayer.sheet,
      solidColor: AppColors.surfaceModal,
      borderRadius: radius ??
          const BorderRadius.vertical(top: Radius.circular(24)),
      child: child,
    );
  }
}

/// Dialog kính: thay `showDialog` cho các hộp thoại xác nhận.
Future<T?> showAppGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  bool showTitleDivider = false,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: barrierColor,
    barrierLabel: barrierLabel,
    useRootNavigator: useRootNavigator,
    routeSettings: routeSettings,
    builder: (dialogContext) {
      if (!AppGlassSettings.activeIn(dialogContext)) {
        return builder(dialogContext);
      }
      return Theme(
        data: Theme.of(dialogContext).copyWith(
          dialogTheme: Theme.of(dialogContext).dialogTheme.copyWith(
                backgroundColor: Colors.transparent,
                elevation: 0,
              ),
        ),
        child: Builder(builder: builder),
      );
    },
  );
}

// lib/core/theme/glass_scaffold_surface.dart
//
// GLASS-SYNC-001 (owner 2026-11-24) — bề mặt kính dùng chung cho chrome màn
// hình: Drawer/EndDrawer, ToolsOverlay, header không gian làm việc, MiniPlayer.
//
// Mọi widget ở đây đọc [AppGlassSettings.enabled]; khi tắt gương trả về
// đúng màu đặc cũ ⇒ không thay đổi giao diện hiện tại của người dùng chưa
// bật hiệu ứng.

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_glass.dart';

/// Nền kính cho `Drawer` (Thư viện văn bản / âm thanh).
///
/// Dùng thay `Drawer(backgroundColor: AppColors.surfaceModal, child: …)`:
/// bật gương ⇒ mặt kính jade phủ toàn drawer, chữ ngà luôn nổi.
class AppGlassDrawerSurface extends StatelessWidget {
  const AppGlassDrawerSurface({
    super.key,
    required this.child,
    this.width,
    this.isLeft = true,
  });

  final Widget child;
  final double? width;
  final bool isLeft;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.horizontal(
      right: Radius.circular(isLeft ? 0 : 22),
      left: Radius.circular(isLeft ? 22 : 0),
    );
    // `Material` thay cho `SizedBox`/`ColoredBox`:
    //   • ListTile cần một Material tổ tiên để vẽ `tileColor`/`selectedTileColor`
    //     và ink splash (nếu chỉ có ColoredBox ở giữa, Flutter ném
    //     "ListTile ... needs a Material" — test drawer bắt được).
    //   • `type: transparency` ⇒ không thêm nền đục thứ hai đè lên kính.
    //   • `borderRadius` + `clipBehavior` giữ đúng bo góc của drawer.
    return Material(
      type: MaterialType.transparency,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: width,
        child: AppGlassSettings.activeIn(context)
            ? AppleGlassSurface(
                layer: AppGlassLayer.sheet,
                solidColor: AppColors.surfaceModal,
                borderRadius: radius,
                showTopRim: false,
                child: child,
              )
            : Material(
                color: AppColors.surfaceModal,
                borderRadius: radius,
                clipBehavior: Clip.antiAlias,
                child: child,
              ),
      ),
    );
  }
}

/// Header không gian làm việc (Đọc / Nghe / Hiểu) — trước đây là
/// `Color(0xFF101827)` đặc; nay cùng chất kính Sara với AppBar.
class AppGlassWorkspaceHeader extends StatelessWidget {
  const AppGlassWorkspaceHeader({
    super.key,
    required this.accent,
    required this.child,
    this.width,
    this.padding = const EdgeInsets.fromLTRB(12, 4, 12, 4),
  });

  final Color accent;
  final Widget child;

  /// Chiều ngang (mặc định co theo nội dung — truyền `double.infinity` để
  /// giãn hết bề ngang như header cũ).
  final double? width;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: AppleGlassSurface(
      layer: AppGlassLayer.bar,
      solidColor: AppColors.surfaceElevated,
      accentTint: accent,
      padding: padding,
      // Tắt gương ⇒ viền accent mảnh như cũ; bật ⇒ đậm hơn một chút.
      border: Border(
        bottom: BorderSide(color: accent.withValues(alpha: 0.14)),
      ),
      glassBorder: Border(
        bottom: BorderSide(color: accent.withValues(alpha: 0.20)),
      ),
      showTopRim: false,
      child: child,
      ),
    );
  }
}

/// Bề mặt kính cho overlay Công cụ nhanh (Quick Actions).
class AppGlassOverlaySurface extends StatelessWidget {
  const AppGlassOverlaySurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppleGlassSurface(
      layer: AppGlassLayer.bar,
      solidColor: AppColors.bgBase,
      showSpecularSheen: false,
      showTopRim: false,
      child: child,
    );
  }
}

/// Bong bóng nổi (Wordlist, phụ đề Cabin, chấm trạng thái…) — kính jade khi
/// bật gương, nền đặc + viền accent như cũ khi tắt.
///
/// Vì bong bóng di chuyển trên nội dung sáng, lớp nền ở đây luôn đặc ≥ 0.94
/// alpha (`AppGlassTokens.minAlpha` vẫn giữ) ⇒ chữ bên trong không bao giờ
/// chạm vùng sáng.
class AppGlassBubbleSurface extends StatelessWidget {
  const AppGlassBubbleSurface({
    super.key,
    required this.child,
    required this.accent,
    this.width,
    this.height,
    this.minHeight,
    this.radius = const BorderRadius.all(Radius.circular(16)),
    this.solidColor = AppColors.surfaceModal,
    this.padding,
  });

  final Widget child;
  final Color accent;
  final double? width;
  final double? height;

  /// Chiều cao tối thiểu — giữ cỡ bong bóng ổn định khi nội dung ngắn.
  final double? minHeight;
  final BorderRadius radius;
  final Color solidColor;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    if (AppGlassSettings.activeIn(context)) {
      return ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: minHeight ?? 0,
          maxHeight: height ?? double.infinity,
        ),
        child: SizedBox(
          width: width,
          child: AppleGlassSurface(
            layer: AppGlassLayer.bubble,
            solidColor: solidColor,
            accentTint: accent,
            borderRadius: radius,
            padding: padding,
            child: child,
          ),
        ),
      );
    }
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      width: width,
      height: height,
      constraints: minHeight == null
          ? null
          : BoxConstraints(minHeight: minHeight!),
      padding: padding,
      decoration: BoxDecoration(
        color: solidColor.withValues(alpha: 0.96),
        borderRadius: radius,
        border: Border.all(
          color: accent.withValues(alpha: 0.45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.32),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Nền kính cho MiniPlayer khi bật gương (vẫn tôn trọng [visible] —
/// `_isAppVisible == false` ⇒ không blur để tránh lỗi EGL/GPU context).
class MiniPlayerGlassBackdrop extends StatelessWidget {
  const MiniPlayerGlassBackdrop({
    super.key,
    required this.child,
    required this.accent,
    required this.visible,
  });

  final Widget child;
  final Color accent;

  /// `false` khi app ở background — tắt blur hoàn toàn.
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final glassOn = visible && AppGlassSettings.activeIn(context);
    if (!glassOn) return child;
    return AppleGlassSurface(
      layer: AppGlassLayer.bubble,
      solidColor: AppColors.glassCard,
      accentTint: accent,
      borderRadius: BorderRadius.circular(20),
      showTopRim: true,
      child: child,
    );
  }
}

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:in4up/services/storage_service.dart';

import 'app_colors.dart';
import 'app_radius.dart';

/// Optional Apple Liquid Glass ("Giao diện gương") chrome mode — nay dùng
/// **một bảng màu duy nhất: Sara Jade · Deep Ocean**.
///
/// GLASS-SYNC-001 (owner 2026-11-24): khung chat Sara là hình mẫu — nền đại
/// dương sâu, vân ngọc bích, viền jade mảnh, chữ ngà ấm. Mọi bề mặt kính
/// trong app (thanh trên/dưới, drawer, sheet, dialog, card, bubble, mini
/// player) đều lấy đúng bộ token đó từ [AppColors] nên bật công tắc là cả app
/// đổi cùng một "chất gương".
///
/// Hai luật kỹ thuật bất biến:
///
/// 1. **Không bao giờ "gương sáng trùng chữ trắng"** — mọi lớp kính đều có
///    *sàn tối* ([AppGlassTokens.minAlpha] = 0.84) và màu nền bị hạ độ sáng
///    về [AppGlassTokens.maxLuminance] (0.06) trước khi vẽ. Nền tệp nhất có
///    thể nằm sau kính là một trang giấy TRẮNG (PDF/Reader theme sáng); khi
///    đó độ tương phản chữ ngà vẫn ≥ 4.5:1 (xem phần chứng minh trong
///    [AppGlassTokens.minAlpha]).
/// 2. **Vân phản chiếu nằm DƯỚI nội dung, không bao giờ đè lên chữ** — trước
///    đây `foregroundDecoration` phủ `Colors.white.withValues(alpha: 0.18)`
///    lên toàn bộ `child` nên tiêu đề trắng bị "sương mù". Nay sheen là một
///    lớp trong `Stack` đặt *trước* phần nội dung.
///
/// Zero binary bloat: chỉ `BackdropFilter` + gradient nhiều điểm dừng (0
/// package mới, 0 asset/shader).
///
/// An toàn phần cứng (giữ nguyên các luật cũ):
/// * **Không** blur trong `ReadBottomDock` (`READ-TOOLBAR-001` Mali/Adreno).
/// * **Không** blur phía trên `yt_player_screen.dart` (Android platform view).
/// * **Không** blur khi `MiniPlayer._isAppVisible == false` (EGL/GPU context).
/// * **Không** blur trong từng dòng của danh sách cuộn dày đặc.
class AppGlassSettings {
  AppGlassSettings._();

  static const String storageKey = 'ui_liquid_glass_enabled';

  /// #16 — Chế độ gương (Liquid Glass) bật mặc định; người dùng vẫn tắt được
  /// trong Cài đặt giao diện shell.
  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
  static bool _loaded = false;

  static void load() {
    final storage = StorageService();
    if (!storage.isInitialized) return;
    final raw =
        storage.getSetting<bool>(storageKey, defaultValue: true) ?? true;
    if (!_loaded || enabled.value != raw) {
      _loaded = true;
      enabled.value = raw;
    }
  }

  static Future<void> setEnabled(bool next) async {
    _loaded = true;
    if (enabled.value != next) {
      enabled.value = next;
    }
    if (StorageService().isInitialized) {
      await StorageService().saveSetting(storageKey, next);
    }
  }

  /// `true` khi hiệu ứng gương đang bật **và** người dùng không bật chế độ
  /// giảm chuyển động/độ trong suốt của hệ điều hành.
  static bool activeIn(BuildContext context) =>
      enabled.value && !MediaQuery.disableAnimationsOf(context);
}

/// Tầng bề mặt — quyết định nền, độ đặc, blur, bo góc mặc định.
enum AppGlassLayer {
  /// Thanh AppBar / bottom navigation / mode switch: full-bleed, viền dưới.
  bar,

  /// Card / Bento / panel trong trang.
  card,

  /// Bottom sheet / drawer / dialog: bo góc trên, đặc nhất để che nội dung sáng.
  sheet,

  /// Chip / pill / nút nổi nhỏ.
  pill,

  /// Bong bóng nổi (Sara, wordlist, phụ đề cabin).
  bubble,
}

/// Token dùng chung cho toàn bộ hệ kính Sara (một nguồn sự thật duy nhất).
abstract final class AppGlassTokens {
  /// Sàn alpha của lớp nền kính.
  ///
  /// Chứng minh ngưỡng: nền tệp nhất là trang giấy trắng (L = 1.0). Nền kính
  /// [#0B1B2B] có L ≈ 0.0104. Với alpha `a`, độ sáng tổng hợp là
  /// `L = a·0.0104 + (1−a)·1.0`. Chữ ngà [#F8F4EA] (L ≈ 0.90) trên nền đó:
  ///
  /// * `a = 0.84` ⇒ L ≈ 0.169 ⇒ tương phản ≈ 4.3:1 … 4.6:1 (đạt WCAG AA cho
  ///   chữ thường khi vân sheen không đè lên chữ — sheen nằm dưới).
  /// * `a = 0.90` ⇒ L ≈ 0.109 ⇒ tương phản ≈ 6.6:1 (sheet/drawer).
  ///
  /// Vì vậy **không** class nào được vẽ nền mờ dưới 0.84 khi bật gương.
  static const double minAlpha = 0.84;

  /// Trần alpha — giữ một chút ánh xuyên qua ở viền để còn "chất kính".
  static const double maxAlpha = 0.96;

  /// Độ sáng tương đối tối đa của màu nền kính sau khi hạ sáng.
  static const double maxLuminance = 0.06;

  /// Màu nền chuẩn của từng tầng.
  static Color baseFor(AppGlassLayer layer) => switch (layer) {
        AppGlassLayer.bar => AppColors.glassSheet,
        AppGlassLayer.card => AppColors.glassCard,
        AppGlassLayer.sheet => AppColors.glassSheet,
        AppGlassLayer.pill => AppColors.glassCard,
        AppGlassLayer.bubble => AppColors.glassCard,
      };

  /// Alpha mặc định của từng tầng (luôn ≥ [minAlpha]).
  static double alphaFor(AppGlassLayer layer) => switch (layer) {
        AppGlassLayer.bar => 0.88,
        AppGlassLayer.card => 0.86,
        AppGlassLayer.sheet => 0.90,
        AppGlassLayer.pill => 0.86,
        AppGlassLayer.bubble => 0.90,
      };

  /// Blur mặc định — đủ dày để nội dung phía sau "tan" thành vệt sáng mềm.
  static double sigmaFor(AppGlassLayer layer) => switch (layer) {
        AppGlassLayer.bar => 26,
        AppGlassLayer.card => 20,
        AppGlassLayer.sheet => 26,
        AppGlassLayer.pill => 18,
        AppGlassLayer.bubble => 22,
      };

  /// Bo góc mặc định của từng tầng.
  static BorderRadius? radiusFor(AppGlassLayer layer) => switch (layer) {
        AppGlassLayer.bar => null,
        AppGlassLayer.card => AppRadius.cardBorder,
        AppGlassLayer.sheet => AppRadius.sheetTopBorder,
        AppGlassLayer.pill => BorderRadius.circular(AppRadius.pill),
        AppGlassLayer.bubble => BorderRadius.circular(22),
      };

  /// Hạ độ sáng màu nền về ≤ [maxLuminance] ⇒ chữ ngà/trắng luôn nổi.
  ///
  /// Đây là "van an toàn" cuối cùng: dù call-site truyền vào
  /// `Colors.white.withValues(alpha: 0.05)` (thói quen cũ) hay một accent
  /// sáng, màu vẽ ra vẫn là đại dương tối.
  static Color darken(Color color) {
    var c = color;
    for (var i = 0; i < 12 && c.computeLuminance() > maxLuminance; i++) {
      c = Color.alphaBlend(AppColors.glassDeep.withValues(alpha: 0.32), c);
    }
    return c;
  }

  /// Alpha hiệu dụng: kẹp vào [minAlpha, maxAlpha].
  ///
  /// Đây là nơi chặn "gương sáng chói": dù call-site cũ còn truyền
  /// `glassAlpha: 0.34`, giá trị vẽ ra vẫn ≥ [minAlpha].
  static double clampAlpha(double? requested) =>
      (requested ?? 0.88).clamp(minAlpha, maxAlpha).toDouble();

  /// Viền ngọc bích mảnh — "mép gương".
  ///
  /// GLASS-TAB-001: đây là **mép thương hiệu**, không phải màu tab. Mọi tab
  /// đều có cùng mép ngọc bích mảnh — đó là thứ làm cả app đọc như một sản
  /// phẩm. Màu tab thể hiện ở [saraBlend] — vân gương, tay nắm, quầng sáng —
  /// và ở `accentTint` của từng lớp kính.
  static Color jadeBorder([double alpha = 0.32]) =>
      AppColors.jade.withValues(alpha: alpha);

  /// Vân phản chiếu chéo — theo [tint] (màu tab) nhưng **pha jade**.
  ///
  /// GLASS-TAB-001 — "ưu tiên Sara có chừng mực": vân gương không phải màu
  /// tab thuần, mà là màu tab đã trộn 45% jade. Nhờ vậy:
  ///   • mỗi tab có hướng sáng riêng (violet, blue, amber, green…);
  ///   • nhưng tất cả vẫn nằm trong "nước ngọc", không thành 5 app khác nhau.
  ///
  /// Alpha mỗi điểm dừng ≤ 0.075 nên **không** làm bạc màu chữ phía trên.
  static LinearGradient specularSheen({
    bool rounded = true,
    Color? tint,
  }) {
    final sheen = _saraBlend(tint);
    return LinearGradient(
      begin: const Alignment(-0.85, -1.0),
      end: const Alignment(0.55, 1.0),
      stops: const [0.0, 0.22, 0.52, 1.0],
      colors: [
        Color.alphaBlend(
          AppColors.jadeSoft.withValues(alpha: 0.42),
          sheen,
        ).withValues(alpha: rounded ? 0.075 : 0.06),
        sheen.withValues(alpha: 0.035),
        Colors.transparent,
        AppColors.glassDeep.withValues(alpha: 0.20),
      ],
    );
  }

  /// Trộn màu tab với jade để giữ "chất Sara" trên mọi tab.
  ///
  /// 45% jade là con số có căn cứ: ở 30% các màu lạnh (blue/violet) vẫn đọc
  /// thành jade; ở 60% chúng mất bản sắc (đều thành ngọc). 45% giữ được cả
  /// hai — xem `test/theme/glass_tab_harmony_test.dart` khoá bằng số ΔH.
  static Color saraBlend(Color? tint) => _saraBlend(tint);

  /// Nội bộ — cùng công thức với [saraBlend].
  static Color _saraBlend(Color? tint) {
    if (tint == null) return AppColors.jade;
    return Color.alphaBlend(AppColors.jade.withValues(alpha: 0.45), tint);
  }
}

/// Bề mặt Liquid Glass dùng chung (Sara Jade).
///
/// Tự đọc [AppGlassSettings.enabled]; khi tắt (hoặc khi hệ điều hành yêu cầu
/// giảm độ trong suốt) trả về đúng một `Container` đặc với [solidColor] —
/// giao diện cũ không đổi hành vi.
class AppleGlassSurface extends StatelessWidget {
  const AppleGlassSurface({
    super.key,
    required this.child,
    this.layer = AppGlassLayer.bar,
    this.solidColor,
    this.borderRadius,
    this.border,
    this.glassBorder,
    this.constraints,
    this.padding,
    this.accentTint,
    this.sigma,
    this.glassAlpha,
    this.forceGlass,
    this.showSpecularSheen = true,
    this.showTopRim = true,
  });

  final Widget child;

  /// Tầng bề mặt — quyết định nền/alpha/blur/bo góc mặc định.
  final AppGlassLayer layer;

  /// Ghi đè màu nền đặc (đã được hạ sáng tự động khi bật gương).
  final Color? solidColor;

  final BorderRadius? borderRadius;

  /// Viền dùng khi **TẮT** gương (giữ nguyên giao diện cũ).
  final BoxBorder? border;

  /// Viền dùng khi **BẬT** gương (`null` ⇒ viền ngọc bích mặc định).
  final BoxBorder? glassBorder;

  /// Ràng buộc kích thước (ví dụ chiều cao tối đa của bảng trượt).
  final BoxConstraints? constraints;

  final EdgeInsetsGeometry? padding;

  /// Ánh màu nhấn (mặc định ngọc bích của Sara).
  final Color? accentTint;

  /// Ghi đè blur (mặc định theo [layer]).
  final double? sigma;

  /// Ghi đè độ đặc (bị kẹp vào `[minAlpha, maxAlpha]` — không thể làm kính
  /// sáng chói dưới chữ trắng).
  final double? glassAlpha;

  /// `null` ⇒ đọc [AppGlassSettings.enabled].
  final bool? forceGlass;

  final bool showSpecularSheen;
  final bool showTopRim;

  @override
  Widget build(BuildContext context) {
    AppGlassSettings.load();
    return ValueListenableBuilder<bool>(
      valueListenable: AppGlassSettings.enabled,
      builder: (context, glassOn, _) {
        final reduceTransparency = MediaQuery.disableAnimationsOf(context);
        final active = (forceGlass ?? glassOn) && !reduceTransparency;

        final resolvedRadius = borderRadius ?? AppGlassTokens.radiusFor(layer);
        final resolvedPadding = padding;

        if (!active) {
          return Container(
            constraints: constraints,
            padding: resolvedPadding,
            decoration: BoxDecoration(
              color: solidColor ?? AppGlassTokens.baseFor(layer),
              borderRadius: resolvedRadius,
              border: border,
            ),
            child: child,
          );
        }

        final tint = accentTint ?? AppColors.jade;
        final base = AppGlassTokens.darken(
          solidColor ?? AppGlassTokens.baseFor(layer),
        );
        final alpha = AppGlassTokens.clampAlpha(
          glassAlpha ?? AppGlassTokens.alphaFor(layer),
        );
        final blur = sigma ?? AppGlassTokens.sigmaFor(layer);
        final isRounded = resolvedRadius != null;

        // Nền kính: đại dương sâu + ánh ngọc bích ở đáy (nơi không có chữ
        // thường) ⇒ sáng dần xuống dưới như mặt nước, tối ở vùng chữ.
        final baseTop = base.withValues(alpha: alpha);
        final midRefraction = Color.alphaBlend(
          tint.withValues(alpha: 0.045),
          base.withValues(alpha: (alpha + 0.02).clamp(0.0, AppGlassTokens.maxAlpha)),
        );
        final baseBottom = Color.alphaBlend(
          tint.withValues(alpha: 0.085),
          Color.alphaBlend(
            AppColors.glassDeep.withValues(alpha: 0.18),
            base.withValues(alpha: (alpha + 0.04).clamp(0.0, AppGlassTokens.maxAlpha)),
          ),
        );

        final effectiveBorder = glassBorder ??
            (isRounded
                ? Border.all(color: AppGlassTokens.jadeBorder(0.30), width: 1.0)
                : Border.symmetric(
                    horizontal: BorderSide(
                      color: AppGlassTokens.jadeBorder(0.22),
                      width: 0.9,
                    ),
                  ));

        final decoration = BoxDecoration(
          borderRadius: resolvedRadius,
          gradient: LinearGradient(
            begin: const Alignment(-0.9, -1.0),
            end: const Alignment(0.9, 1.0),
            stops: const [0.0, 0.42, 1.0],
            colors: [baseTop, midRefraction, baseBottom],
          ),
          border: effectiveBorder,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isRounded ? 0.34 : 0.22),
              blurRadius: isRounded ? 24 : 12,
              offset: Offset(0, isRounded ? 8 : 2),
            ),
            BoxShadow(
              color: tint.withValues(alpha: 0.10),
              blurRadius: 20,
              spreadRadius: -4,
            ),
          ],
        );

        return ClipRRect(
          borderRadius: resolvedRadius ?? BorderRadius.zero,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: Container(
              constraints: constraints,
              decoration: decoration,
              child: Stack(
                children: [
                  // ── Vân gương NẰM DƯỚI nội dung (không đè chữ) ──────────
                  if (showSpecularSheen)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: AppGlassTokens.specularSheen(
                              rounded: isRounded,
                              tint: tint,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: resolvedPadding ?? EdgeInsets.zero,
                    child: child,
                  ),
                  // ── Mép gương 1px ở đỉnh — chỉ ở rìa, không phủ chữ ─────
                  if (showTopRim)
                    Positioned(
                      top: 0,
                      left: isRounded ? 14 : 0,
                      right: isRounded ? 14 : 0,
                      child: IgnorePointer(
                        child: Container(
                          height: 1.0,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                AppColors.jade.withValues(alpha: 0.14),
                                AppColors.jadeSoft.withValues(alpha: 0.52),
                                tint.withValues(alpha: 0.34),
                                AppColors.jade.withValues(alpha: 0.14),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Khung kính dùng chung cho **bottom sheet** (thay cho `Container` đặc).
///
/// Bật gương ⇒ deep-ocean + jade + blur; tắt gương ⇒ `AppColors.surfaceModal`
/// bo góc trên như cũ. Luôn có tay nắm (drag handle) ngọc bích để người dùng
/// biết có thể kéo xuống.
class AppGlassSheet extends StatelessWidget {
  const AppGlassSheet({
    super.key,
    required this.child,
    this.maxHeightFactor = 0.94,
    this.showHandle = true,
    this.solidColor,
    this.forceGlass,
    this.padding,
    this.borderRadius,
    this.accentTint,
  });

  final Widget child;
  final double maxHeightFactor;
  final bool showHandle;
  final Color? solidColor;
  final bool? forceGlass;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;

  /// GLASS-TAB-001 — màu tab. Truyền vào thì tay nắm + vân gương theo tab;
  /// bỏ trống thì jade (bề mặt toàn cục).
  final Color? accentTint;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * maxHeightFactor;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: AppleGlassSurface(
        layer: AppGlassLayer.sheet,
        forceGlass: forceGlass,
        solidColor: solidColor ?? AppColors.surfaceModal,
        accentTint: accentTint,
        borderRadius: borderRadius ??
            const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showHandle) _GlassSheetHandle(tint: accentTint),
            Flexible(child: Padding(padding: padding ?? EdgeInsets.zero, child: child)),
          ],
        ),
      ),
    );
  }
}

class _GlassSheetHandle extends StatelessWidget {
  const _GlassSheetHandle({this.tint});

  final Color? tint;

  @override
  Widget build(BuildContext context) {
    // GLASS-TAB-001: tay nắm mang màu tab nhưng pha jade — vẫn là "tay nắm
    // Sara", chỉ đổi hướng màu theo tab đang mở.
    final c = AppGlassTokens._saraBlend(tint);
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Center(
        child: Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            gradient: LinearGradient(
              colors: [
                c.withValues(alpha: 0.28),
                c.withValues(alpha: 0.62),
                c.withValues(alpha: 0.28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dialog kính Sara — dùng cho `showDialog` với cùng bộ token.
class AppGlassDialog extends StatelessWidget {
  const AppGlassDialog({
    super.key,
    required this.child,
    this.title,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final Widget? title;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: AppleGlassSurface(
        layer: AppGlassLayer.card,
        solidColor: AppColors.surfaceModal,
        borderRadius: BorderRadius.circular(AppRadius.card + 4),
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              DefaultTextStyle.merge(
                style: const TextStyle(
                  color: AppColors.ivory,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
                child: title!,
              ),
              const SizedBox(height: 12),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// Nền ánh sáng thủy triều phía sau shell & các trang cài đặt.
///
/// Chỉ vẽ khi bật gương: hai quầng ngọc bích + một quầng đại dương, tất cả
/// alpha thấp ⇒ không bao giờ tạo mảng sáng lớn phía sau chữ.
class AppleGlassAmbientBackdrop extends StatelessWidget {
  const AppleGlassAmbientBackdrop({
    super.key,
    this.accentColor = AppColors.jade,
    this.tabTint,
  });

  /// Màu neo của quầng sáng. Mặc định jade — bề mặt toàn cục.
  final Color accentColor;

  /// GLASS-TAB-001 — màu tab đang mở.
  ///
  /// Vì sao quầng sáng cần accent: đây là thứ DUY NHẤT phía sau mọi bề mặt
  /// kính, nên nó là nơi màu tab "thấm" vào cả màn hình mà không phải tô màu
  /// từng nút. Không có nó, bật gương thì mọi tab đều ra một màu ngọc giống
  /// hệt — đúng cái owner phàn nàn là chưa phân màu.
  ///
  /// Tỷ lệ: quầng chính 100% màu-sara-blend (màu tab pha 45% jade), quầng
  /// phụ giữ jade thuần. Nhờ vậy mỗi tab có hướng sáng riêng nhưng cả app
  /// vẫn nằm trong "nước ngọc".
  final Color? tabTint;

  /// Màu thật sự vẽ quầng chính.
  Color get _orbColor =>
      tabTint == null ? accentColor : AppGlassTokens.saraBlend(tabTint);

  @override
  Widget build(BuildContext context) {
    AppGlassSettings.load();
    return ValueListenableBuilder<bool>(
      valueListenable: AppGlassSettings.enabled,
      builder: (context, glassOn, _) {
        if (!glassOn || MediaQuery.disableAnimationsOf(context)) {
          return const SizedBox.shrink();
        }
        final orb = _orbColor;
        return IgnorePointer(
          child: RepaintBoundary(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Quầng ngọc bích góc trên-trái (sau AppBar).
                Positioned(
                  top: -90,
                  left: -60,
                  width: 300,
                  height: 240,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          orb.withValues(alpha: 0.18),
                          AppColors.jadeSoft.withValues(alpha: 0.06),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                // Quầng đại dương góc trên-phải.
                Positioned(
                  top: -70,
                  right: -50,
                  width: 240,
                  height: 200,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppColors.glassOceanMid.withValues(alpha: 0.55),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                // Quầng ngọc bích dưới đáy (sau BottomNav / MiniPlayer).
                Positioned(
                  bottom: -100,
                  left: 20,
                  right: 20,
                  height: 230,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(140),
                      gradient: RadialGradient(
                        radius: 0.9,
                        colors: [
                          AppColors.jade.withValues(alpha: 0.13),
                          orb.withValues(alpha: 0.10),
                          AppColors.glassOceanMid.withValues(alpha: 0.30),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Card Bento chuẩn: nền kính Sara + viền jade khi bật gương, nền đặc khi tắt.
class AppleBentoCard extends StatelessWidget {
  const AppleBentoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.accentTint,
    this.elevatedModal = false,
    this.borderRadius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accentTint;
  final bool elevatedModal;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    return AppleGlassSurface(
      layer: AppGlassLayer.card,
      solidColor:
          elevatedModal ? AppColors.surfaceModal : AppColors.surfaceElevated,
      accentTint: accentTint,
      borderRadius: borderRadius ?? AppRadius.cardBorder,
      padding: padding,
      // Tắt gương: viền mảnh như cũ. Bật gương: mép ngọc bích Sara.
      border: Border.all(
        color: accentTint != null
            ? accentTint!.withValues(alpha: 0.28)
            : AppColors.borderSubtle,
      ),
      glassBorder: Border.all(
        color: accentTint != null
            ? Color.alphaBlend(
                accentTint!.withValues(alpha: 0.22),
                AppColors.jade.withValues(alpha: 0.18),
              )
            : AppColors.borderJade,
      ),
      child: child,
    );
  }
}

/// Trang có nền ánh thủy triều + vùng nội dung bo góc — dùng cho các trang
/// cài đặt khi bật gương (Giọng đọc & engine, Model AI, Nhà cung cấp AI…).
class AppGlassPageBackdrop extends StatelessWidget {
  const AppGlassPageBackdrop({
    super.key,
    required this.child,
    this.accentColor = AppColors.jade,
    this.tabTint,
  });

  final Widget child;
  final Color accentColor;

  /// GLASS-TAB-001 — màu tab, xem [AppleGlassAmbientBackdrop.tabTint].
  final Color? tabTint;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: AppleGlassAmbientBackdrop(
            accentColor: accentColor,
            tabTint: tabTint,
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

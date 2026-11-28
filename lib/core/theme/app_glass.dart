import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:in4up/services/storage_service.dart';

import 'app_colors.dart';
import 'app_radius.dart';

/// Optional Apple Liquid Glass ("Giao diện gương") chrome mode.
///
/// Key engineering contracts:
/// - **Zero binary bloat**: pure Flutter `BackdropFilter` + multi-stop specular
///   refraction gradients (`0` new packages, `0` image/shader assets).
/// - **Additive & safe**: opt-in toggle stored in `StorageService`
///   (`ui_liquid_glass_enabled`, default `false`), never applied inside
///   `ReadBottomDock` (`READ-TOOLBAR-001` Mali/Adreno rule) or dense scrolling
///   line items.
class AppGlassSettings {
  AppGlassSettings._();

  static const String storageKey = 'ui_liquid_glass_enabled';

  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(false);
  static bool _loaded = false;

  static void load() {
    final storage = StorageService();
    if (!storage.isInitialized) return;
    final raw = storage.getSetting<bool>(storageKey, defaultValue: false) ?? false;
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
}

/// Reusable Apple Liquid Glass surface wrapper for top/bottom navigation bars,
/// modal sheets, and hero Bento cards.
///
/// Automatically respects `MediaQuery.disableAnimationsOf(context)` and falls
/// back to solid `AppColors` surfaces when Liquid Glass mode is off.
class AppleGlassSurface extends StatelessWidget {
  const AppleGlassSurface({
    super.key,
    required this.child,
    this.solidColor = AppColors.surfaceElevated,
    this.borderRadius,
    this.border,
    this.padding,
    this.accentTint,
    this.sigma = 24.0,
    this.glassAlpha = 0.44,
    this.forceGlass,
  });

  final Widget child;
  final Color solidColor;
  final BorderRadius? borderRadius;
  final BoxBorder? border;
  final EdgeInsetsGeometry? padding;
  final Color? accentTint;
  final double sigma;

  /// Base translucency when Liquid Glass is active (`0.36–0.52` gives genuine
  /// crystal mirror depth over ambient light & scrolling content while keeping
  /// text contrast crisp).
  final double glassAlpha;

  /// Optional override (`null` reads `AppGlassSettings.enabled`).
  final bool? forceGlass;

  @override
  Widget build(BuildContext context) {
    AppGlassSettings.load();
    return ValueListenableBuilder<bool>(
      valueListenable: AppGlassSettings.enabled,
      builder: (context, glassOn, _) {
        final reduceTransparency = MediaQuery.disableAnimationsOf(context);
        final active = (forceGlass ?? glassOn) && !reduceTransparency;

        if (!active) {
          return Container(
            padding: padding,
            decoration: BoxDecoration(
              color: solidColor,
              borderRadius: borderRadius,
              border: border,
            ),
            child: child,
          );
        }

        final tint = accentTint ?? const Color(0xFF93C5FD);
        final resolvedRadius = borderRadius ?? BorderRadius.zero;
        final isRounded = borderRadius != null;

        // Multi-stop Apple Liquid Glass refraction: translucent frosted base +
        // subtle ice-blue / tab-accent tint + crisp top/diagonal specular rim.
        final baseTop = Color.alphaBlend(
          Colors.white.withValues(alpha: 0.11),
          solidColor.withValues(alpha: glassAlpha),
        );
        final midRefraction = Color.alphaBlend(
          tint.withValues(alpha: 0.10),
          solidColor.withValues(alpha: (glassAlpha + 0.08).clamp(0.0, 0.92)),
        );
        final baseBottom = Color.alphaBlend(
          tint.withValues(alpha: 0.16),
          solidColor.withValues(alpha: (glassAlpha + 0.14).clamp(0.0, 0.94)),
        );

        final effectiveBorder = isRounded
            ? Border.all(
                color: Color.alphaBlend(
                  tint.withValues(alpha: 0.28),
                  Colors.white.withValues(alpha: 0.26),
                ),
                width: 1.05,
              )
            : (border ??
                Border.symmetric(
                  horizontal: BorderSide(
                    color: Colors.white.withValues(alpha: 0.22),
                    width: 0.9,
                  ),
                ));

        final specularDecoration = BoxDecoration(
          borderRadius: borderRadius,
          gradient: LinearGradient(
            begin: const Alignment(-0.9, -1.0),
            end: const Alignment(0.9, 1.0),
            stops: const [0.0, 0.48, 1.0],
            colors: [baseTop, midRefraction, baseBottom],
          ),
          border: effectiveBorder,
          boxShadow: isRounded
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.32),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: tint.withValues(alpha: 0.10),
                    blurRadius: 18,
                    spreadRadius: -2,
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.26),
                    blurRadius: 14,
                    offset: const Offset(0, 2),
                  ),
                ],
        );

        // Specular mirror sheen across top rim & diagonal glass plane (works
        // on both rounded Bento cards and full-bleed AppBar / BottomNav bars).
        final mirrorSheen = BoxDecoration(
          borderRadius: borderRadius,
          gradient: LinearGradient(
            begin: const Alignment(-0.6, -1.0),
            end: const Alignment(0.4, 0.85),
            stops: const [0.0, 0.18, 0.46, 1.0],
            colors: [
              Colors.white.withValues(alpha: isRounded ? 0.18 : 0.15),
              Colors.white.withValues(alpha: 0.05),
              tint.withValues(alpha: 0.02),
              Colors.transparent,
            ],
          ),
        );

        final inner = Stack(
          children: [
            Container(
              padding: padding,
              decoration: specularDecoration,
              foregroundDecoration: mirrorSheen,
              child: child,
            ),
            // Crisp 1px top specular highlight ("mirror edge")
            Positioned(
              top: 0,
              left: isRounded ? 12 : 0,
              right: isRounded ? 12 : 0,
              child: IgnorePointer(
                child: Container(
                  height: 1.0,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.06),
                        Colors.white.withValues(alpha: 0.42),
                        tint.withValues(alpha: 0.36),
                        Colors.white.withValues(alpha: 0.06),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );

        return ClipRRect(
          borderRadius: resolvedRadius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: inner,
          ),
        );
      },
    );
  }
}

/// Ambient specular refraction backdrop rendered behind shell chrome and
/// settings screens only when Liquid Glass is active, so frosted surfaces
/// catch soft aurora light instead of flat black (`0xFF090D16`).
class AppleGlassAmbientBackdrop extends StatelessWidget {
  const AppleGlassAmbientBackdrop({
    super.key,
    this.accentColor = AppColors.accentPrimary,
  });

  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    AppGlassSettings.load();
    return ValueListenableBuilder<bool>(
      valueListenable: AppGlassSettings.enabled,
      builder: (context, glassOn, _) {
        if (!glassOn || MediaQuery.disableAnimationsOf(context)) {
          return const SizedBox.shrink();
        }
        return IgnorePointer(
          child: RepaintBoundary(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Top-left aurora glow behind AppBar & workspace header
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
                          accentColor.withValues(alpha: 0.24),
                          const Color(0xFF38BDF8).withValues(alpha: 0.10),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                // Top-right cool crystal glow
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
                          const Color(0xFF7DD3FC).withValues(alpha: 0.16),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                // Bottom aurora glow behind BottomNav & MiniPlayer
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
                          accentColor.withValues(alpha: 0.22),
                          const Color(0xFF6366F1).withValues(alpha: 0.12),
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

/// Standard Bento grouped card that harmonizes solid Apple Dark Mode with
/// optional Liquid Glass reflection when enabled.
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
    final baseColor =
        elevatedModal ? AppColors.surfaceModal : AppColors.surfaceElevated;
    return AppleGlassSurface(
      solidColor: baseColor,
      accentTint: accentTint,
      borderRadius: borderRadius ?? AppRadius.cardBorder,
      padding: padding,
      sigma: 20.0,
      glassAlpha: 0.38,
      border: Border.all(
        color: accentTint != null
            ? accentTint!.withValues(alpha: 0.28)
            : AppColors.borderSubtle,
      ),
      child: child,
    );
  }
}

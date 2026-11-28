import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:in4up/services/storage_service.dart';

import 'app_colors.dart';
import 'app_radius.dart';

/// Optional Apple Liquid Glass ("Giao diện gương") chrome mode.
///
/// Key engineering contracts:
/// - **Zero binary bloat**: pure Flutter `BackdropFilter` + specular linear
///   gradients (`0` new packages, `0` image/shader assets, `< 5 KB` code).
/// - **Additive & safe**: opt-in toggle stored in `StorageService` (`ui_liquid_glass_enabled`,
///   default `false`), never applied inside `ReadBottomDock` (`READ-TOOLBAR-001`
///   Mali/Adreno rule) or dense scrolling line items.
class AppGlassSettings {
  AppGlassSettings._();

  static const String storageKey = 'ui_liquid_glass_enabled';

  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(false);
  static bool _loaded = false;

  static void load() {
    final storage = StorageService();
    if (_loaded || !storage.isInitialized) return;
    _loaded = true;
    final raw = storage.getSetting<bool>(storageKey, defaultValue: false);
    enabled.value = raw ?? false;
  }

  static Future<void> setEnabled(bool next) async {
    if (enabled.value == next) return;
    enabled.value = next;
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
    this.sigma = 18.0,
    this.forceGlass,
  });

  final Widget child;
  final Color solidColor;
  final BorderRadius? borderRadius;
  final BoxBorder? border;
  final EdgeInsetsGeometry? padding;
  final Color? accentTint;
  final double sigma;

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

        final tint = accentTint ?? Colors.white;
        final resolvedRadius = borderRadius ?? BorderRadius.zero;
        final specularDecoration = BoxDecoration(
          borderRadius: borderRadius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              solidColor.withValues(alpha: 0.74),
              Color.alphaBlend(
                tint.withValues(alpha: 0.06),
                solidColor.withValues(alpha: 0.84),
              ),
            ],
          ),
          border: border ??
              Border.all(
                color: Colors.white.withValues(alpha: 0.14),
                width: 0.9,
              ),
          boxShadow: borderRadius != null
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.24),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        );

        final inner = Container(
          padding: padding,
          decoration: specularDecoration,
          foregroundDecoration: borderRadius != null
              ? BoxDecoration(
                  borderRadius: borderRadius,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.32, 1.0],
                    colors: [
                      Colors.white.withValues(alpha: 0.10),
                      Colors.white.withValues(alpha: 0.0),
                      Colors.transparent,
                    ],
                  ),
                )
              : null,
          child: child,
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

/// Standard Bento grouped card that harmonizes solid Apple Dark Mode with
/// optional Liquid Glass reflection when enabled.
class AppleBentoCard extends StatelessWidget {
  const AppleBentoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.accentTint,
    this.elevatedModal = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accentTint;
  final bool elevatedModal;

  @override
  Widget build(BuildContext context) {
    final baseColor =
        elevatedModal ? AppColors.surfaceModal : AppColors.surfaceElevated;
    return AppleGlassSurface(
      solidColor: baseColor,
      accentTint: accentTint,
      borderRadius: AppRadius.cardBorder,
      padding: padding,
      sigma: 14.0,
      border: Border.all(
        color: accentTint != null
            ? accentTint!.withValues(alpha: 0.28)
            : AppColors.borderSubtle,
      ),
      child: child,
    );
  }
}

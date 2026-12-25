import 'package:flutter/material.dart';

/// A reader-local preference. Null storage represents the pre-existing reader
/// appearance; this is distinct from an explicit system selection so existing
/// users do not see their reading surface change after an upgrade.
enum ReadBackground {
  system,
  light,
  sepia,
  dark;

  static ReadBackground? fromStorage(String? value) {
    for (final background in values) {
      if (background.name == value) return background;
    }
    return null;
  }
}

/// Resolved colours for the text reader only; does not change the app theme or
/// the separate Tipiṭaka preference. A null preference leaves legacy rendering
/// untouched. The caller supplies system brightness so changes are observable.
class ReadBackgroundPalette {
  const ReadBackgroundPalette({required this.surface, required this.text});

  final Color surface;
  final Color text;

  static ReadBackgroundPalette? resolve(
    ReadBackground? preference, {
    required Brightness systemBrightness,
    required Color seed,
  }) {
    if (preference == null) return null;
    final mode = preference == ReadBackground.system
        ? (systemBrightness == Brightness.dark
            ? ReadBackground.dark
            : ReadBackground.light)
        : preference;
    if (mode == ReadBackground.sepia) {
      // Same surface and onSurface as the Tipiṭaka reader.
      return const ReadBackgroundPalette(
        surface: Color(0xFFF5EDDC),
        text: Color(0xFF3B332A),
      );
    }
    final brightness = mode == ReadBackground.dark
        ? Brightness.dark
        : Brightness.light;
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
    return ReadBackgroundPalette(
      surface: mode == ReadBackground.dark
          ? const Color(0xFF14110D)
          : scheme.surface,
      text: scheme.onSurface,
    );
  }

  /// Preserve hue when possible while moving toward the palette's foreground
  /// until the requested minimum contrast is reached on the actual surface.
  Color readable(Color foreground, {Color? on, double minimum = 4.52}) {
    final background = on ?? surface;
    final opaque = Color.alphaBlend(foreground, background);
    if (contrast(opaque, background) >= minimum) return opaque;
    final target = contrast(text, background) >= minimum
        ? text
        : (contrast(Colors.black, background) > contrast(Colors.white, background)
            ? Colors.black
            : Colors.white);
    var low = 0.0;
    var high = 1.0;
    for (var i = 0; i < 20; i++) {
      final mid = (low + high) / 2;
      if (contrast(Color.lerp(opaque, target, mid)!, background) >= minimum) {
        high = mid;
      } else {
        low = mid;
      }
    }
    return Color.lerp(opaque, target, high)!;
  }

  static double contrast(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    return ((l1 > l2 ? l1 : l2) + 0.05) /
        ((l1 < l2 ? l1 : l2) + 0.05);
  }
}

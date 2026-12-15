import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/read_background.dart';
import '../../../providers/text_provider.dart';

/// The value is intentionally read from the reader's own preference, not the
/// Tipiṭaka singleton. `null` preserves the legacy surface and text colours.
ReadBackgroundPalette? readBackgroundPalette(BuildContext context) {
  final preference = context.watch<TextProvider>().readBackground;
  return ReadBackgroundPalette.resolve(
    preference,
    systemBrightness: MediaQuery.platformBrightnessOf(context),
    seed: Theme.of(context).colorScheme.primary,
  );
}

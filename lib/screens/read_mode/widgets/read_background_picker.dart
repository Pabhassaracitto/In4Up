import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/platform/safe_haptics.dart';
import 'package:provider/provider.dart';

import '../../../models/read_background.dart';
import '../../../providers/text_provider.dart';

/// Background choices stay inside Aa rather than adding another toolbar icon.
class ReadBackgroundPicker extends StatelessWidget {
  const ReadBackgroundPicker({super.key, this.textProvider});

  final TextProvider? textProvider;

  @override
  Widget build(BuildContext context) {
    final tp = textProvider ?? context.watch<TextProvider>();
    return Wrap(
      spacing: 6,
      runSpacing: 2,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: ChoiceChip(
            key: const ValueKey('read-background-legacy'),
            label: Text(context.uiText('Giao diện cũ')),
            selected: tp.readBackground == null,
            onSelected: (_) {
              SafeHaptics.selectionClick();
              tp.setReadBackground(null);
            },
          ),
        ),
        for (final choice in ReadBackground.values)
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: ChoiceChip(
              key: ValueKey('read-background-${choice.name}'),
              avatar: CircleAvatar(
                backgroundColor: ReadBackgroundPalette.resolve(
                  choice,
                  systemBrightness: MediaQuery.platformBrightnessOf(context),
                  seed: Theme.of(context).colorScheme.primary,
                )!.surface,
                child: const SizedBox.shrink(),
              ),
              label: Text(context.uiText(switch (choice) {
                ReadBackground.system => 'Hệ thống',
                ReadBackground.light => 'Sáng',
                ReadBackground.sepia => 'Sepia',
                ReadBackground.dark => 'Tối',
              })),
              selected: tp.readBackground == choice,
              onSelected: (_) {
                SafeHaptics.selectionClick();
                tp.setReadBackground(choice);
              },
            ),
          ),
      ],
    );
  }
}


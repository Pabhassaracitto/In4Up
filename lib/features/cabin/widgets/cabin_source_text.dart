import 'package:in4up/core/language/localized_material.dart';

import '../models/cabin_text_focus.dart';

/// Plain source remains readable/selectable when old metadata is missing,
/// malformed or stale after an edit. Underline and weight supplement color.
class CabinSourceText extends StatelessWidget {
  const CabinSourceText({super.key, required this.text, this.focus});
  final String text;
  final CabinTextFocus? focus;

  @override
  Widget build(BuildContext context) {
    final selected = focus;
    final style = Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5);
    if (selected == null || !selected.appliesTo(text)) {
      return SelectableText(text, style: style);
    }
    final colors = Theme.of(context).colorScheme;
    return SelectableText.rich(TextSpan(style: style, children: [
      TextSpan(text: text.substring(0, selected.start)),
      TextSpan(text: text.substring(selected.start, selected.end), style: TextStyle(
        backgroundColor: colors.secondaryContainer,
        color: colors.onSecondaryContainer,
        fontWeight: FontWeight.bold,
        decoration: TextDecoration.underline,
      )),
      TextSpan(text: text.substring(selected.end)),
    ]));
  }
}

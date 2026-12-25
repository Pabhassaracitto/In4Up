import 'package:in4up/core/language/localized_material.dart';

import '../../../models/read_background.dart';

/// The annotation belongs inside the source word's layout box. It can wrap
/// within that box when even one transcription exceeds the source column.
class ReadWordIpa extends StatelessWidget {
  const ReadWordIpa({
    super.key,
    required this.span,
    this.inline = false,
    this.palette,
    this.surface,
  });

  final InlineSpan span;
  final ReadBackgroundPalette? palette;
  final Color? surface;

  InlineSpan _readableSpan(InlineSpan span) {
    if (palette == null || span is! TextSpan) return span;
    final style = span.style;
    return TextSpan(
      text: span.text,
      style: style?.color == null
          ? style
          : style!.copyWith(color: palette!.readable(style.color!, on: surface)),
      children: span.children?.map(_readableSpan).toList(),
      recognizer: span.recognizer,
      semanticsLabel: span.semanticsLabel,
      locale: span.locale,
      mouseCursor: span.mouseCursor,
      onEnter: span.onEnter,
      onExit: span.onExit,
      spellOut: span.spellOut,
    );
  }

  /// WidgetSpan already applies the paragraph's scale to its whole child.
  final bool inline;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 1),
      child: RichText(
        text: _readableSpan(span),
        textAlign: TextAlign.center,
        textScaler:
            inline ? TextScaler.noScaling : MediaQuery.textScalerOf(context),
      ),
    );
  }
}

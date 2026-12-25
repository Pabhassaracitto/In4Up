import 'package:in4up/core/language/localized_material.dart';

/// Keeps long bilingual captions compact on phones while leaving the complete
/// text one tap away. Wider layouts show the full content by default.
class CabinExpandableCaptionText extends StatefulWidget {
  const CabinExpandableCaptionText({
    required this.text,
    this.secondaryText,
    required this.compact,
    required this.style,
    this.secondaryStyle,
    super.key,
  });

  final String text;
  final String? secondaryText;
  final bool compact;
  final TextStyle style;
  final TextStyle? secondaryStyle;

  @override
  State<CabinExpandableCaptionText> createState() =>
      _CabinExpandableCaptionTextState();
}

class _CabinExpandableCaptionTextState extends State<CabinExpandableCaptionText> {
  bool _expanded = false;

  bool _isLong(String value) => value.runes.length > 110;
  bool get _hasLongText =>
      _isLong(widget.text) ||
      (widget.secondaryText != null && _isLong(widget.secondaryText!));
  bool get _showToggle => widget.compact && _hasLongText;

  Widget _text(String value, TextStyle style, {required bool collapsed}) => Text(
        value,
        maxLines: collapsed && _isLong(value) ? 2 : null,
        overflow: collapsed && _isLong(value)
            ? TextOverflow.ellipsis
            : TextOverflow.visible,
        style: style,
      );

  @override
  Widget build(BuildContext context) {
    final collapsed = _showToggle && !_expanded;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _text(widget.text, widget.style, collapsed: collapsed),
        if (widget.secondaryText != null && widget.secondaryText!.isNotEmpty) ...[
          const SizedBox(height: 6),
          _text(
            widget.secondaryText!,
            widget.secondaryStyle ?? widget.style,
            collapsed: collapsed,
          ),
        ],
        if (_showToggle)
          TextButton(
            onPressed: () => setState(() => _expanded = !_expanded),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              alignment: Alignment.centerLeft,
            ),
            child: Text(
              context.uiText(_expanded ? 'Thu gọn' : 'Mở rộng'),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}

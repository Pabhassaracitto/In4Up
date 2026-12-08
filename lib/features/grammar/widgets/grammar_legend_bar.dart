import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

import '../models/grammar_category.dart';
import '../models/grammar_highlight_settings.dart';
import '../models/grammar_palette.dart';

class GrammarLegendBar extends StatelessWidget {
  final GrammarHighlightSettings settings;
  final GrammarPalette palette;
  final ValueChanged<GrammarCategory>? onToggleCategory;
  final bool toolbarStyle;
  final bool compact;
  final bool horizontalScroll;
  final bool showHandle;
  /// Hide the legend without changing the enabled grammar categories.
  final VoidCallback? onDismiss;

  const GrammarLegendBar({
    super.key,
    required this.settings,
    required this.palette,
    this.onToggleCategory,
    this.toolbarStyle = false,
    this.compact = false,
    this.horizontalScroll = false,
    this.showHandle = false,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    if (!settings.showLegend) return const SizedBox.shrink();

    // A legend is a key, not a filtered list that loses categories when tapped.
    // Keep disabled categories discoverable; a tap can restore them.
    final categories = GrammarCategory.values.toList()
      ..sort((a, b) => a.referenceStyleIndex.compareTo(b.referenceStyleIndex));

    final emptyText = Text(
      'Chưa có nhóm từ loại nào đang bật.',
      style: TextStyle(
        color: Colors.grey[400],
        fontSize: compact ? 11 : 11.5,
        height: 1.4,
      ),
    );

    final chipWidgets =
        categories.map((category) => _buildChip(context, category)).toList();
    final content = categories.isEmpty
        ? emptyText
        : horizontalScroll
            ? SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: chipWidgets),
              )
            : Wrap(
                spacing: 8,
                runSpacing: 8,
                children: chipWidgets,
              );

    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 10 : 12,
        showHandle ? 8 : (compact ? 8 : 10),
        compact ? 10 : 12,
        compact ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: toolbarStyle
            ? AppSurfaceTone.elevated.withValues(alpha: 0.92)
            : Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(toolbarStyle ? 16 : 12),
        border: Border.all(
          color: toolbarStyle
              ? Colors.white.withValues(alpha: 0.09)
              : Colors.white.withValues(alpha: 0.06),
        ),
        boxShadow: toolbarStyle
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showHandle) ...[
            Center(
              child: Container(
                width: compact ? 26 : 32,
                height: 4,
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: content),
              if (onDismiss != null)
                IconButton(
                  tooltip: context.uiText('Ẩn chú giải'),
                  icon: const Icon(Icons.close, size: 17, color: Colors.white70),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  onPressed: onDismiss,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChip(BuildContext context, GrammarCategory category) {
    final style = palette.styleFor(category);
    const showLabel = true;
    final visible = settings.isVisible(category);
    final child = Container(
      margin: EdgeInsets.only(right: horizontalScroll ? 8 : 0),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 10,
        vertical: compact ? 5 : 6,
      ),
      decoration: BoxDecoration(
        color: style.color.withValues(alpha: toolbarStyle ? 0.18 : 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: style.color.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 7 : 8,
            height: compact ? 7 : 8,
            decoration: BoxDecoration(
              color: style.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            category.shortCode,
            style: TextStyle(
              color: style.color,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
          if (showLabel) ...[
            const SizedBox(width: 6),
            Text(
              context.uiText(category.labelVi),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );

    return Tooltip(
      message: context.uiText(category.labelVi),
      child: Semantics(
        label: context.uiText(category.labelVi), toggled: visible,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onToggleCategory == null ? null : () => onToggleCategory!(category),
            child: Opacity(opacity: visible ? 1 : 0.55, child: child),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';

import '../models/vocabulary_type.dart';
import '../services/vocabulary/vocab_context_link.dart';

/// Chọn từ/cụm muốn lưu cùng câu. Mặc định không chọn — không tự lưu.
class VocabRelatedWordPicker extends StatelessWidget {
  final List<VocabRelatedSpan> spans;
  final Set<String> selectedKeys;
  final bool Function(String text) alreadySaved;
  final ValueChanged<VocabRelatedSpan> onToggle;
  final bool truncated;

  const VocabRelatedWordPicker({
    super.key,
    required this.spans,
    required this.selectedKeys,
    required this.alreadySaved,
    required this.onToggle,
    this.truncated = false,
  });

  @override
  Widget build(BuildContext context) {
    if (spans.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey('vocab-related-word-picker'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        material.Text(
          context.uiText('Từ liên quan'),
          style: const material.TextStyle(
            color: material.Colors.white,
            fontSize: 14,
            fontWeight: material.FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        material.Text(
          context.uiText(VocabContextLink.chooseHint),
          style: const material.TextStyle(
            color: material.Colors.white70,
            fontSize: 13,
            height: 1.35,
          ),
        ),
        if (truncated) ...[
          const SizedBox(height: 4),
          material.Text(
            context.uiText(
              'Chỉ hiện 40 gợi ý đầu. Phần còn lại không được tự lưu.',
            ),
            style: const material.TextStyle(
              color: material.Colors.white54,
              fontSize: 12,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final span in spans)
              _RelatedChip(
                span: span,
                selected: selectedKeys.contains(VocabContextLink.selectionKey(span)),
                saved: alreadySaved(span.text),
                onToggle: () => onToggle(span),
              ),
          ],
        ),
      ],
    );
  }
}

class _RelatedChip extends StatelessWidget {
  final VocabRelatedSpan span;
  final bool selected;
  final bool saved;
  final VoidCallback onToggle;

  const _RelatedChip({
    required this.span,
    required this.selected,
    required this.saved,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final kind = span.type == VocabularyType.word
        ? context.uiText('Gợi ý từ')
        : context.uiText('Gợi ý cụm');
    final savedLabel = saved ? context.uiText(VocabContextLink.alreadySavedLabel) : '';
    final action = selected
        ? context.uiText('Bỏ chọn từ liên quan')
        : context.uiText('Chọn từ liên quan');
    return Semantics(
      button: true,
      selected: selected,
      label: '$action ${span.text}. $kind. $savedLabel'.trim(),
      child: FilterChip(
        key: ValueKey('vocab-related-${VocabContextLink.selectionKey(span)}'),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
        showCheckmark: true,
        selected: selected,
        onSelected: (_) => onToggle(),
        selectedColor: AppColors.success.withValues(alpha: 0.28),
        backgroundColor: Colors.white.withValues(alpha: 0.06),
        checkmarkColor: AppColors.textPrimary,
        side: BorderSide(
          color: selected
              ? AppColors.success
              : Colors.white.withValues(alpha: 0.24),
        ),
        label: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Chữ của người dùng — không đi qua shim dịch chrome.
              material.Text(
                span.text,
                maxLines: 2,
                overflow: material.TextOverflow.ellipsis,
                style: const material.TextStyle(
                  color: material.Colors.white,
                  fontSize: 14,
                  fontWeight: material.FontWeight.w600,
                ),
              ),
              material.Text(
                saved ? '$kind · $savedLabel' : kind,
                maxLines: 1,
                overflow: material.TextOverflow.ellipsis,
                style: const material.TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

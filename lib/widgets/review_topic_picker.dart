// VOCAB-TOPIC-REVIEW-001 (THƯ-34) — nút + bảng chọn chủ đề cho hàng ôn.
// Dùng chung cho ReviewTab, Cài đặt ôn tập (Vườn Nhớ) và menu WordList.

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/app_spacing.dart';

import '../models/review_topic_scope.dart';

/// Mở bảng chọn chủ đề. Trả về `null` khi hủy (giữ nguyên lựa chọn cũ).
///
/// [topicCounts]: chủ đề → số từ. Chủ đề đang chọn nhưng không còn từ nào vẫn
/// được liệt kê để người dùng thấy và bỏ chọn được.
Future<ReviewTopicScope?> showReviewTopicPicker(
  BuildContext context, {
  required Map<String, int> topicCounts,
  required ReviewTopicScope initial,
}) =>
    showAppGlassModalSheet<ReviewTopicScope>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        top: false,
        child: _ReviewTopicPicker(topicCounts: topicCounts, initial: initial),
      ),
    );

class _ReviewTopicPicker extends StatefulWidget {
  const _ReviewTopicPicker({required this.topicCounts, required this.initial});

  final Map<String, int> topicCounts;
  final ReviewTopicScope initial;

  @override
  State<_ReviewTopicPicker> createState() => _ReviewTopicPickerState();
}

class _ReviewTopicPickerState extends State<_ReviewTopicPicker> {
  late ReviewTopicScope _scope = widget.initial;

  late final List<String> _topics = {
    ...widget.topicCounts.keys,
    ...widget.initial.topics,
  }.toList()
    ..sort((a, b) {
      final byText = a.toLowerCase().compareTo(b.toLowerCase());
      return byText != 0 ? byText : a.compareTo(b);
    });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xs),
              child: Text(
                'Chủ đề ôn tập',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Text(
                _topics.isEmpty
                    ? 'Chưa có chủ đề nào trong WordList.'
                    : 'Mở lại app sẽ trở về ôn tất cả chủ đề.',
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textSecondary),
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _topics.length + 1,
                itemBuilder: (context, index) => index == 0
                    ? CheckboxListTile(
                        key: const Key('review-topic-all'),
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: AppColors.success,
                        value: _scope.isAll,
                        onChanged: (_) => setState(
                            () => _scope = const ReviewTopicScope.all()),
                        title: const Text('Tất cả chủ đề'),
                      )
                    : _topicTile(context, _topics[index - 1]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      key: const Key('review-topic-cancel'),
                      style: TextButton.styleFrom(
                          minimumSize: const Size(0, 48)),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Hủy'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton(
                      key: const Key('review-topic-apply'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        backgroundColor: AppColors.success,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(context, _scope),
                      child: const Text('Áp dụng'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topicTile(BuildContext context, String topic) => CheckboxListTile(
        key: ValueKey('review-topic:$topic'),
        controlAffinity: ListTileControlAffinity.leading,
        activeColor: AppColors.success,
        value: _scope.topics.contains(topic),
        onChanged: (_) => setState(() => _scope = _scope.toggled(topic)),
        // Tên chủ đề là nội dung người dùng ⇒ Text gốc, không qua shim dịch.
        title: material.Text(topic),
        subtitle: material.Text(
          context.uiText('${widget.topicCounts[topic] ?? 0} từ'),
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      );
}

/// Hàng hiển thị phạm vi đang áp dụng; chạm để mở bảng chọn.
class ReviewTopicScopeButton extends StatelessWidget {
  const ReviewTopicScopeButton({
    super.key,
    required this.scope,
    required this.topicCounts,
    required this.onChanged,
  });

  final ReviewTopicScope scope;
  final Map<String, int> topicCounts;
  final ValueChanged<ReviewTopicScope> onChanged;

  @override
  Widget build(BuildContext context) {
    final topics = scope.topics;
    final value = topics.isEmpty
        ? context.uiText('Tất cả chủ đề')
        : topics.length == 1
            ? topics.first
            : context.uiText('Đã chọn ${topics.length} chủ đề');
    return Semantics(
      button: true,
      label: context.uiText('Chủ đề ôn tập'),
      value: value,
      excludeSemantics: true,
      onTap: () => _pick(context),
      child: InkWell(
        key: const Key('review-topic-scope'),
        onTap: () => _pick(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              children: [
                Icon(
                  Icons.folder_outlined,
                  size: 20,
                  color: scope.isAll
                      ? AppColors.textSecondary
                      : AppColors.success,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: material.Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      color: scope.isAll
                          ? AppColors.textSecondary
                          : AppColors.success,
                    ),
                  ),
                ),
                const Icon(Icons.expand_more,
                    size: 20, color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final picked = await showReviewTopicPicker(
      context,
      topicCounts: topicCounts,
      initial: scope,
    );
    if (picked != null && context.mounted) onChanged(picked);
  }
}

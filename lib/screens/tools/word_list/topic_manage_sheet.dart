// VOCAB-TOPIC-MANAGE-001 (THƯ-54) — bảng quản lý XOÁ / GỘP chủ đề Wordlist.
//
// Ba bước: danh sách chủ đề + số từ → chọn thao tác & đích → XEM TRƯỚC rồi mới
// xác nhận ghi. Mọi bước đều Hủy được; chỉ bấm xác nhận mới gọi provider ghi
// qua journal bền vững. Tên chủ đề là nội dung người dùng ⇒ render nguyên văn
// bằng material.Text, KHÔNG đi qua shim dịch; mọi nhãn giao diện qua uiText().

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/app_spacing.dart';
import 'package:in4up/core/theme/app_typography.dart';

import '../../../providers/vocabulary_provider.dart';
import '../../../services/vocabulary/vocab_topic_manager.dart';

enum _TopicManageStep { list, configure, preview }

Future<TopicMutationResult?> showTopicManageSheet(
  BuildContext context, {
  required VocabularyProvider provider,
  String? initialSource,
  TopicOperationKind initialKind = TopicOperationKind.delete,
}) =>
    showAppGlassModalSheet<TopicMutationResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        top: false,
        child: _TopicManageSheet(
          provider: provider,
          initialSource: initialSource,
          initialKind: initialKind,
        ),
      ),
    );

class _TopicManageSheet extends StatefulWidget {
  const _TopicManageSheet({
    required this.provider,
    this.initialSource,
    required this.initialKind,
  });

  final VocabularyProvider provider;
  final String? initialSource;
  final TopicOperationKind initialKind;

  @override
  State<_TopicManageSheet> createState() => _TopicManageSheetState();
}

class _TopicManageSheetState extends State<_TopicManageSheet> {
  late _TopicManageStep _step = widget.initialSource == null
      ? _TopicManageStep.list
      : _TopicManageStep.configure;
  late TopicOperationKind _kind = widget.initialKind;
  late String? _source = widget.initialSource;
  String _target = '';
  bool _targetIsNew = false;
  bool _busy = false;
  String? _error;

  List<String> get _topics {
    final topics = widget.provider.allTopics.toList()
      ..sort((a, b) {
        final byText = a.toLowerCase().compareTo(b.toLowerCase());
        return byText != 0 ? byText : a.compareTo(b);
      });
    return topics;
  }

  void _choose(TopicOperationKind kind, String source) {
    setState(() {
      _kind = kind;
      _source = source;
      _target = '';
      _targetIsNew = false;
      _step = _TopicManageStep.configure;
      _error = null;
    });
  }

  String? _validateTarget() {
    final source = (_source ?? '').trim();
    final target = _target.trim();
    if (_kind != TopicOperationKind.merge) return null;
    if (target.isEmpty) return context.uiText('Nhập tên chủ đề đích.');
    if (target == source) {
      return context.uiText('Chủ đề đích phải khác chủ đề nguồn.');
    }
    return null;
  }

  String get _lockedMessage =>
      context.uiText('Có thao tác chủ đề chưa phục hồi — hãy khởi động lại ứng dụng.');

  void _goPreview() {
    if (widget.provider.topicOpsLocked) {
      setState(() => _error = _lockedMessage);
      return;
    }
    final validation = _validateTarget();
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    setState(() {
      _error = null;
      _step = _TopicManageStep.preview;
    });
  }

  Future<void> _confirm(TopicChangePlan plan) async {
    setState(() => _busy = true);
    final result = _kind == TopicOperationKind.delete
        ? await widget.provider.deleteTopic(plan.source)
        : await widget.provider.mergeTopic(plan.source, plan.target ?? '');
    if (!mounted) return;
    if (result.ok) {
      Navigator.pop(context, result);
      return;
    }
    setState(() {
      _busy = false;
      _error = switch (result.failure) {
        TopicMutationFailure.stale =>
          context.uiText('Dữ liệu đã thay đổi; hãy xem lại rồi thử lại.'),
        TopicMutationFailure.write =>
          result.rolledBack
              ? context.uiText('Không ghi được; mọi thay đổi đã được hoàn tác.')
              : context.uiText(
                  'Lỗi ghi chưa hoàn tác được; hãy khởi động lại ứng dụng.'),
        _ => context.uiText('Chủ đề nguồn không còn tồn tại.'),
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.lg, AppSpacing.sm, AppSpacing.xs),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Quản lý chủ đề',
                      style: const TextStyle(
                        fontSize: AppTypography.titleSize,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: context.uiText('Hủy'),
                    child: IconButton(
                      key: const Key('topic-manage-close'),
                      constraints: const BoxConstraints(
                          minWidth: AppSpacing.minTouchTarget,
                          minHeight: AppSpacing.minTouchTarget),
                      icon: const Icon(Icons.close, color: AppColors.textSecondary),
                      tooltip: context.uiText('Hủy'),
                      onPressed: _busy ? null : () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
            ),
            if (_step == _TopicManageStep.list) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Text(
                  'Xóa nhãn chủ đề khỏi từ, không xóa từ; gộp chỉ thay nhãn và giữ tiến độ học.',
                  style: const TextStyle(
                      fontSize: AppTypography.footnoteSize,
                      color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Flexible(child: _buildTopicList()),
            ] else if (_step == _TopicManageStep.configure) ...[
              Flexible(child: _buildConfigure()),
            ] else ...[
              Flexible(child: _buildPreview()),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTopicList() {
    final topics = _topics;
    final counts = widget.provider.topicWordCounts;
    if (topics.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Text(
          'Chưa có chủ đề nào để quản lý.',
          style: const TextStyle(
              fontSize: AppTypography.bodySize, color: AppColors.textSecondary),
        ),
      );
    }
    // Phản hồi HUB: phiên còn lượt chủ đề chưa phục hồi ⇒ khóa thao tác và
    // báo rõ ngay trong bảng, không để người dùng ghi đè dữ liệu nửa vời.
    final locked = widget.provider.topicOpsLocked;
    return ListView.builder(
      shrinkWrap: true,
      itemCount: topics.length + (locked ? 1 : 0),
      itemBuilder: (context, index) {
        if (locked && index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, 0),
            child: Text(
              _lockedMessage,
              style: const TextStyle(
                  fontSize: AppTypography.footnoteSize,
                  color: AppColors.danger),
            ),
          );
        }
        final topic = topics[locked ? index - 1 : index];
        return Semantics(
          container: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              children: [
                Expanded(
                  child: ListTile(
                    key: ValueKey('topic-manage-row:$topic'),
                    minVerticalPadding: AppSpacing.sm,
                    title: material.Text(
                      topic,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: AppTypography.bodySize,
                          color: Colors.white),
                    ),
                    subtitle: material.Text(
                      context.uiText('${counts[topic] ?? 0} từ'),
                      style: const TextStyle(
                          fontSize: AppTypography.footnoteSize,
                          color: AppColors.textSecondary),
                    ),
                  ),
                ),
                IconButton(
                  key: ValueKey('topic-manage-delete:$topic'),
                  constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget),
                  icon: const Icon(Icons.delete_outline,
                      color: AppColors.danger),
                  tooltip: context.uiText('Xóa'),
                  onPressed: locked
                      ? null
                      : () => _choose(TopicOperationKind.delete, topic),
                ),
                IconButton(
                  key: ValueKey('topic-manage-merge:$topic'),
                  constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget),
                  icon: const Icon(Icons.merge_type,
                      color: AppColors.textSecondary),
                  tooltip: context.uiText('Gộp'),
                  onPressed: locked
                      ? null
                      : () => _choose(TopicOperationKind.merge, topic),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildConfigure() {
    final counts = widget.provider.topicWordCounts;
    final targets = _topics.where((t) => t != _source).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _kind == TopicOperationKind.delete
                    ? 'Xác nhận xóa nhãn chủ đề'
                    : 'Xác nhận gộp chủ đề',
                style: const TextStyle(
                    fontSize: AppTypography.headlineSize,
                    fontWeight: FontWeight.bold,
                    color: Colors.white),
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Chủ đề nguồn',
                  style: const TextStyle(
                      fontSize: AppTypography.footnoteSize,
                      color: AppColors.textSecondary)),
              const SizedBox(height: AppSpacing.xxs),
              material.Text(
                _source ?? '',
                style: const TextStyle(
                    fontSize: AppTypography.bodySize,
                    fontWeight: FontWeight.bold,
                    color: Colors.white),
              ),
              const SizedBox(height: AppSpacing.xs),
              material.Text(
                context.uiText('${counts[_source] ?? 0} từ'),
                style: const TextStyle(
                    fontSize: AppTypography.footnoteSize,
                    color: AppColors.textSecondary),
              ),
              if (_kind == TopicOperationKind.merge) ...[
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        key: const Key('topic-merge-existing'),
                        label: Text('Chọn chủ đề đích có sẵn',
                            style: const TextStyle(
                                fontSize: AppTypography.footnoteSize)),
                        selected: !_targetIsNew,
                        onSelected: (_) => setState(() {
                          _targetIsNew = false;
                          _target = '';
                          _error = null;
                        }),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: ChoiceChip(
                        key: const Key('topic-merge-new'),
                        label: Text('Nhập tên chủ đề đích mới',
                            style: const TextStyle(
                                fontSize: AppTypography.footnoteSize)),
                        selected: _targetIsNew,
                        onSelected: (_) => setState(() {
                          _targetIsNew = true;
                          _target = '';
                          _error = null;
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                if (_targetIsNew) ...[
                  Text('Chủ đề đích mới',
                      style: const TextStyle(
                          fontSize: AppTypography.footnoteSize,
                          color: AppColors.textSecondary)),
                  TextField(
                    key: const Key('topic-merge-target-input'),
                    style: const TextStyle(
                        fontSize: AppTypography.bodySize, color: Colors.white),
                    decoration: InputDecoration(
                      hintStyle: TextStyle(
                          fontSize: AppTypography.footnoteSize,
                          color: AppColors.textMuted),
                      enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: AppColors.textMuted)),
                      focusedBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(color: AppColors.accentRead)),
                    ),
                    onChanged: (v) => setState(() {
                      _target = v;
                      _error = null;
                    }),
                  ),
                ] else ...[
                  Text('Chủ đề đích',
                      style: const TextStyle(
                          fontSize: AppTypography.footnoteSize,
                          color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpacing.xs),
                  targets.isEmpty
                      ? Text('Chưa có chủ đề nào để quản lý.',
                          style: const TextStyle(
                              fontSize: AppTypography.footnoteSize,
                              color: AppColors.textSecondary))
                      : SizedBox(
                          height: 180,
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: targets.length,
                            itemBuilder: (context, index) {
                              final t = targets[index];
                              return RadioListTile<String>(
                                key: ValueKey('topic-merge-target:$t'),
                                dense: true,
                                value: t,
                                groupValue: _target.isEmpty ? null : _target,
                                activeColor: AppColors.success,
                                title: material.Text(
                                  t,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: AppTypography.bodySize,
                                      color: Colors.white),
                                ),
                                subtitle: material.Text(
                                  context.uiText('${counts[t] ?? 0} từ'),
                                  style: const TextStyle(
                                      fontSize: AppTypography.footnoteSize,
                                      color: AppColors.textSecondary),
                                ),
                                onChanged: (v) => setState(() {
                                  _target = v ?? '';
                                  _error = null;
                                }),
                              );
                            },
                          ),
                        ),
                ],
              ],
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _error!,
                  style: const TextStyle(
                      fontSize: AppTypography.footnoteSize,
                      color: AppColors.danger),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: TextButton(
                  style: TextButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.minTouchTarget)),
                  onPressed: () => setState(() {
                    _step = _TopicManageStep.list;
                    _error = null;
                  }),
                  child: Text('Quay lại'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton(
                  key: const Key('topic-manage-preview'),
                  style: FilledButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.minTouchTarget),
                      backgroundColor: AppColors.accentRead),
                  onPressed: _goPreview,
                  child: Text('Xem trước'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPreview() {
    TopicChangePlan? plan;
    String? planError;
    try {
      plan = widget.provider.previewTopicChange(
        kind: _kind,
        source: _source ?? '',
        target: _kind == TopicOperationKind.merge ? _target : null,
      );
    } on TopicPlanException catch (e) {
      planError = switch (e.failure) {
        TopicPlanFailure.emptySource =>
          context.uiText('Chủ đề nguồn không còn tồn tại.'),
        TopicPlanFailure.emptyTarget =>
          context.uiText('Nhập tên chủ đề đích.'),
        TopicPlanFailure.sameName =>
          context.uiText('Chủ đề đích phải khác chủ đề nguồn.'),
        TopicPlanFailure.sourceMissing =>
          context.uiText('Chủ đề nguồn không còn tồn tại.'),
      };
    }

    final impact = plan?.impact;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            children: [
              Text(
                'Tác động',
                style: const TextStyle(
                    fontSize: AppTypography.headlineSize,
                    fontWeight: FontWeight.bold,
                    color: Colors.white),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (planError != null)
                Text(planError,
                    style: const TextStyle(
                        fontSize: AppTypography.bodySize,
                        color: AppColors.danger))
              else if (plan != null) ...[
                material.Text(
                  context.uiText('${plan.affectedWordCount} từ chịu tác động'),
                  style: const TextStyle(
                      fontSize: AppTypography.bodySize, color: Colors.white),
                ),
                if (impact != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  if (plan.affectedWordCount == 0)
                    Text(
                      'Chủ đề tự tạo không có từ — chỉ xóa tên chủ đề này.',
                      style: const TextStyle(
                          fontSize: AppTypography.footnoteSize,
                          color: AppColors.textSecondary),
                    ),
                  Text(
                    'Không xóa từ, nghĩa, ví dụ, ảnh, ngữ cảnh, ngôn ngữ hay lịch sử ôn tập.',
                    style: const TextStyle(
                        fontSize: AppTypography.footnoteSize,
                        color: AppColors.textSecondary),
                  ),
                  // Phản hồi HUB: nêu rõ giới hạn LWW nhiều thiết bị ngay
                  // ở bước xem trước, không để người dùng mong đợi quá.
                  Text(
                    'Máy khác sửa cùng từ muộn hơn có thể giữ nhãn cũ sau khi đồng bộ.',
                    style: const TextStyle(
                        fontSize: AppTypography.footnoteSize,
                        color: AppColors.textSecondary),
                  ),
                  if (plan.kind == TopicOperationKind.merge && plan.targetIsNew) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text('Chủ đề đích mới',
                        style: const TextStyle(
                            fontSize: AppTypography.footnoteSize,
                            color: AppColors.success)),
                  ],
                  if (impact.filterTopicAfter != impact.filterTopicBefore) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      plan.kind == TopicOperationKind.merge
                          ? 'Bộ lọc WordList sẽ chuyển sang chủ đề đích.'
                          : 'Bộ lọc WordList sẽ được bỏ.',
                      style: const TextStyle(
                          fontSize: AppTypography.footnoteSize,
                          color: AppColors.textSecondary),
                    ),
                  ],
                  if (impact.scopeChanged) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      impact.scopeBecomesAll
                          ? 'Phạm vi ôn tập chỉ còn chủ đề này ⇒ trở về Tất cả chủ đề.'
                          : (plan.kind == TopicOperationKind.merge
                              ? 'Phạm vi ôn tập sẽ gồm chủ đề đích.'
                              : 'Phạm vi ôn tập sẽ bỏ chủ đề này.'),
                      style: const TextStyle(
                          fontSize: AppTypography.footnoteSize,
                          color: AppColors.textSecondary),
                    ),
                  ],
                ],
                if (plan.changes.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text('Ví dụ thay đổi nhãn',
                      style: const TextStyle(
                          fontSize: AppTypography.footnoteSize,
                          color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpacing.xs),
                  for (final change in plan.changes.take(8))
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          material.Text(
                            change.word,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: AppTypography.bodySize,
                                color: Colors.white),
                          ),
                          material.Text(
                            '${change.before.join(' · ')} → ${change.after.join(' · ')}',
                            style: const TextStyle(
                                fontSize: AppTypography.footnoteSize,
                                color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(_error!,
                    style: const TextStyle(
                        fontSize: AppTypography.footnoteSize,
                        color: AppColors.danger)),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: TextButton(
                  key: const Key('topic-manage-cancel'),
                  style: TextButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.minTouchTarget)),
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _step = _TopicManageStep.configure;
                          _error = null;
                        }),
                  child: Text('Hủy'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton(
                  key: const Key('topic-manage-confirm'),
                  style: FilledButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.minTouchTarget),
                      backgroundColor: _kind == TopicOperationKind.delete
                          ? AppColors.danger
                          : AppColors.success),
                  onPressed: (_busy || plan == null) ? null : () => _confirm(plan!),
                  child: Text(_kind == TopicOperationKind.delete
                      ? 'Xác nhận xóa nhãn chủ đề'
                      : 'Xác nhận gộp chủ đề'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

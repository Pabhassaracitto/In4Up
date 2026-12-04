import 'package:in4up/core/language/localized_material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../learning_goal.dart';

/// Optional inline onboarding; never opens itself, plays audio or uses AI.
class LearningGoalCard extends StatefulWidget {
  final VoidCallback onRead;
  final VoidCallback onListen;
  final VoidCallback onMemorize;
  final LearningGoalStore store;
  final int dueWordCount;

  const LearningGoalCard({
    super.key,
    required this.onRead,
    required this.onListen,
    required this.onMemorize,
    this.store = const LearningGoalStore(),
    this.dueWordCount = 0,
  });

  @override
  State<LearningGoalCard> createState() => _LearningGoalCardState();
}

class _LearningGoalCardState extends State<LearningGoalCard> {
  LearningGoalPreference? _preference;
  bool _saving = false;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final value = await widget.store.load();
      if (mounted) setState(() => _preference = value);
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _save(LearningGoal? goal) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.store.save(goal);
      if (mounted) {
        setState(() => _preference = LearningGoalPreference(
            goal: goal, skipped: goal == null));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.uiText('Chưa lưu được đích học. Hãy thử lại.')),
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _choose() async {
    final goal = await showAppGlassModalSheet<LearningGoal>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final goal in LearningGoal.values)
            ListTile(
              title: Text(context.uiText(learningGoalLabel(goal))),
              subtitle: Text(context.uiText(learningGoalNextStep(goal))),
              onTap: () => Navigator.pop(sheetContext, goal),
            ),
        ]),
      ),
    );
    if (goal != null && mounted) await _save(goal);
  }

  @override
  Widget build(BuildContext context) {
    if (_preference == null) {
      if (!_loadFailed) return const SizedBox.shrink();
      return TextButton(
        onPressed: () { setState(() => _loadFailed = false); _load(); },
        child: Text(context.uiText('Tải lại đích học')),
      );
    }
    final preference = _preference!;
    final goal = preference.goal;
    if (preference.skipped) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(context.uiText('Đích của tôi')),
        trailing: TextButton(
          onPressed: _saving ? null : _choose,
          child: Text(context.uiText('Chọn đích học')),
        ),
      );
    }
    return Container(
      key: const ValueKey('learning-goal-card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: AppRadius.cardBorder,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(context.uiText('Đích của tôi'),
              style: Theme.of(context).textTheme.titleMedium)),
          if (goal != null)
            TextButton(
              onPressed: _saving ? null : _choose,
              child: Text(context.uiText('Đổi đích học')),
            ),
        ]),
        const SizedBox(height: AppSpacing.sm),
        Text(context.uiText(goal == null
            ? 'Chọn điều bạn muốn làm; có thể đổi hoặc bỏ qua.'
            : learningGoalNextStep(goal))),
        if (goal == LearningGoal.memorize) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(context.uiText('${widget.dueWordCount} từ đến hạn ôn; không phải mức hiểu pháp.')),
        ],
        const SizedBox(height: AppSpacing.md),
        Wrap(spacing: AppSpacing.sm, children: [
          FilledButton(
            onPressed: _saving ? null : goal == null ? _choose : () {
              switch (goal) {
                case LearningGoal.read: widget.onRead();
                case LearningGoal.listen: widget.onListen();
                case LearningGoal.memorize: widget.onMemorize();
              }
            },
            child: Text(context.uiText(goal == null
                ? 'Chọn đích học' : learningGoalLabel(goal))),
          ),
          TextButton(
            onPressed: _saving ? null : () => _save(null),
            child: Text(context.uiText('Bỏ qua đích học')),
          ),
        ]),
      ]),
    );
  }
}

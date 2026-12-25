import '../../../core/language/localized_material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../mascot_conversation_view.dart';

/// Always shows a label below each icon; selection is exposed to screen readers.
class MascotConversationViewControls extends StatelessWidget {
  const MascotConversationViewControls({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final MascotConversationView value;
  final ValueChanged<MascotConversationView> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          for (final view in MascotConversationView.values)
            Expanded(
              child: _ViewButton(
                key: ValueKey('mascot-view-${view.name}'),
                view: view,
                selected: value == view,
                onPressed: () => onChanged(view),
              ),
            ),
        ],
      ),
    );
  }
}

class _ViewButton extends StatelessWidget {
  const _ViewButton({super.key, required this.view, required this.selected,
    required this.onPressed});
  final MascotConversationView view;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final label = context.uiText(switch (view) {
      MascotConversationView.chat => 'Chat',
      MascotConversationView.split => 'Cả hai',
      MascotConversationView.character => 'Nhân vật',
    });
    final icon = switch (view) {
      MascotConversationView.chat => Icons.chat_bubble_outline_rounded,
      MascotConversationView.split => Icons.view_column_outlined,
      MascotConversationView.character => Icons.person_outline_rounded,
    };
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onPressed,
      child: ExcludeSemantics(
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 56),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs,
                vertical: AppSpacing.xs),
            foregroundColor: selected ? AppColors.jade : AppColors.ivory,
            backgroundColor: selected ? AppColors.jade.withValues(alpha: 0.14) : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20),
              const SizedBox(height: AppSpacing.xxs),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

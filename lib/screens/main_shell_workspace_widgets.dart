// lib/screens/main_shell_workspace_widgets.dart
//
// PHASE-2 (OPT-001): tách các widget thuần của MainShell (header/nav/pill)
// ra khỏi main_shell.dart (file > 3.7K dòng). Widget KHÔNG phụ thuộc state
// ngoài — chỉ nhận dữ liệu qua constructor. Tên công khai (không _) vì private
// identifier là library-scoped. Chỉ di chuyển UI; hành vi không đổi.

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/glass_scaffold_surface.dart';

import '../widgets/collapsible_action_bar.dart';
import '../widgets/workspace_navigation/workspace_action_button.dart';

class WorkspaceHeaderAction {
  const WorkspaceHeaderAction({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
}

class WorkspaceHeaderSurface extends StatelessWidget {
  const WorkspaceHeaderSurface({
    required this.accent,
    required this.child,
  });

  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // GLASS-SYNC-001: header không gian làm việc dùng chung kính Sara với
    // AppBar thay vì `#101827` đặc; tắt gương ⇒ nền đặc y như cũ.
    return AppGlassWorkspaceHeader(
      key: const Key('workspace-context-header'),
      accent: accent,
      // Giữ đúng hành vi cũ: header luôn giãn hết bề ngang.
      width: double.infinity,
      child: child,
    );
  }
}

class WorkspaceHeaderLabel extends StatelessWidget {
  const WorkspaceHeaderLabel({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: Colors.white70),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
      ],
    );
  }
}

class WorkspaceHeaderActions extends StatelessWidget {
  const WorkspaceHeaderActions({required this.actions, this.dense = false});

  final List<WorkspaceHeaderAction> actions;

  /// READ-ACT-001 (audit 1.c): hàng nút thấp hơn và cuộn ngang trên điện
  /// thoại thay vì `Wrap` thành hai hàng cao chiếm hết màn hình đọc.
  final bool dense;

  /// AUDIT-2026-10-20 (mục 5): dùng chung [CollapsibleActionBar] — hẹp thì
  /// GỘP (chỉ icon + mũi tên), rộng/bung thì có nhãn. Nhờ vậy thanh chức
  /// năng của 3 tab (Nghe / Đọc / Hiểu) gọn gàng, tiết kiệm không gian mà
  /// vẫn đồng bộ và tiện dụng.
  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    return CollapsibleActionBar(
      actions: [
        for (final a in actions)
          CollapsibleAction(
            label: a.label,
            icon: a.icon,
            onPressed: a.onPressed,
          ),
      ],
    );
  }
}

class WorkspaceHeaderActionButton extends StatelessWidget {
  const WorkspaceHeaderActionButton({
    required this.action,
    this.compact = false,
    this.dense = false,
  });

  final WorkspaceHeaderAction action;
  final bool compact;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return WorkspaceActionButton(
      label: context.uiText(action.label),
      icon: action.icon,
      onPressed: action.onPressed,
      compact: compact,
      dense: dense,
      tooltip: context.uiText(action.label),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    required this.icon,
    required this.label,
    required this.ready,
  });

  final IconData icon;
  final String label;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final color = ready ? const Color(0xFF66BB6A) : Colors.grey;
    return Tooltip(
      message:
          '${context.uiText(label)} · ${context.uiText(ready ? 'Sẵn sàng' : 'Chưa có')}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.24)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ToolPage extends StatelessWidget {
  final String title;
  final Widget child;
  final Color color;

  const ToolPage({
    required this.title,
    required this.child,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppSurfaceTone.base,
        appBarTheme: AppBarTheme(
          backgroundColor: AppSurfaceTone.elevated,
          elevation: 0,
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: color),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: child,
      ),
    );
  }
}

class ShellActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  const ShellActionButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.uiText(tooltip),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
      ),
    );
  }
}

class ModeHintChip extends StatelessWidget {
  final String label;
  final String altLabel;
  final Color color;
  final bool compactEnabled;
  final bool longPressEnabled;
  final bool expanded;

  const ModeHintChip({
    required this.label,
    required this.altLabel,
    required this.color,
    required this.compactEnabled,
    required this.longPressEnabled,
    required this.expanded,
  });

  @override
  Widget build(BuildContext context) {
    final suffix = compactEnabled
        ? (expanded ? 'Chạm để ẩn' : 'Chạm để hiện')
        : longPressEnabled
            ? 'Giữ để đổi'
            : altLabel;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Text(
        '${context.uiText(label)} · ${context.uiText(suffix)}',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class BottomNavItem extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final IconData icon;
  final IconData selectedIcon;
  final String? badgeText;
  final bool showLongPressHint;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const BottomNavItem({
    super.key, // MASCOT-008: tour overlay khoanh vùng theo key.
    required this.label,
    required this.selected,
    required this.color,
    required this.icon,
    required this.selectedIcon,
    required this.onTap,
    this.onLongPress,
    this.badgeText,
    this.showLongPressHint = false,
  });

  @override
Widget build(BuildContext context) {
  final activeColor = selected ? color : Colors.grey[500]!;


  return Semantics(
    button: true,
    selected: selected,
    label: label,
    hint: onLongPress != null
        ? context.uiText('Có thao tác nhấn giữ để đổi mode')
        : null,
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: 56,
        minHeight: kMinInteractiveDimension,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.14) : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? color.withValues(alpha: 0.24) : Colors.transparent,
              ),

            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(selected ? selectedIcon : icon,
                        color: activeColor, size: 22),
                    if (badgeText != null)
                      Positioned(
                        top: -6,
                        right: -14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badgeText!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    if (showLongPressHint)
                      Positioned(
                        bottom: -2,
                        right: -8,
                        child: Icon(
                          Icons.subdirectory_arrow_left,
                          size: 10,
                          color: activeColor.withValues(alpha: 0.8),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: activeColor,
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ), // <-- Đóng InkWell
      ), // <-- Đóng Padding
    ), // <-- Đóng ConstrainedBox
  ); // <-- Đóng Semantics và kết thúc hàm build
}
}


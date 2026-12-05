// lib/core/background/background_task_tray.dart
//
// BG-TASK-001 — chip nhiệm vụ nền KHÔNG CHẶN trong shell + sheet danh sách.
//
// Chip chỉ hiện khi còn nhiệm vụ đang chạy: pill nhỏ (spinner + tiêu đề + %),
// bấm vào mở sheet danh sách nhiệm vụ (đang chạy + kết quả gần nhất). Khi hết
// nhiệm vụ đang chạy → chip tự biến mất; kết quả THẤT BẠI hiện rõ trạng thái
// trong sheet.
//
// Dùng `BackgroundTaskCenter.instance` trực tiếp (pattern singleton như
// DictionaryService.instance) — KHÔNG đòi provider trong cây widget, mọi test
// cũ pump shell không cần đổi gì.

import 'package:flutter/material.dart';
// `hide Text`: dùng Text của Material (localized_material định nghĩa shim riêng)
import 'package:in4up/core/language/localized_material.dart' hide Text;
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

import 'background_task_center.dart';

/// Chip nổi trong shell — đặt vào Stack của MainShell (pattern WordlistBubble).
class BackgroundTaskTray extends StatelessWidget {
  const BackgroundTaskTray({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: BackgroundTaskCenter.instance,
      builder: (context, _) {
        final center = BackgroundTaskCenter.instance;
        final running = center.latestRunning;
        if (running == null) return const SizedBox.shrink();
        return Positioned(
          top: 6,
          left: 0,
          right: 0,
          child: Center(
            child: _TaskPill(
              task: running,
              moreCount: center.tasks.where((t) => t.isRunning).length - 1,
              onTap: () => _openTaskSheet(context),
            ),
          ),
        );
      },
    );
  }

  static void _openTaskSheet(BuildContext context) {
    showAppGlassModalSheet(
      context: context,
      builder: (sheetContext) => const _TaskSheet(),
    );
  }
}

class _TaskPill extends StatelessWidget {
  const _TaskPill({required this.task, required this.moreCount, this.onTap});

  final BackgroundTask task;
  final int moreCount;
  final VoidCallback? onTap;

  /// Nhiệm vụ lưu chrome TIẾNG VIỆT GỐC (uiText ở nơi hiển thị — tray sống
  /// qua mọi tab, không giữ BuildContext của màn khởi tạo).
  static String _pillLabel(BuildContext context, BackgroundTask task) {
    final title = context.uiText(task.title);
    final message = task.message.isEmpty ? '' : context.uiText(task.message);
    return message.isEmpty ? title : '$title · $message';
  }

  @override
  Widget build(BuildContext context) {
    final progress = task.progress;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppSurfaceTone.elevated.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: progress == null
                    ? const CircularProgressIndicator(strokeWidth: 2)
                    : CircularProgressIndicator(
                        value: progress <= 0 ? null : progress,
                        strokeWidth: 2,
                      ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _pillLabel(context, task),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              if (moreCount > 0) ...[
                const SizedBox(width: 6),
                Text(
                  '+$moreCount',
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TaskSheet extends StatelessWidget {
  const _TaskSheet();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: BackgroundTaskCenter.instance,
      builder: (context, _) {
        final center = BackgroundTaskCenter.instance;
        final tasks = center.tasks;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.uiText('Nhiệm vụ đang chạy nền'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (!center.hasRunning && tasks.isNotEmpty)
                      TextButton(
                        onPressed: center.clearFinished,
                        child: Text(context.uiText('Xoá tất cả')),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (tasks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: Text(
                        context.uiText('Không có nhiệm vụ nào.'),
                        style:
                            TextStyle(color: Colors.grey[400], fontSize: 13),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: tasks.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) =>
                          _TaskTile(task: tasks[index]),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task});

  final BackgroundTask task;

  @override
  Widget build(BuildContext context) {
    final isRunning = task.isRunning;
    final progress = task.progress;
    final statusColor = switch (task.status) {
      BackgroundTaskStatus.running => const Color(0xFF6C9EFF),
      BackgroundTaskStatus.done => AppColors.success,
      BackgroundTaskStatus.failed => AppColors.danger,
      BackgroundTaskStatus.cancelled => const Color(0xFFF9A825),
    };
    final statusLabel = switch (task.status) {
      BackgroundTaskStatus.running => '',
      BackgroundTaskStatus.done => context.uiText('Hoàn tất'),
      BackgroundTaskStatus.failed => context.uiText('Thất bại'),
      BackgroundTaskStatus.cancelled => context.uiText('Đã huỷ'),
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.uiText(task.title),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (isRunning && task.message.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    context.uiText(task.message),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.grey[400], fontSize: 11.5),
                  ),
                ],
                if (!isRunning && statusLabel.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    task.resultMessage == null
                        ? statusLabel
                        : '$statusLabel · ${task.resultMessage}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: statusColor, fontSize: 11.5),
                  ),
                ],
                const SizedBox(height: 6),
                SizedBox(
                  height: 3,
                  child: LinearProgressIndicator(
                    value: !isRunning
                        ? 1
                        : progress == null || progress <= 0
                            ? null
                            : progress,
                    color: statusColor,
                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ],
            ),
          ),
          if (isRunning && task.cancellable)
            TextButton(
              onPressed: () =>
                  BackgroundTaskCenter.instance.requestCancel(task.id),
              child: Text(context.uiText('Huỷ')),
            )
          else if (!isRunning)
            IconButton(
              tooltip: context.uiText('Xoá'),
              icon: const Icon(Icons.close_rounded, size: 16),
              color: Colors.grey[500],
              onPressed: () => BackgroundTaskCenter.instance.dismiss(task.id),
            ),
        ],
      ),
    );
  }
}

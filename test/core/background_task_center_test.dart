// test/core/background_task_center_test.dart
//
// BG-TASK-001 — BackgroundTaskCenter: chạy nền, tiến độ, kết quả, prune.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/background/background_task_center.dart';

void main() {
  test('run: job hoàn tất → done + giữ resultMessage', () async {
    final center = BackgroundTaskCenter();
    final task = await center.run(
      title: 'Đang nhập từ điển…',
      job: (handle) async {
        handle.update(progress: 0.5, message: 'Đang quét…');
        return 'Xong 3 bộ';
      },
    );
    expect(task.status, BackgroundTaskStatus.done);
    expect(task.resultMessage, 'Xong 3 bộ');
    expect(center.hasRunning, isFalse);
  });

  test('run: progress/message cập nhật giữa chừng (center notify)', () async {
    final center = BackgroundTaskCenter();
    final seen = <double?>[];
    final task = await center.run(
      title: 't',
      job: (handle) async {
        seen.add(center.taskById(handle.taskId)?.progress);
        handle.update(progress: 0.2, message: 'a');
        seen.add(center.taskById(handle.taskId)?.progress);
        handle.update(progress: 0.9, message: 'b');
        seen.add(center.taskById(handle.taskId)?.progress);
        return null;
      },
    );
    expect(seen, [isNull, 0.2, 0.9]);
    expect(task.status, BackgroundTaskStatus.done);
    expect(task.message, 'b');
    expect(task.progress, 0.9); // giữ progress cuối (tile xong vẫn vẽ đè value 1)
  });

  test('run: job ném lỗi → failed, không ném ra ngoài', () async {
    final center = BackgroundTaskCenter();
    final task = await center.run(
      title: 't',
      job: (handle) async => throw StateError('nổ giữa chừng'),
    );
    expect(task.status, BackgroundTaskStatus.failed);
    expect(task.resultMessage, contains('nổ'));
    expect(center.hasRunning, isFalse);
  });

  test('requestCancel + BackgroundTaskCancelled → cancelled', () async {
    final center = BackgroundTaskCenter();
    final started = Completer<int>();
    final taskFuture = center.run(
      title: 't',
      cancellable: true,
      job: (handle) async {
        started.complete(handle.taskId);
        while (!handle.isCancelRequested) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        throw const BackgroundTaskCancelled();
      },
    );
    final taskId = await started.future;
    center.requestCancel(taskId);
    final task = await taskFuture;
    expect(task.status, BackgroundTaskStatus.cancelled);
    expect(task.resultMessage, isNull);
  });

  test('taskById/dismiss/clearFinished: tray gọn gàng', () async {
    final center = BackgroundTaskCenter();
    final t1 = await center.run(title: 'a', job: (_) async => null);
    final t2 = await center.run(title: 'b', job: (_) async => null);
    expect(center.tasks.length, 2);
    expect(center.taskById(t1.id), isNotNull);
    center.dismiss(t1.id);
    expect(center.taskById(t1.id), isNull);
    center.clearFinished();
    expect(center.tasks, isEmpty);
    expect(center.latestRunning, isNull);
    // dismiss task đang chạy bị bỏ qua.
    final running = await center.run(
      title: 'c',
      job: (handle) async {
        center.dismiss(handle.taskId);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return null;
      },
    );
    expect(running.status, BackgroundTaskStatus.done);
  });

  test('latestRunning trả nhiệm vụ chạy mới nhất', () async {
    final center = BackgroundTaskCenter();
    final first = await center.run(title: '1', job: (_) async => null);
    await center.run(title: '2', job: (_) async => null);
    expect(first.id, lessThan(center.tasks.first.id));
    expect(center.latestRunning, isNull);
  });
}

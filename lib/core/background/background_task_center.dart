// lib/core/background/background_task_center.dart
//
// BG-TASK-001 — Trung tâm nhiệm vụ chạy nền (import từ điển, import pack…).
//
// Vấn đề: các import nặng (từ điển mdx+mdd, pack thư viện chung…) từng giữ
// người dùng trong một dialog chặn (barrierDismissible: false) cả phút —
// không làm được việc khác trong lúc chờ.
//
// Giải pháp: job nặng chạy như một [BackgroundTask] trong [BackgroundTaskCenter]
// (app-wide singleton). UI chỉ hiện một chip nhỏ KHÔNG CHẶN (BackgroundTaskTray,
// nằm trong shell) + snackbar báo "đang chạy nền". Người dùng cứ điều hướng
// thoải mái; khi xong, tray báo kết quả.
//
// Thuần Flutter (ChangeNotifier) — không dart:io để test chạy mọi nơi.

import 'dart:async';

import 'package:flutter/foundation.dart';

/// Trạng thái của một nhiệm vụ nền.
enum BackgroundTaskStatus { running, done, failed, cancelled }

/// Một nhiệm vụ đang/chạy xong trong nền. Bất biến — cập nhật tạo instance
/// mới (tray rebuild theo center.notifyListeners).
@immutable
class BackgroundTask {
  const BackgroundTask({
    required this.id,
    required this.title,
    required this.status,
    this.progress,
    this.message = '',
    this.resultMessage,
    this.cancellable = false,
    this.startedAt,
    this.finishedAt,
  });

  final int id;

  /// Tiêu đềchrome đã qua `uiText` ở nơi gọi (vd 'Đang nhập từ điển…').
  final String title;

  final BackgroundTaskStatus status;

  /// 0..1; null = không rõ tiến độ (indeterminate).
  final double? progress;

  /// Dòng trạng thái hiện tại (vd 'Đang nén mdd…').
  final String message;

  /// Thông điệp kết quả (xong/lỗi) — hiển thị trong tray.
  final String? resultMessage;

  /// Job có hỗ trợ huỷ hợp tác hay không (mặc định: không → ẩn nút huỷ).
  final bool cancellable;

  final DateTime? startedAt;
  final DateTime? finishedAt;

  bool get isRunning => status == BackgroundTaskStatus.running;

  BackgroundTask copyWith({
    BackgroundTaskStatus? status,
    double? progress,
    String? message,
    String? resultMessage,
    DateTime? finishedAt,
  }) =>
      BackgroundTask(
        id: id,
        title: title,
        status: status ?? this.status,
        progress: progress,
        // progress = null có chủ ý (indeterminate) — không fallback này.
        message: message ?? this.message,
        resultMessage: resultMessage ?? this.resultMessage,
        cancellable: cancellable,
        startedAt: startedAt,
        finishedAt: finishedAt ?? this.finishedAt,
      );
}

/// Cầm tay cho job: báo tiến độ, đọc cờ huỷ.
class BackgroundTaskHandle {
  BackgroundTaskHandle._(this._center, this._id);

  final BackgroundTaskCenter _center;
  final int _id;

  /// Id nhiệm vụ (tra lại qua `center.taskById`).
  int get taskId => _id;

  /// Job tự kiểm tra định kỳ (vd giữa các file) và thoát sớm khi true.
  bool get isCancelRequested => _center.isCancelRequested(_id);

  void update({double? progress, String? message}) =>
      _center.update(_id, progress: progress, message: message);
}

/// Trung tâm nhiệm vụ nền — giữ danh sách đang chạy + kết quả gần nhất.
class BackgroundTaskCenter extends ChangeNotifier {
  BackgroundTaskCenter();

  /// Instance app-wide. (Test tự new — không chạm singleton.)
  static final BackgroundTaskCenter instance = BackgroundTaskCenter();

  final Map<int, BackgroundTask> _tasks = <int, BackgroundTask>{};
  final Set<int> _cancelRequested = <int>{};
  int _nextId = 1;

  /// Giữ tối đa N nhiệm vụ kết quả gần nhất trong tray (cũ nhất bị xoá).
  static const int _maxFinishedKeep = 6;

  /// Danh sách hiển thị: đang chạy trước (mới nhất trên), rồi kết quả gần
  /// nhất (mới nhất trên).
  List<BackgroundTask> get tasks {
    final running = _tasks.values
        .where((t) => t.isRunning)
        .toList()
      ..sort((a, b) => b.id.compareTo(a.id));
    final finished = _tasks.values
        .where((t) => !t.isRunning)
        .toList()
      ..sort((a, b) => (b.finishedAt ?? DateTime.now())
          .compareTo(a.finishedAt ?? DateTime.now()));
    return <BackgroundTask>[...running, ...finished.take(_maxFinishedKeep)];
  }

  bool get hasRunning => _tasks.values.any((t) => t.isRunning);

  /// Nhiệm vụ đang chạy MỚI NHẤT (cho chip gọn trong shell).
  BackgroundTask? get latestRunning {
    BackgroundTask? best;
    for (final t in _tasks.values) {
      if (!t.isRunning) continue;
      if (best == null || t.id > best.id) best = t;
    }
    return best;
  }

  bool isCancelRequested(int id) => _cancelRequested.contains(id);

  /// Tra 1 nhiệm vụ theo id (null nếu đã bị dọn khỏi tray).
  BackgroundTask? taskById(int id) => _tasks[id];

  /// Chạy một job nền. Job nhận [BackgroundTaskHandle] để báo tiến độ; mọi
  /// lỗi bị NUỐT vào task (failed) — không bao giờ ném ra ngoài.
  ///
  /// [title] là chrome — nơi gọi đã dịch qua `uiText`. [cancellable] chỉ bật
  /// khi job thực sự kiểm tra `handle.isCancelRequested`.
  Future<BackgroundTask> run({
    required String title,
    required Future<Object?> Function(BackgroundTaskHandle handle) job,
    bool cancellable = false,
  }) async {
    final id = _nextId++;
    _tasks[id] = BackgroundTask(
      id: id,
      title: title,
      status: BackgroundTaskStatus.running,
      cancellable: cancellable,
      startedAt: DateTime.now(),
    );
    notifyListeners();

    final handle = BackgroundTaskHandle._(this, id);
    Object? result;
    try {
      result = await job(handle);
    } on Object catch (e, st) {
      if (_isCancelled(id)) {
        _finish(id, BackgroundTaskStatus.cancelled, resultMessage: null);
      } else {
        debugPrint('BG-TASK #$id failed: $e\n$st');
        _finish(id, BackgroundTaskStatus.failed,
            resultMessage: '$e'.trim().isEmpty ? null : '$e');
      }
      return _tasks[id]!;
    }
    if (_isCancelled(id)) {
      _finish(id, BackgroundTaskStatus.cancelled);
    } else {
      _finish(id, BackgroundTaskStatus.done,
          resultMessage: result is String ? result : null);
    }
    return _tasks[id]!;
  }

  /// Yêu cầu huỷ hợp tác. Job phải tự kiểm tra `handle.isCancelRequested`
  /// rồi thoát (ném `BackgroundTaskCancelled` hoặc return sớm).
  void requestCancel(int id) {
    if (_tasks[id]?.isRunning != true) return;
    _cancelRequested.add(id);
    notifyListeners();
  }

  bool _isCancelled(int id) => _cancelRequested.contains(id);

  void update(int id, {double? progress, String? message}) {
    final task = _tasks[id];
    if (task == null || !task.isRunning) return;
    _tasks[id] = task.copyWith(
      progress: progress?.clamp(0.0, 1.0),
      message: message,
    );
    notifyListeners();
  }

  void _finish(int id, BackgroundTaskStatus status, {String? resultMessage}) {
    final task = _tasks[id];
    if (task == null) return;
    _tasks[id] = task.copyWith(
      status: status,
      resultMessage: resultMessage,
      finishedAt: DateTime.now(),
    );
    _cancelRequested.remove(id);
    _pruneFinished();
    notifyListeners();
  }

  void _pruneFinished() {
    final finished = _tasks.values
        .where((t) => !t.isRunning)
        .toList()
      ..sort((a, b) => (b.finishedAt ?? DateTime.now())
          .compareTo(a.finishedAt ?? DateTime.now()));
    for (final t in finished.skip(_maxFinishedKeep)) {
      _tasks.remove(t.id);
    }
  }

  /// Xoá 1 nhiệm vụ đã kết quả khỏi tray (nút xoá trong sheet).
  void dismiss(int id) {
    if (_tasks[id]?.isRunning == true) return;
    _tasks.remove(id);
    notifyListeners();
  }

  /// Xoá mọi nhiệm vụ đã kết quả (khi mở tray chẳng hạn).
  void clearFinished() {
    _tasks.removeWhere((_, t) => !t.isRunning);
    notifyListeners();
  }
}

/// Ném từ job khi phát hiện `handle.isCancelRequested` — task kết thúc ở
/// trạng thái `cancelled` thay vì `failed`.
class BackgroundTaskCancelled implements Exception {
  const BackgroundTaskCancelled();
  @override
  String toString() => 'BackgroundTaskCancelled';
}

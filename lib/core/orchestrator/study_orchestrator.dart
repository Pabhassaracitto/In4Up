// lib/core/orchestrator/study_orchestrator.dart
//
// ORCH-001 — Điều phối các bước học theo thứ tự TUẦN TỰ với timeout, mã lỗi
// và retry cục bộ.
//
// Vì sao cần: luồng "Hỏi AI về đoạn này" trước đây không có mã lỗi, không
// timeout, không retry — hỏng một bước là mất cả lượt và lỗi chỉ biết qua
// ngoại lệ ném thẳng ra UI. Orchestrator này sửa đúng chỗ đó:
//
//   - Các bước chạy tuần tự (bước sau chỉ bắt đầu khi bước trước kết
//     thúc) — không chạy song song.
//   - Mỗi bước có thời gian chờ riêng (mặc định [defaultTimeout]); vượt
//     quá thì bước đó failed với mã 'timeout'.
//   - Lỗi của một bước được ghi vào WorkflowStep.errorCode và dừng các
//     bước còn lại (đánh dấu skipped) — orchestrator KHÔNG ném lỗi ra
//     nơi gọi, nên UI luôn nhận về một StudyWorkflow để hiển thị.
//   - Retry chỉ chạy lại từ bước failed đầu tiên; output của các bước đã
//     completed được giữ nguyên trong [outputs] và KHÔNG chạy lại.
//   - Bước nặng (nếu khai báo [StudyStepDefinition.heavyKind]) được bọc
//     trong HeavyTaskMonitor.track() sẵn có — không tự tạo tiến trình nền
//     mới ở tầng này.
//
// Ngữ cảnh nghiệp vụ vẫn là UnderstandAiContext: các bước nhận một map
// output dùng chung (khóa theo id bước) chứ orchestrator không tự tạo lớp
// context nghiệp vụ nào khác, và không có lịch sử học nào được đưa vào đây.

import 'dart:async';

import 'package:in4up_core/heavy_task_monitor.dart';

import 'workflow_state.dart';

/// Thân của một bước: nhận map output của các bước đã completed (để retry
/// dùng lại) và trả về output của chính bước này.
typedef StudyStepBody = Future<Object?> Function(
  Map<String, Object?> outputs,
);

/// Được gọi sau mỗi lần một bước đổi trạng thái, để UI cập nhật đúng khu
/// vực của mình (không dùng spinner toàn màn).
typedef WorkflowChangedCallback = void Function(StudyWorkflow workflow);

/// Định nghĩa một bước để [StudyOrchestrator] chạy tuần tự.
class StudyStepDefinition {
  /// Định danh ổn định của bước — cũng là khóa của output trong map dùng
  /// chung giữa các bước.
  final String id;

  final StudyStepBody body;

  /// Thời gian chờ riêng của bước; null thì dùng
  /// [StudyOrchestrator.defaultTimeout].
  final Duration? timeout;

  /// Loại tác vụ nặng đã có trong HeavyTaskMonitor; null nghĩa là bước nhẹ
  /// (không bọc track). Chỉ khai báo khi bước thật sự tốn CPU/pin.
  final HeavyTaskKind? heavyKind;

  const StudyStepDefinition({
    required this.id,
    required this.body,
    this.timeout,
    this.heavyKind,
  });
}

/// Chạy một [StudyWorkflow] tuần tự, ghi trạng thái/mã lỗi từng bước và
/// cho phép retry cục bộ từ bước failed.
///
/// Một instance giữ lại workflow + định nghĩa bước + output của lượt chạy
/// gần nhất để [retryFailed] dùng lại; gọi [run] mới sẽ thay toàn bộ.
class StudyOrchestrator {
  StudyOrchestrator({
    this.defaultTimeout = const Duration(seconds: 30),
    DateTime Function()? clock,
    this.onChanged,
  }) : _clock = clock;

  /// Thời gian chờ mặc định cho bước không khai báo timeout riêng.
  final Duration defaultTimeout;

  final WorkflowChangedCallback? onChanged;

  /// Đồng hồ tiêm vào để test xác định được thời gian bắt đầu/kết thúc.
  final DateTime Function()? _clock;

  StudyWorkflow? _workflow;
  List<StudyStepDefinition> _definitions = const [];
  Map<String, Object?> _outputs = <String, Object?>{};

  /// Workflow của lượt chạy gần nhất (null khi chưa từng chạy).
  StudyWorkflow? get workflow => _workflow;

  /// Output của các bước đã completed ở lượt gần nhất, khóa theo id bước.
  /// Retry dùng lại map này nên bước completed không chạy lại.
  Map<String, Object?> get outputs => Map.unmodifiable(_outputs);

  /// Chạy toàn bộ [steps] từ đầu theo thứ tự. Không bao giờ ném lỗi của
  /// bước ra ngoài: kết quả luôn là một [StudyWorkflow] có trạng thái và
  /// mã lỗi của từng bước.
  Future<StudyWorkflow> run({
    required String id,
    required List<StudyStepDefinition> steps,
  }) async {
    _definitions = List<StudyStepDefinition>.of(steps);
    _outputs = <String, Object?>{};
    _workflow = StudyWorkflow.fromStepIds(
      id: id,
      stepIds: [for (final step in steps) step.id],
    );
    await _runFrom(0);
    return _workflow!;
  }

  /// Chạy lại từ bước failed đầu tiên, dùng lại output của các bước đã
  /// completed. Trả về null khi chưa có lượt chạy nào; trả về workflow
  /// hiện tại (không chạy gì thêm) khi không có bước nào failed.
  Future<StudyWorkflow?> retryFailed() async {
    final current = _workflow;
    if (current == null) return null;
    if (!current.canRetry) return current;
    await _runFrom(current.indexOfStep(current.firstFailedStep!.id));
    return _workflow;
  }

  Future<void> _runFrom(int startIndex) async {
    final workflow = _workflow!;
    for (var i = startIndex; i < _definitions.length; i++) {
      final definition = _definitions[i];
      final step = workflow.steps[i];
      step.markRunning(_now());
      _emit();
      try {
        final result = await _execute(definition);
        _outputs[definition.id] = result;
        step.markCompleted(_now());
      } on TimeoutException {
        _failFrom(workflow, i, workflowTimeoutErrorCode);
        return;
      } on WorkflowStepException catch (error) {
        _failFrom(workflow, i, error.code);
        return;
      } catch (_) {
        _failFrom(workflow, i, workflowStepFailedErrorCode);
        return;
      }
      _emit();
    }
  }

  /// Đánh dấu bước ở [failedIndex] là failed và mọi bước sau chưa completed
  /// là skipped, rồi dừng lượt chạy.
  void _failFrom(StudyWorkflow workflow, int failedIndex, String code) {
    workflow.steps[failedIndex].markFailed(code, _now());
    final now = _now();
    for (var i = failedIndex + 1; i < workflow.steps.length; i++) {
      if (!workflow.steps[i].isCompleted) {
        workflow.steps[i].markSkipped(now);
      }
    }
    _emit();
  }

  Future<Object?> _execute(StudyStepDefinition definition) {
    Future<Object?> action() => definition
        .body(_outputs)
        .timeout(definition.timeout ?? defaultTimeout);
    final kind = definition.heavyKind;
    if (kind == null) return action();
    return HeavyTaskMonitor.instance.track(kind, action);
  }

  DateTime _now() => _clock?.call() ?? DateTime.now();

  void _emit() {
    // Callback của UI không được phép làm hỏng lượt chạy: lỗi từ nơi
    // hiển thị bị bỏ qua thay vì biến thành lỗi của bước.
    try {
      onChanged?.call(_workflow!);
    } catch (_) {
      // Cố ý bỏ qua — xem chú thích ở trên.
    }
  }
}

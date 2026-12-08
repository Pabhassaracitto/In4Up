// lib/core/orchestrator/workflow_state.dart
//
// ORCH-001 — Trạng thái thuần Dart cho các luồng học chạy TUẦN TỰ (mở đầu:
// "Hỏi AI về đoạn này" ở lib/features/understand_ai/).
//
// File này CỐ Ý không import Flutter: chỉ mô tả trạng thái từng bước để
// test bằng unit test thường và để tầng UI chỉ việc hiển thị. Ngữ cảnh
// nghiệp vụ vẫn là UnderstandAiContext — file này không tạo thêm một lớp
// context nghiệp vụ thứ hai, không chứa lịch sử học và không chứa prompt.

/// Trạng thái của một bước trong [StudyWorkflow].
enum WorkflowStatus {
  /// Chưa chạy.
  pending,

  /// Đang chạy.
  running,

  /// Đã chạy xong; output của bước này được giữ lại để retry chỉ chạy lại
  /// từ bước failed mà không phải làm lại các bước đã completed.
  completed,

  /// Đã chạy nhưng lỗi — [WorkflowStep.errorCode] cho biết mã lỗi ổn định.
  failed,

  /// Không chạy vì một bước trước đã failed; retry sẽ chạy từ bước failed
  /// rồi mới tới bước này.
  skipped,
}

/// Mã lỗi khi một bước vượt quá thời gian chờ cho phép.
const String workflowTimeoutErrorCode = 'timeout';

/// Mã lỗi mặc định khi bước ném lỗi không khai báo mã riêng.
const String workflowStepFailedErrorCode = 'step_failed';

/// Lỗi có mã ổn định mà một bước có thể ném để orchestrator ghi vào
/// [WorkflowStep.errorCode] thay vì mã mặc định.
class WorkflowStepException implements Exception {
  final String code;

  const WorkflowStepException(this.code);

  @override
  String toString() => 'WorkflowStepException($code)';
}

/// Một bước trong workflow: định danh ổn định, trạng thái hiện tại, khoảng
/// thời gian đã chạy và mã lỗi (chỉ có khi [status] là failed).
class WorkflowStep {
  final String id;

  WorkflowStatus status;
  String? errorCode;
  DateTime? startedAt;
  DateTime? finishedAt;

  WorkflowStep({
    required this.id,
    this.status = WorkflowStatus.pending,
  });

  bool get isFailed => status == WorkflowStatus.failed;

  bool get isCompleted => status == WorkflowStatus.completed;

  void markRunning(DateTime now) {
    status = WorkflowStatus.running;
    startedAt = now;
    finishedAt = null;
    errorCode = null;
  }

  void markCompleted(DateTime now) {
    status = WorkflowStatus.completed;
    errorCode = null;
    finishedAt = now;
  }

  void markFailed(String code, DateTime now) {
    status = WorkflowStatus.failed;
    errorCode = code;
    finishedAt = now;
  }

  /// Đánh dấu bước không được chạy trong lượt này vì bước trước đã failed.
  /// [startedAt] giữ nguyên (null nếu chưa từng chạy) để phân biệt với
  /// bước đã chạy rồi mới kết thúc.
  void markSkipped(DateTime now) {
    status = WorkflowStatus.skipped;
    errorCode = null;
    finishedAt = now;
  }

  /// Đưa bước về pending trước khi chạy lại ở lượt retry.
  void resetForRetry() {
    status = WorkflowStatus.pending;
    errorCode = null;
    startedAt = null;
    finishedAt = null;
  }
}

/// Chuỗi các bước của một lượt học, chạy tuần tự bởi StudyOrchestrator.
class StudyWorkflow {
  final String id;
  final List<WorkflowStep> steps;

  StudyWorkflow({
    required this.id,
    required this.steps,
  });

  /// Dựng workflow từ danh sách id bước (mọi bước bắt đầu ở pending).
  factory StudyWorkflow.fromStepIds({
    required String id,
    required List<String> stepIds,
  }) {
    return StudyWorkflow(
      id: id,
      steps: [
        for (final stepId in stepIds) WorkflowStep(id: stepId),
      ],
    );
  }

  WorkflowStep? stepById(String stepId) {
    for (final step in steps) {
      if (step.id == stepId) return step;
    }
    return null;
  }

  int indexOfStep(String stepId) =>
      steps.indexWhere((step) => step.id == stepId);

  /// Bước failed đầu tiên — điểm bắt đầu của retry cục bộ.
  WorkflowStep? get firstFailedStep {
    for (final step in steps) {
      if (step.isFailed) return step;
    }
    return null;
  }

  bool get hasFailure => steps.any((step) => step.isFailed);

  /// Có bước failed nào để retry hay không.
  bool get canRetry => hasFailure;

  /// Retry có được bắt đầu từ bước [stepId] hay không: bước đó phải tồn tại,
  /// chưa completed, và chính nó (hoặc một bước trước nó) đã failed.
  bool canRetryFrom(String stepId) {
    final index = indexOfStep(stepId);
    if (index < 0) return false;
    if (steps[index].isCompleted) return false;
    return steps.sublist(0, index + 1).any((step) => step.isFailed);
  }

  /// Mọi bước đều completed. Workflow rỗng không coi là completed.
  bool get isCompleted =>
      steps.isNotEmpty && steps.every((step) => step.isCompleted);
}

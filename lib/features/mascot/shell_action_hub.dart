// lib/features/mascot/shell_action_hub.dart
//
// MASCOT-001 — Cầu thực thi giữa registry linh vật và MainShell (PLAN-053 §5,
// ADR-0041 D3).
//
// MainShell gắn callbacks khi initState và gỡ khi dispose. Palette/linh vật
// gọi [ShellActionHub.instance.execute] từ bất kỳ đâu (kể cả khi có route
// push phía trên shell — shell vẫn mounted vì là root screen):
// - tab  → ShellNavigationRequest (hợp đồng mở rộng, giữ openRead/openListen cũ);
// - mode → callback _setListenMode/_setReadMode của shell;
// - tool → callback _handleTool (đúng dispatcher quick actions hiện có);
// - playback → P0 CHƯA nối: trả `executed: false`, không ném — parser cũ
//   voice_command giữ nguyên cho luồng phát lại tab Nghe.

import '../../core/navigation/shell_navigation_request.dart';
import 'mascot_intent_registry.dart';
import 'mascot_action_policy.dart';
import 'mascot_pdf_request.dart';

/// Callbacks shell đăng ký cho hub. Tất cả đều là hàm có sẵn của
/// `main_shell.dart` — không đổi hành vi shell.
class ShellActionCallbacks {
  final void Function(int index) onSetListenMode;

  final void Function(int index) onSetReadMode;

  final Future<void> Function(String toolId) onHandleTool;

  /// Typed hosts acknowledge the actual outcome, not just callback completion.
  final Future<MascotActionStatus> Function(String id, bool Function() isCurrent)? onExecuteTool;
  final Future<MascotActionStatus> Function(String id, bool Function() isCurrent)? onPlayback;
  final Future<MascotActionStatus> Function(MascotPdfRequest request, bool Function() isCurrent)? onPdfRequest;

  const ShellActionCallbacks({
    required this.onSetListenMode,
    required this.onSetReadMode,
    required this.onHandleTool,
    this.onExecuteTool,
    this.onPlayback,
    this.onPdfRequest,
  });
}

enum MascotActionStatus { completed, opened, dispatched, waiting, cancelled, failed, unsupported }

/// An opened receipt means the viewer route was opened, not that every page
/// has rendered. Legacy void callbacks can only acknowledge dispatch.
class MascotActionExecution {
  final MascotActionDef action;
  final MascotActionStatus status;
  final String? reason;
  bool get executed => status == MascotActionStatus.completed ||
      status == MascotActionStatus.opened || status == MascotActionStatus.dispatched;

  const MascotActionExecution(this.action, bool executed, {this.reason})
      : status = executed ? MascotActionStatus.completed : MascotActionStatus.failed;
  const MascotActionExecution.outcome(this.action, this.status, {this.reason});

  String get feedbackSource => switch (status) {
    MascotActionStatus.completed => 'Đã thực hiện thao tác.',
    MascotActionStatus.opened => 'Đã mở trình xem. Tệp sẽ được kiểm tra khi tải.',
    MascotActionStatus.dispatched => 'Đã gửi yêu cầu mở chức năng.',
    MascotActionStatus.waiting => 'Đang chờ bạn chọn tệp hoặc hoàn tất thao tác.',
    MascotActionStatus.cancelled => 'Đã hủy thao tác.',
    MascotActionStatus.failed => 'Không thực hiện được thao tác. Hãy kiểm tra rồi thử lại.',
    MascotActionStatus.unsupported => 'Thao tác này chưa được hỗ trợ trong ngữ cảnh hiện tại.',
  };
}

class ShellActionHub {
  ShellActionHub._();

  static final ShellActionHub instance = ShellActionHub._();

  ShellActionCallbacks? _callbacks;
  bool _toolBusy = false;

  bool get isAttached => _callbacks != null;

  /// MainShell gọi trong initState. Gắn đè bằng callbacks mới cũng được
  /// (shell chỉ có một thể hiện sống).
  void attach(ShellActionCallbacks callbacks) {
    _callbacks = callbacks;
  }

  /// MainShell gọi trong dispose — chỉ gỡ khi đúng thể hiện đã gắn.
  void detach(ShellActionCallbacks callbacks) {
    if (identical(_callbacks, callbacks)) {
      _callbacks = null;
    }
  }

  /// Thực thi một hành động đã đăng ký. KHÔNG ném exception — mọi lỗi trả về
  /// qua [MascotActionExecution.executed] = false + [reason].
  Future<MascotActionExecution> execute(MascotActionDef action,
      {bool Function()? isCurrent, MascotPdfRequest? pdfRequest}) async {
    final attached = _callbacks;
    bool current() => (isCurrent?.call() ?? true) && identical(attached, _callbacks);
    if (!current()) return MascotActionExecution.outcome(action, MascotActionStatus.cancelled);
    if (attached == null) return MascotActionExecution.outcome(action, MascotActionStatus.unsupported, reason: 'Shell unavailable');
    if (!identical(MascotIntentRegistry.byId(action.id), action)) {
      return MascotActionExecution.outcome(action, MascotActionStatus.unsupported);
    }
    if (pdfRequest != null && (action.id != 'pdf_reader' || !pdfRequest.isValid)) {
      return MascotActionExecution.outcome(action, MascotActionStatus.unsupported);
    }
    // Lock only the owned picker pipeline. Palette intentionally dispatches
    // a second hub action after selection, so locking all tools deadlocks it.
    final tool = action.id == 'pdf_reader' || action.id == 'pdf_reopen_recent';
    if (tool && _toolBusy) return MascotActionExecution.outcome(action, MascotActionStatus.unsupported, reason: 'Another tool is waiting');
    if (tool) _toolBusy = true;
    try {
      final result = await _execute(action, current, pdfRequest: pdfRequest);
      if (!current()) return MascotActionExecution.outcome(action, MascotActionStatus.cancelled);
      return result;
    } catch (_) {
      return MascotActionExecution.outcome(action,
        current() ? MascotActionStatus.failed : MascotActionStatus.cancelled);
    } finally {
      if (tool) _toolBusy = false;
    }
  }

  Future<MascotActionExecution> _execute(MascotActionDef action, bool Function() current,
      {MascotPdfRequest? pdfRequest}) async {
    if (pdfRequest != null) {
      final host = _callbacks?.onPdfRequest;
      if (host == null) return MascotActionExecution.outcome(action, MascotActionStatus.unsupported);
      return MascotActionExecution.outcome(action, await host(pdfRequest, current));
    }
    switch (action.group) {
      case MascotActionGroup.tab:
        switch (action.id) {
          case 'tab_home':
            ShellNavigationRequest.openHome();
          case 'tab_listen':
            ShellNavigationRequest.openListen();
          case 'tab_read':
            ShellNavigationRequest.openRead();
          case 'tab_understand':
            ShellNavigationRequest.openUnderstand();
          case 'tab_remember':
            ShellNavigationRequest.openRemember();
          default:
            return MascotActionExecution(action, false,
                reason: 'Tab không hỗ trợ: ${action.id}');
        }
        return MascotActionExecution.outcome(action, MascotActionStatus.dispatched);

      case MascotActionGroup.mode:
        final callbacks = _callbacks;
        if (callbacks == null) {
          return MascotActionExecution(action, false,
              reason: 'Shell chưa gắn hub');
        }
        switch (action.id) {
          case 'mode_listen':
            callbacks.onSetListenMode(0);
          case 'mode_speak':
            callbacks.onSetListenMode(1);
          case 'mode_watch':
            callbacks.onSetListenMode(2);
          case 'mode_read':
            callbacks.onSetReadMode(0);
          case 'mode_write':
            callbacks.onSetReadMode(1);
          default:
            return MascotActionExecution(action, false,
                reason: 'Mode không hỗ trợ: ${action.id}');
        }
        return MascotActionExecution(action, true);

      case MascotActionGroup.tool:
        final callbacks = _callbacks;
        if (callbacks == null) {
          return MascotActionExecution(action, false,
              reason: 'Shell chưa gắn hub');
        }
        final typed = callbacks.onExecuteTool;
        if (typed != null) {
          return MascotActionExecution.outcome(action, await typed(action.id, current));
        }
        await callbacks.onHandleTool(action.id);
        return MascotActionExecution.outcome(action, MascotActionStatus.dispatched);

      case MascotActionGroup.playback:
        final host = _callbacks?.onPlayback;
        if (host == null || !MascotActionPolicy.supportsPlayback(action.id)) {
          return MascotActionExecution.outcome(action, MascotActionStatus.unsupported, reason: 'Playback host unavailable');
        }
        return MascotActionExecution.outcome(action, await host(action.id, current));
    }
  }
}

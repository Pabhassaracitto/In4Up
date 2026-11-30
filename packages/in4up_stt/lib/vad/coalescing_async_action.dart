import 'dart:async';

/// Concurrent requests share one operation, but a later request after it
/// settles starts a new operation. Exceptions still reach every caller.
class CoalescingAsyncAction {
  CoalescingAsyncAction(this._action);

  final Future<void> Function() _action;
  Future<void>? _pending;

  Future<void> run() {
    final pending = _pending;
    if (pending != null) return pending;
    late final Future<void> operation;
    operation = Future<void>.sync(_action).whenComplete(() {
      if (identical(_pending, operation)) _pending = null;
    });
    _pending = operation;
    return operation;
  }
}

import 'dart:async';

/// Serialises native window operations; closing invalidates an in-flight open.
/// The caller owns the underlying native window and supplies idempotent close.
class CabinOverlayLifecycle {
  CabinOverlayLifecycle({required this.openNative, required this.closeNative});

  final Future<bool> Function() openNative;
  final Future<void> Function() closeNative;
  Future<void> _queue = Future<void>.value();
  int _generation = 0;
  bool _visible = false;

  bool get visible => _visible;

  Future<bool> open() {
    final generation = ++_generation;
    final result = Completer<bool>();
    _queue = _queue.then((_) async {
      if (generation != _generation) {
        result.complete(false);
        return;
      }
      try {
        final opened = await openNative();
        if (generation != _generation) {
          if (opened) await closeNative();
          result.complete(false);
          return;
        }
        _visible = opened;
        result.complete(opened);
      } catch (_) {
        _visible = false;
        result.complete(false);
      }
    });
    return result.future;
  }

  Future<void> close() {
    ++_generation;
    _visible = false;
    _queue = _queue.then((_) async {
      try {
        await closeNative();
      } catch (_) {
        // Close remains idempotent even after a native teardown.
      }
    });
    return _queue;
  }
}

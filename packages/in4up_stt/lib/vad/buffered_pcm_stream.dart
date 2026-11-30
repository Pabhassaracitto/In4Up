import 'dart:async';
import 'dart:collection';

/// Subscribes immediately, retaining a bounded amount of PCM while an ASR
/// recognizer initializes. Drops oldest chunks rather than growing without bound.
class BufferedPcmStream {
  BufferedPcmStream(Stream<List<int>> source, {this.maxBytes = 320000})
      : assert(maxBytes >= 0) {
    _controller = StreamController<List<int>>(
      onListen: _flush,
      onCancel: _cancelSource,
    );
    _subscription = source.listen(_onData, onError: _onError, onDone: _onDone);
  }

  final int maxBytes;
  final Queue<List<int>> _pending = Queue<List<int>>();
  late final StreamController<List<int>> _controller;
  late final StreamSubscription<List<int>> _subscription;
  int _bytes = 0;
  bool _listening = false;
  bool _done = false;
  bool _disposed = false;
  Object? _error;
  StackTrace? _stackTrace;

  Stream<List<int>> get stream => _controller.stream;

  void _onData(List<int> data) {
    if (_disposed) return;
    // The downstream controller dispatches asynchronously even when the
    // recorder emits synchronously. Copy in both modes: native backends may
    // reuse a buffer before downstream consumes it.
    final chunk = List<int>.of(data);
    if (_listening) {
      _controller.add(chunk);
      return;
    }
    if (maxBytes == 0 || chunk.isEmpty) return;
    _pending.addLast(chunk);
    _bytes += chunk.length;
    final excess = _bytes - maxBytes;
    // PCM16 samples are two bytes; dropping an odd number would swap the
    // byte order of every retained sample. It is fine to retain one less.
    var toDrop = excess <= 0 ? 0 : (excess.isOdd ? excess + 1 : excess);
    while (toDrop > 0) {
      final oldest = _pending.removeFirst();
      if (oldest.length <= toDrop) {
        _bytes -= oldest.length;
        toDrop -= oldest.length;
      } else {
        _pending.addFirst(oldest.sublist(toDrop));
        _bytes -= toDrop;
        toDrop = 0;
      }
    }
  }

  void _onError(Object error, StackTrace stack) {
    if (_disposed) return;
    if (_listening) {
      _controller.addError(error, stack);
    } else {
      _error = error;
      _stackTrace = stack;
    }
  }

  void _onDone() {
    _done = true;
    if (_listening && !_disposed) _controller.close();
  }

  void _flush() {
    _listening = true;
    while (_pending.isNotEmpty) {
      _controller.add(_pending.removeFirst());
    }
    _bytes = 0;
    if (_error != null) _controller.addError(_error!, _stackTrace);
    if (_done) _controller.close();
  }

  Future<void> _cancelSource() async {
    if (_disposed) return;
    _disposed = true;
    _pending.clear();
    await _subscription.cancel();
  }

  Future<void> dispose() async {
    await _cancelSource();
    if (!_controller.isClosed) {
      // A single-subscription controller's close future waits for a listener;
      // there need not be one when ASR initialization failed.
      unawaited(_controller.close());
    }
  }
}

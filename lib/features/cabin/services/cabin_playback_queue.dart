/// Serializes native player mutations while invalidating obsolete requests
/// immediately. Callers check [current] after every await, before starting any
/// audible output. A failed load must not poison later stop/play requests.
class CabinPlaybackQueue {
  Future<void> _tail = Future<void>.value();
  int _generation = 0;
  bool _closed = false;

  Future<void> run(Future<void> Function(bool Function() current) operation) {
    final generation = ++_generation;
    bool current() => !_closed && generation == _generation;
    final result = _tail.then((_) async {
      if (current()) await operation(current);
    });
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  /// Invalidates active/queued work before the owning player is disposed.
  void close() {
    _closed = true;
    _generation++;
  }
}

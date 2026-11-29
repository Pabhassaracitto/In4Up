/// Process-local policy shared by TTS callers, independent of native engines.
/// A recording scope blocks NEW playback as well as pending epoch-based work.
/// Releasing a lease never resumes or replays a rejected request.
class TtsPlaybackGate {
  final Set<Object> _owners = {};
  bool get blocked => _owners.isNotEmpty;

  TtsPlaybackLease acquire() {
    final token = Object();
    _owners.add(token);
    return TtsPlaybackLease._(() => _owners.remove(token));
  }

  /// Reserve synchronously; a failed native stop must never grant capture.
  Future<TtsPlaybackLease> acquireAfterStopping(Future<void> Function() stop) async {
    final lease = acquire();
    try {
      await stop();
      return lease;
    } catch (_) {
      lease.release();
      rethrow;
    }
  }

  bool permits(int requestEpoch, int currentEpoch) =>
      !blocked && requestEpoch == currentEpoch;
}

class TtsPlaybackLease {
  TtsPlaybackLease._(this._release);
  void Function()? _release;

  /// Idempotent; one caller can never release another caller's recording scope.
  void release() {
    final release = _release;
    _release = null;
    release?.call();
  }
}

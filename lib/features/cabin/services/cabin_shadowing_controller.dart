import 'dart:async';

import 'package:flutter/foundation.dart';

abstract interface class CabinShadowingRecorder {
  Future<bool> hasPermission();
  Future<void> start(String path);
  Future<void> stop();
  Future<void> dispose();
}

abstract interface class CabinShadowingPlayback {
  Future<void> play(String path, {Duration? start, Duration? end});
  Future<void> stop();
  Future<void> dispose();
}

/// Only the owning job's scratch folder may be removed. Native recorder return
/// paths are deliberately not part of this boundary.
abstract interface class CabinShadowingFiles {
  String get takePath;
  Future<bool> hasTake();
  Future<void> delete();
}

enum CabinShadowingState { idle, preparing, recording, stopping, playingSample, playingTake, closed }
enum CabinShadowingFailure { captureBusy, permission, recording, playback, cleanup }

/// Explicit, local, non-scoring listen/record/replay. No STT, TTS, cloud upload,
/// automatic grading or changes to any review schedule are performed here.
class CabinShadowingController extends ChangeNotifier {
  CabinShadowingController({required CabinShadowingRecorder recorder,
      required CabinShadowingPlayback playback,
      required Future<CabinShadowingFiles> Function() createFiles,
      required bool Function() captureBusy,
      this.recordingLimit = const Duration(seconds: 30)})
      : _recorder = recorder, _playback = playback,
        _createFiles = createFiles, _captureBusy = captureBusy;

  final CabinShadowingRecorder _recorder;
  final CabinShadowingPlayback _playback;
  final Future<CabinShadowingFiles> Function() _createFiles;
  final bool Function() _captureBusy;
  final Duration recordingLimit;
  CabinShadowingFiles? _files;
  Future<void> _tail = Future<void>.value();
  Future<bool>? _closeFuture;
  Timer? _limit;
  int _generation = 0;
  bool _closing = false;
  bool _recorderBroken = false;
  bool _hasTake = false;
  bool _takeStarted = false;
  CabinShadowingState _state = CabinShadowingState.idle;
  CabinShadowingFailure? _failure;

  CabinShadowingState get state => _state;
  CabinShadowingFailure? get failure => _failure;
  bool get hasTake => _hasTake;
  bool get canRecord => !_closing && !_recorderBroken &&
      _state != CabinShadowingState.preparing && _state != CabinShadowingState.stopping;

  void _publish(CabinShadowingState state, [CabinShadowingFailure? failure]) {
    if (_closing) return;
    _state = state;
    _failure = failure;
    notifyListeners();
  }

  Future<void> _enqueue(Future<void> Function() work) {
    final result = _tail.then((_) => work());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  Future<void> startRecording() {
    if (!canRecord || _state == CabinShadowingState.recording) return Future.value();
    final ticket = ++_generation;
    bool current() => !_closing && ticket == _generation && !_captureBusy();
    if (_captureBusy()) {
      _publish(CabinShadowingState.idle, CabinShadowingFailure.captureBusy);
      return Future.value();
    }
    _publish(CabinShadowingState.preparing);
    return _enqueue(() async {
      try {
        await _playback.stop();
        if (!current()) return;
        final permission = await _recorder.hasPermission();
        if (!current()) return;
        if (!permission) {
          _publish(CabinShadowingState.idle, CabinShadowingFailure.permission);
          return;
        }
        _hasTake = false; // Explicit re-record replaces this job's previous take.
        _takeStarted = false;
        await _files?.delete();
        _files = null;
        if (!current()) return;
        _files = await _createFiles();
        if (!current()) return;
        await _recorder.start(_files!.takePath);
        if (!current()) {
          await _stopNative();
          return;
        }
        _takeStarted = true;
        _publish(CabinShadowingState.recording);
        _limit = Timer(recordingLimit, () => unawaited(stop()));
      } catch (_) {
        // A native start can partially succeed before throwing. Always attempt
        // stop, and dispose the recorder if stop itself fails.
        try { await _stopNative(); } catch (_) {}
        if (!_closing && ticket == _generation) {
          _publish(CabinShadowingState.idle, CabinShadowingFailure.recording);
        }
      } finally {
        if (!_closing && ticket == _generation &&
            _state == CabinShadowingState.preparing && _captureBusy()) {
          _publish(CabinShadowingState.idle, CabinShadowingFailure.captureBusy);
        }
      }
    });
  }

  Future<void> _stopNative() async {
    try {
      await _recorder.stop();
    } catch (_) {
      _recorderBroken = true;
      try { await _recorder.dispose(); } catch (_) {}
      rethrow;
    }
  }

  Future<void> stop({bool interrupted = false}) {
    if (_closing) return Future.value();
    final ticket = ++_generation;
    _limit?.cancel();
    _publish(CabinShadowingState.stopping);
    return _enqueue(() async {
      var failed = false;
      try { await _playback.stop(); } catch (_) { failed = true; }
      try { await _stopNative(); } catch (_) { failed = true; }
      try { _hasTake = _takeStarted && (await _files?.hasTake() ?? false); } catch (_) { failed = true; }
      if (failed) _hasTake = false;
      if (!_closing && ticket == _generation) {
        _publish(CabinShadowingState.idle, interrupted
            ? CabinShadowingFailure.captureBusy
            : failed ? CabinShadowingFailure.recording : null);
      }
    });
  }

  /// Called when another capture starts or the app leaves the foreground.
  /// Invalidate a pending permission/start request immediately.
  Future<void> interrupt() => stop(interrupted: true);

  Future<void> playSample(String path, {required Duration start, required Duration end}) =>
      _play(path, start: start, end: end, sample: true);

  Future<void> playTake() {
    final files = _files;
    if (!_hasTake || files == null) return Future.value();
    return _play(files.takePath, sample: false);
  }

  Future<void> _play(String path, {Duration? start, Duration? end, required bool sample}) {
    if (_closing || _state == CabinShadowingState.preparing ||
        _state == CabinShadowingState.recording || _state == CabinShadowingState.stopping) {
      return Future.value();
    }
    final ticket = ++_generation;
    if (_captureBusy()) {
      _publish(CabinShadowingState.idle, CabinShadowingFailure.captureBusy);
      return Future.value();
    }
    return _enqueue(() async {
      try {
        await _playback.stop();
        if (_closing || ticket != _generation) return;
        if (_captureBusy()) {
          _publish(CabinShadowingState.idle, CabinShadowingFailure.captureBusy);
          return;
        }
        _publish(sample ? CabinShadowingState.playingSample : CabinShadowingState.playingTake);
        // Playback futures can last until end of audio: do not block queued stop
        // or recorder preparation behind them. Generation guards hide stale UI.
        unawaited(_playback.play(path, start: start, end: end).then((_) {
          if (!_closing && ticket == _generation) _publish(CabinShadowingState.idle);
        }, onError: (Object _, StackTrace __) {
          if (!_closing && ticket == _generation) {
            _publish(CabinShadowingState.idle, CabinShadowingFailure.playback);
          }
        }));
      } catch (_) {
        if (!_closing && ticket == _generation) {
          _publish(CabinShadowingState.idle, CabinShadowingFailure.playback);
        }
      }
    });
  }

  /// Idempotent asynchronous teardown. Invalidates work BEFORE waiting for the
  /// serial tail, so closing during permission/native start never leaves a mic.
  Future<bool> close() {
    if (_closeFuture != null) return _closeFuture!;
    _closing = true;
    _generation++;
    _limit?.cancel();
    _state = CabinShadowingState.closed;
    var safe = true;
    void nativeFailure() {
      safe = false;
      _failure = CabinShadowingFailure.recording;
    }
    return _closeFuture = _enqueue(() async {
      try { await _playback.stop(); } catch (_) { nativeFailure(); }
      try { await _stopNative(); } catch (_) { nativeFailure(); }
      try { await _recorder.dispose(); } catch (_) { nativeFailure(); }
      try { await _playback.dispose(); } catch (_) { nativeFailure(); }
    }).then((_) async {
      try {
        await _files?.delete();
        return safe;
      } catch (_) {
        _failure = CabinShadowingFailure.cleanup;
        return false;
      }
    });
  }

  @override
  void dispose() {
    unawaited(close());
    super.dispose();
  }
}

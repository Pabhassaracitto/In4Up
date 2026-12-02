import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

/// A narrow transport port: sample playback never opens another source.
abstract interface class VideoCueSampleTransport {
  Duration get position;
  Duration get duration;
  bool get initialized;
  void addListener(VoidCallback listener);
  void removeListener(VoidCallback listener);
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> play();
}

class VideoPlayerSampleTransport implements VideoCueSampleTransport {
  VideoPlayerSampleTransport(this.controller);
  final VideoPlayerController controller;
  @override
  Duration get position => controller.value.position;
  @override
  Duration get duration => controller.value.duration;
  @override
  bool get initialized => controller.value.isInitialized;
  @override
  void addListener(VoidCallback listener) => controller.addListener(listener);
  @override
  void removeListener(VoidCallback listener) => controller.removeListener(listener);
  @override
  Future<void> pause() => controller.pause();
  @override
  Future<void> seek(Duration position) => controller.seekTo(position);
  @override
  Future<void> play() => controller.play();
}

enum VideoCueSamplePhase { idle, starting, playing, stopping, error, closed }

/// A single bounded, replayable video sample. Commands are serialized and an
/// invalidated start cannot play after stop/close, even if seek is still in
/// flight. A deadline is a fallback when the native position stops updating.
class VideoCueSampleSession extends ChangeNotifier {
  VideoCueSampleSession({
    required VideoCueSampleTransport transport,
    required this.start,
    required this.end,
    required this.speed,
  }) : _transport = transport {
    _transport.addListener(_onPosition);
  }

  final VideoCueSampleTransport _transport;
  final Duration start;
  final Duration end;
  final double speed;
  Future<void> _tail = Future<void>.value();
  Timer? _deadline;
  int _generation = 0;
  bool _closed = false;
  VideoCueSamplePhase _phase = VideoCueSamplePhase.idle;
  VideoCueSamplePhase get phase => _phase;
  bool get busy => _phase == VideoCueSamplePhase.starting || _phase == VideoCueSamplePhase.stopping;
  bool get playing => _phase == VideoCueSamplePhase.playing;

  void _setPhase(VideoCueSamplePhase value) {
    if (_closed) return;
    _phase = value;
    notifyListeners();
  }

  Future<void> _enqueue(Future<void> Function() operation) {
    final result = _tail.then((_) => operation());
    _tail = result.then((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  Future<void> play() {
    if (_closed || busy || playing) return Future.value();
    final generation = ++_generation;
    final boundedEnd = end > _transport.duration ? _transport.duration : end;
    if (!_transport.initialized || start < Duration.zero || start >= boundedEnd || speed <= 0 || !speed.isFinite) {
      _setPhase(VideoCueSamplePhase.error);
      return Future.value();
    }
    _setPhase(VideoCueSamplePhase.starting);
    bool current() => !_closed && generation == _generation;
    return _enqueue(() async {
      try {
        await _transport.pause();
        if (!current()) return;
        await _transport.seek(start);
        if (!current()) return;
        await _transport.play();
        if (!current()) return;
        _setPhase(VideoCueSamplePhase.playing);
        final wait = Duration(milliseconds: ((boundedEnd - start).inMilliseconds / speed).ceil() + 1000);
        _deadline = Timer(wait, () { if (current()) unawaited(stop()); });
        _onPosition();
      } catch (_) {
        if (current()) {
          try { await _transport.pause(); } catch (_) {}
          if (current()) _setPhase(VideoCueSamplePhase.error);
        }
      }
    });
  }

  void _onPosition() {
    if (_closed || !playing) return;
    final boundedEnd = end > _transport.duration ? _transport.duration : end;
    if (_transport.position >= boundedEnd) unawaited(stop());
  }

  Future<void> stop() {
    if (_closed) return Future.value();
    ++_generation;
    _deadline?.cancel();
    _deadline = null;
    _setPhase(VideoCueSamplePhase.stopping);
    return _enqueue(() async {
      try {
        await _transport.pause();
        if (!_closed) _setPhase(VideoCueSamplePhase.idle);
      } catch (_) {
        if (!_closed) _setPhase(VideoCueSamplePhase.error);
      }
    });
  }

  /// Wait for outstanding transport work, then leave the video paused.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    ++_generation;
    _deadline?.cancel();
    _transport.removeListener(_onPosition);
    await _enqueue(() async {
      try { await _transport.pause(); } catch (_) {}
    });
    _phase = VideoCueSamplePhase.closed;
    super.dispose();
  }
}

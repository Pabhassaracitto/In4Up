import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in4up_stt/models/stt_model_info.dart';

import '../models/video_info.dart';
import 'subtitle_parser.dart';
import 'video_transcription_job.dart';

/// UI state of one video transcription attempt.
///
/// A controller is single-use. Hiding the progress UI does not cancel the job;
/// closing/disposing the owner does. This distinction is what lets the video
/// remain usable while the offline job is running.
enum VideoTranscriptionState {
  idle,
  running,
  cancelling,
  completed,
  failed,
  cancelled,
  closed,
}

/// The result is tied to the exact source snapshot used by the job. Callers
/// must not substitute the currently displayed video when applying it.
class VideoTranscriptionResult {
  const VideoTranscriptionResult({required this.video, required this.cues});

  final VideoInfo video;
  final List<SubtitleCue> cues;
}

/// Owns one [VideoTranscriptionJob] and its immutable result.
///
/// The job remains responsible for FFmpeg/Whisper cancellation, temporary
/// files and session disposal. This class only prevents stale UI/result
/// publication and provides explicit hide/show/apply/close operations.
class VideoTranscriptionController extends ChangeNotifier {
  VideoTranscriptionController({
    VideoTranscriptionJob Function()? jobFactory,
  }) : _jobFactory = jobFactory ?? (() => VideoTranscriptionJob());

  final VideoTranscriptionJob Function() _jobFactory;
  final Completer<VideoTranscriptionResult?> _resultCompleter =
      Completer<VideoTranscriptionResult?>();

  VideoTranscriptionJob? _job;
  VideoInfo? _video;
  VideoTranscriptionState _state = VideoTranscriptionState.idle;
  VideoTranscriptionPhase _phase = VideoTranscriptionPhase.preparing;
  double? _fraction;
  Object? _error;
  List<SubtitleCue>? _cues;
  bool _visible = true;
  bool _cancelling = false;
  bool _disposed = false;
  int _generation = 0;

  VideoTranscriptionState get state => _state;
  VideoTranscriptionPhase get phase => _phase;
  double? get fraction => _fraction;
  Object? get error => _error;
  VideoInfo? get video => _video;
  bool get isStarted => _state != VideoTranscriptionState.idle;
  bool get isClosed => _disposed || _state == VideoTranscriptionState.closed;
  bool get isDisposed => _disposed;
  bool get isRunning => _state == VideoTranscriptionState.running ||
      _state == VideoTranscriptionState.cancelling;
  bool get isCancelling => _state == VideoTranscriptionState.cancelling;
  bool get isVisible => _visible && !isClosed;
  bool get canApply => _state == VideoTranscriptionState.completed &&
      _cues != null && !_disposed;
  bool get isModelMissing => errorKind == VideoTranscriptionError.modelMissing;

  VideoTranscriptionError? get errorKind {
    final value = _error;
    return value is VideoTranscriptionException ? value.kind : null;
  }

  /// Completes only after Apply, Close, or owner disposal. A completed job is
  /// deliberately not applied automatically: the user chooses whether to
  /// replace the currently displayed subtitle source.
  Future<VideoTranscriptionResult?> get result => _resultCompleter.future;

  /// Starts the single job for [video]. Repeated calls are ignored, which
  /// protects against double taps before the first async gap.
  bool start(
    VideoInfo video, {
    required String language,
    WhisperModelLevel? model,
  }) {
    if (_disposed || _state != VideoTranscriptionState.idle) return false;

    _video = video;
    _state = VideoTranscriptionState.running;
    _phase = VideoTranscriptionPhase.preparing;
    _fraction = null;
    _error = null;
    _cues = null;
    _visible = true;
    _cancelling = false;
    final ticket = ++_generation;

    late final VideoTranscriptionJob job;
    try {
      job = _jobFactory();
      _job = job;
    } catch (error) {
      _state = VideoTranscriptionState.failed;
      _error = error;
      notifyListeners();
      return true;
    }

    notifyListeners();
    unawaited(_run(job, ticket, video, language, model));
    return true;
  }

  Future<void> _run(
    VideoTranscriptionJob job,
    int ticket,
    VideoInfo video,
    String language,
    WhisperModelLevel? model,
  ) async {
    try {
      final cues = await job.run(
        video,
        language: language,
        model: model,
        onProgress: (phase, fraction) {
          if (!_isCurrent(ticket, job) || _cancelling) return;
          _phase = phase;
          _fraction = fraction;
          notifyListeners();
        },
      );
      if (!_isCurrent(ticket, job)) return;
      if (_cancelling) {
        // Cancellation may race with a native success. Never publish that
        // late result after the user asked to stop.
        _state = VideoTranscriptionState.cancelled;
        _cues = null;
      } else {
        _cues = cues;
        _state = VideoTranscriptionState.completed;
        _fraction = null;
      }
      notifyListeners();
    } catch (error) {
      if (!_isCurrent(ticket, job)) return;
      final cancelled = _cancelling ||
          error is VideoTranscriptionException &&
              error.kind == VideoTranscriptionError.cancelled;
      _state = cancelled
          ? VideoTranscriptionState.cancelled
          : VideoTranscriptionState.failed;
      _error = cancelled ? null : error;
      _cues = null;
      _fraction = null;
      notifyListeners();
    }
  }

  bool _isCurrent(int ticket, VideoTranscriptionJob job) =>
      !_disposed &&
      ticket == _generation &&
      identical(_job, job) &&
      _state != VideoTranscriptionState.closed;

  /// Requests cooperative cancellation. The panel remains in a visible
  /// cancelling state until the job finishes its cleanup.
  void cancel() {
    if (!isRunning || _cancelling) return;
    _cancelling = true;
    _state = VideoTranscriptionState.cancelling;
    notifyListeners();
    final job = _job;
    if (job != null) unawaited(_cancelJob(job));
  }

  Future<void> _cancelJob(VideoTranscriptionJob job) async {
    try {
      await job.cancel();
    } catch (_) {
      // The job's own finally block still owns session/temp cleanup. A
      // cancellation failure must not become an unhandled async error.
    }
  }

  /// Hides only the UI. The job and its result remain alive and can be reopened.
  void hide() {
    if (isClosed || !isStarted || !_visible) return;
    _visible = false;
    notifyListeners();
  }

  void show() {
    if (isClosed || !isStarted || _visible) return;
    _visible = true;
    notifyListeners();
  }

  /// Applies the held result once, bound to the video used by this job.
  VideoTranscriptionResult? apply() {
    if (!canApply) return null;
    final result = VideoTranscriptionResult(
      video: _video!,
      cues: List<SubtitleCue>.unmodifiable(_cues!),
    );
    _state = VideoTranscriptionState.closed;
    _visible = false;
    _complete(result);
    notifyListeners();
    return result;
  }

  /// Closes the panel without applying a result. If work is still running it
  /// is cancelled first; late completion is then ignored by the generation
  /// guard and by the closed state.
  void dismiss() {
    if (_disposed || isClosed) return;
    if (isRunning) {
      _cancelling = true;
      final job = _job;
      if (job != null) unawaited(_cancelJob(job));
    }
    _state = VideoTranscriptionState.closed;
    _visible = false;
    _complete(null);
    notifyListeners();
  }

  void _complete(VideoTranscriptionResult? value) {
    if (!_resultCompleter.isCompleted) _resultCompleter.complete(value);
  }

  /// Stops owner work without notifying listeners. This is for route/overlay
  /// teardown, where a ListenableBuilder may still be removing its listener.
  /// The owner disposes the notifier after the widget tree has been unmounted.
  void shutdown() {
    if (_disposed) return;
    if (isRunning) {
      _cancelling = true;
      final job = _job;
      if (job != null) unawaited(_cancelJob(job));
    }
    _state = VideoTranscriptionState.closed;
    _visible = false;
    _complete(null);
  }

  @override
  void dispose() {
    if (_disposed) return;
    shutdown();
    _disposed = true;
    _generation++;
    super.dispose();
  }
}

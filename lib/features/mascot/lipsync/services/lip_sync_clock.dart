// lib/features/mascot/lipsync/services/lip_sync_clock.dart
//
// LS-P0-3 / PLAN-065 — Đồng hồ khẩu hình gắn với epoch của `TtsService`.
// File THUẦN Dart (dart:async + dart:math) — test được bằng FakeAsync + StreamController.
//
// Ba cơ chế đồng bộ chính xác như người nói thật ngoài đời:
//   1) just_audio (file/URL — Edge TTS, Piper, VieNeu, OpenAI, Google):
//      `attachPositionStream(..., enableSubFrameInterpolation: true)` kết hợp
//      mốc phần cứng `AudioPlayer.positionStream` (~200 ms) với bộ nội suy con
//      33 ms (~30 FPS) theo `playbackSpeed` + bù trễ thị giác `visualLeadMs`
//      (+42 ms — môi khép trước đỉnh âm thanh đúng sinh học người thật), nên
//      không bao giờ nhảy bậc thang 200 ms làm nuốt phụ âm `/p, b, m, f, v/`.
//   2) System TTS (`flutter_tts` — Android/iOS/Windows/macOS):
//      `jumpToPositionMs(...)` khóa pha tức thì vào từng từ khi OS bắn
//      `setProgressHandler(text, start, end, word)` (Tầng B thời gian thực —
//      không trôi tích lũy dù đọc đoạn dài).
//   3) Barge-in: `stop()` đồng bộ, hủy timer/sub ngay (0 ms ≤ 60 ms DoD),
//      trả miệng về `sil` tức thì.

import 'dart:async';
import 'dart:math' as math;

import '../domain/viseme_event.dart';

/// Đồng hồ khẩu hình cho một lần phát TTS.
class LipSyncClock {
  LipSyncClock({
    required VisemeTimeline timeline,
    required this.epoch,
    this.visualLeadMs = 0,
    this.playbackSpeed = 1.0,
    this.onChanged,
  }) : _timeline = timeline;

  /// Bù trễ thị giác–thính giác mặc định cho luồng âm thanh thực (42 ms).
  static const int kNaturalVisualLeadMs = 42;

  VisemeTimeline _timeline;

  /// Timeline đang phát (có thể tinh chỉnh nóng khi biết `durationStream` thật).
  VisemeTimeline get timeline => _timeline;

  /// Epoch của phiên phát (khớp `_playbackEpoch` của `TtsService`).
  final int epoch;

  /// Bù trễ hiển thị (ms, cộng vào vị trí media khi tra timeline).
  final int visualLeadMs;

  /// Tốc độ phát hiện hành (dùng khi nội suy khung 33 ms giữa hai mốc stream).
  double playbackSpeed;

  /// Callback tùy chọn mỗi khi vị trí/trạng thái đổi.
  final void Function()? onChanged;

  int _positionMs = 0;
  bool _running = false;
  bool _disposed = false;
  bool _subFrameInterpolation = false;
  bool Function()? _epochValidator;

  StreamSubscription<Duration>? _positionSub;
  Timer? _timer;
  final Stopwatch _subFrameStopwatch = Stopwatch();

  /// Vị trí hiện tại (ms, theo timebase của timeline).
  int get positionMs => _positionMs;

  /// Vị trí nội suy con (ms) theo đồng hồ phần cứng giữa hai mốc stream.
  int get effectivePositionMs => _effectivePositionMs;

  /// Vị trí tra cứu đã cộng `visualLeadMs` (kẹp an toàn trong timeline).
  int get effectiveQueryPositionMs {
    final pos = _effectivePositionMs;
    return _timeline.durationMs > 0
        ? (pos + visualLeadMs).clamp(0, _timeline.durationMs - 1)
        : pos + visualLeadMs;
  }

  int get _effectivePositionMs {
    if (!_subFrameInterpolation || !_running || !_subFrameStopwatch.isRunning) {
      return _positionMs;
    }
    final subMs =
        (_subFrameStopwatch.elapsedMilliseconds * playbackSpeed.clamp(0.25, 3.0))
            .round();
    // Giới hạn tối đa 240 ms (~1 chu kỳ positionStream của just_audio) để
    // không bao giờ tự trôi nếu stream tạm ngưng trong test.
    final nextMs = _positionMs + subMs.clamp(0, 240);
    if (_timeline.durationMs > 0) {
      return math.min<int>(nextMs, _timeline.durationMs - 1);
    }
    return nextMs;
  }

  /// Event tại vị trí hiện tại (null nếu ngoài timeline / đã dừng).
  VisemeEvent? get currentEvent {
    if (!_running) return null;
    final pos = _effectivePositionMs;
    final queryMs = _timeline.durationMs > 0
        ? (pos + visualLeadMs).clamp(0, _timeline.durationMs - 1)
        : pos + visualLeadMs;
    return _timeline.eventAt(queryMs);
  }

  bool get isRunning => _running;

  /// Cập nhật nóng timeline (ví dụ khi `AudioPlayer.durationStream` vừa giải mã
  /// xong độ dài thực của file MP3) mà không làm đứt vị trí đang đọc.
  void updateTimeline(VisemeTimeline nextTimeline) {
    if (_disposed) return;
    _timeline = nextTimeline;
    if (_running) {
      onChanged?.call();
    }
  }

  /// Nhảy/khóa cứng vị trí đồng hồ tới mốc [targetMs] (dùng cho Tầng B
  /// `FlutterTts.setProgressHandler` theo từng từ thời gian thực).
  void jumpToPositionMs(int targetMs) {
    if (_disposed) return;
    final maxMs = math.max(0, _timeline.durationMs);
    _positionMs = maxMs > 0 ? targetMs.clamp(0, maxMs) : math.max(0, targetMs);
    if (_running) {
      onChanged?.call();
    }
  }

  /// Gắn nguồn vị trí just_audio (`AudioPlayer.positionStream`).
  /// [expectedEpoch] phải khớp epoch của clock, nếu không bỏ qua.
  ///
  /// Khi [enableSubFrameInterpolation] = `true`, đồng hồ chạy thêm nhịp nội suy
  /// 33 ms (~30 FPS) giữa các lần `positionStream` phát (~200 ms/lần) và khóa
  /// pha lại ngay mỗi khi nhận mốc phần cứng thật.
  void attachPositionStream(
    Stream<Duration> stream, {
    required int expectedEpoch,
    bool Function()? isEpochStillValid,
    bool enableSubFrameInterpolation = false,
    Duration subFrameInterval = const Duration(milliseconds: 33),
  }) {
    if (_disposed || expectedEpoch != epoch) return;
    _epochValidator = isEpochStillValid;
    _subFrameInterpolation = enableSubFrameInterpolation;
    _positionSub?.cancel();
    _positionSub = stream.listen((d) {
      if (_disposed || !_running) return;
      if (isEpochStillValid != null && !isEpochStillValid()) {
        stop();
        return;
      }
      _positionMs = d.inMilliseconds;
      if (_subFrameInterpolation) {
        _subFrameStopwatch
          ..reset()
          ..start();
      }
      onChanged?.call();
    });
  }

  /// Chạy đồng hồ Timer (offline / Tầng B–C). [interval] mặc định 33 ms (~30 FPS).
  void startTimerClock({
    Duration interval = const Duration(milliseconds: 33),
    bool Function()? isEpochStillValid,
  }) {
    if (_disposed) return;
    _epochValidator = isEpochStillValid;
    _timer?.cancel();
    _running = true;
    _timer = Timer.periodic(interval, (_) {
      if (_disposed || !_running) return;
      if (isEpochStillValid != null && !isEpochStillValid()) {
        stop();
        return;
      }
      final stepMs =
          (interval.inMilliseconds * playbackSpeed.clamp(0.25, 3.0)).round();
      _positionMs += math.max<int>(1, stepMs);
      if (_positionMs >= _timeline.durationMs) {
        stop();
        return;
      }
      onChanged?.call();
    });
  }

  /// Bắt đầu chạy đồng hồ sau khi gắn timeline/epoch.
  void start() {
    if (_disposed) return;
    _running = true;
    if (_timer == null && _positionSub == null) {
      startTimerClock(isEpochStillValid: _epochValidator);
    }
  }

  /// Tạm dừng (giữ vị trí). just_audio tự dừng position khi pause.
  void pause() {
    _running = false;
    _subFrameStopwatch.stop();
    onChanged?.call();
  }

  /// Tiếp tục từ vị trí đã dừng.
  void resume() {
    if (_disposed) return;
    _running = true;
    if (_timer == null && _positionSub == null) {
      startTimerClock(isEpochStillValid: _epochValidator);
    } else if (_subFrameInterpolation) {
      _subFrameStopwatch
        ..reset()
        ..start();
    }
    onChanged?.call();
  }

  /// Dừng hẳn (barge-in / stop): hủy timer + sub đồng bộ, miệng về `sil`.
  /// Không await — đáp ứng DoD hủy timeline ≤60 ms.
  void stop() {
    _running = false;
    _subFrameStopwatch
      ..stop()
      ..reset();
    _timer?.cancel();
    _timer = null;
    _positionSub?.cancel();
    _positionSub = null;
    onChanged?.call();
  }

  /// Giải phóng tài nguyên (gọi khi dispose widget/service).
  void dispose() {
    _disposed = true;
    stop();
  }
}

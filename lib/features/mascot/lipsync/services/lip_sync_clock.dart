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
  Timer? _subFrameTimer;
  Duration? _timerInterval;
  Duration _subFrameInterval = const Duration(milliseconds: 24);
  double _fractionalMs = 0.0;
  bool _hasHardwareAnchor = false;
  final Stopwatch _subFrameStopwatch = Stopwatch();

  /// Ngưỡng lệch phần cứng được nới mượt thay vì giật (ADR-0100 D5).
  static const int kEaseReanchorMaxMs = 48;

  /// Trên ngưỡng này coi như seek / đổi chunk / buffer → khóa cứng ngay.
  static const int kHardSnapReanchorMs = 120;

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

  double get _exactPositionMs {
    final base = _positionMs + _fractionalMs;
    if (!_subFrameInterpolation || !_running || !_subFrameStopwatch.isRunning) {
      return base;
    }
    final subMs =
        _subFrameStopwatch.elapsedMilliseconds * playbackSpeed.clamp(0.25, 3.0);
    return base + subMs.clamp(0.0, 240.0);
  }

  int get _effectivePositionMs {
    final nextMs = _exactPositionMs.round();
    if (_timeline.durationMs > 0) {
      return nextMs.clamp(0, _timeline.durationMs - 1);
    }
    return math.max(0, nextMs);
  }

  void _setExactPosition(double exactMs) {
    final maxMs = math.max(0, _timeline.durationMs);
    final clamped = maxMs > 0 ? exactMs.clamp(0.0, maxMs.toDouble()) : math.max(0.0, exactMs);
    _positionMs = clamped.floor();
    _fractionalMs = clamped - _positionMs;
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
    final oldDur = _timeline.durationMs;
    final newDur = nextTimeline.durationMs;
    if (oldDur > 20 && newDur > 20 && oldDur != newDur) {
      // Giữ tỷ lệ pha khi header MP3 vừa báo duration thật (không giật từ).
      final exact = _exactPositionMs;
      final ratio = (exact / oldDur).clamp(0.0, 1.0);
      _timeline = nextTimeline;
      _setExactPosition(ratio * math.max(0, newDur - 1));
      if (_subFrameStopwatch.isRunning) {
        _subFrameStopwatch
          ..stop()
          ..reset()
          ..start();
      }
    } else {
      _timeline = nextTimeline;
      if (_positionMs > newDur && newDur > 0) {
        _setExactPosition((newDur - 1).toDouble());
      }
    }
    if (_running) {
      onChanged?.call();
    }
  }

  /// Nhảy/khóa cứng vị trí đồng hồ tới mốc [targetMs] (dùng cho Tầng B
  /// `FlutterTts.setProgressHandler` theo từng từ thời gian thực).
  void jumpToPositionMs(int targetMs) {
    if (_disposed) return;
    _setExactPosition(targetMs.toDouble());
    if (_subFrameStopwatch.isRunning) {
      _subFrameStopwatch
        ..stop()
        ..reset()
        ..start();
    }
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
    Duration subFrameInterval = const Duration(milliseconds: 24),
  }) {
    if (_disposed || expectedEpoch != epoch) return;
    _epochValidator = isEpochStillValid;
    _subFrameInterpolation = enableSubFrameInterpolation;
    _subFrameInterval = Duration(
      milliseconds: subFrameInterval.inMilliseconds.clamp(16, 33),
    );
    _hasHardwareAnchor = false;
    _positionSub?.cancel();
    _positionSub = stream.listen((d) {
      if (_disposed || !_running) return;
      if (isEpochStillValid != null && !isEpochStillValid()) {
        stop();
        return;
      }
      final hwMs = math.max(0, d.inMilliseconds);
      if (!_subFrameInterpolation || !_hasHardwareAnchor) {
        _setExactPosition(hwMs.toDouble());
        _hasHardwareAnchor = true;
      } else {
        final predicted = _exactPositionMs;
        final delta = hwMs - predicted;
        final absDelta = delta.abs();
        if (absDelta > kHardSnapReanchorMs) {
          // Seek / đổi câu / nghẽn buffer thật → khóa cứng vào mốc phần cứng.
          _setExactPosition(hwMs.toDouble());
        } else if (absDelta > kEaseReanchorMaxMs) {
          _setExactPosition(predicted + delta * 0.70);
        } else if (absDelta > 2.0) {
          // Sai số thường trực của positionStream → triệt tiêu mượt 35%/mốc
          // thay vì giật lùi/tiến từng 200 ms.
          _setExactPosition(predicted + delta * 0.35);
        } else {
          _setExactPosition(predicted);
        }
      }
      if (_subFrameInterpolation) {
        _subFrameStopwatch
          ..stop()
          ..reset()
          ..start();
        _ensureSubFrameTimer();
      }
      onChanged?.call();
    });
    if (_running && _subFrameInterpolation && _hasHardwareAnchor) {
      _subFrameStopwatch
        ..stop()
        ..reset()
        ..start();
      _ensureSubFrameTimer();
    }
  }

  void _ensureSubFrameTimer() {
    // Chưa có mốc phần cứng đầu tiên (đang buffer / chờ stream): KHÔNG tạo
    // Timer định kỳ vô ích — vừa tiết kiệm pin vừa không giữ Timer lúc dispose.
    if (_disposed ||
        !_running ||
        !_subFrameInterpolation ||
        !_hasHardwareAnchor) {
      return;
    }
    if (_subFrameTimer?.isActive ?? false) return;
    _subFrameTimer = Timer.periodic(_subFrameInterval, (_) {
      if (_disposed || !_running) return;
      final valid = _epochValidator;
      if (valid != null && !valid()) {
        stop();
        return;
      }
      // Quá đuôi timeline + trần ngoại suy 240 ms mà stream đã im → ngừng timer
      // định kỳ cho tới khi có mốc phần cứng mới (không quay vòng vô hạn cuối câu).
      if (_timeline.durationMs > 0 &&
          _exactPositionMs >= _timeline.durationMs + 240.0) {
        _subFrameTimer?.cancel();
        _subFrameTimer = null;
        return;
      }
      onChanged?.call();
    });
  }

  /// Chạy đồng hồ Timer (offline / Tầng B–C). [interval] mặc định 16 ms (~60 Hz).
  void startTimerClock({
    Duration interval = const Duration(milliseconds: 16),
    bool Function()? isEpochStillValid,
  }) {
    if (_disposed) return;
    _epochValidator = isEpochStillValid;
    _timer?.cancel();
    final safeInterval = Duration(
      milliseconds: math.max(4, interval.inMilliseconds),
    );
    _timerInterval = safeInterval;
    _running = true;
    _timer = Timer.periodic(safeInterval, (_) {
      if (_disposed || !_running) return;
      if (isEpochStillValid != null && !isEpochStillValid()) {
        stop();
        return;
      }
      // Tích lũy phần lẻ để 0.65× / 1.25× không bị lượng tử hóa từng tick.
      final nextExact = _positionMs +
          _fractionalMs +
          safeInterval.inMilliseconds * playbackSpeed.clamp(0.25, 3.0);
      _setExactPosition(nextExact);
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
    if (_subFrameInterpolation &&
        _positionSub != null &&
        _hasHardwareAnchor) {
      if (!_subFrameStopwatch.isRunning) {
        _subFrameStopwatch
          ..stop()
          ..reset()
          ..start();
      }
      _ensureSubFrameTimer();
    } else if (_timer == null && _positionSub == null) {
      startTimerClock(
        interval: _timerInterval ?? const Duration(milliseconds: 16),
        isEpochStillValid: _epochValidator,
      );
    }
  }

  /// Tạm dừng (giữ đúng vị trí sub-frame đang hiển thị, hủy mọi timer nền).
  void pause() {
    if (!_running) return;
    final frozen = _effectivePositionMs;
    _running = false;
    _subFrameStopwatch
      ..stop()
      ..reset();
    _subFrameTimer?.cancel();
    _subFrameTimer = null;
    _timer?.cancel();
    _timer = null;
    _setExactPosition(frozen.toDouble());
    onChanged?.call();
  }

  /// Tiếp tục từ vị trí đã dừng.
  void resume() {
    if (_disposed || _running) return;
    _running = true;
    final interval = _timerInterval;
    if (interval != null && _positionSub == null) {
      startTimerClock(
        interval: interval,
        isEpochStillValid: _epochValidator,
      );
    } else if (_subFrameInterpolation &&
        _positionSub != null &&
        _hasHardwareAnchor) {
      _subFrameStopwatch
        ..stop()
        ..reset()
        ..start();
      _ensureSubFrameTimer();
    } else if (_positionSub == null) {
      startTimerClock(isEpochStillValid: _epochValidator);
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
    _subFrameTimer?.cancel();
    _subFrameTimer = null;
    _positionSub?.cancel();
    _positionSub = null;
    _hasHardwareAnchor = false;
    onChanged?.call();
  }

  /// Giải phóng tài nguyên (gọi khi dispose widget/service).
  void dispose() {
    _disposed = true;
    stop();
  }
}

// lib/features/mascot/lipsync/services/lip_sync_clock.dart
//
// LS-P0-3 — Đồng hồ khẩu hình gắn với epoch của `TtsService` (PLAN-062 D2).
// File THUẦN Dart (dart:async) — test được bằng FakeAsync + StreamController.
//
// Hai nguồn đồng hồ:
//   * just_audio (file/URL): `attachPositionStream` — đọc `positionStream`
//     của `AudioPlayer` (đã dùng ở `audio_player_service.dart`).
//   * offline (flutter_tts, không có position): `startTimerClock` — Timer
//     33 ms (~30 FPS) đếm từ 0, không đồng bộ phản hồi (Tầng C minh họa).
// Barge-in: `stop()` đồng bộ, hủy timer/sub ngay (≤60 ms theo DoD — thực tế
// là 0 ms vì không await). Epoch lệch ⇒ mọi cập nhật bị bỏ (không chạm timeline).

import 'dart:async';

import '../domain/viseme_event.dart';

/// Đồng hồ khẩu hình cho một lần phát TTS.
class LipSyncClock {
  LipSyncClock({
    required this.timeline,
    required this.epoch,
    this.visualLeadMs = 0,
    this.onChanged,
  });

  /// Timeline đang phát.
  final VisemeTimeline timeline;

  /// Epoch của phiên phát (khớp `_playbackEpoch` của `TtsService`).
  final int epoch;

  /// Bù trễ hiển thị (ms, cộng vào vị trí media khi tra timeline).
  final int visualLeadMs;

  /// Callback tùy chọn mỗi khi vị trí/trạng thái đổi.
  final void Function()? onChanged;

  int _positionMs = 0;
  bool _running = false;
  bool _disposed = false;

  StreamSubscription<Duration>? _positionSub;
  Timer? _timer;

  /// Vị trí hiện tại (ms, theo timebase của timeline).
  int get positionMs => _positionMs;

  /// Event tại vị trí hiện tại (null nếu ngoài timeline / đã dừng).
  VisemeEvent? get currentEvent =>
      _running ? timeline.eventAt(_positionMs + visualLeadMs) : null;

  bool get isRunning => _running;

  /// Gắn nguồn vị trí just_audio (`AudioPlayer.positionStream`).
  /// [expectedEpoch] phải khớp epoch của clock, nếu không bỏ qua.
  void attachPositionStream(
    Stream<Duration> stream, {
    required int expectedEpoch,
    bool Function()? isEpochStillValid,
  }) {
    if (_disposed || expectedEpoch != epoch) return;
    _positionSub?.cancel();
    _positionSub = stream.listen((d) {
      if (_disposed || !_running) return;
      if (isEpochStillValid != null && !isEpochStillValid()) {
        stop();
        return;
      }
      _positionMs = d.inMilliseconds;
      onChanged?.call();
    });
  }

  /// Chạy đồng hồ Timer (offline / Tầng C). [interval] mặc định 33 ms (~30 FPS).
  void startTimerClock({
    Duration interval = const Duration(milliseconds: 33),
    bool Function()? isEpochStillValid,
  }) {
    if (_disposed) return;
    _timer?.cancel();
    _running = true;
    _timer = Timer.periodic(interval, (_) {
      if (_disposed || !_running) return;
      if (isEpochStillValid != null && !isEpochStillValid()) {
        stop();
        return;
      }
      _positionMs += interval.inMilliseconds;
      if (_positionMs >= timeline.durationMs) {
        stop();
        return;
      }
      onChanged?.call();
    });
  }

  /// Bắt đầu chạy (đồng hồ Timer). Gọi sau khi gắn timeline/epoch.
  void start() {
    if (_disposed) return;
    _running = true;
    if (_timer == null && _positionSub == null) {
      startTimerClock();
    }
  }

  /// Tạm dừng (giữ vị trí). just_audio tự dừng position khi pause.
  void pause() {
    _running = false;
    onChanged?.call();
  }

  /// Tiếp tục từ vị trí đã dừng.
  void resume() {
    if (_disposed) return;
    _running = true;
    if (_timer == null && _positionSub == null) {
      startTimerClock();
    }
    onChanged?.call();
  }

  /// Dừng hẳn (barge-in / stop): hủy timer + sub đồng bộ, miệng về `sil`.
  /// Không await — đáp ứng DoD hủy timeline ≤60 ms.
  void stop() {
    _running = false;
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

// lib/features/mascot/lipsync/widgets/sara_idle_blink_driver.dart
//
// ADR-0100 D6 — Chớp mắt nhàn rỗi MỘT LẦN theo từng diện mạo:
//   * KHÔNG giữ Ticker nền: chỉ hẹn `Timer` một lần trong [3.6..6.0] s; khi tới
//     hạn mới nhờ widget bật Ticker ~200 ms cho `idleBlinkPulse` rồi tắt hẳn.
//   * Chỉ bật ở khung `size >= 76 dp`, góc chính diện, thật sự nghỉ (`sil`+rest),
//     không `disableAnimations`, app đang `resumed`, không bị `dimmed`.
//   * Đổi skin / bắt đầu nói / tắt cổng hiển thị / dispose hủy sạch Timer & xung.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../mascot_skin_preference.dart';
import '../domain/sara_expressive_rig.dart';

class SaraIdleBlinkDriver with WidgetsBindingObserver {
  SaraIdleBlinkDriver({
    required this.onStartPulse,
    required this.onCancelPulse,
  });

  final VoidCallback onStartPulse;
  final VoidCallback onCancelPulse;

  Timer? _timer;
  bool _attached = false;
  bool _eligible = false;
  bool _pulsing = false;
  int _cycle = 0;
  AppLifecycleState? _lifecycle = AppLifecycleState.resumed;

  @visibleForTesting
  bool get hasPendingTimer => _timer?.isActive ?? false;

  @visibleForTesting
  bool get isPulsing => _pulsing;

  void attach() {
    if (_attached) return;
    _attached = true;
    _lifecycle = WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    MascotSkinPreference.instance.addListener(_onSkinChanged);
  }

  void dispose() {
    _cancelTimer();
    if (_pulsing) {
      _pulsing = false;
      onCancelPulse();
    }
    if (_attached) {
      MascotSkinPreference.instance.removeListener(_onSkinChanged);
      WidgetsBinding.instance.removeObserver(this);
      _attached = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
    sync(_eligible);
  }

  void _onSkinChanged() {
    // Diện mạo mới bắt đầu chuỗi nhịp riêng (tránh nhảy mí mắt giữa chừng).
    if (_pulsing) {
      _pulsing = false;
      onCancelPulse();
    }
    _cycle = 0;
    sync(_eligible);
  }

  void sync(bool eligible) {
    _eligible = eligible;
    final canSchedule = eligible && _lifecycle == AppLifecycleState.resumed;
    if (!canSchedule) {
      _cancelTimer();
      if (_pulsing) {
        _pulsing = false;
        onCancelPulse();
      }
      return;
    }
    if (!_pulsing && _timer == null) {
      _scheduleNext();
    }
  }

  /// Gọi khi Ticker của widget đã chạy xong xung ~200 ms và trả pose về `rest`.
  void completePulse() {
    if (!_pulsing) return;
    _pulsing = false;
    _cycle++;
    if (_eligible && _lifecycle == AppLifecycleState.resumed) {
      _scheduleNext();
    }
  }

  @visibleForTesting
  void debugFireNow() {
    if (!_eligible || _pulsing) return;
    _cancelTimer();
    _pulsing = true;
    onStartPulse();
  }

  void _scheduleNext() {
    final skinKey = MascotSkinPreference.instance.skin.index;
    final delayMs = SaraExpressivePose.nextIdleBlinkDelayMs(skinKey, _cycle);
    _timer = Timer(Duration(milliseconds: delayMs), debugFireNow);
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }
}

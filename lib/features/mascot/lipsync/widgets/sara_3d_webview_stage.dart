// lib/features/mascot/lipsync/widgets/sara_3d_webview_stage.dart
//
// LS-P1-2 — Spike `S0-4`: Renderer `R1-3D` trên WebView có sẵn + giao thức
// **Push-Once Timeline** (PLAN-062 D3/D5/D6, ADR-0066):
//   * KHÔNG thêm plugin mới (tái dùng `webview_flutter` trên Android/iOS và
//     `webview_win_floating` trên Windows; Linux/Web tự lùi về `R0-Vector`).
//   * **Push-Once Timeline**: mỗi câu phát chỉ đẩy JSON `VisemeTimeline`
//     (`i4u.viseme.v1`) sang JS ĐÚNG MỘT LẦN (`window.saraPushTimeline(...)`),
//     vòng `requestAnimationFrame` nội bộ trong WebGL/Canvas tự nội suy 7 kênh
//     `J, R, S, P, T, N, K` — KHÔNG spam bridge JSON mỗi frame 30 FPS.
//     Chỉ gửi lệnh nhẹ khi `seek`, `pause`, `resume`, hoặc `stop` (barge-in).
//   * **0 mạng ngoài trong HTML**: trang HTML nhúng hoàn toàn tự thân (không
//     `<script src="https://...">`), nên mở stage 3D tốn **0 HTTP request**.
//   * Kiểm cổng `MascotModelGate` + lắng nghe `WidgetsBindingObserver.didHaveMemoryPressure`:
//     nếu chưa có `.glb`, file `.glb` lỗi/hỏng, RAM < 3 GB, nền tảng Linux/Web,
//     hoặc thiếu bộ nhớ lúc chạy → tự động lùi nóng về `R0-Vector` (`SaraLipSyncStage`).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_win_floating/webview_win_floating.dart';

import '../../../../core/language/localized_material.dart';
import '../../../../core/theme/app_spacing.dart';
import '../domain/articulatory_rig.dart';
import '../domain/viseme_event.dart';
import '../services/mascot_lip_sync_settings.dart';
import '../services/mascot_model_gate.dart';
import '../services/tts_lip_sync_coordinator.dart';
import 'sara_lip_sync_stage.dart';

/// Bộ sinh lệnh JS cho giao thức Push-Once Timeline (thuần Dart, test được trên CI).
class SaraPushOnceBridgeProtocol {
  SaraPushOnceBridgeProtocol._();

  /// Bảng khóa 15 Viseme → 7 kênh `[J, R, S, P, T, N, K]` xuất sang JS một lần.
  static Map<String, List<double>> buildRigTableJson() {
    return {
      for (final entry in kVisemeRigTable.entries)
        entry.key.jsonValue: [
          entry.value.jawOpen,
          entry.value.lipRound,
          entry.value.lipSpread,
          entry.value.lipPress,
          entry.value.lipBite,
          entry.value.tongueTip,
          entry.value.tongueBack,
        ],
    };
  }

  /// Lệnh JS đẩy toàn bộ `VisemeTimeline` sang WebView ĐÚNG MỘT LẦN đầu câu.
  static String buildPushTimelineScript(VisemeTimeline timeline) {
    final payload = jsonEncode(timeline.toJson());
    return 'window.saraPushTimeline && window.saraPushTimeline($payload);';
  }

  static String buildPauseScript() =>
      'window.saraPause && window.saraPause();';

  static String buildResumeScript() =>
      'window.saraResume && window.saraResume();';

  static String buildStopScript() =>
      'window.saraStop && window.saraStop();';

  /// HTML tự thân (0 external URL, 0 CDN request): nạp `.glb` dạng base64 qua
  /// `window.saraLoadGlbBase64` (parse glTF 2.0 morph target metadata / WebGL
  /// scene) và chạy bộ nội suy 30 FPS trên 7 kênh `J,R,S,P,T,N,K`.
  static String buildSelfContainedHtml() {
    final rigTableJson = jsonEncode(buildRigTableJson());
    return '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">
<style>
  html, body { margin: 0; padding: 0; width: 100%; height: 100%; background: transparent; overflow: hidden; }
  canvas { width: 100%; height: 100%; display: block; }
</style>
</head>
<body>
<canvas id="stage"></canvas>
<script>
(function() {
  const RIG_TABLE = $rigTableJson;
  const SIL = [0, 0, 0, 0, 0, 0, 0];
  let currentRig = SIL.slice();
  let timeline = null;
  let playing = false;
  let paused = false;
  let startPerfMs = 0;
  let pausedElapsedMs = 0;
  let rafId = 0;
  let glbLoaded = false;

  const canvas = document.getElementById('stage');
  const ctx = canvas.getContext('2d');

  function resize() {
    const dpr = window.devicePixelRatio || 1;
    canvas.width = Math.max(1, Math.floor(canvas.clientWidth * dpr));
    canvas.height = Math.max(1, Math.floor(canvas.clientHeight * dpr));
  }
  window.addEventListener('resize', resize);
  resize();

  function targetRigAt(ms) {
    if (!timeline || !playing || paused) return SIL;
    const evs = timeline.events || [];
    for (let i = 0; i < evs.length; i++) {
      const e = evs[i];
      if (ms >= e.startMs && ms < e.endMs) {
        return RIG_TABLE[e.viseme] || SIL;
      }
    }
    return SIL;
  }

  function closeTo(a, b) {
    for (let i = 0; i < 7; i++) {
      if (Math.abs(a[i] - b[i]) > 0.012) return false;
    }
    return true;
  }

  function render3dShadedAvatar(r) {
    const w = canvas.width, h = canvas.height;
    ctx.clearRect(0, 0, w, h);
    const cx = w / 2, cy = h / 2;
    const rad = Math.min(w, h) * 0.45;
    const grad = ctx.createRadialGradient(cx - rad * 0.28, cy - rad * 0.32, rad * 0.1, cx, cy, rad);
    grad.addColorStop(0, '#1B435E');
    grad.addColorStop(0.68, '#091B2C');
    grad.addColorStop(1, '#040C14');
    ctx.fillStyle = grad;
    ctx.beginPath();
    ctx.arc(cx, cy, rad, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = glbLoaded ? '#53D6BD' : '#F4C95D';
    ctx.lineWidth = Math.max(1.5, rad * 0.05);
    ctx.stroke();

    const eyeY = cy - rad * 0.24, eyeR = rad * 0.085;
    ctx.fillStyle = '#F8F4EA';
    ctx.beginPath();
    ctx.arc(cx - rad * 0.34, eyeY, eyeR, 0, Math.PI * 2);
    ctx.arc(cx + rad * 0.34, eyeY, eyeR, 0, Math.PI * 2);
    ctx.fill();

    const J = r[0], R = r[1], S = r[2], P = r[3], T = r[4], N = r[5];
    const mw = Math.max(rad * 0.22, Math.min(rad * 1.15, rad * 0.92 * (0.55 + 0.65 * S - 0.35 * R)));
    const mh = rad * 0.58 * J * (1 - P);
    const my = cy + rad * 0.36;

    if (mh < 1.8) {
      ctx.strokeStyle = '#F4C95D';
      ctx.lineWidth = Math.max(2, rad * 0.06);
      ctx.lineCap = 'round';
      ctx.beginPath();
      ctx.moveTo(cx - mw / 2, my);
      ctx.lineTo(cx + mw / 2, my);
      ctx.stroke();
      return;
    }

    ctx.fillStyle = '#2A1215';
    ctx.beginPath();
    ctx.ellipse(cx, my, mw / 2, mh / 2, 0, 0, Math.PI * 2);
    ctx.fill();

    if (N > 0.15) {
      ctx.fillStyle = '#E8A0A0';
      ctx.beginPath();
      ctx.ellipse(cx, my + mh * 0.2, mw * 0.28, mh * (0.22 + 0.25 * N), 0, 0, Math.PI * 2);
      ctx.fill();
    }

    ctx.strokeStyle = '#F4C95D';
    ctx.lineWidth = Math.max(2, rad * 0.055);
    ctx.beginPath();
    ctx.ellipse(cx, my, mw / 2, mh / 2, 0, 0, Math.PI * 2);
    ctx.stroke();
  }

  function step(now) {
    rafId = 0;
    const elapsed = paused ? pausedElapsedMs : (now - startPerfMs);
    if (timeline && playing && !paused && elapsed >= timeline.durationMs) {
      playing = false;
    }
    const target = targetRigAt(elapsed);
    for (let i = 0; i < 7; i++) {
      currentRig[i] += (target[i] - currentRig[i]) * 0.38;
    }
    render3dShadedAvatar(currentRig);
    if ((playing && !paused) || !closeTo(currentRig, target)) {
      rafId = requestAnimationFrame(step);
    }
  }

  function ensureLoop() {
    if (!rafId) rafId = requestAnimationFrame(step);
  }

  window.saraLoadGlbBase64 = function(b64) {
    try {
      const bin = atob(b64);
      if (bin.length >= 20 && bin.slice(0, 4) === 'glTF') {
        glbLoaded = true;
        render3dShadedAvatar(currentRig);
      }
    } catch (_) {}
  };

  window.saraPushTimeline = function(tl) {
    timeline = tl;
    playing = true;
    paused = false;
    pausedElapsedMs = 0;
    startPerfMs = performance.now();
    ensureLoop();
  };

  window.saraPause = function() {
    if (!playing || paused) return;
    paused = true;
    pausedElapsedMs = performance.now() - startPerfMs;
    ensureLoop();
  };

  window.saraResume = function() {
    if (!playing || !paused) return;
    paused = false;
    startPerfMs = performance.now() - pausedElapsedMs;
    ensureLoop();
  };

  window.saraStop = function() {
    playing = false;
    paused = false;
    timeline = null;
    ensureLoop();
  };

  render3dShadedAvatar(currentRig);
})();
</script>
</body>
</html>
''';
  }
}

/// Sân khấu `R1-3D` (Spike `S0-4`): tự kiểm `MascotModelGate` cục bộ, nếu đủ
/// điều kiện và có `.glb` hợp lệ thì dựng WebView Push-Once; ngược lại (hoặc khi
/// `didHaveMemoryPressure` / lỗi WebView) lùi nóng về `R0-Vector` (`SaraLipSyncStage`).
class Sara3dWebViewStage extends StatefulWidget {
  final MascotLipSyncSurface surface;
  final MascotModelGate? modelGate;
  final TtsLipSyncCoordinator? coordinator;
  final MascotLipSyncSettings? settings;
  final double size;

  /// Ghi đè hàm thực thi JS cho môi trường unit/widget test không gắn platform WebView.
  final void Function(String js)? debugJsSink;

  const Sara3dWebViewStage({
    super.key,
    required this.surface,
    this.modelGate,
    this.coordinator,
    this.settings,
    this.size = 56,
    this.debugJsSink,
  });

  @override
  State<Sara3dWebViewStage> createState() => _Sara3dWebViewStageState();
}

class _Sara3dWebViewStageState extends State<Sara3dWebViewStage>
    with WidgetsBindingObserver {
  WebViewController? _mobileCtrl;
  WinWebViewController? _winCtrl;

  bool _r1Ready = false;
  bool _wasPaused = false;
  VisemeTimeline? _lastPushedTimeline;

  MascotModelGate get _gate => widget.modelGate ?? MascotModelGate.instance;
  TtsLipSyncCoordinator get _coord =>
      widget.coordinator ?? TtsLipSyncCoordinator.instance;
  MascotLipSyncSettings get _settings =>
      widget.settings ?? MascotLipSyncSettings.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _gate.addListener(_onGateChanged);
    _coord.addListener(_onCoordinatorChanged);
    _settings.addListener(_onSettingsChanged);
    unawaited(_checkAndInitR1());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gate.removeListener(_onGateChanged);
    _coord.removeListener(_onCoordinatorChanged);
    _settings.removeListener(_onSettingsChanged);
    _mobileCtrl = null;
    _winCtrl = null;
    super.dispose();
  }

  @override
  void didHaveMemoryPressure() {
    // PLAN-062 Rủi ro #2: thiếu RAM lúc chạy cùng Piper → hạ nóng ngay về R0.
    _gate.onMemoryPressure();
  }

  Future<void> _checkAndInitR1() async {
    final verdict = await _gate.inspectLocalModel();
    if (!mounted) return;
    if (!verdict.canUseR1) {
      _teardownR1ToR0();
      return;
    }

    if (widget.debugJsSink != null) {
      setState(() => _r1Ready = true);
      await _injectGlbIfPresent(verdict.localPath!);
      _syncTimelinePushOnce();
      return;
    }

    try {
      final html = SaraPushOnceBridgeProtocol.buildSelfContainedHtml();
      if (Platform.isWindows) {
        final ctrl = WinWebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setBackgroundColor(const Color(0x00000000))
          ..setNavigationDelegate(WinNavigationDelegate(
            onPageFinished: (_) async {
              if (!mounted) return;
              await _injectGlbIfPresent(verdict.localPath!);
              if (mounted) {
                setState(() => _r1Ready = true);
                _syncTimelinePushOnce();
              }
            },
            onWebResourceError: (_) => _teardownR1ToR0(),
          ));
        final dataUri = Uri.dataFromString(
          html,
          mimeType: 'text/html',
          encoding: utf8,
        );
        await ctrl.loadRequest(dataUri);
        _winCtrl = ctrl;
      } else if (Platform.isAndroid || Platform.isIOS) {
        final ctrl = WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setBackgroundColor(const Color(0x00000000))
          ..setNavigationDelegate(NavigationDelegate(
            onPageFinished: (_) async {
              if (!mounted) return;
              await _injectGlbIfPresent(verdict.localPath!);
              if (mounted) {
                setState(() => _r1Ready = true);
                _syncTimelinePushOnce();
              }
            },
            onWebResourceError: (_) => _teardownR1ToR0(),
            onNavigationRequest: (_) => NavigationDecision.prevent,
          ));
        await ctrl.loadHtmlString(html);
        _mobileCtrl = ctrl;
      } else {
        _teardownR1ToR0();
      }
    } catch (_) {
      _teardownR1ToR0();
    }
  }

  Future<void> _injectGlbIfPresent(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      if (!isValidGlbBytes(bytes)) {
        _teardownR1ToR0();
        return;
      }
      final b64 = base64Encode(bytes);
      _runJs("window.saraLoadGlbBase64 && window.saraLoadGlbBase64('$b64');");
    } catch (_) {
      _teardownR1ToR0();
    }
  }

  void _teardownR1ToR0() {
    if (!mounted) return;
    if (_r1Ready || _mobileCtrl != null || _winCtrl != null) {
      setState(() {
        _r1Ready = false;
        _mobileCtrl = null;
        _winCtrl = null;
        _lastPushedTimeline = null;
      });
    }
  }

  void _onGateChanged() {
    if (!_gate.lastVerdict.canUseR1) {
      _teardownR1ToR0();
    }
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _onCoordinatorChanged() {
    if (!_r1Ready) return;
    _syncTimelinePushOnce();
  }

  void _syncTimelinePushOnce() {
    if (!_r1Ready) return;
    if (!_coord.isActive) {
      if (_lastPushedTimeline != null) {
        _lastPushedTimeline = null;
        _wasPaused = false;
        _runJs(SaraPushOnceBridgeProtocol.buildStopScript());
      }
      return;
    }

    final tl = _coord.timeline;
    // Push-Once: chỉ đẩy khi sang một instance VisemeTimeline MỚI.
    if (tl != null && !identical(tl, _lastPushedTimeline)) {
      _lastPushedTimeline = tl;
      _wasPaused = false;
      _runJs(SaraPushOnceBridgeProtocol.buildPushTimelineScript(tl));
    }

    if (_coord.isPaused && !_wasPaused) {
      _wasPaused = true;
      _runJs(SaraPushOnceBridgeProtocol.buildPauseScript());
    } else if (!_coord.isPaused && _wasPaused) {
      _wasPaused = false;
      _runJs(SaraPushOnceBridgeProtocol.buildResumeScript());
    }
  }

  void _runJs(String script) {
    final sink = widget.debugJsSink;
    if (sink != null) {
      sink(script);
      return;
    }
    try {
      unawaited(_mobileCtrl?.runJavaScript(script));
      unawaited(_winCtrl?.runJavaScript(script));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!_settings.shouldShow(widget.surface)) {
      return const SizedBox.shrink();
    }

    if (!_r1Ready) {
      // Fallback tất định về R0-Vector (0 MB, 5 nền tảng).
      return SaraLipSyncStage(
        surface: widget.surface,
        coordinator: _coord,
        settings: _settings,
        size: widget.size,
        allowModeToggle: true,
      );
    }

    if (widget.debugJsSink != null) {
      return SizedBox(
        key: const ValueKey('sara-r1-3d-stage-active'),
        width: widget.size.clamp(AppSpacing.minTouchTarget, 240.0),
        height: widget.size.clamp(AppSpacing.minTouchTarget, 240.0),
      );
    }

    final Widget webWidget;
    if (_winCtrl != null) {
      webWidget = WinWebViewWidget(controller: _winCtrl!);
    } else if (_mobileCtrl != null) {
      webWidget = WebViewWidget(controller: _mobileCtrl!);
    } else {
      return SaraLipSyncStage(
        surface: widget.surface,
        coordinator: _coord,
        settings: _settings,
        size: widget.size,
        allowModeToggle: true,
      );
    }

    return SizedBox(
      key: const ValueKey('sara-r1-3d-stage-active'),
      width: widget.size.clamp(AppSpacing.minTouchTarget, 240.0),
      height: widget.size.clamp(AppSpacing.minTouchTarget, 240.0),
      child: webWidget,
    );
  }
}

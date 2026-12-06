// lib/features/mascot/lipsync/widgets/sara_lip_sync_stage.dart
//
// LS-P0-5 / PLAN-065 — `SaraLipSyncStage` & `SaraInlineDockedSlot`:
//   * Lái `SaraArticulatoryPainter` + cử chỉ biểu cảm 2.5D kiểu Grok Companion
//     (`SaraExpressivePose`) bằng Ticker 30 FPS (≈33 ms) KHI VÀ CHỈ KHI
//     `coordinator.isActive && !coordinator.isPaused` (hoặc đang ở pha lắng nghe
//     trực tiếp / đang khép dần về `ArticulatoryRig7.sil`).
//   * Khi đã về `sil` và idle → DỪNG Ticker hoàn toàn (`0 Ticker khi idle` —
//     không bao giờ chặn `pumpAndSettle` trong widget test, 0% CPU khi nghỉ).
//   * Tôn trọng cổng cha (`MascotBubbleVisibility`) + 3 công tắc ngữ cảnh +
//     `isFocusMode` qua `MascotLipSyncSettings`.
//   * Tắt hình chỉ ẩn/ngừng vẽ, TUYỆT ĐỐI không gọi `TtsService.stop()`.

import 'package:flutter/scheduler.dart';

import '../../../../core/language/localized_material.dart';
import '../../../../core/theme/app_spacing.dart';
import '../domain/articulatory_rig.dart';
import '../domain/sara_expressive_rig.dart';
import '../domain/viseme_event.dart';
import '../services/mascot_lip_sync_settings.dart';
import '../services/phoneme_viseme.dart';
import '../services/tts_lip_sync_coordinator.dart';
import 'phoneme_scrubber.dart';
import 'sara_articulatory_painter.dart';

/// Sân khấu khẩu hình & cử chỉ Sara (dùng trong Streamer Cam, Chat, Practice, Slot).
class SaraLipSyncStage extends StatefulWidget {
  final MascotLipSyncSurface surface;
  final TtsLipSyncCoordinator? coordinator;
  final MascotLipSyncSettings? settings;
  final SaraArticulatoryMode initialMode;
  final double size;

  /// Cho phép chạm để đổi góc nhìn chính diện ↔ mặt cắt dọc lưỡi–răng.
  final bool allowModeToggle;

  /// Xử lý nhấn giữ (ví dụ mở bảng chọn diện mạo hoặc ẩn nhanh slot).
  final VoidCallback? onLongPress;

  /// Hiện thanh `PhonemeScrubber` (dành cho luyện từ / Sân khấu Cận cảnh).
  final bool showScrubber;

  /// Ghi đè danh sách âm vị tĩnh khi dùng độc lập không qua TTS đang phát.
  final List<PhonemeViseme>? staticPhonemes;

  /// Fallback hiển thị khi công tắc khẩu hình tắt.
  final Widget? fallbackWhenHidden;

  /// Cắt tròn (mặc định) hay bo góc chữ nhật cho khung Streamer Cam.
  final bool circularClip;

  /// Bo góc khi `circularClip == false`.
  final BorderRadius borderRadius;

  /// Vẽ thêm đôi bàn tay 2.5D & hào quang biểu cảm (mặc định tự bật khi `size >= 76`).
  final bool? showCompanionGestures;

  /// Đang ở trạng thái AI suy nghĩ.
  final bool busy;

  /// Đang lắng nghe giọng người dùng qua mic.
  final bool listening;

  /// Biên độ giọng thu từ mic (0.0..1.0) khi `listening == true`.
  final double voiceAmplitude;

  const SaraLipSyncStage({
    super.key,
    required this.surface,
    this.coordinator,
    this.settings,
    this.initialMode = SaraArticulatoryMode.front,
    this.size = AppSpacing.minTouchTarget,
    this.allowModeToggle = false,
    this.onLongPress,
    this.showScrubber = false,
    this.staticPhonemes,
    this.fallbackWhenHidden,
    this.circularClip = true,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.showCompanionGestures,
    this.busy = false,
    this.listening = false,
    this.voiceAmplitude = 0.0,
  });

  @override
  State<SaraLipSyncStage> createState() => SaraLipSyncStageState();
}

class SaraLipSyncStageState extends State<SaraLipSyncStage>
    with SingleTickerProviderStateMixin {
  static const Duration _kFrameStep = Duration(milliseconds: 8); // 60–120 FPS VSync

  late SaraArticulatoryMode _mode = widget.initialMode;
  ArticulatoryRig7 _displayRig = ArticulatoryRig7.sil;
  SaraExpressivePose _displayPose = SaraExpressivePose.rest;
  Ticker? _ticker;
  Duration? _lastTick;
  int? _scrubIndex;

  @visibleForTesting
  bool get debugHasActiveTicker => _ticker?.isActive ?? false;

  TtsLipSyncCoordinator get _coord =>
      widget.coordinator ?? TtsLipSyncCoordinator.instance;
  MascotLipSyncSettings get _settings =>
      widget.settings ?? MascotLipSyncSettings.instance;

  bool get _isLiveSpeaking =>
      _coord.isActive && !_coord.isPaused && _scrubIndex == null;

  @override
  void initState() {
    super.initState();
    _coord.addListener(_onStateChanged);
    _settings.addListener(_onStateChanged);
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant SaraLipSyncStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.coordinator != widget.coordinator) {
      (oldWidget.coordinator ?? TtsLipSyncCoordinator.instance)
          .removeListener(_onStateChanged);
      _coord.addListener(_onStateChanged);
    }
    if (oldWidget.settings != widget.settings) {
      (oldWidget.settings ?? MascotLipSyncSettings.instance)
          .removeListener(_onStateChanged);
      _settings.addListener(_onStateChanged);
    }
    if (oldWidget.initialMode != widget.initialMode &&
        !widget.allowModeToggle) {
      _mode = widget.initialMode;
    }
    _syncTicker();
  }

  @override
  void dispose() {
    _coord.removeListener(_onStateChanged);
    _settings.removeListener(_onStateChanged);
    _disposeTicker();
    super.dispose();
  }

  void _onStateChanged() {
    if (!mounted) return;
    if (_coord.isActive && !_coord.isPaused) {
      _scrubIndex = null;
    }
    _syncTicker();
    setState(() {});
  }

  ArticulatoryRig7 _desiredRig() {
    final list = _effectivePhonemes();
    if (_scrubIndex != null && list.isNotEmpty) {
      final idx = _scrubIndex!.clamp(0, list.length - 1);
      return rigForViseme(list[idx].viseme);
    }
    if (_coord.isActive && !_coord.isPaused) {
      return _coord.targetRig;
    }
    return ArticulatoryRig7.sil;
  }

  List<PhonemeViseme> _effectivePhonemes() {
    final override = widget.staticPhonemes;
    if (override != null && override.isNotEmpty) return override;
    return _coord.phonemes;
  }

  bool _isCloseTo(ArticulatoryRig7 a, ArticulatoryRig7 b) {
    const eps = 0.015;
    return (a.jawOpen - b.jawOpen).abs() < eps &&
        (a.lipRound - b.lipRound).abs() < eps &&
        (a.lipSpread - b.lipSpread).abs() < eps &&
        (a.lipPress - b.lipPress).abs() < eps &&
        (a.lipBite - b.lipBite).abs() < eps &&
        (a.tongueTip - b.tongueTip).abs() < eps &&
        (a.tongueBack - b.tongueBack).abs() < eps;
  }

  void _syncTicker() {
    if (!_settings.shouldShow(widget.surface)) {
      _stopTickerAndReset();
      return;
    }
    final target = _desiredRig();
    final needsAnimation = _isLiveSpeaking ||
        widget.listening ||
        !_isCloseTo(_displayRig, target);

    if (needsAnimation) {
      _ensureTickerRunning();
    } else {
      _stopTickerKeepRig(target);
    }
  }

  void _ensureTickerRunning() {
    _ticker ??= createTicker(_onTick);
    if (!_ticker!.isActive) {
      _lastTick = null;
      _ticker!.start();
    }
  }

  void _stopTickerKeepRig(ArticulatoryRig7 snapped) {
    if (_ticker != null && _ticker!.isActive) {
      _ticker!.stop();
    }
    _displayRig = snapped;
    _displayPose = SaraExpressivePose.rest;
  }

  void _stopTickerAndReset() {
    if (_ticker != null && _ticker!.isActive) {
      _ticker!.stop();
    }
    _displayRig = ArticulatoryRig7.sil;
    _displayPose = SaraExpressivePose.rest;
  }

  void _disposeTicker() {
    _ticker?.dispose();
    _ticker = null;
  }

  void _onTick(Duration elapsed) {
    if (_lastTick != null && elapsed - _lastTick! < _kFrameStep) {
      return;
    }
    final dtSec = _lastTick == null
        ? 0.016
        : (elapsed - _lastTick!).inMicroseconds / 1000000.0;
    _lastTick = elapsed;

    final target = _desiredRig();
    final liveActive = _isLiveSpeaking || widget.listening;

    if (!liveActive && _isCloseTo(_displayRig, target)) {
      _displayRig = target;
      _displayPose = SaraExpressivePose.rest;
      _ticker?.stop();
      if (mounted) setState(() {});
      return;
    }

    _displayRig = smoothArticulatoryRigDt(_displayRig, target, dtSec);

    final mood = _isLiveSpeaking
        ? SaraCompanionMood.speaking
        : (widget.listening
            ? SaraCompanionMood.listening
            : SaraCompanionMood.idle);

    _displayPose = SaraExpressivePose.sample(
      mood: mood,
      rig: _displayRig,
      elapsedMs: elapsed.inMilliseconds,
      voiceAmplitude: widget.voiceAmplitude,
    );

    if (mounted) setState(() {});
  }

  void _toggleMode() {
    setState(() {
      _mode = _mode == SaraArticulatoryMode.front
          ? SaraArticulatoryMode.sagittal
          : SaraArticulatoryMode.front;
    });
  }

  /// Cho phép nút điều khiển ngoài (như HUD Streamer Cam) lật góc nhìn X-Ray.
  void toggleArticulatoryMode() => _toggleMode();

  SaraArticulatoryMode get currentMode => _mode;

  @override
  Widget build(BuildContext context) {
    if (!_settings.shouldShow(widget.surface)) {
      return widget.fallbackWhenHidden ?? const SizedBox.shrink();
    }

    final showGestures = widget.showCompanionGestures ?? (widget.size >= 76.0);

    final view = SaraArticulatoryView(
      rig: _displayRig,
      mode: _mode,
      size: widget.size,
      busy: widget.busy,
      circularClip: widget.circularClip,
      borderRadius: widget.borderRadius,
      pose: _displayPose,
      showCompanionGestures: showGestures,
    );

    final hasTouchHandler =
        widget.allowModeToggle || widget.onLongPress != null;
    final interactiveView = hasTouchHandler
        ? Tooltip(
            message: context.uiText(
              _mode == SaraArticulatoryMode.front
                  ? 'Xem mặt cắt lưỡi – răng'
                  : 'Xem chính diện',
            ),
            triggerMode:
                widget.onLongPress != null ? TooltipTriggerMode.manual : null,
            child: InkWell(
              onTap: widget.allowModeToggle ? _toggleMode : null,
              onLongPress: widget.onLongPress,
              borderRadius: widget.circularClip
                  ? BorderRadius.circular(widget.size / 2)
                  : widget.borderRadius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
                child: Center(child: view),
              ),
            ),
          )
        : view;

    final phonemes = _effectivePhonemes();
    if (!widget.showScrubber || phonemes.isEmpty) {
      return interactiveView;
    }

    final activeIdx = _scrubIndex ?? _activePhonemeIndex(phonemes);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        interactiveView,
        const SizedBox(height: AppSpacing.xs),
        PhonemeScrubber(
          phonemes: phonemes,
          index: activeIdx,
          onChanged: (next) {
            setState(() {
              _scrubIndex = next;
              _displayRig = rigForViseme(phonemes[next].viseme);
              _displayPose = SaraExpressivePose.rest;
            });
            _syncTicker();
          },
        ),
      ],
    );
  }

  int _activePhonemeIndex(List<PhonemeViseme> phonemes) {
    if (phonemes.isEmpty) return 0;
    final ev = _coord.currentEvent;
    if (ev.viseme == VisemeId.sil) return 0;
    final idx = phonemes.indexWhere((p) => p.viseme == ev.viseme);
    return idx >= 0 ? idx : 0;
  }
}

/// Slot neo nội tuyến 44×44 dp trên thanh TTS (PDF / Web / Tipiṭaka):
///   * Chỉ chiếm chỗ khi `MascotLipSyncSettings.shouldShow(reading)` == true.
///   * Chạm để đổi góc nhìn chính diện ↔ mặt cắt dọc; nhấn giữ để ẩn nhanh
///     khẩu hình khi đọc (chỉ tắt visual `reading`, KHÔNG dừng TTS).
class SaraInlineDockedSlot extends StatelessWidget {
  final TtsLipSyncCoordinator? coordinator;
  final MascotLipSyncSettings? settings;

  const SaraInlineDockedSlot({
    super.key,
    this.coordinator,
    this.settings,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedSettings = settings ?? MascotLipSyncSettings.instance;
    return ListenableBuilder(
      listenable: resolvedSettings,
      builder: (context, _) {
        if (!resolvedSettings.shouldShow(MascotLipSyncSurface.reading)) {
          return const SizedBox.shrink();
        }
        return SizedBox(
          width: AppSpacing.minTouchTarget,
          height: AppSpacing.minTouchTarget,
          child: SaraLipSyncStage(
            surface: MascotLipSyncSurface.reading,
            coordinator: coordinator,
            settings: resolvedSettings,
            size: 38,
            allowModeToggle: true,
            onLongPress: () => resolvedSettings.setReadingEnabled(false),
          ),
        );
      },
    );
  }
}

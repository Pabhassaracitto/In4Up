// lib/features/mascot/widgets/mascot_bubble.dart
//
// MASCOT-004 / PLAN-065 — Bong bóng nổi & Khung Streamer Cam của linh vật Sara
// trong MainShell (tối ưu cho cả cảm ứng di động & chuột trên Windows/Desktop):
//   * 4 chế độ kích thước thích ứng (`MascotCamMode`):
//       1) `orb` (40–62 dp): bong bóng tròn gọn; trên màn rộng Windows luôn giữ
//          nút `⤢` phóng lớn ngay góc phải, rê chuột vào tự thức dậy, chuột phải
//          (`onSecondaryTap`) hoặc nhấn giữ bung thẳng lên khung Streamer Cam!
//          Khi bật `autoExpandWhenSpeaking`, hễ Sara cất tiếng nói là tự nở
//          mượt lên khung Streamer Cam để người dùng thấy rõ khẩu hình 3D &
//          cử chỉ đồng hành kiểu Grok, rồi tự thu gọn lại sau khi nói xong!
//       2) `streamerM` / `streamerL` / `streamerXL` (lên tới 288 dp trên màn
//          rộng Windows): cửa sổ bình luận viên kính ngọc Sara góc màn hình —
//          thấy trọn đầu, mắt chớp, miệng 7 kênh, đôi tay 2.5D, phụ đề từ/âm
//          đang nói, nút X-Ray lưỡi–răng, nhìn xuyên (Ghost Peek) & thu gọn.
//   * `MascotStreamerDock`: hỗ trợ kéo thả tự do trên màn hình và tự hút nam
//     châm về 1 trong 4 góc (`topLeft`, `topRight`, `bottomLeft`, `bottomRight`)
//     để không bao giờ che khuất vùng nội dung người dùng đang học.
//
// File UI: chỉ import `localized_material.dart` (shim Text — rule #5).

import 'dart:async';

import 'package:in4up_ai/in4up_ai.dart';

import '../../../core/language/localized_material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_glass.dart';
import '../../../widgets/floating_bubble_dismiss_zone.dart';
import '../lipsync/domain/articulatory_rig.dart';
import '../lipsync/domain/viseme_event.dart';
import '../lipsync/services/tts_lip_sync_coordinator.dart';
import '../lipsync/widgets/sara_articulatory_painter.dart';
import '../mascot_stage_preference.dart';
import 'mascot_avatar.dart';
import 'sara_live_stage_sheet.dart';

/// Dock nổi hỗ trợ kéo thả 4 góc nam châm quanh `MascotBubble` trong `MainShell`.
class MascotStreamerDock extends StatefulWidget {
  final double bottom;
  final double top;
  final double dismissBottomInset;
  final VoidCallback? onDismissByDrag;
  final Widget? headerChip;
  final Widget child;

  const MascotStreamerDock({
    super.key,
    this.bottom = 12.0,
    this.top = 58.0,
    this.dismissBottomInset = 0.0,
    this.onDismissByDrag,
    this.headerChip,
    required this.child,
  });

  @override
  State<MascotStreamerDock> createState() => _MascotStreamerDockState();
}

class _MascotStreamerDockState extends State<MascotStreamerDock> {
  Offset _dragDelta = Offset.zero;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: MascotStagePreference.instance,
      builder: (context, _) {
        final corner = MascotStagePreference.instance.corner;
        final screenSize = MediaQuery.sizeOf(context);
        const marginX = 14.0;

        final baseLeft = corner.isLeft ? marginX : null;
        final baseRight = corner.isLeft ? null : marginX;
        final baseTop = corner.isTop ? widget.top : null;
        final baseBottom = corner.isTop ? null : widget.bottom;

        final column = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment:
              corner.isLeft ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            if (!corner.isTop && widget.headerChip != null) widget.headerChip!,
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: (_) {
                setState(() {
                  _dragging = true;
                  _dragDelta = Offset.zero;
                });
                if (widget.onDismissByDrag != null) {
                  FloatingBubbleDismissController.instance.startDrag();
                }
              },
              onPanUpdate: (details) {
                setState(() {
                  _dragDelta += details.delta;
                });
                if (widget.onDismissByDrag != null) {
                  FloatingBubbleDismissController.instance.updateDrag(
                    globalPoint: details.globalPosition,
                    screenSize: screenSize,
                    bottomInset: widget.dismissBottomInset,
                  );
                }
              },
              onPanEnd: (details) {
                if (widget.onDismissByDrag != null &&
                    FloatingBubbleDismissController.instance.endDrag()) {
                  setState(() {
                    _dragging = false;
                    _dragDelta = Offset.zero;
                  });
                  widget.onDismissByDrag!();
                  return;
                }
                final box = context.findRenderObject();
                if (box is RenderBox && box.hasSize && screenSize.width > 0) {
                  final w = box.size.width;
                  final h = box.size.height;
                  final startX = corner.isLeft
                      ? marginX + w * 0.5
                      : screenSize.width - marginX - w * 0.5;
                  final startY = corner.isTop
                      ? widget.top + h * 0.5
                      : screenSize.height - widget.bottom - h * 0.5;
                  final endX = startX +
                      _dragDelta.dx +
                      details.velocity.pixelsPerSecond.dx * 0.08;
                  final endY = startY +
                      _dragDelta.dy +
                      details.velocity.pixelsPerSecond.dy * 0.08;

                  final nextLeft = endX < screenSize.width * 0.5;
                  final nextTop = endY < screenSize.height * 0.44;
                  final nextCorner = nextTop
                      ? (nextLeft
                          ? MascotCamCorner.topLeft
                          : MascotCamCorner.topRight)
                      : (nextLeft
                          ? MascotCamCorner.bottomLeft
                          : MascotCamCorner.bottomRight);
                  unawaited(
                    MascotStagePreference.instance.setCorner(nextCorner),
                  );
                }
                setState(() {
                  _dragging = false;
                  _dragDelta = Offset.zero;
                });
              },
              onPanCancel: () {
                if (widget.onDismissByDrag != null) {
                  FloatingBubbleDismissController.instance.cancelDrag();
                }
                setState(() {
                  _dragging = false;
                  _dragDelta = Offset.zero;
                });
              },
              child: Transform.translate(
                offset: _dragging ? _dragDelta : Offset.zero,
                child: widget.child,
              ),
            ),
            if (corner.isTop && widget.headerChip != null) widget.headerChip!,
          ],
        );

        return Positioned(
          left: baseLeft,
          right: baseRight,
          top: baseTop,
          bottom: baseBottom,
          child: column,
        );
      },
    );
  }
}

class MascotBubble extends StatefulWidget {
  final VoidCallback onTap;
  final TtsLipSyncCoordinator? coordinator;

  /// Chỉ hiển thị nút chuyển sang Mặt cắt giải phẫu (X-Ray lưỡi – răng) khi
  /// đang ở chế độ Luyện phát âm / Luyện nói; ở các màn đọc sách bình thường
  /// ẩn nút này để thanh icon cực kỳ tinh gọn, không gây rối mắt.
  final bool showSagittalToggle;

  const MascotBubble({
    super.key,
    required this.onTap,
    this.coordinator,
    this.showSagittalToggle = true,
  });

  @override
  State<MascotBubble> createState() => _MascotBubbleState();
}

class _MascotBubbleState extends State<MascotBubble> {
  static const Duration _autohideAfter = Duration(seconds: 12);
  static const Duration _collapseAfterSpeech = Duration(milliseconds: 1400);
  static const Duration _hudFadeAfter = Duration(milliseconds: 3400);

  Timer? _autohideTimer;
  Timer? _speechCollapseTimer;
  Timer? _hudFadeTimer;
  bool _shrunk = false;
  bool _hovered = false;
  bool _hudAwake = true;
  bool _justWokeHud = false;
  bool _autoBloomed = false;
  bool _wasSpeaking = false;
  SaraArticulatoryMode _camArticulatoryMode = SaraArticulatoryMode.front;

  TtsLipSyncCoordinator get _coord =>
      widget.coordinator ?? TtsLipSyncCoordinator.instance;

  bool get _isSpeaking => _coord.isActive && !_coord.isPaused;

  @override
  void initState() {
    super.initState();
    _wasSpeaking = _isSpeaking;
    if (_wasSpeaking &&
        MascotStagePreference.instance.mode == MascotCamMode.orb &&
        MascotStagePreference.instance.autoExpandWhenSpeaking) {
      _autoBloomed = true;
    }
    _coord.addListener(_onSpeechChanged);
    MascotStagePreference.instance.addListener(_onStagePrefChanged);
    _scheduleAutohide();
    _scheduleHudFade();
  }

  @override
  void didUpdateWidget(covariant MascotBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.coordinator != widget.coordinator) {
      (oldWidget.coordinator ?? TtsLipSyncCoordinator.instance)
          .removeListener(_onSpeechChanged);
      _coord.addListener(_onSpeechChanged);
    }
    if (!widget.showSagittalToggle &&
        _camArticulatoryMode == SaraArticulatoryMode.sagittal) {
      _camArticulatoryMode = SaraArticulatoryMode.front;
    }
  }

  @override
  void dispose() {
    _coord.removeListener(_onSpeechChanged);
    MascotStagePreference.instance.removeListener(_onStagePrefChanged);
    _autohideTimer?.cancel();
    _speechCollapseTimer?.cancel();
    _hudFadeTimer?.cancel();
    super.dispose();
  }

  void _onStagePrefChanged() {
    if (!mounted) return;
    if (MascotStagePreference.instance.mode != MascotCamMode.orb) {
      _autoBloomed = false;
      _speechCollapseTimer?.cancel();
    }
    _wakeHud();
    setState(() {});
  }

  void _onSpeechChanged() {
    if (!mounted) return;
    final speakingNow = _isSpeaking;
    final stagePref = MascotStagePreference.instance;

    if (speakingNow) {
      _speechCollapseTimer?.cancel();
      _shrunk = false;
      if (stagePref.mode == MascotCamMode.orb &&
          stagePref.autoExpandWhenSpeaking) {
        _autoBloomed = true;
      }
    } else if (_wasSpeaking && _autoBloomed) {
      _speechCollapseTimer?.cancel();
      _speechCollapseTimer = Timer(_collapseAfterSpeech, () {
        if (!mounted || _isSpeaking) return;
        setState(() => _autoBloomed = false);
        _scheduleAutohide();
      });
    }

    _wasSpeaking = speakingNow;
    setState(() {});
  }

  void _scheduleAutohide() {
    _autohideTimer?.cancel();
    _autohideTimer = Timer(_autohideAfter, () {
      if (!mounted ||
          AiServiceFacade().isChatLoading ||
          _isSpeaking ||
          _hovered) {
        return;
      }
      if (MascotStagePreference.instance.mode != MascotCamMode.orb) return;
      setState(() => _shrunk = true);
    });
  }

  void _scheduleHudFade() {
    _hudFadeTimer?.cancel();
    _hudFadeTimer = Timer(_hudFadeAfter, () {
      if (!mounted || _hovered) return;
      if (MascotStagePreference.instance.mode == MascotCamMode.orb &&
          !_autoBloomed) {
        return;
      }
      setState(() => _hudAwake = false);
    });
  }

  void _wakeHud({bool fromPointerDown = false}) {
    if (fromPointerDown) {
      _justWokeHud = !_hudAwake &&
          (MascotStagePreference.instance.mode != MascotCamMode.orb ||
              _autoBloomed);
    }
    if (!_hudAwake || _shrunk) {
      setState(() {
        _hudAwake = true;
        _shrunk = false;
      });
    }
    _scheduleHudFade();
    _scheduleAutohide();
  }

  void _onHoverChanged(bool hovered) {
    if (_hovered == hovered) return;
    setState(() {
      _hovered = hovered;
      if (hovered) {
        _shrunk = false;
        _hudAwake = true;
      }
    });
    if (!hovered) {
      _scheduleAutohide();
      _scheduleHudFade();
    }
  }

  void _handleTap() {
    if (_justWokeHud) {
      _justWokeHud = false;
      return;
    }
    setState(() {
      _shrunk = false;
      _hudAwake = true;
    });
    _scheduleAutohide();
    _scheduleHudFade();
    widget.onTap();
  }

  void _expandFromOrb({MascotCamMode? preferredMode}) {
    _speechCollapseTimer?.cancel();
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final target = preferredMode ??
        (viewportWidth >= 960
            ? MascotCamMode.streamerL
            : MascotCamMode.streamerM);
    setState(() {
      _shrunk = false;
      _hudAwake = true;
      _autoBloomed = false;
    });
    _scheduleHudFade();
    unawaited(MascotStagePreference.instance.setMode(target));
  }

  void _collapseToOrb() {
    _speechCollapseTimer?.cancel();
    _hudFadeTimer?.cancel();
    setState(() {
      _autoBloomed = false;
      _camArticulatoryMode = SaraArticulatoryMode.front;
    });
    unawaited(MascotStagePreference.instance.setMode(MascotCamMode.orb));
    _scheduleAutohide();
  }

  @override
  Widget build(BuildContext context) {
    // Lắng nghe facade qua SINGLETON; dùng Listener bao ngoài để hễ người dùng
    // chạm hoặc kéo nhân vật là hàng icon chức năng tự hiện sáng trở lại ngay.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _wakeHud(fromPointerDown: true),
      onPointerMove: (_) => _wakeHud(),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _onHoverChanged(true),
        onExit: (_) => _onHoverChanged(false),
        child: AnimatedBuilder(
          animation: AiServiceFacade(),
          builder: (context, _) => _buildAdaptiveMascot(context),
        ),
      ),
    );
  }

  Widget _buildAdaptiveMascot(BuildContext context) {
    final busy = AiServiceFacade().isChatLoading;
    if ((busy || _isSpeaking || _hovered) && _shrunk) _shrunk = false;

    final viewportWidth = MediaQuery.sizeOf(context).width;
    final stagePref = MascotStagePreference.instance;
    final autoBloomTarget = viewportWidth >= 960
        ? MascotCamMode.streamerL
        : MascotCamMode.streamerM;
    final effectiveMode = (stagePref.mode == MascotCamMode.orb && _autoBloomed)
        ? autoBloomTarget
        : stagePref.mode;

    if (effectiveMode == MascotCamMode.orb) {
      return _buildCompactOrb(
        context,
        busy: busy,
        viewportWidth: viewportWidth,
      );
    }
    return _buildStreamerCam(
      context,
      mode: effectiveMode,
      busy: busy,
      viewportWidth: viewportWidth,
    );
  }

  Widget _buildCompactOrb(
    BuildContext context, {
    required bool busy,
    required double viewportWidth,
  }) {
    final isWideDesktop = viewportWidth >= 960;
    final awakeSize = isWideDesktop ? 64.0 : 56.0;
    final size = (_shrunk && !isWideDesktop) ? 42.0 : awakeSize;
    final showExpandBadge = !_shrunk || isWideDesktop || _hovered;

    return Semantics(
      button: true,
      label: context.uiText('Hỏi Sara'),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            onTap: _handleTap,
            onLongPress: () => _expandFromOrb(
              preferredMode: MascotCamMode.streamerM,
            ),
            onSecondaryTap: () => _expandFromOrb(),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              width: size,
              height: size,
              child: MascotAvatar(
                size: size,
                busy: busy,
                speaking: false,
                dimmed: _shrunk && !isWideDesktop,
                showBorder: false,
                circularClip: false,
                coordinator: _coord,
              ),
            ),
          ),
          // Nút phóng nhanh không viền che mặt nhân vật.
          if (showExpandBadge)
            Positioned(
              top: -4,
              right: -4,
              child: Tooltip(
                message: context.uiText('Phóng khung Streamer Sara'),
                child: GestureDetector(
                  key: const Key('mascot-orb-expand-btn'),
                  onTap: () => _expandFromOrb(
                    preferredMode: MascotCamMode.streamerM,
                  ),
                  child: Container(
                    width: isWideDesktop ? 22 : 20,
                    height: isWideDesktop ? 22 : 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.glassCard.withValues(alpha: 0.86),
                      border: Border.all(
                        color: AppColors.jade.withValues(alpha: 0.72),
                        width: 1.0,
                      ),
                    ),
                    child: Icon(
                      Icons.open_in_full_rounded,
                      size: isWideDesktop ? 12 : 11,
                      color: AppColors.jade,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStreamerCam(
    BuildContext context, {
    required MascotCamMode mode,
    required bool busy,
    required double viewportWidth,
  }) {
    final stagePref = MascotStagePreference.instance;
    final frameW = mode.frameWidthForViewport(viewportWidth);
    final avatarSize = mode.avatarSizeForViewport(viewportWidth);
    final ghost = stagePref.ghostPeek;
    final activeWord = _coord.currentWord.trim();
    final activeViseme = _coord.currentEvent.viseme.jsonValue.toUpperCase();
    final showHud = _hudAwake || _hovered;
    final canToggleSagittal = widget.showSagittalToggle ||
        _camArticulatoryMode == SaraArticulatoryMode.sagittal;

    // Nhân vật nổi trực tiếp KHÔNG KHUNG HỘP bao quanh; hàng icon điều khiển
    // thuần biểu tượng bên dưới tự mờ dần đi sau 3.4s không chạm để không chiếm
    // chỗ, chạm hoặc kéo nhân vật là hiện lại ngay.
    return Semantics(
      button: true,
      label: context.uiText('Hỏi Sara'),
      child: AnimatedContainer(
        key: Key('mascot-streamer-cam-${mode.id}'),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        width: frameW,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Nhân vật 2.5D nổi tự do không khung ────────────────────────
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: ghost ? 0.36 : 1.0,
              child: GestureDetector(
                onTap: _handleTap,
                onLongPress: () => showSaraLiveStageSheet(context),
                onSecondaryTap: () => unawaited(stagePref.cycleMode()),
                child: _camArticulatoryMode == SaraArticulatoryMode.sagittal
                    ? SaraArticulatoryView(
                        rig: _isSpeaking
                            ? _coord.targetRig
                            : ArticulatoryRig7.sil,
                        mode: SaraArticulatoryMode.sagittal,
                        size: avatarSize,
                        busy: busy,
                        showBorder: false,
                        circularClip: false,
                        borderRadius: BorderRadius.circular(16),
                      )
                    : MascotAvatar(
                        size: avatarSize,
                        busy: busy,
                        speaking: false,
                        showBorder: false,
                        circularClip: false,
                        showCompanionGestures: true,
                        coordinator: _coord,
                      ),
              ),
            ),
            const SizedBox(height: 3),

            // ── Hàng nút thuần Icon tự mờ dần khi không chạm ──────────────
            IgnorePointer(
              ignoring: !showHud && !_isSpeaking,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 320),
                opacity: (showHud || _isSpeaking) ? 1.0 : 0.0,
                child: AppleGlassSurface(
                  layer: AppGlassLayer.bubble,
                  solidColor: AppColors.glassCard.withValues(alpha: 0.80),
                  accentTint: AppColors.jade,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: (_isSpeaking || busy)
                        ? AppColors.jade.withValues(alpha: 0.65)
                        : AppColors.borderJade.withValues(alpha: 0.38),
                    width: 1.0,
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isSpeaking) ...[
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.jade,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Text(
                            'LIVE',
                            style: TextStyle(
                              color: AppColors.jade,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 2),
                        ],
                        if (canToggleSagittal)
                          _StreamerHudIcon(
                            buttonKey: const Key('mascot-cam-xray-btn'),
                            tooltip: context.uiText('Mặt cắt lưỡi – răng'),
                            icon: _camArticulatoryMode ==
                                    SaraArticulatoryMode.sagittal
                                ? Icons.face_rounded
                                : Icons.visibility_outlined,
                            active: _camArticulatoryMode ==
                                SaraArticulatoryMode.sagittal,
                            onTap: () {
                              _wakeHud();
                              setState(() {
                                _camArticulatoryMode = _camArticulatoryMode ==
                                        SaraArticulatoryMode.front
                                    ? SaraArticulatoryMode.sagittal
                                    : SaraArticulatoryMode.front;
                              });
                            },
                          ),
                        _StreamerHudIcon(
                          buttonKey: const Key('mascot-cam-ghost-btn'),
                          tooltip: context.uiText('Nhìn xuyên nền'),
                          icon: ghost
                              ? Icons.opacity_rounded
                              : Icons.water_drop_outlined,
                          active: ghost,
                          onTap: () {
                            _wakeHud();
                            unawaited(stagePref.setGhostPeek(!ghost));
                          },
                        ),
                        _StreamerHudIcon(
                          buttonKey: const Key('mascot-cam-size-btn'),
                          tooltip: mode == MascotCamMode.streamerXL
                              ? context.uiText('Sân khấu Sara cận cảnh')
                              : context.uiText('Phóng lớn hơn'),
                          icon: mode == MascotCamMode.streamerXL
                              ? Icons.fullscreen_rounded
                              : Icons.zoom_in_map_rounded,
                          onTap: () {
                            _wakeHud();
                            _autoBloomed = false;
                            if (mode == MascotCamMode.streamerM) {
                              unawaited(
                                  stagePref.setMode(MascotCamMode.streamerL));
                            } else if (mode == MascotCamMode.streamerL) {
                              unawaited(
                                  stagePref.setMode(MascotCamMode.streamerXL));
                            } else {
                              showSaraLiveStageSheet(context);
                            }
                          },
                        ),
                        _StreamerHudIcon(
                          buttonKey: const Key('mascot-cam-collapse-btn'),
                          tooltip: context.uiText('Thu gọn về bong bóng'),
                          icon: Icons.close_fullscreen_rounded,
                          onTap: _collapseToOrb,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // ── Nhãn âm vị đang đọc gọn nhẹ bên dưới ───────────────────────
            if (_isSpeaking) ...[
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.glassSheet.withValues(alpha: 0.86),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  activeWord.isNotEmpty
                      ? '$activeWord · [$activeViseme]'
                      : '[$activeViseme]',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StreamerHudIcon extends StatelessWidget {
  final Key? buttonKey;
  final String tooltip;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _StreamerHudIcon({
    this.buttonKey,
    required this.tooltip,
    required this.icon,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        key: buttonKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(3.5),
          child: Icon(
            icon,
            size: 13.5,
            color: active ? AppColors.jade : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

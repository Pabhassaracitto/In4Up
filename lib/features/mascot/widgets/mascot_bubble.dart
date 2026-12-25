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
import 'dart:math' as math;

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
  /// Chuẩn vùng chạm tối thiểu Material / WCAG (≥ 48×48 logical px).
  static const double kMinHitTarget = 48.0;

  /// Khoảng nghỉ trước khi thanh điều khiển dịu nền nhẹ (KHÔNG ẩn mất công cụ).
  static const Duration kHudCalmAfter = Duration(seconds: 8);

  /// Độ mờ dịu nền khi nghỉ — vẫn nhìn thấy, chạm 1 nhịp, Tab & screen reader đầy đủ.
  static const double kHudCalmOpacity = 0.42;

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

  Timer? _autohideTimer;
  Timer? _speechCollapseTimer;
  Timer? _hudFadeTimer;
  bool _shrunk = false;
  bool _hovered = false;
  bool _hasKeyboardFocus = false;
  bool _hudAwake = true;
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
      _hudAwake = true;
      if (stagePref.mode == MascotCamMode.orb &&
          stagePref.autoExpandWhenSpeaking) {
        _autoBloomed = true;
      }
    } else if (_wasSpeaking && _autoBloomed) {
      _speechCollapseTimer?.cancel();
      _speechCollapseTimer = Timer(_collapseAfterSpeech, () {
        if (!mounted || _isSpeaking || _hasKeyboardFocus) return;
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
          _hovered ||
          _hasKeyboardFocus) {
        return;
      }
      if (MascotStagePreference.instance.mode != MascotCamMode.orb) return;
      setState(() => _shrunk = true);
    });
  }

  void _scheduleHudFade() {
    _hudFadeTimer?.cancel();
    _hudFadeTimer = Timer(MascotBubble.kHudCalmAfter, () {
      if (!mounted || _hovered || _hasKeyboardFocus || _isSpeaking) return;
      if (MascotStagePreference.instance.mode == MascotCamMode.orb &&
          !_autoBloomed) {
        return;
      }
      setState(() => _hudAwake = false);
    });
  }

  void _wakeHud() {
    if (!_hudAwake || _shrunk) {
      setState(() {
        _hudAwake = true;
        _shrunk = false;
      });
    }
    _scheduleHudFade();
    _scheduleAutohide();
  }

  void _onSubtreeFocusChanged(bool hasFocus) {
    if (_hasKeyboardFocus == hasFocus) return;
    setState(() {
      _hasKeyboardFocus = hasFocus;
      if (hasFocus) {
        _shrunk = false;
        _hudAwake = true;
      }
    });
    if (hasFocus) {
      _hudFadeTimer?.cancel();
      _autohideTimer?.cancel();
    } else {
      _scheduleHudFade();
      _scheduleAutohide();
    }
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
    if (!hovered && !_hasKeyboardFocus) {
      _scheduleAutohide();
      _scheduleHudFade();
    }
  }

  void _handleTap() {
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
    // Focus bao ngoài (skipTraversal) giữ thanh công cụ sáng 100% suốt thời gian
    // người dùng điều hướng bằng bàn phím (Tab / Shift+Tab / Enter / Space).
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: _onSubtreeFocusChanged,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _wakeHud(),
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
      ),
    );
  }

  Widget _buildAdaptiveMascot(BuildContext context) {
    final busy = AiServiceFacade().isChatLoading;
    final accessibleNav = MediaQuery.accessibleNavigationOf(context) ||
        MediaQuery.disableAnimationsOf(context);
    if ((busy || _isSpeaking || _hovered || _hasKeyboardFocus || accessibleNav) &&
        _shrunk) {
      _shrunk = false;
    }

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
        accessibleNav: accessibleNav,
      );
    }
    return _buildStreamerCam(
      context,
      mode: effectiveMode,
      busy: busy,
      viewportWidth: viewportWidth,
      accessibleNav: accessibleNav,
    );
  }

  Widget _buildCompactOrb(
    BuildContext context, {
    required bool busy,
    required double viewportWidth,
    required bool accessibleNav,
  }) {
    final isWideDesktop = viewportWidth >= 960;
    final awakeSize = isWideDesktop ? 64.0 : 56.0;
    final size = (_shrunk && !isWideDesktop && !accessibleNav)
        ? MascotBubble.kMinHitTarget
        : awakeSize;
    final showExpandBadge = !_shrunk ||
        isWideDesktop ||
        _hovered ||
        _hasKeyboardFocus ||
        accessibleNav;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _AccessibleMascotTarget(
          targetKey: const Key('mascot-orb-avatar-btn'),
          label: context.uiText('Hỏi Sara'),
          width: size,
          height: size,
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
              dimmed: _shrunk && !isWideDesktop && !accessibleNav,
              showBorder: false,
              circularClip: false,
              coordinator: _coord,
            ),
          ),
        ),
        if (showExpandBadge)
          _StreamerHudIcon(
            buttonKey: const Key('mascot-orb-expand-btn'),
            tooltip: context.uiText('Phóng khung Streamer Sara'),
            icon: Icons.open_in_full_rounded,
            active: true,
            compactVisualBadge: true,
            onTap: () => _expandFromOrb(
              preferredMode: MascotCamMode.streamerM,
            ),
          ),
      ],
    );
  }

  Widget _buildStreamerCam(
    BuildContext context, {
    required MascotCamMode mode,
    required bool busy,
    required double viewportWidth,
    required bool accessibleNav,
  }) {
    final stagePref = MascotStagePreference.instance;
    final maxPanelW = math.max(
      MascotBubble.kMinHitTarget,
      viewportWidth - 28.0,
    );
    final rawAvatarSize = mode.avatarSizeForViewport(viewportWidth);
    final avatarSize = rawAvatarSize
        .clamp(MascotBubble.kMinHitTarget, maxPanelW)
        .toDouble();
    final ghost = stagePref.ghostPeek;
    final activeWord = _coord.currentWord.trim();
    final activeViseme = _coord.currentEvent.viseme.jsonValue.toUpperCase();
    final keepHudFull = _hudAwake ||
        _hovered ||
        _hasKeyboardFocus ||
        _isSpeaking ||
        busy ||
        accessibleNav;
    final canToggleSagittal = widget.showSagittalToggle ||
        _camArticulatoryMode == SaraArticulatoryMode.sagittal;

    // Nhân vật nổi trực tiếp không khung hộp; hàng điều khiển giữ nguyên vùng
    // chạm ≥ 48×48 logical px (tự xuống dòng qua Wrap trên màn siêu hẹp thay vì
    // thu nhỏ bằng FittedBox), hỗ trợ Tab/Enter/Space & screen reader, và chỉ
    // dịu nhẹ độ mờ khi nghỉ chứ không bao giờ biến mất hay khóa cảm ứng.
    return ConstrainedBox(
      key: Key('mascot-streamer-cam-${mode.id}'),
      constraints: BoxConstraints(maxWidth: maxPanelW),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // ── Nhân vật 2.5D nổi tự do không khung ────────────────────────
          AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: ghost ? 0.36 : 1.0,
            child: _AccessibleMascotTarget(
              targetKey: const Key('mascot-cam-avatar-btn'),
              label: context.uiText('Hỏi Sara'),
              width: avatarSize,
              height: avatarSize,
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

          // ── Hàng nút chuẩn 48×48 logical px (Wrap tự thích ứng màn hẹp) ──
          AnimatedOpacity(
            key: const Key('mascot-cam-hud-opacity'),
            duration: const Duration(milliseconds: 280),
            opacity: keepHudFull ? 1.0 : MascotBubble.kHudCalmOpacity,
            child: AppleGlassSurface(
              layer: AppGlassLayer.bubble,
              solidColor: AppColors.glassCard.withValues(alpha: 0.80),
              accentTint: AppColors.jade,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: (_isSpeaking || busy || _hasKeyboardFocus)
                    ? AppColors.jade.withValues(alpha: 0.70)
                    : AppColors.borderJade.withValues(alpha: 0.38),
                width: 1.0,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (canToggleSagittal)
                    _StreamerHudIcon(
                      buttonKey: const Key('mascot-cam-xray-btn'),
                      tooltip: context.uiText('Mặt cắt lưỡi – răng'),
                      icon: _camArticulatoryMode ==
                              SaraArticulatoryMode.sagittal
                          ? Icons.face_rounded
                          : Icons.visibility_outlined,
                      togglable: true,
                      active:
                          _camArticulatoryMode == SaraArticulatoryMode.sagittal,
                      onTap: () {
                        _wakeHud();
                        setState(() {
                          _camArticulatoryMode =
                              _camArticulatoryMode == SaraArticulatoryMode.front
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
                    togglable: true,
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
                        unawaited(stagePref.setMode(MascotCamMode.streamerL));
                      } else if (mode == MascotCamMode.streamerL) {
                        unawaited(stagePref.setMode(MascotCamMode.streamerXL));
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

          // ── Nhãn LIVE & âm vị đang đọc (co giãn an toàn tới 200% cỡ chữ) ──
          // SARA-CHAT-AUDIT-001: luôn chừa chỗ cho nhãn. Dock neo mép đáy, nên
          // chèn/bỏ hàng này theo từng câu sẽ làm cả nhân vật nhô lên/xuống.
          const SizedBox(height: 4),
          Visibility(
            key: const Key('mascot-cam-live-slot'),
            visible: _isSpeaking,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: ConstrainedBox(
              // Không rộng hơn khung (avatar / hàng 3 nút) để từ dài không đẩy
              // nhân vật sang ngang khi dock neo mép phải.
              constraints: BoxConstraints(
                maxWidth: math.min(
                  maxPanelW,
                  math.max(avatarSize, MascotBubble.kMinHitTarget * 3),
                ),
              ),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.glassSheet.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppColors.jade.withValues(alpha: 0.55),
                    width: 1.0,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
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
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: TextStyle(
                        color: AppColors.jade,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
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
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccessibleMascotTarget extends StatefulWidget {
  final Key? targetKey;
  final String label;
  final double width;
  final double height;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSecondaryTap;
  final Widget child;

  const _AccessibleMascotTarget({
    this.targetKey,
    required this.label,
    required this.width,
    required this.height,
    required this.onTap,
    this.onLongPress,
    this.onSecondaryTap,
    required this.child,
  });

  @override
  State<_AccessibleMascotTarget> createState() =>
      _AccessibleMascotTargetState();
}

class _AccessibleMascotTargetState extends State<_AccessibleMascotTarget> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final w = math.max(MascotBubble.kMinHitTarget, widget.width);
    final h = math.max(MascotBubble.kMinHitTarget, widget.height);
    return Semantics(
      key: widget.targetKey,
      container: true,
      button: true,
      enabled: true,
      focusable: true,
      focused: _focused,
      label: widget.label,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      excludeSemantics: true,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onFocusChange: (v) => setState(() => _focused = v),
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onSecondaryTap: widget.onSecondaryTap,
          child: Container(
            constraints: const BoxConstraints(
              minWidth: MascotBubble.kMinHitTarget,
              minHeight: MascotBubble.kMinHitTarget,
            ),
            width: w,
            height: h,
            decoration: _focused
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.jade, width: 1.8),
                  )
                : null,
            alignment: Alignment.center,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _StreamerHudIcon extends StatefulWidget {
  final Key? buttonKey;
  final String tooltip;
  final IconData icon;
  final bool togglable;
  final bool active;
  final bool compactVisualBadge;
  final VoidCallback onTap;

  const _StreamerHudIcon({
    this.buttonKey,
    required this.tooltip,
    required this.icon,
    this.togglable = false,
    this.active = false,
    this.compactVisualBadge = false,
    required this.onTap,
  });

  @override
  State<_StreamerHudIcon> createState() => _StreamerHudIconState();
}

class _StreamerHudIconState extends State<_StreamerHudIcon> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final highlighted = _focused || _hovered;
    return Semantics(
      key: widget.buttonKey,
      container: true,
      button: true,
      enabled: true,
      focusable: true,
      focused: _focused,
      toggled: widget.togglable ? widget.active : null,
      label: widget.tooltip,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: widget.tooltip,
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          onFocusChange: (v) => setState(() => _focused = v),
          onShowHoverHighlight: (v) => setState(() => _hovered = v),
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: MascotBubble.kMinHitTarget,
                minHeight: MascotBubble.kMinHitTarget,
              ),
              child: SizedBox(
                width: MascotBubble.kMinHitTarget,
                height: MascotBubble.kMinHitTarget,
                child: Center(
                  child: Container(
                    width: widget.compactVisualBadge ? 24 : 28,
                    height: widget.compactVisualBadge ? 24 : 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.compactVisualBadge
                          ? AppColors.glassCard.withValues(alpha: 0.88)
                          : (highlighted || widget.active)
                              ? AppColors.jade.withValues(alpha: 0.16)
                              : AppColors.glassCard.withValues(alpha: 0.0),
                      border: _focused
                          ? Border.all(color: AppColors.jade, width: 1.8)
                          : widget.compactVisualBadge
                              ? Border.all(
                                  color: AppColors.jade.withValues(alpha: 0.72),
                                  width: 1.0,
                                )
                              : null,
                    ),
                    child: Icon(
                      widget.icon,
                      size: widget.compactVisualBadge ? 13 : 16,
                      color: (widget.active || _focused)
                          ? AppColors.jade
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

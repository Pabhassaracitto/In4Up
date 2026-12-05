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

  const MascotBubble({
    super.key,
    required this.onTap,
    this.coordinator,
  });

  @override
  State<MascotBubble> createState() => _MascotBubbleState();
}

class _MascotBubbleState extends State<MascotBubble> {
  static const Duration _autohideAfter = Duration(seconds: 12);
  static const Duration _collapseAfterSpeech = Duration(milliseconds: 1400);

  Timer? _autohideTimer;
  Timer? _speechCollapseTimer;
  bool _shrunk = false;
  bool _hovered = false;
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
  }

  @override
  void didUpdateWidget(covariant MascotBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.coordinator != widget.coordinator) {
      (oldWidget.coordinator ?? TtsLipSyncCoordinator.instance)
          .removeListener(_onSpeechChanged);
      _coord.addListener(_onSpeechChanged);
    }
  }

  @override
  void dispose() {
    _coord.removeListener(_onSpeechChanged);
    MascotStagePreference.instance.removeListener(_onStagePrefChanged);
    _autohideTimer?.cancel();
    _speechCollapseTimer?.cancel();
    super.dispose();
  }

  void _onStagePrefChanged() {
    if (!mounted) return;
    if (MascotStagePreference.instance.mode != MascotCamMode.orb) {
      _autoBloomed = false;
      _speechCollapseTimer?.cancel();
    }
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

  void _onHoverChanged(bool hovered) {
    if (_hovered == hovered) return;
    setState(() {
      _hovered = hovered;
      if (hovered) _shrunk = false;
    });
    if (!hovered) _scheduleAutohide();
  }

  void _handleTap() {
    setState(() => _shrunk = false);
    _scheduleAutohide();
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
      _autoBloomed = false;
    });
    unawaited(MascotStagePreference.instance.setMode(target));
  }

  void _collapseToOrb() {
    _speechCollapseTimer?.cancel();
    setState(() {
      _autoBloomed = false;
      _camArticulatoryMode = SaraArticulatoryMode.front;
    });
    unawaited(MascotStagePreference.instance.setMode(MascotCamMode.orb));
    _scheduleAutohide();
  }

  @override
  Widget build(BuildContext context) {
    // Lắng nghe facade qua SINGLETON (không phụ thuộc Provider — môi trường
    // widget test pump MainShell không có Provider AiServiceFacade).
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _onHoverChanged(true),
      onExit: (_) => _onHoverChanged(false),
      child: AnimatedBuilder(
        animation: AiServiceFacade(),
        builder: (context, _) => _buildAdaptiveMascot(context),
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
    final awakeSize = isWideDesktop ? 62.0 : 54.0;
    final size = (_shrunk && !isWideDesktop) ? 40.0 : awakeSize;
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
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              width: size,
              height: size,
              child: MascotAvatar(
                size: size,
                busy: busy,
                speaking: false,
                dimmed: _shrunk && !isWideDesktop,
                coordinator: _coord,
              ),
            ),
          ),
          // Huy hiệu phóng nhanh lên Streamer Cam (luôn hiện trên màn hình rộng Windows/Desktop).
          if (showExpandBadge)
            Positioned(
              top: -5,
              right: -5,
              child: Tooltip(
                message: context.uiText('Phóng khung Streamer Sara'),
                child: GestureDetector(
                  key: const Key('mascot-orb-expand-btn'),
                  onTap: () => _expandFromOrb(
                    preferredMode: MascotCamMode.streamerM,
                  ),
                  child: Container(
                    width: isWideDesktop ? 24 : 22,
                    height: isWideDesktop ? 24 : 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.glassCard,
                      border: Border.all(
                        color: AppColors.jade.withValues(alpha: 0.90),
                        width: 1.3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.glassDeep.withValues(alpha: 0.55),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.open_in_full_rounded,
                      size: isWideDesktop ? 13 : 12,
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

    return Semantics(
      button: true,
      label: context.uiText('Hỏi Sara'),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 220),
        opacity: ghost ? 0.50 : 1.0,
        child: AnimatedContainer(
          key: Key('mascot-streamer-cam-${mode.id}'),
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          width: frameW,
          child: AppleGlassSurface(
            layer: AppGlassLayer.bubble,
            solidColor: AppColors.glassCard,
            accentTint: AppColors.jade,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: (_isSpeaking || busy)
                  ? AppColors.jade
                  : AppColors.borderJade,
              width: (_isSpeaking || busy) ? 1.6 : 1.1,
            ),
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Thanh công cụ Streamer tối giản trên đỉnh ─────────────
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isSpeaking
                            ? AppColors.jade
                            : (busy ? AppColors.gold : Colors.white38),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        _isSpeaking ? 'LIVE' : 'SARA',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _isSpeaking ? AppColors.jade : Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _StreamerHudIcon(
                      buttonKey: const Key('mascot-cam-xray-btn'),
                      tooltip: context.uiText('Mặt cắt lưỡi – răng'),
                      icon: _camArticulatoryMode == SaraArticulatoryMode.sagittal
                          ? Icons.face_rounded
                          : Icons.visibility_outlined,
                      active:
                          _camArticulatoryMode == SaraArticulatoryMode.sagittal,
                      onTap: () {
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
                          : Icons.invert_colors_off_outlined,
                      active: ghost,
                      onTap: () =>
                          unawaited(stagePref.setGhostPeek(!ghost)),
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
                        _autoBloomed = false;
                        if (mode == MascotCamMode.streamerM) {
                          unawaited(
                            stagePref.setMode(MascotCamMode.streamerL),
                          );
                        } else if (mode == MascotCamMode.streamerL) {
                          unawaited(
                            stagePref.setMode(MascotCamMode.streamerXL),
                          );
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
                const SizedBox(height: 5),

                // ── Khung nhân vật 2.5D + Khẩu hình 3D + Cử chỉ Grok ──────
                GestureDetector(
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
                          circularClip: false,
                          borderRadius: BorderRadius.circular(16),
                        )
                      : MascotAvatar(
                          size: avatarSize,
                          busy: busy,
                          speaking: false,
                          circularClip: false,
                          borderRadius: BorderRadius.circular(16),
                          showCompanionGestures: true,
                          coordinator: _coord,
                        ),
                ),

                // ── Dải phụ đề từ / âm vị trực tiếp khi đang nói ──────────
                if (_isSpeaking) ...[
                  const SizedBox(height: 5),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.glassSheet,
                      borderRadius: BorderRadius.circular(8),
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
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.all(3.5),
          child: Icon(
            icon,
            size: 13.5,
            color: active ? AppColors.jade : Colors.white70,
          ),
        ),
      ),
    );
  }
}

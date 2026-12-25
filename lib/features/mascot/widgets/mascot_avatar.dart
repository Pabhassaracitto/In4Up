// lib/features/mascot/widgets/mascot_avatar.dart
//
// Widget chân dung tròn dùng chung cho linh vật Sara / I4U AI Chat, hợp nhất
// diện mạo các linh vật và gia sư với hệ thống khẩu hình 7 kênh (`PLAN-062`):
//   - Tự đồng bộ theo `MascotSkinPreference.instance` (hoặc nhận `skinOverride`
//     khi hiển thị song song 2 mẫu trong bảng chọn diện mạo).
//   - Khi `TtsLipSyncCoordinator` đang phát giọng đọc thật: lái trực tiếp
//     `SaraArticulatoryView` theo `ArticulatoryRig7` 7 kênh (~30 FPS).
//   - Khi `speaking == true` ở chế độ xem thử độc lập (không có luồng TTS):
//     chu chuyển mượt qua 6 khẩu hình mẫu `ArticulatoryRig7`.
//   - Khi đứng yên (`speaking == false` và TTS rảnh): **0 Ticker chạy** (0% CPU,
//     không bao giờ chặn `pumpAndSettle` trong widget test). Nếu `busy == true`
//     (AI đang suy nghĩ / stream chữ im lặng), chỉ bật vành sáng ngọc Jade.
//   - Kèm bảng chọn Apple Liquid Glass (`showMascotSkinPickerSheet`) và thẻ cài
//     đặt Bento (`MascotSkinSelectorCard`).
//
// File UI: chỉ import `localized_material.dart` (rule #5 AGENTS.md).

import 'dart:async';

import 'package:flutter/scheduler.dart';

import '../../../core/language/localized_material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_glass.dart';
import '../../../core/theme/app_spacing.dart';
import '../lipsync/domain/articulatory_rig.dart';
import '../lipsync/domain/sara_expressive_rig.dart';
import '../lipsync/domain/viseme_event.dart';
import '../lipsync/services/tts_lip_sync_coordinator.dart';
import '../lipsync/widgets/sara_articulatory_painter.dart';
import '../lipsync/widgets/sara_idle_blink_driver.dart';
import '../mascot_skin_preference.dart';
import '../mascot_conversation_view.dart';

/// Avatar tròn (hoặc khung Streamer) của linh vật chatbot I4U / Sara.
class MascotAvatar extends StatefulWidget {
  const MascotAvatar({
    super.key,
    this.size = 44,
    this.skinOverride,
    this.speaking = false,
    this.listening = false,
    this.voiceAmplitude = 0.0,
    this.busy = false,
    this.dimmed = false,
    this.showBorder = true,
    this.circularClip = true,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.showCompanionGestures,
    this.coordinator,
  });

  final double size;
  final MascotSkin? skinOverride;
  final bool speaking;
  final bool listening;
  final double voiceAmplitude;
  final bool busy;
  final bool dimmed;
  final bool showBorder;
  final bool circularClip;
  final BorderRadius borderRadius;
  final bool? showCompanionGestures;
  final TtsLipSyncCoordinator? coordinator;

  @override
  State<MascotAvatar> createState() => _MascotAvatarState();
}

class _MascotAvatarState extends State<MascotAvatar>
    with SingleTickerProviderStateMixin {
  static const Duration _kFrameStep = Duration(milliseconds: 8);
  static const int _kPreviewCycleMs = 880;
  static const int _kMaxSettleMs = 200;

  static final List<ArticulatoryRig7> _kPreviewKeyframes = <ArticulatoryRig7>[
    rigForViseme(VisemeId.pp),
    rigForViseme(VisemeId.aa),
    rigForViseme(VisemeId.e),
    rigForViseme(VisemeId.oh),
    rigForViseme(VisemeId.ou),
    rigForViseme(VisemeId.ih),
  ];
  static const List<VisemeId> _kPreviewIds = <VisemeId>[
    VisemeId.pp,
    VisemeId.aa,
    VisemeId.e,
    VisemeId.oh,
    VisemeId.ou,
    VisemeId.ih,
  ];

  ArticulatoryRig7 _displayRig = ArticulatoryRig7.sil;
  SaraExpressivePose _displayPose = SaraExpressivePose.rest;
  Ticker? _ticker;
  Duration? _lastTick;
  int _settleMs = 0;
  int _previewIndex = 0;
  bool _idleBlinkActive = false;
  bool _depsReady = false;
  bool _disableAnimations = false;
  late final SaraIdleBlinkDriver _idleBlink;

  TtsLipSyncCoordinator get _coord =>
      widget.coordinator ?? TtsLipSyncCoordinator.instance;

  bool get _ttsSpeaking => _coord.isActive && !_coord.isPaused;
  bool get _ttsPausedHold => _coord.isActive && _coord.isPaused;
  bool get _liveAnimated => _ttsSpeaking || widget.speaking || widget.listening;

  @override
  void initState() {
    super.initState();
    _idleBlink = SaraIdleBlinkDriver(
      onStartPulse: _startIdleBlinkPulse,
      onCancelPulse: _cancelIdleBlinkPulse,
    );
    _idleBlink.attach();
    _coord.addListener(_onCoordinatorChanged);
    _syncTicker();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _depsReady = true;
    _disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncIdleBlink();
  }

  @override
  void didUpdateWidget(covariant MascotAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.coordinator != widget.coordinator) {
      (oldWidget.coordinator ?? TtsLipSyncCoordinator.instance)
          .removeListener(_onCoordinatorChanged);
      _coord.addListener(_onCoordinatorChanged);
    }
    if (oldWidget.speaking != widget.speaking ||
        oldWidget.listening != widget.listening ||
        oldWidget.size != widget.size ||
        oldWidget.dimmed != widget.dimmed ||
        oldWidget.coordinator != widget.coordinator) {
      _syncTicker();
    }
  }

  @override
  void dispose() {
    _coord.removeListener(_onCoordinatorChanged);
    _idleBlink.dispose();
    _ticker?.dispose();
    _ticker = null;
    super.dispose();
  }

  void _onCoordinatorChanged() {
    if (!mounted) return;
    _syncTicker();
    setState(() {});
  }

  bool get _canIdleBlink {
    if (!_depsReady || widget.size < 76.0 || widget.busy || widget.dimmed) {
      return false;
    }
    if (_coord.isActive || widget.speaking || widget.listening) return false;
    if (!isArticulatoryRigClose(_displayRig, ArticulatoryRig7.sil))
      return false;
    if (!_displayPose.isRest) return false;
    return !_disableAnimations;
  }

  void _syncIdleBlink() {
    if (!_depsReady || !mounted) return;
    _idleBlink.sync(_canIdleBlink);
  }

  void _startIdleBlinkPulse() {
    if (!mounted || !_canIdleBlink) {
      _idleBlink.completePulse();
      return;
    }
    _idleBlinkActive = true;
    _ensureTicker();
    setState(() {});
  }

  void _cancelIdleBlinkPulse() {
    _idleBlinkActive = false;
    if (!_liveAnimated) _displayPose = SaraExpressivePose.rest;
  }

  void _ensureTicker() {
    _ticker ??= createTicker(_onTick);
    if (!_ticker!.isActive) {
      _lastTick = null;
      _ticker!.start();
    }
  }

  void _syncTicker() {
    if (_idleBlinkActive && !_liveAnimated && !_coord.isActive) {
      _ensureTicker();
      return;
    }
    if (_liveAnimated) {
      _settleMs = 0;
      _idleBlink.sync(false);
      _ensureTicker();
      return;
    }

    // ADR-0100 D5/D6: pause giữ rig; khi ngừng nói settle CÓ GIỚI HẠN ≤200 ms
    // về nghỉ thay vì cắt giật cục, sau đó dừng hẳn Ticker (0% CPU khi idle).
    final restTarget = _ttsPausedHold ? _coord.targetRig : ArticulatoryRig7.sil;
    if (_ttsPausedHold) {
      _displayRig = restTarget;
      _displayPose = SaraExpressivePose.rest;
      _ticker?.stop();
      _idleBlink.sync(false);
      return;
    }
    if (!isArticulatoryRigClose(_displayRig, ArticulatoryRig7.sil) &&
        _settleMs < _kMaxSettleMs) {
      _idleBlink.sync(false);
      _ensureTicker();
      return;
    }
    if (_ticker != null && _ticker!.isActive) {
      _ticker!.stop();
    }
    _displayRig = ArticulatoryRig7.sil;
    _displayPose = SaraExpressivePose.rest;
    _settleMs = 0;
    _syncIdleBlink();
  }

  void _onTick(Duration elapsed) {
    if (_lastTick != null && elapsed - _lastTick! < _kFrameStep) {
      return;
    }
    final dtSec = _lastTick == null
        ? 0.016
        : (elapsed - _lastTick!).inMicroseconds / 1000000.0;
    _lastTick = elapsed;

    if (_idleBlinkActive) {
      if (_coord.isActive || widget.speaking || widget.listening) {
        _idleBlink.sync(false);
        _idleBlinkActive = false;
        _syncTicker();
        return;
      }
      final ms = elapsed.inMilliseconds;
      final pulse = SaraExpressivePose.idleBlinkPulse(ms, offsetMs: 0);
      _displayPose = SaraExpressivePose.rest.copyWith(blinkAmount: pulse);
      if (ms >= SaraExpressivePose.idleBlinkDurationMs ||
          (ms > 170 && pulse <= 0.0)) {
        _displayPose = SaraExpressivePose.rest;
        _idleBlinkActive = false;
        _ticker?.stop();
        _idleBlink.completePulse();
      }
      if (mounted) setState(() {});
      return;
    }

    if (_ttsSpeaking) {
      _settleMs = 0;
      _displayRig = smoothArticulatoryRigDt(
        _displayRig,
        _coord.targetRig,
        dtSec,
      );
    } else if (widget.speaking) {
      _settleMs = 0;
      final phase =
          (elapsed.inMilliseconds % _kPreviewCycleMs) / _kPreviewCycleMs;
      final total = _kPreviewKeyframes.length;
      final scaled = phase * total;
      final index = scaled.floor() % total;
      final nextIndex = (index + 1) % total;
      final localT = scaled - scaled.floor();
      final smoothT = localT * localT * (3.0 - 2.0 * localT);
      _previewIndex = localT < 0.5 ? index : nextIndex;
      _displayRig = _kPreviewKeyframes[index]
          .lerpTo(_kPreviewKeyframes[nextIndex], smoothT);
    } else if (widget.listening) {
      _settleMs = 0;
      _displayRig = smoothArticulatoryRigDt(
        _displayRig,
        ArticulatoryRig7.sil,
        dtSec,
      );
    } else {
      _settleMs += (dtSec * 1000.0).round();
      _displayRig = smoothArticulatoryRigDt(
        _displayRig,
        ArticulatoryRig7.sil,
        dtSec,
      );
      if (isArticulatoryRigClose(_displayRig, ArticulatoryRig7.sil) ||
          _settleMs >= _kMaxSettleMs) {
        _displayRig = ArticulatoryRig7.sil;
        _displayPose = SaraExpressivePose.rest;
        _settleMs = 0;
        _ticker?.stop();
        if (mounted) setState(() {});
        _syncIdleBlink();
        return;
      }
      // Trong pha settle chỉ khép cơ miệng, không giữ cử chỉ tay / nghiêng đầu.
      _displayPose = SaraExpressivePose.rest;
      if (mounted) setState(() {});
      return;
    }

    final mood = (_ttsSpeaking || widget.speaking)
        ? SaraCompanionMood.speaking
        : (widget.listening
            ? SaraCompanionMood.listening
            : SaraCompanionMood.idle);

    _displayPose = SaraExpressivePose.sample(
      mood: mood,
      rig: _displayRig,
      elapsedMs: elapsed.inMilliseconds,
      voiceAmplitude: widget.voiceAmplitude,
      stressLevel: _ttsSpeaking ? _coord.currentStressLevel : 0.0,
    );

    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final showGestures = widget.showCompanionGestures ?? (widget.size >= 76.0);
    final showRig = _liveAnimated ||
        _ttsPausedHold ||
        !isArticulatoryRigClose(_displayRig, ArticulatoryRig7.sil);
    VisemeId? activeViseme;
    ArticulatoryMeta? activeMeta;
    if (_coord.isActive) {
      final ev = _coord.currentEvent;
      if (ev.viseme != VisemeId.sil) {
        activeViseme = ev.viseme;
        final idx = _coord.currentPhonemeIndex;
        final list = _coord.phonemes;
        activeMeta = (idx != null && idx >= 0 && idx < list.length)
            ? (list[idx].meta ?? ev.meta)
            : ev.meta;
      } else {
        activeViseme = VisemeId.sil;
      }
    } else if (widget.speaking && !_ttsSpeaking) {
      activeViseme = _kPreviewIds[_previewIndex];
    }
    return SaraArticulatoryView(
      rig: showRig ? _displayRig : ArticulatoryRig7.sil,
      mode: SaraArticulatoryMode.front,
      size: widget.size,
      skinOverride: widget.skinOverride,
      busy: widget.busy || _ttsSpeaking || widget.speaking,
      dimmed: widget.dimmed,
      showBorder: widget.showBorder,
      circularClip: widget.circularClip,
      borderRadius: widget.borderRadius,
      pose: (_liveAnimated || _idleBlinkActive)
          ? _displayPose
          : SaraExpressivePose.rest,
      showCompanionGestures: showGestures,
      viseme: activeViseme,
      articulation: activeMeta,
      geometry: _coord.isActive ? _coord.targetGeometry : null,
    );
  }
}

/// Thẻ chọn diện mạo linh vật (dùng trong Cài đặt giao diện shell & sheet chọn nhanh).
class MascotSkinSelectorCard extends StatelessWidget {
  const MascotSkinSelectorCard({
    super.key,
    this.compact = false,
    this.onSelected,
    this.enableBetaSkins = kMascotFaceToFaceBeta,
  });

  final bool enableBetaSkins;
  final bool compact;
  final ValueChanged<MascotSkin>? onSelected;

  void _select(MascotSkin skin) {
    unawaited(MascotSkinPreference.instance.setSkin(skin));
    onSelected?.call(skin);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: MascotSkinPreference.instance,
      builder: (context, _) {
        final current = MascotSkinPreference.instance.skin;
        return AppleBentoCard(
          padding: EdgeInsets.all(compact ? 12 : 14),
          accentTint: const Color(0xFF53D6BD),
          borderRadius: BorderRadius.circular(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!compact) ...[
                Row(
                  children: [
                    MascotAvatar(size: 40, skinOverride: current),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.uiText('Diện mạo linh vật'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            context.uiText(
                              'Đổi diện mạo linh vật',
                            ),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              height: 1.32,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: _SkinOptionTile(
                      key: const Key('mascot-skin-origin'),
                      skin: MascotSkin.originLotusBoy,
                      selected: current == MascotSkin.originLotusBoy ||
                          current == MascotSkin.legacyLotusJade ||
                          current == MascotSkin.legacyLotusWater,
                      avatarSize: 48,
                      onTap: () => _select(MascotSkin.originLotusBoy),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SkinOptionTile(
                      key: const Key('mascot-skin-in4up'),
                      skin: MascotSkin.in4upSignature,
                      selected: current == MascotSkin.in4upSignature || current == MascotSkin.fishHead,
                      avatarSize: 48,
                      onTap: () => _select(MascotSkin.in4upSignature),
                    ),
                  ),
                ],
              ),
              if (enableBetaSkins) ExpansionTile(
                key: const Key('mascot-fish-variants'),
                initiallyExpanded: current == MascotSkin.fishHead,
                title: Text(context.uiText('Dáng cá In4Up')),
                children: [
                  _SkinOptionTile(
                    key: const Key('mascot-fish-head'),
                    skin: MascotSkin.fishHead,
                    selected: current == MascotSkin.fishHead,
                    avatarSize: 44,
                    onTap: () => _select(MascotSkin.fishHead),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(context.uiText('Đầu chính diện · chuyển động thử nghiệm'),
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ),
                ],
              ),
              if (enableBetaSkins) ExpansionTile(
                key: const Key('mascot-lotus-variants'),
                initiallyExpanded: current == MascotSkin.legacyLotusJade ||
                    current == MascotSkin.legacyLotusWater,
                title: Text(context.uiText('Phiên bản sen')),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _SkinOptionTile(
                          key: const Key('mascot-lotus-legacy-jade'),
                          skin: MascotSkin.legacyLotusJade,
                          selected: current == MascotSkin.legacyLotusJade,
                          avatarSize: 44,
                          onTap: () => _select(MascotSkin.legacyLotusJade),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SkinOptionTile(
                          key: const Key('mascot-lotus-legacy-water'),
                          skin: MascotSkin.legacyLotusWater,
                          selected: current == MascotSkin.legacyLotusWater,
                          avatarSize: 44,
                          onTap: () => _select(MascotSkin.legacyLotusWater),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 6),
                child: Text(
                  context.uiText('Phiên bản thân thiện đại chúng (Đời & Đạo)'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF9FB3C8),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              // Hai nhân vật người dùng chung tỷ lệ và hàng chọn.
              Row(
                children: [
                  Expanded(
                    child: _SkinOptionTile(
                      key: const Key('mascot-skin-sara-bodhi'),
                      skin: MascotSkin.saraBodhiGirl,
                      selected: current == MascotSkin.saraBodhiGirl,
                      avatarSize: 44,
                      onTap: () => _select(MascotSkin.saraBodhiGirl),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SkinOptionTile(
                      key: const Key('mascot-skin-mitta-bodhi'),
                      skin: MascotSkin.mittaBodhiBoy,
                      selected: current == MascotSkin.mittaBodhiBoy,
                      avatarSize: 44,
                      onTap: () => _select(MascotSkin.mittaBodhiBoy),
                    ),
                  ),
                ],
              ),
              if (enableBetaSkins) ExpansionTile(
                key: const Key('mascot-extra-humans'),
                initiallyExpanded: current.isConceptPreview && current.isHumanPortrait,
                title: Text(context.uiText('Gia sư trong preview')),
                children: [
                  _PreviewSkinGrid(
                    skins: MascotSkin.values.where((skin) =>
                        skin.isConceptPreview && skin.isHumanPortrait).toList(),
                    current: current,
                    onSelected: _select,
                  ),
                ],
              ),
              if (enableBetaSkins) ExpansionTile(
                key: const Key('mascot-extra-mascots'),
                initiallyExpanded: current.isConceptPreview && !current.isHumanPortrait && current != MascotSkin.fishHead,
                title: Text(context.uiText('Linh vật trong preview')),
                children: [
                  _PreviewSkinGrid(
                    skins: MascotSkin.values.where((skin) =>
                        skin.isConceptPreview && !skin.isHumanPortrait && skin != MascotSkin.fishHead).toList(),
                    current: current,
                    onSelected: _select,
                  ),
                ],
              ),
              if (enableBetaSkins && current.hasExperimentalRig)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(context.uiText('Chuyển động thử nghiệm · chưa kiểm tra trên thiết bị'),
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ),
              if (enableBetaSkins && current.isStaticPreview)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(context.uiText('Ảnh tĩnh · chưa hiệu chỉnh chuyển động miệng'),
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ),
              if (enableBetaSkins && current.isHumanPortrait) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                  child: Text(context.uiText('Khung chân dung'),
                      style: const TextStyle(color: Colors.white70)),
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final frame in MascotPortraitFrame.values)
                      ChoiceChip(
                        label: Text(context.uiText(switch (frame) {
                          MascotPortraitFrame.head => 'Chỉ đầu',
                          MascotPortraitFrame.neck => 'Đầu & cổ',
                          MascotPortraitFrame.bust => 'Đầu & ngực',
                        })),
                        selected: MascotSkinPreference.instance.frame == frame,
                        onSelected: (_) => unawaited(
                          MascotSkinPreference.instance.setFrame(frame)),
                      ),
                  ],
                ),
                Text(context.uiText('Khung thu phóng minh họa; cần kiểm tra từng chân dung.'),
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _PreviewSkinGrid extends StatelessWidget {
  const _PreviewSkinGrid({required this.skins, required this.current,
      required this.onSelected});
  final List<MascotSkin> skins;
  final MascotSkin current;
  final ValueChanged<MascotSkin> onSelected;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < skins.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(child: _SkinOptionTile(
              key: ValueKey('preview-skin-${skins[i].id}'),
              skin: skins[i], selected: current == skins[i], avatarSize: 44,
              onTap: () => onSelected(skins[i]))),
            const SizedBox(width: 8),
            Expanded(child: i + 1 < skins.length ? _SkinOptionTile(
              key: ValueKey('preview-skin-${skins[i + 1].id}'),
              skin: skins[i + 1], selected: current == skins[i + 1], avatarSize: 44,
              onTap: () => onSelected(skins[i + 1])) : const SizedBox()),
          ]),
        ),
    ],
  );
}

class _SkinOptionTile extends StatelessWidget {
  const _SkinOptionTile({
    super.key,
    required this.skin,
    required this.selected,
    required this.onTap,
    this.avatarSize = 52,
  });

  final MascotSkin skin;
  final bool selected;
  final VoidCallback onTap;
  final double avatarSize;

  @override
  Widget build(BuildContext context) {
    const jade = Color(0xFF53D6BD);
    final accent = selected ? jade : skin.idleBorderColor;
    return Semantics(
      button: true,
      selected: selected,
      label: context.uiText(skin.titleVi),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
            decoration: BoxDecoration(
              color: selected
                  ? jade.withValues(alpha: 0.13)
                  : const Color(0xFF0A1626).withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? jade : Colors.white.withValues(alpha: 0.12),
                width: selected ? 1.6 : 1.0,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Selector thumbnails are static: opening the picker must
                    // not start a lip-sync ticker for every candidate.
                    Image.asset(
                      skin.assetPath,
                      width: avatarSize,
                      height: avatarSize,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                    ),
                    if (selected)
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: jade,
                            border: Border.all(
                              color: const Color(0xFF07101E),
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: Color(0xFF06131F),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  context.uiText(skin.titleVi),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.9),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    context.uiText(selected ? 'Đang dùng' : skin.badgeVi),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  context.uiText(skin.subtitleVi),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 11,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Mở bottom sheet kính ngọc Sara (`showAppGlassModalSheet`) để chọn trong 5 diện mạo linh vật.
Future<void> showMascotSkinPickerSheet(BuildContext context) {
  return showAppGlassModalSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sheetContext.uiText('Diện mạo linh vật'),
                            style: const TextStyle(
                              color: AppColors.ivory,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            sheetContext.uiText(
                              'Đổi diện mạo linh vật',
                            ),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(
                        minWidth: AppSpacing.minTouchTarget,
                        minHeight: AppSpacing.minTouchTarget,
                      ),
                      tooltip: sheetContext.uiText('Đóng'),
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const MascotSkinSelectorCard(compact: true),
              ],
            ),
          ),
        ),
      );
    },
  );
}

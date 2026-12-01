// lib/features/mascot/widgets/mascot_avatar.dart
//
// Widget chân dung tròn dùng chung cho linh vật Sara / I4U AI Chat, hợp nhất
// diện mạo 2 mẫu Cậu bé tóc sen với hệ thống khẩu hình 7 kênh (`PLAN-062`):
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
import '../lipsync/domain/viseme_event.dart';
import '../lipsync/services/tts_lip_sync_coordinator.dart';
import '../lipsync/widgets/sara_articulatory_painter.dart';
import '../mascot_skin_preference.dart';

/// Avatar tròn của linh vật chatbot I4U / Sara.
class MascotAvatar extends StatefulWidget {
  const MascotAvatar({
    super.key,
    this.size = 44,
    this.skinOverride,
    this.speaking = false,
    this.busy = false,
    this.dimmed = false,
    this.showBorder = true,
    this.coordinator,
  });

  final double size;
  final MascotSkin? skinOverride;
  final bool speaking;
  final bool busy;
  final bool dimmed;
  final bool showBorder;
  final TtsLipSyncCoordinator? coordinator;

  @override
  State<MascotAvatar> createState() => _MascotAvatarState();
}

class _MascotAvatarState extends State<MascotAvatar>
    with SingleTickerProviderStateMixin {
  static const Duration _kFrameStep = Duration(milliseconds: 33);
  static const int _kPreviewCycleMs = 760;

  static final List<ArticulatoryRig7> _kPreviewKeyframes = <ArticulatoryRig7>[
    rigForViseme(VisemeId.pp),
    rigForViseme(VisemeId.aa),
    rigForViseme(VisemeId.e),
    rigForViseme(VisemeId.oh),
    rigForViseme(VisemeId.ou),
    rigForViseme(VisemeId.ih),
  ];

  ArticulatoryRig7 _displayRig = ArticulatoryRig7.sil;
  Ticker? _ticker;
  Duration? _lastTick;

  TtsLipSyncCoordinator get _coord =>
      widget.coordinator ?? TtsLipSyncCoordinator.instance;

  bool get _ttsSpeaking => _coord.isActive && !_coord.isPaused;

  @override
  void initState() {
    super.initState();
    _coord.addListener(_onCoordinatorChanged);
    _syncTicker();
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
        oldWidget.coordinator != widget.coordinator) {
      _syncTicker();
    }
  }

  @override
  void dispose() {
    _coord.removeListener(_onCoordinatorChanged);
    _ticker?.dispose();
    _ticker = null;
    super.dispose();
  }

  void _onCoordinatorChanged() {
    if (!mounted) return;
    _syncTicker();
    setState(() {});
  }

  void _syncTicker() {
    if (_ttsSpeaking || widget.speaking) {
      _ticker ??= createTicker(_onTick);
      if (!_ticker!.isActive) {
        _lastTick = null;
        _ticker!.start();
      }
      return;
    }

    // Khi cả TTS lẫn cờ `speaking` đều tắt → dừng Ticker ngay và trả miệng về sil
    // để không chặn `pumpAndSettle()` và giữ 0% CPU khi đứng yên.
    if (_ticker != null && _ticker!.isActive) {
      _ticker!.stop();
    }
    _displayRig = ArticulatoryRig7.sil;
  }

  void _onTick(Duration elapsed) {
    if (_lastTick != null && elapsed - _lastTick! < _kFrameStep) {
      return;
    }
    _lastTick = elapsed;

    if (_ttsSpeaking) {
      _displayRig = _displayRig.lerpTo(_coord.targetRig, 0.42);
    } else if (widget.speaking) {
      final phase =
          (elapsed.inMilliseconds % _kPreviewCycleMs) / _kPreviewCycleMs;
      final total = _kPreviewKeyframes.length;
      final scaled = phase * total;
      final index = scaled.floor() % total;
      final nextIndex = (index + 1) % total;
      final localT = scaled - scaled.floor();
      final smoothT = localT * localT * (3.0 - 2.0 * localT);
      _displayRig =
          _kPreviewKeyframes[index].lerpTo(_kPreviewKeyframes[nextIndex], smoothT);
    } else {
      _displayRig = ArticulatoryRig7.sil;
      _ticker?.stop();
    }

    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SaraArticulatoryView(
      rig: (_ttsSpeaking || widget.speaking) ? _displayRig : ArticulatoryRig7.sil,
      mode: SaraArticulatoryMode.front,
      size: widget.size,
      skinOverride: widget.skinOverride,
      busy: widget.busy || _ttsSpeaking || widget.speaking,
      dimmed: widget.dimmed,
      showBorder: widget.showBorder,
    );
  }
}

/// Thẻ chọn diện mạo linh vật (dùng trong Cài đặt giao diện shell & sheet chọn nhanh).
class MascotSkinSelectorCard extends StatelessWidget {
  const MascotSkinSelectorCard({
    super.key,
    this.compact = false,
    this.onSelected,
  });

  final bool compact;
  final ValueChanged<MascotSkin>? onSelected;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: MascotSkinPreference.instance,
      builder: (context, _) {
        final current = MascotSkinPreference.instance.skin;
        return AppleBentoCard(
          padding: EdgeInsets.all(compact ? 12 : 16),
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
                          const SizedBox(height: 4),
                          Text(
                            context.uiText(
                              'Chọn giữa cậu bé tóc sen nguyên bản (mặc định) và cậu bé tóc sen nước trong suốt.',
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
                  ],
                ),
                const SizedBox(height: 14),
              ],
              Row(
                children: [
                  Expanded(
                    child: _SkinOptionTile(
                      key: const Key('mascot-skin-origin'),
                      skin: MascotSkin.originLotusBoy,
                      selected: current == MascotSkin.originLotusBoy,
                      isDefault: true,
                      onTap: () {
                        unawaited(
                          MascotSkinPreference.instance
                              .setSkin(MascotSkin.originLotusBoy),
                        );
                        onSelected?.call(MascotSkin.originLotusBoy);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SkinOptionTile(
                      key: const Key('mascot-skin-water'),
                      skin: MascotSkin.waterLotusBoy,
                      selected: current == MascotSkin.waterLotusBoy,
                      isDefault: false,
                      onTap: () {
                        unawaited(
                          MascotSkinPreference.instance
                              .setSkin(MascotSkin.waterLotusBoy),
                        );
                        onSelected?.call(MascotSkin.waterLotusBoy);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SkinOptionTile extends StatelessWidget {
  const _SkinOptionTile({
    super.key,
    required this.skin,
    required this.selected,
    required this.isDefault,
    required this.onTap,
  });

  final MascotSkin skin;
  final bool selected;
  final bool isDefault;
  final VoidCallback onTap;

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
              minHeight: AppSpacing.minTouchTarget,
            ),
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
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
                    MascotAvatar(
                      size: 62,
                      skinOverride: skin,
                      busy: selected,
                    ),
                    if (selected)
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 20,
                          height: 20,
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
                            size: 13,
                            color: Color(0xFF06131F),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  context.uiText(skin.titleVi),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.9),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    context.uiText(
                      selected
                          ? 'Đang dùng'
                          : (isDefault ? 'Mặc định' : 'Cậu bé tóc sen nước'),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.uiText(skin.subtitleVi),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 11,
                    height: 1.3,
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

/// Mở bottom sheet Apple Liquid Glass để chọn giữa 2 diện mạo linh vật.
Future<void> showMascotSkinPickerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: AppleGlassSurface(
          solidColor: AppColors.surfaceModal,
          accentTint: const Color(0xFF53D6BD),
          sigma: 24,
          glassAlpha: 0.48,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: const Border(top: BorderSide(color: Color(0x4053D6BD))),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sheetContext.uiText('Diện mạo linh vật'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            sheetContext.uiText(
                              'Chọn giữa cậu bé tóc sen nguyên bản (mặc định) và cậu bé tóc sen nước trong suốt.',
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
                MascotSkinSelectorCard(
                  compact: true,
                  onSelected: (_) => Navigator.of(sheetContext).pop(),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

// lib/features/mascot/widgets/sara_live_stage_sheet.dart
//
// PLAN-065 / ADR-0080 — Sân khấu Cận cảnh Sara (`SaraLiveStageSheet`):
//   * Cho phép người dùng phóng lớn nhân vật lên khung cận cảnh 200 dp kèm
//     mặt cắt lưỡi–răng X-Ray trực quan, cử chỉ đồng hành 2.5D kiểu Grok,
//     tua từng âm vị bằng `PhonemeScrubber`, phát chuẩn 1.0× hoặc phát chậm
//     0.65× để soi thật kỹ từng nhịp khép môi / đặt lưỡi ngoài đời thực.
//   * Hoạt động 100% offline (dùng ngay System TTS / Piper / VieNeu hoặc chế
//     độ tua âm vị tĩnh không cần mạng, 0 byte tải video).
//   * Mở bằng `showAppGlassModalSheet<void>` chuẩn bảng màu Sara Jade Glass.

import 'dart:async';

import '../../../core/language/localized_material.dart';
import '../../../core/language/speech_brand_lexicon.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_glass.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/surface_tone.dart';
import '../../tts/tts_service.dart';
import '../lipsync/domain/articulatory_rig.dart';
import '../lipsync/domain/viseme_event.dart';
import '../lipsync/services/phoneme_viseme.dart';
import '../lipsync/services/tts_lip_sync_coordinator.dart';
import '../lipsync/widgets/phoneme_scrubber.dart';
import '../lipsync/widgets/sara_articulatory_painter.dart';
import '../mascot_skin_preference.dart';
import '../mascot_stage_preference.dart';
import 'mascot_avatar.dart' show showMascotSkinPickerSheet;
import '../lipsync/widgets/sara_articulatory_motion.dart';

/// Mở bảng Sân khấu Cận cảnh Sara (HD 200 dp + X-Ray lưỡi–răng + Đọc chậm).
Future<void> showSaraLiveStageSheet(
  BuildContext context, {
  String? initialText,
}) {
  return showAppGlassModalSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => _SaraLiveStageBody(initialText: initialText),
  );
}

class _SaraLiveStageBody extends StatefulWidget {
  final String? initialText;

  const _SaraLiveStageBody({this.initialText});

  @override
  State<_SaraLiveStageBody> createState() => _SaraLiveStageBodyState();
}

class _SaraLiveStageBodyState extends State<_SaraLiveStageBody> {
  static const List<String> _kSamplePhrases = <String>[
    'Xin chào bạn, hôm nay chúng ta luyện phát âm thật rõ nhé.',
    'Think about these three smooth breathing steps.',
    'Uống nước nhớ nguồn, giữ tâm bình an mỗi ngày.',
    'Five fresh fish swim softly under the bridge.',
  ];

  late final TextEditingController _textController;
  final TtsLipSyncCoordinator _coord = TtsLipSyncCoordinator.instance;

  bool _showXRay = true;
  bool _previewLooping = false;
  int? _manualScrubIndex;
  int _previewPhonemeIndex = 0;
  double _previewSpeed = 1.0;
  int _speakGen = 0;
  double? _borrowedPrevSpeed;

  @override
  void initState() {
    super.initState();
    MascotSkinPreference.instance.load();
    MascotStagePreference.instance.load();
    final seed = (widget.initialText?.trim().isNotEmpty ?? false)
        ? widget.initialText!.trim()
        : (_coord.currentSpokenText.trim().isNotEmpty
            ? _coord.currentSpokenText.trim()
            : _kSamplePhrases.first);
    _textController = TextEditingController(text: seed);
    _coord.addListener(_onCoordChanged);
  }

  @override
  void dispose() {
    _speakGen++;
    _restoreBorrowedSpeed(TtsService());
    _coord.removeListener(_onCoordChanged);
    _textController.dispose();
    super.dispose();
  }

  void _onCoordChanged() {
    if (!mounted) return;
    if (_coord.isActive && !_coord.isPaused) {
      _manualScrubIndex = null;
      _previewLooping = false;
    }
    setState(() {});
  }

  String _detectLang(String text) {
    // Nhận cả tiếng Việt có dấu lẫn không dấu phổ biến (`Uống nước…`/`tieng Viet`).
    return SpeechBrandLexicon.looksVietnamese(text) ? 'vi-VN' : 'en-US';
  }

  List<PhonemeViseme> _currentPhonemes() {
    final text = _textController.text.trim();
    if (text.isEmpty) return _coord.phonemes;
    return _coord.previewPhonemes(text, language: _detectLang(text));
  }

  void _restoreBorrowedSpeed(TtsService tts) {
    final prev = _borrowedPrevSpeed;
    _borrowedPrevSpeed = null;
    if (prev != null && (tts.speed - prev).abs() > 0.01) {
      tts.configure(speed: prev);
    }
  }

  Future<void> _speakSample({required double speed}) async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    final gen = ++_speakGen;
    setState(() {
      _manualScrubIndex = null;
      _previewLooping = false;
      _previewSpeed = speed;
    });
    final tts = TtsService();
    _restoreBorrowedSpeed(tts);
    final prevSpeed = tts.speed;
    if ((prevSpeed - speed).abs() > 0.01) {
      _borrowedPrevSpeed = prevSpeed;
      tts.configure(speed: speed);
    }
    try {
      final lang = _detectLang(text);
      await tts.speak(text, language: lang);
      // ADR-0100 D5: `speak()` kết thúc sớm hơn audio thật — CHỈ trả 1.0× sau
      // khi câu phát xong (hoặc khi lượt này đã bị Stop / lượt mới thay thế).
      if (gen == _speakGen) {
        await tts.awaitLineFinished();
      }
    } catch (_) {
      // Môi trường không có audio thiết bị: bật xem thử cử chỉ + khẩu hình offline.
      if (mounted && gen == _speakGen) {
        setState(() => _previewLooping = true);
      }
    } finally {
      if (gen == _speakGen) {
        _restoreBorrowedSpeed(tts);
      }
    }
  }

  void _stopAll() {
    _speakGen++;
    final tts = TtsService();
    _restoreBorrowedSpeed(tts);
    setState(() {
      _previewLooping = false;
      _manualScrubIndex = null;
    });
    unawaited(tts.stop());
  }

  @override
  Widget build(BuildContext context) {
    final phonemes = _currentPhonemes();
    final isSpeakingLive = _coord.isActive && !_coord.isPaused;
    final isLiveHold = _coord.isActive && _manualScrubIndex == null;
    final activeIdx = _manualScrubIndex ??
        (_previewLooping
            ? _previewPhonemeIndex
            : (phonemes.isEmpty ? 0 : _activeIndexFromCoord(phonemes)));
    PhonemeViseme? activePhoneme;
    if ((_manualScrubIndex != null || _previewLooping) && phonemes.isNotEmpty) {
      activePhoneme = phonemes[activeIdx.clamp(0, phonemes.length - 1)];
    } else if (isLiveHold) {
      final exact = _coord.currentPhonemeIndex;
      final coordList = _coord.phonemes;
      if (exact != null && exact >= 0 && exact < coordList.length) {
        activePhoneme = coordList[exact];
      }
    }
    final activeRig = activePhoneme != null && _manualScrubIndex != null
        ? rigForArticulation(activePhoneme.viseme, activePhoneme.meta)
        : (isLiveHold ? _coord.targetRig : ArticulatoryRig7.sil);
    final activeViseme = activePhoneme?.viseme ??
        (isLiveHold ? _coord.currentEvent.viseme : VisemeId.sil);
    final activeMeta =
        activePhoneme?.meta ?? (isLiveHold ? _coord.currentEvent.meta : null);

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          6,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          key: const Key('sara-live-stage-sheet'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Thanh tiêu đề ───────────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.uiText('Sân khấu Sara cận cảnh'),
                          style: const TextStyle(
                            color: AppColors.ivory,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.uiText(
                            'Khẩu hình 3D & cử chỉ trực tiếp · hoạt động 100% ngoại tuyến',
                          ),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('sara-stage-skin-picker-btn'),
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    tooltip: context.uiText('Đổi diện mạo linh vật'),
                    onPressed: () => showMascotSkinPickerSheet(context),
                    icon: const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppColors.jade,
                    ),
                  ),
                  IconButton(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    tooltip: context.uiText('Đóng'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // ── Sân khấu đôi: Chân dung 2.5D lớn + Mặt cắt lưỡi–răng X-Ray ──
              AppleBentoCard(
                padding: const EdgeInsets.all(14),
                accentTint: AppColors.jade,
                borderRadius: BorderRadius.circular(20),
                child: Column(
                  children: [
                    SaraArticulatoryMotion(
                      coordinator: _coord,
                      rig: activeRig,
                      viseme: activeViseme,
                      articulation: activeMeta,
                      live: isLiveHold,
                      preview: _previewLooping && _manualScrubIndex == null,
                      previewPhonemes: phonemes,
                      previewSpeed: _previewSpeed,
                      onPreviewPhonemeChanged: (index) {
                        if (mounted && _previewPhonemeIndex != index) {
                          setState(() => _previewPhonemeIndex = index);
                        }
                      },
                      builder: (context, displayRig, geometry, pose) =>
                          LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 316 && _showXRay;
                          final mainSize = wide ? 176.0 : 204.0;
                          final portraitWidget = SaraArticulatoryView(
                            key: const Key('sara-live-stage-avatar'),
                            rig: displayRig,
                            geometry: geometry,
                            pose: pose,
                            mode: SaraArticulatoryMode.front,
                            size: mainSize,
                            circularClip: false,
                            borderRadius: BorderRadius.circular(22),
                            showCompanionGestures: true,
                            viseme: activeViseme,
                            articulation: activeMeta,
                          );

                          final xrayCard = Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SaraArticulatoryView(
                                key: const Key('sara-live-stage-xray'),
                                rig: displayRig,
                                geometry: geometry,
                                mode: SaraArticulatoryMode.sagittal,
                                size: 108,
                                circularClip: false,
                                borderRadius: BorderRadius.circular(18),
                                viseme: activeViseme,
                                articulation: activeMeta,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                context.uiText('Lưỡi – răng'),
                                style: const TextStyle(
                                  color: AppColors.jade,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          );

                          if (wide) {
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                portraitWidget,
                                const SizedBox(width: 12),
                                Flexible(child: xrayCard),
                              ],
                            );
                          }
                          return Column(
                            children: [
                              Center(child: portraitWidget),
                              if (_showXRay) ...[
                                const SizedBox(height: 10),
                                xrayCard,
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Nhãn từ / âm vị đang phát trực tiếp + nút bật/tắt X-Ray
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.glassSheet,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.jade.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            _livePhonemeBadgeText(
                              context,
                              phonemes: phonemes,
                              activeIdx: activeIdx,
                            ),
                            style: const TextStyle(
                              color: AppColors.ivory,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        ActionChip(
                          key: const Key('sara-stage-toggle-xray'),
                          visualDensity: VisualDensity.compact,
                          backgroundColor: _showXRay
                              ? AppColors.jade.withValues(alpha: 0.20)
                              : AppColors.glassSheet,
                          side: BorderSide(
                            color: _showXRay
                                ? AppColors.jade
                                : Colors.white.withValues(alpha: 0.18),
                          ),
                          avatar: Icon(
                            Icons.visibility_outlined,
                            size: 15,
                            color: _showXRay ? AppColors.jade : Colors.white70,
                          ),
                          label: Text(
                            context.uiText('Mặt cắt lưỡi – răng'),
                            style: TextStyle(
                              fontSize: 11.5,
                              color:
                                  _showXRay ? AppColors.ivory : Colors.white70,
                            ),
                          ),
                          onPressed: () =>
                              setState(() => _showXRay = !_showXRay),
                        ),
                      ],
                    ),
                    if (phonemes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      PhonemeScrubber(
                        phonemes: phonemes,
                        index: activeIdx.clamp(0, phonemes.length - 1),
                        onChanged: (idx) {
                          setState(() {
                            _previewLooping = false;
                            _manualScrubIndex = idx;
                          });
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // ── Ô câu thử & nút Đọc chuẩn / Đọc chậm soi miệng ─────────
              TextField(
                controller: _textController,
                minLines: 1,
                maxLines: 2,
                onChanged: (_) => setState(() => _manualScrubIndex = null),
                style: const TextStyle(color: AppColors.ivory, fontSize: 13.5),
                decoration: InputDecoration(
                  labelText: context.uiText('Câu luyện khẩu hình'),
                  filled: true,
                  fillColor: AppColors.glassSheet,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final sample in _kSamplePhrases)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: AppColors.glassSheet,
                          label: Text(
                            sample.length > 28
                                ? '${sample.substring(0, 28)}…'
                                : sample,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white70,
                            ),
                          ),
                          onPressed: () {
                            setState(() {
                              _textController.text = sample;
                              _manualScrubIndex = null;
                            });
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const Key('sara-stage-speak-normal'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.jade,
                      foregroundColor: AppColors.glassDeep,
                      minimumSize: const Size(0, AppSpacing.minTouchTarget),
                    ),
                    onPressed: () => _speakSample(speed: 1.0),
                    icon: const Icon(Icons.volume_up_rounded, size: 18),
                    label: Text(
                      context.uiText('Đọc chuẩn 1.0×'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const Key('sara-stage-speak-slow'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.gold,
                      side: BorderSide(
                        color: AppColors.gold.withValues(alpha: 0.65),
                      ),
                      minimumSize: const Size(0, AppSpacing.minTouchTarget),
                    ),
                    onPressed: () => _speakSample(speed: 0.65),
                    icon: const Icon(Icons.slow_motion_video_rounded, size: 18),
                    label: Text(context.uiText('Chậm 0.65× soi miệng')),
                  ),
                  if (isSpeakingLive || _previewLooping)
                    IconButton(
                      key: const Key('sara-stage-stop-btn'),
                      constraints: const BoxConstraints(
                        minWidth: AppSpacing.minTouchTarget,
                        minHeight: AppSpacing.minTouchTarget,
                      ),
                      tooltip: context.uiText('Dừng'),
                      onPressed: _stopAll,
                      icon: const Icon(
                        Icons.stop_circle_outlined,
                        color: AppColors.danger,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),

              // ── Cài đặt nhanh Khung Streamer Cam ngoài màn hình chính ──
              const MascotStreamerCamConfigCard(compact: true),
            ],
          ),
        ),
      ),
    );
  }

  int _activeIndexFromCoord(List<PhonemeViseme> list) {
    if (list.isEmpty || !_coord.isActive) return 0;
    // ADR-0100 D5: ưu tiên chỉ số âm vị chính xác từ coordinator khi cùng câu.
    final exact = _coord.currentPhonemeIndex;
    if (exact != null && exact >= 0 && exact < list.length) return exact;
    if (exact != null) return exact.clamp(0, list.length - 1);
    return 0;
  }

  String _livePhonemeBadgeText(
    BuildContext context, {
    required List<PhonemeViseme> phonemes,
    required int activeIdx,
  }) {
    if (_manualScrubIndex != null && phonemes.isNotEmpty) {
      final p = phonemes[activeIdx.clamp(0, phonemes.length - 1)];
      return '/${p.source}/ · ${p.viseme.jsonValue.toUpperCase()}';
    }
    if (_coord.isActive && _manualScrubIndex == null) {
      final ev = _coord.currentEvent;
      if (ev.viseme == VisemeId.sil) {
        return '[SIL]';
      }
      final word = _coord.currentWord.trim();
      final idx = _coord.currentPhonemeIndex;
      final coordList = _coord.phonemes;
      final ipa = (idx != null && idx >= 0 && idx < coordList.length)
          ? (coordList[idx].ipa ?? coordList[idx].source)
          : (ev.meta?.ipa ?? '');
      final vis = ev.viseme.jsonValue.toUpperCase();
      final core = ipa.isNotEmpty ? '/$ipa/ · $vis' : vis;
      return word.isNotEmpty ? '$word · $core' : core;
    }
    return context.uiText('Chạm thanh âm vị hoặc bấm Đọc để xem khẩu hình');
  }
}

/// Thẻ cấu hình kích thước Khung Streamer Cam (dùng chung trong Live Stage & Cài đặt Shell).
class MascotStreamerCamConfigCard extends StatelessWidget {
  final bool compact;

  const MascotStreamerCamConfigCard({
    super.key,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: MascotStagePreference.instance,
      builder: (context, _) {
        final pref = MascotStagePreference.instance;
        return AppleBentoCard(
          padding: EdgeInsets.all(compact ? 12 : 14),
          accentTint: AppColors.jade,
          borderRadius: BorderRadius.circular(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.picture_in_picture_alt_rounded,
                    color: AppColors.jade,
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.uiText('Khung nhân vật kiểu Streamer'),
                      style: const TextStyle(
                        color: AppColors.ivory,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                context.uiText(
                  'Phóng lớn Sara như cửa sổ bình luận viên góc màn hình; kéo thả sang 4 góc để không che bài học.',
                ),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mode in MascotCamMode.values)
                    ChoiceChip(
                      key: Key('mascot-cam-mode-${mode.id}'),
                      selected: pref.mode == mode,
                      selectedColor: AppColors.jade.withValues(alpha: 0.24),
                      backgroundColor: AppColors.glassSheet,
                      side: BorderSide(
                        color: pref.mode == mode
                            ? AppColors.jade
                            : Colors.white.withValues(alpha: 0.16),
                      ),
                      label: Text(
                        context.uiText(mode.titleVi),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: pref.mode == mode
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: pref.mode == mode
                              ? AppColors.ivory
                              : Colors.white70,
                        ),
                      ),
                      onSelected: (_) => unawaited(pref.setMode(mode)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Material(
                color: Colors.transparent,
                child: SwitchListTile(
                  key: const Key('mascot-cam-auto-expand-switch'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeTrackColor: AppColors.jade,
                  activeThumbColor: AppColors.glassDeep,
                  inactiveThumbColor: AppColors.ivory.withValues(alpha: 0.85),
                  inactiveTrackColor: AppSurfaceTone.base,
                  trackOutlineColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? AppColors.jade
                        : AppColors.borderStrong,
                  ),
                  title: Text(
                    context.uiText('Tự bung khung Streamer khi Sara nói'),
                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    context.uiText(
                      'Bình thường thu gọn thành bong bóng nhỏ; tự mở rộng khi phát giọng đọc rồi thu lại khi dứt câu.',
                    ),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                  value: pref.autoExpandWhenSpeaking,
                  onChanged: (v) =>
                      unawaited(pref.setAutoExpandWhenSpeaking(v)),
                ),
              ),
              if (!compact) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    key: const Key('open-sara-live-stage-btn'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.jade,
                      side: BorderSide(
                        color: AppColors.jade.withValues(alpha: 0.5),
                      ),
                      minimumSize: const Size(0, AppSpacing.minTouchTarget),
                    ),
                    onPressed: () => showSaraLiveStageSheet(context),
                    icon: const Icon(Icons.face_rounded, size: 17),
                    label: Text(context.uiText('Sân khấu Sara cận cảnh')),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

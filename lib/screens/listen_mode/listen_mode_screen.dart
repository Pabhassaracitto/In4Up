// lib/screens/listen_mode/listen_mode_screen.dart
// in4up – Listen Mode (v11 LRC Fix)
//
// CHANGELOG v11:
//   1. Double-tap: không ẩn waveform (sửa ở rolling_waveform_view.dart)
//   2. LRC display: widget lyrics đơn giản, nằm ngay dưới waveform, không overflow
//   3. Zoom controls: giữ nguyên auto-hide từ v10

import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart' as material;
// hide RepeatMode: Flutter widgets cũng export `RepeatMode`
// (repeating_animation_builder.dart) — model lặp của task dùng tên đó.
import 'package:in4up/core/language/localized_material.dart' hide RepeatMode;
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:in4up_stt/models/stt_config.dart';
import 'package:in4up_stt/models/stt_model_info.dart';
import 'package:in4up_stt/stt_service_facade.dart';
// PSRC-266 — danh sách ngôn ngữ Whisper cho "Tạo lời" phát sinh từ engine.
import 'package:in4up_stt/utils/whisper_language.dart';
import 'package:in4up_stt/diarization/speaker_sidecar.dart';
// PARAKEET-002 — chip "Offline (sherpa)" cần danh sách model offline đã cài.
import 'package:in4up_stt/sherpa_model_manager.dart';
import 'package:in4up_stt/stt_engine_sherpa.dart' show SherpaModelPaths;
// AUDIT-1.21.0 #7 — preflight model offline trước khi cho «Tạo lời thoại».
import '../../services/offline_model_gate.dart';
import 'package:in4up_stt/models/content_id.dart';
import 'package:provider/provider.dart';
import 'package:in4up/screens/understand_mode/understand_provider.dart';
import 'package:in4up/providers/karaoke_settings_provider.dart';
import 'package:in4up/widgets/karaoke_transcript_view.dart';
import 'package:in4up/widgets/karaoke_settings_sheet.dart';
import 'package:in4up/widgets/lrc_editor_panel.dart';

import '../../models/repeat_mode.dart';
import '../../models/waveform_data.dart';
import '../../providers/locale_provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/soundlist_provider.dart';
import '../../providers/text_provider.dart';
import 'listen_mode_control_widgets.dart';
import '../../providers/waveform_provider.dart';
import '../../utils/safe_set_state.dart';
import '../../widgets/ab_loop_controls.dart';
import '../../widgets/loop_count_chips.dart';
import '../../widgets/sound_mark_edit_sheet.dart';
import '../../widgets/speed_control.dart';
import '../listen_mode/controllers/rolling_waveform_controller.dart';
import '../listen_mode/widgets/rolling_waveform_view.dart';
import '../listen_mode/widgets/rolling_waveform_painter.dart';
import '../understand_mode/services/lrc_translation_resolver.dart';
import 'widgets/generate_lrc_actions.dart';
import 'widgets/legacy_audio_data_button.dart';
import 'widgets/listen_library_screen.dart';
import 'widgets/listen_live_offline_mic.dart';
import 'widgets/playback_queue_sheet.dart';
import 'widgets/quick_audio_sheet.dart';
import 'widgets/soundlist_panel.dart';
import '../../features/voice_command/voice_command_service.dart';
import '../../features/voice_command/voice_command_parser.dart';
import '../../features/voice_command/voice_command_localizations.dart';
import '../../core/theme/tab_palette.dart';
enum _InlinePanel { repeat, speed, sleep, ab }

double _inlinePanelMaxHeight(double viewportHeight) {
  final factor = viewportHeight < 600
      ? 0.26
      : viewportHeight < 800
          ? 0.28
          : 0.30;
  return (viewportHeight * factor).clamp(104.0, 280.0);
}

class ListenModeScreen extends StatefulWidget {
  const ListenModeScreen({super.key});

  @override
  State<ListenModeScreen> createState() => _ListenModeScreenState();
}

class _ListenModeScreenState extends State<ListenModeScreen>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        SafeSetStateMixin {
  late RollingWaveformController _waveformController;
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  final DraggableScrollableController _aiSheetController =
      DraggableScrollableController();

  String? _lastSyncedPath;
  String? _visibleAudioPath;
  PlayerProvider? _playerProvider;
  WaveformProvider? _waveformProvider;
  SoundlistProvider? _soundlistProvider;
  // LISTEN-LRC-001: stored ref — listeners/dispose must NOT use
  // context.read (stale context after rebuild/dispose).
  UnderstandProvider? _understandProvider;
  bool _prevAutoTocRunning = false;

  bool _isUserSeeking = false;
  bool _isCurrentRoute = true;
  late final VoiceCommandService _voiceCommandService;
  bool _voiceListening = false;
  String _lastVoiceText = '';

  // ★ LRC state - curtain style
  bool _showLrcOnMain = false;
  bool _lrcHiddenByUser = false;
  Map<String, int> _speakerColorMap = const {};
  double _lrcHeight = 220.0; // current curtain height - responsive, smaller default for SE
  static const double _lrcMinHeight = 64.0; // when collapsed, show handle
  static const double _lrcDefaultHeight = 220.0;

  // LISTEN-630-01: panel inline (AB loop / tốc độ / AI) đang mở —
  // rèm LRC phải nhường chỗ để không bottom overflow che thanh điều hướng
  bool _inlinePanelOpen = false;

  // The shared transcript view owns its item scrolling and user-drag grace.
  bool _autoScroll = true;

  bool _sheetOpen = false;
  bool _aiSheetOpen = false;
  bool _aiSheetClosing = false;
  bool _listenersSetup = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _waveformController = RollingWaveformController();
    _voiceCommandService = VoiceCommandService();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _setupListeners();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? false;

    if (_isCurrentRoute && !_listenersSetup) {
      _setupListeners();
    }
    if (_isCurrentRoute && _listenersSetup) {
      _forceReloadWaveformIfNeeded();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {}

  /// Theo dõi job "Tự tạo mục lục" chạy nền → snackbar khi hoàn tất.
  void _onSoundlistChange() {
    final soundlist = _soundlistProvider;
    if (soundlist == null || !mounted) return;
    final running = soundlist.autoTocRunning;
    final wasRunning = _prevAutoTocRunning;
    _prevAutoTocRunning = running;
    if (!wasRunning || running) return;
    // LISTEN-LRC-001: snackbar must not run while the messenger is building.
    runPostFrame(() {
      final err = soundlist.autoTocError;
      final result = soundlist.lastAutoTocResult;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      if (err != null) {
        messenger.showSnackBar(SnackBar(
          content: Text(context.uiText('⚠️ Không tạo được mục lục: $err')),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 170),
          backgroundColor: AppColors.danger,
        ));
      } else if (result != null && result.chapters.isNotEmpty) {
        messenger.showSnackBar(SnackBar(
          content: Text(context.uiText(
              '✅ Đã tạo ${result.chapters.length} mục lục'
              '${result.usedWhisper ? ' (Whisper tự đặt tên)' : ''}')),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 170),
          backgroundColor: TabPalette.listen.color,
        ));
      } else {
        messenger.showSnackBar(SnackBar(
          content: Text(context.uiText(
              '⚠️ Không tạo được mục lục (không rõ nguyên nhân)')),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.danger,
        ));
      }
    });
  }

  void _setupListeners() {
    if (_listenersSetup) return;

    final player = context.read<PlayerProvider>();
    final waveform = context.read<WaveformProvider>();
    final understand = context.read<UnderstandProvider>();
    final soundlist = context.read<SoundlistProvider>();

    _playerProvider = player;
    _waveformProvider = waveform;
    _visibleAudioPath = player.currentSongPath;
    _soundlistProvider = soundlist;
    _understandProvider = understand;

    player.addListener(_onPlayerChange);
    waveform.addListener(_onWaveformChange);
    understand.addListener(_onUnderstandChange);
    soundlist.addListener(_onSoundlistChange);

    _listenersSetup = true;

    // Lyrics may already be in memory (including a partial AI result) even
    // before an LRC path is persisted and while the player is paused.
    if (understand.lrcLines.isNotEmpty) _showLrcOnMain = true;
    if (player.lastGeneratedLrcPath != null) {
      _loadLrcFile(player.lastGeneratedLrcPath!);
    }

    _forceReloadWaveformIfNeeded();
  }

  void _forceReloadWaveformIfNeeded() {
    final player = _playerProvider;
    final waveform = _waveformProvider;
    if (player == null || waveform == null) return;

    // FIX OOM v4: neu dang transcribe thi KHONG reload waveform de tranh double FFmpeg + ExoPlayer ton RAM
    try {
      if (player.isGeneratingLrc) {
        debugPrint('⏭️ Skip waveform reload during transcription to save RAM');
        return;
      }
    } catch (_) {}

    final currentPath = player.currentSongPath;
    if (currentPath == null) return;

    final normalizedCurrent = _normalizePath(currentPath);
    final normalizedLoaded = _normalizePath(waveform.currentFilePath ?? '');

    final needsLoad = normalizedCurrent != normalizedLoaded ||
        waveform.waveformData.isEmpty ||
        _lastSyncedPath != currentPath;

    if (needsLoad && !waveform.isLoading) {
      debugPrint('🔄 Force loading waveform for: $currentPath');
      waveform.loadWaveform(currentPath, player.state.duration);

      // ★ FIX 1: Retry chain — 500ms, 1500ms, 3000ms
      _retryWaveformLoad(currentPath, 500);
      _retryWaveformLoad(currentPath, 1500);
      _retryWaveformLoad(currentPath, 3000);
    }

    // Sync data nếu đã có
    if (waveform.waveformData.isNotEmpty &&
        normalizedCurrent == normalizedLoaded) {
      _waveformController.setWaveformData(WaveformData(
        samples: waveform.displayWaveform,
        duration: player.state.duration,
      ));
      _lastSyncedPath = currentPath;
    }
  }

  void _retryWaveformLoad(String path, int delayMs) {
    Future.delayed(Duration(milliseconds: delayMs), () {
      if (!mounted) return;
      final p = _playerProvider;
      final w = _waveformProvider;
      if (p == null || w == null) return;
      // Chỉ retry nếu vẫn cùng bài và chưa có data
      if (p.currentSongPath == path &&
          (w.waveformData.isEmpty || _lastSyncedPath != path) &&
          !w.isLoading) {
        final duration = p.state.duration;
        if (duration > Duration.zero) {
          debugPrint('🔄 Retry waveform load (${delayMs}ms): $path');
          w.loadWaveform(path, duration);
        }
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _playerProvider?.removeListener(_onPlayerChange);
    _waveformProvider?.removeListener(_onWaveformChange);
    _soundlistProvider?.removeListener(_onSoundlistChange);
    // LISTEN-LRC-001: stored ref — never context.read() during dispose
    // (stale context → framework assertion).
    _understandProvider?.removeListener(_onUnderstandChange);
    // FIX (Nghe→Viết màn đỏ): dispose TRƯỚC — setWaveformData sau dispose
    // là no-op nhờ guard _disposed của controller. Gọi setWaveformData
    // TRƯỚC dispose (như cũ) = notifyListeners() giữa pha unmount →
    // AnimatedBuilder còn sống gọi setState during build → màn đỏ vài giây.
    _waveformController.dispose();
    _voiceCommandService.dispose();
    _sheetController.dispose();
    _aiSheetController.dispose();
    _listenersSetup = false;
    super.dispose();
  }

  String _normalizePath(String path) {
    try {
      return Uri.decodeFull(path.replaceAll("\\", "/").toLowerCase().trim());
    } catch (_) {
      // Fallback khi path chứa ký tự % không hợp lệ (ví dụ file .m4a có ’ hoặc %)
      return path.replaceAll("\\", "/").toLowerCase().trim();
    }
  }

  void _onPlayerChange() {
    if (!mounted) return;

    final player = _playerProvider;
    final waveform = _waveformProvider;
    if (player == null || waveform == null) return;

    final currentPath = player.currentSongPath;
    final audioChanged = (_visibleAudioPath == null) != (currentPath == null) ||
        (_visibleAudioPath != null &&
            currentPath != null &&
            _normalizePath(_visibleAudioPath!) != _normalizePath(currentPath));
    if (audioChanged) {
      _visibleAudioPath = currentPath;
      // Dispose the old editor/panel state together with its transcript. This
      // prevents an old AI editor from applying audio A's text to audio B.
      // LISTEN-LRC-001: deferred when this tick lands mid-build.
      safeSetState(() {
        _showLrcOnMain = false;
        _lrcHiddenByUser = false;
        _lrcHeight = _lrcDefaultHeight;
        _inlinePanelOpen = false;
        _aiSheetOpen = false;
        _aiSheetClosing = false;
      });
    }

    if (_isUserSeeking || currentPath == null) return;
    if (player.isGeneratingLrc) return; // FIX OOM v4: skip reload during transcription

    final normalizedCurrent = _normalizePath(currentPath);
    final normalizedLoaded = _normalizePath(waveform.currentFilePath ?? '');

    // ★ FIX 1: Reload khi path khác, HOẶC khi duration thay đổi (file vừa load xong)
    final needsReload = normalizedCurrent != normalizedLoaded ||
        (waveform.waveformData.isEmpty &&
            !waveform.isLoading &&
            player.state.duration > Duration.zero) ||
        // ★ THÊM: Reload nếu duration đã có nhưng waveform load lần trước với duration=0
        (waveform.waveformData.isNotEmpty &&
            waveform.audioDuration == Duration.zero &&
            player.state.duration > Duration.zero);

    if (needsReload) {
      debugPrint('🔄 Triggering waveform reload: path=$normalizedCurrent');
      waveform.loadWaveform(currentPath, player.state.duration);
    }

    if (player.isPlaying) {
      _waveformController.updatePosition(player.state.position);
    }
    _syncLoopRegions(player);

  }

  void _syncLoopRegions(PlayerProvider player) {
    if (player.loopStart != null && player.loopEnd != null) {
      final regions = _waveformController.loopRegions;
      if (regions.isEmpty ||
          regions.first.start != player.loopStart ||
          regions.first.end != player.loopEnd) {
        _waveformController.clearLoopRegions();
        _waveformController.addLoopRegion(
            LoopRegion(start: player.loopStart!, end: player.loopEnd!));
      }
    } else if (_waveformController.loopRegions.isNotEmpty) {
      _waveformController.clearLoopRegions();
    }
  }

  void _onWaveformChange() {
    if (!mounted) return;

    final player = _playerProvider;
    final waveform = _waveformProvider;
    if (player == null || waveform == null) return;

    if (player.currentSongPath != null &&
        waveform.waveformData.isNotEmpty &&
        _normalizePath(waveform.currentFilePath ?? '') ==
            _normalizePath(player.currentSongPath!)) {
      _waveformController.setWaveformData(WaveformData(
        samples: waveform.displayWaveform,
        duration: player.state.duration,
      ));
      _lastSyncedPath = player.currentSongPath;
    }
  }

  void _onUnderstandChange() {
    if (!mounted) return;

    // LISTEN-LRC-001: stored ref (no context.read); the whole effect is
    // deferred when this notify lands mid-build (cached-LRC auto-load
    // completing while loadSong's rebuild is still in flight).
    final understand = _understandProvider;
    if (understand == null) return;

    void apply() {
      if (!mounted) return;
      final hasLrcLines = understand.lrcLines.isNotEmpty;

      // A new transcript opens automatically, but ordinary word/position
      // updates must not reopen a panel that the user deliberately hid.
      if (!hasLrcLines) _lrcHiddenByUser = false;
      if (hasLrcLines && !_showLrcOnMain && !_lrcHiddenByUser) {
        safeSetState(() {
          _showLrcOnMain = true;
        });
      } else if (!hasLrcLines && _showLrcOnMain) {
        // Đã đổi bài / clear → ẩn panel lyrics cũ đi, tránh giữ chữ bài cũ.
        safeSetState(() {
          _showLrcOnMain = false;
        });
      }

    }

    if (listenShouldDeferSetState()) {
      runPostFrame(apply);
    } else {
      apply();
    }
  }

  // ★ Load LRC file và parse thành danh sách dòng text
  Future<void> _loadLrcFile(String lrcPath) async {
    final sourceAtStart = _playerProvider?.currentSongPath;
    try {
      final file = File(lrcPath);
      if (!await file.exists()) return;

      final content = await file.readAsString();
      final lines = <String>[];
      final segments = <WaveformSegmentRef>[];

      for (final line in content.split('\n')) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;

        // Parse LRC format: [mm:ss.xx] text
        final match =
            RegExp(r'^\[(\d+):(\d{2})\.(\d{2,3})\](.*)$').firstMatch(trimmed);
        if (match != null) {
          final text = (match.group(4) ?? '')
              .replaceAll(RegExp(r'<\d+:\d{2}\.\d{2,3}>'), '')
              .trim();
          if (text.isNotEmpty) {
            lines.add(text);
            final min = int.parse(match.group(1)!);
            final sec = int.parse(match.group(2)!);
            final fraction = match.group(3)!;
            final ms = min * 60000 + sec * 1000 +
                int.parse(fraction) * (fraction.length == 2 ? 10 : 1);
            segments.add(WaveformSegmentRef(
              uid: '',
              joinKey: ContentId.joinKey(startMs: ms, text: text),
              startMs: ms,
              endSeconds: (ms + 3000) / 1000.0,
            ));
          }
        } else if (!trimmed.startsWith('[')) {
          // Plain text line
          lines.add(trimmed);
        }
      }

      final speakerMap = await SpeakerSidecar.loadSpeakerMap(lrcPath);
      if (mounted && lines.isNotEmpty &&
          sourceAtStart == _playerProvider?.currentSongPath &&
          lrcPath == _playerProvider?.lastGeneratedLrcPath) {
        setState(() {
          _speakerColorMap = speakerMap;
          if (!_lrcHiddenByUser) _showLrcOnMain = true;
        });
        final data = _waveformController.waveformData;
        if (data != null && segments.isNotEmpty) {
          _waveformController.setWaveformData(data.withSegments(segments));
        }
      }
    } catch (e) {
      debugPrint('Error loading LRC: $e');
    }
  }

  Widget _buildSpeakerLegend() {
    final speakers = _speakerColorMap.values.where((id) => id > 0).toSet().toList()
      ..sort();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.55),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: speakers.map((id) => Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(
                color: kSpeakerColors[id], shape: BoxShape.circle,
              )),
              const SizedBox(width: 4),
              Text(context.uiText('Người $id'), style: const TextStyle(color: Colors.white, fontSize: 11)),
            ]),
          )).toList(),
        ),
      ),
    );
  }

  Widget _buildVoiceCommandButton() {
    final locale = context.read<LocaleProvider>().locale?.languageCode ?? 'vi';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ElevatedButton.icon(
          onPressed: _voiceListening ? null : _startVoiceCommands,
          icon: Icon(_voiceListening ? Icons.mic : Icons.mic_none, size: 14),
          label: Text(
            _voiceListening
                ? voiceCommandLabel(locale, 'listening')
                : 'Voice commands',
            style: const TextStyle(fontSize: 11),
          ),
        ),
        if (_lastVoiceText.isNotEmpty) ...[
          const SizedBox(width: 6),
          Text(
            context.uiText('${voiceCommandLabel(locale, 'received')}: $_lastVoiceText'),
            style: const TextStyle(color: Colors.white, fontSize: 11),
          ),
        ],
      ],
    );
  }

  void _openSheet() {
    setState(() => _sheetOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_sheetController.isAttached) {
        _sheetController.animateTo(0.55,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  void _closeSheet() {
    if (_sheetController.isAttached) {
      _sheetController.animateTo(0.0,
          duration: const Duration(milliseconds: 250), curve: Curves.easeIn);
    }
    Future.delayed(const Duration(milliseconds: 280), () {
      if (mounted) setState(() => _sheetOpen = false);
    });
  }

  void _openAiSheet() {
    if (_aiSheetOpen) return;
    setState(() {
      _aiSheetOpen = true;
      _aiSheetClosing = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_aiSheetController.isAttached) return;
      _aiSheetController.jumpTo(0.55);
    });
  }

  void _closeAiSheet({bool animate = true}) {
    if (!_aiSheetOpen || _aiSheetClosing) return;
    _aiSheetClosing = true;

    if (animate && _aiSheetController.isAttached) {
      _aiSheetController
          .animateTo(
            0.0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInCubic,
          )
          .whenComplete(() {
        if (!mounted) return;
        setState(() {
          _aiSheetOpen = false;
          _aiSheetClosing = false;
        });
      });
      return;
    }

    setState(() {
      _aiSheetOpen = false;
      _aiSheetClosing = false;
    });
  }

  void _toggleAiSheet(bool open) {
    if (open) {
      _openAiSheet();
    } else {
      _closeAiSheet();
    }
  }

  void _handleLrcGenerated() {
    if (!mounted) return;
    setState(() {
      _showLrcOnMain = true;
      _lrcHiddenByUser = false;
      // Builder clamps this sentinel to the exact local maximum, so the LRC
      // curtain touches the waveform regardless of device/shell height.
      _lrcHeight = double.maxFinite;
    });

    // Generation can start from either transcript sheet. Close that overlay
    // after success so the newly expanded main lyrics curtain is actually
    // visible without requiring the user to dismiss/drag the sheet manually.
    if (_aiSheetOpen) _closeAiSheet();
    if (_sheetOpen) _closeSheet();
  }

  void _showWaveformActionSheet(Duration position) {
    final player = _playerProvider;
    if (player == null) return;
    final hasA = player.pendingLoopA != null;

    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 4),
            child: Container(
              width: 36,
              height: 3,
              decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: Row(children: [
              const Text('📍', style: TextStyle(fontSize: 16)),
              const SizedBox(width: 8),
              Text(context.uiText('Tại ${_fmtDuration(position)}'),
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
          const Divider(color: Colors.white12, height: 16),
          ListTile(
            dense: true,
            leading: const Text('🅰️', style: TextStyle(fontSize: 18)),
            title: const Text('Đặt điểm A',
                style: TextStyle(color: Colors.white, fontSize: 14)),
            onTap: () {
              Navigator.pop(ctx);
              player.setLoopPointA(position);
              HapticFeedback.selectionClick();
              _showSnack('✅ Điểm A tại ${_fmtDuration(position)}');
            },
          ),
          ListTile(
            dense: true,
            leading: const Text('🅱️', style: TextStyle(fontSize: 18)),
            title: Text('Đặt điểm B',
                style: TextStyle(
                    color: hasA ? Colors.white : Colors.grey[600],
                    fontSize: 14)),
            subtitle: hasA
                ? null
                : Text('Cần đặt điểm A trước',
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
            enabled: hasA,
            onTap: hasA
                ? () {
                    Navigator.pop(ctx);
                    player.setLoopPointB(position);
                    HapticFeedback.mediumImpact();
                    _showSnack('✅ Vùng lặp A→B đã tạo');
                  }
                : null,
          ),
          ListTile(
            dense: true,
            leading:
                Icon(Icons.my_location, color: Colors.blue.shade300, size: 20),
            title: const Text('Nhảy đến đây',
                style: TextStyle(color: Colors.white, fontSize: 14)),
            onTap: () {
              Navigator.pop(ctx);
              player.seek(position);
              HapticFeedback.lightImpact();
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(context.uiText(message)),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 170),
          backgroundColor: TabPalette.listen.color,
          duration: const Duration(milliseconds: 1200),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
  }

  String _fmtDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _startVoiceCommands() async {
    if (_voiceListening) return;
    final locale = context.read<LocaleProvider>().locale?.languageCode ?? 'vi';

    try {
      final status = await Permission.microphone.status;
      if (!status.isGranted) {
        final result = await Permission.microphone.request();
        if (!result.isGranted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(voiceCommandLabel(locale, 'permissionDenied'))),
            );
          }
          return;
        }
      }
    } catch (e) {
      debugPrint('⚠️ VoiceCommands mic permission check exception: $e');
    }

    setState(() => _voiceListening = true);
    final player = context.read<PlayerProvider>();
    final sttLang = locale == 'vi' ? 'vi-VN' : 'en-US';

    final started = await _voiceCommandService.start(
      language: sttLang,
      onPartial: (text) { if (mounted) setState(() => _lastVoiceText = text); },
      onCommand: (command) async {
        switch (command.type) {
          case VoiceCommandType.play:
          case VoiceCommandType.pause: await player.togglePlayPause(); break;
          case VoiceCommandType.next: player.playNextSegment(); break;
          case VoiceCommandType.previous: await player.playPreviousSegment(); break;
          case VoiceCommandType.faster: await player.increaseSpeed(); break;
          case VoiceCommandType.slower: await player.decreaseSpeed(); break;
          case VoiceCommandType.toggleLyrics:
            if (mounted) setState(() {
              _showLrcOnMain = !_showLrcOnMain;
              _lrcHiddenByUser = !_showLrcOnMain;
            });
            break;
          case VoiceCommandType.translate: break;
        }
      },
    );
    if (!started && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(voiceCommandLabel(locale, 'noModel'))),
      );
    }
    if (mounted) setState(() => _voiceListening = false);
  }

  @override
  Widget build(BuildContext context) {
    return Selector<PlayerProvider, String?>(
      selector: (_, p) => p.currentSongPath,
      builder: (context, currentPath, _) {
        final player = context.read<PlayerProvider>();
        if (currentPath == null) {
          return Stack(
            children: [
              const ListenLibraryScreen(),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Consumer<PlayerProvider>(builder: (context, player, _) {
                  if (!player.isQueueLoading) return const SizedBox.shrink();
                  return Semantics(
                    label: context.uiText('Đang tải bài'),
                    liveRegion: true,
                    child: const LinearProgressIndicator(),
                  );
                }),
              ),
            ],
          );
        }

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _forceReloadWaveformIfNeeded();
        });

        return SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, listenConstraints) {
              final listenViewportH = listenConstraints.maxHeight;
              return Stack(
                children: [
              Column(
                children: [
                  // Song info
                  _SongInfoBar(
                    player: player,
                    onTitleTap: () => QuickAudioSheet.show(context),
                  ),

                  // ★ Waveform — chiếm phần còn lại, khi LRC mở thì tự thu nhỏ
                  Expanded(
                    child: _buildWaveform(player),
                  ),

                  // ★ LRC CURTAIN: kéo được như rèm, chạm chân sóng, ẩn hiện linh hoạt
                  // Thay vì Flexible cố định, dùng Container với _lrcHeight có thể kéo
                  if (_showLrcOnMain)
                    Consumer<UnderstandProvider>(
                      builder: (context, understand, _) {
                        final hasLines = understand.lrcLines.isNotEmpty;
                        // LISTEN-630-01: budget chiều cao rèm LRC = màn hình
                        // trừ (song info + controls + panel inline đang mở +
                        // bottom padding + waveform tối thiểu) — hết bottom
                        // overflow che thanh điều hướng khi bật lặp AB.
                        // Dùng đúng chiều cao viewport của tab Nghe, không dùng
                        // MediaQuery toàn màn hình (bao gồm app bar + bottom
                        // navigation). Sai lệch đó chính là nguồn overflow ~126px.
                        // Design 3 (không gian sóng): sàn waveformMin=64 giữ
                        // cho kéo trần rèm; khi rèm MỞ, sóng còn bị gói gọn
                        // tối đa waveformOpenH=112 — phần dư chuyển cho lời.
                        final bottomPad =
                            MediaQuery.of(context).padding.bottom + 4;
                        const controlsBase = 178.0;
                        const waveformMin = 64.0;
                        const songInfoH = 68.0;
                        final panelReserve = _inlinePanelOpen
                            ? _inlinePanelMaxHeight(listenViewportH) + 14
                            : 0.0;
                        final maxH = (listenViewportH -
                                songInfoH -
                                controlsBase -
                                panelReserve -
                                bottomPad -
                                waveformMin)
                            .clamp(_lrcMinHeight, 650.0);
                        // LISTEN-LRC-001: never mutate _lrcHeight during build —
                        // render from a clamped local and normalize post-frame.
                        var displayHeight = _lrcHeight;
                        if (displayHeight.isInfinite ||
                            displayHeight > maxH) {
                          displayHeight = maxH;
                        }
                        if (displayHeight < _lrcMinHeight) {
                          displayHeight = _lrcMinHeight;
                        }
                        if (displayHeight != _lrcHeight) {
                          final normalized = displayHeight;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && _lrcHeight != normalized) {
                              setState(() => _lrcHeight = normalized);
                            }
                          });
                        }
                        // Design 3 (không gian sóng): khi rèm LRC mở, thanh
                        // sóng gói gọn tối đa waveformOpenH — phần dư chuyển
                        // cho lời phụ đề (mặc định _lrcHeight=220 vẫn là "cửa
                        // số" thô; giá trị render luôn ≥ openFloor). Sóng tự
                        // lấp đầy vùng còn lại nhờ RollingWaveformView co theo
                        // constraint, không còn khoảng chết trên máy cao.
                        // Sàn 64 (waveformMin ở maxH) vẫn giữ cho kéo trần.
                        const waveformOpenH = 112.0;
                        final openFloor = (listenViewportH -
                                songInfoH -
                                controlsBase -
                                panelReserve -
                                bottomPad -
                                waveformOpenH)
                            .clamp(_lrcMinHeight, maxH);
                        if (displayHeight < openFloor) {
                          displayHeight = openFloor;
                        }
                        final compactCurtain = displayHeight < 150;

                        if (!hasLines) {
                          return Container(
                            height: 120,
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.textMuted,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Center(
                              child: Text(
                                "Chưa có nội dung\nHãy tạo LRC từ STT",
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.grey),
                              ),
                            ),
                          );
                        }

                        return Container(
                          height: displayHeight,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF121212),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: Colors.white.withValues(alpha: 0.06)),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 12,
                                offset: const Offset(0, -2),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              // Drag handle - curtain: kéo như rèm
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onVerticalDragStart: (d) {},
                                onVerticalDragUpdate: (d) {
                                  // Kéo lên => tăng height, kéo xuống => giảm
                                  // Dùng delta.dy: kéo lên delta âm, nên -delta => tăng
                                  final delta = -d.delta.dy;
                                  setState(() {
                                    _lrcHeight = (_lrcHeight + delta)
                                        .clamp(_lrcMinHeight, maxH);
                                  });
                                },
                                onVerticalDragEnd: (d) {
                                  final velocity = d.primaryVelocity ?? 0;
                                  // Vuốt xuống nhanh (velocity >0) -> ẩn
                                  if (velocity > 700) {
                                    setState(() {
                                      _showLrcOnMain = false;
                                      _lrcHiddenByUser = true;
                                      _lrcHeight = _lrcDefaultHeight;
                                    });
                                    HapticFeedback.mediumImpact();
                                  } else if (_lrcHeight < 96) {
                                    // Kéo thấp quá -> ẩn
                                    setState(() {
                                      _showLrcOnMain = false;
                                      _lrcHiddenByUser = true;
                                      _lrcHeight = _lrcDefaultHeight;
                                    });
                                    HapticFeedback.lightImpact();
                                  } else if (_lrcHeight < 180) {
                                    // Snap về min
                                    setState(() {
                                      _lrcHeight = _lrcMinHeight + 32;
                                    });
                                  }
                                },
                                onTap: () {
                                  // Tap handle để toggle full / default
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    if (_lrcHeight < maxH * 0.85) {
                                      _lrcHeight = maxH;
                                    } else {
                                      _lrcHeight = _lrcDefaultHeight;
                                    }
                                  });
                                },
                                child: Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.symmetric(
                                    vertical: compactCurtain ? 4 : 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white
                                        .withValues(alpha: 0.03),
                                    borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(14)),
                                  ),
                                  child: Center(
                                    child: Container(
                                      width: 38,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: Colors.white24,
                                        borderRadius:
                                            BorderRadius.circular(3),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              // Header với title + actions
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: compactCurtain ? 1 : 5,
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                        color: Colors.white
                                            .withValues(alpha: 0.06)),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.lyrics_outlined,
                                        size: 14,
                                        color: TabPalette.listen.color),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        context.uiText("LRC ${understand.lrcLines.length} dòng"),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const Spacer(),
                                    // Auto-scroll toggle compact
                                    Semantics(
                                      button: true,
                                      toggled: _autoScroll,
                                      label: context.uiText('Tự cuộn lời'),
                                      child: GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          _autoScroll = !_autoScroll;
                                        });
                                        HapticFeedback.selectionClick();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: _autoScroll
                                              ? AppColors.success
                                                  .withValues(alpha: 0.15)
                                              : Colors.white
                                                  .withValues(alpha: 0.05),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              _autoScroll
                                                  ? Icons.auto_awesome_mosaic
                                                  : Icons
                                                      .auto_awesome_mosaic_outlined,
                                              size: 10,
                                              color: _autoScroll
                                                  ? AppColors.success
                                                  : Colors.grey,
                                            ),
                                            const SizedBox(width: 2),
                                            Text(
                                              _autoScroll ? "Auto" : "Off",
                                              style: TextStyle(
                                                color: _autoScroll
                                                    ? AppColors.success
                                                    : Colors.grey,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    ),
                                    const SizedBox(width: 4),
                                    _LrcIconBtn(
                                      icon: Icons.auto_fix_high_rounded,
                                      tooltip: context.uiText('AI & sửa lời'),
                                      onTap: () => _toggleAiSheet(true),
                                    ),
                                    _LrcIconBtn(
                                      icon: Icons.tune,
                                      tooltip: context.uiText('Tuỳ chỉnh'),
                                      onTap: () =>
                                          KaraokeSettingsSheet.show(context),
                                    ),
                                    _LrcIconBtn(
                                      icon: Icons.close_fullscreen_rounded,
                                      tooltip: context.uiText('Thu nhỏ'),
                                      onTap: () {
                                        setState(() {
                                          if (_lrcHeight > 140) {
                                            _lrcHeight = 140;
                                          } else {
                                            _showLrcOnMain = false;
                                            _lrcHiddenByUser = true;
                                            _lrcHeight = _lrcDefaultHeight;
                                          }
                                        });
                                      },
                                    ),
                                    _LrcIconBtn(
                                      icon: Icons.close,
                                      tooltip: context.uiText('Ẩn'),
                                      onTap: () => setState(() {
                                        _showLrcOnMain = false;
                                        _lrcHiddenByUser = true;
                                        _lrcHeight = _lrcDefaultHeight;
                                      }),
                                    ),
                                  ],
                                ),
                              ),
                              // Same measured, virtualized transcript as tab Hiểu.
                              Expanded(
                                child: Consumer<KaraokeSettingsProvider>(
                                  builder: (context, karaoke, _) =>
                                      KaraokeTranscriptView(
                                    key: const ValueKey('listen-karaoke-view'),
                                    lines: understand.lrcLines,
                                    currentLineIndex: understand.currentLineIndex,
                                    currentWordIndex: understand.currentWordIndex,
                                    wordsForLine: understand.wordsForLine,
                                    style: karaoke.style,
                                    autoFollow: _autoScroll,
                                    compact: true,
                                    // THƯ-53: nguồn thời gian của hiệu ứng là
                                    // vị trí phát thật (đã cập nhật bởi
                                    // PlayerProvider → UnderstandProvider);
                                    // trạng thái phát là tín hiệu THẬT để pause
                                    // là đứng yên (không suy từ mẫu vị trí).
                                    // Chế độ hiệu ứng đọc từ `karaoke.style`.
                                    positionOf: () => understand.position,
                                    playingOf: () => understand.isPlaying,
                                    playbackSignal: understand,
                                    translationForLine: (line) => resolveLrcTranslation(
                                      context.read<TextProvider>().lines,
                                      line.text,
                                    ),
                                    onLineTap: (line) {
                                      context.read<PlayerProvider>().seek(line.timestamp);
                                      HapticFeedback.selectionClick();
                                    },
                                    // THƯ-53 (HUB rà 2027-01-02): "đường seek
                                    // giữa" + nút phát dòng nằm ngang đường đó.
                                    // Một hành động DUY NHẤT `seekAndPlay` để
                                    // pause/đổi bài chen giữa không bị lời gọi
                                    // `play()` cũ ghi đè. Không tự seek khi
                                    // cuộn; nút "về dòng đang phát" chỉ hiện
                                    // khi người dùng đã tắt bám dòng.
                                    centerSeekEnabled: true,
                                    showReturnToCurrent: true,
                                    onCenterSeek: (line) {
                                      context
                                          .read<PlayerProvider>()
                                          .seekAndPlay(line.timestamp);
                                    },
                                    onLineLongPress: (line) {
                                      Clipboard.setData(ClipboardData(text: line.text));
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Đã copy lời thoại'),
                                          duration: Duration(seconds: 1),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              // Leave the short panel's space to the lyric.
                              if (!compactCurtain) Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Text(
                                  "Vuốt xuống để ẩn • Nhấn dòng để nhảy tới",
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 11,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  // Khi ẩn nhưng vẫn có LRC -> thanh mảnh Apple Podcasts để kéo lên lại
                  Consumer<UnderstandProvider>(
                    builder: (context, understand, _) {
                      if (_showLrcOnMain) return const SizedBox.shrink();
                      if (understand.lrcLines.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _showLrcOnMain = true;
                            _lrcHiddenByUser = false;
                            _lrcHeight = _lrcDefaultHeight;
                          }),
                          onVerticalDragUpdate: (d) {
                            if (d.delta.dy < -6) {
                              setState(() {
                                _showLrcOnMain = true;
                                _lrcHiddenByUser = false;
                              });
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.lyrics_outlined,
                                    size: 14, color: Color(0xFF8B83FF)),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    context.uiText(
                                        'Lời thoại (${understand.lrcLines.length})'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.keyboard_arrow_up_rounded,
                                    size: 16, color: Color(0xFF8B83FF)),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),

                  // Controls
                  Consumer2<PlayerProvider, UnderstandProvider>(
                    builder: (_, p, understand, __) => _CorePlayerControls(
                      key: ValueKey('listen-controls-${p.currentSongPath}'),
                      player: p,
                      viewportHeight: listenViewportH,
                      aiPanelOpen: _aiSheetOpen,
                      hasLyrics: understand.lrcLines.isNotEmpty,
                      lyricsVisible:
                          _showLrcOnMain && understand.lrcLines.isNotEmpty,
                      onToggleLyricsVisibility: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          final next = !_showLrcOnMain;
                          _showLrcOnMain = next;
                          _lrcHiddenByUser = !next;
                          if (next && _lrcHeight < 120) {
                            _lrcHeight = _lrcDefaultHeight;
                          }
                        });
                      },
                      onAiPanelChanged: _toggleAiSheet,
                      onLrcGenerated: _handleLrcGenerated,
                      onOpenSheet: _openSheet,
                      onPanelChanged: (open) {
                        if (mounted && _inlinePanelOpen != open) {
                          setState(() => _inlinePanelOpen = open);
                        }
                      },
                    ),
                  ),
                  SizedBox(height: MediaQuery.of(context).padding.bottom + 4),
                ],
              ),

              // AI là một sheet độc lập: nội dung cuộn trước; khi đã về đầu,
              // kéo tiếp xuống sẽ kéo cả sheet và đóng. Chạm vùng mờ cũng đóng.
              if (_aiSheetOpen) ...[
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _closeAiSheet,
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.38),
                    ),
                  ),
                ),
                DraggableScrollableSheet(
                  controller: _aiSheetController,
                  initialChildSize: 0.55,
                  minChildSize: 0.0,
                  maxChildSize: 0.90,
                  snap: true,
                  snapSizes: const [0.0, 0.55, 0.90],
                  builder: (context, scrollController) {
                    return NotificationListener<
                        DraggableScrollableNotification>(
                      onNotification: (notification) {
                        if (notification.extent <= 0.04 &&
                            !_aiSheetClosing) {
                          _aiSheetClosing = true;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (!mounted) return;
                            setState(() {
                              _aiSheetOpen = false;
                              _aiSheetClosing = false;
                            });
                          });
                        }
                        return false;
                      },
                      child: _AiDraggableSheet(
                        scrollController: scrollController,
                        onClose: _closeAiSheet,
                      ),
                    );
                  },
                ),
              ],

              // Sheet công cụ nâng cao.
              if (_sheetOpen) ...[
                GestureDetector(
                  onTap: _closeSheet,
                  child: Container(color: Colors.black54),
                ),
                DraggableScrollableSheet(
                  controller: _sheetController,
                  initialChildSize: 0.55,
                  minChildSize: 0.0,
                  maxChildSize: 0.85,
                  snap: true,
                  snapSizes: const [0.0, 0.55, 0.85],
                  builder: (context, scrollController) {
                    return NotificationListener<
                        DraggableScrollableNotification>(
                      onNotification: (n) {
                        if (n.extent <= 0.05) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) setState(() => _sheetOpen = false);
                          });
                        }
                        return false;
                      },
                      child: _AdvancedSheet(
                        scrollController: scrollController,
                        player: player,
                        voiceControl: _buildVoiceCommandButton(),
                        onOpenAiSheet: () {
                          _closeSheet();
                          _openAiSheet();
                        },
                        onClose: _closeSheet,
                        onLrcApplied: () {
                          setState(() {
                            _showLrcOnMain = true;
                            _lrcHiddenByUser = false;
                          });
                          _closeSheet();
                        },
                      ),
                    );
                  },
                ),
              ],
              // Bong bóng tiến trình "Tự tạo mục lục" (chạy nền — không block)
              Consumer<SoundlistProvider>(
                builder: (_, soundlist, __) {
                  if (!soundlist.autoTocRunning) {
                    return const SizedBox.shrink();
                  }
                  return _AutoTocBubble(
                    status: soundlist.autoTocStatus,
                    progress: soundlist.autoTocProgress,
                    onTap: () => showSoundlistPanel(context),
                  );
                },
              ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildWaveform(PlayerProvider player) {
    return Consumer2<PlayerProvider, WaveformProvider>(
      builder: (context, p, waveform, _) {
        final hasPath = p.currentSongPath != null;
        final isEmpty = waveform.waveformData.isEmpty;
        final isLoading = waveform.isLoading;
        final pathMismatch = hasPath &&
            _normalizePath(waveform.currentFilePath ?? '') !=
                _normalizePath(p.currentSongPath ?? '');

        if (isLoading || (isEmpty && hasPath && pathMismatch)) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                    color: TabPalette.listen.color, strokeWidth: 2),
                SizedBox(height: 12),
                Text('Đang phân tích âm thanh...',
                    style: TextStyle(color: Colors.grey, fontSize: 12)),
              ],
            ),
          );
        }

        if (isEmpty && hasPath && !isLoading) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.graphic_eq, color: AppColors.textMuted, size: 36),
                const SizedBox(height: 8),
                Text('Không hiển thị được sóng âm',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => waveform.loadWaveform(
                      p.currentSongPath!, p.state.duration),
                  icon: const Icon(Icons.refresh, size: 14),
                  label: const Text('Thử lại'),
                ),
              ],
            ),
          );
        }

        return Stack(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: RepaintBoundary(
                child: Listener(
                  onPointerUp: (_) => _isUserSeeking = false,
                  onPointerCancel: (_) => _isUserSeeking = false,
                  child: RollingWaveformView(
                    controller: _waveformController,
                    speakerColorMap: _speakerColorMap,
                    onSeekUpdate: (pos) {
                      _isUserSeeking = true;
                    },
                    onSeek: (pos) {
                      player.seek(pos);
                      _isUserSeeking = false;
                    },
                    onTap: () {
                      HapticFeedback.lightImpact();
                      player.togglePlayPause();
                    },
                    onDoubleTap: () {
                      HapticFeedback.lightImpact();
                      player.togglePlayPause();
                    },
                    onLongPressPosition: (position) {
                      HapticFeedback.mediumImpact();
                      _showWaveformActionSheet(position);
                    },
                    // ★ showControls = false vì zoom đã có _AutoHideZoomControls
                    showControls: false,
                  ),
                ),
              ),
            ),
            if (_speakerColorMap.isNotEmpty)
              Positioned(
                top: 6,
                right: 16,
                child: _buildSpeakerLegend(),
              ),
            // THƯ-53 (HUB rà 2027-01-02): nói THẬT khi sóng đang hiển thị chỉ
            // là sóng ƯỚC LƯỢNG (file thiếu/giải mã lỗi) — trước đây UI vẽ y
            // như sóng thật. Dữ liệu vẫn hiển thị (không đổi mặc định), chỉ
            // thêm nhãn + giảm độ đậm để không ai nhầm là dữ liệu thật.
            if (waveform.isPlaceholder)
              Positioned(
                top: 6,
                left: 16,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceModal.withValues(alpha: .8),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.waves_rounded,
                          size: 12,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          context.uiText('Sóng ước lượng'),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            if (_voiceListening)
              Positioned(
                bottom: 6,
                right: 16,
                child: _buildVoiceCommandButton(),
              ),

            // Zoom controls
            Positioned(
              top: 6,
              left: 16,
              child: _AutoHideZoomControls(controller: _waveformController),
            ),

            if (isLoading)
              Positioned(
                top: 8,
                right: 20,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                      width: 10,
                      height: 10,
                      child: CircularProgressIndicator(
                          color: TabPalette.listen.color, strokeWidth: 1.5),
                    ),
                    const SizedBox(width: 6),
                    Text('Đang phân tích...',
                        style:
                            TextStyle(color: Colors.grey[400], fontSize: 11)),
                  ]),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// ★ FIX 2: LRC LYRICS PANEL — hiển thị text đơn giản, không overflow
// ═══════════════════════════════════════════════════════════════

// _LrcLyricsPanel removed - replaced with sophisticated LRC display from UnderstandModeScreen

// ═══════════════════════════════════════════════════════════════
// AUTO-HIDE ZOOM CONTROLS
// ═══════════════════════════════════════════════════════════════

class _AutoHideZoomControls extends StatefulWidget {
  final RollingWaveformController controller;
  const _AutoHideZoomControls({required this.controller});

  @override
  State<_AutoHideZoomControls> createState() => _AutoHideZoomControlsState();
}

class _AutoHideZoomControlsState extends State<_AutoHideZoomControls> {
  double _zoom = 1.0;
  bool _showSlider = false;
  Timer? _hideTimer;

  static const double _minZoom = 0.5;
  static const double _maxZoom = 8.0;

  void _setZoom(double z) {
    final clamped = z.clamp(_minZoom, _maxZoom);
    setState(() {
      _zoom = clamped;
      _showSlider = true;
    });
    widget.controller.setZoom(clamped);
    HapticFeedback.selectionClick();
    _restartHideTimer();
  }

  void _restartHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showSlider = false);
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ZoomBtn(
            icon: Icons.remove,
            onTap: () => _setZoom(_zoom / 1.5),
            enabled: _zoom > _minZoom,
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            child: _showSlider
                ? SizedBox(
                    width: 80,
                    height: 20,
                    child: SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 2,
                        thumbShape:
                            const RoundSliderThumbShape(enabledThumbRadius: 5),
                        overlayShape:
                            const RoundSliderOverlayShape(overlayRadius: 8),
                        thumbColor: TabPalette.listen.color,
                        activeTrackColor: TabPalette.listen.color,
                        inactiveTrackColor: Colors.white24,
                      ),
                      child: Slider(
                        value: _zoom,
                        min: _minZoom,
                        max: _maxZoom,
                        onChanged: (v) => _setZoom(v),
                        onChangeEnd: (_) => _restartHideTimer(),
                      ),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: GestureDetector(
                      onTap: () => _setZoom(1.0),
                      child: Text(
                        context.uiText('${_zoom.toStringAsFixed(1)}×'),
                        style: TextStyle(
                          color: _zoom == 1.0 ? Colors.grey[500] : Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
          ),
          _ZoomBtn(
            icon: Icons.add,
            onTap: () => _setZoom(_zoom * 1.5),
            enabled: _zoom < _maxZoom,
          ),
        ],
      ),
    );
  }
}

class _LrcIconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _LrcIconBtn({required this.icon, required this.tooltip, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.only(left: 4),
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, size: 14, color: Colors.grey),
          ),
        ),
      ),
    );
  }
}

class _ZoomBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool enabled;

  const _ZoomBtn({
    required this.icon,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(icon,
            size: 14, color: enabled ? Colors.white70 : Colors.white24),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// SONG INFO BAR
// ═══════════════════════════════════════════════════════════════

class _SongInfoBar extends StatelessWidget {
  final PlayerProvider player;
  final VoidCallback onTitleTap;

  const _SongInfoBar({required this.player, required this.onTitleTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onTitleTap();
              },
              behavior: HitTestBehavior.opaque,
              child: Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: [TabPalette.listen.color, Color(0xFF5B52CC)]),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    player.isPlaying ? Icons.equalizer : Icons.music_note,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                          child: material.Text(
                            player.currentSongTitle ?? 'Unknown',
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.white),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.keyboard_arrow_down_rounded,
                            size: 16, color: TabPalette.listen.color),
                      ]),
                      const SizedBox(height: 2),
                      material.Text(
                        player.currentSongArtist ?? context.uiText('Nhấn để đổi audio'),
                        style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ]),
            ),
          ),
          LegacyAudioDataButton(player: player),
          IconButton(
            tooltip: context.uiText('Danh sách đang phát'),
            onPressed: () => showPlaybackQueueSheet(context),
            icon: const Icon(Icons.queue_music, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// CORE PLAYER CONTROLS
// ═══════════════════════════════════════════════════════════════

class _CorePlayerControls extends StatelessWidget {
  final PlayerProvider player;
  final double viewportHeight;
  final bool aiPanelOpen;
  final bool hasLyrics;
  final bool lyricsVisible;
  final VoidCallback onToggleLyricsVisibility;
  final ValueChanged<bool> onAiPanelChanged;
  final VoidCallback onLrcGenerated;
  final VoidCallback onOpenSheet;
  final ValueChanged<bool>? onPanelChanged;

  const _CorePlayerControls({
    super.key,
    required this.player,
    required this.viewportHeight,
    required this.aiPanelOpen,
    required this.hasLyrics,
    required this.lyricsVisible,
    required this.onToggleLyricsVisibility,
    required this.onAiPanelChanged,
    required this.onLrcGenerated,
    required this.onOpenSheet,
    this.onPanelChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: SlimProgress(),
        ),
        const SizedBox(height: 6),
        SeekAndPlayRow(player: player),
        const SizedBox(height: 2),
        _SmartActionBar(
          player: player,
          viewportHeight: viewportHeight,
          aiPanelOpen: aiPanelOpen,
          hasLyrics: hasLyrics,
          lyricsVisible: lyricsVisible,
          onToggleLyricsVisibility: onToggleLyricsVisibility,
          onAiPanelChanged: onAiPanelChanged,
          onLrcGenerated: onLrcGenerated,
          onOpenSheet: onOpenSheet,
          onPanelChanged: onPanelChanged,
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// ACTION TILE (Apple Podcasts Studio — Monochrome Idle, Semantic Active)
// ═══════════════════════════════════════════════════════════════

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isActive;
  final String? badge;
  final Key? widgetKey;

  const _ActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.onLongPress,
    this.isActive = false,
    this.badge,
    this.widgetKey,
  });

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 360;
    final bg = isActive
        ? color.withValues(alpha: 0.18)
        : Colors.white.withValues(alpha: 0.04);
    final fg = isActive ? color : Colors.white70;
    final labelColor = isActive ? Colors.white : Colors.white70;

    return Tooltip(
      message: context.uiText(label),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: widgetKey,
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 6 : 8,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isActive
                    ? color.withValues(alpha: 0.45)
                    : Colors.white.withValues(alpha: 0.06),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: fg, size: 15),
                SizedBox(width: compact ? 3 : 5),
                Flexible(
                  child: Text(
                    context.uiText(label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: labelColor,
                      fontSize: 11,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.32),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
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

// ═══════════════════════════════════════════════════════════════
// INLINE PANELS
// ═══════════════════════════════════════════════════════════════

class _RepeatPanel extends StatelessWidget {
  final PlayerProvider player;
  const _RepeatPanel({required this.player});

  @override
  Widget build(BuildContext context) {
    // LISTEN-REPEAT-001 — menu cũ đọc CÙNG nguồn sự thật với nút trên thanh
    // điều khiển (`repeatMode` + số lần hữu hạn), không còn lệch chỉ số.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Lặp lại',
            style: TextStyle(color: Colors.white70, fontSize: 14)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          _LoopOptionChip(label: 'Tắt', value: 0, player: player),
          _LoopOptionChip(label: '1×', value: 1, player: player),
          _LoopOptionChip(label: '3×', value: 3, player: player),
          _LoopOptionChip(label: '5×', value: 5, player: player),
          _LoopOptionChip(label: '∞', value: -1, player: player),
          _RepeatAllOptionChip(player: player),
        ]),
      ],
    );
  }
}

class _LoopOptionChip extends StatelessWidget {
  final String label;
  final int value;
  final PlayerProvider player;

  const _LoopOptionChip(
      {required this.label, required this.value, required this.player});

  @override
  Widget build(BuildContext context) {
    // Chọn theo chế độ lặp + số lần, KHÔNG chỉ theo maxLoopCount:
    // `maxLoopCount` còn là bộ đếm của A–B, đọc riêng sẽ báo "Tắt" trong khi
    // lặp toàn danh sách đang bật (mâu thuẫn hai chế độ).
    final mode = player.repeatMode;
    final bool isSelected;
    if (value == 0) {
      isSelected = mode == RepeatMode.off;
    } else if (value < 0) {
      // ∞ = lặp một bài vô hạn (maxLoopCount 0 hoặc -1 đều là vô hạn).
      isSelected = mode == RepeatMode.one && player.maxLoopCount <= 0;
    } else {
      isSelected = mode == RepeatMode.one && player.maxLoopCount == value;
    }
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => player.setLoopCount(value),
      backgroundColor: Colors.white.withValues(alpha: 0.05),
      selectedColor: AppColors.success.withValues(alpha: 0.2),
      labelStyle: TextStyle(
          color: isSelected ? AppColors.success : Colors.white70),
    );
  }
}

/// Chip "Cả hàng đợi" — trạng thái [RepeatMode.all] trong menu cũ, cùng nguồn
/// sự thật với nút ba trạng thái (bấm lại để tắt).
class _RepeatAllOptionChip extends StatelessWidget {
  final PlayerProvider player;
  const _RepeatAllOptionChip({required this.player});

  @override
  Widget build(BuildContext context) {
    final isSelected = player.repeatMode == RepeatMode.all;
    return ChoiceChip(
      label: Text('Cả hàng đợi'),
      selected: isSelected,
      onSelected: (_) =>
          player.setRepeatMode(isSelected ? RepeatMode.off : RepeatMode.all),
      backgroundColor: Colors.white.withValues(alpha: 0.05),
      selectedColor: AppColors.success.withValues(alpha: 0.2),
      labelStyle: TextStyle(
          color: isSelected ? AppColors.success : Colors.white70),
    );
  }
}

class _SpeedPanel extends StatelessWidget {
  final PlayerProvider player;
  const _SpeedPanel({required this.player});

  @override
  Widget build(BuildContext context) {
    // Khung _buildInlinePanel bên ngoài đã có vùng cuộn riêng; không bọc thêm
    // lớp cuộn thứ hai để không kẹt thao tác vuốt ở 2 nhóm tốc độ cuối (1.5x–10.0x).
    return const SpeedControlWidget();
  }
}

class _SleepPanel extends StatelessWidget {
  final PlayerProvider player;
  const _SleepPanel({required this.player});

  @override
  Widget build(BuildContext context) {
    final minutes = (player.sleepDuration?.inMinutes ?? 30).clamp(5, 120);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Hẹn giờ ngủ',
            style: TextStyle(color: Colors.white70, fontSize: 14)),
        const SizedBox(height: 4),
        Slider(
          value: minutes.toDouble(),
          min: 5,
          max: 120,
          divisions: 23,
          label: context.uiText('$minutes phút'),
          activeColor: TabPalette.listen.color,
          onChanged: (v) => player.setSleepTimerMinutes(v.round()),
        ),
        Row(children: [
          ElevatedButton(
            onPressed: () => player.setSleepTimerMinutes(minutes),
            style: ElevatedButton.styleFrom(
              backgroundColor: TabPalette.listen.color,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            child:
                Text(context.uiText('Đặt $minutes phút'), style: const TextStyle(fontSize: 12)),
          ),
          const SizedBox(width: 8),
          if (player.hasSleepTimer)
            TextButton(
              onPressed: () => player.cancelSleepTimer(),
              child: const Text('Hủy',
                  style: TextStyle(color: Colors.redAccent, fontSize: 12)),
            ),
        ]),
      ],
    );
  }
}

class _ABLoopWithSilencePanel extends StatefulWidget {
  const _ABLoopWithSilencePanel();

  @override
  State<_ABLoopWithSilencePanel> createState() =>
      _ABLoopWithSilencePanelState();
}

class _ABLoopWithSilencePanelState extends State<_ABLoopWithSilencePanel> {
  bool _showSilenceOptions = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const ABLoopControls(compact: true),
        const SizedBox(height: 8),
        // AUDIT-1.21.0 #8: nút chỉnh số lần lặp NGAY trên popup A-B bên
        // ngoài (không phải vào sheet "Thêm" mới thấy). `safeDropdownValue`
        // gom -1 → 0 nên chỉ có ĐÚNG MỘT chip `∞`.
        Consumer<PlayerProvider>(
          builder: (context, player, _) => LoopCountChips(
            maxLoopCount: player.maxLoopCount,
            onChanged: player.setMaxLoopCount,
            dense: true,
          ),
        ),
        const SizedBox(height: 8),
        // PSRC-179: nút mở panel khoảng lặng hiện LUÔN giá trị đang dùng —
        // cùng nguồn `gapDuration` với slider trong sheet "Thêm", nên hai chỗ
        // không thể lệch nhau nữa (trước đây popup ngoài ghi một biến chết).
        Consumer<PlayerProvider>(
          builder: (_, player, __) {
            final gap = player.gapDuration;
            final active = _showSilenceOptions || gap > 0;
            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _showSilenceOptions = !_showSilenceOptions);
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _showSilenceOptions
                      ? AppColors.warning.withValues(alpha: 0.15)
                      : Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: _showSilenceOptions
                      ? Border.all(
                          color: AppColors.warning.withValues(alpha: 0.3))
                      : null,
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                    _showSilenceOptions
                        ? Icons.volume_off
                        : Icons.volume_off_outlined,
                    size: 14,
                    color: active
                        ? AppColors.warning
                        : Colors.grey[500],
                  ),
                  const SizedBox(width: 6),
                  Text('Khoảng lặng',
                      style: TextStyle(
                        fontSize: 11,
                        color: active
                            ? AppColors.warning
                            : Colors.grey[500],
                        fontWeight: _showSilenceOptions
                            ? FontWeight.w600
                            : FontWeight.normal,
                      )),
                  const SizedBox(width: 4),
                  // Số giây là chuỗi TRUNG TÍNH (không có chữ Việt) ⇒ không
                  // phải thêm khoá dịch cho `1.0s`/`Tắt`.
                  Text(
                    gap > 0 ? '${gap.toStringAsFixed(1)}s' : 'Tắt',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: gap > 0
                          ? AppColors.warning
                          : Colors.grey[600],
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    _showSilenceOptions
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 14,
                    color: Colors.grey[600],
                  ),
                ]),
              ),
            );
          },
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          child: _showSilenceOptions
              ? _SilenceOptionsBox()
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _SilenceOptionsBox extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Consumer<PlayerProvider>(
      builder: (_, player, __) {
        // MỘT nguồn sự thật: `gapDuration` (engine chờ đúng biến này giữa 2
        // vòng). Bộ mốc khớp `_GapDurationSlider` trong sheet "Thêm".
        final gap = player.gapDuration;
        return Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Thêm khoảng lặng giữa các lần lặp',
                  style: TextStyle(color: Colors.grey[400], fontSize: 11)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [0, 1, 2, 3, 5, 10].map((sec) {
                  final isSelected = (gap - sec).abs() < 0.01;
                  return ChoiceChip(
                    label: Text(sec == 0 ? 'Tắt' : '${sec}s'),
                    selected: isSelected,
                    onSelected: (_) => player.setGapDuration(sec.toDouble()),
                    backgroundColor: Colors.white.withValues(alpha: 0.05),
                    selectedColor:
                        AppColors.warning.withValues(alpha: 0.2),
                    labelStyle: TextStyle(
                      fontSize: 11,
                      color:
                          isSelected ? AppColors.warning : Colors.white70,
                    ),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AiDraggableSheet extends StatelessWidget {
  final ScrollController scrollController;
  final VoidCallback onClose;

  const _AiDraggableSheet({
    required this.scrollController,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final compact = screenSize.width < 430 || screenSize.height < 780;

    return Container(
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
        ),
        child: CustomScrollView(
          controller: scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
                    child: Row(
                      children: [
                        const SizedBox(width: 40),
                        Expanded(
                          child: Column(
                            children: [
                              Container(
                                width: 40,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Colors.white30,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                context.uiText('Trí tuệ nhân tạo'),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: context.uiText('Ẩn'),
                          onPressed: onClose,
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white54,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const GenerateLrcButton(),
                        SizedBox(height: compact ? 10 : 12),
                        LrcEditorPanel(
                          initiallyExpanded: true,
                          compact: compact,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// SMART ACTION BAR
// ═══════════════════════════════════════════════════════════════

class _SmartActionBar extends StatefulWidget {
  final PlayerProvider player;
  final double viewportHeight;
  final bool aiPanelOpen;
  final bool hasLyrics;
  final bool lyricsVisible;
  final VoidCallback onToggleLyricsVisibility;
  final ValueChanged<bool> onAiPanelChanged;
  final VoidCallback onLrcGenerated;
  final VoidCallback onOpenSheet;

  /// LISTEN-630-01: báo ra màn hình khi panel inline mở/đóng để rèm
  /// LRC nhường chiều cao (tránh bottom overflow).
  final ValueChanged<bool>? onPanelChanged;

  const _SmartActionBar({
    required this.player,
    required this.viewportHeight,
    required this.aiPanelOpen,
    required this.hasLyrics,
    required this.lyricsVisible,
    required this.onToggleLyricsVisibility,
    required this.onAiPanelChanged,
    required this.onLrcGenerated,
    required this.onOpenSheet,
    this.onPanelChanged,
  });

  @override
  State<_SmartActionBar> createState() => _SmartActionBarState();
}

class _SmartActionBarState extends State<_SmartActionBar>
    with SafeSetStateMixin {
  _InlinePanel? _openPanel;

  @override
  void initState() {
    super.initState();
    widget.player.addListener(_onPlayerStateChange);
  }

  @override
  void dispose() {
    widget.player.removeListener(_onPlayerStateChange);
    super.dispose();
  }

  void _onPlayerStateChange() {
    if (!mounted) return;

    // Flags are consumed synchronously (no notify involved); the UI effect
    // below touches parent State, so it runs post-frame — never inside the
    // notify/build window (LISTEN-LRC-001).
    // PSRC-157: loading/importing a song without cached lyrics no longer
    // raises an automatic "Tạo lời" sheet. The sheet opens only through the
    // explicit toolbar action (`_toggleAiPanel`).
    if (widget.player.lrcJustGenerated) {
      widget.player.consumeLrcJustGenerated();
      runPostFrame(() => widget.onLrcGenerated());
    }
  }

  void _togglePanel(_InlinePanel panel) {
    HapticFeedback.selectionClick();
    if (widget.aiPanelOpen) {
      widget.onAiPanelChanged(false);
    }
    final willOpen = _openPanel != panel;
    setState(() => _openPanel = _openPanel == panel ? null : panel);
    widget.onPanelChanged?.call(willOpen);
  }

  void _toggleAiPanel() {
    HapticFeedback.selectionClick();
    if (_openPanel != null) {
      setState(() => _openPanel = null);
      widget.onPanelChanged?.call(false);
    }
    widget.onAiPanelChanged(!widget.aiPanelOpen);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<PlayerProvider>(
      builder: (_, player, __) {
        final compact = MediaQuery.sizeOf(context).width < 360;
        final gap = compact ? 4.0 : 6.0;
        final loopActive = player.pendingLoopA != null ||
            player.hasCompletedLoop ||
            player.maxLoopCount != 0 ||
            _openPanel == _InlinePanel.ab ||
            _openPanel == _InlinePanel.repeat;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInOut,
              child: _openPanel != null
                  ? _buildInlinePanel(player)
                  : const SizedBox.shrink(),
            ),
            // PLAN-057 / ADR-0055: 5 nút tĩnh chuẩn Apple Podcasts Studio
            // (không cuộn ngang, đơn sắc khi nghỉ, sáng màu khi kích hoạt).
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 8 : 12,
                2,
                compact ? 8 : 12,
                6,
              ),
              child: Row(
                children: [
                  // 1) Tốc độ nghe
                  Expanded(
                    flex: 9,
                    child: _ActionTile(
                      widgetKey: const Key('listen-studio-speed'),
                      icon: Icons.speed_rounded,
                      label: player.state.speed == 1.0
                          ? '1×'
                          : '${player.state.speed}×',
                      color: Colors.orange,
                      isActive: player.state.speed != 1.0 ||
                          _openPanel == _InlinePanel.speed,
                      onTap: () => _togglePanel(_InlinePanel.speed),
                    ),
                  ),
                  SizedBox(width: gap),

                  // 2) Vòng lặp thông minh A–B / Lặp bài
                  Expanded(
                    flex: 10,
                    child: _ActionTile(
                      widgetKey: const Key('listen-studio-loop'),
                      icon: (player.hasCompletedLoop ||
                              player.pendingLoopA != null)
                          ? Icons.straighten_rounded
                          : Icons.repeat_rounded,
                      label: _smartLoopLabel(player),
                      color: TabPalette.listen.color,
                      isActive: loopActive,
                      badge: player.pendingLoopA != null &&
                              !player.hasCompletedLoop
                          ? 'A…'
                          : null,
                      onTap: () => _handleAbTap(player),
                      onLongPress: () => _togglePanel(
                        (player.hasCompletedLoop ||
                                player.pendingLoopA != null)
                            ? _InlinePanel.ab
                            : _InlinePanel.repeat,
                      ),
                    ),
                  ),
                  SizedBox(width: gap),

                  // 3) Lời thoại thông minh (chưa có lời -> Tạo lời; đã có lời -> bật/ẩn rèm)
                  Expanded(
                    flex: 12,
                    child: widget.hasLyrics
                        ? _ActionTile(
                            widgetKey: const Key('listen-studio-lyrics'),
                            icon: Icons.lyrics_outlined,
                            label: 'Lời thoại',
                            color: TabPalette.listen.color,
                            isActive:
                                widget.lyricsVisible || widget.aiPanelOpen,
                            onTap: widget.onToggleLyricsVisibility,
                            onLongPress: _toggleAiPanel,
                          )
                        : _ActionTile(
                            widgetKey: const Key('listen-studio-lyrics'),
                            icon: Icons.subtitles_outlined,
                            label: 'Tạo lời',
                            color: TabPalette.listen.color,
                            isActive: widget.aiPanelOpen ||
                                player.isGeneratingLrc,
                            onTap: _toggleAiPanel,
                          ),
                  ),
                  SizedBox(width: gap),

                  // 4) Âm mục & Dấu (chạm mở Âm mục; nhấn giữ cắm mốc tức thì)
                  Expanded(
                    flex: 10,
                    child: _ActionTile(
                      widgetKey: const Key('listen-studio-soundlist'),
                      icon: Icons.bookmarks_outlined,
                      label: 'Âm mục',
                      color: TabPalette.listen.color,
                      isActive: false,
                      onTap: () => showSoundlistPanel(context),
                      onLongPress: () => _saveMark(player),
                    ),
                  ),
                  SizedBox(width: gap),

                  // 5) ••• Tiện ích phòng nghe (Hẹn giờ ngủ, Cắm dấu, Lặp bài, AI…)
                  Expanded(
                    flex: 9,
                    child: _ActionTile(
                      widgetKey: const Key('listen-studio-more'),
                      icon: player.hasSleepTimer
                          ? Icons.bedtime_rounded
                          : Icons.more_horiz_rounded,
                      label: 'Thêm',
                      color: TabPalette.listen.color,
                      isActive: player.hasSleepTimer ||
                          _openPanel == _InlinePanel.sleep,
                      onTap: () {
                        if (widget.aiPanelOpen) {
                          widget.onAiPanelChanged(false);
                        }
                        setState(() => _openPanel = null);
                        widget.onPanelChanged?.call(false);
                        widget.onOpenSheet();
                      },
                      onLongPress: () => _togglePanel(_InlinePanel.sleep),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildInlinePanel(PlayerProvider player) {
    // Tính theo viewport thật của tab (không theo toàn màn hình có shell).
    final maxH = _inlinePanelMaxHeight(widget.viewportHeight);
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      constraints: BoxConstraints(maxHeight: maxH),
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: switch (_openPanel!) {
          _InlinePanel.repeat => _RepeatPanel(player: player),
          _InlinePanel.speed => _SpeedPanel(player: player),
          _InlinePanel.sleep => _SleepPanel(player: player),
          _InlinePanel.ab => const _ABLoopWithSilencePanel(),
        },
      ),
    );
  }

  void _handleAbTap(PlayerProvider player) {
    final pos = player.state.position;
    if (!player.hasCompletedLoop && player.pendingLoopA == null) {
      player.setLoopPointA(pos);
      HapticFeedback.selectionClick();
      _showSnack('🅰️ Điểm A: ${_fmt(pos)}');
    } else if (player.pendingLoopA != null && !player.hasCompletedLoop) {
      player.setLoopPointB(pos);
      HapticFeedback.mediumImpact();
      _showSnack('✅ Vùng A→B đã tạo – giữ để xem chi tiết');
    } else {
      _togglePanel(_InlinePanel.ab);
    }
  }

  String _smartLoopLabel(PlayerProvider p) {
    if (p.hasCompletedLoop) return 'A══B';
    if (p.pendingLoopA != null) return 'A─B';
    return switch (p.maxLoopCount) {
      0 => 'A─B',
      1 => '1×',
      3 => '3×',
      5 => '5×',
      -1 => '∞',
      _ => '${p.maxLoopCount}×',
    };
  }

  /// 📌 Lưu một "Điểm" vào Âm mục tại vị trí đang phát.
  /// Giữ lâu nút này → mở panel Âm mục.
  Future<void> _saveMark(PlayerProvider player) async {
    final path = player.currentSongPath;
    if (path == null) {
      _showSnack('⚠️ Chưa có file âm thanh nào');
      return;
    }
    HapticFeedback.lightImpact();
    final soundlist = context.read<SoundlistProvider>();
    if (!soundlist.isLoaded) {
      await soundlist.load();
    }
    final mark = await soundlist.addMark(
      audioPath: path,
      position: player.state.position,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
              context.uiText('📌 Đã đánh dấu ${_fmt(player.state.position)}')),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 170),
          backgroundColor: AppColors.warning,
          duration: const Duration(milliseconds: 2600),
          action: SnackBarAction(
            label: 'Ghi chú',
            textColor: Colors.black,
            onPressed: () {
              showEditMarkSheet(
                context,
                soundlist: soundlist,
                mark: mark,
              );
            },
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(context.uiText(msg)),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 170),
          backgroundColor: TabPalette.listen.color,
          duration: const Duration(milliseconds: 1200),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

// ═══════════════════════════════════════════════════════════════
// SLIM PROGRESS
// ═══════════════════════════════════════════════════════════════

// ═══════════════════════════════════════════════════════════════
// GENERATE LRC BUTTON
// ═══════════════════════════════════════════════════════════════

class GenerateLrcButton extends StatelessWidget {
  const GenerateLrcButton({super.key});

  String _formatEta(int chunkIndex, int chunkCount, double progress) {
    if (chunkCount <= 0 || chunkIndex < 0) return '';
    final done = chunkIndex + 1;
    if (done <= 0) return '';
    final percent = (done / chunkCount * 100).toStringAsFixed(1);
    final remaining = chunkCount - done;
    return 'Chunk $done/$chunkCount ($percent%) - $remaining left';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<PlayerProvider>(
      builder: (context, provider, _) {
        return StreamBuilder<SttProgress>(
          stream: provider.sttProgressStream,
          initialData: SttProgress.idle,
          builder: (context, snapshot) {
            final progress = snapshot.data ?? SttProgress.idle;
            final isActive = progress.isActive;
            final hasChunkInfo = progress.chunkCount > 0;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedCrossFade(
                  firstChild: const SizedBox(height: 4),
                  secondChild: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Progress bar with chunk info
                      Row(
                        children: [
                          Expanded(
                            child: LinearProgressIndicator(
                              value: hasChunkInfo
                                  ? (progress.chunkIndex + 1) / progress.chunkCount
                                  : progress.progress,
                              backgroundColor: AppColors.textMuted,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                progress.status == SttFacadeStatus.error
                                    ? Colors.red
                                    : Colors.blue.shade400,
                              ),
                              minHeight: 6,
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (hasChunkInfo)
                            Text(
                              context.uiText('${((progress.chunkIndex + 1) / progress.chunkCount * 100).toStringAsFixed(0)}%'),
                              style: TextStyle(
                                color: Colors.blue.shade300,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Main message
                      Text(
                        progress.message,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: Colors.grey[300], fontWeight: FontWeight.w600),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (hasChunkInfo) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.hourglass_top, size: 14, color: Colors.blue),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _formatEta(progress.chunkIndex, progress.chunkCount, progress.progress),
                                  style: TextStyle(
                                    color: Colors.blue.shade300,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(Icons.memory, size: 12, color: Colors.orange),
                              const SizedBox(width: 2),
                              Text(
                                'RAM safe: lazy chunk',
                                style: TextStyle(color: Colors.orange.shade300, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  crossFadeState: isActive
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 300),
                ),
                const SizedBox(height: 8),
                // ★ STT-LATIN-001: Whisper tạo lời thành công nhưng ra CHỮ
                // LATIN trong khi người dùng chọn ngôn ngữ có bảng chữ khác
                // (Hindi/Trung/Hàn/Thái…). Model tiny/base thường không viết
                // nổi Devanagari → nói rõ để user chọn model lớn hơn, thay vì
                // để họ tưởng app "dịch" sang chữ Latin.
                Builder(builder: (context) {
                  final warnLang = provider.lastSttScriptWarning;
                  if (warnLang == null) return const SizedBox.shrink();
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: Colors.orange.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.warning_amber_rounded,
                            size: 16, color: Colors.orange),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.uiText(
                                'Whisper trả về chữ Latin thay vì chữ của ngôn ngữ đã chọn ($warnLang) — model quá nhỏ thường không viết nổi bảng chữ này. Hãy chọn model BASE hoặc SMALL rồi bấm Tạo lại.'),
                            style: const TextStyle(
                                color: Colors.orangeAccent, fontSize: 11.5),
                          ),
                        ),
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: () => provider.clearSttError(),
                          child: const Icon(Icons.close,
                              size: 14, color: Colors.orange),
                        ),
                      ],
                    ),
                  );
                }),
                _LrcModelSelector(
                  isProcessing: isActive || provider.isGeneratingLrc,
                  // REOPEN FIX: đã có LRC lưu sẵn → hỏi Dùng bản đã lưu /
                  // Tạo lại, không auto chạy Whisper nữa.
                  // Ngôn ngữ: 'auto' (mặc định) = Whisper tự nhận diện
                  // đa ngữ; hoặc ép cụ thể (vi/en/zh/ja/ko/pi...).
                  onGenerate: (level, grouping, language, useSherpa) async {
                    final output = await confirmAndGenerateLrc(
                      context, provider, level, grouping,
                      language: language, preferSherpa: useSherpa,
                    );
                    if (context.mounted && output != null && !output.success) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(context.uiText(output.errorMessage ?? 'Lỗi không xác định')),
                      ));
                    }
                    return output;
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    // Shadowing mic — TOGGLE. Trước đây chỉ startListening()
                    // fire-and-forget: mic native chạy treo → CABIN/flow
                    // khác bấm mic bị plugin từ chối ("Không thể khởi động
                    // micro"). Giờ: đang nghe → bấm = dừng; + dùng chế độ
                    // hội thoại (không tự chết sau 2 phút).
                    // SttServiceFacade là SINGLETON (factory) — không
                    // register làm Provider, nên KHÔNG dùng context.read
                    // (gặp thì crash ProviderNotFoundException).
                    AnimatedBuilder(
                      animation: SttServiceFacade(),
                      builder: (context, _) {
                        final facade = SttServiceFacade();
                        final micOn = facade.isLiveListening;
                        return ElevatedButton.icon(
                          onPressed: () async {
                            if (micOn) {
                              await facade.stopListening();
                            } else {
                              await facade.startConversation();
                            }
                          },
                          icon: Icon(micOn ? Icons.stop_circle : Icons.mic),
                          // PSRC-224: nút này KHÔNG phải Shadowing — nó bật/tắt
                          // mic nhận dạng trực tiếp (startConversation) để tạo
                          // lời. Nhãn cũ "Shadowing" khiến người dùng tưởng có
                          // Shadowing Mode ở phần tạo lời (Shadowing Mode nằm ở
                          // tab Nói / tab Đọc). Đây là chỗ DUY NHẤT trong app gọi
                          // startConversation() nên giữ chức năng, chỉ đổi nhãn.
                          label: Text(
                            context.uiText(micOn ? 'Dừng mic' : 'Mic trực tiếp'),
                          ),
                          style: micOn
                              ? ElevatedButton.styleFrom(
                                    backgroundColor: Colors.red,
                                  )
                              : null,
                        );
                      },
                    ),
                    // M4U-IMPORT-003 — mic OFFLINE (sherpa-onnx): Parakeet TDT
                    // (25 ngôn ngữ châu Âu) hoặc Zipformer VI. Chỉ hiện khi máy
                    // đã cài ít nhất 1 model offline.
                    const ListenLiveOfflineMic(),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _LrcModelSelector extends StatefulWidget {
  final bool isProcessing;
  /// (level, grouping, language, useSherpa) — 'auto' = Whisper tự nhận diện
  /// ngôn ngữ; `useSherpa == true` = dùng model sherpa OFFLINE (Parakeet /
  /// Zipformer VI) thay cho Whisper (PARAKEET-002).
  final Future<SttTranscribeOutput?> Function(
      WhisperModelLevel?, SttSegmentGrouping, String, bool) onGenerate;

  const _LrcModelSelector(
      {required this.isProcessing, required this.onGenerate});

  @override
  State<_LrcModelSelector> createState() => _LrcModelSelectorState();
}

// PSRC-266 — danh sách ngôn ngữ "Tạo lời" KHÔNG còn là một map cứng ~13 mục
// (và không còn chip "Pali" gửi mã 'pi' mà whisper.cpp không có). Nguồn sự
// thật duy nhất là `WhisperLanguage.languageOptions()` / `allOptions()` —
// phát sinh từ đúng 100 mã whisper.cpp hỗ trợ. Mỗi lựa chọn gắn chặt
// nhãn↔mã qua `WhisperLanguageOption.engineCode` nên nhãn nào hiện thì đúng
// mã đó được đưa vào engine.
// (Đã xoá `_lrcSttLanguages` cũ.)

class _LrcModelSelectorState extends State<_LrcModelSelector> {
  WhisperModelLevel? _selectedLevel;
  SttSegmentGrouping _grouping = SttSegmentGrouping.sentence;
  String _language = 'auto';

  /// PSRC-266 — mở rộng danh sách ngôn ngữ đầy đủ (mặc định chỉ hiện nhóm
  /// ngắn + nút "Xem thêm").
  bool _showMoreLanguages = false;

  /// Nhãn hiển thị cho mã Whisper đang chọn (chế độ Whisper, không sherpa).
  /// Pali được ghi rõ là chạy 'auto' vì whisper.cpp không có mã riêng.
  String _languageLabel(BuildContext context, String code) {
    if (code == 'pi') {
      final opt = WhisperLanguageOption.pali;
      return '${opt.displayLabel(vietnamese: true)} · '
          '${context.uiText('không có model riêng — tự nhận diện')}';
    }
    if (code == WhisperLanguage.auto) {
      return context.uiText('Tự động');
    }
    final opt = WhisperLanguageOption.forCode(code);
    return opt.displayLabel(vietnamese: true);
  }

  /// PSRC-266 — bộ chọn ngôn ngữ Whisper cho "Tạo lời": nhóm ngắn chào sẵn
  /// + nút "Xem thêm" bung danh sách đầy đủ (cuộn được) phát sinh từ chính
  /// 100 mã whisper.cpp. Chọn xong lưu đúng `engineCode` vào `_language` nên
  /// nhãn nào hiện thì mã đó chạy; Pali hiện nhưng được gắn cờ rõ là sẽ tự
  /// nhận diện (không có model riêng).
  Widget _buildWhisperLanguagePicker(BuildContext context) {
    final options = _showMoreLanguages
        ? WhisperLanguage.allOptions()
        : WhisperLanguage.featuredOptions();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopupMenuButton<String>(
          tooltip: context.uiText('Ngôn ngữ'),
          onSelected: (value) => setState(() {
            // Lưu MÃ ENGINE (an toàn cho whisper.cpp), không lưu mã hiển
            // thị — 'pi' trở thành 'auto' tại đây.
            _language = value == 'pi' ? WhisperLanguage.auto : value;
          }),
          itemBuilder: (context) => [
            for (final opt in options)
              PopupMenuItem(
                value: opt.code,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.uiText(opt.displayLabel(vietnamese: true)),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    if (opt.resolvesToAuto)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          context.uiText('tự nhận diện'),
                          style:
                              TextStyle(fontSize: 11, color: Colors.grey[500]),
                        ),
                      ),
                  ],
                ),
              ),
          ],
          child: ListTile(
            dense: true,
            title: Text(context.uiText('Ngôn ngữ')),
            subtitle: Text(_languageLabel(context, _language)),
            trailing: const Icon(Icons.expand_more),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('lrc-language-show-more'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () =>
                setState(() => _showMoreLanguages = !_showMoreLanguages),
            icon: Icon(
              _showMoreLanguages ? Icons.expand_less : Icons.expand_more,
              size: 16,
            ),
            label: Text(
              context.uiText(
                _showMoreLanguages
                    ? 'Ẩn bớt ngôn ngữ'
                    : 'Xem thêm ngôn ngữ (${WhisperLanguage.supported.length})',
              ),
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
      ],
    );
  }

  /// PARAKEET-002 — dùng model sherpa OFFLINE (Parakeet đa ngữ / Zipformer VI)
  /// thay cho Whisper. Chỉ bật được khi máy đã cài ít nhất 1 model offline
  /// (model streaming không dùng cho file được — SHERPA-STREAM-001).
  bool _useSherpa = false;
  bool _advanced = false;

  StreamSubscription<SherpaAsrInfo>? _asrSub;

  @override
  void initState() {
    super.initState();
    // State model ASR có thể chưa được quét (màn Nghe vào trực tiếp) ⇒ quét
    // một lần rồi nghe tiếp thay đổi (user vừa import/tải model xong).
    final manager = SherpaModelManager();
    manager.ensureFresh().catchError((Object e) {
      debugPrint('⚠️ _LrcModelSelector: quét model ASR lỗi: $e');
    });
    _asrSub = manager.watchAsr().listen((_) {
      if (!mounted) return;
      setState(() {
        // AUDIT-1.21.0 #7: model bị gỡ / import hỏng ⇒ tự tắt chip offline
        // thay vì để chip sáng rồi crash lúc bấm «Tạo lời thoại».
        if (_useSherpa && _sherpaLanguages().isEmpty) {
          _useSherpa = false;
          _language = 'auto';
        }
      });
    });
  }

  @override
  void dispose() {
    _asrSub?.cancel();
    super.dispose();
  }

  /// AUDIT-1.21.0 #7 — preflight THẬT của một profile ASR: manager chỉ cần
  /// file `.onnx` > 1000 byte, nên bản import dở vẫn được coi là "đã cài".
  /// Đọc kích thước 4 file trước khi cho chip sáng / cho chạy native.
  OfflineModelVerdict _sherpaVerdict(String profileId) {
    final profile = AsrModelRouter.profileById(profileId);
    if (profile == null) {
      return const OfflineModelVerdict(OfflineModelIssue.unsupportedLanguage);
    }
    final manager = SherpaModelManager();
    final installed = manager.isAsrProfileInstalled(profileId);
    var filesPlausible = false;
    if (installed) {
      try {
        final SherpaModelPaths? paths = manager.getAsrModelPaths(profileId);
        if (paths != null) {
          filesPlausible = asrFilesPlausible(
            encoderBytes: File(paths.encoder).lengthSync(),
            decoderBytes: File(paths.decoder).lengthSync(),
            joinerBytes: File(paths.joiner).lengthSync(),
            tokensBytes: File(paths.tokens).lengthSync(),
          );
        }
      } catch (_) {
        // Không đọc được file ⇒ coi là chưa sẵn sàng, TUYỆT ĐỐI không đẩy
        // path hỏng xuống sherpa-onnx (SIGSEGV ở C++ không catch được).
        filesPlausible = false;
      }
    }
    return assessOfflineModel(
      installed: installed,
      filesPlausible: filesPlausible,
      isStreaming: profile.isStreaming,
      needsOffline: true, // transcribe FILE ⇒ OfflineRecognizer
    );
  }

  /// Ngôn ngữ của các model sherpa offline **dùng được** — khác danh sách
  /// Whisper ([WhisperLanguage.supported]). Model streaming và model import
  /// dở bị loại.
  List<String> _sherpaLanguages() =>
      AsrModelRouter.installedLanguages(
        isInstalled: (profileId) => _sherpaVerdict(profileId).canUse,
      );

  /// Chặn «Tạo lời thoại» khi chip offline đang bật nhưng model đã biến mất
  /// (user xoá file, đổi quyền, hoặc model vừa bị dọn giữa lúc mở sheet).
  String? _sherpaBlockMessage(BuildContext context) {
    if (!_useSherpa) return null;
    final languages = _sherpaLanguages();
    if (!languages.contains(_language)) {
      return context.uiText(
        'Chưa có model nhận diện offline — hãy tải hoặc import Parakeet / Zipformer VI trong Quản lý Model AI.',
      );
    }
    final profile = AsrModelRouter.profileForLanguage(_language);
    if (profile != null) {
      final verdict = _sherpaVerdict(profile.id);
      if (!verdict.canUse && verdict.issue == OfflineModelIssue.incompleteFiles) {
        return context.uiText(
          'Chưa có engine nhận diện giọng nói sẵn sàng. Import model Sherpa trong Quản lý Model AI, hoặc kiểm tra dịch vụ nhận diện giọng nói của hệ thống.',
        );
      }
    }
    return null;
  }

  void _generateLrc() {
    final block = _sherpaBlockMessage(context);
    if (block != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(block), behavior: SnackBarBehavior.floating),
      );
      return;
    }
    widget.onGenerate(
      _useSherpa ? null : _selectedLevel,
      _grouping,
      _language,
      _useSherpa,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (!widget.isProcessing && !_advanced)
          ElevatedButton.icon(
            onPressed: () => widget.onGenerate(
                null, SttSegmentGrouping.sentence, 'auto', false),
            icon: const Icon(Icons.subtitles_outlined),
            label: Text(context.uiText('Tạo tự động')),
          ),
        if (!widget.isProcessing)
          TextButton.icon(
            onPressed: () => setState(() => _advanced = !_advanced),
            icon: Icon(_advanced ? Icons.expand_less : Icons.tune),
            label: Text(context.uiText('Tùy chỉnh')),
          ),
        if (_advanced && !widget.isProcessing) ...[
        // PARAKEET-002 — có model sherpa OFFLINE đã cài thì cho chọn nó thay
        // Whisper (trước đây tab Nghe chỉ có chip Whisper: import Parakeet
        // xong không có cách nào dùng).
        Builder(builder: (context) {
          final sherpaLanguages = _sherpaLanguages();
          if (sherpaLanguages.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(
                avatar: const Icon(Icons.offline_bolt_rounded, size: 16),
                label: Text(
                  context.uiText('Offline (Parakeet/sherpa)'),
                ),
                selected: _useSherpa,
                onSelected: widget.isProcessing
                    ? null
                    : (selected) => setState(() {
                          _useSherpa = selected;
                          if (selected) {
                            // Sherpa không có chế độ 'auto': chọn ngôn ngữ
                            // đang dùng nếu nó nằm trong model đã cài, ngược
                            // lại lấy ngôn ngữ đầu tiên của model offline.
                            final current = _language;
                            if (!sherpaLanguages.contains(current)) {
                              _language = sherpaLanguages.first;
                            }
                          } else {
                            _language = 'auto';
                          }
                        }),
              ),
            ]),
          );
        }),
        if (!_useSherpa)
          PopupMenuButton<String>(
            tooltip: context.uiText('Chọn model'),
            onSelected: (value) => setState(() {
              _selectedLevel = value == 'auto' ? null :
                  [...kWhisperMultilingualLevels, ...kWhisperEnglishOnlyLevels]
                      .firstWhere((level) => level.name == value);
            }),
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'auto', child: Text('AUTO')),
              for (final level in [
                ...kWhisperMultilingualLevels,
                ...kWhisperEnglishOnlyLevels.where((level) =>
                    context.read<PlayerProvider>().getSttModelInfo(level).isReady),
              ])
                PopupMenuItem(
                  value: level.name,
                  child: Text('${level.displayLabel} (${level.sizeInMB}MB)'
                      '${context.read<PlayerProvider>().getSttModelInfo(level).isReady ? ' ✓' : ''}'),
                ),
            ],
            child: ListTile(
              dense: true,
              title: Text(context.uiText('Model')),
              subtitle: Text(_selectedLevel?.displayLabel ?? 'AUTO'),
              trailing: const Icon(Icons.expand_more),
            ),
          ),
        if (_selectedLevel?.isEnglishOnly == true &&
            _language != 'auto' &&
            _language != 'en') ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  size: 14, color: Colors.orangeAccent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.uiText(
                    'Model English-only chỉ nhận tiếng Anh — hãy chọn English '
                    'hoặc Tự động, hay đổi sang model đa ngữ.',
                  ),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.orangeAccent,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        // Ngôn ngữ STT — mặc định 'Tự động' (Whisper tự nhận diện đa ngữ).
        // Ở chế độ sherpa chỉ hiện ngôn ngữ model offline ĐÃ CÀI thật.
        // Ở chế độ Whisper: PSRC-266 hiện nhóm ngôn ngữ CHÀO SẴN ngắn gọn,
        // kèm nút "Xem thêm" mở danh sách ĐẦY ĐỦ phát sinh từ whisper.cpp.
        if (_useSherpa)
          PopupMenuButton<String>(
            tooltip: context.uiText('Ngôn ngữ'),
            onSelected: (value) => setState(() => _language = value),
            itemBuilder: (context) => [
              for (final language in _sherpaLanguages())
                PopupMenuItem(value: language,
                    child: Text(AsrModelRouter.languageDisplayName(language))),
            ],
            child: ListTile(
              dense: true,
              title: Text(context.uiText('Ngôn ngữ')),
              subtitle: Text(AsrModelRouter.languageDisplayName(_language)),
              trailing: const Icon(Icons.expand_more),
            ),
          )
        else
          _buildWhisperLanguagePicker(context),
        const SizedBox(height: 12),
        if (!widget.isProcessing)
          SegmentedButton<SttSegmentGrouping>(
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
            ),
            segments: const [
              ButtonSegment(
                value: SttSegmentGrouping.sentence,
                label: Text('Theo câu',
                    style: TextStyle(fontSize: 12)),
              ),
              ButtonSegment(
                value: SttSegmentGrouping.phrase,
                label: Text('Theo cụm',
                    style: TextStyle(fontSize: 12)),
              ),
            ],
            selected: {_grouping},
            onSelectionChanged: (s) =>
                setState(() => _grouping = s.first),
          ),
        ],
        const SizedBox(height: 12),
        if (widget.isProcessing)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              const Text('Đang xử lý...'),
              const SizedBox(width: 12),
              TextButton.icon(
                onPressed: () =>
                    context.read<PlayerProvider>().cancelLrcGeneration(),
                icon: const Icon(Icons.stop_circle_outlined, size: 18),
                label: const Text('Hủy'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                ),
              ),
            ],
          )
        else if (_advanced)
          ElevatedButton.icon(
            // AUDIT-1.21.0 #7: preflight model TRƯỚC khi xuống native.
            onPressed: _generateLrc,
            icon: const Icon(Icons.subtitles_outlined),
            label: Text(
              context.uiText(_useSherpa
                  ? 'Tạo lời thoại (LRC — offline, '
                      '${AsrModelRouter.languageDisplayName(_language)})'
                  : _language == 'auto'
                      ? 'Tạo lời thoại (LRC — ngôn ngữ tự động)'
                      : 'Tạo lời thoại (LRC — ${_languageLabel(context, _language)})'),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade700,
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
          ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// MORE STUDIO TOOLS SHEET (Apple Podcasts Studio — Non-duplicative)
// ═══════════════════════════════════════════════════════════════

class _AdvancedSheet extends StatelessWidget {
  final ScrollController scrollController;
  final PlayerProvider player;
  final Widget voiceControl;
  final VoidCallback onOpenAiSheet;
  final VoidCallback onClose;
  final VoidCallback onLrcApplied;

  const _AdvancedSheet({
    required this.scrollController,
    required this.player,
    required this.voiceControl,
    required this.onOpenAiSheet,
    required this.onClose,
    required this.onLrcApplied,
  });

  static String _fmtPos(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _quickMark(BuildContext context) async {
    final path = player.currentSongPath;
    if (path == null) return;
    HapticFeedback.lightImpact();
    final soundlist = context.read<SoundlistProvider>();
    if (!soundlist.isLoaded) {
      await soundlist.load();
    }
    final mark = await soundlist.addMark(
      audioPath: path,
      position: player.state.position,
    );
    if (!context.mounted) return;
    onClose();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            context.uiText('📌 Đã đánh dấu ${_fmtPos(player.state.position)}'),
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.warning,
          action: SnackBarAction(
            label: context.uiText('Ghi chú'),
            textColor: Colors.black,
            onPressed: () {
              showEditMarkSheet(
                context,
                soundlist: soundlist,
                mark: mark,
              );
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
        ),
        child: CustomScrollView(
          controller: scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
                    child: Row(
                      children: [
                        const SizedBox(width: 40),
                        Expanded(
                          child: Column(
                            children: [
                              Container(
                                width: 40,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Colors.white30,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                context.uiText('Tiện ích phòng nghe'),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: context.uiText('Ẩn'),
                          onPressed: onClose,
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white54,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                  // 1) Hành động nhanh: Đánh dấu mốc hiện tại & Mở Âm mục / Hàng đợi
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          key: const Key('listen-more-add-mark'),
                          avatar: Icon(
                            Icons.bookmark_add_outlined,
                            size: 15,
                            color: AppColors.warning,
                          ),
                          label: Text(context.uiText('Đánh dấu mốc hiện tại')),
                          onPressed: () => _quickMark(context),
                        ),
                        ActionChip(
                          key: const Key('listen-more-open-ai'),
                          avatar: const Icon(
                            Icons.auto_awesome_rounded,
                            size: 15,
                            color: Color(0xFF64B5F6),
                          ),
                          label: Text(context.uiText('Tạo & sửa lời AI')),
                          onPressed: onOpenAiSheet,
                        ),
                        ActionChip(
                          avatar: const Icon(
                            Icons.queue_music_rounded,
                            size: 15,
                            color: Colors.white70,
                          ),
                          label: Text(context.uiText('Danh sách đang phát')),
                          onPressed: () {
                            onClose();
                            showPlaybackQueueSheet(context);
                          },
                        ),
                      ],
                    ),
                  ),
                  const _SheetDivider(),

                  // 2) Chế độ lặp cả bài (tách bạch với A–B đoạn ngắn ở thanh chính)
                  _SheetSection(
                    title: context.uiText('Lặp lại bài nghe'),
                    icon: Icons.repeat_rounded,
                    iconColor: AppColors.success,
                    child: Consumer<PlayerProvider>(
                      builder: (_, p, __) => _RepeatPanel(player: p),
                    ),
                  ),
                  const _SheetDivider(),

                  // 3) Hẹn giờ ngủ
                  _SheetSection(
                    title: context.uiText('Hẹn giờ ngủ'),
                    icon: Icons.bedtime_outlined,
                    iconColor: TabPalette.listen.color,
                    child: Consumer<PlayerProvider>(
                      builder: (_, p, __) => _SleepPanel(player: p),
                    ),
                  ),
                  const _SheetDivider(),

                  // 4) Trình chỉnh sửa LRC & Giọng nói rảnh tay
                  _SheetSection(
                    title: context.uiText('Điều khiển bằng giọng nói'),
                    icon: Icons.mic_none_rounded,
                    iconColor: TabPalette.listen.color,
                    child: voiceControl,
                  ),
                  const _SheetDivider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                    child: LrcEditorPanel(
                      initiallyExpanded: false,
                      title: 'LRC Editor',
                      onLrcApplied: onLrcApplied,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final Widget child;

  const _SheetSection({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 14, color: iconColor),
            const SizedBox(width: 6),
            Text(title,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[500],
                  letterSpacing: 0.5,
                )),
          ]),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _SheetDivider extends StatelessWidget {
  const _SheetDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: 16,
      endIndent: 16,
      color: Colors.white.withValues(alpha: 0.06),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// BONG BÓNG TIẾN TRÌNH TỰ TẠO MỤC LỤC (chạy nền)
// ═══════════════════════════════════════════════════════════════

class _AutoTocBubble extends StatelessWidget {
  final String status;
  final double progress;
  final VoidCallback onTap;

  const _AutoTocBubble({
    required this.status,
    required this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 52),
          child: Material(
            color: const Color(0xFF0E4D5C),
            borderRadius: BorderRadius.circular(20),
            elevation: 4,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: TabPalette.listen.color.withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: TabPalette.listen.color,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      context.uiText('⚡ $status'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (progress > 0) ...[
                      const SizedBox(width: 6),
                      Text(
                        context.uiText('${(progress * 100).round()}%'),
                        style: TextStyle(
                          color: TabPalette.listen.color,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Icon(Icons.menu_book, color: TabPalette.listen.color, size: 14),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

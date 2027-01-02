// ignore_for_file: unnecessary_brace_in_string_interps
// I4U18-VIDEO-LIB-001 — Màn hình phát video THẬT (video_player) với:
//  - Phụ đề overlay (SRT/VTT/ASS/LRC) đồng bộ theo vị trí phát.
//  - Reopen đúng vị trí: seek tới lastPositionMs khi mở, lưu vị trí khi
//    tạm dừng / thoát.
//  - Điều khiển: play/pause, tua ±10s, thanh tiến độ, tốc độ 0.5×–2×.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/app_spacing.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/screens/settings/stt_model_settings_screen.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../../../providers/text_provider.dart';
import '../../../screens/read_mode/sheets/read_selection_sheets.dart';
import '../../../services/external_open_service.dart';
import '../../../utils/system_insets.dart';
import '../../dictionary/widgets/dictionary_selection_action.dart';
import '../../media_tools/media_export_actions.dart';
import '../../translation/translation_service.dart';
import '../../youtube/services/yt_word_state_store.dart';
import '../models/video_ab_loop_state.dart';
import '../models/video_info.dart';
import '../services/subtitle_parser.dart';
import '../services/video_device_channel.dart';
import '../services/video_cue_translation_session.dart';
import '../services/video_cue_sample_session.dart';
import '../services/video_library_logic.dart';
import '../services/video_playback_support.dart';
import '../services/video_library_service.dart';
import '../services/video_transcript_store.dart';
import '../services/video_transcription_controller.dart';
import 'video_cue_study_sheet.dart';
import 'video_subtitle_edit_dialog.dart';
import 'video_subtitle_overlay.dart';
import 'video_subtitle_sheet.dart';
import 'video_transcript_confirmation.dart';
import 'video_transcription_dialog.dart';
import 'video_transcription_progress.dart';

class _StudyVideoCue {
  const _StudyVideoCue(this.index);
  final int index;
}

class VideoPlayerScreen extends StatefulWidget {
  final VideoInfo video;
  final Future<bool> Function(String path, String title)? onOpenAudioInListen;

  /// Optional host/test seams. Null values preserve the production backends.
  final bool? supportsInAppPlayback;
  final VideoPlayerController Function(String path)? playerControllerFactory;
  final VideoTranscriptionJob Function()? transcriptionJobFactory;
  final VideoTranscriptStore? transcriptStore;

  const VideoPlayerScreen({
    super.key,
    required this.video,
    this.onOpenAudioInListen,
    this.supportsInAppPlayback,
    this.playerControllerFactory,
    this.transcriptionJobFactory,
    this.transcriptStore,
  });

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  bool _initFailed = false;
  /// PSRC-220 — nền tảng này KHÔNG có plugin `video_player` (Linux/Windows):
  /// không thử khởi tạo controller, phát bằng trình phát của hệ điều hành.
  bool _externalOnly = false;
  bool _showControls = true;
  double _speed = 1.0;
  List<SubtitleCue> _cues = const [];
  List<SubtitleCue> _originalCues = const [];
  VideoTranscript? _generatedTranscript;
  bool _usingGenerated = false;
  late Future<void> _subtitleLoad;
  late Future<void> _playerInit;
  late VideoInfo _transcriptVideo;
  String? _activeSource;
  SubtitleCue? _currentCue;
  VideoCueTranslationSnapshot? _translation;
  VideoAbLoopState _abLoop = VideoAbLoopState.empty;
  bool _loopRewindPending = false;
  bool _cueSampleOpen = false;
  bool _resumed = false;
  Timer? _saveTimer;
  VideoTranscriptionController? _transcription;
  bool _transcriptionStarting = false;
  bool _transcriptSaveInProgress = false;
  int _transcriptionStartGeneration = 0;
  int _transcriptSaveGeneration = 0;
  bool _leaving = false;
  int _videoRevision = 0;
  int _subtitleRevision = 0;
  int _lifecycleRevision = 0;
  Future<void> _subtitleMutationTail = Future<void>.value();

  VideoTranscriptStore get _transcriptStore =>
      widget.transcriptStore ?? VideoTranscriptStore.instance;

  /// A subtitle mutation claims a new revision before its first await. A job
  /// applies only with the revision captured when that job was started.
  int _claimSubtitleMutation({int? expected}) {
    if (expected != null && expected != _subtitleRevision) return -1;
    return ++_subtitleRevision;
  }

  bool _isSubtitleCurrent(int revision) =>
      mounted && !_leaving && revision == _subtitleRevision;

  Future<void> _runSubtitleMutation(
    int revision,
    Future<void> Function(bool Function() isCurrent) action,
  ) async {
    await _runSubtitleMutationValue<Object?>(
      revision,
      (isCurrent) async {
        await action(isCurrent);
        return null;
      },
    );
  }

  /// Serializes persistent subtitle changes. A newer request invalidates the
  /// older request even while the older one is waiting for file I/O.
  Future<T?> _runSubtitleMutationValue<T>(
    int revision,
    Future<T> Function(bool Function() isCurrent) action,
  ) {
    final completer = Completer<T?>();
    final previous = _subtitleMutationTail;
    final tail = previous.catchError((Object _) {}).then((_) async {
      if (!_isSubtitleCurrent(revision)) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      try {
        final value = await action(() => _isSubtitleCurrent(revision));
        if (!completer.isCompleted) {
          completer.complete(_isSubtitleCurrent(revision) ? value : null);
        }
      } catch (error, stack) {
        if (!completer.isCompleted) {
          completer.completeError(error, stack);
        }
      }
    });
    _subtitleMutationTail = tail;
    return completer.future;
  }

  static const _accent = AppColors.categoryVideo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // PSRC-220 (audit 1.28.0): trên Linux/Windows `video_player` chưa có
    // plugin ⇒ `VideoPlayerController.initialize()` ném `UnimplementedError`
    // và màn hình chỉ hiện "Không phát được video này". Biết trước điều đó để
    // KHÔNG đi vào nhánh lỗi và đưa ra đường xem được thật.
    _transcriptVideo = widget.video;
    final supportsInAppPlayback = widget.supportsInAppPlayback ??
        VideoPlaybackSupport.supportsInAppPlayback;
    if (!supportsInAppPlayback) {
      _externalOnly = true;
      _playerInit = Future.value();
    } else {
      _playerInit = _initPlayer();
    }
    _subtitleLoad = _loadSubtitle();
  }

  @override
  void didUpdateWidget(covariant VideoPlayerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldSources = oldWidget.video.effectiveSourceUris;
    final newSources = widget.video.effectiveSourceUris;
    final sourcesChanged = oldSources.length != newSources.length ||
        oldSources.entries.any((entry) => newSources[entry.key] != entry.value);
    final playbackChanged = oldWidget.video.id != widget.video.id ||
        oldWidget.video.filePath != widget.video.filePath ||
        oldWidget.video.sizeBytes != widget.video.sizeBytes ||
        oldWidget.video.dateModified != widget.video.dateModified ||
        sourcesChanged;
    final subtitleChanged = oldWidget.video.subtitlePath !=
        widget.video.subtitlePath;
    if (!playbackChanged && !subtitleChanged) return;

    _subtitleRevision++;
    _transcriptVideo = widget.video;
    _transcriptionStartGeneration++;
    _transcriptSaveGeneration++;
    _transcriptionStarting = false;
    _transcriptSaveInProgress = false;
    _originalCues = const [];
    _generatedTranscript = null;
    _usingGenerated = false;
    _cues = const [];
    _translation = null;
    _currentCue = null;

    // A result belongs to the source snapshot used by its job. Never leave
    // that job alive to publish into a different video or subtitle version.
    final previous = _transcription;
    _transcription = null;
    _releaseTranscription(previous);

    if (playbackChanged) {
      _videoRevision++;
      _lifecycleRevision++;
      _activeSource = null;
      _saveTimer?.cancel();
      _saveTimer = null;
      _resumed = false;
      _initFailed = false;
      _subtitleMutationTail = Future<void>.value();

      final previousController = _controller;
      _controller = null;
      previousController?.removeListener(_onTick);
      if (previousController != null) unawaited(previousController.dispose());

      // didUpdateWidget is already inside a build, so assign the new futures
      // directly rather than calling setState again.
      if (widget.supportsInAppPlayback ??
          VideoPlaybackSupport.supportsInAppPlayback) {
        _externalOnly = false;
        _playerInit = _initPlayer();
      } else {
        _externalOnly = true;
        _playerInit = Future<void>.value();
      }
    }
    // A subtitle-only update keeps the current player and playback position;
    // only the subtitle snapshot and any in-flight result are invalidated.
    _subtitleLoad = _loadSubtitle();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _lifecycleRevision++;
      // Background execution is not promised by this flow. Stop cooperatively
      // instead of leaving a hidden native job or a false continuation claim.
      _transcription?.cancel();
    }
  }

  /// Mở tệp bằng trình phát của hệ điều hành (`xdg-open` / `explorer` / `open`).
  Future<void> _openExternally() async {
    final opened = await openFileExternally(widget.video.filePath);
    if (!mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText('Không mở được trình phát hệ thống')),
        backgroundColor: Colors.orange,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _initPlayer() async {
    final revision = _videoRevision;
    final video = widget.video;
    bool current() => mounted && !_leaving && revision == _videoRevision;
    try {
      // A physical video can be indexed through both SAF and MediaStore.
      // If one permission was revoked, try its other known URI without
      // changing the stable library id or saved playback position.
      VideoPlayerController? selected;
      final candidates = <String>{
        video.filePath,
        ...video.effectiveSourceUris.values,
      };
      for (final path in candidates) {
        if (!current()) return;
        final candidate = widget.playerControllerFactory?.call(path) ??
            (path.startsWith('content://')
                ? VideoPlayerController.contentUri(Uri.parse(path))
                : VideoPlayerController.file(File(path)));
        try {
          await candidate.initialize();
          if (!current()) {
            await candidate.dispose();
            return;
          }
          selected = candidate;
          _activeSource = path;
          break;
        } catch (_) {
          await candidate.dispose();
        }
      }
      if (selected == null) throw StateError('No accessible video source');
      final controller = selected;
      if (!current()) {
        await controller.dispose();
        return;
      }
      controller.addListener(_onTick);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);

      // Reopen đúng vị trí: seek tới vị trí phát gần nhất (nếu đáng kể).
      final resumeMs = video.lastPositionMs;
      if (resumeMs > 5000 &&
          resumeMs < controller.value.duration.inMilliseconds - 3000) {
        await controller.seekTo(Duration(milliseconds: resumeMs));
        if (!current()) {
          if (identical(_controller, controller)) {
            _controller = null;
            controller.removeListener(_onTick);
            await controller.dispose();
          }
          return;
        }
      }
      _resumed = true;
      await controller.play();
      if (!current()) {
        if (identical(_controller, controller)) {
          _controller = null;
          controller.removeListener(_onTick);
          await controller.dispose();
        }
        return;
      }
      // Lưu vị trí định kỳ để không mất khi app bị kill.
      _saveTimer = Timer.periodic(const Duration(seconds: 5), (_) => _persistPosition());
    } catch (e) {
      if (!current()) return;
      setState(() => _initFailed = true);
    }
  }

  Future<void> _loadSubtitle() async {
    final revision = _videoRevision;
    final subtitleRevision = _subtitleRevision;
    final video = widget.video;
    bool current() => mounted && !_leaving && revision == _videoRevision &&
        subtitleRevision == _subtitleRevision;
    var original = <SubtitleCue>[];
    final sub = video.subtitlePath;
    if (sub != null && sub.isNotEmpty) {
      try {
        String? readable = sub;
        if (sub.startsWith('content://')) {
          readable = await VideoDeviceChannel.copyContentToCache(sub);
          if (!current()) return;
        }
        if (readable != null) {
          final content = await File(readable).readAsString();
          if (!current()) return;
          original = SubtitleParser.parse(
            content,
            ext: VideoLibraryLogic.extensionOf(sub),
          );
        }
      } catch (_) {
        // A corrupt or inaccessible subtitle must not prevent video playback.
      }
    }
    VideoTranscript? generated;
    var transcriptVideo = video;
    try {
      // Inspect the same URI that actually opened, not merely a stale library
      // scan. Unknown metadata remains best-effort, not a fingerprint.
      await _playerInit;
      if (!current()) return;
      final source = _activeSource;
      if (source != null) {
        var size = 0;
        DateTime? modified;
        if (source.startsWith('content://')) {
          final metadata = await VideoDeviceChannel.sourceMetadata(source);
          if (!current()) return;
          size = metadata?['sizeBytes'] ?? 0;
          final ms = metadata?['modifiedMs'];
          if (ms != null) modified = DateTime.fromMillisecondsSinceEpoch(ms);
        } else {
          final stat = await File(source).stat();
          if (!current()) return;
          if (stat.type == FileSystemEntityType.file) {
            size = stat.size;
            modified = stat.modified;
          }
        }
        transcriptVideo = video.copyWith(
          filePath: source,
          sizeBytes: size > 0 ? size : video.sizeBytes,
          dateModified: modified,
        );
      }
      generated = await _transcriptStore.load(transcriptVideo);
      if (!current()) return;
    } catch (error) {
      if (!current()) return;
      debugPrint('[Video] saved transcript unavailable: $error');
    }
    if (!current()) return;
    setState(() {
      _transcriptVideo = transcriptVideo;
      _originalCues = original;
      _generatedTranscript = generated;
      _usingGenerated = generated?.enabled ?? false;
      _cues = _usingGenerated ? generated!.cues : original;
      _translation = null;
      _currentCue = SubtitleParser.cueAt(
        _cues,
        _controller?.value.position ?? Duration.zero,
      );
    });
  }

  void _onTick() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final position = c.value.position;
    if (_cues.isNotEmpty) {
      final cue = SubtitleParser.cueAt(_cues, position);
      if (cue != _currentCue && mounted) {
        setState(() => _currentCue = cue);
      }
    } else if (mounted) {
      setState(() {});
    }

    // The native player position is the loop clock. Wait until its seek back
    // to A is reflected before allowing another wrap (avoids seek storms).
    final start = _abLoop.a;
    if (_loopRewindPending && start != null &&
        position <= start + const Duration(milliseconds: 250)) {
      _loopRewindPending = false;
    }
    final target = _cueSampleOpen ? null : _abLoop.wrapTarget(position);
    if (target != null && !_loopRewindPending) {
      _loopRewindPending = true;
      unawaited(c.seekTo(target));
    }
  }

  void _markLoopA() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    setState(() {
      _abLoop = _abLoop.markA(c.value.position, c.value.duration);
      _loopRewindPending = false;
    });
  }

  void _markLoopB() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final next = _abLoop.markB(c.value.position, c.value.duration);
    if (next == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText('Đặt B cách A ít nhất 0,3 giây')),
        ),
      );
      return;
    }
    setState(() {
      _abLoop = next;
      _loopRewindPending = true;
    });
    unawaited(c.seekTo(next.a!));
  }

  void _loopCurrentCue() {
    final c = _controller;
    final cue = _currentCue;
    if (c == null || cue == null || !c.value.isInitialized) return;
    final next = VideoAbLoopState.empty
        .markA(cue.start, c.value.duration)
        .markB(cue.end, c.value.duration);
    if (next == null) return;
    setState(() {
      _abLoop = next;
      _loopRewindPending = true;
    });
    unawaited(c.seekTo(next.a!));
  }

  void _clearLoop() {
    setState(() {
      _abLoop = VideoAbLoopState.empty;
      _loopRewindPending = false;
    });
  }

  Future<void> _seekToSubtitle(
    VideoPlayerController controller,
    Duration position,
  ) async {
    final duration = controller.value.duration;
    final target = position < Duration.zero
        ? Duration.zero
        : position > duration ? duration : position;
    final a = _abLoop.a;
    final b = _abLoop.b;
    // Do not let an old A–B range undo a seek to a different sentence.
    if (_abLoop.isActive && a != null && b != null &&
        (target < a || target >= b)) {
      _clearLoop();
    }
    _loopRewindPending = true;
    try {
      await controller.seekTo(target);
    } catch (error) {
      debugPrint('[Video] subtitle seek failed: $error');
    } finally {
      _loopRewindPending = false;
    }
  }

  Future<void> _showSubtitles() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final videoRevision = _videoRevision;
    bool currentPlayer() => mounted && !_leaving &&
        videoRevision == _videoRevision && identical(_controller, controller);
    await _subtitleLoad;
    if (!currentPlayer()) return;
    while (currentPlayer()) {
      final action = await showAppGlassModalSheet<Object>(
        // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
        backgroundColor: AppSurfaceTone.modal,
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) {
          final tp = sheetContext.read<TextProvider>();
          final sourceCode = tp.translationSourceIsPinned
              ? tp.translationSourceLanguage.translationCode : 'AUTO';
          final target = tp.translationTargetLanguage;
          final languageKey = '$sourceCode|${target.translationCode}';
          final sheetCues = _cues;
          return SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.7,
            child: VideoSubtitleSheet(
              cues: sheetCues,
              player: controller,
              translationTarget: target.pickerLabel,
              translationKey: languageKey,
              initialTranslation: _translation,
              onTranslationChanged: (snapshot) {
                if (!mounted || !identical(_cues, sheetCues)) return;
                final settings = context.read<TextProvider>();
                final source = settings.translationSourceIsPinned
                    ? settings.translationSourceLanguage.translationCode : 'AUTO';
                if ('$source|${settings.translationTargetLanguage.translationCode}' != languageKey) return;
                setState(() => _translation = snapshot);
              },
              translateCue: (text) async {
                final result = await TranslationService().translateText(
                  text, sourceLang: sourceCode, targetLang: target.translationCode,
                  recordActivity: false,
                );
                if (!result.isSuccess || result.engineName == 'same-language') return null;
                return result.translatedText;
              },
              onSeek: (position) => unawaited(_seekToSubtitle(controller, position)),
              onGenerate: kIsWeb ? null : () => Navigator.pop(sheetContext, 'generate'),
              onEdit: _usingGenerated ? (index) => Navigator.pop(sheetContext, index) : null,
              onStudy: (index) => Navigator.pop(sheetContext, _StudyVideoCue(index)),
              onToggleSource: _generatedTranscript == null || _originalCues.isEmpty
                  ? null : () => Navigator.pop(sheetContext, 'toggle'),
              onRestorePrevious: _generatedTranscript?.hasPrevious == true
                  ? () => Navigator.pop(sheetContext, 'restore') : null,
              usingGenerated: _usingGenerated,
              onCreateInListen: widget.onOpenAudioInListen == null
                  ? null : () => Navigator.pop(sheetContext, 'listen'),
            ),
          );
        },
      );
      if (!currentPlayer() || action == null) return;
      if (action == 'generate') {
        await _startVideoTranscription(controller);
        // The transcription panel is non-modal. Do not immediately reopen the
        // subtitle sheet and put a modal barrier back over the player.
        return;
      } else if (action is _StudyVideoCue) {
        if (action.index < 0 || action.index >= _cues.length) continue;
        final cue = _cues[action.index];
        final text = cue.text;
        await controller.pause();
        if (!currentPlayer()) return;
        final sample = VideoCueSampleSession(
          transport: VideoPlayerSampleTransport(controller),
          start: cue.start, end: cue.end, speed: _speed,
        );
        _cueSampleOpen = true;
        try {
          await showAppGlassModalSheet<void>(
            context: context,
            backgroundColor: AppSurfaceTone.modal,
            isScrollControlled: true,
            builder: (sheetContext) => VideoCueStudySheet(
              text: text,
              sampleSession: sample,
              wordStateStore: YtWordStateStore.instance,
              onDictionary: (selection) => openDictionarySelection(
                sheetContext, selection, source: 'video_subtitle',
              ),
              onTranslate: (selection) {
                // Read the user's language choices, but never change the Read
                // document, current line or selection.
                final tp = sheetContext.read<TextProvider>();
                unawaited(ReadSelectionTranslateSheet.show(
                  sheetContext,
                  text: selection,
                  targetCode: tp.translationTargetLanguage.translationCode,
                  sourceCode: tp.translationSourceIsPinned
                      ? tp.translationSourceLanguage.translationCode : null,
                ));
              },
            ),
          );
        } finally {
          await sample.close();
          _cueSampleOpen = false;
        }
        // Keep playback paused until the user explicitly resumes it.
      } else if (action is int) {
        if (action < 0 || action >= _cues.length || !_usingGenerated) continue;
        final revision = _subtitleRevision;
        final cuesSnapshot = _cues;
        final edited = await showVideoSubtitleEditDialog(
          context,
          cuesSnapshot[action],
          controller.value.duration,
        );
        if (!currentPlayer() || revision != _subtitleRevision ||
            !identical(_cues, cuesSnapshot)) return;
        if (edited != null) {
          final cues = [...cuesSnapshot]..[action] = edited;
          cues.sort((a, b) => a.start.compareTo(b.start));
          await _saveGeneratedTranscript(cues, expectedRevision: revision);
        }
      } else if (action == 'restore') {
        final revision = _claimSubtitleMutation();
        if (revision < 0) return;
        try {
          final restored = await _runSubtitleMutationValue<VideoTranscript>(
            revision,
            (isCurrent) => _transcriptStore.restorePrevious(
              _transcriptVideo,
              isCurrent: isCurrent,
            ),
          );
          if (!currentPlayer() || restored == null ||
              !_isSubtitleCurrent(revision)) {
            return;
          }
          setState(() {
            _generatedTranscript = restored;
            _usingGenerated = true;
            _cues = restored.cues;
            _translation = null;
            _currentCue = SubtitleParser.cueAt(_cues, controller.value.position);
          });
        } catch (error) {
          debugPrint('[Video] restore transcript failed: $error');
          if (_isSubtitleCurrent(revision)) _subtitleSaveError();
        }
      } else if (action == 'toggle') {
        final revision = _claimSubtitleMutation();
        if (revision < 0) return;
        final enabled = !_usingGenerated;
        final generated = _generatedTranscript;
        final original = _originalCues;
        try {
          await _runSubtitleMutation(
            revision,
            (isCurrent) => _transcriptStore.setEnabled(
              _transcriptVideo,
              enabled,
              isCurrent: isCurrent,
            ),
          );
          if (!currentPlayer() || !_isSubtitleCurrent(revision) ||
              (enabled && generated == null)) return;
          setState(() {
            _usingGenerated = enabled;
            _cues = enabled ? generated!.cues : original;
            _translation = null;
            _currentCue = SubtitleParser.cueAt(_cues, controller.value.position);
          });
        } catch (error) {
          debugPrint('[Video] change subtitle source failed: $error');
          if (_isSubtitleCurrent(revision)) _subtitleSaveError();
        }
      } else if (action == 'listen') {
        await _createTranscriptInListen();
        return;
      } else {
        return;
      }
    }
  }

  void _releaseTranscription(VideoTranscriptionController? transcription) {
    if (transcription == null) return;
    transcription.shutdown();
    // Let ListenableBuilder remove its listener before disposing the notifier.
    WidgetsBinding.instance.addPostFrameCallback((_) => transcription.dispose());
  }

  Future<void> _startVideoTranscription(VideoPlayerController player) async {
    if (_leaving || !identical(_controller, player) ||
        _transcriptionStarting || _transcriptSaveInProgress) return;
    final existing = _transcription;
    if (existing != null && !existing.isClosed) {
      // A second tap reopens the existing attempt; it never starts a neighbor.
      existing.show();
      return;
    }
    if (existing != null) {
      final previous = existing;
      _transcription = null;
      if (mounted) setState(() {});
      _releaseTranscription(previous);
    }

    final videoRevision = _videoRevision;
    final subtitleRevision = _subtitleRevision;
    final lifecycleRevision = _lifecycleRevision;
    bool flowCurrent() => mounted && !_leaving &&
        identical(_controller, player) &&
        videoRevision == _videoRevision &&
        subtitleRevision == _subtitleRevision &&
        lifecycleRevision == _lifecycleRevision;

    final startGeneration = ++_transcriptionStartGeneration;
    _transcriptionStarting = true;
    try {
      // Do not start from an incomplete subtitle snapshot. The revision checks
      // also cover a route/video change while this future is pending.
      await _subtitleLoad;
      if (!flowCurrent()) return;
      final hasExistingSubtitle = _generatedTranscript != null ||
          _originalCues.isNotEmpty ||
          (widget.video.subtitlePath?.isNotEmpty ?? false) ||
          (_transcriptVideo.subtitlePath?.isNotEmpty ?? false);
      if (hasExistingSubtitle) {
        final confirmed = await confirmVideoTranscriptReplacement(context);
        if (!flowCurrent() || !confirmed) return;
      }
      final selected = await showVideoTranscriptionOptions(context);
      if (selected == null || !flowCurrent()) return;

      final current = _transcription;
      if (current != null && !current.isClosed) {
        current.show();
        return;
      }

      // Do not pause or resume the player here. The user keeps the exact
      // playback state they had before opening the transcription flow.
      final video = _transcriptVideo.copyWith(duration: player.value.duration);
      final transcription = VideoTranscriptionController(
        jobFactory: widget.transcriptionJobFactory,
      );
      _transcription = transcription;
      setState(() {});
      if (!transcription.start(
        video,
        language: selected.language,
        model: selected.model,
      )) {
        transcription.dismiss();
      }
      unawaited(_consumeTranscription(
        transcription,
        videoRevision: videoRevision,
        subtitleRevision: subtitleRevision,
        lifecycleRevision: lifecycleRevision,
      ));
    } finally {
      if (startGeneration == _transcriptionStartGeneration) {
        _transcriptionStarting = false;
      }
    }
  }

  Future<void> _consumeTranscription(
    VideoTranscriptionController transcription, {
    required int videoRevision,
    required int subtitleRevision,
    required int lifecycleRevision,
  }) async {
    bool sourceCurrent() => mounted && !_leaving &&
        videoRevision == _videoRevision &&
        lifecycleRevision == _lifecycleRevision &&
        identical(_transcription, transcription) &&
        _isCurrentTranscriptSource(transcription.video ?? widget.video);
    final result = await transcription.result;
    if (!sourceCurrent()) return;

    if (result != null && subtitleRevision == _subtitleRevision &&
        _isCurrentTranscriptSource(result.video)) {
      final saveGeneration = ++_transcriptSaveGeneration;
      _transcriptSaveInProgress = true;
      try {
        await _saveGeneratedTranscript(
          result.cues,
          video: result.video,
          expectedRevision: subtitleRevision,
          isCurrent: () => sourceCurrent() &&
              _isCurrentTranscriptSource(result.video),
        );
      } finally {
        if (saveGeneration == _transcriptSaveGeneration) {
          _transcriptSaveInProgress = false;
        }
      }
    }
    if (!sourceCurrent()) return;
    setState(() => _transcription = null);
    _releaseTranscription(transcription);
  }

  bool _isCurrentTranscriptSource(VideoInfo source) {
    if (source.id != widget.video.id) return false;
    return source.filePath == _transcriptVideo.filePath ||
        source.filePath == widget.video.filePath ||
        widget.video.effectiveSourceUris.values.contains(source.filePath);
  }

  void _openTranscriptionModels() {
    final transcription = _transcription;
    if (transcription == null || _leaving) return;
    transcription.dismiss();
    if (!mounted || _leaving) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const SttModelSettingsScreen(),
    ));
  }

  Future<void> _saveGeneratedTranscript(
    List<SubtitleCue> cues, {
    VideoInfo? video,
    int? expectedRevision,
    bool Function()? isCurrent,
  }) async {
    if (isCurrent != null && !isCurrent()) return;
    final revision = _claimSubtitleMutation(expected: expectedRevision);
    if (revision < 0) return;
    try {
      await _runSubtitleMutation(revision, (subtitleCurrent) async {
        final target = video ?? _transcriptVideo;
        bool current() => subtitleCurrent() &&
            (isCurrent?.call() ?? _isCurrentTranscriptSource(target));
        if (!current()) return;
        await _transcriptStore.save(target, cues, isCurrent: current);
        if (!current()) return;
        final saved = await _transcriptStore.load(target);
        if (!current()) return;
        if (saved == null) throw StateError('Saved transcript unavailable');
        setState(() {
          _generatedTranscript = saved;
          _usingGenerated = true;
          _cues = cues;
          _translation = null;
          _currentCue = SubtitleParser.cueAt(
            cues,
            _controller?.value.position ?? Duration.zero,
          );
        });
      });
    } catch (error) {
      debugPrint('[Video] save transcript failed: $error');
      if (mounted && !_leaving &&
          (isCurrent == null || isCurrent()) &&
          revision == _subtitleRevision) {
        _subtitleSaveError();
      }
    }
  }

  void _subtitleSaveError() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.uiText('Không lưu được lời tạo tự động'))),
    );
  }

  Future<void> _createTranscriptInListen() async {
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Tạo lời trong tab Nghe')),
        content: Text(dialogContext.uiText(
          'Xuất toàn bộ âm thanh, chọn mở trong tab Nghe, rồi dùng Tạo lời. Lời tạo ở tab Nghe chưa tự gắn vào video.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.uiText('Hủy')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(dialogContext.uiText('Tiếp tục')),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) return;
    await exportAudioFromVideo(
      context,
      widget.video,
      openInListenTab: (path) => _openExportedAudioInListen(path),
    );
  }

  Future<void> _openExportedAudioInListen(
    String path, {
    Duration? sourceStart,
  }) async {
    final openInListen = widget.onOpenAudioInListen;
    if (openInListen == null) return;
    final controller = _controller;
    if (controller != null && controller.value.isPlaying) {
      await controller.pause();
      await _persistPosition();
    }
    final timestamp = sourceStart == null ? '' : ' · ${_fmt(sourceStart)}';
    final opened = await openInListen(
      path,
      '${widget.video.title}$timestamp',
    );
    if (!mounted) return;
    if (opened) {
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.uiText('Không mở được trình phát'))),
      );
    }
  }

  Future<void> _persistPosition() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || !_resumed) return;
    await VideoLibraryService.instance.updatePlayback(
      widget.video.id,
      position: c.value.position,
      duration: c.value.duration,
    );
  }

  @override
  void dispose() {
    _leaving = true;
    _videoRevision++;
    _lifecycleRevision++;
    _subtitleRevision++;
    _transcriptionStartGeneration++;
    _transcriptSaveGeneration++;
    WidgetsBinding.instance.removeObserver(this);
    final transcription = _transcription;
    _transcription = null;
    _releaseTranscription(transcription);
    _saveTimer?.cancel();
    unawaited(_persistPosition());
    final controller = _controller;
    _controller = null;
    controller?.removeListener(_onTick);
    if (controller != null) unawaited(controller.dispose());
    super.dispose();
  }

  void _togglePlay() {
    final c = _controller;
    if (c == null) return;
    setState(() {
      if (c.value.isPlaying) {
        c.pause();
        _persistPosition();
      } else {
        c.play();
      }
    });
  }

  void _seekBy(Duration delta) {
    final c = _controller;
    if (c == null) return;
    var target = c.value.position + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (target > c.value.duration) target = c.value.duration;
    c.seekTo(target);
  }

  Future<void> _setSpeed(double s) async {
    final c = _controller;
    if (c == null) return;
    await c.setPlaybackSpeed(s);
    setState(() => _speed = s);
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) {
      return '${h}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final ready = c != null && c.value.isInitialized;
    final languageKey = context.select<TextProvider, String>((settings) {
      final source = settings.translationSourceIsPinned
          ? settings.translationSourceLanguage.translationCode : 'AUTO';
      return '$source|${settings.translationTargetLanguage.translationCode}';
    });
    final translatedCue = _translation?.atPosition(
      _cues, languageKey, c?.value.position ?? Duration.zero,
    );
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(
          widget.video.title,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (ready)
            IconButton(
              tooltip: context.uiText('Phụ đề'),
              icon: const Icon(Icons.subtitles_outlined, color: Colors.white),
              onPressed: _showSubtitles,
            ),
          // AVTOOL-003 (PLAN-047 P2) — video → âm thanh (nghe trên đường).
          // PSRC-220: vẫn cho tách âm thanh khi không phát được trong app —
          // đây chính là đường dùng được trên Linux.
          if (ready || _externalOnly)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: Colors.white),
              color: const Color(0xFF1A1A2E),
              onSelected: (value) async {
                switch (value) {
                  case 'extract_audio':
                    await exportAudioFromVideo(
                      context,
                      widget.video,
                      openInListenTab: widget.onOpenAudioInListen == null
                          ? null
                          : (path) => _openExportedAudioInListen(path),
                    );
                  case 'clip_ab_audio':
                    if (c == null) return; // không có timeline trong app
                    final start = _abLoop.a;
                    final end = _abLoop.b;
                    if (start != null && end != null && end > start) {
                      await exportAudioFromVideo(
                        context,
                        widget.video,
                        clipStart: start,
                        clipDuration: end - start,
                        openInListenTab:
                            widget.onOpenAudioInListen == null
                                ? null
                                : (path) => _openExportedAudioInListen(
                                      path,
                                      sourceStart: start,
                                    ),
                      );
                    }
                  case 'clip_audio':
                    if (c == null) return; // không có timeline trong app
                    final position = c.value.position;
                    final duration = c.value.duration - position;
                    await exportAudioFromVideo(
                      context,
                      widget.video,
                      clipStart: position,
                      clipDuration: duration > const Duration(seconds: 1)
                          ? duration
                          : const Duration(seconds: 30),
                      openInListenTab: widget.onOpenAudioInListen == null
                          ? null
                          : (path) => _openExportedAudioInListen(
                                path,
                                sourceStart: position,
                              ),
                    );
                }
              },
              itemBuilder: (_) => [
                if (ready && _abLoop.isActive)
                  PopupMenuItem(
                    value: 'clip_ab_audio',
                    child: Text(
                      context.uiText('Xuất đoạn A-B'),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                PopupMenuItem(
                  value: 'extract_audio',
                  child: Text(
                    context.uiText('Tách âm thanh (toàn bộ video)'),
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
                if (ready)
                  PopupMenuItem(
                    value: 'clip_audio',
                    child: Text(
                      context.uiText('Tách âm thanh từ vị trí hiện tại'),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
              ],
            ),
          if (ready)
            PopupMenuButton<double>(
              icon: const Icon(Icons.speed, color: Colors.white),
              color: const Color(0xFF1A1A2E),
              onSelected: _setSpeed,
              itemBuilder: (_) => [
                for (final s in [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
                  PopupMenuItem(
                    value: s,
                    child: Text(
                      context.uiText('${s}×${s == _speed ? '  ✓' : ''}'),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
              ],
            ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _showControls = !_showControls),
              child: Container(
                color: Colors.black,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (ready)
                      Center(
                        child: AspectRatio(
                          aspectRatio: c.value.aspectRatio,
                          child: VideoPlayer(c),
                        ),
                      )
                    else if (_externalOnly)
                      _buildExternalOnly()
                    else if (_initFailed)
                      _buildError()
                    else
                      const CircularProgressIndicator(color: _accent),

                    // Phụ đề overlay.
                    if (_currentCue != null)
                      Positioned(
                        left: 16,
                        right: 16,
                        // SAFE-INSET-001: phụ đề không được chìm dưới thanh
                        // điều hướng hệ thống ở chế độ toàn màn hình.
                        bottom: bottomInsetOffset(context, 16),
                        child: VideoSubtitleOverlay(
                          text: _currentCue!.text,
                          translation: translatedCue,
                        ),
                      ),

                    // Nút play lớn khi đang tạm dừng.
                    if (ready && !c.value.isPlaying)
                      GestureDetector(
                        onTap: _togglePlay,
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.play_arrow,
                              color: Colors.white, size: 40),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
              if (_showControls && ready) _buildControls(c),
            ],
          ),
          if (_transcription != null)
            Positioned(
              top: AppSpacing.sm,
              left: AppSpacing.sm,
              right: AppSpacing.sm,
              child: VideoTranscriptionProgressPanel(
                controller: _transcription!,
                onOpenModels: _openTranscriptionModels,
              ),
            ),
        ],
      ),
    );
  }

  /// PSRC-220 — màn hình thay thế khi nền tảng không có bộ phát trong app.
  ///
  /// Nói đúng nguyên nhân (thiếu backend, không phải file hỏng) và đưa ra
  /// việc làm được ngay: mở bằng trình phát của hệ điều hành. Tách âm thanh
  /// vẫn dùng được qua menu ⋮ vì việc đó do FFmpeg làm, không cần bộ phát.
  Widget _buildExternalOnly() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.movie_outlined, size: 64, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(
            context.uiText(VideoPlaybackSupport.externalOnlyReasonKey),
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey[300], fontSize: 14),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _openExternally,
            icon: const Icon(Icons.open_in_new),
            label: Text(context.uiText('Mở bằng trình phát của hệ thống')),
          ),
          const SizedBox(height: 8),
          Text(
            context.uiText(
              'Vẫn tách được âm thanh bằng menu ⋮ để nghe trong tab Nghe.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey[500], fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: 64, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(
            context.uiText('Không phát được video này'),
            style: TextStyle(color: Colors.grey[400], fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildControls(VideoPlayerController c) {
    final pos = c.value.position;
    final dur = c.value.duration;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      color: AppSurfaceTone.elevated,
      child: Column(
        children: [
          Row(
            children: [
              Text(_fmt(pos),
                  style: TextStyle(color: Colors.grey[400], fontSize: 11)),
              Expanded(
                child: SliderTheme(
                  data: SliderThemeData(
                    activeTrackColor: _accent,
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                    thumbColor: _accent,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 6),
                    trackHeight: 3,
                  ),
                  child: Slider(
                    value: dur.inMilliseconds > 0
                        ? (pos.inMilliseconds / dur.inMilliseconds)
                            .clamp(0.0, 1.0)
                        : 0.0,
                    onChanged: (v) => c.seekTo(
                        Duration(milliseconds: (v * dur.inMilliseconds).toInt())),
                  ),
                ),
              ),
              Text(_fmt(dur),
                  style: TextStyle(color: Colors.grey[400], fontSize: 11)),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 0,
            children: [
              Tooltip(
                message: context.uiText('Đặt A tại vị trí phát'),
                child: TextButton.icon(
                  onPressed: _markLoopA,
                  icon: const Icon(Icons.looks_one_rounded, size: 18),
                  label: const Text('A'),
                  style: TextButton.styleFrom(
                    foregroundColor: _abLoop.hasA ? Colors.amber : Colors.white70,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
              Tooltip(
                message: context.uiText('Đặt B tại vị trí phát'),
                child: TextButton.icon(
                  onPressed: _abLoop.hasA ? _markLoopB : null,
                  icon: const Icon(Icons.looks_two_rounded, size: 18),
                  label: const Text('B'),
                  style: TextButton.styleFrom(
                    foregroundColor: _abLoop.isActive ? Colors.amber : Colors.white70,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
              if (_abLoop.isActive)
                Chip(
                  avatar: const Icon(Icons.repeat_rounded, size: 16),
                  label: Text(
                    '${_fmt(_abLoop.a!)} → ${_fmt(_abLoop.b!)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: _accent.withValues(alpha: 0.22),
                  side: BorderSide.none,
                  labelStyle: const TextStyle(color: Colors.white),
                ),
              if (_abLoop.hasA)
                IconButton(
                  tooltip: context.uiText('Xóa A-B'),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  color: Colors.white70,
                  onPressed: _clearLoop,
                ),
              if (_currentCue != null && _cues.isNotEmpty)
                TextButton.icon(
                  onPressed: _loopCurrentCue,
                  icon: const Icon(Icons.subtitles_rounded, size: 18),
                  label: Text(context.uiText('Lặp câu')),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white70,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.replay_10,
                    color: Colors.white, size: 28),
                onPressed: () => _seekBy(const Duration(seconds: -10)),
              ),
              const SizedBox(width: 16),
              GestureDetector(
                onTap: _togglePlay,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: _accent,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    c.value.isPlaying ? Icons.pause : Icons.play_arrow,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              IconButton(
                icon: const Icon(Icons.forward_10,
                    color: Colors.white, size: 28),
                onPressed: () => _seekBy(const Duration(seconds: 10)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

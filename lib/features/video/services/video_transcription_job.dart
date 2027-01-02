import 'dart:async';
import 'dart:io';

import 'package:in4up_stt/models/stt_config.dart';
import 'package:in4up_stt/models/stt_model_info.dart';
import 'package:in4up_stt/models/stt_result.dart';
import 'package:in4up_stt/stt_service_facade.dart';
import 'package:in4up_stt/utils/free_space.dart';
import 'package:in4up_stt/utils/src/ffmpeg_runner.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../screens/listen_mode/models/recent_audio.dart';
import '../../../services/audio_import_service.dart';
import '../../../services/text_device_channel.dart';
import '../../media_tools/models/media_export_models.dart';
import '../../media_tools/services/media_estimates.dart';
import '../../media_tools/services/media_export_service.dart';
import '../../media_tools/services/media_ffmpeg_engine.dart';
import '../models/video_info.dart';
import 'subtitle_parser.dart';
import 'video_device_channel.dart';

/// Port for an isolated file session, allowing lifecycle and cancellation tests
/// without loading a native Whisper model.
abstract class VideoTranscriptionSession {
  Future<void> initialize();
  WhisperModelLevel? bestModel(String language);
  bool modelReady(WhisperModelLevel level);
  Stream<SttProgress> get progress;
  Future<SttTranscribeOutput> transcribe(String path, SttConfig config);
  void cancel();
  void dispose();
}

class _WhisperFileSession implements VideoTranscriptionSession {
  final SttServiceFacade _facade = SttServiceFacade.fileSession();
  @override
  Future<void> initialize() => _facade.initialize();
  @override
  WhisperModelLevel? bestModel(String language) => _facade.bestWhisperLevel(language: language);
  @override
  bool modelReady(WhisperModelLevel level) => _facade.getModelInfo(level).isReady;
  @override
  Stream<SttProgress> get progress => _facade.progressStream;
  @override
  Future<SttTranscribeOutput> transcribe(String path, SttConfig config) =>
      _facade.transcribeFile(path, config: config);
  @override
  void cancel() => _facade.cancelTranscription();
  @override
  void dispose() => _facade.dispose();
}

typedef VideoAudioExport = Future<MediaExportResult> Function({
  required String source,
  required Directory directory,
  required FfmpegCancelToken token,
  required void Function(MediaExportProgress progress) onProgress,
});

/// Owns one temporary export and one isolated offline Whisper session.
/// Cancellation is cooperative; callers must await [run] before disposal.
class VideoTranscriptionJob {
  VideoTranscriptionJob({
    VideoTranscriptionSession? session,
    Future<Directory> Function()? temporaryDirectory,
    VideoAudioExport? exportAudio,
    int? Function(String)? freeSpaceProbe,
    Future<Map<String, int>?> Function(String)? contentMetadata,
  })  : _stt = session ?? _WhisperFileSession(),
        _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory,
        _exportAudio = exportAudio ?? _exportToTemporaryDirectory,
        _freeSpaceProbe = freeSpaceProbe ?? probeFreeSpaceMB,
        _contentMetadata = contentMetadata ?? VideoDeviceChannel.sourceMetadata;

  final FfmpegCancelToken _token = FfmpegCancelToken();
  final VideoTranscriptionSession _stt;
  final Future<Directory> Function() _temporaryDirectory;
  final VideoAudioExport _exportAudio;
  final int? Function(String) _freeSpaceProbe;
  final Future<Map<String, int>?> Function(String) _contentMetadata;
  bool _cancelled = false;
  bool _started = false;

  Future<void> cancel() async {
    _cancelled = true;
    _stt.cancel();
    await _token.cancel();
  }

  void _checkCancelled() {
    if (_cancelled) throw const VideoTranscriptionException(VideoTranscriptionError.cancelled);
  }

  Future<List<SubtitleCue>> run(
    VideoInfo video, {
    required String language,
    WhisperModelLevel? model,
    void Function(VideoTranscriptionPhase phase, double? fraction)? onProgress,
  }) async {
    if (_started) throw StateError('Job already started');
    _started = true;
    Directory? work;
    StreamSubscription<SttProgress>? subscription;
    late final List<SubtitleCue> cues;
    try {
      _checkCancelled();
      onProgress?.call(VideoTranscriptionPhase.preparing, null);
      await _stt.initialize();
      _checkCancelled();
      final level = model ?? _stt.bestModel(language);
      if (level == null || !_stt.modelReady(level)) {
        throw const VideoTranscriptionException(VideoTranscriptionError.modelMissing);
      }
      if (level.isEnglishOnly && language != 'en') {
        throw const VideoTranscriptionException(VideoTranscriptionError.modelLanguage);
      }

      final cache = await _temporaryDirectory();
      _checkCancelled();
      final directory = await cache.createTemp('video_transcript_');
      work = directory;
      final estimatedAudio = MediaEstimates.estimateBytes(
        preset: MediaExportPreset.m4aAac,
        duration: video.duration,
      ) ?? 0;
      final hasContentSource = <String>{video.filePath, ...video.effectiveSourceUris.values}
          .any((source) => source.startsWith('content://'));
      final sourceCopy = hasContentSource ? video.sizeBytes : 0;
      // Leave room for Whisper's conversion/chunks in addition to source copy.
      final requiredBytes = sourceCopy + estimatedAudio * 2 + 64 * kBytesPerMB;
      final freeMb = _freeSpaceProbe(directory.path);
      if (freeMb != null && freeMb * kBytesPerMB < requiredBytes) {
        throw const VideoTranscriptionException(VideoTranscriptionError.noSpace);
      }
      MediaExportResult? exported;
      String? localSource;
      FileStat? originalStat;
      String? contentSource;
      Map<String, int>? originalContentMetadata;
      // The library may know multiple URIs for the same video. Try alternatives
      // if access was revoked, but never reuse a previous result or source path.
      for (final source in <String>{video.filePath, ...video.effectiveSourceUris.values}) {
        _checkCancelled();
        try {
          final isContent = source.startsWith('content://');
          final before = isContent ? null : await File(source).stat();
          final contentBefore = isContent ? await _contentMetadata(source) : null;
          _checkCancelled();
          final knownSize = before?.type == FileSystemEntityType.file ? before!.size : contentBefore?['sizeBytes'];
          if (knownSize != null && video.sizeBytes > 0 && video.sizeBytes != knownSize) {
            throw const VideoTranscriptionException(VideoTranscriptionError.sourceChanged);
          }
          final knownModified = before?.type == FileSystemEntityType.file
              ? before!.modified.millisecondsSinceEpoch : contentBefore?['modifiedMs'];
          final expectedModified = video.dateModified?.millisecondsSinceEpoch;
          // MediaStore reports seconds; SAF and file timestamps are usually ms.
          if (knownModified != null && expectedModified != null &&
              (knownModified - expectedModified).abs() >= 1000) {
            throw const VideoTranscriptionException(VideoTranscriptionError.sourceChanged);
          }
          exported = await _exportAudio(
            source: source,
            directory: directory,
            token: _token,
            onProgress: (progress) => onProgress?.call(
              VideoTranscriptionPhase.extracting,
              progress.totalMs > 0 ? progress.fraction : null,
            ),
          );
          if (before != null && before.type == FileSystemEntityType.file) {
            localSource = source;
            originalStat = before;
          } else if (isContent) {
            contentSource = source;
            originalContentMetadata = contentBefore;
          }
          break;
        } on MediaExportException catch (error) {
          _checkCancelled();
          if (error.kind != MediaExportErrorKind.inputUnreadable) rethrow;
        }
      }
      _checkCancelled();
      if (exported == null || exported.outputPaths.isEmpty) {
        throw const VideoTranscriptionException(VideoTranscriptionError.inputUnreadable);
      }
      onProgress?.call(VideoTranscriptionPhase.transcribing, null);
      _checkCancelled();
      subscription = _stt.progress.listen((progress) {
        if (progress.status == SttFacadeStatus.processingWhisper) {
          onProgress?.call(VideoTranscriptionPhase.transcribing, progress.progress);
        }
      });
      final result = await _stt.transcribe(
        exported.outputPaths.first,
        SttConfig.deepLearning.copyWith(
          preferredEngine: SttEngineType.whisper,
          whisperModel: level,
          honorWhisperModel: model != null,
          language: language,
          generateLrc: false,
          autoFallback: false,
          cacheResults: false,
        ),
      );
      _checkCancelled();
      if (!result.success) throw const VideoTranscriptionException(VideoTranscriptionError.failed);
      if (localSource != null && originalStat != null) {
        final after = await File(localSource).stat();
        _checkCancelled();
        if (after.type != FileSystemEntityType.file ||
            after.size != originalStat.size ||
            after.modified != originalStat.modified) {
          throw const VideoTranscriptionException(VideoTranscriptionError.sourceChanged);
        }
      }
      if (contentSource != null && originalContentMetadata != null && originalContentMetadata.isNotEmpty) {
        final after = await _contentMetadata(contentSource);
        _checkCancelled();
        // Unknown values are not evidence of equality. If a provider stops
        // reporting a field it supplied initially, discard rather than publish.
        for (final entry in originalContentMetadata.entries) {
          if (after?[entry.key] != entry.value) {
            throw const VideoTranscriptionException(VideoTranscriptionError.sourceChanged);
          }
        }
      }
      cues = cuesFromSegments(result.result.segments, video.duration);
      if (cues.isEmpty) throw const VideoTranscriptionException(VideoTranscriptionError.empty);
    } finally {
      try {
        await subscription?.cancel();
      } finally {
        try {
          _stt.dispose();
        } finally {
          if (work != null) {
            try {
              await work.delete(recursive: true);
            } catch (_) {
              // Cache is app-owned; OS may reclaim it later.
            }
          }
        }
      }
    }
    // Cancellation may arrive while subscription/temp cleanup is awaiting.
    // Never return a completed transcript after the user has cancelled it.
    _checkCancelled();
    return cues;
  }

  static Future<MediaExportResult> _exportToTemporaryDirectory({
    required String source,
    required Directory directory,
    required FfmpegCancelToken token,
    required void Function(MediaExportProgress progress) onProgress,
  }) {
    final exporter = MediaExportService(
      host: _TemporaryExportHost(directory),
      materializeUri: (uri) async {
        if (!uri.startsWith('content://')) return uri;
        final dest = p.join(directory.path, 'source-video');
        final ok = await TextDeviceChannel.copyDocumentToPath(uri, dest);
        return ok ? dest : null;
      },
    );
    return exporter.export(
      MediaExportRequest(
        inputPath: source,
        preset: MediaExportPreset.m4aAac,
        inputKind: MediaExportInputKind.video,
        title: 'video_audio',
        keepLrc: false,
        registerInRecent: false,
      ),
      token: token,
      onProgress: onProgress,
    );
  }

  /// Keep the actual end timestamps, unlike LRC's inferred end-of-line.
  static List<SubtitleCue> cuesFromSegments(List<SttSegment> segments, Duration duration) {
    final cues = <SubtitleCue>[];
    for (final segment in segments) {
      final text = segment.text.trim();
      if (text.isEmpty || !segment.startSeconds.isFinite || !segment.endSeconds.isFinite) continue;
      var start = segment.startDuration;
      var end = segment.endDuration;
      if (start < Duration.zero) start = Duration.zero;
      if (duration > Duration.zero && end > duration) end = duration;
      if (end <= start) continue;
      cues.add(SubtitleCue(start: start, end: end, text: text));
    }
    cues.sort((a, b) => a.start.compareTo(b.start));
    return cues;
  }
}

enum VideoTranscriptionPhase { preparing, extracting, transcribing }
enum VideoTranscriptionError { cancelled, modelMissing, modelLanguage, inputUnreadable, sourceChanged, noSpace, empty, failed }

class VideoTranscriptionException implements Exception {
  const VideoTranscriptionException(this.kind);
  final VideoTranscriptionError kind;
}

/// Keeps intermediates private; no public export or Listen-library side effect.
class _TemporaryExportHost implements MediaExportHost {
  _TemporaryExportHost(this.directory);
  final Directory directory;

  @override
  Future<Directory> outputDirectory() async => directory;
  @override
  Future<String> adopt(AudioImportResult result) async => result.path;
  @override
  Future<String> adoptPath({required String tempPath, required String fileName}) async => tempPath;
  @override
  Future<void> addRecent(RecentAudio audio) async {}
  @override
  Future<void> rememberLrc({required String audioPath, required String lrcPath}) async {}
  @override
  Future<String?> readSourceLrc(String audioPath) async => null;
}

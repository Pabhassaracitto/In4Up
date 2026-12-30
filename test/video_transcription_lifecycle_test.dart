import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/media_tools/models/media_export_models.dart';
import 'package:in4up/features/media_tools/services/media_ffmpeg_engine.dart';
import 'package:in4up/features/video/models/video_info.dart';
import 'package:in4up/features/video/services/video_transcription_job.dart';
import 'package:in4up_stt/models/stt_config.dart';
import 'package:in4up_stt/models/stt_model_info.dart';
import 'package:in4up_stt/models/stt_result.dart';
import 'package:in4up_stt/stt_service_facade.dart';
import 'package:path/path.dart' as p;

void reportVideoTestFailure(String description, Object error, StackTrace stack) {
  final message = '$description\n$error\n$stack'
      .replaceAll('%', '%25')
      .replaceAll('\r', '%0D')
      .replaceAll('\n', '%0A');
  stderr.writeln('::error title=Video transcription test failure::$message');
}

void videoTest(String description, FutureOr<void> Function() body) {
  test(description, () async {
    try {
      await body();
    } catch (error, stack) {
      reportVideoTestFailure(description, error, stack);
      rethrow;
    }
  });
}

class FakeSession implements VideoTranscriptionSession {
  bool available = true;
  bool initialized = false;
  bool cancelled = false;
  bool disposed = false;
  void Function()? onDispose;
  SttConfig? config;
  final started = Completer<void>();
  final result = Completer<SttTranscribeOutput>();

  @override
  Future<void> initialize() async {
    initialized = true;
  }
  @override
  WhisperModelLevel? bestModel(String language) => available ? WhisperModelLevel.tiny : null;
  @override
  bool modelReady(WhisperModelLevel level) => available;
  @override
  Stream<SttProgress> get progress => const Stream.empty();
  @override
  Future<SttTranscribeOutput> transcribe(String path, SttConfig config) {
    this.config = config;
    started.complete();
    return result.future;
  }
  @override
  void cancel() => cancelled = true;
  @override
  void dispose() {
    disposed = true;
    onDispose?.call();
  }
}

SttTranscribeOutput recognized() => SttTranscribeOutput(
  success: true,
  result: SttResult(
    fullText: 'hello',
    segments: [SttSegment(id: 0, uid: 'x', startSeconds: 1, endSeconds: 2,
        text: 'hello', words: const [], avgConfidence: 1)],
    engineUsed: SttEngineType.whisper,
    language: 'en', processingTime: Duration.zero, audioFingerprint: '',
  ),
);

VideoInfo video(String path, {Map<String, String> sources = const {}}) => VideoInfo(
  id: 'video-id', title: 'video', filePath: path, sourceUris: sources,
  duration: const Duration(seconds: 10), addedAt: DateTime(2026),
);

void main() {
  late Directory root;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('video-job-test-');
  });
  tearDown(() async {
    await root.delete(recursive: true);
  });

  videoTest('cancellation during transcription keeps temp files until engine returns, then discards output', () async {
    final input = File(p.join(root.path, 'original.mp4'));
    await input.writeAsString('original');
    final session = FakeSession();
    Directory? work;
    final job = VideoTranscriptionJob(
      session: session, temporaryDirectory: () async => root, freeSpaceProbe: (_) => null,
      exportAudio: ({required source, required directory, required token, required onProgress}) async {
        work = directory;
        final audio = File(p.join(directory.path, 'audio.m4a'));
        await audio.writeAsString('audio');
        return MediaExportResult(outputPaths: [audio.path], sizeBytes: 5);
      },
    );
    final running = job.run(video(input.path), language: 'en');
    final expectation = expectLater(running, throwsA(isA<VideoTranscriptionException>().having(
      (e) => e.kind, 'kind', VideoTranscriptionError.cancelled)));
    await session.started.future;
    expect(session.config!.preferredEngine, SttEngineType.whisper);
    expect(session.config!.autoFallback, isFalse);
    expect(session.config!.generateLrc, isFalse);
    await job.cancel();
    expect(session.cancelled, isTrue);
    expect(session.disposed, isFalse);
    expect(await work!.exists(), isTrue);
    session.result.complete(recognized());
    await expectation;
    expect(session.disposed, isTrue);
    expect(await work!.exists(), isFalse);
    expect(await input.readAsString(), 'original');
  });

  videoTest('cancellation during final cleanup cannot publish the result', () async {
    final session = FakeSession();
    late final VideoTranscriptionJob job;
    job = VideoTranscriptionJob(
      session: session, temporaryDirectory: () async => root, freeSpaceProbe: (_) => null,
      exportAudio: ({required source, required directory, required token, required onProgress}) async =>
          MediaExportResult(outputPaths: [p.join(directory.path, 'audio.m4a')], sizeBytes: 1),
    );
    session.onDispose = () => unawaited(job.cancel());
    final running = job.run(video('/source'), language: 'en');
    final expectation = expectLater(running, throwsA(isA<VideoTranscriptionException>().having(
      (e) => e.kind, 'kind', VideoTranscriptionError.cancelled)));
    await session.started.future;
    session.result.complete(recognized());
    await expectation;
    expect(session.disposed, isTrue);
  });

  videoTest('missing model fails before materializing video and disposes session', () async {
    final session = FakeSession()..available = false;
    var exported = false;
    final job = VideoTranscriptionJob(
      session: session, temporaryDirectory: () async => root,
      exportAudio: ({required source, required directory, required token, required onProgress}) async {
        exported = true;
        return const MediaExportResult(outputPaths: [], sizeBytes: 0);
      },
    );
    await expectLater(job.run(video('content://provider/video'), language: 'vi'),
        throwsA(isA<VideoTranscriptionException>().having(
          (e) => e.kind, 'kind', VideoTranscriptionError.modelMissing)));
    expect(exported, isFalse);
    expect(session.disposed, isTrue);
  });

  videoTest('English-only model cannot run with auto or another language', () async {
    final session = FakeSession();
    var exported = false;
    final job = VideoTranscriptionJob(
      session: session, temporaryDirectory: () async => root,
      exportAudio: ({required source, required directory, required token, required onProgress}) async {
        exported = true;
        return const MediaExportResult(outputPaths: [], sizeBytes: 0);
      },
    );
    await expectLater(
      job.run(video('/source'), language: 'auto', model: WhisperModelLevel.tinyEn),
      throwsA(isA<VideoTranscriptionException>().having(
        (e) => e.kind, 'kind', VideoTranscriptionError.modelLanguage)),
    );
    expect(exported, isFalse);
    expect(session.disposed, isTrue);
  });

  videoTest('cancellation during export is observed before starting STT', () async {
    final session = FakeSession();
    final exportStarted = Completer<void>();
    final finishExport = Completer<void>();
    Directory? work;
    var tokenWasCancelled = false;
    final job = VideoTranscriptionJob(
      session: session, temporaryDirectory: () async => root, freeSpaceProbe: (_) => null,
      exportAudio: ({required source, required directory, required token, required onProgress}) async {
        work = directory;
        exportStarted.complete();
        await finishExport.future;
        tokenWasCancelled = token.isCancelled;
        return MediaExportResult(outputPaths: [p.join(directory.path, 'audio.m4a')], sizeBytes: 1);
      },
    );
    final running = job.run(video('content://video'), language: 'en');
    final expectation = expectLater(running, throwsA(isA<VideoTranscriptionException>().having(
      (e) => e.kind, 'kind', VideoTranscriptionError.cancelled)));
    await exportStarted.future;
    await job.cancel();
    expect(await work!.exists(), isTrue);
    finishExport.complete();
    await expectation;
    expect(tokenWasCancelled, isTrue);
    expect(session.started.isCompleted, isFalse);
    expect(session.disposed, isTrue);
    expect(await work!.exists(), isFalse);
  });

  videoTest('fallback URI is used when original permission is revoked', () async {
    final session = FakeSession();
    final sources = <String>[];
    Directory? work;
    final job = VideoTranscriptionJob(
      session: session, temporaryDirectory: () async => root, freeSpaceProbe: (_) => null,
      exportAudio: ({required source, required directory, required token, required onProgress}) async {
        sources.add(source);
        work = directory;
        if (sources.length == 1) throw const MediaExportException(MediaExportErrorKind.inputUnreadable);
        return MediaExportResult(outputPaths: [p.join(directory.path, 'audio.m4a')], sizeBytes: 1);
      },
    );
    final running = job.run(video('content://revoked', sources: {'media': 'content://usable'}), language: 'en');
    await session.started.future;
    session.result.complete(recognized());
    final cues = await running;
    expect(sources, ['content://revoked', 'content://usable']);
    expect(cues.single.text, 'hello');
    expect(session.disposed, isTrue);
    expect(await work!.exists(), isFalse);
  });

  videoTest('known stale local metadata is rejected before extraction', () async {
    final input = File(p.join(root.path, 'source.mp4'));
    await input.writeAsString('a different size');
    final session = FakeSession();
    var exported = false;
    final job = VideoTranscriptionJob(
      session: session, temporaryDirectory: () async => root, freeSpaceProbe: (_) => null,
      exportAudio: ({required source, required directory, required token, required onProgress}) async {
        exported = true;
        return const MediaExportResult(outputPaths: [], sizeBytes: 0);
      },
    );
    final stale = video(input.path).copyWith(sizeBytes: 5);
    await expectLater(job.run(stale, language: 'en'),
        throwsA(isA<VideoTranscriptionException>().having(
          (e) => e.kind, 'kind', VideoTranscriptionError.sourceChanged)));
    expect(exported, isFalse);
    expect(session.disposed, isTrue);
  });

  videoTest('stale content metadata is rejected before extraction', () async {
    final session = FakeSession();
    var exported = false;
    final job = VideoTranscriptionJob(
      session: session, temporaryDirectory: () async => root, freeSpaceProbe: (_) => null,
      contentMetadata: (_) async => {'sizeBytes': 123, 'modifiedMs': 10000},
      exportAudio: ({required source, required directory, required token, required onProgress}) async {
        exported = true;
        return const MediaExportResult(outputPaths: [], sizeBytes: 0);
      },
    );
    final stale = video('content://provider/video').copyWith(
        sizeBytes: 123, dateModified: DateTime.fromMillisecondsSinceEpoch(5000));
    await expectLater(job.run(stale, language: 'en'),
        throwsA(isA<VideoTranscriptionException>().having(
          (e) => e.kind, 'kind', VideoTranscriptionError.sourceChanged)));
    expect(exported, isFalse);
  });

  videoTest('content URI metadata change while transcribing discards cues', () async {
    final session = FakeSession();
    var modified = 1000;
    final job = VideoTranscriptionJob(
      session: session, temporaryDirectory: () async => root, freeSpaceProbe: (_) => null,
      contentMetadata: (_) async => {'sizeBytes': 123, 'modifiedMs': modified},
      exportAudio: ({required source, required directory, required token, required onProgress}) async =>
          MediaExportResult(outputPaths: [p.join(directory.path, 'audio.m4a')], sizeBytes: 1),
    );
    final running = job.run(video('content://provider/video').copyWith(sizeBytes: 123), language: 'en');
    final expectation = expectLater(running, throwsA(isA<VideoTranscriptionException>().having(
      (e) => e.kind, 'kind', VideoTranscriptionError.sourceChanged)));
    await session.started.future;
    modified = 2000;
    session.result.complete(recognized());
    await expectation;
    expect(session.disposed, isTrue);
  });

  videoTest('content metadata becoming unavailable after extraction discards cues', () async {
    final session = FakeSession();
    var readable = true;
    final job = VideoTranscriptionJob(
      session: session, temporaryDirectory: () async => root, freeSpaceProbe: (_) => null,
      contentMetadata: (_) async => readable ? {'sizeBytes': 123} : null,
      exportAudio: ({required source, required directory, required token, required onProgress}) async =>
          MediaExportResult(outputPaths: [p.join(directory.path, 'audio.m4a')], sizeBytes: 1),
    );
    final running = job.run(video('content://provider/video'), language: 'en');
    final expectation = expectLater(running, throwsA(isA<VideoTranscriptionException>().having(
      (e) => e.kind, 'kind', VideoTranscriptionError.sourceChanged)));
    await session.started.future;
    readable = false;
    session.result.complete(recognized());
    await expectation;
  });

  videoTest('local video modified while transcribing cannot publish stale cues', () async {
    final input = File(p.join(root.path, 'original.mp4'));
    await input.writeAsString('original');
    final session = FakeSession();
    final job = VideoTranscriptionJob(
      session: session, temporaryDirectory: () async => root, freeSpaceProbe: (_) => null,
      exportAudio: ({required source, required directory, required token, required onProgress}) async =>
          MediaExportResult(outputPaths: [p.join(directory.path, 'audio.m4a')], sizeBytes: 1),
    );
    final running = job.run(video(input.path), language: 'en');
    final expectation = expectLater(running, throwsA(isA<VideoTranscriptionException>().having(
      (e) => e.kind, 'kind', VideoTranscriptionError.sourceChanged)));
    await session.started.future;
    await input.writeAsString('replacement with a different size');
    session.result.complete(recognized());
    await expectation;
    expect(session.disposed, isTrue);
    expect(await input.readAsString(), 'replacement with a different size');
  });

  videoTest('cancel before run does not initialize or export', () async {
    final session = FakeSession();
    final job = VideoTranscriptionJob(session: session);
    await job.cancel();
    await expectLater(job.run(video('/not-opened'), language: 'en'),
        throwsA(isA<VideoTranscriptionException>().having(
          (e) => e.kind, 'kind', VideoTranscriptionError.cancelled)));
    expect(session.initialized, isFalse);
    expect(session.disposed, isTrue);
  });
}

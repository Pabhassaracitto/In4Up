import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/video/services/video_transcription_job.dart';
import 'package:in4up_stt/models/stt_result.dart';
import 'package:in4up/features/media_tools/models/media_export_models.dart';
import 'package:in4up/features/video/models/video_info.dart';
import 'package:in4up/features/video/services/video_transcription_controller.dart';
import 'package:in4up_stt/models/stt_config.dart';
import 'package:in4up_stt/models/stt_model_info.dart';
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

Future<T> withinTest<T>(Future<T> future) =>
    future.timeout(const Duration(seconds: 10));

SttSegment segment(double start, double end, String text) => SttSegment(
  id: 0, uid: '', startSeconds: start, endSeconds: end,
  text: text, words: const [], avgConfidence: 1,
);

class ControllerFakeSession implements VideoTranscriptionSession {
  final started = Completer<void>();
  final result = Completer<SttTranscribeOutput>();
  final disposed = Completer<void>();
  bool cancelRequested = false;
  bool isDisposed = false;
  bool throwOnDispose = false;

  @override
  Future<void> initialize() async {}

  @override
  WhisperModelLevel? bestModel(String language) => WhisperModelLevel.tiny;

  @override
  bool modelReady(WhisperModelLevel level) => true;

  @override
  Stream<SttProgress> get progress => const Stream.empty();

  @override
  Future<SttTranscribeOutput> transcribe(String path, SttConfig config) {
    if (!started.isCompleted) started.complete();
    return result.future;
  }

  @override
  void cancel() => cancelRequested = true;

  @override
  void dispose() {
    isDisposed = true;
    if (!disposed.isCompleted) disposed.complete();
    if (throwOnDispose) throw StateError('dispose failed');
  }
}

SttTranscribeOutput controllerRecognized() => SttTranscribeOutput(
      success: true,
      result: SttResult(
        fullText: 'hello',
        segments: [
          SttSegment(
            id: 0,
            uid: 'controller',
            startSeconds: 1,
            endSeconds: 2,
            text: 'hello',
            words: const [],
            avgConfidence: 1,
          ),
        ],
        engineUsed: SttEngineType.whisper,
        language: 'en',
        processingTime: Duration.zero,
        audioFingerprint: '',
      ),
    );

Future<void> waitForController(bool Function() predicate) async {
  for (var i = 0; i < 200 && !predicate(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(predicate(), isTrue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late File input;
  late VideoInfo video;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('video-controller-test-');
    input = File(p.join(root.path, 'source.mp4'));
    await input.writeAsString('original');
    video = VideoInfo(
      id: 'video-id',
      title: 'video',
      filePath: input.path,
      duration: const Duration(seconds: 10),
      addedAt: DateTime(2026),
    );
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  VideoTranscriptionJob makeJob(
    ControllerFakeSession session, {
    void Function(Directory)? onWork,
  }) {
    return VideoTranscriptionJob(
      session: session,
      temporaryDirectory: () async => root,
      freeSpaceProbe: (_) => null,
      exportAudio: ({
        required source,
        required directory,
        required token,
        required onProgress,
      }) async {
        onWork?.call(directory);
        final audio = File(p.join(directory.path, 'audio.m4a'));
        await audio.writeAsString('audio');
        return MediaExportResult(outputPaths: [audio.path], sizeBytes: 5);
      },
    );
  }

  videoTest('hide/show keeps one job and Apply returns the exact source snapshot',
      () async {
    final session = ControllerFakeSession();
    Directory? work;
    var factories = 0;
    final controller = VideoTranscriptionController(jobFactory: () {
      factories++;
      return makeJob(session, onWork: (directory) => work = directory);
    });

    expect(controller.start(video, language: 'en'), isTrue);
    expect(controller.start(video, language: 'en'), isFalse);
    await withinTest(session.started.future);
    expect(factories, 1);

    controller.hide();
    expect(controller.isVisible, isFalse);
    expect(session.isDisposed, isFalse);
    controller.show();
    expect(controller.isVisible, isTrue);

    session.result.complete(controllerRecognized());
    await waitForController(
        () => controller.state == VideoTranscriptionState.completed);
    final applied = controller.apply();
    expect(applied?.video, same(video));
    expect(applied?.cues.single.text, 'hello');
    expect((await withinTest(controller.result))?.cues.single.text, 'hello');
    expect(controller.apply(), isNull);
    expect(await input.readAsString(), 'original');
    expect(await work!.exists(), isFalse);
    controller.dispose();
  });

  videoTest('cancel followed by close discards a late native success', () async {
    final session = ControllerFakeSession();
    Directory? work;
    final controller = VideoTranscriptionController(jobFactory: () {
      return makeJob(session, onWork: (directory) => work = directory);
    });
    controller.start(video, language: 'en');
    await withinTest(session.started.future);

    controller.cancel();
    expect(controller.state, VideoTranscriptionState.cancelling);
    expect(session.cancelRequested, isTrue);
    controller.dismiss();
    expect(await withinTest(controller.result), isNull);

    session.result.complete(controllerRecognized());
    await withinTest(session.disposed.future);
    expect(controller.state, VideoTranscriptionState.closed);
    expect(await work!.exists(), isFalse);
    expect(await input.readAsString(), 'original');
    controller.dispose();
  });

  videoTest('dispose invalidates a running job and releases its temp directory',
      () async {
    final session = ControllerFakeSession();
    Directory? work;
    final controller = VideoTranscriptionController(jobFactory: () {
      return makeJob(session, onWork: (directory) => work = directory);
    });
    controller.start(video, language: 'en');
    await withinTest(session.started.future);

    controller.dispose();
    expect(await withinTest(controller.result), isNull);
    expect(session.cancelRequested, isTrue);
    session.result.complete(controllerRecognized());
    await withinTest(session.disposed.future);
    expect(session.isDisposed, isTrue);
    expect(await work!.exists(), isFalse);
    expect(await input.readAsString(), 'original');
  });
  videoTest('temp cleanup still runs when session disposal fails', () async {
    final session = ControllerFakeSession()..throwOnDispose = true;
    Directory? work;
    final job = makeJob(session, onWork: (directory) => work = directory);
    final running = job.run(video, language: 'en');
    await withinTest(session.started.future);
    final expectation = expectLater(running, throwsStateError);
    session.result.complete(controllerRecognized());
    await withinTest(expectation);
    expect(session.isDisposed, isTrue);
    expect(await work!.exists(), isFalse);
    expect(await input.readAsString(), 'original');
  });

  videoTest('segments preserve start/end, clamp to duration, sort and reject invalid', () {
    final cues = VideoTranscriptionJob.cuesFromSegments([
      segment(4, 12, ' later '),
      segment(-1, 2.5, 'first'),
      segment(6, 5, 'invalid'),
      segment(2, 3, '  '),
      segment(double.nan, 3, 'invalid'),
    ], const Duration(seconds: 10));
    expect(cues, hasLength(2));
    expect(cues.first.start, Duration.zero);
    expect(cues.first.end, const Duration(milliseconds: 2500));
    expect(cues.first.text, 'first');
    expect(cues.last.start, const Duration(seconds: 4));
    expect(cues.last.end, const Duration(seconds: 10));
    expect(cues.last.text, 'later');
  });
}

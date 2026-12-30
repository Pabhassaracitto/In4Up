import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_language.dart';
import 'package:in4up/features/video/models/video_info.dart';
import 'package:in4up/features/video/services/video_transcript_store.dart';
import 'package:in4up/features/video/widgets/video_player_screen.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import 'package:in4up/features/video/services/video_transcription_job.dart';
import 'package:in4up/features/video/widgets/video_transcript_confirmation.dart';
import 'package:in4up/features/video/widgets/video_transcription_dialog.dart';
import 'package:in4up_stt/models/stt_config.dart';
import 'package:in4up_stt/models/stt_model_info.dart';
import 'package:in4up_stt/stt_service_facade.dart';
import 'package:in4up/features/video/services/subtitle_parser.dart';
import 'package:in4up_stt/models/stt_result.dart';

class ScreenFakePlayerController extends VideoPlayerController {
  ScreenFakePlayerController() : super.file(File('/'));

  bool disposed = false;

  @override
  Future<void> initialize() async {
    value = value.copyWith(
      duration: const Duration(seconds: 10),
      isInitialized: true,
      isPlaying: true,
    );
  }

  @override
  Future<void> play() async {
    value = value.copyWith(isPlaying: true);
  }

  @override
  Future<void> pause() async {
    value = value.copyWith(isPlaying: false);
  }

  @override
  Future<void> seekTo(Duration position) async {
    value = value.copyWith(position: position);
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    value = value.copyWith(playbackSpeed: speed);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await super.dispose();
  }
}

class ScreenFakeTextProvider extends ChangeNotifier implements TextProvider {
  @override
  bool get translationSourceIsPinned => false;

  @override
  AppLanguage get translationSourceLanguage => AppLanguageCatalog.english;

  @override
  AppLanguage get translationTargetLanguage => AppLanguageCatalog.vietnamese;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class ScreenFakeTranscriptStore extends VideoTranscriptStore {
  ScreenFakeTranscriptStore(this.initial)
      : super(directory: () async => throw UnimplementedError());

  VideoTranscript? initial;
  int saveCount = 0;

  @override
  Future<VideoTranscript?> load(VideoInfo video) async => initial;

  @override
  Future<void> save(
    VideoInfo video,
    List<SubtitleCue> cues, {
    bool enabled = true,
    bool Function()? isCurrent,
  }) async {
    saveCount++;
    if (isCurrent != null && !isCurrent()) return;
    initial = VideoTranscript(
      cues: cues,
      enabled: enabled,
      hasPrevious: initial?.hasPrevious ?? false,
    );
  }
}

Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() predicate,
) async {
  for (var i = 0; i < 20 && !predicate(); i++) {
    await tester.pump();
  }
  expect(predicate(), isTrue);
}

class MissingModelSession implements VideoTranscriptionSession {
  bool disposed = false;
  @override
  Future<void> initialize() async {}
  @override
  WhisperModelLevel? bestModel(String language) => null;
  @override
  bool modelReady(WhisperModelLevel level) => false;
  @override
  Stream<SttProgress> get progress => const Stream.empty();
  @override
  Future<SttTranscribeOutput> transcribe(String path, SttConfig config) =>
      throw StateError('Should not transcribe without a model');
  @override
  void cancel() {}
  @override
  void dispose() { disposed = true; }
}

class NonModalFakeSession implements VideoTranscriptionSession {
  final started = Completer<void>();
  final result = Completer<SttTranscribeOutput>();
  final disposed = Completer<void>();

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
  void cancel() {}

  @override
  void dispose() {
    if (!disposed.isCompleted) disposed.complete();
  }
}

/// Widget tests control the native future directly. Keeping file I/O out of
/// this fixture avoids fake-async starvation; real job I/O is covered separately.
class NonModalFakeJob extends VideoTranscriptionJob {
  NonModalFakeJob(this.session) : super(session: session);

  final NonModalFakeSession session;

  @override
  Future<List<SubtitleCue>> run(
    VideoInfo video, {
    required String language,
    WhisperModelLevel? model,
    void Function(VideoTranscriptionPhase phase, double? fraction)? onProgress,
  }) async {
    onProgress?.call(VideoTranscriptionPhase.transcribing, null);
    if (!session.started.isCompleted) session.started.complete();
    try {
      final output = await session.result.future;
      return VideoTranscriptionJob.cuesFromSegments(
        output.result.segments,
        video.duration,
      );
    } finally {
      session.dispose();
    }
  }

  @override
  Future<void> cancel() async {
    session.cancel();
  }
}

SttTranscribeOutput nonModalRecognized() => SttTranscribeOutput(
      success: true,
      result: SttResult(
        fullText: 'hello',
        segments: [
          SttSegment(
            id: 0,
            uid: 'non-modal',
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

Future<void> pumpScreenUntil(
  WidgetTester tester,
  bool Function() predicate,
) async {
  for (var i = 0; i < 100 && !predicate(); i++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(predicate(), isTrue);
}

Future<void> verifyScreenInvalidatesJob(
  WidgetTester tester,
  VideoInfo Function(VideoInfo initial) replacement, {
  bool restartPlayer = true,
}) async {
  final session = NonModalFakeSession();
  final store = ScreenFakeTranscriptStore(null);
  final players = <ScreenFakePlayerController>[];
  final initial = VideoInfo(
    id: 'screen-video',
    title: 'video',
    filePath: 'content://screen-video',
    duration: const Duration(seconds: 10),
    addedAt: DateTime(2026),
  );

  Widget build(VideoInfo value) => ChangeNotifierProvider<TextProvider>.value(
        value: ScreenFakeTextProvider(),
        child: MaterialApp(
          home: VideoPlayerScreen(
            video: value,
            supportsInAppPlayback: true,
            playerControllerFactory: (path) {
              final player = ScreenFakePlayerController();
              players.add(player);
              return player;
            },
            transcriptionJobFactory: () => NonModalFakeJob(session),
            transcriptStore: store,
          ),
        ),
      );

  await tester.pumpWidget(build(initial));
  await pumpScreenUntil(
    tester,
    () => find.byIcon(Icons.subtitles_outlined).evaluate().isNotEmpty,
  );
  await tester.tap(find.byIcon(Icons.subtitles_outlined));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.auto_awesome));
  await pumpScreenUntil(tester, () => find.text('Start').evaluate().isNotEmpty);
  await tester.tap(find.text('Start'));
  await pumpScreenUntil(tester, () => session.started.isCompleted);
  expect(players, hasLength(1));
  final oldPlayer = players.single;

  await tester.pumpWidget(build(replacement(initial)));
  await tester.pump();
  if (restartPlayer) {
    expect(players, hasLength(2));
    expect(oldPlayer.disposed, isTrue);
  } else {
    expect(players, hasLength(1));
    expect(oldPlayer.disposed, isFalse);
    expect(oldPlayer.value.isPlaying, isTrue);
  }

  session.result.complete(nonModalRecognized());
  await pumpScreenUntil(tester, () => session.disposed.isCompleted);
  await tester.pump();
  expect(store.saveCount, 0);
  await tester.pumpWidget(const SizedBox.shrink());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late VideoInfo video;

  setUp(() {
    video = VideoInfo(
      id: 'video-id',
      title: 'video',
      filePath: 'content://video',
      duration: const Duration(seconds: 10),
      addedAt: DateTime(2026),
    );
  });

  VideoTranscriptionJob makeJob(NonModalFakeSession session) =>
      NonModalFakeJob(session);

  Future<void> startFlow(WidgetTester tester, NonModalFakeSession session) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    // Finish only the options route's pop transition. Do not pumpAndSettle:
    // the non-modal progress indicator intentionally keeps scheduling frames.
    for (var i = 0; i < 20 && find.text('Start').evaluate().isNotEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Start'), findsNothing);
    expect(find.text('Cancel'), findsOneWidget);
    await pumpUntil(tester, () => session.started.isCompleted);
    await tester.pump();
  }

  testWidgets('progress does not block controls and Apply returns cues',
      (tester) async {
    final session = NonModalFakeSession();
    var plays = 0;
    List<SubtitleCue>? returned;
    final done = Completer<void>();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Stack(
            children: [
              Positioned(
                left: 8,
                right: 8,
                bottom: 16,
                child: TextButton(
                  onPressed: () => plays++,
                  child: const Text('play'),
                ),
              ),
              Positioned(
                left: 8,
                right: 8,
                top: 8,
                child: TextButton(
                  onPressed: () async {
                    try {
                      returned = await showVideoTranscriptionDialog(
                        context,
                        video,
                        jobFactory: () => makeJob(session),
                      );
                    } catch (error, stack) {
                      if (!done.isCompleted) done.completeError(error, stack);
                      return;
                    }
                    if (!done.isCompleted) done.complete();
                  },
                  child: const Text('open'),
                ),
              ),
            ],
          ),
        ),
      ),
    ));

    await startFlow(tester, session);
    expect(find.text('play'), findsOneWidget);
    await tester.tap(find.text('play'));
    await tester.pump();
    expect(plays, 1);

    await tester.tap(find.byIcon(Icons.keyboard_arrow_up_rounded));
    await tester.pump();
    expect(find.text('View progress'), findsOneWidget);
    await tester.tap(find.text('View progress'));
    await tester.pump();
    expect(find.text('Recognising speech...'), findsOneWidget);

    session.result.complete(nonModalRecognized());
    await pumpUntil(tester, () => session.disposed.isCompleted);
    await tester.pump();
    expect(find.text('Completed'), findsOneWidget);
    await tester.tap(find.text('Apply'));
    await tester.pump();
    await pumpUntil(tester, () => done.isCompleted);
    expect(returned?.single.text, 'hello');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('cancel and a late native success never publish cues',
      (tester) async {
    final session = NonModalFakeSession();
    List<SubtitleCue>? returned;
    final done = Completer<void>();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              try {
                returned = await showVideoTranscriptionDialog(
                  context,
                  video,
                  jobFactory: () => makeJob(session),
                );
              } catch (error, stack) {
                if (!done.isCompleted) done.completeError(error, stack);
                return;
              }
              if (!done.isCompleted) done.complete();
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));

    await startFlow(tester, session);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(find.text('Cancelling...'), findsOneWidget);

    session.result.complete(nonModalRecognized());
    await pumpUntil(tester, () => session.disposed.isCompleted);
    await tester.pump();
    expect(find.text('Cancelled'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pump();
    await pumpUntil(tester, () => done.isCompleted);
    expect(returned, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('replacement needs explicit confirmation; dismissal cancels', (tester) async {
    bool? decision;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
        TextButton(onPressed: () async { decision = await confirmVideoTranscriptReplacement(context); },
            child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Create a new transcript?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(decision, isFalse);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(decision, isTrue);
  });

  testWidgets('missing model offers a working route to model management', (tester) async {
    final session = MissingModelSession();
    var completed = false;
    final video = VideoInfo(id: 'id', title: 'video', filePath: '/video',
        duration: const Duration(seconds: 10), addedAt: DateTime(2026));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
        TextButton(onPressed: () async {
          final cues = await showVideoTranscriptionDialog(context, video,
              jobFactory: () => VideoTranscriptionJob(session: session),
              modelManagerBuilder: (_) => Scaffold(
                appBar: AppBar(), body: const Text('Model manager test page')));
          completed = cues == null;
        }, child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(session.disposed, isTrue);
    await tester.tap(find.text('Open Manage AI Models'));
    await tester.pumpAndSettle();
    expect(find.text('Model manager test page'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(completed, isTrue);
  });

  testWidgets('player invalidates a running job when the video changes',
      (tester) async {
    await verifyScreenInvalidatesJob(
      tester,
      (initial) => initial.copyWith(
        id: 'other-video',
        filePath: 'content://other-video',
      ),
    );
  });

  testWidgets('player invalidates a running job when the subtitle snapshot changes',
      (tester) async {
    await verifyScreenInvalidatesJob(
      tester,
      (initial) => initial.copyWith(subtitlePath: ''),
      restartPlayer: false,
    );
  });
}

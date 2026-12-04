import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/models/stt_config.dart';
import 'package:in4up_stt/models/stt_model_info.dart';
import 'package:in4up_stt/models/stt_result.dart';
import 'package:in4up_stt/stt_model_manager.dart';
import 'package:in4up_stt/stt_service_facade.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class BlockingDocuments extends PathProviderPlatform {
  BlockingDocuments(this.path);
  final String path;
  final entered = Completer<void>();
  final release = Completer<void>();
  int calls = 0;
  @override
  Future<String?> getApplicationDocumentsPath() async {
    calls++;
    if (!entered.isCompleted) entered.complete();
    await release.future;
    return path;
  }
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('manager initialization is shared with direct users and survives session disposal', () async {
    final root = await Directory.systemTemp.createTemp('stt-manager-');
    final previousProvider = PathProviderPlatform.instance;
    final paths = BlockingDocuments(root.path);
    PathProviderPlatform.instance = paths;
    final manager = SttModelManager();
    final first = SttServiceFacade.fileSession();
    final second = SttServiceFacade.fileSession();
    try {
      final stream = manager.watchModel(WhisperModelLevel.tiny);
      var done = false;
      final subscription = stream.listen((_) {}, onDone: () => done = true);
      final directInit = manager.initialize();
      await paths.entered.future;
      final firstInit = first.initialize();
      final secondInit = second.initialize();
      first.dispose(); // while initialization is still in flight
      paths.release.complete();
      await Future.wait([directInit, firstInit, secondInit]);
      expect(paths.calls, 1);
      expect(identical(manager, SttModelManager()), isTrue);
      expect(second.currentProgress.status, SttFacadeStatus.ready);
      final listen = SttServiceFacade();
      await listen.initialize();
      listen.dispose();
      second.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      expect(identical(manager, SttModelManager()), isTrue);
      await subscription.cancel();
    } finally {
      first.dispose();
      second.dispose();
      PathProviderPlatform.instance = previousProvider;
      // The manager is app-scoped; keep its temp root until this test process
      // exits because its background bundled-model scan may still be running.
    }
  });

  test('Whisper sessions queue, and cancelling a waiter does not cancel its neighbors', () async {
    final root = await Directory.systemTemp.createTemp('stt-queue-');
    final oldPaths = PathProviderPlatform.instance;
    final paths = BlockingDocuments(root.path);
    paths.release.complete();
    PathProviderPlatform.instance = paths;
    final started = Completer<void>();
    final releaseFirst = Completer<SttResult>();
    final executed = <String>[];
    Future<SttResult> runFake(String path, SttConfig _) async {
      executed.add(path);
      if (path == 'first') {
        started.complete();
        return releaseFirst.future;
      }
      return SttResult.empty(SttEngineType.whisper);
    }
    final first = SttServiceFacade.testFileSession(runFake);
    final cancelled = SttServiceFacade.testFileSession(runFake);
    final last = SttServiceFacade.testFileSession(runFake);
    const config = SttConfig(preferredEngine: SttEngineType.whisper,
        autoFallback: false, cacheResults: false);
    try {
      await Future.wait([first.initialize(), cancelled.initialize(), last.initialize()]);
      final a = first.transcribeFile('first', config: config);
      await started.future;
      final b = cancelled.transcribeFile('cancelled', config: config);
      final c = last.transcribeFile('last', config: config);
      expect(first.isWhisperBusy, isTrue);
      cancelled.cancelTranscription();
      releaseFirst.complete(SttResult.empty(SttEngineType.whisper));
      expect((await a).success, isTrue);
      expect((await b).success, isFalse);
      expect((await c).success, isTrue);
      expect(executed, ['first', 'last']);
      expect(first.isWhisperBusy, isFalse);
    } finally {
      first.dispose();
      cancelled.dispose();
      last.dispose();
      PathProviderPlatform.instance = oldPaths;
    }
  });

  test('disposed file session cannot be initialized again', () async {
    final session = SttServiceFacade.fileSession();
    session.dispose();
    await expectLater(session.initialize(), throwsStateError);
  });

  test('disposing a separate video session does not replace the Listen facade', () {
    final listen = SttServiceFacade();
    final video = SttServiceFacade.fileSession();
    expect(identical(listen, video), isFalse);
    video.cancelTranscription();
    video.dispose();
    expect(identical(SttServiceFacade(), listen), isTrue);
    expect(listen.currentProgress.status, SttFacadeStatus.idle);
    listen.dispose();
  });

  test('running file cancellation discards late native success, not its neighbor', () async {
    final root = await Directory.systemTemp.createTemp('stt-running-cancel-');
    final oldPaths = PathProviderPlatform.instance;
    final paths = BlockingDocuments(root.path)..release.complete();
    PathProviderPlatform.instance = paths;
    final entered = Completer<void>();
    final release = Completer<SttResult>();
    var attempts = 0;
    final cancelled = SttServiceFacade.testFileSession((_, __) async {
      attempts++;
      if (attempts == 1) { entered.complete(); return release.future; }
      return SttResult.empty(SttEngineType.whisper);
    });
    final neighbor = SttServiceFacade.testFileSession((_, __) async =>
        SttResult.empty(SttEngineType.whisper));
    const config = SttConfig(preferredEngine: SttEngineType.whisper,
        autoFallback: false, cacheResults: true);
    try {
      await Future.wait([cancelled.initialize(), neighbor.initialize()]);
      final job = cancelled.transcribeFile('same', config: config);
      await entered.future;
      final next = neighbor.transcribeFile('neighbor', config: config);
      cancelled.cancelTranscription();
      release.complete(SttResult.empty(SttEngineType.whisper));
      expect((await job).success, isFalse);
      expect((await next).success, isTrue);
      expect((await cancelled.transcribeFile('same', config: config)).success, isTrue);
      expect(attempts, 2); // cancelled result was not put in its cache
    } finally {
      cancelled.dispose();
      neighbor.dispose();
      PathProviderPlatform.instance = oldPaths;
    }
  });

  test('overlap on the same file session cannot reset an active cancellation', () async {
    final root = await Directory.systemTemp.createTemp('stt-overlap-');
    final oldPaths = PathProviderPlatform.instance;
    final paths = BlockingDocuments(root.path)..release.complete();
    PathProviderPlatform.instance = paths;
    final entered = Completer<void>();
    final release = Completer<SttResult>();
    final executed = <String>[];
    final session = SttServiceFacade.testFileSession((path, _) async {
      executed.add(path);
      entered.complete();
      return release.future;
    });
    const config = SttConfig(preferredEngine: SttEngineType.whisper,
        autoFallback: false, cacheResults: false);
    try {
      await session.initialize();
      final first = session.transcribeFile('first', config: config);
      await entered.future;
      session.cancelTranscription();
      final overlap = await session.transcribeFile('overlap', config: config);
      expect(overlap.success, isFalse);
      release.complete(SttResult.empty(SttEngineType.whisper));
      expect((await first).success, isFalse);
      expect(executed, ['first']);
    } finally {
      session.dispose();
      PathProviderPlatform.instance = oldPaths;
    }
  });

}

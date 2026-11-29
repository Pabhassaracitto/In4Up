import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/models/stt_model_info.dart';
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
}

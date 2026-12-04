import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/models/stt_model_info.dart';
import 'package:in4up_stt/stt_model_manager.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class FailingDocuments extends PathProviderPlatform {
  FailingDocuments(this.path);
  final String path;
  bool fail = true;
  @override
  Future<String?> getApplicationDocumentsPath() async {
    if (fail) throw const FileSystemException('documents unavailable');
    return path;
  }
  @override
  Future<String?> getApplicationSupportPath() async {
    if (fail) throw const FileSystemException('support unavailable');
    return path;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('shared model manager can retry after initialization fails', () async {
    final root = await Directory.systemTemp.createTemp('stt-retry-');
    final previous = PathProviderPlatform.instance;
    final paths = FailingDocuments(root.path);
    PathProviderPlatform.instance = paths;
    try {
      final manager = SttModelManager();
      await expectLater(manager.initialize(), throwsA(isA<FileSystemException>()));
      paths.fail = false;
      await manager.initialize();
      expect(manager.modelDirectoryPath, contains('in4up_whisper_models'));
      expect(manager.getModelInfo(WhisperModelLevel.tiny), isNotNull);
    } finally {
      PathProviderPlatform.instance = previous;
      // The asynchronous bundled-model scan can still hold this temp directory.
    }
  });
}

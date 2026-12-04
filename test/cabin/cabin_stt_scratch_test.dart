import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/utils/audio_converter.dart';
import 'package:in4up_stt/utils/owned_stt_scratch.dart';

void main() {
  late Directory root;
  late OwnedSttScratch owner;
  setUp(() {
    root = Directory.systemTemp.createTempSync('stt-scratch-test-');
    owner = OwnedSttScratch(root: root);
  });
  tearDown(() => root.deleteSync(recursive: true));

  test('same-name concurrent conversions never overwrite each other', () async {
    final paths = await Future.wait(List.generate(24, (index) =>
        owner.produce('same_converted.wav', (path) async {
          await File(path).writeAsString('$index');
        })));
    expect(paths.toSet().length, 24);
    await owner.cleanup(paths.first);
    await owner.cleanup(paths.first);
    for (var i = 1; i < paths.length; i++) {
      expect(File(paths[i]).readAsStringSync(), '$i');
    }
  });

  test('cleanup never guesses ownership from converted/chunk filename', () async {
    final source = File('${root.path}/original_converted.wav')..writeAsStringSync('original');
    final chunk = File('${root.path}/original_chunk_0.wav')..writeAsStringSync('source');
    await owner.cleanup(source.path);
    await owner.cleanup(chunk.path);
    await AudioConverter.cleanupConvertedFile(source.path);
    await AudioConverter.cleanupChunkFiles([source.path, chunk.path]);
    expect(source.readAsStringSync(), 'original');
    expect(chunk.readAsStringSync(), 'source');
  });

  test('failed write removes only its partial owned directory', () async {
    final sibling = File('${root.path}/keep')..writeAsStringSync('keep');
    String? partial;
    await expectLater(owner.produce('partial.wav', (path) async {
      partial = path;
      File(path).writeAsStringSync('partial');
      throw const FileSystemException('disk full');
    }), throwsA(isA<FileSystemException>()));
    expect(File(partial!).existsSync(), isFalse);
    expect(sibling.readAsStringSync(), 'keep');
    expect(root.listSync().length, 1);
  });

  test('a successful runner without output fails and removes its directory', () async {
    await expectLater(owner.produce('missing.wav', (_) async {}),
        throwsA(isA<FileSystemException>()));
    expect(root.listSync(), isEmpty);
  });

  test('another scratch owner cannot delete an active conversion', () async {
    final started = Completer<String>();
    final finish = Completer<void>();
    final task = owner.produce('active.wav', (path) async {
      File(path).writeAsStringSync('active');
      started.complete(path);
      await finish.future;
    });
    final path = await started.future;
    final stranger = OwnedSttScratch(root: root);
    await stranger.cleanup(path);
    expect(File(path).readAsStringSync(), 'active');
    finish.complete();
    expect(await task, path);
    await owner.cleanup(path);
    expect(File(path).existsSync(), isFalse);
  });

  test('repeated chunks release private directories and ownership', () async {
    final sibling = File('${root.path}/keep')..writeAsStringSync('source');
    for (var i = 0; i < 30; i++) {
      final path = await owner.produce('chunk_$i.wav', (path) async {
        await File(path).writeAsString('chunk');
      });
      final directory = File(path).parent;
      await owner.cleanup(path);
      expect(directory.existsSync(), isFalse);
      // A completed owner must forget the path, not delete a later occupant.
      await directory.create();
      await File(path).writeAsString('replacement');
      await owner.cleanup(path);
      expect(File(path).readAsStringSync(), 'replacement');
      await directory.delete(recursive: true);
    }
    expect(root.listSync().map((entry) => entry.path), [sibling.path]);
    expect(sibling.readAsStringSync(), 'source');
  });

  test('mobile Whisper cleans owned chunks on skip, completion and finally', () {
    final code = File('packages/in4up_stt/lib/stt_engine_whisper.dart')
        .readAsStringSync();
    final start = code.indexOf('transcribeMobileChunked(');
    final end = code.indexOf('static Future<WhisperChunkVerdict> inspectChunkFile', start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    final body = code.substring(start, end);
    expect(RegExp(r'AudioConverter\.cleanupChunkFile\(chunkPath\)').allMatches(body).length, 3);
    expect(RegExp(r'\.delete\s*\(').hasMatch(body), isFalse);
    expect(RegExp(r'jobChunks\.remove\(chunkPath\)').allMatches(body).length, 2);
  });

  test('basenames cannot escape the owned scratch directory', () async {
    for (final name in ['', '.', '..', '../outside.wav', r'..\outside.wav']) {
      await expectLater(owner.produce(name, (_) async {}), throwsArgumentError);
    }
    expect(root.listSync(), isEmpty);
  });
}

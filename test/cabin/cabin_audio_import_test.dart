import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/services/cabin_audio_import.dart';
import 'package:in4up/features/cabin/services/cabin_session_store.dart';
import 'package:in4up/features/cabin/services/cabin_wav_writer.dart';

void main() {
  late Directory root;
  late File source;
  final store = CabinSessionStore.instance;
  final segments = [
    const CabinImportSegment(start: Duration.zero, end: Duration(milliseconds: 500), text: 'hello'),
    const CabinImportSegment(start: Duration(milliseconds: 600), end: Duration(seconds: 1), text: 'bye'),
  ];

  setUp(() async {
    root = await Directory.systemTemp.createTemp('cabin-import-test-');
    store.debugRootOverride = '${root.path}/sessions';
    source = File('${root.path}/original.wav');
    await source.writeAsBytes([
      ...CabinWavWriter.buildHeader(32000),
      ...Uint8List(32000),
    ]);
  });

  tearDown(() async {
    store.debugRootOverride = null;
    if (await root.exists()) await root.delete(recursive: true);
  });

  CabinAudioImport importer({CabinTextTranslator? translate}) => CabinAudioImport(
    transcribe: (_, __) async => segments,
    translate: translate ?? (text, _, __) async => text == 'hello' ? 'xin chào' : 'tạm biệt',
    store: store,
  );

  test('text-only import preserves direction, offsets and avoids copying audio', () async {
    final result = await importer().run(path: source.path, sourceLang: 'en', targetLang: 'vi',
        keepAudio: false, cancellation: CabinImportCancellation());
    expect(result.session.hasAudio, isFalse);
    expect(await File(result.session.audioPath).exists(), isFalse);
    expect(result.session.duration, const Duration(seconds: 1));
    final entries = await store.loadEntries(result.session);
    expect(entries.map((e) => e.sourceText), ['hello', 'bye']);
    expect(entries.map((e) => e.translatedText), ['xin chào', 'tạm biệt']);
    expect(entries.last.offset, const Duration(milliseconds: 600));
    expect(entries.last.targetLang, 'vi');
    expect(entries.first.endOffset, const Duration(milliseconds: 500));
    expect(entries.last.endOffset, const Duration(seconds: 1));
    expect((await store.list()).single.id, result.session.id);
    expect(await source.exists(), isTrue);
  });

  test('copying audio is explicit and preserves the original bytes', () async {
    final result = await importer().run(path: source.path, sourceLang: 'en', targetLang: 'vi',
        keepAudio: true, cancellation: CabinImportCancellation());
    expect(result.session.hasAudio, isTrue);
    expect(await File(result.session.audioPath).readAsBytes(), await source.readAsBytes());
    expect(await source.exists(), isTrue);
  });

  test('translation failures remain visible as untranslated text', () async {
    final result = await importer(translate: (_, __, ___) async => null).run(
        path: source.path, sourceLang: 'en', targetLang: 'vi', keepAudio: false,
        cancellation: CabinImportCancellation());
    expect(result.untranslatedCount, 2);
    expect((await store.loadEntries(result.session)).first.translatedText, isEmpty);
  });

  test('cancellation never publishes a session or deletes source', () async {
    final cancel = CabinImportCancellation();
    final result = importer(translate: (text, _, __) async {
      cancel.cancel();
      return 'dịch';
    }).run(path: source.path, sourceLang: 'en', targetLang: 'vi', keepAudio: true,
        cancellation: cancel);
    await expectLater(result, throwsA(isA<CabinImportCancelled>()));
    expect(await store.list(), isEmpty);
    expect(await source.exists(), isTrue);
  });

  test('rejects invalid WAV before invoking an engine', () async {
    await source.writeAsBytes(List.filled(80, 0));
    var invoked = false;
    final service = CabinAudioImport(
      transcribe: (_, __) async { invoked = true; return segments; },
      translate: (_, __, ___) async => '', store: store,
    );
    await expectLater(service.run(path: source.path, sourceLang: 'en', targetLang: 'vi',
        keepAudio: false, cancellation: CabinImportCancellation()), throwsFormatException);
    expect(invoked, isFalse);
    expect(await store.list(), isEmpty);
  });

  test('source mutation during transcription cannot publish misaligned audio', () async {
    final service = CabinAudioImport(
      transcribe: (_, __) async {
        final bytes = await source.readAsBytes();
        bytes[50] = 1;
        await source.writeAsBytes(bytes);
        return segments;
      },
      translate: (_, __, ___) async => 'dịch', store: store,
    );
    await expectLater(service.run(path: source.path, sourceLang: 'en', targetLang: 'vi',
        keepAudio: true, cancellation: CabinImportCancellation()), throwsA(isA<FileSystemException>()));
    expect(await store.list(), isEmpty);
  });
  test('rejects corrupt RIFF size and invalid block alignment', () async {
    final bytes = await source.readAsBytes();
    bytes[4] = 0;
    await source.writeAsBytes(bytes);
    await expectLater(importer().run(path: source.path, sourceLang: 'en', targetLang: 'vi',
        keepAudio: false, cancellation: CabinImportCancellation()), throwsFormatException);
    final valid = [...CabinWavWriter.buildHeader(32000), ...Uint8List(32000)];
    valid[32] = 1;
    await source.writeAsBytes(valid);
    await expectLater(importer().run(path: source.path, sourceLang: 'en', targetLang: 'vi',
        keepAudio: false, cancellation: CabinImportCancellation()), throwsFormatException);
    expect(await store.list(), isEmpty);
  });

  test('facade never treats unchanged input WAV as disposable conversion', () {
    final facade = File('packages/in4up_stt/lib/stt_service_facade.dart').readAsStringSync();
    expect(RegExp(r'convertedPath != null && convertedPath != audioPath')
        .allMatches(facade).length, greaterThanOrEqualTo(2));
  });

  test('mobile chunk cleanup does not sweep unrelated temporary files', () {
    final engine = File('packages/in4up_stt/lib/stt_engine_whisper.dart').readAsStringSync();
    expect(engine, contains('final jobChunks = <String>{}'));
    expect(engine, contains('for (final chunkPath in jobChunks)'));
    expect(engine, isNot(contains("f.path.contains(baseName) && f.path.contains('_chunk_')")));
  });

  test('rejects WAV formats the desktop Whisper backend cannot safely consume', () async {
    await source.writeAsBytes([
      ...CabinWavWriter.buildHeader(64000, sampleRate: 16000, channels: 2),
      ...Uint8List(64000),
    ]);
    await expectLater(importer().run(path: source.path, sourceLang: 'en', targetLang: 'vi',
        keepAudio: false, cancellation: CabinImportCancellation()), throwsFormatException);
    expect(await store.list(), isEmpty);
    expect(await source.exists(), isTrue);
  });

  test('only marked unpublished imports are offered for explicit cleanup', () async {
    final sessions = await store.rootDir();
    final pending = await sessions.createTemp('import-');
    await File('${pending.path}/.cabin-import-incomplete').writeAsString('cabin-import-v1');
    await File('${pending.path}/partial.wav').writeAsBytes(List.filled(128, 0));
    final unrelated = await sessions.createTemp('import-');
    await File('${unrelated.path}/private.txt').writeAsString('not ours');
    final complete = await importer().run(path: source.path, sourceLang: 'en', targetLang: 'vi',
        keepAudio: true, cancellation: CabinImportCancellation());
    final incomplete = await CabinAudioImport.incompleteImports(store: store);
    expect(incomplete, hasLength(1));
    expect(incomplete.single.path, pending.path);
    expect(incomplete.single.bytes, greaterThanOrEqualTo(128));
    expect(await CabinAudioImport.discardIncomplete(incomplete.single, store: store), isTrue);
    expect(await pending.exists(), isFalse);
    expect(await unrelated.exists(), isTrue);
    expect(await File(complete.session.audioPath).exists(), isTrue);
    expect(await CabinAudioImport.discardIncomplete(incomplete.single, store: store), isFalse);
  });

  test('published or modified import is never discarded', () async {
    final rootDir = await store.rootDir();
    final dir = await rootDir.createTemp('import-');
    final marker = File('${dir.path}/.cabin-import-incomplete');
    await marker.writeAsString('cabin-import-v1');
    final candidate = (await CabinAudioImport.incompleteImports(store: store)).single;
    await File('${dir.path}/session.json').writeAsString('{}');
    expect(await CabinAudioImport.discardIncomplete(candidate, store: store), isFalse);
    expect(await dir.exists(), isTrue);
  });

  test('import cancellation notifies only its registered file session', () {
    final cancellation = CabinImportCancellation();
    var calls = 0;
    cancellation.setListener(() => calls++);
    cancellation.cancel();
    cancellation.cancel();
    expect(calls, 1);
    cancellation.setListener(null);
    expect(cancellation.check, throwsA(isA<CabinImportCancelled>()));
    final cancelledBeforeBinding = CabinImportCancellation()..cancel();
    cancelledBeforeBinding.setListener(() => calls++);
    expect(calls, 2);
  });

  test('import UI uses an isolated file session rather than singleton cancellation', () {
    final screen = File('lib/features/cabin/screens/cabin_audio_import_screen.dart').readAsStringSync();
    expect(screen, contains('SttServiceFacade.fileSession()'));
    expect(screen, contains('cancellation.setListener(stt.cancelTranscription)'));
    expect(screen, contains('await progress?.cancel()'));
  });

  test('invalid later segment bounds are rejected before any network translation', () async {
    for (final invalid in [
      const CabinImportSegment(start: Duration(milliseconds: 600), end: Duration(seconds: 2), text: 'bad'),
      const CabinImportSegment(start: Duration(milliseconds: 600), end: Duration(milliseconds: 500), text: 'bad'),
      const CabinImportSegment(start: Duration(seconds: 1), end: Duration(seconds: 1), text: 'bad'),
    ]) {
      var translations = 0;
      final service = CabinAudioImport(transcribe: (_, __) async => [segments.first, invalid],
          translate: (_, __, ___) async { translations++; return 'translation'; }, store: store);
      await expectLater(service.run(path: source.path, sourceLang: 'en', targetLang: 'ja',
          keepAudio: true, cancellation: CabinImportCancellation()), throwsFormatException);
      expect(translations, 0);
      expect(await store.list(), isEmpty);
      expect(await source.exists(), isTrue);
    }
  });

  test('zero-width STT segments do not invent a precise end', () async {
    final service = CabinAudioImport(transcribe: (_, __) async => [
      const CabinImportSegment(start: Duration.zero, end: Duration.zero, text: 'hello')],
      translate: (_, __, ___) async => 'translation', store: store);
    final result = await service.run(path: source.path, sourceLang: 'en', targetLang: 'ja',
        keepAudio: false, cancellation: CabinImportCancellation());
    expect((await store.loadEntries(result.session)).single.endOffset, isNull);
  });

}

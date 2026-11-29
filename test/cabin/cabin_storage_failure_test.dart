import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/models/cabin_session.dart';
import 'package:in4up/features/cabin/services/cabin_session_recorder.dart';
import 'package:in4up/features/cabin/services/cabin_session_store.dart';
import 'package:in4up/features/cabin/services/cabin_wav_writer.dart';

class _Disk implements CabinWavSink {
  _Disk(this.path) {
    File(path).writeAsBytesSync(CabinWavWriter.buildHeader(0));
  }
  final String path;
  final completion = Completer<void>();
  Completer<void>? stall;
  bool rejectAdd = false;
  bool rejectFlush = false;
  bool rejectClose = false;
  int closes = 0;
  @override
  void add(List<int> bytes) {
    if (rejectAdd) throw const FileSystemException('disk full');
    File(path).writeAsBytesSync(bytes, mode: FileMode.append);
  }
  @override
  Future<void> flush() async {
    await stall?.future;
    if (rejectFlush) throw const FileSystemException('flush failed');
  }
  @override
  Future<void> close() async {
    closes++;
    if (!completion.isCompleted) completion.complete();
    if (rejectClose) throw const FileSystemException('close failed');
  }
  @override
  Future<void> get done => completion.future;
}

/// IOSink.flush is a barrier, not stream EOF. A generic StreamConsumer that
/// waits for EOF deadlocks an empty initial flush; model disk operations directly.
class _RejectingJournal implements IOSink {
  final completion = Completer<void>();
  bool written = false;
  bool closed = false;
  @override
  void writeln([Object? object = '']) { written = true; }
  @override
  Future<void> flush() async {
    if (written) throw const FileSystemException('journal full');
  }
  @override
  Future<void> close() async {
    closed = true;
    if (!completion.isCompleted) completion.complete();
  }
  @override
  Future<void> get done => completion.future;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  setUp(() {
    root = Directory.systemTemp.createTempSync('cabin_storage_');
    CabinSessionStore.instance.debugRootOverride = root.path;
  });
  tearDown(() {
    CabinSessionStore.instance.debugRootOverride = null;
    root.deleteSync(recursive: true);
  });

  test('stalled flush has a bounded copied buffer and sticky failure', () async {
    final disk = _Disk('${root.path}/bounded.wav')..stall = Completer<void>();
    final writer = CabinWavWriter.forSink(disk.path, disk, maxBufferedBytes: 4);
    var failures = 0;
    writer.onFailure = () => failures++;
    final flushing = writer.flush();
    final chunk = Uint8List.fromList([1, 2]);
    writer.add(chunk);
    chunk[0] = 99;
    writer.add([3, 4]);
    expect(writer.bufferedBytes, 4);
    writer.add([5, 6]);
    expect(writer.failed, isTrue);
    expect(writer.bufferedBytes, 0);
    writer.add([7, 8]);
    expect(failures, 1);
    disk.stall!.complete();
    await flushing;
    await expectLater(writer.close(), throwsA(isA<FileSystemException>()));
    expect(writer.dataBytes, 0); // actual disk length, not accepted bytes
    expect(disk.closes, 1);
  });

  test('PCM buffer is copied and drained in order before close', () async {
    final disk = _Disk('${root.path}/ordered.wav')..stall = Completer<void>();
    final writer = CabinWavWriter.forSink(disk.path, disk);
    final flushing = writer.flush();
    final chunk = Uint8List.fromList([1, 2]);
    writer.add(chunk);
    chunk[0] = 99;
    writer.add([3, 4]);
    disk.stall!.complete();
    await flushing;
    await Future.wait([writer.close(), writer.close()]);
    expect(File(disk.path).readAsBytesSync().sublist(44), [1, 2, 3, 4]);
    expect(disk.closes, 1);
    expect(writer.failed, isFalse);
  });

  for (final failure in ['add', 'flush', 'close', 'done']) {
    test('$failure failure is visible and still attempts close/header repair', () async {
      final disk = _Disk('${root.path}/$failure.wav');
      final writer = CabinWavWriter.forSink(disk.path, disk);
      writer.add([1, 2]);
      if (failure == 'add') { disk.rejectAdd = true; writer.add([3, 4]); }
      if (failure == 'flush') { disk.rejectFlush = true; await writer.flush(); }
      if (failure == 'close') disk.rejectClose = true;
      if (failure == 'done') {
        disk.completion.completeError(const FileSystemException('async failure'));
        await Future<void>.delayed(Duration.zero);
      }
      await expectLater(writer.close(), throwsA(isA<FileSystemException>()));
      expect(writer.failed, isTrue);
      expect(disk.closes, 1);
      expect(writer.dataBytes, 2);
      final header = ByteData.sublistView(File(disk.path).readAsBytesSync());
      expect(header.getUint32(40, Endian.little), 2);
    });
  }

  test('automatic flush bounds the native write batch', () async {
    final disk = _Disk('${root.path}/auto.wav')..stall = Completer<void>();
    final writer = CabinWavWriter.forSink(disk.path, disk, sampleRate: 2);
    writer.add([1, 2, 3, 4]);
    writer.add([5, 6]);
    expect(writer.bufferedBytes, 2);
    disk.stall!.complete();
    await writer.close();
    expect(writer.dataBytes, 6);
  });

  test('audio failure does not change PCM delivered to ASR; metadata warns', () async {
    late _Disk disk;
    final recorder = await CabinSessionRecorder.begin(
      sourceLang: 'en', targetLang: 'vi', engine: 'test', recordAudio: true,
      openAudio: (path) async {
        disk = _Disk(path)..rejectAdd = true;
        return CabinWavWriter.forSink(path, disk);
      },
    );
    var warnings = 0;
    recorder.onStorageFailure = () => warnings++;
    final chunk = Uint8List.fromList([1, 2]);
    final delivered = await recorder.tapPcm(Stream.value(chunk)).single;
    expect(identical(delivered, chunk), isTrue);
    expect(recorder.hasAudio, isFalse);
    final session = (await recorder.finish())!;
    expect(warnings, 1);
    expect(session.storageIncomplete, isTrue);
    expect(session.duration, Duration.zero);
    expect(session.status, CabinSessionStatus.unsaved);
    expect((await CabinSessionStore.instance.readMeta(Directory(session.dirPath)))!
        .storageIncomplete, isTrue);
  });

  test('failed audio open is not silently downgraded to successful text-only', () async {
    final recorder = await CabinSessionRecorder.begin(
      sourceLang: 'en', targetLang: 'vi', engine: 'test', recordAudio: true,
      openAudio: (_) async => throw const FileSystemException('full'),
    );
    var warned = false;
    recorder.onStorageFailure = () => warned = true;
    expect(warned, isTrue);
    expect(recorder.hasAudio, isFalse);
    expect((await recorder.finish())!.storageIncomplete, isTrue);
  });

  test('failed journal flush is caught, marked and closed', () async {
    final journal = _RejectingJournal();
    final recorder = await CabinSessionRecorder.begin(
      sourceLang: 'en', targetLang: 'vi', engine: 'test', recordAudio: false,
      openJournal: (_) => journal,
    );
    recorder.addEntry(const CabinTranscriptEntry(
        offset: Duration.zero, sourceText: 'original', translatedText: 'translation'));
    final session = (await recorder.finish())!;
    expect(session.storageIncomplete, isTrue);
    expect(session.entryCount, 1);
    expect(journal.closed, isTrue);
    // In-memory text is still exported for best-effort salvage.
    expect(File(session.txtPath).readAsStringSync(), contains('original'));
  });

  test('transcript export failure retains a discoverable incomplete session', () async {
    final recorder = await CabinSessionRecorder.begin(
      sourceLang: 'en', targetLang: 'vi', engine: 'test', recordAudio: false,
    );
    recorder.addEntry(const CabinTranscriptEntry(
        offset: Duration.zero, sourceText: 'source', translatedText: 'target'));
    Directory(recorder.session.txtPath).createSync();
    final session = (await recorder.finish())!;
    expect(session.storageIncomplete, isTrue);
    expect((await CabinSessionStore.instance.readMeta(Directory(session.dirPath)))!
        .storageIncomplete, isTrue);
  });

  test('legacy JSON defaults to complete; sticky warning survives copy/JSON', () {
    final legacy = CabinSession(id: 'old', dirPath: root.path, title: 'title',
        createdAt: DateTime(2026), sourceLang: 'en', targetLang: 'vi');
    expect(CabinSession.fromJson(legacy.toJson(), root.path)
        .storageIncomplete, isFalse);
    final warned = legacy.copyWith(storageIncomplete: true).copyWith(title: 'new');
    expect(CabinSession.fromJson(warned.toJson(), root.path)
        .storageIncomplete, isTrue);
  });
}

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/material.dart' as material;
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/dictionary/models/dict_info.dart';
import 'package:in4up/features/dictionary/services/dict_audio_playback.dart';
import 'package:in4up/features/dictionary/services/dict_audio_policy.dart';
import 'package:in4up/features/dictionary/services/dict_mdd_worker.dart';
import 'package:in4up/features/dictionary/services/dict_media_issue.dart';
import 'package:in4up/features/dictionary/services/random_access_source.dart';
import 'package:in4up/features/dictionary/widgets/dict_source_audio.dart';

import 'mdx_test_builder.dart';

Uint8List wav() {
  final b = Uint8List(44 + 800);
  final d = ByteData.sublistView(b);
  b.setRange(0, 4, 'RIFF'.codeUnits); d.setUint32(4, b.length - 8, Endian.little);
  b.setRange(8, 12, 'WAVE'.codeUnits); b.setRange(12, 16, 'fmt '.codeUnits);
  d.setUint32(16, 16, Endian.little); d.setUint16(20, 1, Endian.little);
  d.setUint16(22, 1, Endian.little); d.setUint32(24, 8000, Endian.little);
  d.setUint32(28, 8000, Endian.little); d.setUint16(32, 1, Endian.little);
  d.setUint16(34, 8, Endian.little); b.setRange(36, 40, 'data'.codeUnits);
  d.setUint32(40, 800, Endian.little);
  return b;
}

class FakeRead implements DictAudioRead {
  final completer = Completer<Uint8List?>();
  int cancelled = 0;
  @override
  Future<Uint8List?> get result => completer.future;
  @override
  Future<void> cancel() async {
    cancelled++;
    if (!completer.isCompleted) completer.completeError(StateError('cancelled'));
  }
}

class WorkerRead implements DictAudioRead {
  final MddReadTask task;
  WorkerRead(this.task);
  @override
  Future<Uint8List?> get result => task.result;
  @override
  Future<void> cancel() => task.cancel();
}

class FakeTransport implements DictAudioTransport {
  final ready = Completer<void>();
  final finished = Completer<void>();
  int played = 0;
  int stopped = 0;
  int disposed = 0;
  String? extension;
  @override
  Future<void> prepare(Uint8List bytes, String ext) async { extension = ext; ready.complete(); }
  @override
  Future<void> play() { played++; return finished.future; }
  @override
  Future<void> stop() async { stopped++; if (!finished.isCompleted) finished.complete(); }
  @override
  Future<void> dispose() async { disposed++; }
}

class SlowTransport extends FakeTransport {
  final gate = Completer<void>();
  @override
  Future<void> prepare(Uint8List bytes, String ext) async {
    extension = ext;
    ready.complete();
    await gate.future;
  }
}

void main() {
  test('audio extraction accepts only local keys, skips active content and limits count', () {
    expect(DictAudioPolicy.extract(
      '<script><a href="sound://evil.mp3">x</a></script>'
      '<a href="https://x/a.mp3">x</a><a href="sound://../x.mp3">x</a>'
      '<a href="sound://foo.mp3">x</a><a href="sound://FOO.mp3">x</a>'
      '<audio src="bar.wav"><source src="sound://nested.mp3"></audio>'
      '<source src="outside.mp3"><a href="sound://four.mp3">x</a>'
      '<a href="sound://five.mp3">x</a>'),
      ['foo.mp3', 'bar.wav', 'nested.mp3', 'four.mp3']);
    expect(DictAudioPolicy.extract('<a href="sound://a.mp3">x</a>', audioPath: 'sound://a.mp3'), ['a.mp3']);
    expect(DictAudioPolicy.extract('', audioPath: 'https://evil/x.mp3'), isEmpty);
    expect(DictAudioPolicy.key('file:///a.wav'), isNull);
    expect(DictAudioPolicy.key('%2e%2e/a.mp3'), isNull);
    expect(DictAudioPolicy.key('sound://voice%20one.mp3'), 'voice one.mp3');
    expect(DictAudioPolicy.key('sound://%2e%2e%2fsecret.mp3'), isNull);
    expect(DictAudioPolicy.key('sound://%252e%252e/a.mp3'), isNull);
    expect(DictAudioPolicy.key('sound://https%3a%2f%2fevil/a.mp3'), isNull);
    expect(DictAudioPolicy.key('sound://broken%xx.mp3'), isNull);
  });

  test('bounded PCM WAV and MP3 headers are checked before playback', () {
    expect(DictAudioPolicy.validBytes('x.wav', wav()), isTrue);
    final bad = wav(); ByteData.sublistView(bad).setUint16(20, 3, Endian.little);
    expect(DictAudioPolicy.validBytes('x.wav', bad), isFalse);
    expect(DictAudioPolicy.validBytes('x.wav', Uint8List(DictAudioPolicy.maxBytes + 1)), isFalse);
    expect(DictAudioPolicy.validBytes('x.mp3', Uint8List.fromList([255, 251, 144, 0])), isTrue);
    expect(DictAudioPolicy.validBytes('x.mp3', Uint8List.fromList([255, 251, 0, 0])), isFalse);
    expect(DictAudioPolicy.validBytes('x.mp3', Uint8List.fromList([73, 68, 51, 4, 0, 0, 0, 0, 0, 127])), isFalse);
  });

  test('reports missing media, invalid bytes, source and MDD format separately', () async {
    expect(dictionaryMediaIssue(const RandomAccessSourceException('PERMISSION_LOST', 'private path')),
        DictMediaIssue.source);
    expect(dictionaryMediaIssue(const FormatException('private path')), DictMediaIssue.format);
    expect(dictionaryMediaIssue(StateError('codec')), DictMediaIssue.playback);
    for (final entry in <MapEntry<Uint8List?, DictMediaIssue>>[
      const MapEntry(null, DictMediaIssue.missing),
      MapEntry(Uint8List.fromList([1, 2, 3]), DictMediaIssue.invalidMedia),
    ]) {
      final read = FakeRead();
      final session = DictAudioPlayback('d', 'a.wav', startRead: (_, __) async => read,
          transportFactory: () => FakeTransport());
      final result = expectLater(session.done, throwsA(isA<DictMediaException>()
          .having((e) => e.issue, 'issue', entry.value)));
      read.completer.complete(entry.key);
      await result;
    }
  });

  test('real synthetic MDD worker reads bounded WAV and transport stops on cancel', () async {
    final dir = await Directory.systemTemp.createTemp('dict-audio-test-');
    addTearDown(() => dir.delete(recursive: true));
    final mdd = MdxTestBuilder(mdd: true, utf16: true,
      entries: {'\\voice.wav': String.fromCharCodes(wav())}).writeToFile('${dir.path}/d.mdd');
    final info = DictInfo(id: 'd', name: 'd', dbPath: '/unused', entryCount: 1,
      importedAt: DateTime.utc(2026), mddPaths: [mdd]);
    final transport = FakeTransport();
    final session = DictAudioPlayback('d', 'voice.wav',
      startRead: (_, key) async => WorkerRead(MddWorkerPool().startBatch(info, [key],
        maxItemBytes: DictAudioPolicy.maxBytes, maxTotalBytes: DictAudioPolicy.maxBytes)),
      transportFactory: () => transport);
    await transport.ready.future;
    await Future<void>.delayed(Duration.zero);
    expect(transport.played, 1);
    expect(transport.extension, 'wav');
    await session.cancel();
    expect(transport.stopped, 1);
    expect(transport.disposed, 1);
  });

  test('cancel before late reader arrives prevents playback and cancels reader', () async {
    final starting = Completer<DictAudioRead>();
    final read = FakeRead();
    var transports = 0;
    final session = DictAudioPlayback('d', 'voice.wav', startRead: (_, __) => starting.future,
      transportFactory: () { transports++; return FakeTransport(); });
    final stopped = session.cancel();
    starting.complete(read);
    await stopped;
    expect(read.cancelled, 1);
    expect(transports, 0);
  });

  test('new requests wait for and cancel the previous playback across entries', () async {
    final firstRead = FakeRead();
    final firstTransport = FakeTransport();
    final first = DictAudioPlayback('first', 'a.wav', startRead: (_, __) async => firstRead,
      transportFactory: () => firstTransport);
    firstRead.completer.complete(wav());
    await firstTransport.ready.future;
    await Future<void>.delayed(Duration.zero);
    final secondRead = FakeRead();
    final secondTransport = FakeTransport();
    final second = DictAudioPlayback('second', 'b.wav', startRead: (_, __) async => secondRead,
      transportFactory: () => secondTransport);
    secondRead.completer.complete(wav());
    await secondTransport.ready.future;
    await Future<void>.delayed(Duration.zero);
    expect(firstTransport.stopped, 1);
    expect(firstTransport.disposed, 1);
    expect(secondTransport.played, 1);
    await second.cancel();
    await first.done;
    expect(secondTransport.disposed, 1);
  });

  test('cancel while player prepares never begins playback', () async {
    final read = FakeRead();
    final transport = SlowTransport();
    final session = DictAudioPlayback('d', 'voice.wav', startRead: (_, __) async => read,
      transportFactory: () => transport);
    read.completer.complete(wav());
    await transport.ready.future;
    final cancellation = session.cancel();
    transport.gate.complete();
    await cancellation;
    expect(transport.played, 0);
    expect(transport.disposed, 1);
  });

  testWidgets('button starts only on tap and cancels on source change', (tester) async {
    final revision = ValueNotifier<int>(0);
    final read = FakeRead();
    var starts = 0;
    await tester.pumpWidget(material.MaterialApp(home: material.Scaffold(body:
      DictSourceAudio(dictId: 'd', definition: '<a href="sound://voice.wav">voice</a>',
        sourceChanges: revision, start: (id, key) {
          starts++; return DictAudioPlayback(id, key, startRead: (_, __) async => read,
            transportFactory: () => FakeTransport());
        }))));
    expect(starts, 0);
    await tester.tap(find.byType(material.TextButton));
    await tester.pump();
    expect(starts, 1);
    revision.value++;
    await tester.pump();
    expect(read.cancelled, 1);
    await tester.pumpWidget(const material.SizedBox.shrink());
    revision.dispose();
  });
}

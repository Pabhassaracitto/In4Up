import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/video/models/video_info.dart';
import 'package:in4up/features/video/services/subtitle_parser.dart';
import 'package:in4up/features/video/services/video_transcript_store.dart';

VideoInfo video(String id, {int size = 10}) => VideoInfo(
  id: id, title: 'Same name', filePath: '/video/$id.mp4',
  duration: const Duration(seconds: 20), addedAt: DateTime(2026), sizeBytes: size,
);

void main() {
  late Directory dir;
  late VideoTranscriptStore store;
  const first = [SubtitleCue(start: Duration(seconds: 1), end: Duration(seconds: 2), text: 'hello')];
  const edited = [SubtitleCue(start: Duration(seconds: 1), end: Duration(seconds: 3), text: 'corrected')];

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('video-transcript-test-');
    store = VideoTranscriptStore(directory: () async => dir);
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });

  test('save, edit, reopen and toggle without overwriting old revisions', () async {
    final source = video('a');
    await store.save(source, first);
    var result = await store.load(source);
    expect(result!.enabled, isTrue);
    expect(result.cues.single.text, 'hello');
    await store.save(source, edited);
    result = await VideoTranscriptStore(directory: () async => dir).load(source);
    expect(result!.cues.single.end, const Duration(seconds: 3));
    expect(result.cues.single.text, 'corrected');
    final revisions = await dir.list(recursive: true).where((f) => f.path.endsWith('.json')).toList();
    expect(revisions, hasLength(3)); // two immutable revisions and current pointer
    await store.setEnabled(source, false);
    expect((await store.load(source))!.enabled, isFalse);
    await store.setEnabled(source, true);
    expect((await store.load(source))!.enabled, isTrue);
  });

  test('restore swaps verified previous revision and persists across reopen and toggle', () async {
    final source = video('a');
    await store.save(source, first);
    expect((await store.load(source))!.hasPrevious, isFalse);
    await store.save(source, edited);
    expect((await store.load(source))!.hasPrevious, isTrue);
    await store.setEnabled(source, false);
    final restored = await store.restorePrevious(source);
    expect(restored.enabled, isTrue);
    expect(restored.cues.single.text, 'hello');
    final reopened = VideoTranscriptStore(directory: () async => dir);
    expect((await reopened.load(source))!.cues.single.text, 'hello');
    expect((await reopened.restorePrevious(source)).cues.single.text, 'corrected');
    await reopened.save(source, edited);
    expect((await reopened.load(source))!.hasPrevious, isTrue);
  });

  test('invalid previous pointer leaves current transcript intact', () async {
    final source = video('a');
    await store.save(source, first);
    final pointer = await dir.list(recursive: true).where((f) => f.path.endsWith('current.json')).first;
    final data = jsonDecode(await File(pointer.path).readAsString()) as Map<String, dynamic>;
    data['previous'] = '../secret.json';
    await File(pointer.path).writeAsString(jsonEncode(data));
    await expectLater(store.restorePrevious(source), throwsFormatException);
    expect((await store.load(source))!.cues.single.text, 'hello');
  });

  test('identity uses video id and refuses known replacement', () async {
    await store.save(video('a'), first);
    expect(await store.load(video('b')), isNull);
    expect(await store.load(video('a', size: 99)), isNull);
    expect((await store.load(video('a')))?.cues.single.text, 'hello');
  });

  test('same source timestamp survives MediaStore second precision', () async {
    final source = video('a').copyWith(dateModified: DateTime.fromMillisecondsSinceEpoch(123456));
    await store.save(source, first);
    final coarser = source.copyWith(dateModified: DateTime.fromMillisecondsSinceEpoch(123000));
    expect((await store.load(coarser))!.cues.single.text, 'hello');
    expect(await store.load(source.copyWith(dateModified: DateTime.fromMillisecondsSinceEpoch(125000))), isNull);
  });

  test('malformed revision pointer cannot read outside the store', () async {
    final source = video('a');
    await store.save(source, first);
    final pointer = await dir.list(recursive: true).where((f) => f.path.endsWith('current.json')).first;
    await File(pointer.path).writeAsString('{"revision":"../secret.json","enabled":true}');
    await expectLater(store.load(source), throwsFormatException);
  });

  test('different store instances serialize writes to the same video', () async {
    final source = video('a');
    final other = VideoTranscriptStore(directory: () async => dir);
    await store.save(source, first);
    await Future.wait([store.save(source, edited), other.save(source, first)]);
    final current = await other.load(source);
    expect(current!.cues.single.text, 'hello');
    expect(current.hasPrevious, isTrue);
    expect((await store.restorePrevious(source)).cues.single.text, 'corrected');
  });

  test('invalid and simultaneous writes never erase a valid prior result', () async {
    final source = video('a');
    await store.save(source, first);
    await expectLater(store.save(source, const []), throwsFormatException);
    expect((await store.load(source))!.cues.single.text, 'hello');
    await Future.wait([store.save(source, first), store.save(source, edited)]);
    expect((await store.load(source))!.cues.single.text, 'corrected');
  });

  test('stale revision guard preserves the current pointer', () async {
    final source = video('a');
    await store.save(source, first);
    var current = false;
    await store.save(source, edited, isCurrent: () => current);
    expect((await store.load(source))!.cues.single.text, 'hello');
    await store.setEnabled(source, false, isCurrent: () => current);
    expect((await store.load(source))!.enabled, isTrue);
    await expectLater(
      store.restorePrevious(source, isCurrent: () => current),
      throwsStateError,
    );
    expect((await store.load(source))!.cues.single.text, 'hello');
  });
}

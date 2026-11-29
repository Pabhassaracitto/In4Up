import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/models/cabin_session.dart';
import 'package:in4up/features/cabin/models/cabin_practice_deck.dart';
import 'package:in4up/features/cabin/services/cabin_session_recorder.dart';
import 'package:in4up/features/cabin/services/cabin_session_store.dart';

void main() {
  const entry = CabinTranscriptEntry(id: 'line', offset: Duration(seconds: 2),
      endOffset: Duration(seconds: 4), sourceText: 'Source', translatedText: 'Target');

  test('optional segment end round trips and old JSON still loads', () {
    expect(CabinTranscriptEntry.fromJson(entry.toJson()).endOffset, entry.endOffset);
    final old = entry.toJson()..remove('endMs');
    expect(CabinTranscriptEntry.fromJson(old).endOffset, isNull);
  });

  test('malformed end metadata is ignored without losing source or start', () {
    for (final value in [-5, 2000, 'bad', 2.5, false]) {
      final row = CabinTranscriptEntry.fromJson({...entry.toJson(), 'endMs': value});
      expect(row.endOffset, isNull);
      expect(row.offset, entry.offset);
      expect(row.sourceText, entry.sourceText);
    }
  });

  test('practice prefers reported end over the following start', () {
    final deck = CabinPracticeDeck([entry]);
    const next = CabinTranscriptEntry(offset: Duration(seconds: 8), sourceText: 'Next');
    expect(deck.hasReportedEnd(const Duration(seconds: 10)), isTrue);
    expect(deck.repeatEnd([entry, next], const Duration(seconds: 10)), entry.endOffset);
  });

  test('out-of-file and unusably short ends fall back to full timeline', () {
    const next = CabinTranscriptEntry(offset: Duration(seconds: 8), sourceText: 'Next');
    for (final end in [const Duration(seconds: 20), const Duration(milliseconds: 2010)]) {
      final row = CabinTranscriptEntry(offset: entry.offset, endOffset: end,
          sourceText: 'Source', translatedText: 'Target');
      final deck = CabinPracticeDeck([row]);
      expect(deck.hasReportedEnd(const Duration(seconds: 10)), isFalse);
      expect(deck.repeatEnd([row, next], const Duration(seconds: 10)), next.offset);
    }
  });

  test('recording edits, saved edits and streamed export preserve reported ends', () async {
    final root = await Directory.systemTemp.createTemp('cabin_end_');
    final store = CabinSessionStore.instance;
    store.debugRootOverride = root.path;
    try {
      final recorder = await CabinSessionRecorder.begin(sourceLang: 'en', targetLang: 'ja',
          engine: 'test', recordAudio: false);
      recorder.addEntry(entry);
      recorder.mutateEntry('line', sourceText: 'Edited');
      final session = (await recorder.finish())!;
      expect((await store.loadEntries(session)).single.endOffset, entry.endOffset);
      await store.mutateEntry(session, 'line', translatedText: 'New translation');
      final streamed = await store.streamEntries(session).toList();
      expect(streamed.single.endOffset, entry.endOffset);
      expect(streamed.single.sourceText, 'Edited');
      expect(streamed.single.translatedText, 'New translation');
      expect(jsonEncode(streamed.single.toJson()), contains('endMs'));
    } finally {
      store.debugRootOverride = null;
      await root.delete(recursive: true);
    }
  });
}

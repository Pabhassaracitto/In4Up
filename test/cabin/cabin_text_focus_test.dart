import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/models/cabin_session.dart';
import 'package:in4up/features/cabin/models/cabin_text_focus.dart';
import 'package:in4up/features/cabin/services/cabin_vocab_bridge.dart';
import 'package:in4up/models/vocab_context.dart';

void main() {
  test('focus preserves the explicitly stored occurrence, not a substring search', () {
    final focus = CabinTextFocus.tryCreate(snapshot: 'word then word', text: 'word',
        start: 10, end: 14)!;
    expect(focus.start, 10);
    expect(focus.end, 14);
    expect(focus.appliesTo('word then word'), isTrue);
    expect(focus.appliesTo('word THEN word'), isFalse);
  });

  test('old and malformed offsets cannot manufacture a highlight', () {
    for (final (int? start, int? end) in [
      (null, null), (-1, 4), (0, 0), (3, 2), (0, 99), (1, 4), (0, 3),
    ]) {
      expect(CabinTextFocus.tryCreate(snapshot: 'word', text: 'word',
          start: start, end: end), isNull);
    }
    expect(CabinTextFocus.tryCreate(snapshot: null, text: 'x', start: 0, end: 1), isNull);
    expect(CabinTextFocus.tryCreate(snapshot: 'word', text: null, start: 0, end: 4), isNull);
    expect(CabinTextFocus.tryCreate(snapshot: 'word', text: '', start: 0, end: 1), isNull);
  });

  test('CJK, RTL, supplementary and combined characters use exact UTF-16 ranges', () {
    for (final (snapshot, text, start, end) in [
      ('你好世界', '世', 2, 3),
      ('مرحبا بالعالم', 'بالعالم', 6, 13),
      ('A😀B', '😀', 1, 3),
      ('Cafe\u0301', 'e\u0301', 3, 5),
      ('A👩‍💻B', '👩‍💻', 1, 6),
    ]) {
      final focus = CabinTextFocus.tryCreate(snapshot: snapshot, text: text,
          start: start, end: end);
      expect(focus, isNotNull, reason: snapshot);
      expect(snapshot.substring(focus!.start, focus.end), text);
    }
  });

  test('a range may not split a surrogate pair or extended grapheme cluster', () {
    for (final (snapshot, start, end) in [
      ('A😀B', 1, 2), ('A😀B', 2, 3),
      ('Cafe\u0301', 3, 4), ('Cafe\u0301', 4, 5),
      ('A👩‍💻B', 1, 3), ('A👩‍💻B', 4, 6),
    ]) {
      expect(CabinTextFocus.tryCreate(snapshot: snapshot,
          text: snapshot.substring(start, end), start: start, end: end), isNull);
    }
  });

  test('source edits and Unicode normalization changes never relocate the focus', () {
    final focus = CabinTextFocus.tryCreate(snapshot: 'Cafe\u0301 here', text: 'e\u0301',
        start: 3, end: 5)!;
    expect(focus.appliesTo('Café here'), isFalse);
    expect(focus.appliesTo('New Cafe\u0301 here'), isFalse);
    expect(focus.appliesTo('Cafe\u0301 here!'), isFalse);
  });

  test('vocabulary JSON roundtrip keeps focus but invalid anchors cannot enable it', () {
    final session = CabinSession(id: 's', dirPath: '/private/local', title: 'Session',
        createdAt: DateTime(2026), sourceLang: 'en', targetLang: 'vi');
    const entry = CabinTranscriptEntry(id: 'e', offset: Duration(seconds: 2),
        sourceText: 'Hello world');
    final capture = const CabinVocabBridge().capture(session: session, entry: entry,
        selectedText: 'world');
    final context = VocabContext.fromJson(jsonDecode(jsonEncode(capture.context.toJson())));
    final focus = CabinVocabBridge.textFocus(context)!;
    expect(focus.start, 6);
    expect(focus.end, 11);
    expect(focus.snapshot, entry.sourceText);
    expect(CabinVocabBridge.textFocus(context.copyWith(sourceRef: '{}')), isNull);
    expect(CabinVocabBridge.textFocus(context.copyWith(sourceRefType: 'webUrl')), isNull);
    expect(CabinVocabBridge.textFocus(context.copyWith(textStartOffset: 0)), isNull);
    // Snapshot remains unchanged even when the local source was edited/deleted.
    expect(focus.appliesTo('Hello edited world'), isFalse);
    expect(context.surroundingText, 'Hello world');
  });
}

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/read_mode/services/dictionary_phrase_candidates.dart';
import 'package:in4up/screens/read_mode/services/read_text_action_runner.dart';

void main() {
  test('both syllables of hội thoại lead to the same phrase', () {
    const content = 'Cuộc hội thoại hôm nay';
    const words = ['Cuộc', 'hội', 'thoại', 'hôm', 'nay'];
    for (final index in [1, 2]) {
      expect(dictionaryPhraseCandidates(content: content, words: words, wordIndex: index),
          contains('hội thoại'));
    }
  });

  test('do not cross punctuation, newlines, or a missing token', () {
    expect(dictionaryPhraseCandidates(content: 'hội, thoại',
      words: ['hội', ',', 'thoại'], wordIndex: 0), isEmpty);
    expect(dictionaryPhraseCandidates(content: 'hội\nthoại',
      words: ['hội', 'thoại'], wordIndex: 1), isEmpty);
    expect(dictionaryPhraseCandidates(content: 'hội x thoại',
      words: ['hội', 'khác', 'thoại'], wordIndex: 0), isEmpty);
  });

  test('repeated tokens use the tapped occurrence and respect bounds', () {
    final candidates = dictionaryPhraseCandidates(content: 'học sinh học nghề',
      words: ['học', 'sinh', 'học', 'nghề'], wordIndex: 2);
    expect(candidates, contains('học nghề'));
    expect(candidates, contains('sinh học'));
    expect(candidates.length, lessThanOrEqualTo(5));
    expect(dictionaryPhraseCandidates(content: 'a b', words: ['a', 'b'], wordIndex: 3), isEmpty);
    expect(dictionaryPhraseCandidates(content: 'x' * 65537, words: ['x'], wordIndex: 0), isEmpty);
  });

  test('only exact hits are suggested and scan is bounded', () async {
    final called = <String>[];
    final matches = await DictionaryPhraseScanner.scan(
      ['not found', 'hội thoại', 'throws', 'đối thoại', 'last', 'not scanned'],
      exists: (candidate) async {
        called.add(candidate);
        if (candidate == 'throws') throw StateError('unreadable');
        return candidate == 'hội thoại' || candidate == 'đối thoại';
      },
      isCurrent: () => true,
    );
    expect(matches, ['hội thoại', 'đối thoại']);
    expect(called, hasLength(5));
  });

  test('dismissal and concurrent scans do not create a backlog', () async {
    final gate = Completer<bool>();
    var current = true;
    var calls = 0;
    final first = DictionaryPhraseScanner.scan(['one', 'two'],
      exists: (_) { calls++; return gate.future; }, isCurrent: () => current);
    final second = await DictionaryPhraseScanner.scan(['later'],
      exists: (_) async => true, isCurrent: () => true);
    expect(second, isEmpty);
    current = false;
    gate.complete(true);
    expect(await first, isEmpty);
    expect(calls, 1);
  });

  test('explicit multi-word selections are not silently reduced to one token', () {
    expect(readDictionaryQuery('  ngôn ngữ lập trình  ', fromSelection: true),
        'ngôn ngữ lập trình');
    expect(readDictionaryQuery('a long English phrase', fromSelection: true),
        'a long English phrase');
    expect(readDictionaryQuery('a long English phrase', fromSelection: false), 'a');
  });
  test('Vietnamese uppercase falls back to a lowercase index query', () async {
    final seen = <String>[];
    final key = await findDictionaryPhraseQuery('Đối thoại',
      isCurrent: () => true,
      exists: (query) async { seen.add(query); return query == 'đối thoại'; });
    expect(key, 'đối thoại');
    expect(seen, ['Đối thoại', 'đối thoại']);
    seen.clear();
    expect(await findDictionaryPhraseQuery('hội thoại',
      isCurrent: () => true,
      exists: (query) async { seen.add(query); return true; }), 'hội thoại');
    expect(seen, ['hội thoại']);
    expect(await findDictionaryPhraseQuery('Đối thoại',
      isCurrent: () => false, exists: (_) async => true), isNull);
  });

}

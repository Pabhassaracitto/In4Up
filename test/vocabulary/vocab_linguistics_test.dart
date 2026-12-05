import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/grammar/models/phrase_info.dart';
import 'package:in4up/models/vocabulary_type.dart';
import 'package:in4up/services/vocab_classifier.dart';
import 'package:in4up/services/vocabulary/english_lemma_resolver.dart';
import 'package:in4up/services/vocabulary/vocab_phrase_analyzer.dart';

void main() {
  group('English lemma suggestions are not identity decisions', () {
    for (final pair in <String, String>{
      'studies': 'study', 'studied': 'study', 'studying': 'study',
      'worked': 'work', 'working': 'work', 'books': 'book',
      'running': 'run', 'stopped': 'stop', 'making': 'make',
      'went': 'go', 'children': 'child', 'written': 'write',
    }.entries) {
      test('${pair.key} suggests ${pair.value}', () {
        expect(EnglishLemmaResolver.suggest(pair.key), contains(pair.value));
      });
    }
    test('ambiguous irregulars retain alternatives for user selection', () {
      expect(EnglishLemmaResolver.suggest('saw'), ['see', 'saw']);
      expect(EnglishLemmaResolver.suggest('better'), ['good', 'well']);
    });
    test('no suffix cutting of unchanged words, derivatives or unknown stems', () {
      for (final word in ['news', 'series', 'species', 'happiness', 'happily', 'xyzzyed']) {
        expect(EnglishLemmaResolver.suggest(word), isEmpty, reason: word);
      }
    });
    test('explicit language gate; Unicode and apostrophes stay untouched', () {
      for (final word in ['studied', 'dhammā', "John's", '中文']) {
        expect(EnglishLemmaResolver.suggest(word, language: 'pi'), isEmpty);
      }
      expect(EnglishLemmaResolver.suggest('studied', language: 'en-GB'), ['study']);
      expect(EnglishLemmaResolver.suggest('dhammā'), isEmpty);
    });
  });

  group('phrase subtype reuses grammar spans', () {
    test('noun, prepositional, adjective and phrasal-verb selections', () {
      expect(VocabPhraseAnalyzer.classify('the red book')?.kind, PhraseKind.np);
      expect(VocabPhraseAnalyzer.classify('in the morning')?.kind, PhraseKind.pp);
      expect(VocabPhraseAnalyzer.classify('very happy')?.kind, PhraseKind.adjp);
      expect(VocabPhraseAnalyzer.classify('give up')?.kind, PhraseKind.phrasalV);
      expect(VocabPhraseAnalyzer.classify('gave up')?.kind, PhraseKind.phrasalV);
    });
    test('a known noun phrase can be longer than the old five-word threshold', () {
      expect(VocabPhraseAnalyzer.classify('the very beautiful old red book')?.kind, PhraseKind.np);
    });
    test('a sentence is not reclassified by an embedded phrase', () {
      expect(VocabPhraseAnalyzer.classify('She gave up smoking.'), isNull);
      expect(VocabClassifier.classify('She gave up smoking.'), VocabularyType.sentence);
    });
    test('all phrase offsets refer to the exact supplied source', () {
      const source = 'She gave up the old book.';
      final found = VocabPhraseAnalyzer.detect(source);
      expect(found, isNotEmpty);
      for (final phrase in found) {
        expect(phrase.textIn(source), source.substring(phrase.startOffset, phrase.endOffset));
        for (final part in phrase.parts) {
          expect(part.startOffset, greaterThanOrEqualTo(phrase.startOffset));
          expect(part.endOffset, lessThanOrEqualTo(phrase.endOffset));
        }
      }
    });
    test('unsupported languages and overlong input fail closed', () {
      expect(VocabPhraseAnalyzer.detect('the red book', language: 'vi'), isEmpty);
      expect(VocabPhraseAnalyzer.detect('cụm danh từ'), isEmpty);
      expect(VocabPhraseAnalyzer.detect(List.filled(1001, 'a').join()), isEmpty);
    });
    test('decomposition does not manufacture arbitrary sliding ngrams', () {
      final parts = VocabClassifier.decompose('She gave up the old book.', VocabularyType.sentence);
      expect(parts.phrases, contains('gave up'));
      expect(parts.phrases, isNot(contains('She gave')));
      expect(parts.words, contains('book'));
    });
  });
}

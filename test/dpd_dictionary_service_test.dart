import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tipitaka/services/dpd_dictionary_service.dart';

void main() {
  group('DPD lookup normalization', () {
    test('trims reader punctuation and folds case but preserves Pāḷi marks', () {
      expect(normalizeDpdQuery('“Buddha,”'), 'buddha');
      expect(normalizeDpdQuery('SAṄGHA!'), 'saṅgha');
      expect(normalizeDpdQuery('  dhamma  '), 'dhamma');
    });

    test('rejects a phrase because this contextual action is for one word', () {
      expect(normalizeDpdQuery('cattāri ariyasaccāni'), isEmpty);
      expect(normalizeDpdQuery('…'), isEmpty);
    });

    test('tries both niggahīta spellings without stripping diacritics', () {
      expect(dpdLookupCandidates('saṃ'), ['saṃ', 'saṁ']);
      expect(dpdLookupCandidates('saṁ'), ['saṁ', 'saṃ']);
      expect(dpdLookupCandidates('sati'), ['sati']);
    });
  });

  group('DPD release data decoding', () {
    test('parses only positive numeric headword IDs', () {
      expect(parseDpdHeadwordIds('[14, 27, "bad", 0, -3, 14]'), [14, 27, 14]);
      expect(parseDpdHeadwordIds('not json'), isEmpty);
      expect(parseDpdHeadwordIds('null'), isEmpty);
    });

    test('prefers edited meaning, falls back, and appends literal gloss', () {
      expect(
        DpdDictionaryEntry.fromMap({
          'lemma_1': 'dhamma',
          'pos': 'masc.',
          'meaning_1': 'law; teaching',
          'meaning_2': 'teaching',
          'meaning_lit': 'that which is borne',
        }).meaning,
        'law; teaching; lit. that which is borne',
      );
      expect(
        DpdDictionaryEntry.fromMap({
          'lemma_1': 'test',
          'meaning_1': '-',
          'meaning_2': 'fallback meaning',
        }).meaning,
        'fallback meaning',
      );
    });
  });
}

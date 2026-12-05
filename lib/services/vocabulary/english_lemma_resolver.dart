import '../../features/grammar/models/grammar_category.dart';
import '../../features/grammar/services/grammar_lexicon_service.dart';

/// Suggestions only. Never used as an identity, a write key or a rating rule.
/// English morphology is deliberately opt-in by language and dictionary-backed.
class EnglishLemmaResolver {
  static List<String> suggest(String surface, {String language = 'en'}) {
    if (language.toLowerCase().split(RegExp('[-_]')).first != 'en') return [];
    final word = surface.trim().toLowerCase();
    if (!RegExp(r'^[a-z]+$').hasMatch(word) || _unchanged.contains(word)) {
      return [];
    }
    final irregular = _irregular[word];
    if (irregular != null) return List.of(irregular);
    final lexicon = GrammarLexiconService.instance;
    final results = <String>{};
    void add(String base, Set<GrammarCategory> categories) {
      final entry = lexicon.lookupExact(base);
      if (base != word && ((entry != null && categories.contains(entry.category)) ||
          (categories.contains(GrammarCategory.verb) && _verbBases.contains(base)))) {
        results.add(base);
      }
    }

    const verbs = {GrammarCategory.verb};
    const nounOrVerb = {GrammarCategory.noun, GrammarCategory.verb};
    if (word.endsWith('ies') && word.length > 3) {
      add('${word.substring(0, word.length - 3)}y', nounOrVerb);
    }
    if (word.endsWith('s') && !word.endsWith('ss') && word.length > 2) {
      add(word.substring(0, word.length - 1), nounOrVerb);
      if (word.endsWith('es')) {
        add(word.substring(0, word.length - 2), nounOrVerb);
      }
    }
    if (word.endsWith('ied') && word.length > 3) {
      add('${word.substring(0, word.length - 3)}y', verbs);
    }
    for (final suffix in ['ed', 'ing']) {
      if (!word.endsWith(suffix) || word.length <= suffix.length + 1) continue;
      final stem = word.substring(0, word.length - suffix.length);
      add(stem, verbs);
      add('${stem}e', verbs);
      if (stem.length > 2 && stem[stem.length - 1] == stem[stem.length - 2]) {
        add(stem.substring(0, stem.length - 1), verbs);
      }
    }
    // An exact lemma from the grammar dictionary is useful, but derivational
    // fallbacks (e.g. happy -> happily) must never become inflection links.
    final exact = lexicon.lookupExact(word);
    if (exact?.lemma != null && exact!.lemma != word &&
        RegExp(r'^[a-z]+$').hasMatch(exact.lemma!)) {
      results.add(exact.lemma!);
    }
    return results.toList();
  }

  static const _verbBases = {'work', 'run', 'stop', 'play', 'try', 'love',
    'move', 'plan', 'travel', 'go', 'come', 'turn', 'pick', 'put', 'wake'};

  static const _unchanged = {'news', 'series', 'species', 'means', 'physics', 'ss'};
  static const _irregular = <String, List<String>>{
    'am': ['be'], 'is': ['be'], 'are': ['be'], 'was': ['be'],
    'were': ['be'], 'been': ['be'], 'being': ['be'],
    'has': ['have'], 'had': ['have'], 'does': ['do'], 'did': ['do'], 'done': ['do'],
    'went': ['go'], 'gone': ['go'], 'saw': ['see', 'saw'], 'seen': ['see'],
    'gave': ['give'], 'given': ['give'], 'took': ['take'], 'taken': ['take'],
    'made': ['make'], 'came': ['come'], 'ran': ['run'], 'written': ['write'],
    'wrote': ['write'], 'bought': ['buy'], 'brought': ['bring'],
    'thought': ['think'], 'taught': ['teach'], 'told': ['tell'],
    'said': ['say'], 'knew': ['know'], 'known': ['know'], 'found': ['find', 'found'],
    'left': ['leave', 'left'], 'ate': ['eat'], 'eaten': ['eat'],
    'children': ['child'], 'men': ['man'], 'women': ['woman'],
    'mice': ['mouse'], 'feet': ['foot'], 'teeth': ['tooth'],
    'better': ['good', 'well'], 'best': ['good', 'well'],
    'worse': ['bad'], 'worst': ['bad'],
  };
}

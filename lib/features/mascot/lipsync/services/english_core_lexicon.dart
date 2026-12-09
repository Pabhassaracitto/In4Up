// lib/features/mascot/lipsync/services/english_core_lexicon.dart
//
// ADR-0100 D2 — Small deterministic English pronunciation core used ONLY when
// CMU is not initialized or has no entry for the word.
//
// Why: `G2PRulesService` is a context-free longest-prefix table (`c→k`, `o→ɑ`,
// `ough→ʌf`, no silent-e / schwa / function-word reduction), so common words in
// Gemini Audits A/B (`of`, `point`, `view`, `cause`, `suffering`, `creator`,
// `have`, `will`, `be`, `you`, `not`, `four`, `up`, `worklist`) were mangled
// before CMU finished loading or when the offline mini-dict missed them.
//
// Deliberately does NOT override `think`, `thank`, `see`, `say`: V6 unit tests
// lock their uninitialized G2P output (`nn` instead of CMU `ŋ`, `eɪ` unexpanded).
// When CMU is loaded it always wins.

import '../../../shadowing/services/cmu_dictionary_service.dart';
import '../domain/viseme_event.dart';
import 'phoneme_viseme_table.dart';

class EnglishCoreLexicon {
  EnglishCoreLexicon._();

  /// Lowercase word → IPA symbols (with `ˈ` / `ˌ` stress preserved).
  static const Map<String, List<String>> entries = {
    // ── Audit A / B & brand tokens ────────────────────────────────────────
    'in': ['ɪ', 'n'],
    'four': ['f', 'ˈɔ', 'r'],
    'up': ['ˈʌ', 'p'],
    'work': ['w', 'ˈɝ', 'k'],
    'list': ['l', 'ˈɪ', 's', 't'],
    'god': ['g', 'ˈɑ', 'd'],
    'not': ['n', 'ˈɑ', 't'],
    'creator': ['k', 'r', 'i', 'ˈeɪ', 't', 'ɚ'],
    'create': ['k', 'r', 'i', 'ˈeɪ', 't'],
    'of': ['ə', 'v'],
    'all': ['ˈɔ', 'l'],
    'thing': ['θ', 'ˈɪ', 'ŋ'],
    'things': ['θ', 'ˈɪ', 'ŋ', 'z'],
    'point': ['p', 'ˈɔɪ', 'n', 't'],
    'view': ['v', 'j', 'ˈu'],
    'have': ['h', 'ˈæ', 'v'],
    'has': ['h', 'æ', 'z'],
    'had': ['h', 'æ', 'd'],
    'having': ['h', 'ˈæ', 'v', 'ɪ', 'ŋ'],
    'be': ['b', 'i'],
    'will': ['w', 'ɪ', 'l'],
    'would': ['w', 'ʊ', 'd'],
    'can': ['k', 'ə', 'n'],
    'could': ['k', 'ʊ', 'd'],
    'cause': ['k', 'ˈɔ', 'z'],
    'causes': ['k', 'ˈɔ', 'z', 'ɪ', 'z'],
    'caused': ['k', 'ˈɔ', 'z', 'd'],
    'suffering': ['s', 'ˈʌ', 'f', 'ɚ', 'ɪ', 'ŋ'],
    'suffer': ['s', 'ˈʌ', 'f', 'ɚ'],
    'one': ['w', 'ˈʌ', 'n'],
    'two': ['t', 'ˈu'],
    'three': ['θ', 'r', 'ˈi'],
    'five': ['f', 'ˈaɪ', 'v'],
    'six': ['s', 'ˈɪ', 'k', 's'],
    'seven': ['s', 'ˈɛ', 'v', 'ə', 'n'],
    'eight': ['ˈeɪ', 't'],
    'nine': ['n', 'ˈaɪ', 'n'],
    'ten': ['t', 'ˈɛ', 'n'],
    'zero': ['z', 'ˈɪ', 'r', 'oʊ'],
    'app': ['ˈæ', 'p'],
    'apps': ['ˈæ', 'p', 's'],
    'general': ['dʒ', 'ˈɛ', 'n', 'ɚ', 'ə', 'l'],
    'teacher': ['t', 'ˈi', 'tʃ', 'ɚ'],
    'agent': ['ˈeɪ', 'dʒ', 'ə', 'n', 't'],

    // ── Function words (schwa / weak forms for natural prosody) ───────────
    'a': ['ə'],
    'an': ['ə', 'n'],
    'the': ['ð', 'ə'],
    'and': ['ə', 'n', 'd'],
    'or': ['ɔ', 'r'],
    'but': ['b', 'ə', 't'],
    'if': ['ɪ', 'f'],
    'so': ['s', 'oʊ'],
    'as': ['ə', 'z'],
    'at': ['ə', 't'],
    'by': ['b', 'aɪ'],
    'for': ['f', 'ɚ'],
    'from': ['f', 'r', 'ə', 'm'],
    'into': ['ˈɪ', 'n', 't', 'u'],
    'onto': ['ˈɑ', 'n', 't', 'u'],
    'on': ['ɑ', 'n'],
    'to': ['t', 'ə'],
    'with': ['w', 'ɪ', 'ð'],
    'without': ['w', 'ɪ', 'ˈð', 'aʊ', 't'],
    'within': ['w', 'ɪ', 'ˈð', 'ɪ', 'n'],
    'about': ['ə', 'ˈb', 'aʊ', 't'],
    'than': ['ð', 'ə', 'n'],
    'then': ['ð', 'ɛ', 'n'],
    'that': ['ð', 'æ', 't'],
    'this': ['ð', 'ˈɪ', 's'],
    'these': ['ð', 'ˈi', 'z'],
    'those': ['ð', 'ˈoʊ', 'z'],
    'there': ['ð', 'ˈɛ', 'r'],
    'here': ['h', 'ˈɪ', 'r'],
    'where': ['w', 'ˈɛ', 'r'],
    'when': ['w', 'ˈɛ', 'n'],
    'what': ['w', 'ˈʌ', 't'],
    'why': ['w', 'ˈaɪ'],
    'how': ['h', 'ˈaʊ'],
    'who': ['h', 'ˈu'],
    'which': ['w', 'ˈɪ', 'tʃ'],
    'because': ['b', 'ɪ', 'ˈk', 'ɔ', 'z'],
    'through': ['θ', 'r', 'ˈu'],
    'though': ['ð', 'ˈoʊ'],
    'thought': ['θ', 'ˈɔ', 't'],
    'after': ['ˈæ', 'f', 't', 'ɚ'],
    'before': ['b', 'ɪ', 'ˈf', 'ɔ', 'r'],
    'between': ['b', 'ɪ', 'ˈt', 'w', 'i', 'n'],
    'over': ['ˈoʊ', 'v', 'ɚ'],
    'under': ['ˈʌ', 'n', 'd', 'ɚ'],
    'out': ['ˈaʊ', 't'],
    'again': ['ə', 'ˈg', 'ɛ', 'n'],
    'also': ['ˈɔ', 'l', 's', 'oʊ'],
    'only': ['ˈoʊ', 'n', 'l', 'i'],
    'just': ['dʒ', 'ə', 's', 't'],
    'very': ['v', 'ˈɛ', 'r', 'i'],
    'too': ['t', 'ˈu'],
    'more': ['m', 'ˈɔ', 'r'],
    'most': ['m', 'ˈoʊ', 's', 't'],
    'some': ['s', 'ə', 'm'],
    'any': ['ˈɛ', 'n', 'i'],
    'many': ['m', 'ˈɛ', 'n', 'i'],
    'much': ['m', 'ˈʌ', 'tʃ'],
    'every': ['ˈɛ', 'v', 'r', 'i'],
    'each': ['ˈi', 'tʃ'],
    'other': ['ˈʌ', 'ð', 'ɚ'],
    'another': ['ə', 'ˈn', 'ʌ', 'ð', 'ɚ'],
    'no': ['n', 'ˈoʊ'],
    'never': ['n', 'ˈɛ', 'v', 'ɚ'],
    'always': ['ˈɔ', 'l', 'w', 'eɪ', 'z'],
    'now': ['n', 'ˈaʊ'],
    'well': ['w', 'ˈɛ', 'l'],

    // ── Pronouns & auxiliaries ────────────────────────────────────────────
    'i': ['ˈaɪ'],
    'me': ['m', 'i'],
    'my': ['m', 'aɪ'],
    'you': ['j', 'u'],
    'your': ['j', 'ɔ', 'r'],
    'he': ['h', 'i'],
    'him': ['h', 'ɪ', 'm'],
    'his': ['h', 'ɪ', 'z'],
    'she': ['ʃ', 'ˈi'],
    'her': ['h', 'ɚ'],
    'it': ['ɪ', 't'],
    'its': ['ɪ', 't', 's'],
    'we': ['w', 'i'],
    'us': ['ə', 's'],
    'our': ['ˈaʊ', 'ɚ'],
    'they': ['ð', 'ˈeɪ'],
    'them': ['ð', 'ə', 'm'],
    'their': ['ð', 'ˈɛ', 'r'],
    'am': ['ə', 'm'],
    'is': ['ɪ', 'z'],
    'are': ['ɑ', 'r'],
    'was': ['w', 'ə', 'z'],
    'were': ['w', 'ɚ'],
    'been': ['b', 'ɪ', 'n'],
    'being': ['b', 'ˈi', 'ɪ', 'ŋ'],
    'do': ['d', 'u'],
    'does': ['d', 'ə', 'z'],
    'did': ['d', 'ɪ', 'd'],
    'doing': ['d', 'ˈu', 'ɪ', 'ŋ'],
    'should': ['ʃ', 'ʊ', 'd'],
    'may': ['m', 'ˈeɪ'],
    'might': ['m', 'ˈaɪ', 't'],
    'must': ['m', 'ə', 's', 't'],

    // ── Common lesson / app vocabulary ────────────────────────────────────
    'yes': ['j', 'ˈɛ', 's'],
    'hello': ['h', 'ə', 'ˈl', 'oʊ'],
    'hi': ['h', 'ˈaɪ'],
    'please': ['p', 'l', 'ˈi', 'z'],
    'thanks': ['θ', 'ˈæ', 'ŋ', 'k', 's'],
    'sorry': ['s', 'ˈɑ', 'r', 'i'],
    'help': ['h', 'ˈɛ', 'l', 'p'],
    'want': ['w', 'ˈɑ', 'n', 't'],
    'need': ['n', 'ˈi', 'd'],
    'make': ['m', 'ˈeɪ', 'k'],
    'made': ['m', 'ˈeɪ', 'd'],
    'take': ['t', 'ˈeɪ', 'k'],
    'get': ['g', 'ˈɛ', 't'],
    'give': ['g', 'ˈɪ', 'v'],
    'find': ['f', 'ˈaɪ', 'n', 'd'],
    'know': ['n', 'ˈoʊ'],
    'time': ['t', 'ˈaɪ', 'm'],
    'way': ['w', 'ˈeɪ'],
    'day': ['d', 'ˈeɪ'],
    'today': ['t', 'ə', 'ˈd', 'eɪ'],
    'word': ['w', 'ˈɝ', 'd'],
    'words': ['w', 'ˈɝ', 'd', 'z'],
    'sentence': ['s', 'ˈɛ', 'n', 't', 'ə', 'n', 's'],
    'read': ['r', 'ˈi', 'd'],
    'reading': ['r', 'ˈi', 'd', 'ɪ', 'ŋ'],
    'book': ['b', 'ˈʊ', 'k'],
    'learn': ['l', 'ˈɝ', 'n'],
    'learning': ['l', 'ˈɝ', 'n', 'ɪ', 'ŋ'],
    'study': ['s', 't', 'ˈʌ', 'd', 'i'],
    'open': ['ˈoʊ', 'p', 'ə', 'n'],
    'question': ['k', 'w', 'ˈɛ', 's', 'tʃ', 'ə', 'n'],
    'answer': ['ˈæ', 'n', 's', 'ɚ'],
    'use': ['j', 'ˈu', 'z'],
    'using': ['j', 'ˈu', 'z', 'ɪ', 'ŋ'],
    'used': ['j', 'ˈu', 'z', 'd'],
    'user': ['j', 'ˈu', 'z', 'ɚ'],
    'world': ['w', 'ˈɝ', 'l', 'd'],
    'life': ['l', 'ˈaɪ', 'f'],
    'people': ['p', 'ˈi', 'p', 'ə', 'l'],
    'person': ['p', 'ˈɝ', 's', 'ə', 'n'],
    'self': ['s', 'ˈɛ', 'l', 'f'],
    'soul': ['s', 'ˈoʊ', 'l'],
    'permanent': ['p', 'ˈɝ', 'm', 'ə', 'n', 'ə', 'n', 't'],
    'impermanence': ['ɪ', 'm', 'ˈp', 'ɝ', 'm', 'ə', 'n', 'ə', 'n', 's'],
    'mind': ['m', 'ˈaɪ', 'n', 'd'],
    'calm': ['k', 'ˈɑ', 'm'],
    'peace': ['p', 'ˈi', 's'],
    'wisdom': ['w', 'ˈɪ', 'z', 'd', 'ə', 'm'],
    'kind': ['k', 'ˈaɪ', 'n', 'd'],
    'good': ['g', 'ˈʊ', 'd'],
    'true': ['t', 'r', 'ˈu'],
    'truth': ['t', 'r', 'ˈu', 'θ'],
    'new': ['n', 'ˈu'],
    'first': ['f', 'ˈɝ', 's', 't'],
    'last': ['l', 'ˈæ', 's', 't'],
    'right': ['r', 'ˈaɪ', 't'],
    'clear': ['k', 'l', 'ˈɪ', 'r'],
    'slow': ['s', 'l', 'ˈoʊ'],
    'slowly': ['s', 'l', 'ˈoʊ', 'l', 'i'],
    'fast': ['f', 'ˈæ', 's', 't'],
    'english': ['ˈɪ', 'ŋ', 'g', 'l', 'ɪ', 'ʃ'],
    'vietnamese': ['v', 'i', 'ˌɛ', 't', 'n', 'ə', 'ˈm', 'i', 'z'],
  };

  /// Unstressed English function words (for [ProsodicStress.unstressed]).
  static const Set<String> functionWords = {
    'a', 'an', 'the', 'and', 'or', 'but', 'if', 'so', 'as', 'at', 'by', 'for',
    'from', 'into', 'onto', 'on', 'in', 'to', 'of', 'with', 'than', 'then',
    'that', 'this', 'these', 'those', 'there', 'here', 'it', 'its', 'he', 'him',
    'his', 'she', 'her', 'we', 'us', 'our', 'they', 'them', 'their', 'you',
    'your', 'i', 'me', 'my', 'am', 'is', 'are', 'was', 'were', 'been', 'be',
    'being', 'do', 'does', 'did', 'have', 'has', 'had', 'will', 'would', 'can',
    'could', 'should', 'may', 'might', 'must', 'some', 'any', 'just', 'very',
  };

  /// Contrastive / negation focus words receive primary stress by default.
  static const Set<String> focusWords = {'not', 'no', 'never', 'only', 'all'};

  static bool isFunctionWord(String lowerWord) =>
      functionWords.contains(lowerWord);

  static bool isFocusWord(String lowerWord) => focusWords.contains(lowerWord);

  static List<String>? lookup(String lowerWord) => entries[lowerWord];

  /// Known English token either in CMU (when loaded) or in this core lexicon.
  static bool isKnownEnglishWord(String lowerWord) =>
      entries.containsKey(lowerWord) ||
      (CMUDictionaryService.isInitialized &&
          CMUDictionaryService.hasWord(lowerWord));

  /// Resolves inflections / transparent compounds when CMU missed the surface
  /// form (`worklist` → `work`+`list`, `creators` → `creator`+`s`, …).
  static List<String>? lookupWithMorphology(String lowerWord) {
    final direct = entries[lowerWord];
    if (direct != null) return direct;
    if (CMUDictionaryService.isInitialized &&
        CMUDictionaryService.hasWord(lowerWord)) {
      return null; // Caller uses CMU directly.
    }

    List<String>? stemIpa(String stem) {
      if (CMUDictionaryService.isInitialized &&
          CMUDictionaryService.hasWord(stem)) {
        return CMUDictionaryService.getIPA(stem);
      }
      return entries[stem];
    }

    // Transparent compound split (≥3 chars each side), e.g. work+list.
    if (lowerWord.length >= 7 && !lowerWord.contains("'")) {
      for (var cut = 3; cut <= lowerWord.length - 3; cut++) {
        final left = lowerWord.substring(0, cut);
        final right = lowerWord.substring(cut);
        if (!entries.containsKey(left)) continue;
        final rightIpa = stemIpa(right);
        if (rightIpa == null) continue;
        return [...entries[left]!, ...rightIpa];
      }
    }

    List<String> voicedPlural(List<String> base) {
      final last = base.isEmpty ? '' : stripStress(base.last);
      final suffix = const {'s', 'z', 'ʃ', 'ʒ', 'tʃ', 'dʒ'}.contains(last)
          ? const ['ɪ', 'z']
          : (const {'p', 't', 'k', 'f', 'θ'}.contains(last)
              ? const ['s']
              : const ['z']);
      return [...base, ...suffix];
    }

    if (lowerWord.endsWith('es') && lowerWord.length > 4) {
      final stem = lowerWord.substring(0, lowerWord.length - 2);
      final base = stemIpa(stem);
      if (base != null) return voicedPlural(base);
    }
    if (lowerWord.endsWith('s') &&
        !lowerWord.endsWith('ss') &&
        lowerWord.length > 3) {
      final stem = lowerWord.substring(0, lowerWord.length - 1);
      final base = stemIpa(stem);
      if (base != null) return voicedPlural(base);
    }
    if (lowerWord.endsWith('ing') && lowerWord.length > 5) {
      final stem = lowerWord.substring(0, lowerWord.length - 3);
      final base = stemIpa(stem) ?? stemIpa('${stem}e');
      if (base != null) return [...base, 'ɪ', 'ŋ'];
    }
    if (lowerWord.endsWith('ed') && lowerWord.length > 4) {
      final stem = lowerWord.substring(0, lowerWord.length - 2);
      final base = stemIpa(stem) ?? stemIpa('${stem}e');
      if (base != null) {
        final last = base.isEmpty ? '' : stripStress(base.last);
        final suffix = (last == 't' || last == 'd')
            ? const ['ɪ', 'd']
            : (const {'p', 'k', 'f', 'θ', 's', 'ʃ', 'tʃ'}.contains(last)
                ? const ['t']
                : const ['d']);
        return [...base, ...suffix];
      }
    }
    return null;
  }
}

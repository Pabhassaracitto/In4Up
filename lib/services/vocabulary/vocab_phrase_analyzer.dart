import '../../features/grammar/models/phrase_info.dart';
import '../../features/grammar/services/grammar_analysis_service.dart';
import '../../features/grammar/services/phrase_builder.dart';
import '../../features/grammar/services/verb_group_reader.dart';
import 'english_lemma_resolver.dart';
import 'vocabulary_form_index.dart';

/// Reuses the grammar engine without normalizing/replacing the source text.
/// Offsets are Dart UTF-16 offsets in the supplied string, never in a lemma.
/// Results are suggestions, not a claim that a span is an idiom/collocation.
class VocabPhraseAnalyzer {
  static List<PhraseInfo> detect(String text, {String language = 'en'}) {
    if (VocabularyFormIndex.languageKey(language) != 'en' ||
        text.length > 1000 || !RegExp(r'^[\x00-\x7F’“”–—\s]+$').hasMatch(text)) {
      return [];
    }
    final raw = GrammarAnalysisService.instance.analyzeLine(text).tokens;
    if (raw.length < 2 || raw.length > 64) return [];
    final tokens = <StructureToken>[];
    for (var i = 0; i < raw.length; i++) {
      final token = raw[i];
      final lemmas = EnglishLemmaResolver.suggest(token.surface);
      tokens.add(StructureToken(
        surface: token.surface,
        normalized: token.normalized,
        lemma: lemmas.length == 1 ? lemmas.single : token.lemma,
        category: token.category,
        subCategory: token.subCategory,
        confidence: token.confidence,
        startOffset: token.startOffset,
        endOffset: token.endOffset,
        sourceIndex: i,
      ));
    }
    final builder = PhraseBuilder();
    final found = <String, PhraseInfo>{};
    for (var i = 0; i < tokens.length; i++) {
      final result = builder.build(tokens, anchorIndex: i);
      for (final phrase in [result.phrase, result.outer]) {
        if (phrase == null || phrase.confidence < 0.75) continue;
        final words = tokens.where((token) => token.isWord &&
            token.startOffset >= phrase.startOffset && token.endOffset <= phrase.endOffset);
        if (words.length < 2 || words.every((token) => token.confidence < 0.6)) continue;
        found['${phrase.kind.name}:${phrase.startOffset}:${phrase.endOffset}'] = phrase;
      }
    }
    return found.values.toList();
  }

  /// A subtype is assigned only when a phrase covers the entire selection.
  static PhraseInfo? classify(String text, {String language = 'en'}) {
    final trimmed = text.trim();
    if (!RegExp(r'\s').hasMatch(trimmed)) return null;
    final full = detect(trimmed, language: language).where((phrase) =>
        phrase.startOffset == 0 && phrase.endOffset == trimmed.length).toList();
    // A lexical phrasal verb is more informative than the enclosing VP.
    full.sort((a, b) => (a.kind == PhraseKind.phrasalV ? 0 : 1)
        .compareTo(b.kind == PhraseKind.phrasalV ? 0 : 1));
    return full.isEmpty ? null : full.first;
  }
}

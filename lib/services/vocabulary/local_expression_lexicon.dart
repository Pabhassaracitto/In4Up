import 'vocabulary_form_index.dart';

/// Small authored, offline teaching lexicon, NOT a trained semantic model.
/// A match is a possible reading: a phrase can also be used literally.
class LocalExpression {
  const LocalExpression(this.id, this.form, this.kind, this.gloss);
  final String id;
  final String form;
  final String kind;
  final String gloss;
  String get provenance => 'In4Up editorial lexicon v1';
}

class ExpressionMatch {
  const ExpressionMatch(this.entry, this.start, this.end, this.surface);
  final LocalExpression entry;
  /// UTF-16 offsets into the original, unmodified source string.
  final int start;
  final int end;
  final String surface;
}

abstract final class LocalExpressionLexicon {
  static const entries = <LocalExpression>[
    LocalExpression('idiom.break-the-ice', 'break the ice', 'idiom',
        'Make people feel more relaxed at the start of an interaction.'),
    LocalExpression('idiom.piece-of-cake', 'a piece of cake', 'idiom',
        'Something that is easy to do; also has a literal food reading.'),
    LocalExpression('idiom.under-the-weather', 'under the weather', 'idiom',
        'Feeling slightly ill.'),
    LocalExpression('idiom.once-in-a-blue-moon', 'once in a blue moon', 'idiom',
        'Very rarely.'),
    LocalExpression('idiom.spill-the-beans', 'spill the beans', 'idiom',
        'Reveal information that was meant to remain secret.'),
    LocalExpression('collocation.make-a-decision', 'make a decision', 'collocation',
        'Choose what to do after considering possibilities.'),
    LocalExpression('collocation.pay-attention', 'pay attention', 'collocation',
        'Direct your awareness towards something.'),
    LocalExpression('collocation.heavy-rain', 'heavy rain', 'collocation',
        'Rain falling in large amounts.'),
    LocalExpression('collocation.take-a-break', 'take a break', 'collocation',
        'Stop an activity briefly to rest.'),
    LocalExpression('phrasal.give-up', 'give up', 'phrasal verb',
        'Stop trying or stop an activity; interpretation depends on context.'),
    LocalExpression('phrasal.look-after', 'look after', 'phrasal verb',
        'Take care of someone or something.'),
    LocalExpression('phrasal.turn-down', 'turn down', 'phrasal verb',
        'Refuse, or reduce a setting such as volume; check the context.'),
  ];

  static LocalExpression? byId(String? id) =>
      entries.where((entry) => entry.id == id).firstOrNull;

  /// Exact contiguous lexical matches only. No punctuation bridging, stemming,
  /// semantic certainty scores, discontinuous spans or network requests.
  static List<ExpressionMatch> detect(String source, {String language = 'en'}) {
    if (VocabularyFormIndex.languageKey(language) != 'en' ||
        source.length > 10000) return [];
    final tokens = RegExp(r"[\p{L}\p{M}\p{N}_]+(?:['’\-][\p{L}\p{M}\p{N}_]+)*|[^\s]", unicode: true)
        .allMatches(source).toList();
    if (tokens.length > 2000) return [];
    final found = <ExpressionMatch>[];
    for (final entry in entries) {
      final words = entry.form.split(' ');
      for (var i = 0; i + words.length <= tokens.length; i++) {
        var matches = true;
        for (var j = 0; j < words.length; j++) {
          if (tokens[i + j].group(0)!.toLowerCase() != words[j]) {
            matches = false;
            break;
          }
        }
        if (!matches) continue;
        final start = tokens[i].start;
        final end = tokens[i + words.length - 1].end;
        found.add(ExpressionMatch(entry, start, end, source.substring(start, end)));
      }
    }
    found.sort((a, b) => a.start.compareTo(b.start));
    return found;
  }
}

import 'package:in4up/core/language/localized_material.dart';

import '../models/vocabulary_type.dart';

/// Explainable default for a user-selected text span. This is deliberately a
/// suggestion heuristic, not a grammar/POS classifier.
enum VocabularyTypeSuggestionEvidence {
  singleToken,
  terminalPunctuation,
  lineBreak,
  multipleTokens,
}

class VocabularyTypeSuggestion {
  const VocabularyTypeSuggestion({
    required this.type,
    required this.tokenCount,
    required this.evidence,
  });

  final VocabularyType type;
  final int tokenCount;
  final VocabularyTypeSuggestionEvidence evidence;
}

VocabularyTypeSuggestion suggestVocabularyType(String sourceText) {
  final text = sourceText.trim();
  final tokenCount = text.isEmpty ? 0 : RegExp(r'\S+').allMatches(text).length;
  if (tokenCount > 0 &&
      (text.endsWith('.') || text.endsWith('!') || text.endsWith('?') ||
          text.endsWith('…'))) {

    return VocabularyTypeSuggestion(
      type: VocabularyType.sentence,
      tokenCount: tokenCount,
      evidence: VocabularyTypeSuggestionEvidence.terminalPunctuation,
    );
  }
  if (tokenCount > 0 && (text.contains('\n') || text.contains('\r'))) {
    return VocabularyTypeSuggestion(
      type: VocabularyType.sentence,
      tokenCount: tokenCount,
      evidence: VocabularyTypeSuggestionEvidence.lineBreak,
    );
  }
  if (tokenCount <= 1) {
    return VocabularyTypeSuggestion(
      type: VocabularyType.word,
      tokenCount: tokenCount,
      evidence: VocabularyTypeSuggestionEvidence.singleToken,
    );
  }
  return VocabularyTypeSuggestion(
    type: VocabularyType.phrase,
    tokenCount: tokenCount,
    evidence: VocabularyTypeSuggestionEvidence.multipleTokens,
  );
}

/// A compact, consistent type picker used by source-selection save flows.
class VocabularyTypeSelector extends StatelessWidget {
  const VocabularyTypeSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.includeParagraph = false,
  });

  final VocabularyType value;
  final ValueChanged<VocabularyType> onChanged;
  final bool includeParagraph;

  @override
  Widget build(BuildContext context) {
    final types = <VocabularyType>[
      VocabularyType.word,
      VocabularyType.phrase,
      VocabularyType.sentence,
      if (includeParagraph) VocabularyType.paragraph,
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final type in types)
          ChoiceChip(
            label: Text(type.label(context)),
            selected: value == type,
            selectedColor: type.color,
            onSelected: (selected) {
              if (selected) onChanged(type);
            },
          ),
      ],
    );
  }
}

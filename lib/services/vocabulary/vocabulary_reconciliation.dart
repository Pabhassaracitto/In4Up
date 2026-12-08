import 'dart:convert';
import '../../models/word_entry.dart';
import 'english_lemma_resolver.dart';
import 'vocabulary_form_index.dart';

/// Immutable preview. Rechecked against current data at confirmation time.
class FormLinkProposal {
  FormLinkProposal(WordEntry source, WordEntry target)
      : sourceId = source.id, targetId = target.id,
        surface = source.word, lemma = target.word,
        sourceMeaning = _describe(source), targetMeaning = _describe(target),
        sourceStamp = stamp(source), targetStamp = stamp(target);
  static String _describe(WordEntry entry) =>
      [entry.partOfSpeech, entry.senseLabel, entry.meaning]
          .whereType<String>().where((s) => s.trim().isNotEmpty).join(' · ');
  final String sourceId, targetId, surface, lemma;
  final String sourceMeaning, targetMeaning, sourceStamp, targetStamp;
  String get key => jsonEncode([sourceId, targetId]);

  /// Review progress and source evidence are NOT a reason to rewrite identity.
  static String stamp(WordEntry entry) => jsonEncode([
    entry.word, entry.meaning, entry.languages, entry.partOfSpeech,
    entry.senseLabel, entry.expressionId, entry.phraseKind, entry.vocabType.name,
    entry.surfaceForms,
  ]);
}

/// Conservative offline inventory review. No deletion, score copying, context
/// movement or automatic lemma creation. Exact entries ALWAYS keep priority.
abstract final class VocabularyReconciliation {
  static List<FormLinkProposal> preview(Iterable<WordEntry> entries,
      {int limit = 200}) {
    if (limit <= 0) return [];
    final words = entries.toList();
    final index = VocabularyFormIndex(words);
    final aliasOwners = <String, Set<String>>{};
    for (final word in words) {
      for (final form in word.surfaceForms) {
        aliasOwners.putIfAbsent(VocabularyFormIndex.key(form), () => {}).add(word.id);
      }
    }
    final result = <FormLinkProposal>[];
    for (final source in words) {
      if (!_englishOnly(source)) continue;
      final bases = EnglishLemmaResolver.suggest(source.word);
      if (bases.length != 1) continue;
      final target = index.exact(bases.single, language: 'en',
          partOfSpeech: source.partOfSpeech, senseLabel: source.senseLabel);
      if (target == null || target.id == source.id || !_englishOnly(target) ||
          !_compatible(source, target)) continue;
      final form = VocabularyFormIndex.key(source.word);
      if (target.surfaceForms.any((f) => VocabularyFormIndex.key(f) == form)) continue;
      // Do not add a second owner, even though an exact source shadows it today.
      if ((aliasOwners[form] ?? <String>{}).any((id) => id != target.id)) continue;
      result.add(FormLinkProposal(source, target));
      if (result.length >= limit) break;
    }
    return List.unmodifiable(result);
  }

  static bool _englishOnly(WordEntry entry) => entry.languages.isNotEmpty &&
      entry.languages.every((l) => VocabularyFormIndex.languageKey(l) == 'en');
  static bool _compatible(WordEntry a, WordEntry b) =>
      (a.partOfSpeech == null || b.partOfSpeech == null ||
          VocabularyFormIndex.key(a.partOfSpeech!) == VocabularyFormIndex.key(b.partOfSpeech!)) &&
      ((a.senseLabel ?? '').trim().isEmpty || (b.senseLabel ?? '').trim().isEmpty ||
          a.senseLabel!.trim().toLowerCase() == b.senseLabel!.trim().toLowerCase());

  static bool isCurrent(FormLinkProposal proposal, Iterable<WordEntry> words) =>
      preview(words, limit: 1 << 30).any((p) => p.key == proposal.key &&
          p.sourceStamp == proposal.sourceStamp &&
          p.targetStamp == proposal.targetStamp);
}

/// Journal item for one target entry. It records deltas and fingerprints only;
/// never a WordEntry snapshot or review history.
class FormLinkOperationItem {
  FormLinkOperationItem({
    required this.targetId,
    required List<String> forms,
    required this.beforeStamp,
    required this.afterStamp,
    this.state = 'pending',
  }) : forms = List<String>.unmodifiable(forms);

  final String targetId;
  final List<String> forms;
  final String beforeStamp;
  final String afterStamp;
  String state;

  Map<String, dynamic> toJson() => {
        'targetId': targetId,
        'forms': forms,
        'beforeStamp': beforeStamp,
        'afterStamp': afterStamp,
        'state': state,
      };

  factory FormLinkOperationItem.fromJson(Map<String, dynamic> json) =>
      FormLinkOperationItem(
        targetId: json['targetId'] as String? ?? '',
        forms: (json['forms'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(growable: false),
        beforeStamp: json['beforeStamp'] as String? ?? '',
        afterStamp: json['afterStamp'] as String? ?? '',
        state: json['state'] as String? ?? 'pending',
      );
}

/// Durable local operation intent and state. States are applying/applied/
/// undoing/undone/partial; each target item advances independently.
class FormLinkOperation {
  FormLinkOperation({
    required this.id,
    required this.createdAt,
    required this.targets,
    this.state = 'applying',
  });

  final String id;
  final DateTime createdAt;
  final List<FormLinkOperationItem> targets;
  String state;

  bool get hasAppliedTargets => targets.any((item) => item.state == 'applied');
  bool get isUndoable => hasAppliedTargets && state != 'undone';

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'state': state,
        'targets': targets.map((item) => item.toJson()).toList(),
      };

  factory FormLinkOperation.fromJson(Map<String, dynamic> json) =>
      FormLinkOperation(
        id: json['id'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        state: json['state'] as String? ?? 'applying',
        targets: (json['targets'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map((item) => FormLinkOperationItem.fromJson(
                  Map<String, dynamic>.from(item),
                ))
            .toList(),
      );
}

/// Receipt points to durable intent and lists only aliases actually applied.
/// It remains usable after process restart; it never contains score snapshots.
class FormLinkReceipt {
  FormLinkReceipt({
    required this.operationId,
    required Map<String, List<String>> added,
    required Map<String, String> afterStamps,
  })  : added = Map.unmodifiable(added.map((id, forms) =>
            MapEntry(id, List<String>.unmodifiable(forms)))),
        afterStamps = Map.unmodifiable(afterStamps);

  final String operationId;
  final Map<String, List<String>> added;
  final Map<String, String> afterStamps;

  int get count => added.values.fold(0, (sum, forms) => sum + forms.length);
}

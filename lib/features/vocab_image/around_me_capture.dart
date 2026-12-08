import 'dart:typed_data';

import '../../models/vocab_context.dart';
import '../../models/word_entry.dart';
import '../../providers/vocabulary_provider.dart';
import '../../services/vocabulary/vocabulary_form_index.dart';

/// The basic collection flow deliberately has no recognition/network backend.
class AroundMeDraft {
  AroundMeDraft({
    required Uint8List photo,
    required this.word,
    required this.meaning,
    required this.language,
    this.note = '',
  }) : photo = Uint8List.fromList(photo);
  final Uint8List photo;
  final String word, meaning, language, note;
  bool get isValid =>
      photo.isNotEmpty &&
      photo.length <= 12 * 1024 * 1024 &&
      word.trim().length >= 2 &&
      word.trim().length <= 120 &&
      meaning.trim().isNotEmpty &&
      meaning.length <= 1000 &&
      note.length <= 2000 &&
      RegExp(r'^[a-z]{2,4}$').hasMatch(language.trim().toLowerCase());
}

class AroundMeExisting {
  const AroundMeExisting(
    this.id,
    this.primary,
    this.secondary, {
    this.ambiguous = false,
  });
  final String id;
  final bool ambiguous;
  final String? primary, secondary;
  bool get isFull => (primary ?? '').isNotEmpty && (secondary ?? '').isNotEmpty;
  bool sameAs(AroundMeExisting? other) =>
      other != null &&
      id == other.id &&
      primary == other.primary &&
      secondary == other.secondary;
}

enum AroundMeSaveStatus {
  saved,
  invalid,
  duplicateNeedsApproval,
  full,
  ambiguous,
  changed,
  cancelled,
  failed,
}

/// All provider writes happen synchronously after the final current/duplicate
/// checks. No write is made merely by taking, replacing or dismissing a photo.
class AroundMeCollector {
  AroundMeCollector({
    required this.lookup,
    required this.storePhoto,
    required this.commit,
  });
  final AroundMeExisting? Function(String word, String language) lookup;
  final Future<String?> Function(Uint8List photo) storePhoto;
  final bool Function(
    AroundMeDraft draft,
    String path,
    AroundMeExisting? existing,
  )
  commit;
  bool _busy = false;

  Future<AroundMeSaveStatus> save(
    AroundMeDraft draft, {
    required bool Function() isCurrent,
    String? approvedExistingId,
  }) async {
    if (_busy) return AroundMeSaveStatus.failed;
    if (!draft.isValid) return AroundMeSaveStatus.invalid;
    if (!isCurrent()) return AroundMeSaveStatus.cancelled;
    _busy = true;
    try {
      final existing = lookup(
        draft.word.trim(),
        draft.language.trim().toLowerCase(),
      );
      if (existing?.ambiguous ?? false) return AroundMeSaveStatus.ambiguous;
      if (existing != null && existing.id != approvedExistingId)
        return AroundMeSaveStatus.duplicateNeedsApproval;
      if (existing?.isFull ?? false) return AroundMeSaveStatus.full;
      final path = await storePhoto(draft.photo);
      if (!isCurrent()) return AroundMeSaveStatus.cancelled;
      if (path == null || path.isEmpty) return AroundMeSaveStatus.failed;
      final latest = lookup(
        draft.word.trim(),
        draft.language.trim().toLowerCase(),
      );
      if (existing == null ? latest != null : !existing.sameAs(latest))
        return AroundMeSaveStatus.changed;
      return commit(draft, path, existing)
          ? AroundMeSaveStatus.saved
          : AroundMeSaveStatus.failed;
    } catch (_) {
      return AroundMeSaveStatus.failed;
    } finally {
      _busy = false;
    }
  }

  factory AroundMeCollector.onProvider(
    VocabularyProvider provider,
    Future<String?> Function(Uint8List) storePhoto,
  ) => AroundMeCollector(
    lookup: (word, language) {
      final matches = provider.allWords
          .where(
            (entry) =>
                VocabularyFormIndex.key(entry.word) ==
                    VocabularyFormIndex.key(word) &&
                entry.languages.any(
                  (code) => VocabularyFormIndex.languageKey(code) == language,
                ),
          )
          .toList();
      if (matches.length > 1)
        return const AroundMeExisting('ambiguous', null, null, ambiguous: true);
      final entry = matches.isEmpty ? null : matches.single;
      return entry == null
          ? null
          : AroundMeExisting(entry.id, entry.imageUrl, entry.imageUrl2);
    },
    storePhoto: storePhoto,
    commit: (draft, path, existing) {
      // Existing meaning/notes/ratings are never overwritten by collection.
      final context = VocabContext(
        id: 'around_${DateTime.now().microsecondsSinceEpoch}',
        sourceType: 'manual',
        sourceName: 'Photo collection',
        surroundingText: draft.note.trim().isEmpty
            ? draft.word.trim()
            : draft.note.trim(),
        encounteredAt: DateTime.now(),
      );
      final WordEntry entry = provider.addWithAutoClassify(
        text: draft.word.trim(),
        canonicalText: draft.word.trim(),
        meaning: existing == null ? draft.meaning.trim() : '',
        language: draft.language.trim().toLowerCase(),
        context: context,
      );
      if (existing != null && entry.id != existing.id) return false;
      if ((entry.imageUrl ?? '').isEmpty) {
        provider.updateImageUrl(entry.id, path);
      } else if ((entry.imageUrl2 ?? '').isEmpty) {
        provider.updateImageUrl2(entry.id, path);
      } else {
        return false;
      }
      return entry.imageUrl == path || entry.imageUrl2 == path;
    },
  );
}

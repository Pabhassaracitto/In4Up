import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:in4up/features/learn_by_heart/models/learn_by_heart_item.dart';
import 'package:in4up/features/learn_by_heart/models/recitation_category.dart';
import 'package:in4up/features/learn_by_heart/models/recitation_language.dart';
import 'package:in4up/models/cabin_source_anchor.dart';

import '../models/cabin_session.dart';
import 'cabin_session_store.dart';

/// A deliberate text snapshot into the existing recall tool. No new scheduler,
/// no copied audio, and no automatic rating or learning activity is recorded.
class CabinStudyBridge {
  const CabinStudyBridge();

  CabinSourceAnchor anchor(CabinSession session, CabinTranscriptEntry entry) {
    final value = CabinSourceAnchor.tryParse({
      'sessionId': session.id, 'entryId': entry.id,
      'offsetMs': entry.offset.inMilliseconds,
    });
    if (value == null) throw ArgumentError('Invalid Cabin source');
    return value;
  }

  /// Stable IDs make repeat taps idempotent, including older ID-less journals.
  String itemId(CabinSourceAnchor source) =>
      'cabin-${sha256.convert(utf8.encode(jsonEncode(source.toJson())))}';

  LearnByHeartItem prepare({required CabinSession session,
      required CabinTranscriptEntry entry, Iterable<LearnByHeartItem> existing = const [],
      DateTime? now}) {
    if (entry.sourceText.trim().isEmpty) throw ArgumentError('Empty source text');
    final source = anchor(session, entry);
    final id = itemId(source);
    // Reopening an existing snapshot must not overwrite the learner's edits,
    // language choice, FSRS state, history, favorites or due date.
    for (final item in existing) {
      if (item.id == id) return item;
    }
    return LearnByHeartItem(
      id: id, title: session.title,
      subtitle: 'Cabin · ${entry.offset.inMilliseconds / 1000}s',
      category: RecitationCategory.custom,
      paliText: entry.sourceText, vietnameseText: entry.translatedText,
      sourceLang: entry.sourceLang ?? session.sourceLang,
      targetLang: entry.targetLang ?? session.targetLang,
      memorizeSide: MemorizeSide.source,
      ttsLanguage: entry.sourceLang ?? session.sourceLang,
      cabinSource: source, createdAt: now ?? DateTime.now(),
    );
  }

  /// Resolve through the app-owned store, never through a cloud-supplied path.
  /// A deleted row is not replaced by a nearby sentence at a similar offset.
  Future<CabinSession?> resolve(CabinSourceAnchor source,
      {CabinSessionStore? store}) async {
    final repository = store ?? CabinSessionStore.instance;
    for (final session in await repository.list()) {
      if (session.id != source.sessionId) continue;
      final entries = await repository.loadEntries(session);
      final matches = entries.where((entry) => source.matches(id: entry.id,
          milliseconds: entry.offset.inMilliseconds));
      if (matches.length == 1) return session;
      return null;
    }
    return null;
  }
}

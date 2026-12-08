import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:in4up/models/cabin_source_anchor.dart';
import 'package:in4up/models/vocab_context.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/models/vocabulary_type.dart';
import 'package:in4up/providers/vocabulary_provider.dart';

import '../models/cabin_session.dart';
import '../models/cabin_text_focus.dart';
import 'cabin_study_bridge.dart';

/// Text provenance for the existing vocabulary store, not a new word database.
class CabinVocabCapture {
  const CabinVocabCapture({required this.text, required this.language, required this.context});
  final String text;
  final String language;
  final VocabContext context;
}

class CabinVocabBridge {
  const CabinVocabBridge();
  static const sourceRefType = 'cabinSession';

  /// A word/phrase must be an exact source substring, including CJK and RTL.
  /// Never treat the whole translated sentence as a definition of one word.
  CabinVocabCapture capture({required CabinSession session,
      required CabinTranscriptEntry entry, required String selectedText, DateTime? now}) {
    final text = selectedText.trim();
    final start = entry.sourceText.indexOf(text);
    if (text.isEmpty || text.length > 120 || start < 0) {
      throw ArgumentError('Selection must occur in the Cabin source sentence');
    }
    final anchor = const CabinStudyBridge().anchor(session, entry);
    final ref = jsonEncode(anchor.toJson());
    final key = sha256.convert(utf8.encode(jsonEncode([ref, start, text])));
    final seconds = entry.offset.inSeconds;
    return CabinVocabCapture(text: text, language: entry.sourceLang ?? session.sourceLang,
      context: VocabContext(
        id: 'cabin-$key', sourceType: 'cabin', sourceName: session.title,
        sourceRefType: sourceRefType, sourceRef: ref,
        pageOrPosition: '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
        surroundingText: entry.sourceText, anchorText: text,
        textStartOffset: start, textEndOffset: start + text.length,
        encounteredAt: now ?? DateTime.now(),
      ));
  }

  static CabinSourceAnchor? source(VocabContext context) {
    if (context.sourceRefType != sourceRefType) return null;
    try {
      return CabinSourceAnchor.tryParse(jsonDecode(context.sourceRef ?? ''));
    } catch (_) {
      return null;
    }
  }

  /// Keep word focus separate from the portable row anchor. Old/malformed
  /// contexts still reopen the exact sentence, without guessing a word range.
  static CabinTextFocus? textFocus(VocabContext context) {
    if (source(context) == null) return null;
    return CabinTextFocus.tryCreate(snapshot: context.surroundingText,
        text: context.anchorText, start: context.textStartOffset,
        end: context.textEndOffset);
  }

  /// Reuse the provider's additive, non-rating save path. Existing definitions,
  /// IPA, examples and the three independent skill histories remain intact.
  WordEntry save({required VocabularyProvider provider, required CabinVocabCapture capture,
      String meaning = '', String phonetic = '', String example = '', String? canonicalText,
      VocabularyType? forceType, bool applyTypeToExisting = false,
      bool forceIndependent = false}) {
    if (provider.isLoading) throw StateError('Vocabulary is still loading');
    final word = provider.addWithAutoClassify(text: capture.text, canonicalText: canonicalText,
        meaning: meaning.trim(), phonetic: phonetic.trim().isEmpty ? null : phonetic.trim(),
        forceType: forceType, applyTypeToExisting: applyTypeToExisting,
        forceIndependent: forceIndependent,
        context: capture.context, language: capture.language);
    if ((word.example ?? '').trim().isEmpty && example.trim().isNotEmpty) {
      provider.updateWord(word.id, example: example.trim());
    }
    return word;
  }
}

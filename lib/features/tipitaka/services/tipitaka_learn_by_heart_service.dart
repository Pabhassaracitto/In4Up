import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:in4up/features/learn_by_heart/controllers/learn_by_heart_provider.dart';
import 'package:in4up/features/learn_by_heart/models/learn_by_heart_item.dart';
import 'package:in4up/features/learn_by_heart/models/recitation_category.dart';
import 'package:in4up/features/learn_by_heart/models/recitation_language.dart';
import 'package:in4up/features/tipitaka/models/book.dart';
import 'package:in4up/features/tipitaka/models/segment.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_worklist_service.dart';

/// Reader supplies provenance; existing Learn by Heart owns all FSRS/reviews.
class TipitakaLearnByHeartService {
  const TipitakaLearnByHeartService();

  Future<LearnByHeartItem> savePassage({
    required LearnByHeartProvider provider,
    required TipitakaBook book,
    required TipitakaSegment segment,
    required String bookName,
    String? studyLanguage,
    String contextBefore = '',
    String contextAfter = '',
  }) async {
    final language = studyLanguage ??
        (segment.canonicalPaliText.trim().isNotEmpty
            ? 'pi'
            : segment.firstTranslation?.key ?? 'en');
    final selected = language == 'pi'
        ? segment.canonicalPaliText
        : segment.translationFor(language);
    if (selected.trim().isEmpty) {
      throw ArgumentError('No passage in requested study language: $language');
    }
    final translationLanguage = language == 'pi'
        ? segment.firstTranslation?.key ?? 'en'
        : language;
    final capture = await const TipitakaWorklistService().capture(
      book: book,
      segment: segment,
      selectedText: selected.trim(),
      startOffset: selected.indexOf(selected.trim()),
      endOffset: selected.indexOf(selected.trim()) + selected.trim().length,
      translationLanguage: translationLanguage,
      contextBefore: contextBefore,
      contextAfter: contextAfter,
      // THƯ-52 — đoạn học có thể là Pāḷi hoặc bản dịch; neo nguồn phải mang
      // đúng ngôn ngữ để không đè lên neo Pāḷi cùng offset.
      selectionLanguage: language,
    );
    // Initial storage load must finish before deduplication.
    await provider.loadData();
    final item = preparePassage(
      book: book,
      segment: segment,
      bookName: bookName,
      studyLanguage: language,
      capture: capture,
      existingItems: provider.allItems,
    );
    await provider.saveItem(item);
    return item;
  }

  /// Anchors retain a full fingerprint for reopen/change detection. A database
  /// write (e.g. a highlight) changes size/mtime but not a recall's provenance.
  /// Keep storage location + imported content hash; text is also in recall ID.
  static String recallDatabaseKey(String fingerprint) {
    final match = RegExp(r'^(tipitaka:.*):[0-9]+:[0-9]+:(.*)$')
        .firstMatch(fingerprint);
    return match == null ? fingerprint : '${match[1]}:${match[2]}';
  }

  /// Pure, testable identity boundary. Do not change stableKey globally: older
  /// vocabulary evidence uses it. Adopt legacy items only with matching DB,
  /// study side/language AND content; never overwrite reviewed material.
  static LearnByHeartItem preparePassage({
    required TipitakaBook book,
    required TipitakaSegment segment,
    required String bookName,
    required String studyLanguage,
    required TipitakaStudyCapture capture,
    required Iterable<LearnByHeartItem> existingItems,
  }) {
    final hasPali = segment.canonicalPaliText.trim().isNotEmpty;
    final isPali = studyLanguage == 'pi';
    final text = isPali
        ? segment.canonicalPaliText
        : segment.translationFor(studyLanguage);
    if (text.trim().isEmpty) throw ArgumentError('Empty recall passage');
    final anchor = capture.anchor;
    for (final item in existingItems) {
      final saved = item.sourceAnchor;
      if (saved != null &&
          recallDatabaseKey(saved.sourceDatabaseId) ==
              recallDatabaseKey(anchor.sourceDatabaseId) &&
          saved.stableKey == anchor.stableKey &&
          saved.bookCode == anchor.bookCode &&
          saved.sourceTable == anchor.sourceTable &&
          saved.sourceRowKey == anchor.sourceRowKey &&
          item.memorizeLang == studyLanguage &&
          item.memorizeText == text) {
        return item; // Preserve schedule, history, annotations and audio.
      }
    }
    final identity = jsonEncode([
      recallDatabaseKey(anchor.sourceDatabaseId),
      anchor.bookCode, anchor.sourceTable, anchor.sourceRowKey,
      anchor.bookId, anchor.segmentId,
      anchor.startOffset, anchor.endOffset, studyLanguage, text,
    ]);
    final paragraph = segment.paragraphNo;
    return LearnByHeartItem(
      id: 'tipitaka-recall-${sha256.convert(utf8.encode(identity))}',
      title: paragraph == null
          ? book.displayTitle(studyLanguage)
          : '${book.displayTitle(studyLanguage)} · § $paragraph',
      subtitle: 'Tipiṭaka · $bookName',
      category: RecitationCategory.sutta,
      paliText: segment.canonicalPaliText,
      vietnameseText: isPali ? capture.snapshot.translationText : text,
      sourceLang: 'pi',
      targetLang: isPali ? capture.snapshot.translationLanguage : studyLanguage,
      memorizeSide: isPali && hasPali ? MemorizeSide.source : MemorizeSide.target,
      ttsLanguage: studyLanguage,
      sourceAnchor: anchor,
      contextSnapshot: capture.snapshot,
      createdAt: DateTime.now(),
    );
  }
}

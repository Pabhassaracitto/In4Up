import 'package:in4up/features/tipitaka/models/book.dart';
import 'package:in4up/features/tipitaka/models/segment.dart';
import 'package:in4up/features/tipitaka/services/db_service.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_lookup_target.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_markup.dart';
import 'package:in4up/models/tipitaka_source_anchor.dart';
import 'package:in4up/models/vocab_context.dart';
import 'package:in4up/models/vocabulary_type.dart';
import 'package:in4up/providers/vocabulary_provider.dart';

class TipitakaWorklistSaveResult {
  final String selectedText;
  final String wordId;
  final bool wasExisting;

  /// Ngôn ngữ thật đã lưu cùng từ (THƯ-52) — UI hiện lại để người dùng biết
  /// mình vừa lưu từ Pāḷi hay từ bản dịch.
  final String language;

  const TipitakaWorklistSaveResult({
    required this.selectedText,
    required this.wordId,
    required this.wasExisting,
    this.language = 'pi',
  });
}

class TipitakaStudyCapture {
  final TipitakaSourceAnchor anchor;
  final TipitakaContextSnapshot snapshot;
  final String sourceLabel;

  const TipitakaStudyCapture({
    required this.anchor,
    required this.snapshot,
    required this.sourceLabel,
  });
}

/// Adapter between the Tipiṭaka reader and the existing vocabulary store.
///
/// It intentionally calls [VocabularyProvider.addWithAutoClassify] so a word
/// already saved from Read/PDF/Web is enriched with another context instead
/// of duplicated.
///
/// THƯ-52 (TIPI-TAP-WORDLIST-001) sửa ba chỗ sai ngữ nghĩa ở đây:
///
///  1. **Ngôn ngữ**: trước đây từ lưu ra luôn mang `pi` hễ đoạn có Pāḷi — nên
///     một từ tiếng Việt chọn trong khối bản dịch bị ghi là từ Pāḷi. Nay ngôn
///     ngữ do phía gọi khai (`selectionLanguage`), tức đúng khối chữ đã chạm.
///  2. **Ngữ cảnh**: `surroundingText` lấy theo đoạn văn CỦA CHÍNH ngôn ngữ đã
///     chọn (`sourceText`), không mặc định lấy Pāḷi.
///  3. **Neo nguồn**: neo mang thêm ngôn ngữ nên chọn từ Pāḷi và chọn từ bản
///     dịch ở cùng offset không còn ghi đè nhau.
///  4. **Trùng từ phải theo NGÔN NGỮ** (phản hồi HUB trên PR #415): trước đây
///     chỗ này gọi `addWithAutoClassify` không kèm `canonicalText`, nên provider
///     tra bằng `resolveSurfaceForm` **không ngôn ngữ** — một từ Pāḷi trùng chữ
///     với một mục tiếng Anh/tiếng Việt đã lưu sẽ bị gộp vào mục kia, làm sai
///     ngôn ngữ/nghĩa và báo "đã có" sai. Nay đường ghi dùng `canonicalText` với
///     phạm vi ngôn ngữ (`formIndex.exact`) và tra trùng cũng theo ngôn ngữ:
///     cùng chữ khác ngôn ngữ ⇒ hai mục riêng; cùng chữ cùng ngôn ngữ ⇒ bổ sung
///     ngữ cảnh, **không ghi đè** nghĩa người dùng đã nhập.
class TipitakaWorklistService {
  const TipitakaWorklistService({
    this.sourceIdentityLoader = TipitakaDb.sourceIdentity,
  });

  /// Cho test bơm danh tính CSDL nguồn (mặc định đọc SQLite thật). Nhờ seam này
  /// mà hợp đồng lưu từ kiểm được trong CI mà không cần plugin `sqflite`.
  final Future<String> Function() sourceIdentityLoader;

  Future<TipitakaStudyCapture> capture({
    required TipitakaBook book,
    required TipitakaSegment segment,
    required String selectedText,
    required int startOffset,
    required int endOffset,
    String translationLanguage = 'vi',
    String translationVersion = '',
    String contextBefore = '',
    String contextAfter = '',
    String selectionLanguage = 'pi',
  }) async {
    final selected = selectedText.trim();
    if (selected.isEmpty) {
      throw ArgumentError.value(selectedText, 'selectedText', 'cannot be empty');
    }

    final sourceIdentity = await sourceIdentityLoader();
    final index = book.catalogIndex;
    final anchor = TipitakaSourceAnchor(
      sourceDatabaseId: sourceIdentity,
      bookId: book.id,
      bookCode: index.normalizedCode,
      segmentId: segment.id,
      reference: segment.reference,
      paragraphNo: segment.paragraphNo,
      startOffset: startOffset,
      endOffset: endOffset,
      selectedText: selected,
      sourceTable: segment.sourceTable.trim().isEmpty
          ? index.sourceTable
          : segment.sourceTable,
      sourceRowKey: _sourceRowKey(segment),
      language: selectionLanguage,
    );
    final translatedText = segment.translationFor(translationLanguage).trim();
    final snapshot = TipitakaContextSnapshot(
      paliText: segment.canonicalPaliText,
      translationText: translatedText.isNotEmpty
          ? translatedText
          : segment.firstTranslation?.value ?? '',
      translationLanguage: translationLanguage,
      contextBefore: contextBefore,
      contextAfter: contextAfter,
      translationVersion: translationVersion,
      paragraphNo: segment.paragraphNo,
      selectionLanguage: selectionLanguage,
      capturedAt: DateTime.now(),
    );
    return TipitakaStudyCapture(
      anchor: anchor,
      snapshot: snapshot,
      sourceLabel: '${book.displayTitle(translationLanguage)} · '
          '${segment.reference}',
    );
  }

  Future<TipitakaWorklistSaveResult> saveSelection({
    required VocabularyProvider vocabulary,
    required TipitakaBook book,
    required TipitakaSegment segment,
    required String selectedText,
    required int startOffset,
    required int endOffset,
    String translationLanguage = 'vi',
    String translationVersion = '',
    String contextBefore = '',
    String contextAfter = '',
    VocabularyType? forceType,

    /// Ngôn ngữ của khối chữ đã chọn (`pi` cho Pāḷi, `vi`/`en`/`my`/`th`… cho
    /// bản dịch). Phía gọi biết chính xác khối nào, service không đoán.
    String selectionLanguage = 'pi',

    /// Toàn văn khối chứa từ — giữ NGUYÊN VĂN ngữ cảnh để khi mở lại Wordlist
    /// người học thấy đúng câu mình đã gặp.
    String sourceText = '',
  }) async {
    final selected = selectedText.trim();
    if (selected.isEmpty) {
      throw ArgumentError.value(selectedText, 'selectedText', 'cannot be empty');
    }
    // Chuẩn hoá về MỘT mã gốc trước khi so trùng và trước khi lưu: `vi-VN` ⇒
    // `vi`, `pli` ⇒ `pi`. Không chuẩn hoá thì cùng một ngôn ngữ có thể sinh
    // hai mục chỉ vì mã viết khác (`pi` vs `pli`, `vi` vs `vi-VN`).
    final language = tipitakaBaseLanguage(
      selectionLanguage.trim().isEmpty ? 'pi' : selectionLanguage,
    );

    final studyCapture = await this.capture(
      book: book,
      segment: segment,
      selectedText: selected,
      startOffset: startOffset,
      endOffset: endOffset,
      translationLanguage: translationLanguage,
      translationVersion: translationVersion,
      contextBefore: contextBefore,
      contextAfter: contextAfter,
      selectionLanguage: language,
    );
    final anchor = studyCapture.anchor;
    final snapshot = studyCapture.snapshot;
    final hasPali = segment.canonicalPaliText.trim().isNotEmpty;

    // Ngữ cảnh câu/đoạn: ưu tiên đúng khối người dùng đã chạm; không có thì
    // lấy văn bản của chính ngôn ngữ đó, và chỉ khi trống mới rơi về Pāḷi.
    final fallbackContext = isTipitakaPaliLanguage(language) && hasPali
        ? segment.canonicalPaliText
        : (snapshot.translationText.isNotEmpty
            ? snapshot.translationText
            : segment.canonicalPaliText);
    final surroundingText =
        sourceText.trim().isNotEmpty ? sourceText : fallbackContext;

    final context = VocabContext(
      // Khoá ngữ cảnh đi qua `stableKey` (đã gồm ngôn ngữ) nên Pāḷi và bản
      // dịch cùng offset không gộp thành một ngữ cảnh.
      id: 'tipitaka:${anchor.stableKey}',
      sourceType: 'tipitaka',
      sourceName:
          '${studyCapture.sourceLabel} · ${tipitakaLanguageLabel(language)}',
      pageOrPosition: segment.paragraphNo == null
          ? segment.reference
          : 'paragraph ${segment.paragraphNo}',
      sourceRef: anchor.stableKey,
      sourceRefType: 'tipitaka',
      surroundingText: surroundingText,
      encounteredAt: snapshot.capturedAt,
      anchorText: selected,
      textStartOffset: startOffset,
      textEndOffset: endOffset,
    );

    await VocabularyProvider.ensureBoxOpen();
    // Trùng từ phải TRONG CÙNG NGÔN NGỮ. `resolveSurfaceForm` có tham số
    // `language` nên chỉ thấy mục thuộc ngôn ngữ này (kể cả mục được liên kết
    // dạng bề mặt của nó); không có thì không được viện cớ "đã có" để ghi đè.
    final existing = vocabulary.resolveSurfaceForm(selected, language: language);
    final canonical = (existing?.word ?? selected).trim();
    final entry = vocabulary.addWithAutoClassify(
      text: selected,
      // `canonicalText` đưa lượt ghi vào đường CHÍNH XÁC + có phạm vi ngôn ngữ
      // (`formIndex.exact`); không truyền thì provider đoán surface form không
      // ngôn ngữ và có thể gộp sang mục của ngôn ngữ khác.
      canonicalText: canonical.isEmpty ? selected : canonical,
      context: context,
      // `forceType` do phía gọi quyết (đoạn văn/đoạn đầu sách); loại tự đoán
      // chỉ áp cho lần lưu mới, không đổi loại người dùng đã đặt.
      forceType: forceType ?? _typeFor(selected),
      language: language,
    );
    vocabulary.addTipitakaContextToWord(entry.id, anchor, snapshot);
    return TipitakaWorklistSaveResult(
      selectedText: selected,
      wordId: entry.id,
      wasExisting: existing != null,
      language: language,
    );
  }

  VocabularyType _typeFor(String value) {
    final words = value.trim().split(RegExp(r'\s+'));
    if (words.length == 1) return VocabularyType.word;
    if (RegExp(r'[.!?。！？]').hasMatch(value)) {
      return VocabularyType.sentence;
    }
    return VocabularyType.phrase;
  }

  String _sourceRowKey(TipitakaSegment segment) {
    // The normalized DB currently stores source_row_key separately from the
    // UI model. Reference is still a useful fallback for legacy rows.
    return segment.sourceRowKey.trim().isEmpty
        ? segment.reference.trim()
        : segment.sourceRowKey.trim();
  }
}

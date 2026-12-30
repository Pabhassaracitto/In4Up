import 'dart:convert';

/// A stable pointer from a worklist item back to a Tipiṭaka paragraph.
///
/// The selected text is deliberately kept as a snapshot. Segment/book IDs are
/// the preferred resolver key, while the book code, reference, source row and
/// selected text let older or replaced databases be resolved gracefully.
class TipitakaSourceAnchor {
  final String sourceType;
  final String sourceDatabaseId;
  final int bookId;
  final String bookCode;
  final int segmentId;
  final String reference;
  final int? paragraphNo;
  final int startOffset;
  final int endOffset;
  final String selectedText;
  final String sourceTable;
  final String sourceRowKey;

  /// Ngôn ngữ của CHÍNH đoạn được chọn (`pi` cho Pāḷi, `vi`/`en`/`my`… cho
  /// bản dịch). THƯ-52: cùng một đoạn có thể chọn từ ở khối Pāḷi và ở khối bản
  /// dịch với offset trùng nhau — thiếu ngôn ngữ thì hai neo ghi đè nhau và
  /// ngữ cảnh đã lưu biến thành "từ Pāḷi" trong khi người dùng chọn chữ Việt.
  final String language;

  const TipitakaSourceAnchor({
    this.sourceType = 'tipitaka',
    required this.sourceDatabaseId,
    required this.bookId,
    required this.bookCode,
    required this.segmentId,
    required this.reference,
    required this.paragraphNo,
    required this.startOffset,
    required this.endOffset,
    required this.selectedText,
    this.sourceTable = '',
    this.sourceRowKey = '',
    this.language = 'pi',
  });

  bool get isRangeValid =>
      startOffset >= 0 && endOffset >= startOffset && selectedText.isNotEmpty;

  /// Khoá ổn định của neo nguồn.
  ///
  /// Pāḷi giữ ĐÚNG dạng cũ (`tipitaka:book:segment:start:end`) để dữ liệu đã
  /// lưu trên máy người dùng không sinh neo trùng sau khi cập nhật app; ngôn
  /// ngữ khác được nối thêm đuôi nên không bao giờ đè lên neo Pāḷi cùng offset.
  String get stableKey {
    final base = '$sourceType:$bookId:$segmentId:$startOffset:$endOffset';
    final normalized = language.trim().toLowerCase().replaceAll('_', '-');
    if (normalized.isEmpty || normalized == 'pi' || normalized == 'pli') {
      return base;
    }
    return '$base:$normalized';
  }

  TipitakaSourceAnchor copyWith({
    String? sourceDatabaseId,
    int? bookId,
    String? bookCode,
    int? segmentId,
    String? reference,
    int? paragraphNo,
    int? startOffset,
    int? endOffset,
    String? selectedText,
    String? sourceTable,
    String? sourceRowKey,
    String? language,
  }) {
    return TipitakaSourceAnchor(
      sourceType: sourceType,
      sourceDatabaseId: sourceDatabaseId ?? this.sourceDatabaseId,
      bookId: bookId ?? this.bookId,
      bookCode: bookCode ?? this.bookCode,
      segmentId: segmentId ?? this.segmentId,
      reference: reference ?? this.reference,
      paragraphNo: paragraphNo ?? this.paragraphNo,
      startOffset: startOffset ?? this.startOffset,
      endOffset: endOffset ?? this.endOffset,
      selectedText: selectedText ?? this.selectedText,
      sourceTable: sourceTable ?? this.sourceTable,
      sourceRowKey: sourceRowKey ?? this.sourceRowKey,
      language: language ?? this.language,
    );
  }

  Map<String, dynamic> toJson() => {
        'sourceType': sourceType,
        'sourceDatabaseId': sourceDatabaseId,
        'bookId': bookId,
        'bookCode': bookCode,
        'segmentId': segmentId,
        'reference': reference,
        'paragraphNo': paragraphNo,
        'startOffset': startOffset,
        'endOffset': endOffset,
        'selectedText': selectedText,
        'sourceTable': sourceTable,
        'sourceRowKey': sourceRowKey,
        'language': language,
      };

  factory TipitakaSourceAnchor.fromJson(Map<String, dynamic> json) {
    return TipitakaSourceAnchor(
      sourceType: json['sourceType'] as String? ?? 'tipitaka',
      sourceDatabaseId: json['sourceDatabaseId'] as String? ?? '',
      bookId: (json['bookId'] as num?)?.toInt() ?? 0,
      bookCode: json['bookCode'] as String? ?? '',
      segmentId: (json['segmentId'] as num?)?.toInt() ?? 0,
      reference: json['reference'] as String? ?? '',
      paragraphNo: (json['paragraphNo'] as num?)?.toInt(),
      startOffset: (json['startOffset'] as num?)?.toInt() ?? 0,
      endOffset: (json['endOffset'] as num?)?.toInt() ?? 0,
      selectedText: json['selectedText'] as String? ?? '',
      sourceTable: json['sourceTable'] as String? ?? '',
      sourceRowKey: json['sourceRowKey'] as String? ?? '',
      // Dữ liệu cũ chưa có trường này: mặc định `pi` để khoá ổn định không đổi.
      language: json['language'] as String? ?? 'pi',
    );
  }

  String toJsonString() => jsonEncode(toJson());

  factory TipitakaSourceAnchor.fromJsonString(String value) =>
      TipitakaSourceAnchor.fromJson(
        jsonDecode(value) as Map<String, dynamic>,
      );
}

/// Text captured alongside an anchor so a worklist item remains useful when
/// the installed database is replaced or a translation is unavailable.
class TipitakaContextSnapshot {
  final String paliText;
  final String translationText;
  final String translationLanguage;
  final String contextBefore;
  final String contextAfter;
  final String translationVersion;
  final int? paragraphNo;
  final DateTime capturedAt;

  /// Ngôn ngữ của đoạn được chọn khi lưu (THƯ-52): chọn một từ Pāḷi và chọn
  /// một từ trong bản dịch của CÙNG đoạn là hai ngữ cảnh khác nhau, không
  /// được gộp làm một.
  final String selectionLanguage;

  const TipitakaContextSnapshot({
    required this.paliText,
    this.translationText = '',
    this.translationLanguage = 'vi',
    this.contextBefore = '',
    this.contextAfter = '',
    this.translationVersion = '',
    this.paragraphNo,
    this.selectionLanguage = 'pi',
    required this.capturedAt,
  });

  Map<String, dynamic> toJson() => {
        'paliText': paliText,
        'translationText': translationText,
        'translationLanguage': translationLanguage,
        'contextBefore': contextBefore,
        'contextAfter': contextAfter,
        'translationVersion': translationVersion,
        'paragraphNo': paragraphNo,
        'selectionLanguage': selectionLanguage,
        'capturedAt': capturedAt.toIso8601String(),
      };

  factory TipitakaContextSnapshot.fromJson(Map<String, dynamic> json) {
    return TipitakaContextSnapshot(
      paliText: json['paliText'] as String? ?? '',
      translationText: json['translationText'] as String? ?? '',
      translationLanguage: json['translationLanguage'] as String? ?? 'vi',
      contextBefore: json['contextBefore'] as String? ?? '',
      contextAfter: json['contextAfter'] as String? ?? '',
      translationVersion: json['translationVersion'] as String? ?? '',
      paragraphNo: (json['paragraphNo'] as num?)?.toInt(),
      selectionLanguage: json['selectionLanguage'] as String? ?? 'pi',
      capturedAt: json['capturedAt'] == null
          ? DateTime.now()
          : DateTime.tryParse(json['capturedAt'] as String) ?? DateTime.now(),
    );
  }
}

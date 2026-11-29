import 'dart:convert';

import 'package:equatable/equatable.dart';

import 'cscd_catalog.dart';

enum TipitakaCatalogSection {
  canonical('Tam Tạng Chính Văn'),
  commentary('Chú Giải'),
  subcommentary('Phụ Chú'),
  extraCanonical('Tạng Ngoại'),
  sriLanka('Tuyển Tập Sách Tích Lan');

  const TipitakaCatalogSection(this.labelKey);
  final String labelKey;

  static TipitakaCatalogSection classify(TipitakaBook book) {
    final fields = <String>[];
    final rawMetadata = book.metadataJson?.trim();
    if (rawMetadata != null && rawMetadata.isNotEmpty) {
      try {
        final metadata = jsonDecode(rawMetadata);
        if (metadata is Map) {
          for (final key in const [
            'catalog_section', 'catalog_group', 'category', 'collection',
            'edition', 'tradition', 'source',
          ]) {
            final value = metadata[key];
            if (value is String) fields.add(value);
          }
        }
      } on FormatException {
        // Legacy metadata is not always JSON; code and title remain usable.
      }
    }
    final index = book.catalogIndex;
    final sourceLocation = book.cscdLocation;
    if (sourceLocation != null) {
      return switch (sourceLocation.section) {
        0 => TipitakaCatalogSection.canonical,
        1 => TipitakaCatalogSection.commentary,
        2 => TipitakaCatalogSection.subcommentary,
        _ => sourceLocation.division == 8
            ? TipitakaCatalogSection.sriLanka
            : TipitakaCatalogSection.extraCanonical,
      };
    }
    fields.addAll([book.code, book.namePali, book.nameEn, book.nameVi,
      index.sourceTable, index.editionCode]);
    final text = fields.join(' ').toLowerCase().replaceAll('_', ' ');
    if (RegExp(r'sri.?lanka|sinhala|mahavamsa|dipavamsa|chronicle')
        .hasMatch(text)) {
      return TipitakaCatalogSection.sriLanka;
    }
    if (RegExp(
      r'extra.?canonical|non.?canonical|paritta|grammar|dictionary|history|'
      r'visuddhimagga|vism\w*|\bvsm\w*|path.?of.?purification|thanh.?tinh.?dao|'
      r'thanh.?tịnh.?đạo|'
      r'ledi.?sayadaw|\bsayadaw\b|\bled\w*\b|buddhist.?council|council.?questions?|'
      r'questions?.{0,30}answers?.{0,30}council|sa[ṅn]g[iī]ti|sangiti|'
      r'kết.?tập.?kinh.?điển|vấn.?đáp|ket.?tap.?kinh.?dien',
    ).hasMatch(text)) {
      return TipitakaCatalogSection.extraCanonical;
    }
    if (index.editionCode == 'TIK' ||
        RegExp(r'(sub.?commentary|ṭīkā|tīkā|tika)').hasMatch(text)) {
      return TipitakaCatalogSection.subcommentary;
    }
    if (index.editionCode == 'ATT' ||
        RegExp(r'(commentary|aṭṭhakathā|atthakatha)').hasMatch(text)) {
      return TipitakaCatalogSection.commentary;
    }
    return TipitakaCatalogSection.canonical;
  }
}

/// Identity for learner-created book associations. Include source and code as
/// well as the database id so an unrelated replacement using the same id is
/// not silently attributed the old book's ratings.
String tipitakaVocabularyBookKey(TipitakaBook book) => jsonEncode([
      book.id,
      book.code,
      book.catalogIndex.sourceTable,
    ]);

class TipitakaBook extends Equatable {
  final int id;
  final int collectionId;
  final String code; // e.g. DN, MN
  final String namePali;
  final String nameEn;
  final String nameVi;
  final int orderIndex;
  final String? metadataJson;

  /// Titles inferred from structural content rows. They are query aliases, so
  /// older normalized databases gain useful titles without a destructive
  /// migration.
  final String contentTitlePali;
  final String contentTitleEn;
  final String contentTitleVi;
  final String contentTitleLocale;

  const TipitakaBook({
    required this.id,
    required this.collectionId,
    required this.code,
    required this.namePali,
    required this.nameEn,
    required this.nameVi,
    required this.orderIndex,
    this.metadataJson,
    this.contentTitlePali = '',
    this.contentTitleEn = '',
    this.contentTitleVi = '',
    this.contentTitleLocale = '',
  });

  factory TipitakaBook.fromMap(Map<String, dynamic> m) => TipitakaBook(
        id: m['id'] as int,
        collectionId: m['collection_id'] ?? m['collectionId'] ?? 0,
        code: m['code'] ?? '',
        namePali: m['name_pali'] ?? m['namePali'] ?? '',
        nameEn: m['name_en'] ?? m['nameEn'] ?? '',
        nameVi: m['name_vi'] ?? m['nameVi'] ?? '',
        orderIndex: m['order_index'] ?? m['orderIndex'] ?? 0,
        metadataJson: m['metadata_json'] ?? m['metadataJson'],
        contentTitlePali: m['_content_title_pali'] ?? '',
        contentTitleEn: m['_content_title_en'] ?? '',
        contentTitleVi: m['_content_title_vi'] ?? '',
        contentTitleLocale: m['_content_title_locale'] ?? '',
      );

  /// Recognise only exact, documented CSCD source table identifiers.
  CscdCatalogLocation? get cscdLocation {
    String normalize(String value) => value.trim().toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cscdCatalog[normalize(catalogIndex.sourceTable)] ??
        cscdCatalog[normalize(code)];
  }

  TipitakaBookIndex get catalogIndex => TipitakaBookIndex.fromBook(this);
  TipitakaCatalogSection get catalogSection =>
      TipitakaCatalogSection.classify(this);

  /// The bundled sample is retained as a fallback, but must not stay visible
  /// beside a real imported catalogue.
  bool get isDemo {
    final text = [code, namePali, nameEn, nameVi, metadataJson ?? '']
        .join(' ')
        .toLowerCase();
    return code.trim().toUpperCase() == 'DEMO' ||
        RegExp(r'\bdemo\b|bản\s+demo|sample\s+import').hasMatch(text);
  }

  /// Main catalogue titles must describe content, never expose a Pa-Auk table
  /// identifier such as `ABH01A_ATT`. Technical codes remain available through
  /// [catalogIndex] for the details/debug sheet and source anchors.
  String displayTitle(String languageCode) {
    final language = languageCode.trim().toLowerCase().replaceAll('_', '-');
    final candidates = switch (language) {
      'vi' => [
          contentTitleLocale,
          contentTitleVi,
          contentTitlePali,
          contentTitleEn,
          nameVi,
          namePali,
          nameEn,
        ],
      'pi' => [
          contentTitleLocale,
          contentTitlePali,
          contentTitleEn,
          contentTitleVi,
          namePali,
          nameEn,
          nameVi,
        ],
      'en' => [
          contentTitleLocale,
          contentTitleEn,
          contentTitlePali,
          contentTitleVi,
          nameEn,
          namePali,
          nameVi,
        ],
      _ => [
          contentTitleLocale,
          contentTitlePali,
          contentTitleEn,
          contentTitleVi,
          namePali,
          nameEn,
          nameVi,
        ],
    };
    for (final value in candidates) {
      final title = _cleanTipitakaTitle(value);
      if (title.isNotEmpty && !_looksTechnical(title)) return title;
    }
    return language == 'vi'
        ? 'Tuyển tập chính văn ${orderIndex + 1}'
        : language == 'pi'
            ? 'Pāḷi saṅgaha ${orderIndex + 1}'
            : 'Canonical collection ${orderIndex + 1}';
  }

  bool isTechnicalTitle(String value) => _looksTechnical(value);

  bool _looksTechnical(String value) {
    final compact = value
        .toUpperCase()
        .replaceAll(RegExp(r'[\s-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final normalizedCode = code
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[\s-]+'), '_');
    if (compact == normalizedCode || compact == catalogIndex.sourceTable.toUpperCase()) {
      return true;
    }
    return RegExp(r'^[A-Z]{1,8}\d{1,4}[A-Z]?(?:_[A-Z0-9]+)*$')
            .hasMatch(compact) ||
        RegExp(r'^(PĀḶI|PĀLI|SOURCE|DEMO)(?:\s|$)', caseSensitive: false)
            .hasMatch(value.trim());
  }

  @override
  List<Object?> get props => [
        id,
        collectionId,
        code,
        namePali,
        nameEn,
        nameVi,
        orderIndex,
        contentTitlePali,
        contentTitleEn,
        contentTitleVi,
        contentTitleLocale,
      ];
}

/// Stable catalogue labels for Pa-Auk identifiers such as
/// `abh01a_att`, `ABH01A_ATT`, and `vin01m_mul`.
class TipitakaBookIndex {
  final String canonicalCode;
  final String editionCode;
  final String normalizedCode;
  final String sourceTable;

  const TipitakaBookIndex({
    required this.canonicalCode,
    required this.editionCode,
    required this.normalizedCode,
    required this.sourceTable,
  });

  factory TipitakaBookIndex.fromBook(TipitakaBook book) {
    final normalized = book.code
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[\s-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceFirst(RegExp(r'^_'), '')
        .replaceFirst(RegExp(r'_$'), '');
    String? metadataSource;
    final metadata = book.metadataJson?.trim();
    if (metadata != null && metadata.isNotEmpty) {
      try {
        final decoded = jsonDecode(metadata);
        if (decoded is Map) {
          final value = decoded['source_table'];
          if (value is String && value.trim().isNotEmpty) {
            metadataSource = value.trim();
          }
        }
      } on FormatException {
        // Legacy rows can contain non-JSON metadata; use the code fallback.
      }
    }
    final source = metadataSource ??
        (book.namePali.trim().isEmpty
            ? normalized.toLowerCase()
            : book.namePali.trim());
    final match = RegExp(r'^([A-Z]{2,6}\d{1,3}[MAT])(?:_?([A-Z]+))?$')
        .firstMatch(normalized);
    if (match != null) {
      return TipitakaBookIndex(
        canonicalCode: match.group(1)!,
        editionCode: match.group(2) ?? '',
        normalizedCode: normalized,
        sourceTable: source,
      );
    }
    final parts = normalized.split(RegExp(r'[_\s-]+'));
    return TipitakaBookIndex(
      canonicalCode: parts.first,
      editionCode: parts.length > 1 ? parts.sublist(1).join('_') : '',
      normalizedCode: normalized,
      sourceTable: source,
    );
  }

  String get editionLabel {
    switch (editionCode) {
      case 'MUL':
        return 'Mūla';
      case 'ATT':
        return 'Aṭṭhakathā';
      case 'TIK':
        return 'Ṭīkā';
      default:
        return editionCode;
    }
  }

  /// Edition-independent family (`VIN01M`/`VIN01A`/`VIN01T` → `VIN01`).
  String get parallelFamilyCode {
    final match = RegExp(r'^([A-Z]{2,6}\d{1,3})[MAT]$').firstMatch(canonicalCode);
    return match?.group(1) ?? canonicalCode;
  }

  String get compactLabel => editionCode.isEmpty
      ? canonicalCode
      : '$canonicalCode · $editionCode';
}

/// Database titles can come from raw CSCD HTML/XML (`<p rend="book">…`).
/// Keep rendering safe and readable even when an older importer did not
/// normalize the title column.
String _cleanTipitakaTitle(String value) => value
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&quot;', '"')
    .replaceAll(RegExp(r'<\s*br\s*/?\s*>', caseSensitive: false), ' ')
    .replaceAll(RegExp(r'<[^>]*>'), ' ')
    .replaceAll('&#39;', "'")
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

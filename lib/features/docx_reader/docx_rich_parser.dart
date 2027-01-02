// lib/features/docx_reader/docx_rich_parser.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — Phân tích OOXML (.docx) thành khối dựng
// bằng widget Flutter. Không thêm dependency: ZIP đọc bằng `ZipCappedReader`
// của chính repo (`core/files/zip_safety_guard.dart`), phần XML quét bằng bộ
// quét thẻ tự viết — cùng triết lý với `TextSourceLoader.docxXmlToPlainText`
// và ADR-0103 (đọc EPUB tự phân tích, không WebView).
//
// Trần an toàn (kiểu `EpubLimits` của THƯ-37): tệp, số mục, kích thước phần
// chính, kích thước ảnh — vượt trần ⇒ DocxException(tooLarge), không cố đọc.
//
// HUB rà 26/12 (đúng): KHÔNG đọc nội dung qua `ArchiveFile.content` nữa. Mọi
// phần XML/ảnh đi qua `ZipCappedReader` — trần áp **trong** lúc inflate, không
// tin kích thước khai báo, fail-closed khi không kiểm được (mã hoá, khai báo
// lệch độ dài thật, phương thức nén lạ).

import 'dart:convert';

import 'package:in4up/core/files/image_safety.dart';
import 'package:in4up/core/files/zip_safety_guard.dart';
import 'package:in4up/services/text_source_loader.dart';

import 'docx_models.dart';

/// Phân tích `.docx` → [DocxDocument] (PoC có thể đo — xem test
/// `test/docx_reader/docx_rich_parser_test.dart`).
class DocxRichParser {
  DocxRichParser._();

  // ── Trần an toàn ────────────────────────────────────────────
  static const int maxFileBytes = 80 * 1024 * 1024;
  static const int maxEntries = 20000;
  static const int maxDocumentXmlBytes = 64 * 1024 * 1024;
  static const int maxImageBytes = 32 * 1024 * 1024;

  /// Trần SỐ ẢNH nhúng — chặn tài liệu "nhiều ảnh nhỏ" làm phình bộ nhớ.
  static const int maxImages = 2000;

  /// Trần PIXEL (HUB rà 27/12): 32 MiB là kích thước TỆP, không phải RAM sau
  /// giải mã. Ảnh khai 60000×60000 chỉ vài chục KB vẫn làm OOM lúc decode ⇒
  /// phải đọc kích thước pixel từ header trước khi giao cho Flutter.
  /// Mỗi ảnh ≤ 16 triệu pixel (≈ 64 MB nếu decode full); cả tài liệu ≤ 64
  /// triệu pixel.
  static const ImageSafetyLimits imageLimits = ImageSafetyLimits(
    maxBytesPerImage: maxImageBytes,
    maxPixelsPerImage: 16 * 1000 * 1000,
    maxDocumentPixels: 64 * 1000 * 1000,
  );

  /// Trần TỔNG kích thước giải nén của cả gói (mọi phần cộng lại). Kiểm từ
  /// Central Directory, TRƯỚC khi giải nén — xem `ZipSafetyGuard`.
  static const int maxTotalUncompressedBytes = 128 * 1024 * 1024;

  /// Trần an toàn dùng cho mọi lần soi gói của tính năng Word.
  static const ZipSafetyLimits zipLimits = ZipSafetyLimits(
    maxFileBytes: maxFileBytes,
    maxEntries: maxEntries,
    maxPartUncompressedBytes: maxDocumentXmlBytes,
    maxTotalUncompressedBytes: maxTotalUncompressedBytes,
  );

  static const String _mainPart = 'word/document.xml';

  /// Đọc tệp .docx thành [DocxDocument]. Ném [DocxException] có kiểm soát.
  static DocxDocument parse(List<int> bytes) {
    if (bytes.isEmpty) throw const DocxException(DocxIssue.empty);
    if (bytes.length > maxFileBytes) {
      throw const DocxException(DocxIssue.tooLarge);
    }
    if (TextSourceLoader.looksLikeOleDoc(bytes)) {
      if (TextSourceLoader.looksLikeEncryptedOffice(bytes)) {
        throw const DocxException(DocxIssue.encrypted);
      }
      throw const DocxException(DocxIssue.legacyDoc);
    }
    if (!TextSourceLoader.looksLikeZip(bytes)) {
      throw const DocxException(DocxIssue.notDocx);
    }

    // ── Chặn TRƯỚC khi giải nén (HUB 25/12) ──────────────────────
    // Đọc Central Directory: số mục, kích thước nén/khai báo từng mục, tổng.
    // Bom nén bị từ chối ở đây — không cấp phát byte nào theo kích thước khai
    // báo. (Trần sau giải nén vẫn giữ, nhưng KHÔNG phải lớp bảo vệ duy nhất.)
    final zipReport = ZipSafetyGuard.inspect(bytes, limits: zipLimits);
    if (!zipReport.canInflate) {
      if (zipReport.verdict == ZipSafetyVerdict.malformed) {
        throw const DocxException(DocxIssue.corrupt);
      }
      throw const DocxException(DocxIssue.tooLarge);
    }

    // Bộ đọc CÓ TRẦN: trần áp trong inflate + đối chiếu khai báo.
    final reader = ZipCappedReader.open(bytes, limits: zipLimits);
    if (reader == null) throw const DocxException(DocxIssue.corrupt);
    if (reader.entryCount > maxEntries) {
      throw const DocxException(DocxIssue.tooLarge);
    }

    // Phần bị bỏ vì quá trần được GHI LẠI (HUB 27/12: không im lặng bỏ qua).
    final warnings = <String>[];

    final mainXml = _readMainPart(reader, warnings);
    if (mainXml == null) throw const DocxException(DocxIssue.corrupt);

    final headingStyles = _parseHeadingStyles(
      _readOptional(reader, 'word/styles.xml', warnings),
    );
    final orderedNumIds = _parseOrderedNumbering(
      _readOptional(reader, 'word/numbering.xml', warnings),
    );
    final rels = _parseRelationships(
      _readOptional(reader, 'word/_rels/document.xml.rels', warnings),
    );

    final scanner = _BodyScanner(
      reader: reader,
      headingStyles: headingStyles,
      orderedNumIds: orderedNumIds,
      rels: rels,
    );
    final result = scanner.scan(mainXml);

    // Header/footer của phần đầu (sectPr) — đọc phần phụ nếu có.
    final headerXml =
        _resolvePartXml(reader, rels, scanner.headerRelIds, warnings);
    final footerXml =
        _resolvePartXml(reader, rels, scanner.footerRelIds, warnings);
    final headers = headerXml == null
        ? const <DocxParagraph>[]
        : _scanStandaloneParagraphs(
            headerXml,
            headingStyles: headingStyles,
            orderedNumIds: orderedNumIds,
          );
    final footers = footerXml == null
        ? const <DocxParagraph>[]
        : _scanStandaloneParagraphs(
            footerXml,
            headingStyles: headingStyles,
            orderedNumIds: orderedNumIds,
          );

    // KHÔNG gọi lại `TextSourceLoader.docxToPlainText(bytes)`: hàm đó mở ZIP
    // lần thứ hai (giải nén lại toàn bộ) — đúng đường HUB bắt được. Tái dùng
    // XML đã đọc: `docxXmlToPlainText` là hàm chuỗi thuần, không chạm ZIP.
    final plain = TextSourceLoader.docxXmlToPlainText(mainXml);

    return DocxDocument(
      blocks: result.blocks,
      headerParagraphs: headers,
      footerParagraphs: footers,
      plainText: plain,
      imageCount: result.imageCount,
      warnings: <String>[...warnings, ...scanner.warnings],
    );
  }

  // ── ZIP helpers ─────────────────────────────────────────────

  /// Đọc một phần XML qua bộ đọc CÓ TRẦN.
  ///
  /// * `tooLarge` ⇒ ném `DocxException(tooLarge)` (fail-closed, không cố đọc).
  /// * `corrupt`/`missing`/`unsupported` ⇒ `null` (coi như không có phần đó).
  ///
  /// Đây là chốt thật cho ca "khai nhỏ, dữ liệu lớn": trần được áp TRONG lúc
  /// inflate, nên dữ liệu không bao giờ được cấp phát quá trần của mục.
  static String? _readPart(
    ZipCappedReader reader,
    String name, {
    bool strictSize = true,
    List<String>? warnings,
  }) {
    final result = reader.read(name, maxBytes: maxDocumentXmlBytes);
    if (result.isOk) {
      return utf8.decode(result.bytes, allowMalformed: true);
    }
    // Thiếu mục là bình thường (phần tuỳ chọn) — không phải cảnh báo.
    if (result.status != ZipReadStatus.missing) {
      warnings?.add('phần $name bị bỏ (${result.status.name}): ${result.detail}');
    }
    if (result.status == ZipReadStatus.tooLarge && strictSize) {
      throw const DocxException(DocxIssue.tooLarge);
    }
    return null;
  }

  static String? _readOptional(
    ZipCappedReader reader,
    String name,
    List<String>? warnings,
  ) =>
      _readPart(reader, name, strictSize: false, warnings: warnings);

  /// Tìm phần chính: `word/document.xml`, hoặc qua `[Content_Types].xml`
  /// (Strict OOXML / Google Docs hay đặt tên khác), hoặc qua `_rels/.rels`.
  static String? _readMainPart(ZipCappedReader reader, List<String>? warnings) {
    final standard = _readPart(reader, _mainPart);
    if (standard != null) return standard;

    final contentTypes = _readPart(reader, '[Content_Types].xml', warnings: warnings);
    if (contentTypes != null) {
      final overrideRe = RegExp(
        r'<Override\b[^>]*\bPartName\s*=\s*["\x27]([^"\x27]+)["\x27][^>]*'
        r'\bContentType\s*=\s*["\x27][^"\x27]*wordprocessingml\.document\.main\+xml["\x27]',
        caseSensitive: false,
      );
      final match = overrideRe.firstMatch(contentTypes);
      final part = match?.group(1);
      if (part != null && part.isNotEmpty) {
        final xml = _readPart(reader, _normalize(part), warnings: warnings);
        if (xml != null) return xml;
      }
    }

    final rels = _readPart(reader, '_rels/.rels', warnings: warnings);
    if (rels != null) {
      final relRe = RegExp(
        r'<Relationship\b[^>]*\bType\s*=\s*["\x27][^"\x27]*/officeDocument["\x27][^>]*'
        r'\bTarget\s*=\s*["\x27]([^"\x27]+)["\x27]',
        caseSensitive: false,
      );
      final match = relRe.firstMatch(rels);
      final target = match?.group(1);
      if (target != null && target.isNotEmpty) {
        return _readPart(reader, _normalize(target), warnings: warnings);
      }
    }
    return null;
  }

  static String _normalize(String raw) {
    var s = raw.trim().replaceAll(r'\', '/');
    while (s.startsWith('/')) {
      s = s.substring(1);
    }
    while (s.startsWith('./')) {
      s = s.substring(2);
    }
    return s;
  }

  /// Đọc phần header/footer đầu tiên trỏ tới bởi `r:id` đã thu.
  static String? _resolvePartXml(
    ZipCappedReader reader,
    Map<String, String> rels,
    List<String> relIds,
    List<String>? warnings,
  ) {
    for (final id in relIds) {
      final target = rels[id];
      if (target == null) continue;
      // Relationship Target của document.xml RELATIVE tới thư mục `word/`.
      final path = target.startsWith('/') || target.contains('://')
          ? _normalize(target)
          : _normalize('word/$target');
      final xml =
          _readPart(reader, path, strictSize: false, warnings: warnings);
      if (xml != null) return xml;
    }
    return null;
  }

  // ── Styles / numbering / rels ───────────────────────────────

  /// styleId → cấp tiêu đề 1..6 (theo `w:name val="heading N"` hoặc
  /// styleId dạng `HeadingN`).
  static Map<String, int> _parseHeadingStyles(String? xml) {
    final map = <String, int>{};
    if (xml == null || xml.isEmpty) return map;
    final styleRe = RegExp(
      r'<(?:[A-Za-z0-9_-]+:)?style\b([^>]*)>([\s\S]*?)</(?:[A-Za-z0-9_-]+:)?style\s*>',
      caseSensitive: false,
    );
    final idRe = RegExp(
      r'\b(?:[A-Za-z0-9_-]+:)?styleId\s*=\s*["\x27]([^"\x27]+)["\x27]',
      caseSensitive: false,
    );
    final nameRe = RegExp(
      r'<(?:[A-Za-z0-9_-]+:)?name\b[^>]*\bval\s*=\s*["\x27]\s*heading\s*(\d)\s*["\x27]',
      caseSensitive: false,
    );
    final idFromNameRe = RegExp(r'^heading\s*(\d)$', caseSensitive: false);
    for (final m in styleRe.allMatches(xml)) {
      final id = idRe.firstMatch(m.group(1) ?? '')?.group(1);
      if (id == null) continue;
      final body = m.group(2) ?? '';
      final byName = nameRe.firstMatch(body)?.group(1);
      final byId = idFromNameRe.firstMatch(id)?.group(1);
      final level = byName ?? byId;
      if (level != null) {
        map[id.toLowerCase()] = int.parse(level).clamp(1, 6).toInt();
      }
    }
    return map;
  }

  /// Tập `numId` có lvl0 là số (list đánh số) thay vì bullet.
  static Set<int> _parseOrderedNumbering(String? xml) {
    final ordered = <int>{};
    if (xml == null || xml.isEmpty) return ordered;
    // numId → abstractNumId
    final numToAbstract = <int, int>{};
    final numRe = RegExp(
      r'<(?:[A-Za-z0-9_-]+:)?num\b([^>]*?)/?>(?:[\s\S]*?</(?:[A-Za-z0-9_-]+:)?num\s*>)?',
      caseSensitive: false,
    );
    final absRe = RegExp(
      r'<(?:[A-Za-z0-9_-]+:)?abstractNumId\b[^>]*\bval\s*=\s*["\x27](\d+)["\x27]',
      caseSensitive: false,
    );
    final numIdRe = RegExp(
      r'\bnumId\s*=\s*["\x27](\d+)["\x27]',
      caseSensitive: false,
    );
    for (final m in numRe.allMatches(xml)) {
      final attrs = m.group(1) ?? '';
      final numId = numIdRe.firstMatch(attrs)?.group(1);
      final abs = absRe.firstMatch(m.group(0) ?? '')?.group(1);
      if (numId != null && abs != null) {
        numToAbstract[int.parse(numId)] = int.parse(abs);
      }
    }
    // abstractNumId → numFmt của lvl 0
    final absFmt = <int, String>{};
    final abstractRe = RegExp(
      r'<(?:[A-Za-z0-9_-]+:)?abstractNum\b[^>]*\babstractNumId\s*=\s*["\x27](\d+)["\x27][^>]*>([\s\S]*?)</(?:[A-Za-z0-9_-]+:)?abstractNum\s*>',
      caseSensitive: false,
    );
    final lvl0FmtRe = RegExp(
      r'<(?:[A-Za-z0-9_-]+:)?lvl\b[^>]*\bilvl\s*=\s*["\x27]0["\x27][^>]*>([\s\S]*?)</(?:[A-Za-z0-9_-]+:)?lvl\s*>',
      caseSensitive: false,
    );
    final fmtRe = RegExp(
      r'<(?:[A-Za-z0-9_-]+:)?numFmt\b[^>]*\bval\s*=\s*["\x27]([^"\x27]+)["\x27]',
      caseSensitive: false,
    );
    for (final m in abstractRe.allMatches(xml)) {
      final absId = int.parse(m.group(1)!);
      final lvl0 = lvl0FmtRe.firstMatch(m.group(2) ?? '');
      final fmt = fmtRe.firstMatch(lvl0?.group(1) ?? '')?.group(1);
      if (fmt != null) absFmt[absId] = fmt.toLowerCase();
    }
    const bulletFree = {'bullet', 'none'};
    numToAbstract.forEach((numId, absId) {
      final fmt = absFmt[absId];
      if (fmt != null && !bulletFree.contains(fmt)) ordered.add(numId);
    });
    return ordered;
  }

  /// RId → Target (`word/_rels/document.xml.rels`).
  static Map<String, String> _parseRelationships(String? xml) {
    final map = <String, String>{};
    if (xml == null || xml.isEmpty) return map;
    final relRe = RegExp(r'<Relationship\b[^>]*>', caseSensitive: false);
    final idRe = RegExp(
      r'\bId\s*=\s*["\x27]([^"\x27]+)["\x27]',
      caseSensitive: false,
    );
    final targetRe = RegExp(
      r'\bTarget\s*=\s*["\x27]([^"\x27]+)["\x27]',
      caseSensitive: false,
    );
    for (final m in relRe.allMatches(xml)) {
      final tag = m.group(0)!;
      final id = idRe.firstMatch(tag)?.group(1);
      final target = targetRe.firstMatch(tag)?.group(1);
      if (id != null && target != null && target.isNotEmpty) {
        map[id] = target;
      }
    }
    return map;
  }

  // ── Quét standalone (header/footer) ─────────────────────────

  static List<DocxParagraph> _scanStandaloneParagraphs(
    String xml, {
    required Map<String, int> headingStyles,
    required Set<int> orderedNumIds,
  }) {
    final scanner = _BodyScanner(
      reader: null,
      headingStyles: headingStyles,
      orderedNumIds: orderedNumIds,
      rels: const {},
    );
    scanner.scan(xml);
    return scanner.blocks.whereType<DocxParagraph>().toList();
  }
}

// ══════════════════════════════════════════════════════════════
// _BodyScanner — quét thẻ (token) một lượt, không cần XML parser đầy đủ.
// ══════════════════════════════════════════════════════════════

class _ScanResult {
  _ScanResult(this.blocks, this.imageCount);
  final List<DocxBlock> blocks;
  final int imageCount;
}

class _ParaBuilder {
  final runs = <DocxRun>[];
  String styleId = '';
  String? jc;
  int? ilvl;
  int? numId;
}

class _RunBuilder {
  bool bold = false;
  bool italic = false;
  bool underline = false;
  bool strike = false;
  String? color;
  String? highlight;
  int? sz;
  bool sup = false;
  bool sub = false;
  final buf = StringBuffer();

  bool get hasContent => buf.isNotEmpty;
}

class _CellBuilder {
  final blocks = <DocxBlock>[];
  int gridSpan = 1;
}

class _RowBuilder {
  final cells = <_CellBuilder>[];
}

class _TableBuilder {
  final rows = <_RowBuilder>[];
  List<int> grid = const <int>[];
}

class _BodyScanner {
  _BodyScanner({
    required this.reader,
    required this.headingStyles,
    required this.orderedNumIds,
    required this.rels,
  });

  final ZipCappedReader? reader;
  final Map<String, int> headingStyles;
  final Set<int> orderedNumIds;
  final Map<String, String> rels;

  final List<DocxBlock> _body = <DocxBlock>[];
  final List<String> headerRelIds = <String>[];
  final List<String> footerRelIds = <String>[];
  int imageCount = 0;

  /// Ngân sách pixel của CẢ tài liệu + cảnh báo nội dung bị bỏ (HUB 27/12).
  final ImagePixelBudget imageBudget =
      ImagePixelBudget(limits: DocxRichParser.imageLimits);
  final List<String> warnings = <String>[];

  // Trạng thái quét
  bool _inP = false;
  bool _inPPr = false;
  bool _inRPr = false;
  bool _inTcPr = false;
  bool _inDrawing = false;
  bool _pHadFlush = false;
  String _source = '';
  String? _drawingRelId;
  int? _drawingCx;
  int? _drawingCy;

  final _ParaBuilder _para = _ParaBuilder();
  _RunBuilder? _run;
  final List<_TableBuilder> _tableStack = <_TableBuilder>[];
  final List<_CellBuilder> _cellStack = <_CellBuilder>[];

  static final RegExp _tagRe = RegExp(
    r'<(/?)([A-Za-z_][\w.]*:)?([A-Za-z_][\w.]*)([^>]*?)(/?)>',
  );

  List<DocxBlock> get blocks => _body;

  List<DocxBlock> get _target {
    if (_cellStack.isNotEmpty) return _cellStack.last.blocks;
    return _body;
  }

  _ScanResult scan(String rawXml) {
    // Bỏ nhánh dự phòng (nhân đôi textbox) và chữ đã xoá track-changes.
    var xml = rawXml.replaceAll(
      RegExp(
        r'<(?:[A-Za-z0-9_-]+:)?Fallback\b[^>]*>[\s\S]*?</(?:[A-Za-z0-9_-]+:)?Fallback\s*>',
        caseSensitive: false,
      ),
      '',
    );
    xml = xml.replaceAll(
      RegExp(
        r'<(?:[A-Za-z0-9_-]+:)?del\b[^>]*>[\s\S]*?</(?:[A-Za-z0-9_-]+:)?del\s*>',
        caseSensitive: false,
      ),
      '',
    );

    _source = xml;
    for (final m in _tagRe.allMatches(xml)) {
      final closing = m.group(1) == '/';
      final local = m.group(3) ?? '';
      final attrs = m.group(4) ?? '';
      final selfClose = m.group(5) == '/';

      if (_inDrawing && local != 'drawing' && local != 'pict') {
        _trackDrawingTag(attrs);
      }

      switch (local) {
        case 'p':
          if (closing) {
            _flushParagraph();
            _inP = false;
          } else {
            _openParagraph();
            if (selfClose) {
              _flushParagraph();
              _inP = false;
            }
          }
        case 'pPr':
          if (!closing && !selfClose) _inPPr = true;
          if (closing) _inPPr = false;
        case 'pStyle':
          if (_inPPr && !closing) {
            final v = _attr(attrs, 'w:val') ?? _attr(attrs, 'val');
            if (v != null) _para.styleId = v;
          }
        case 'jc':
          if (_inPPr && !closing) {
            final v = _attr(attrs, 'w:val') ?? _attr(attrs, 'val');
            if (v != null) _para.jc = v.toLowerCase();
          }
        case 'ilvl':
          if (_inPPr && !closing) {
            final v = _attr(attrs, 'w:val') ?? _attr(attrs, 'val');
            if (v != null) _para.ilvl = int.tryParse(v);
          }
        case 'numId':
          if (_inPPr && !closing) {
            final v = _attr(attrs, 'w:val') ?? _attr(attrs, 'val');
            if (v != null) _para.numId = int.tryParse(v);
          }
        case 'r':
          if (closing) {
            _flushRun();
          } else if (!selfClose) {
            _run = _RunBuilder();
          }
        case 'rPr':
          if (!closing && !selfClose) _inRPr = true;
          if (closing) _inRPr = false;
        case 'b':
          if (_inRPr && !closing) _run?.bold = _onOff(attrs);
        case 'i':
          if (_inRPr && !closing) _run?.italic = _onOff(attrs);
        case 'strike':
          if (_inRPr && !closing) _run?.strike = _onOff(attrs);
        case 'u':
          if (_inRPr && !closing) {
            final v = _attr(attrs, 'w:val') ?? _attr(attrs, 'val');
            _run?.underline = v == null || (v != 'none' && v != '0');
          }
        case 'color':
          if (_inRPr && !closing) {
            final v = _attr(attrs, 'w:val') ?? _attr(attrs, 'val');
            if (v != null && RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(v)) {
              _run?.color = v.toUpperCase();
            }
          }
        case 'highlight':
          if (_inRPr && !closing) {
            final v = _attr(attrs, 'w:val') ?? _attr(attrs, 'val');
            final hex = v == null ? null : _highlightHex(v);
            if (hex != null) _run?.highlight = hex;
          }
        case 'sz':
          if (_inRPr && !closing) {
            final v = _attr(attrs, 'w:val') ?? _attr(attrs, 'val');
            if (v != null) _run?.sz = int.tryParse(v);
          }
        case 'vertAlign':
          if (_inRPr && !closing) {
            final v = _attr(attrs, 'w:val') ?? _attr(attrs, 'val');
            if (v == 'superscript') _run?.sup = true;
            if (v == 'subscript') _run?.sub = true;
          }
        case 't':
          // Chỉ lấy nội dung <w:t> (đúng cách TextSourceLoader làm) —
          // khoảng trắng giữa thẻ trong XML pretty-print không lọt vào chữ.
          if (!closing && !selfClose) {
            _run?.buf.write(_decodeXmlEntities(_textOf(m)));
          }
        case 'br':
        case 'cr':
          if (!closing) _run?.buf.write('\n');
        case 'tab':
          if (!closing) _run?.buf.write('\t');
        case 'noBreakHyphen':
          if (!closing) _run?.buf.write('-');
        case 'tbl':
          if (closing) {
            _closeTable();
          } else if (!selfClose) {
            _tableStack.add(_TableBuilder());
          }
        case 'gridCol':
          // `<w:gridCol w:w="2000"/>` trong `<w:tblGrid>` — đọc trực tiếp,
          // đúng thứ tự với bảng đang dựng.
          if (!closing && _tableStack.isNotEmpty) {
            final w = _attr(attrs, 'w:w') ?? _attr(attrs, 'w');
            final twips = w == null ? null : int.tryParse(w);
            if (twips != null && twips > 0) {
              final grid = _tableStack.last.grid;
              _tableStack.last.grid = [...grid, twips];
            }
          }
        case 'tr':
          if (!closing && !selfClose && _tableStack.isNotEmpty) {
            _tableStack.last.rows.add(_RowBuilder());
          }
        case 'tc':
          if (closing) {
            _closeCell();
          } else if (!selfClose) {
            _openCell();
          }
        case 'gridSpan':
          if (_inTcPr && !closing) {
            final v = _attr(attrs, 'w:val') ?? _attr(attrs, 'val');
            final span = v == null ? null : int.tryParse(v);
            if (span != null && span > 1 && _cellStack.isNotEmpty) {
              _cellStack.last.gridSpan = span;
            }
          }
        case 'tcPr':
          if (!closing && !selfClose) _inTcPr = true;
          if (closing) _inTcPr = false;
        case 'drawing':
        case 'pict':
          if (selfClose) {
            _inDrawing = true;
            _drawingRelId = null;
            _drawingCx = null;
            _drawingCy = null;
            _closeDrawing();
          } else if (!closing) {
            _inDrawing = true;
            _drawingRelId = null;
            _drawingCx = null;
            _drawingCy = null;
          } else {
            _closeDrawing();
          }
        case 'headerReference':
          if (!closing) {
            final id = _attr(attrs, 'r:id') ?? _attr(attrs, 'id');
            if (id != null && headerRelIds.isEmpty) headerRelIds.add(id);
          }
        case 'footerReference':
          if (!closing) {
            final id = _attr(attrs, 'r:id') ?? _attr(attrs, 'id');
            if (id != null && footerRelIds.isEmpty) footerRelIds.add(id);
          }
        default:
          break;
      }

    }

    return _ScanResult(_body, imageCount);
  }

  // ── drawing ─────────────────────────────────────────────────

  /// Trong subtree drawing/pict: bắt `r:embed`/`r:id` và kích thước khai báo.
  /// Thẻ `drawing`/`pict` con xử lý ở switch chính.
  void _trackDrawingTag(String attrs) {
    final embed = _attr(attrs, 'r:embed') ?? _attr(attrs, 'r:id');
    if (embed != null && _drawingRelId == null) _drawingRelId = embed;
    final cx = _attr(attrs, 'cx');
    final cy = _attr(attrs, 'cy');
    if (cx != null) _drawingCx = int.tryParse(cx) ?? _drawingCx;
    if (cy != null) _drawingCy = int.tryParse(cy) ?? _drawingCy;
  }

  void _closeDrawing() {
    if (!_inDrawing) return;
    final relId = _drawingRelId;
    _inDrawing = false;
    if (relId == null) return;
    final target = rels[relId];
    if (target == null) return;
    final path = target.startsWith('/') ? target.substring(1) : 'word/$target';
    final r = reader;
    if (r == null) return;
    if (imageCount >= DocxRichParser.maxImages) {
      warnings.add('bỏ ảnh: đã đủ trần ${DocxRichParser.maxImages} ảnh');
      return;
    }
    // Ảnh đọc qua bộ đọc CÓ TRẦN (trần 32 MiB áp TRONG lúc inflate): ảnh khai
    // nhỏ mà dữ liệu lớn bị cắt ở trần và bị bỏ, không cấp phát 32 MiB+.
    final result = r.read(path, maxBytes: DocxRichParser.maxImageBytes);
    if (!result.isOk || result.bytes.isEmpty) {
      warnings.add('bỏ ảnh $path (${result.status.name}): ${result.detail}');
      return;
    }
    // Trần PIXEL trước khi để Flutter decode (HUB 27/12): tệp nhỏ ≠ RAM nhỏ.
    final safety = imageBudget.accept(result.bytes);
    if (!safety.isOk) {
      warnings.add('bỏ ảnh $path: ${safety.verdict.name} — ${safety.detail}');
      return;
    }
    try {
      // Text còn sót trong đoạn → flush trước để thứ tự gần Word.
      if (_para.runs.isNotEmpty) _flushParagraph();
      _target.add(
        DocxImage(
          bytes: result.bytes,
          fileName: path.split('/').last,
          widthEmu: _drawingCx,
          heightEmu: _drawingCy,
          pixelWidth: safety.size?.width,
          pixelHeight: safety.size?.height,
        ),
      );
      _pHadFlush = true;
      imageCount++;
    } on Object {
      // Ảnh hỏng → bỏ qua, không hỏng cả tài liệu.
    }
  }

  // ── paragraph / run / table ─────────────────────────────────

  void _openParagraph() {
    _inP = true;
    _pHadFlush = false;
    _para.runs.clear();
    _para.styleId = '';
    _para.jc = null;
    _para.ilvl = null;
    _para.numId = null;
  }

  void _flushParagraph() {
    if (!_inP) return;
    // Đã flush vì ảnh mà không còn run sót → không thêm đoạn rỗng thừa.
    if (_para.runs.isEmpty && _pHadFlush) return;
    {
      var heading = headingStyles[_para.styleId.toLowerCase()] ?? 0;
      if (heading == 0) {
        // styleId chuẩn Word (Heading1…6) — nhận được cả khi thiếu
        // styles.xml (tài liệu do chính app xuất).
        final m = RegExp(r'^heading\s*([1-6])$', caseSensitive: false)
            .firstMatch(_para.styleId);
        if (m != null) heading = int.parse(m.group(1)!);
      }
      final listLevel = _para.ilvl ?? (_para.numId != null ? 0 : -1);
      final ordered =
          _para.numId != null && orderedNumIds.contains(_para.numId);
      _target.add(
        DocxParagraph(
          runs: List<DocxRun>.unmodifiable(_para.runs),
          headingLevel: heading,
          listLevel: listLevel,
          ordered: ordered,
          align: _alignOf(_para.jc),
        ),
      );
      _pHadFlush = true;
    }
    _para.runs.clear();
  }

  void _flushRun() {
    final run = _run;
    _run = null;
    if (run == null) return;
    if (run.hasContent) {
      _para.runs.add(
        DocxRun(
          text: run.buf.toString(),
          bold: run.bold,
          italic: run.italic,
          underline: run.underline,
          strike: run.strike,
          colorHex: run.color,
          highlightHex: run.highlight,
          sizeHalfPoints: run.sz,
          superscript: run.sup,
          subscript: run.sub,
        ),
      );
    }
  }

  void _openCell() {
    final table = _tableStack.isEmpty ? null : _tableStack.last;
    final row = table == null || table.rows.isEmpty ? null : table.rows.last;
    if (row == null) return;
    final cell = _CellBuilder();
    row.cells.add(cell);
    _cellStack.add(cell);
  }

  void _closeCell() {
    if (_cellStack.isNotEmpty) _cellStack.removeLast();
  }

  void _closeTable() {
    if (_tableStack.isEmpty) return;
    final t = _tableStack.removeLast();
    _target.add(
      DocxTable(
        rows: [
          for (final r in t.rows)
            DocxRow(
              cells: [
                for (final c in r.cells)
                  DocxCell(
                    blocks: List<DocxBlock>.unmodifiable(c.blocks),
                    gridSpan: c.gridSpan,
                  ),
              ],
            ),
        ],
        columnWidthsTwips: List<int>.unmodifiable(t.grid),
      ),
    );
  }

  // ── misc helpers ─────────────────────────────────────────────

  static String? _attr(String attrs, String name) {
    final re = RegExp(
      '(?:^|\\s)${RegExp.escape(name)}\\s*=\\s*"([^"]*)"',
    );
    final m = re.firstMatch(attrs);
    if (m != null) return m.group(1);
    final re2 = RegExp(
      "(?:^|\\s)${RegExp.escape(name)}\\s*=\\s*'([^']*)'",
    );
    return re2.firstMatch(attrs)?.group(1);
  }

  static bool _onOff(String attrs) {
    final v = _attr(attrs, 'w:val') ?? _attr(attrs, 'val');
    if (v == null) return true; // có thẻ = bật
    return v != '0' && v.toLowerCase() != 'false' && v != 'off';
  }

  static DocxAlign _alignOf(String? jc) => switch (jc) {
        'center' => DocxAlign.center,
        'right' || 'end' => DocxAlign.right,
        'both' || 'distribute' => DocxAlign.justify,
        _ => DocxAlign.left,
      };

  static String? _highlightHex(String name) => switch (name.toLowerCase()) {
        'yellow' => 'FFFF00',
        'green' => '00FF00',
        'cyan' => '00FFFF',
        'red' => 'FF0000',
        'blue' => '0000FF',
        'magenta' => 'FF00FF',
        'white' => 'FFFFFF',
        'black' => '000000',
        'darkblue' => '000080',
        'darkcyan' => '008080',
        'darkgreen' => '008000',
        'darkmagenta' => '800080',
        'darkred' => '800000',
        'darkyellow' => '808000',
        'darkgray' => '808080',
        'lightgreen' => '90EE90',
        'gray05' => 'F2F2F2',
        'gray25' => 'C0C0C0',
        'gray50' => '808080',
        _ => null,
      };

  /// Nội dung text của thẻ `<w:t …>text</w:t>` — quét tới `<` kế tiếp.
  String _textOf(Match openMatch) {
    final start = openMatch.end;
    final end = _source.indexOf('<', start);
    if (end < 0) return '';
    return _source.substring(start, end);
  }

  static String _decodeXmlEntities(String text) {
    if (!text.contains('&')) return text;
    var out = text
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'");
    out = out.replaceAllMapped(
      RegExp(r'&#x([0-9A-Fa-f]+);'),
      (m) {
        final cp = int.tryParse(m.group(1)!, radix: 16);
        if (cp == null || cp < 0 || cp > 0x10FFFF) return m.group(0)!;
        return String.fromCharCodes([cp]);
      },
    );
    out = out.replaceAllMapped(
      RegExp(r'&#(\d+);'),
      (m) {
        final cp = int.tryParse(m.group(1)!);
        if (cp == null || cp < 0 || cp > 0x10FFFF) return m.group(0)!;
        return String.fromCharCodes([cp]);
      },
    );
    return out.replaceAll('&amp;', '&');
  }
}

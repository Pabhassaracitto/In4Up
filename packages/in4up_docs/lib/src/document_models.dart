// Model thuần từ JSON của shim (khóa JSON định nghĩa ở
// packages/in4up_docs/rust/src/lib.rs). File này không FFI, không dart:io —
// test thuần bao phủ được mọi phép phân tích cú pháp.
import 'dart:typed_data';

/// Loại tài liệu theo engine đọc nó (khớp `DocumentKind` phía Rust).
enum DocKind {
  pdf,
  word,
  slides,
  sheets,
  unknown;

  static DocKind fromWire(Object? raw) => switch (raw) {
        'pdf' => DocKind.pdf,
        'word' => DocKind.word,
        'slides' => DocKind.slides,
        'sheets' => DocKind.sheets,
        _ => DocKind.unknown,
      };
}

int _intOf(Object? value) => value is num ? value.toInt() : 0;
double _doubleOf(Object? value) => value is num ? value.toDouble() : 0;
bool _boolOf(Object? value) => value == true;
String _stringOf(Object? value) => value is String ? value : '';
String? _nullableStringOf(Object? value) => value is String ? value : null;
int? _nullableIntOf(Object? value) => value is num ? value.toInt() : null;

/// Kích thước trang như viewer trình bày (point, sau /Rotate — quy ước của
/// engine). Quy đổi rect hiển thị về không gian lưu y-up của In4Up đi qua
/// `engineDisplayRectToStored` trong doc_coordinates.dart (S6).
class DocPageInfo {
  const DocPageInfo({
    required this.width,
    required this.height,
    required this.label,
    required this.rotation,
  });

  final double width;
  final double height;
  final String label;
  final int rotation;

  factory DocPageInfo.fromJson(Map<String, dynamic> json) => DocPageInfo(
        width: _doubleOf(json['width']),
        height: _doubleOf(json['height']),
        label: _stringOf(json['label']),
        rotation: _intOf(json['rotation']),
      );
}

/// Thông tin tài liệu đang mở — gương của `DocumentInfo` phía Rust.
class DocInfo {
  const DocInfo({
    required this.id,
    required this.kind,
    required this.name,
    required this.path,
    required this.pages,
    required this.pageCount,
    required this.encrypted,
    required this.tagged,
    required this.allowsPrinting,
    required this.allowsCopying,
    required this.allowsAnnotation,
    required this.allowsFormFilling,
    required this.allowsAssembly,
    required this.dirty,
    required this.fields,
    required this.hasOutline,
    required this.attachments,
    required this.signed,
    required this.commentsHidden,
    required this.generation,
    required this.fileSize,
    required this.pdfVersion,
    this.title,
    this.author,
    this.subject,
    this.keywords,
    this.creator,
    this.producer,
    this.readOnlyReason,
    this.undo,
    this.redo,
  });

  final int id;
  final DocKind kind;
  final String name;
  final String? path;
  final List<DocPageInfo> pages;
  final int pageCount;
  final bool encrypted;
  final bool tagged;
  final bool allowsPrinting;
  final bool allowsCopying;
  final bool allowsAnnotation;
  final bool allowsFormFilling;
  final bool allowsAssembly;
  final bool dirty;
  final int fields;
  final bool hasOutline;
  final int attachments;
  final bool signed;
  final bool commentsHidden;
  final int generation;
  final int fileSize;
  final String pdfVersion;
  final String? title;
  final String? author;
  final String? subject;
  final String? keywords;
  final String? creator;
  final String? producer;
  final String? readOnlyReason;
  final String? undo;
  final String? redo;

  factory DocInfo.fromJson(Map<String, dynamic> json) {
    final rawPages = json['pages'];
    final pages = rawPages is List
        ? rawPages
            .whereType<Map>()
            .map((m) => DocPageInfo.fromJson(Map<String, dynamic>.from(m)))
            .toList(growable: false)
        : const <DocPageInfo>[];
    return DocInfo(
      id: _intOf(json['id']),
      kind: DocKind.fromWire(json['kind']),
      name: _stringOf(json['name']),
      path: _nullableStringOf(json['path']),
      pages: pages,
      pageCount: _intOf(json['pageCount']),
      encrypted: _boolOf(json['encrypted']),
      tagged: _boolOf(json['tagged']),
      allowsPrinting: _boolOf(json['allowsPrinting']),
      allowsCopying: _boolOf(json['allowsCopying']),
      allowsAnnotation: _boolOf(json['allowsAnnotation']),
      allowsFormFilling: _boolOf(json['allowsFormFilling']),
      allowsAssembly: _boolOf(json['allowsAssembly']),
      dirty: _boolOf(json['dirty']),
      fields: _intOf(json['fields']),
      hasOutline: _boolOf(json['hasOutline']),
      attachments: _intOf(json['attachments']),
      signed: _boolOf(json['signed']),
      commentsHidden: _boolOf(json['commentsHidden']),
      generation: _intOf(json['generation']),
      fileSize: _intOf(json['fileSize']),
      pdfVersion: _stringOf(json['pdfVersion']),
      title: _nullableStringOf(json['title']),
      author: _nullableStringOf(json['author']),
      subject: _nullableStringOf(json['subject']),
      keywords: _nullableStringOf(json['keywords']),
      creator: _nullableStringOf(json['creator']),
      producer: _nullableStringOf(json['producer']),
      readOnlyReason: _nullableStringOf(json['readOnlyReason']),
      undo: _nullableStringOf(json['undo']),
      redo: _nullableStringOf(json['redo']),
    );
  }
}

/// Thông tin certificate trong file `.p12`/`.pfx`, trả từ shim S4a.
/// `validFrom`/`validTo` là giây Unix (UTC), khớp `DigitalIdInfo` của engine.
class DigitalIdInfo {
  const DigitalIdInfo({
    required this.name,
    required this.issuer,
    required this.validFrom,
    required this.validTo,
    required this.selfSigned,
    required this.sha256,
    this.email,
    this.problem,
  });

  final String name;
  final String issuer;
  final String? email;
  final int validFrom;
  final int validTo;
  final bool selfSigned;
  final String sha256;

  /// Lý do engine không cho ký, nếu certificate không đủ key usage.
  final String? problem;

  factory DigitalIdInfo.fromJson(Map<String, dynamic> json) => DigitalIdInfo(
        name: _stringOf(json['name']),
        issuer: _stringOf(json['issuer']),
        email: _nullableStringOf(json['email']),
        validFrom: _intOf(json['validFrom']),
        validTo: _intOf(json['validTo']),
        selfSigned: _boolOf(json['selfSigned']),
        sha256: _stringOf(json['sha256']),
        problem: _nullableStringOf(json['problem']),
      );
}

/// Một mục bookmark, phẳng theo thứ tự đọc.
class DocOutlineEntry {
  const DocOutlineEntry({
    required this.title,
    required this.level,
    required this.page,
    required this.children,
  });

  final String title;

  /// 0 = cấp cao nhất.
  final int level;

  /// Trang đích 0-based, null nếu mục không dẫn tới trang.
  final int? page;

  /// Số mục con trực thuộc.
  final int children;

  factory DocOutlineEntry.fromJson(Map<String, dynamic> json) =>
      DocOutlineEntry(
        title: _stringOf(json['title']),
        level: _intOf(json['level']),
        page: _nullableIntOf(json['page']),
        children: _intOf(json['children']),
      );
}

/// Vùng trang cần render (pixel thiết bị), dùng cho render theo tile.
class DocRenderTile {
  const DocRenderTile({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  final int x;
  final int y;
  final int width;
  final int height;
}

/// Pixel RGBA8 premultiplied, hàng-major (khớp `RenderedImage` phía Rust).
class RenderedDocPage {
  const RenderedDocPage({
    required this.width,
    required this.height,
    required this.rgba,
  });

  final int width;
  final int height;
  final Uint8List rgba;
}

/// Một khối đọc (đoạn) trên trang: chữ + khoảng glyph nó phủ + ánh xạ
/// từng ký tự về glyph (cho karaoke/highlight theo từ ở Phase 2).
class DocReadingBlock {
  const DocReadingBlock({
    required this.text,
    required this.page,
    required this.start,
    required this.end,
    required this.glyphOfChar,
  });

  final String text;
  final int page;
  final int start;
  final int end;
  final List<int> glyphOfChar;

  factory DocReadingBlock.fromJson(Map<String, dynamic> json) {
    final range = json['range'];
    final rangeMap = range is Map
        ? Map<String, dynamic>.from(range)
        : const <String, dynamic>{};
    final glyphs = json['glyphOfChar'];
    return DocReadingBlock(
      text: _stringOf(json['text']),
      page: _intOf(rangeMap['page']),
      start: _intOf(rangeMap['start']),
      end: _intOf(rangeMap['end']),
      glyphOfChar: glyphs is List
          ? glyphs
                .whereType<num>()
                .map((n) => n.toInt())
                .toList(growable: false)
          : const <int>[],
    );
  }
}

/// Một kết quả tìm trong trang: khoảng glyph + rect phủ (point, gốc
/// trên-trái, phẳng x0,y0,x1,y1 theo dòng).
class DocSearchHit {
  const DocSearchHit({
    required this.page,
    required this.start,
    required this.end,
    required this.rects,
    required this.context,
  });

  final int page;
  final int start;
  final int end;
  final List<double> rects;
  final String context;

  factory DocSearchHit.fromJson(Map<String, dynamic> json) {
    final range = json['range'];
    final rangeMap = range is Map
        ? Map<String, dynamic>.from(range)
        : const <String, dynamic>{};
    final rects = json['rects'];
    return DocSearchHit(
      page: _intOf(rangeMap['page']),
      start: _intOf(rangeMap['start']),
      end: _intOf(rangeMap['end']),
      rects: rects is List
          ? rects
                .whereType<num>()
                .map((n) => n.toDouble())
                .toList(growable: false)
          : const <double>[],
      context: _stringOf(json['context']),
    );
  }
}

/// Một công cụ trong bảng headless của engine (155 công cụ). [readOnly] là
/// cờ engine tự khai — whitelist của Dart dựa vào cờ này ở runtime.
class DocToolInfo {
  const DocToolInfo({
    required this.name,
    required this.title,
    required this.description,
    required this.readOnly,
    this.inputSchema,
  });

  final String name;
  final String title;
  final String description;
  final bool readOnly;

  /// JSON Schema của đối số, đã phân tích cú pháp (Map/List) hoặc null.
  final Object? inputSchema;

  factory DocToolInfo.fromJson(Map<String, dynamic> json) => DocToolInfo(
        name: _stringOf(json['name']),
        title: _stringOf(json['title']),
        description: _stringOf(json['description']),
        readOnly: _boolOf(json['readOnly']),
        inputSchema: json['inputSchema'],
      );
}

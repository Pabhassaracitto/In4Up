// lib/features/docx_reader/docx_models.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — Mô hình dữ liệu thuần của trình đọc Word.
//
// Không import Flutter: mô hình được dựng trong isolate/tác vụ nền rồi đưa
// sang UI, nên chỉ chứa kiểu dữ liệu thường. Quyết định kiến trúc tương ứng:
// docs/Bangiao/THU-42-KHAO-SAT-DOCX-READ-EXPORT.md (tự phân tích OOXML,
// không WebView — cùng triết lý ADR-0103 cho EPUB).

/// Vì sao một tệp Word không mở được — phân biệt rõ ràng, đừng gộp mọi lỗi.
///
/// Tầng service chỉ trả enum; câu chữ cho người dùng nằm ở
/// `docx_open_messages.dart` để i18n quét được.
enum DocxIssue {
  /// Tệp không còn trên máy.
  missing,

  /// Tệp 0 byte (tải dở).
  empty,

  /// Có tệp nhưng hệ điều hành không cho đọc.
  unreadable,

  /// Vượt trần an toàn đã đặt (dung lượng ZIP hoặc mục chứa).
  tooLarge,

  /// Không phải tệp .docx (không phải ZIP OOXML).
  notDocx,

  /// .docx hỏng cấu trúc (không giải nén được / thiếu phần chính).
  corrupt,

  /// .docx đặt mật khẩu (OLE EncryptedPackage).
  encrypted,

  /// .doc cũ Word 97–2003 (OLE Compound) — chưa hỗ trợ.
  legacyDoc,

  /// Mở được nhưng không có chữ/ảnh nào đọc được.
  noReadableContent,
}

/// Lỗi có kiểm soát của trình đọc Word.
///
/// Cố ý KHÔNG giữ tên tệp, đường dẫn hay nội dung: `toString()` có thể rơi
/// vào log.
class DocxException implements Exception {
  const DocxException(this.issue);

  final DocxIssue issue;

  @override
  String toString() => 'DocxException(${issue.name})';
}

/// Căn đoạn trong tài liệu (`w:jc`).
enum DocxAlign { left, center, right, justify }

/// Một run chữ (`w:r`) với định dạng inline mà trình đọc dựng lại được.
class DocxRun {
  const DocxRun({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.colorHex,
    this.highlightHex,
    this.sizeHalfPoints,
    this.superscript = false,
    this.subscript = false,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool strike;

  /// Mã màu `w:color` dạng hex 6 chữ số (VD `FF0000`), đã chuẩn hoá hoa.
  /// `null` = Word không chỉ định → màu mặc định của app.
  final String? colorHex;

  /// Nhấn mạnh `w:highlight` đã quy đổi sang hex (VD vàng `FFFF00`).
  final String? highlightHex;

  /// Cỡ chữ theo nửa điểm (Word `w:sz`, 28 = 14pt). `null` = không chỉ định.
  final int? sizeHalfPoints;

  final bool superscript;
  final bool subscript;
}

/// Một khối tài liệu — sealed để UI exhaustive-switch.
sealed class DocxBlock {
  const DocxBlock();
}

/// Một đoạn (`w:p`): danh sách run, cấp tiêu đề, list, căn chỉnh.
class DocxParagraph extends DocxBlock {
  const DocxParagraph({
    this.runs = const <DocxRun>[],
    this.headingLevel = 0,
    this.listLevel = -1,
    this.ordered = false,
    this.align = DocxAlign.left,
  });

  /// Rỗng = đoạn trống (giữ nhịp giãn đoạn của Word).
  final List<DocxRun> runs;

  /// 0 = thân bài; 1..6 = Heading 1..6 (theo `w:pStyle`).
  final int headingLevel;

  /// -1 = không phải mục list; >=0 = `w:ilvl`.
  final int listLevel;

  /// List đánh số (`decimal`…) thay cho bullet — lấy từ `word/numbering.xml`.
  final bool ordered;

  final DocxAlign align;

  bool get isBlank => runs.every((r) => r.text.trim().isEmpty);
}

/// Một ô bảng (`w:tc`) — chứa các khối con (đoạn; PoC không lồng bảng).
class DocxCell {
  const DocxCell({this.blocks = const <DocxBlock>[], this.gridSpan = 1});

  final List<DocxBlock> blocks;
  final int gridSpan;
}

/// Một hàng (`w:tr`).
class DocxRow {
  const DocxRow({this.cells = const <DocxCell>[]});

  final List<DocxCell> cells;
}

/// Bảng (`w:tbl`). [columnWidthsTwips] theo `w:gridCol` (1/20 điểm).
class DocxTable extends DocxBlock {
  const DocxTable({
    this.rows = const <DocxRow>[],
    this.columnWidthsTwips = const <int>[],
  });

  final List<DocxRow> rows;
  final List<int> columnWidthsTwips;
}

/// Một ảnh nhúng (`w:drawing` / `w:pict`) — bytes đã giải nén từ `word/media`.
class DocxImage extends DocxBlock {
  const DocxImage({
    required this.bytes,
    required this.fileName,
    this.widthEmu,
    this.heightEmu,
    this.pixelWidth,
    this.pixelHeight,
  });

  final List<int> bytes;

  /// Tên gốc trong gói (VD `image1.png`) — chỉ để đoán mime, không hiển thị.
  final String fileName;

  /// Kích thước khai báo (EMU, 914400 = 1 inch). `null` = không có.
  final int? widthEmu;
  final int? heightEmu;

  /// Kích thước PIXEL đọc từ header ảnh (xem `core/files/image_safety.dart`).
  /// `null` = không đọc được — khi đó ảnh đã bị loại từ lúc phân tích.
  /// Dùng để đặt `cacheWidth`/`cacheHeight`, giới hạn RAM lúc decode.
  final int? pixelWidth;
  final int? pixelHeight;
}

/// Tài liệu Word đã đọc xong: khối nội dung + header/footer của phần đầu.
class DocxDocument {
  const DocxDocument({
    this.blocks = const <DocxBlock>[],
    this.headerParagraphs = const <DocxParagraph>[],
    this.footerParagraphs = const <DocxParagraph>[],
    this.plainText = '',
    this.imageCount = 0,
    this.warnings = const <String>[],
  });

  final List<DocxBlock> blocks;
  final List<DocxParagraph> headerParagraphs;
  final List<DocxParagraph> footerParagraphs;

  /// Nội dung bị BỎ vì không an toàn (ảnh quá nhiều pixel, phần phụ quá lớn,
  /// header ảnh không đọc được…). Màn đọc hiện cảnh báo thay vì im lặng.
  final List<String> warnings;

  /// Chế độ văn bản thuần (tra từ / đọc to) — trích bằng đúng pipeline
  /// hiện hữu (`TextSourceLoader.docxXmlToPlainText`) để không phá Read tab.
  final String plainText;

  final int imageCount;

  bool get hasVisibleContent =>
      blocks.any((b) => b is! DocxParagraph || !b.isBlank) || imageCount > 0;
}

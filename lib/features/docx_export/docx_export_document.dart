// lib/features/docx_export/docx_export_document.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — Mô hình đầu vào của bộ xuất Word.
//
// Hợp đồng dữ liệu (docs/contracts/word-export-v1.md): các lane khác (OCR
// THƯ-40, cặp gốc–dịch THƯ-38/39, PDF THƯ-41) dựng [DocxExportDocument] rồi
// gọi `DocxExportService` — KHÔNG sao chép engine xuất, không nối trực tiếp
// vào pipeline của nhau. Mô hình thuần, không import Flutter.

/// Căn đoạn khi xuất.
enum DocxExportAlign { left, center, right, justify }

/// Một run chữ khi xuất — giữ Unicode nguyên vẹn (không escape ở tầng này).
class DocxExportRun {
  const DocxExportRun({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.colorHex,
    this.sizeHalfPoints,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool strike;

  /// Màu chữ 6 chữ số hex (VD `1F4E79`). `null` = màu mặc định Word.
  final String? colorHex;

  /// Cỡ theo nửa điểm (28 = 14pt). `null` = cỡ mặc định.
  final int? sizeHalfPoints;
}

sealed class DocxExportBlock {
  const DocxExportBlock();
}

/// Một đoạn khi xuất.
class DocxExportParagraph extends DocxExportBlock {
  const DocxExportParagraph({
    this.runs = const <DocxExportRun>[],
    this.headingLevel = 0,
    this.align = DocxExportAlign.left,
  });

  final List<DocxExportRun> runs;

  /// 0 = thân bài; 1..6 = tiêu đề (in đậm + to dần, kèm `outlineLvl` để
  /// Word hiện mục lục điều hướng).
  final int headingLevel;

  final DocxExportAlign align;

  /// Tiện ích: một đoạn văn bản thuần.
  factory DocxExportParagraph.text(
    String text, {
    int headingLevel = 0,
    DocxExportAlign align = DocxExportAlign.left,
    bool bold = false,
  }) {
    return DocxExportParagraph(
      runs: <DocxExportRun>[DocxExportRun(text: text, bold: bold)],
      headingLevel: headingLevel,
      align: align,
    );
  }
}

/// Một ô bảng khi xuất (nhiều đoạn).
class DocxExportCell {
  const DocxExportCell({this.paragraphs = const <DocxExportParagraph>[]});

  final List<DocxExportParagraph> paragraphs;

  factory DocxExportCell.text(String text, {bool bold = false}) {
    return DocxExportCell(
      paragraphs: <DocxExportParagraph>[DocxExportParagraph.text(text, bold: bold)],
    );
  }
}

/// Bảng khi xuất — dùng cho cặp gốc–dịch hai cột.
class DocxExportTable extends DocxExportBlock {
  const DocxExportTable({this.rows = const <List<DocxExportCell>>[]});

  /// Mỗi phần tử là một hàng; hàng phải có cùng số ô (sau khi tính
  /// [DocxExportCell] — PoC không có gridSpan).
  final List<List<DocxExportCell>> rows;
}

/// Tài liệu xuất hoàn chỉnh.
class DocxExportDocument {
  const DocxExportDocument({
    this.title = '',
    this.blocks = const <DocxExportBlock>[],
  });

  final String title;
  final List<DocxExportBlock> blocks;
}

/// Bố cục khi xuất cặp gốc–dịch.
enum DocxPairLayout {
  /// Trên–dưới: mỗi cặp là 2 đoạn nối nhau (mặc định — dữ liệu nào cũng
  /// giữ nguyên thứ tự, không mất cặp).
  stacked,

  /// Hai cột: bảng 2 cột, hàng đầu là nhãn (đậm).
  twoColumns,
}

/// Một cặp gốc–dịch đã có sẵn trong dữ liệu (KHÔNG tự tạo bản dịch).
class DocxExportPair {
  const DocxExportPair({required this.original, required this.translation});

  final String original;
  final String translation;
}

/// Dựng khối xuất từ danh sách cặp — tái dùng cho mọi lane có cặp
/// gốc–dịch (không phụ thuộc engine sinh cặp).
List<DocxExportBlock> buildPairBlocks(
  List<DocxExportPair> pairs, {
  DocxPairLayout layout = DocxPairLayout.stacked,
  String originalLabel = 'Gốc',
  String translationLabel = 'Dịch',
}) {
  if (pairs.isEmpty) return const <DocxExportBlock>[];
  switch (layout) {
    case DocxPairLayout.stacked:
      final out = <DocxExportBlock>[];
      for (final pair in pairs) {
        out.add(DocxExportParagraph.text(pair.original, bold: true));
        out.add(DocxExportParagraph.text(pair.translation));
        out.add(const DocxExportParagraph()); // khoảng cách giữa các cặp
      }
      return out;
    case DocxPairLayout.twoColumns:
      return <DocxExportBlock>[
        DocxExportTable(
          rows: <List<DocxExportCell>>[
            <DocxExportCell>[
              DocxExportCell.text(originalLabel, bold: true),
              DocxExportCell.text(translationLabel, bold: true),
            ],
            for (final pair in pairs)
              <DocxExportCell>[
                DocxExportCell.text(pair.original),
                DocxExportCell.text(pair.translation),
              ],
          ],
        ),
      ];
  }
}

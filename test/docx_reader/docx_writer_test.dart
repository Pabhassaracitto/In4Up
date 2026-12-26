// test/docx_reader/docx_writer_test.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — nghiệm thu bộ xuất `.docx`:
//   * Gói ZIP/OOXML hợp lệ (mở lại được bằng chính parser của app).
//   * Unicode tiếng Việt giữ nguyên qua vòng xuất → đọc lại.
//   * Escape XML đúng (ký tự đặc biệt không vỡ cấu trúc).
//   * Cấu trúc đoạn + bảng cặp giữ đúng dữ liệu (không bịa nội dung).
//
// Đối chiếu Word/LibreOffice thật nằm ngoài CI — ghi "chưa kiểm" trong
// báo cáo; máy bắt ở đây là tự round-trip + cấu trúc package.

import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/docx_export/docx_export_document.dart';
import 'package:in4up/features/docx_export/docx_writer.dart';
import 'package:in4up/features/docx_reader/docx_models.dart';
import 'package:in4up/features/docx_reader/docx_rich_parser.dart';

void main() {
  group('DocxWriter — gói tối thiểu hợp lệ', () {
    test('có đủ 3 phần bắt buộc + core.xml khi có title', () {
      final bytes = DocxWriter.write(
        DocxExportDocument(
          title: 'Bài học thử',
          blocks: [DocxExportParagraph.text('Xin chào')],
        ),
      );
      final archive = ZipDecoder().decodeBytes(bytes);
      final names = archive.files.map((f) => f.name).toSet();
      expect(names, contains('[Content_Types].xml'));
      expect(names, contains('_rels/.rels'));
      expect(names, contains('word/document.xml'));
      expect(names, contains('docProps/core.xml'));
    });

    test('round-trip: đọc lại bằng DocxRichParser, Unicode nguyên vẹn', () {
      final bytes = DocxWriter.write(
        DocxExportDocument(
          title: 'Round trip',
          blocks: [
            DocxExportParagraph.text('Tiêu đề bài học', headingLevel: 1),
            DocxExportParagraph.text('Xin chào Việt Nam'),
          ],
        ),
      );
      final doc = DocxRichParser.parse(bytes);
      final allText = doc.blocks
          .whereType<DocxParagraph>()
          .map((p) => p.runs.map((r) => r.text).join())
          .join('\n');
      expect(allText, contains('Xin chào Việt Nam'));
      expect(allText, contains('Tiêu đề bài học'));

      // Cấu trúc paragraphs theo dữ liệu đầu vào.
      final paras = doc.blocks.whereType<DocxParagraph>().toList();
      expect(paras, hasLength(2));
    });

    test('escape XML: ký tự <>&"\' không vỡ tài liệu', () {
      const nasty = 'a < b & c > d "e" \'f\' </w:t> <script>';
      final bytes = DocxWriter.write(
        DocxExportDocument(
          blocks: [DocxExportParagraph.text(nasty)],
        ),
      );
      // Nén lại vẫn decode được (XML không làm hỏng ZIP).
      final archive = ZipDecoder().decodeBytes(bytes);
      final xml = utf8.decode(
        archive.files
            .firstWhere((f) => f.name == 'word/document.xml')
            .content as List<int>,
      );
      // Trong XML phải là entity, không phải ký tự trần làm hỏng thẻ.
      expect(xml, contains('&lt;script&gt;'));
      expect(xml, isNot(contains('<script>')));

      // Đọc lại: parser khôi phục đúng chuỗi gốc.
      final doc = DocxRichParser.parse(bytes);
      final text = doc.blocks
          .whereType<DocxParagraph>()
          .map((p) => p.runs.map((r) => r.text).join())
          .join();
      expect(text, nasty);
    });

    test('xuống dòng thật trong run → <w:br/> và đọc lại thành \\n', () {
      final bytes = DocxWriter.write(
        const DocxExportDocument(
          blocks: [
            DocxExportParagraph(runs: [DocxExportRun(text: 'dòng A\ndòng B')]),
          ],
        ),
      );
      final doc = DocxRichParser.parse(bytes);
      final text = doc.blocks
          .whereType<DocxParagraph>()
          .map((p) => p.runs.map((r) => r.text).join())
          .join();
      expect(text, 'dòng A\n' 'dòng B');
    });

    test('tiêu đề đọc lại là headingLevel 1 + in đậm', () {
      final bytes = DocxWriter.write(
        DocxExportDocument(
          blocks: [
            DocxExportParagraph.text('Chương một', headingLevel: 1),
          ],
        ),
      );
      final doc = DocxRichParser.parse(bytes);
      final p = doc.blocks.whereType<DocxParagraph>().single;
      expect(p.headingLevel, 1);
      expect(p.runs.single.bold, isTrue);
    });
  });

  group('DocxWriter — bảng cặp gốc–dịch', () {
    const pairs = <DocxExportPair>[
      DocxExportPair(original: 'Xin chào', translation: 'Hello'),
      DocxExportPair(original: 'Cảm ơn', translation: 'Thank you'),
    ];

    test('twoColumns: bảng 2 cột, hàng nhãn + 2 hàng cặp', () {
      final blocks = buildPairBlocks(
        pairs,
        layout: DocxPairLayout.twoColumns,
        originalLabel: 'Gốc',
        translationLabel: 'Dịch',
      );
      expect(blocks, hasLength(1));
      final table = blocks.single as DocxExportTable;
      expect(table.rows, hasLength(3));
      expect(table.rows[0], hasLength(2));

      final bytes =
          DocxWriter.write(DocxExportDocument(blocks: blocks));
      final doc = DocxRichParser.parse(bytes);
      final parsedTable = doc.blocks.whereType<DocxTable>().single;
      expect(parsedTable.rows, hasLength(3));
      expect(_cellText(parsedTable.rows[0].cells[0]), 'Gốc');
      expect(_cellText(parsedTable.rows[1].cells[0]), 'Xin chào');
      expect(_cellText(parsedTable.rows[1].cells[1]), 'Hello');
      expect(_cellText(parsedTable.rows[2].cells[1]), 'Thank you');
    });

    test('stacked: mỗi cặp = 2 đoạn (gốc đậm) + đoạn trống ngăn cặp', () {
      final blocks = buildPairBlocks(pairs, layout: DocxPairLayout.stacked);
      // 2 cặp × (gốc + dịch + trống)
      expect(blocks, hasLength(6));
      final first = blocks[0] as DocxExportParagraph;
      expect(first.runs.single.bold, isTrue);
      expect(first.runs.single.text, 'Xin chào');
      expect(blocks[2], isA<DocxExportParagraph>());

      final bytes =
          DocxWriter.write(DocxExportDocument(blocks: blocks));
      final doc = DocxRichParser.parse(bytes);
      final text = doc.blocks
          .whereType<DocxParagraph>()
          .map((p) => p.runs.map((r) => r.text).join())
          .join('\n');
      expect(text, contains('Xin chào'));
      expect(text, contains('Hello'));
      expect(text, contains('Thank you'));
    });

    test('pair rỗng → không khối (không tạo tài liệu rỗng giả)', () {
      expect(buildPairBlocks(const []), isEmpty);
    });
  });
}

String _cellText(DocxCell cell) {
  final buf = StringBuffer();
  for (final b in cell.blocks) {
    if (b is DocxParagraph) {
      buf.write(b.runs.map((r) => r.text).join());
    }
  }
  return buf.toString();
}

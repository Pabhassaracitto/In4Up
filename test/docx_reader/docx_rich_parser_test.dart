// test/docx_reader/docx_rich_parser_test.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — nghiệm thu PoC đọc Word gần nguyên bản:
// fixture tự tạo → đối chiếu từng điểm mà thư yêu cầu (font/định dạng,
// bảng, ảnh, header/footer, Unicode tiếng Việt, tài liệu phức tạp, file
// hỏng/mật khẩu/.doc cũ) + ĐO tốc độ phân tích (in ra log CI làm bằng chứng).

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/docx_reader/docx_models.dart';
import 'package:in4up/features/docx_reader/docx_rich_parser.dart';

import 'docx_fixture.dart';

void main() {
  group('DocxRichParser — tiếng Việt & định dạng inline', () {
    late DocxDocument doc;

    setUp(() {
      doc = DocxRichParser.parse(vietnameseRichDocx());
    });

    test('Unicode tiếng Việt giữ nguyên (không mất dấu, không tách chữ)',
        () {
      final allText = _allText(doc);
      expect(allText, contains('Tài liệu tiếng Việt — Thử nghiệm Đọc Word'));
      expect(allText, contains('Đoạn đậm'));
      expect(allText, contains('nghiêng'));
      expect(allText, contains('Màu đỏ cỡ 16pt'));
      expect(allText, contains('Canh giữa'));
      // Entity XML đã decode đúng.
      // &#273;&#7897; trong fixture = đ +ộ (U+0111, U+1ED9) — decode đúng.
      expect(allText, contains('a & b < c > d "e" độ'));
    });

    test('Tiêu đề đọc từ styles.xml (Heading1 → cấp 1)', () {
      final first = doc.blocks.whereType<DocxParagraph>().first;
      expect(first.headingLevel, 1);
      expect(first.runs.single.text, contains('Thử nghiệm Đọc Word'));
    });

    test('Run giữ đủ cờ: đậm/nghiêng/gạch chân/gạch ngang/màu/cỡ', () {
      final runs = doc.blocks
          .whereType<DocxParagraph>()
          .expand((p) => p.runs)
          .toList();
      final bold = runs.firstWhere((r) => r.text == 'Đoạn đậm');
      expect(bold.bold, isTrue);
      final italic = runs.firstWhere((r) => r.text == 'nghiêng');
      expect(italic.italic, isTrue);
      final under = runs.firstWhere((r) => r.text == 'gạch chân');
      expect(under.underline, isTrue);
      final strike = runs.firstWhere((r) => r.text == 'gạch ngang');
      expect(strike.strike, isTrue);
      final colored = runs.firstWhere((r) => r.text == 'Màu đỏ cỡ 16pt');
      expect(colored.colorHex, 'FF0000');
      expect(colored.sizeHalfPoints, 32);
    });

    test('Xuống dòng thật <w:br/> thành \\n trong cùng đoạn', () {
      final brPara = doc.blocks
          .whereType<DocxParagraph>()
          .firstWhere((p) => p.runs.any((r) => r.text.contains('dòng một')));
      final joined = brPara.runs.map((r) => r.text).join();
      expect(joined, 'dòng một\n' 'dòng hai');
    });

    test('List: bullet vs đánh số phân biệt từ numbering.xml', () {
      final bullet = doc.blocks.whereType<DocxParagraph>().firstWhere(
            (p) => p.runs.any((r) => r.text == 'Mục bullet'),
          );
      expect(bullet.listLevel, 0);
      expect(bullet.ordered, isFalse);
      final numbered = doc.blocks.whereType<DocxParagraph>().firstWhere(
            (p) => p.runs.any((r) => r.text == 'Mục đánh số'),
          );
      expect(numbered.listLevel, 0);
      expect(numbered.ordered, isTrue);
    });

    test('Căn chỉnh w:jc', () {
      final center = doc.blocks.whereType<DocxParagraph>().firstWhere(
            (p) => p.runs.any((r) => r.text == 'Canh giữa'),
          );
      expect(center.align, DocxAlign.center);
    });

    test('Chế độ văn bản (pipeline hiện hữu) có chữ trên cùng fixture', () {
      expect(doc.plainText.trim(), isNotEmpty);
      expect(doc.plainText, contains('Tài liệu tiếng Việt'));
    });
  });

  group('DocxRichParser — bảng, ảnh, header/footer', () {
    late DocxDocument doc;

    setUp(() {
      doc = DocxRichParser.parse(tableImageHeaderDocx());
    });

    test('Bảng 2×2: đúng số hàng/ô, đúng chữ từng ô, lưới cột', () {
      final table = doc.blocks.whereType<DocxTable>().single;
      expect(table.rows, hasLength(2));
      expect(table.rows[0].cells, hasLength(2));
      expect(table.rows[1].cells, hasLength(2));
      expect(_cellText(table.rows[0].cells[0]), 'Gốc');
      expect(_cellText(table.rows[0].cells[1]), 'Dịch');
      expect(_cellText(table.rows[1].cells[0]), 'Xin chào');
      expect(_cellText(table.rows[1].cells[1]), 'Hello');
      expect(table.columnWidthsTwips, [4513, 4513]);
    });

    test('Ảnh nhúng: bytes đúng, kích thước EMU → px, sau bảng là đoạn',
        () {
      final image = doc.blocks.whereType<DocxImage>().single;
      expect(image.bytes, tinyPng);
      expect(image.fileName, 'image1.png');
      // 952500 EMU = 100px@96dpi
      expect(image.widthEmu, 952500);
      expect(doc.imageCount, 1);

      final idx = doc.blocks.indexOf(image);
      expect(idx, greaterThan(0));
      final after = doc.blocks[idx + 1];
      expect(after, isA<DocxParagraph>());
      expect(_paragraphText(after as DocxParagraph), 'Đoạn sau ảnh');
    });

    test('Header/footer phần đầu đọc từ part phụ', () {
      expect(doc.headerParagraphs, hasLength(1));
      expect(_paragraphText(doc.headerParagraphs.single),
          'Trang: Tài liệu thử');
      expect(doc.footerParagraphs, hasLength(1));
      expect(_paragraphText(doc.footerParagraphs.single), '© In4Up');
    });
  });

  group('DocxRichParser — file hỏng / không hỗ trợ', () {
    test('rỗng → empty', () {
      expect(
        () => DocxRichParser.parse(const <int>[]),
        throwsA(_issue(DocxIssue.empty)),
      );
    });

    test('không phải ZIP → notDocx', () {
      expect(
        () => DocxRichParser.parse(<int>[1, 2, 3, 4, 5]),
        throwsA(_issue(DocxIssue.notDocx)),
      );
    });

    test('ZIP thiếu document.xml → corrupt', () {
      expect(
        () => DocxRichParser.parse(corruptZipDocx()),
        throwsA(_issue(DocxIssue.corrupt)),
      );
    });

    test('.doc OLE cũ → legacyDoc (không giả vờ đọc được)', () {
      expect(
        () => DocxRichParser.parse(legacyOleDoc()),
        throwsA(_issue(DocxIssue.legacyDoc)),
      );
    });

    test('.docx đặt mật khẩu (OLE EncryptedPackage) → encrypted', () {
      expect(
        () => DocxRichParser.parse(encryptedOleDoc()),
        throwsA(_issue(DocxIssue.encrypted)),
      );
    });
  });

  group('DocxRichParser — đo hiệu năng (bằng chứng CI)', () {
    test('400 đoạn trộn: số khối đúng + thời gian in vào log', () {
      final bytes = complexDocx(paragraphs: 400);
      final sw = Stopwatch()..start();
      final doc = DocxRichParser.parse(bytes);
      sw.stop();

      final blockCount =
          doc.blocks.whereType<DocxParagraph>().length;
      // ignore: avoid_print
      print(
        '[WORD-READ-EXPORT-001] complexDocx: ${bytes.length} bytes ZIP → '
        '${doc.blocks.length} khối ($blockCount đoạn), '
        'parse ${sw.elapsedMilliseconds} ms, '
        'plainText ${doc.plainText.length} ký tự',
      );

      expect(blockCount, 400);
      expect(doc.plainText, contains('Chương 0'));
      // Trần rộng để bắt suy giảm cấp độ (máy CI khác nhau) — không hứa
      // số cụ thể, chỉ chặn regression rõ rệt.
      expect(
        sw.elapsedMilliseconds,
        lessThan(5000),
        reason: 'phân tích 400 đoạn phải dưới 5 giây',
      );
    });

    test('Tài liệu lớn không vượt trần file của parser', () {
      // Kiểm ngưỡng tooLarge bằng cách giả lập bytes > trần (không tạo
      // file 80MB trong test).
      final oversized = List<int>.filled(
        DocxRichParser.maxFileBytes + 1,
        0,
      );
      expect(
        () => DocxRichParser.parse(oversized),
        throwsA(_issue(DocxIssue.tooLarge)),
      );
    });
  });
}

Matcher _issue(DocxIssue issue) => isA<DocxException>()
    .having((e) => e.issue, 'issue', issue);

String _allText(DocxDocument doc) {
  final buf = StringBuffer();
  void walk(List<DocxBlock> blocks) {
    for (final b in blocks) {
      switch (b) {
        case DocxParagraph():
          buf.write(b.runs.map((r) => r.text).join());
          buf.write('\n');
        case DocxTable():
          for (final row in b.rows) {
            for (final cell in row.cells) {
              walk(cell.blocks);
            }
          }
        case DocxImage():
          break;
      }
    }
  }

  walk(doc.blocks);
  return buf.toString();
}

String _paragraphText(DocxParagraph p) => p.runs.map((r) => r.text).join();

String _cellText(DocxCell cell) {
  final buf = StringBuffer();
  for (final b in cell.blocks) {
    if (b is DocxParagraph) buf.write(_paragraphText(b));
  }
  return buf.toString();
}

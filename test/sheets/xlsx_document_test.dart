// test/sheets/xlsx_document_test.dart
//
// PLAN-065 Phase 2 lát S4 — test thuần của reader `.xlsx` (đường đọc lưới).
// Chạy KHÔNG cần pack engine (không FFI, không dart:io ở tầng reader), nên
// nằm ở lane hồi quy `plan065_tests.yml` chứ không chờ lane corpus.
//
// Nội dung đo: đúng những gì nghiệm thu lát yêu cầu — fixture dựng trong code
// có công thức + ô text/số + marker; kích thước lưới kỳ vọng; GIÁ TRỊ Ô CÔNG
// THỨC (cache) đúng; marker có trong văn bản trích bảng; tìm kiếm ra địa chỉ
// ô; khuôn trích bảng cố định (mỗi hàng một dòng, ô nối TAB).

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/sheets/services/xlsx_document.dart';
import 'package:in4up/features/sheets/services/xlsx_grid_opener.dart';

import '../great_library/fixtures/b23_xlsx_fixture.dart';

const String _ns = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';

/// Fixture biên: rich text runs, inline string, boolean, lỗi, kết quả chuỗi
/// của công thức, cache '100.0', thực thể + `&#10;` (wrap text), hàng/cột
/// thưa, và một ô vượt trần cột để đo cờ `truncated`.
Uint8List _buildEdgeFixture() {
  const sheetXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<worksheet xmlns="$_ns"><sheetData>'
      '<row r="1">'
      '<c r="A1" t="s"><v>0</v></c>'
      '<c r="B1" t="inlineStr"><is><r><t>Inlined</t></r></is></c>'
      '<c r="C1" t="b"><v>1</v></c>'
      '<c r="D1" t="e"><v>#DIV/0!</v></c>'
      '<c r="E1" t="str"><v>Ket qua chu</v></c>'
      '<c r="KA1"><v>1</v></c>'
      '</row>'
      '<row r="2"><c r="A2"><v>100.0</v></c></row>'
      '<row r="10"><c r="J10" t="s"><v>1</v></c></row>'
      '</sheetData></worksheet>';
  const strings =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<sst xmlns="$_ns" count="2" uniqueCount="2">'
      '<si><r><t>Alpha</t></r><r><t>-Beta</t></r></si>'
      '<si><t>Ca&amp;fe&#10;dong hai</t></si>'
      '</sst>';
  const workbook =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="$_ns"><sheets>'
      '<sheet name="Edge" sheetId="1"/>'
      '</sheets></workbook>';
  return _zip(<String, String>{
    '[Content_Types].xml': '<Types/>',
    'xl/workbook.xml': workbook,
    'xl/sharedStrings.xml': strings,
    'xl/worksheets/sheet1.xml': sheetXml,
  });
}

/// Gói zip tối đa một workbook (chỉ có [Content_Types].xml) — không có
/// workbook.xml ⇒ reader phải báo "không đọc được" thay vì ném.
Uint8List _buildHeadlessZip() => _zip(<String, String>{
      '[Content_Types].xml': '<Types/>',
      'xl/worksheets/sheet1.xml': '<worksheet xmlns="$_ns"/>',
    });

Uint8List _zip(Map<String, String> entries) {
  final archive = Archive();
  entries.forEach((name, xml) {
    final bytes = utf8.encode(xml);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  });
  // archive 4.x trả List<int> — bọc thành Uint8List cho chữ ký fixture/reader.
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  group('S4 reader .xlsx — fixture B23 dựng trong code', () {
    late XlsxDocument doc;
    late XlsxSheet numbers;
    late XlsxSheet notes;

    setUp(() {
      final bytes = buildB23XlsxFixture();
      final decoded =
          XlsxDocument.decode(bytes, path: '/tmp/in4up_b23_fixture.xlsx');
      expect(decoded, isNotNull, reason: 'B23: engine Dart phải mở được fixture');
      doc = decoded!;
      numbers = doc.sheets.first;
      notes = doc.sheets[1];
    });

    test('mở được, đủ 2 sheet đúng tên theo thứ tự tab', () {
      expect(doc.name, 'in4up_b23_fixture.xlsx');
      expect(doc.sourcePath, '/tmp/in4up_b23_fixture.xlsx');
      expect(doc.sheets.map((s) => s.name).toList(), <String>[
        'Numbers',
        'Notes',
      ]);
      expect(doc.firstUsableSheet?.name, 'Numbers');
      expect(doc.isEmpty, isFalse);
    });

    test('kích thước lưới đúng kỳ vọng', () {
      expect(numbers.rows, 4, reason: 'Numbers 4 hàng');
      expect(numbers.cols, 3, reason: 'Numbers 3 cột');
      expect(notes.rows, 2, reason: 'Notes 2 hàng');
      expect(notes.cols, 2, reason: 'Notes 2 cột');
      expect(numbers.truncated, isFalse);
    });

    test('ô text/số đọc đúng, ô công thức đọc được GIÁ TRỊ CACHE', () {
      expect(numbers.textAt(0, 0), 'Mon hoc');
      expect(numbers.textAt(0, 2), 'Ty le');
      expect(numbers.textAt(1, 0), 'Markov');
      expect(numbers.textAt(1, 1), '40');
      // Công thức: chữ hiển thị là cache, không phải chuỗi '='.
      expect(numbers.textAt(1, 2), '0.4');
      expect(numbers.textAt(2, 2), '0.6');
      expect(numbers.textAt(3, 1), '100', reason: 'B4 = SUM(B2:B3) cache');
      expect(numbers.textAt(3, 2), '1', reason: 'C4 = SUM(C2:C3) cache');
      final b4 = numbers.cellAt(3, 1);
      expect(b4, isNotNull);
      expect(b4!.formula, 'SUM(B2:B3)', reason: 'OOXML lưu công thức không dấu =');
      expect(b4.formulaDisplay, '=SUM(B2:B3)');
      expect(b4.hasFormula, isTrue);
      expect(numbers.cellAt(0, 0)!.hasFormula, isFalse);
      expect(numbers.cellAt(0, 0)!.formulaDisplay, '');
    });

    test('địa chỉ ô kiểu A1 + locator dạng sheet!ô', () {
      expect(xlsxColumnLabel(0), 'A');
      expect(xlsxColumnLabel(25), 'Z');
      expect(xlsxColumnLabel(26), 'AA');
      expect(xlsxColumnLabel(27), 'AB');
      expect(xlsxColumnLabel(51), 'AZ');
      expect(xlsxColumnLabel(52), 'BA');
      expect(xlsxColumnLabel(701), 'ZZ');
      expect(xlsxCellAddress(0, 0), 'A1');
      expect(xlsxCellAddress(9, 26), 'AA10');
      expect(numbers.addressAt(3, 1), 'B4');
      expect(numbers.qualifiedAddress(3, 0), 'Numbers!A4');
      expect(notes.qualifiedAddress(1, 1), 'Notes!B2');
    });

    test('tìm kiếm ra ô khớp theo thứ tự đọc, có địa chỉ', () {
      final hits = numbers.find(kB23Marker);
      expect(hits, hasLength(1));
      expect(hits.single.address, 'A4');
      expect(hits.single.row, 3);
      expect(hits.single.col, 0);
      // Không phân biệt hoa thường theo mặc định.
      expect(numbers.find('marker').single.address, 'A4');
      expect(numbers.find('MARKOV').single.address, 'A2');
      expect(numbers.find('IN4UPMARKER', caseSensitive: true), hasLength(1));
      expect(numbers.find('khong co chu nay'), isEmpty);
      expect(numbers.find('   '), isEmpty, reason: 'query khoảng trắng = không tìm');
      expect(notes.find('IN4UP').single.address, 'A2');
    });

    test('trích bảng: mỗi hàng một dòng, ô nối TAB, đúng 3 cột', () {
      final tsv = numbers.tableText();
      expect(tsv, kB23NumbersTsv);
      expect(tsv.split('\n'), hasLength(4), reason: 'mỗi hàng đúng một dòng');
      for (final line in tsv.split('\n')) {
        expect(line.split('\t'), hasLength(3), reason: 'đúng số cột');
      }
      expect(tsv, contains(kB23Marker), reason: 'marker có trong text trích bảng');
      expect(
        numbers.tableText(row0: 1, rowCount: 2),
        'Markov\t40\t0.4\nCabin\t60\t0.6',
      );
      expect(notes.tableText(), 'Ghi chu\tDo dai\nIN4UP o A2\t10');
      expect(XlsxSheet.empty.tableText(), '');
      expect(XlsxSheet.empty.isEmpty, isTrue);
    });
  });

  group('S4 reader .xlsx — biên định dạng', () {
    test('rich runs, inline, boolean, lỗi, cache thập phân, thưa, vượt trần', () {
      final doc = XlsxDocument.decode(_buildEdgeFixture());
      expect(doc, isNotNull);
      final sheet = doc!.sheets.single;
      expect(sheet.name, 'Edge');
      // sharedStrings dạng run nối lại.
      expect(sheet.textAt(0, 0), 'Alpha-Beta');
      expect(sheet.textAt(0, 1), 'Inlined');
      expect(sheet.textAt(0, 2), 'TRUE');
      expect(sheet.textAt(0, 3), '#DIV/0!');
      expect(sheet.textAt(0, 4), 'Ket qua chu');
      expect(sheet.textAt(1, 0), '100', reason: "cache '100.0' hiện 100");
      // Hàng/cột thưa: hàng 10 và cột J tồn tại → lưới 10×10.
      expect(sheet.rows, 10);
      expect(sheet.cols, 10);
      expect(sheet.textAt(9, 9), 'Ca&fe dong hai', reason: 'thực thể + &#10; quy về một dòng');
      // Ô ở cột KA (287) vượt trần ⇒ bỏ và báo truncated, không nong lưới.
      expect(sheet.truncated, isTrue);
      expect(sheet.cols, 10, reason: 'ô vượt trần không được nong số cột');
    });

    test('zip rác / thiếu workbook.xml ⇒ null, không ném', () {
      expect(
        XlsxDocument.decode(Uint8List.fromList(utf8.encode('khong phai zip'))),
        isNull,
      );
      expect(XlsxDocument.decode(_buildHeadlessZip()), isNull);
      expect(XlsxDocument.decode(Uint8List(0)), isNull);
    });

    test('opener chặn path tương đối (kỷ luật path tuyệt đối, INV-2)', () async {
      await expectLater(
        openXlsxGridDocument('book.xlsx'),
        throwsArgumentError,
      );
    });
  });
}

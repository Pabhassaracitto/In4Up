// test/great_library/fixtures/b23_xlsx_fixture.dart
//
// Fixture `.xlsx` dựng trong code cho PLAN-065 Phase 2 lát S4 (burn-in B23 +
// test adapter lưới). Khuôn giống fixture PDF/B22 đã có: gói OOXML tối thiểu
// tự dựng, không phụ thuộc file nhị phân commit kèm repo.
//
// Ba điều fixture này chứng minh (số đo spike
// docs/plans/PLAN-065-S4-spike-xlsx.md §1):
//  * Ô chuỗi đi qua `xl/sharedStrings.xml` (chỉ số trong `<v>`, `t="s"`).
//  * Ô CÔNG THỨC phải ghi `<f>` KHÔNG dấu `=` và kèm GIÁ TRỊ CACHE `<v>`;
//    thiếu cache thì bộ đọc chỉ thấy ô trống.
//  * Kích thước lưới kỳ vọng đo được: "Numbers" 4 hàng × 3 cột,
//    "Notes" 2 hàng × 2 cột.

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Marker duy nhất, nằm ở ô A4 của sheet "Numbers".
const String kB23Marker = 'IN4UPMARKER';

/// Văn bản trích bảng "Numbers" theo khuôn cố định của lát S4: mỗi hàng một
/// dòng, ô nối bằng TAB, đúng 3 cột.
const String kB23NumbersTsv =
    'Mon hoc\tSo cau\tTy le\n'
    'Markov\t40\t0.4\n'
    'Cabin\t60\t0.6\n'
    '$kB23Marker\t100\t1';

const String _ns =
    'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const String _rNs =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const String _pkgNs =
    'http://schemas.openxmlformats.org/package/2006/relationships';

/// Bảng "Numbers": A1:C4, trong đó C2/C3/B4/C4 là công thức kèm cache.
const List<List<String>> kB23SharedStrings = <List<String>>[
  <String>['Mon hoc', 'So cau', 'Ty le', 'Markov', 'Cabin', kB23Marker,
      'Ghi chu', 'Do dai', 'IN4UP o A2'],
];

/// Một ô: chuỗi theo chỉ số sharedStrings (`s<n>`), số trần (`n:<value>`),
/// hoặc công thức kèm cache (`f:<công thức>|<cache>`).
typedef _Cell = String;

String _s(int index) => 's$index';
String _n(String value) => 'n:$value';
String _f(String formula, String cached) => 'f:$formula|$cached';

/// Gói OOXML `.xlsx` tối thiểu: 2 sheet, chuỗi qua sharedStrings, công thức
/// có giá trị cache, styles.xml tối thiểu cho bộ đọc dung hoà như file thật.
Uint8List buildB23XlsxFixture() {
  final strings = kB23SharedStrings.single;
  final sheet1 = <List<_Cell>>[
    <_Cell>[_s(0), _s(1), _s(2)],
    <_Cell>[_s(3), _n('40'), _f('B2/100', '0.4')],
    <_Cell>[_s(4), _n('60'), _f('B3/100', '0.6')],
    <_Cell>[_s(5), _f('SUM(B2:B3)', '100'), _f('SUM(C2:C3)', '1')],
  ];
  final sheet2 = <List<_Cell>>[
    <_Cell>[_s(6), _s(7)],
    <_Cell>[_s(8), _f('LEN(A2)', '10')],
  ];

  final files = <String, String>{
    '[Content_Types].xml':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
        '<Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
        '<Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        '</Types>',
    '_rels/.rels':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="$_pkgNs">'
        '<Relationship Id="rId1" Type="$_rNs/officeDocument" Target="xl/workbook.xml"/>'
        '</Relationships>',
    'xl/workbook.xml':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<workbook xmlns="$_ns" xmlns:r="$_rNs">'
        '<sheets>'
        '<sheet name="Numbers" sheetId="1" r:id="rId1"/>'
        '<sheet name="Notes" sheetId="2" r:id="rId2"/>'
        '</sheets></workbook>',
    'xl/_rels/workbook.xml.rels':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="$_pkgNs">'
        '<Relationship Id="rId1" Type="$_rNs/worksheet" Target="worksheets/sheet1.xml"/>'
        '<Relationship Id="rId2" Type="$_rNs/worksheet" Target="worksheets/sheet2.xml"/>'
        '<Relationship Id="rId3" Type="$_rNs/sharedStrings" Target="sharedStrings.xml"/>'
        '<Relationship Id="rId4" Type="$_rNs/styles" Target="styles.xml"/>'
        '</Relationships>',
    'xl/sharedStrings.xml':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<sst xmlns="$_ns" count="${strings.length}" uniqueCount="${strings.length}">'
        '${strings.map((s) => '<si><t>$s</t></si>').join()}'
        '</sst>',
    'xl/styles.xml':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<styleSheet xmlns="$_ns">'
        '<fonts count="1"><font><sz val="11"/><name val="Calibri"/></font></fonts>'
        '<fills count="2"><fill><patternFill patternType="none"/></fill>'
        '<fill><patternFill patternType="gray125"/></fill></fills>'
        '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
        '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
        '<cellXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/></cellXfs>'
        '</styleSheet>',
    'xl/worksheets/sheet1.xml': _sheetXml(sheet1),
    'xl/worksheets/sheet2.xml': _sheetXml(sheet2),
  };

  final archive = Archive();
  files.forEach((name, xml) {
    final bytes = utf8.encode(xml);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  });
  // archive 4.x trả List<int> — bọc thành Uint8List cho chữ ký fixture/reader.
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

/// Dựng `<worksheet>` từ bảng ô `_Cell` (xem `_s`/`_n`/`_f`).
String _sheetXml(List<List<_Cell>> rows) {
  final buffer = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<worksheet xmlns="$_ns"><sheetData>');
  for (var r = 0; r < rows.length; r++) {
    buffer.write('<row r="${r + 1}">');
    for (var c = 0; c < rows[r].length; c++) {
      buffer.write(_cellXml(_columnLabel(c) + '${r + 1}', rows[r][c]));
    }
    buffer.write('</row>');
  }
  buffer.write('</sheetData></worksheet>');
  return buffer.toString();
}

String _cellXml(String ref, _Cell cell) {
  if (cell.startsWith('s')) {
    return '<c r="$ref" t="s"><v>${cell.substring(1)}</v></c>';
  }
  if (cell.startsWith('n:')) {
    return '<c r="$ref"><v>${cell.substring(2)}</v></c>';
  }
  final parts = cell.substring(2).split('|');
  // OOXML lưu công thức KHÔNG có dấu `=`; cache là `<v>` ngay sau `<f>`.
  return '<c r="$ref"><f>${parts.first}</f><v>${parts.last}</v></c>';
}

String _columnLabel(int col) {
  var n = col + 1;
  final letters = <String>[];
  while (n > 0) {
    final rem = (n - 1) % 26;
    letters.insert(0, String.fromCharCode(65 + rem));
    n = (n - 1) ~/ 26;
  }
  return letters.join();
}

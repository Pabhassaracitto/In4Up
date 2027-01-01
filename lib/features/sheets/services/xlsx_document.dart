// lib/features/sheets/services/xlsx_document.dart
//
// PLAN-065 Phase 2 lát S4 — reader `.xlsx` CHỈ-ĐỌC thuần Dart cho lưới.
//
// Vì sao đọc bằng Dart mà không qua Document Engine — số đo spike ở
// `docs/plans/PLAN-065-S4-spike-xlsx.md`: shim `in4up-doc-ffi` chỉ export
// 21 hàm C-ABI và KHÔNG hàm nào trong 11 hàm `sheet_*` của `MobileSession`
// (chúng là uniffi record/function, không có trong C-ABI);
// `page_plain_text`/`reading_blocks`/`find_in_page` của `SheetBook` trả rỗng
// (`page_text()` = `PageText::default()`), `render_page` chỉ là thumbnail
// "cell fills and grid lines", và bảng 155 tool headless không có tool sheet
// nào. Mở ô qua engine ⇒ sửa Rust (INV-1) hoặc nới cổng tool (INV-3).
// Reader này là đường đọc duy nhất của lát, và nó KHÔNG có API ghi nào.
//
// Kỷ luật của lát:
//  * CHỈ-ĐỌC tuyệt đối: không hàm ghi, không hàm sửa, không lối nào để nhập
//    lại ô — kể cả ô công thức (chỉ hiển thị công thức).
//  * Ô công thức lấy GIÁ TRỊ CACHE mà file đã lưu (`<v>` đứng cạnh `<f>`);
//    tầng Dart không có GridCraft nên không tính lại công thức. Giới hạn này
//    ghi trong báo cáo lát.
//  * Văn bản trích bảng có ĐỊNH DẠNG CỐ ĐỊNH: mỗi hàng một dòng, ô nối bằng
//    TAB, đúng số cột của vùng dùng — để đi vào đường đọc/chép sẵn có.
//  * Không FFI, không dart:io ⇒ test thuần chạy không cần pack engine.
//  * Bỏ qua có chủ đích (ghi nợ trong báo cáo lát): number format ⇒ ô ngày
//    hiện số serial; style/màu/data bar; ô gộp chỉ lấy ô góc trên-trái.
//    Lưới lát này là lưới dữ liệu, không phải bản in.

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Trần hàng/cột một bảng được nạp. Lưới chỉ-đọc trên điện thoại không cần
/// hơn; nhờ đó chi phí phân tích tỉ lệ với vùng dùng chứ không theo kích
/// thước file. Vượt trần ⇒ [XlsxSheet.truncated] và UI nói rõ.
const int kXlsxMaxRows = 20000;
const int kXlsxMaxCols = 256;

/// Số kết quả tìm tối đa một lần gọi (lưới lớn không được quét vô hạn).
const int kXlsxMaxFindHits = 500;

/// Ký tự tên cột theo Excel: 0 → `A`, 25 → `Z`, 26 → `AA`.
String xlsxColumnLabel(int col) {
  var n = col + 1;
  final letters = <String>[];
  while (n > 0) {
    final rem = (n - 1) % 26;
    letters.insert(0, String.fromCharCode(65 + rem));
    n = (n - 1) ~/ 26;
  }
  return letters.join();
}

/// Địa chỉ ô kiểu A1 từ hàng/cột 0-based — `xlsxCellAddress(3, 1)` = `B4`.
String xlsxCellAddress(int row, int col) =>
    '${xlsxColumnLabel(col)}${row + 1}';

/// Một ô của lưới. [text] là chữ người dùng thấy (kể cả kết quả cache của
/// công thức); [formula] là công thức gốc KHÔNG dấu `=` (OOXML lưu vậy),
/// null khi ô không có công thức.
class XlsxCell {
  const XlsxCell({
    required this.row,
    required this.col,
    required this.text,
    this.formula,
  });

  final int row;
  final int col;
  final String text;
  final String? formula;

  bool get hasFormula => formula != null && formula!.isNotEmpty;

  /// Công thức hiển thị kiểu thanh công thức: `=SUM(B2:B3)`.
  String get formulaDisplay => hasFormula ? '=$formula' : '';

  String get address => xlsxCellAddress(row, col);

  @override
  String toString() => '$address=$text${hasFormula ? ' <$formula>' : ''}';
}

/// Một worksheet đã nạp, cắt về vùng dùng.
class XlsxSheet {
  const XlsxSheet({
    required this.name,
    required this.rows,
    required this.cols,
    required this.cells,
    this.truncated = false,
  });

  /// Bảng trống: không hàng, không cột.
  static const XlsxSheet empty =
      XlsxSheet(name: '', rows: 0, cols: 0, cells: <int, Map<int, XlsxCell>>{});

  final String name;

  /// Số hàng/cột của VÙNG DÙNG (1..rows) — cùng ngữ nghĩa
  /// `SheetInfo.rows`/`cols` phía engine.
  final int rows;
  final int cols;

  /// Ô theo hàng → cột (0-based), chỉ chứa ô có chữ hoặc có công thức.
  final Map<int, Map<int, XlsxCell>> cells;

  /// Vùng dùng vượt trần nạp ⇒ lưới và [tableText] chỉ tới hàng/cột đã nạp.
  final bool truncated;

  bool get isEmpty => rows == 0 || cols == 0;

  XlsxCell? cellAt(int row, int col) => cells[row]?[col];

  /// Chữ của ô [row],[col] (0-based); rỗng khi ô trống.
  String textAt(int row, int col) => cellAt(row, col)?.text ?? '';

  String addressAt(int row, int col) => xlsxCellAddress(row, col);

  /// Địa chỉ kèm tên sheet cho dòng vị trí trên màn: `Numbers!B4`.
  String qualifiedAddress(int row, int col) =>
      '$name!${xlsxCellAddress(row, col)}';

  /// Tìm trong lưới theo chữ hiển thị, theo THỨ TỰ ĐỌC (hàng rồi cột).
  /// Mặc định không phân biệt hoa thường; trả tối đa [kXlsxMaxFindHits] ô.
  List<XlsxCell> find(
    String query, {
    bool caseSensitive = false,
    int limit = kXlsxMaxFindHits,
  }) {
    final needle = caseSensitive ? query : query.toLowerCase();
    if (needle.trim().isEmpty) return const <XlsxCell>[];
    final hits = <XlsxCell>[];
    for (var row = 0; row < rows; row++) {
      final line = cells[row];
      if (line == null) continue;
      for (var col = 0; col < cols; col++) {
        final cell = line[col];
        if (cell == null) continue;
        final hay = caseSensitive ? cell.text : cell.text.toLowerCase();
        if (hay.contains(needle)) hits.add(cell);
        if (hits.length >= limit) return hits;
      }
    }
    return hits;
  }

  /// Định dạng văn bản học CỐ ĐỊNH: mỗi hàng một dòng, các ô nối bằng TAB,
  /// đúng [cols] cột (ô trống thành chuỗi rỗng giữa hai TAB). Chỉ tới vùng
  /// đã nạp — xem [truncated].
  String tableText({int row0 = 0, int? rowCount}) {
    if (isEmpty) return '';
    final start = row0.clamp(0, rows);
    final end = (start + (rowCount ?? rows - start)).clamp(start, rows);
    final buffer = StringBuffer();
    for (var row = start; row < end; row++) {
      final line = cells[row];
      for (var col = 0; col < cols; col++) {
        if (col > 0) buffer.write('\t');
        final cell = line?[col];
        if (cell != null) buffer.write(cell.text);
      }
      if (row < end - 1) buffer.write('\n');
    }
    return buffer.toString();
  }
}

/// Một workbook `.xlsx` đã đọc — chỉ-đọc, không giữ file handle.
class XlsxDocument {
  const XlsxDocument({
    required this.name,
    required this.sheets,
    this.sourcePath,
  });

  /// Tên file (như engine gọi tài liệu lúc mở).
  final String name;
  final String? sourcePath;
  final List<XlsxSheet> sheets;

  bool get isEmpty => sheets.every((sheet) => sheet.isEmpty);

  /// Sheet đầu có nội dung, nếu không thì sheet đầu, null khi trống.
  XlsxSheet? get firstUsableSheet {
    for (final sheet in sheets) {
      if (!sheet.isEmpty) return sheet;
    }
    return sheets.isEmpty ? null : sheets.first;
  }

  /// Đọc workbook từ bytes của gói OOXML `.xlsx`.
  ///
  /// Trả null khi không phải zip hợp lệ, không có worksheet nào đọc được,
  /// hoặc không có `xl/workbook.xml` — tầng gọi hiện trạng thái "không đọc
  /// được", không ném. Workbook mở được nhưng bảng trống ⇒ document có sheet
  /// rỗng (đúng nghĩa "mở được, bảng trống").
  static XlsxDocument? decode(Uint8List bytes, {String? path}) {
    try {
      return _decode(bytes, path);
    } catch (_) {
      // Zip/XML hỏng bất ngờ (file cắt đôi, phần mã hoá) ⇒ coi như không đọc
      // được, thay vì nổ ở UI.
      return null;
    }
  }

  static XlsxDocument? _decode(Uint8List bytes, String? path) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final parts = <String, String>{};
    for (final file in archive.files) {
      final name = file.name;
      if (!name.endsWith('.xml') && !name.endsWith('.rels')) continue;
      if (!name.toLowerCase().startsWith('xl/')) continue;
      try {
        parts[name] =
            utf8.decode(file.content as List<int>, allowMalformed: true);
      } catch (_) {
        // Phần đọc không được: bỏ, sheet nào còn đọc thì vẫn hiện.
      }
    }
    if (parts.isEmpty) return null;

    final specs =
        _parseWorkbook(parts['xl/workbook.xml'], parts['xl/_rels/workbook.xml.rels']);
    if (specs == null || specs.isEmpty) return null;

    final shared = _parseSharedStrings(parts['xl/sharedStrings.xml']);
    final sheets = <XlsxSheet>[];
    for (final spec in specs) {
      final xml = parts[spec.partPath];
      if (xml == null) continue;
      sheets.add(_parseSheet(spec.name, xml, shared));
    }
    if (sheets.isEmpty) return null;

    final name = path == null
        ? 'workbook.xlsx'
        : path.substring(path.lastIndexOf(RegExp(r'[/\\]')) + 1);
    return XlsxDocument(name: name, sheets: sheets, sourcePath: path);
  }
}

// ---------------------------------------------------------------------------
// Phân tích OOXML — đúng hồ sơ đã kiểm bằng fixture trong spike, không đoán
// ---------------------------------------------------------------------------

class _SheetSpec {
  const _SheetSpec(this.name, this.partPath);
  final String name;
  final String partPath;
}

/// `xl/workbook.xml` + rels của nó ⇒ tên sheet theo thứ tự tab và đường dẫn
/// phần worksheet trong gói.
List<_SheetSpec>? _parseWorkbook(String? workbookXml, String? relsXml) {
  if (workbookXml == null) return null;
  final rels = <String, String>{};
  if (relsXml != null) {
    for (final tag in _tags(relsXml, 'Relationship')) {
      final id = tag.attrs['Id'];
      final target = tag.attrs['Target'];
      if (id == null || target == null) continue;
      rels[id] = _resolvePart(target);
    }
  }

  final specs = <_SheetSpec>[];
  for (final tag in _tags(workbookXml, 'sheet')) {
    final name = tag.attrs['name'] ?? '';
    final relId = tag.attrs['r:id'] ?? tag.attrs['id'];
    // Không có rels (gói tối thiểu): đoán phần theo sheetId; sheet nào không
    // có phần tương ứng sẽ bị bỏ ở vòng gọi _parseSheet.
    final path = relId == null
        ? 'xl/worksheets/sheet${tag.attrs['sheetId'] ?? ''}.xml'
        : rels[relId] ?? 'xl/worksheets/sheet${tag.attrs['sheetId'] ?? ''}.xml';
    specs.add(_SheetSpec(name, path));
  }
  return specs;
}

/// `Target` trong rels tương đối với thư mục phần cha (`xl/`) hoặc tuyệt đối
/// trong gói (`/xl/...`) — chuẩn hoá về khoá tra trong [parts].
String _resolvePart(String target) {
  var t = target.replaceAll('\\', '/');
  if (t.startsWith('/')) t = t.substring(1);
  if (!t.startsWith('xl/')) t = 'xl/$t';
  while (t.contains('../')) {
    t = t.replaceAll('../', '');
  }
  return t;
}

/// `xl/sharedStrings.xml` ⇒ chuỗi theo đúng chỉ số `<v>`. Một `<si>` có thể
/// là `<t>` trần hoặc nhiều run `<r><t>` (rich text) — nối lại thành một
/// chuỗi hiển thị.
List<String> _parseSharedStrings(String? xml) {
  if (xml == null) return const <String>[];
  final out = <String>[];
  for (final si in _tags(xml, 'si')) {
    out.add(_flatten(_joinText(si.xml)));
  }
  return out;
}

/// Một worksheet ⇒ [XlsxSheet]. Chỉ đọc `<row r>` / `<c r t>` / `<v>` /
/// `<f>` / `<is>`; kiểu dáng (màu, font, border, data bar) bỏ qua có chủ
/// đích — lát này là lưới dữ liệu chỉ-đọc, không phải bản in.
XlsxSheet _parseSheet(String name, String xml, List<String> shared) {
  final cells = <int, Map<int, XlsxCell>>{};
  var maxRow = 0;
  var maxCol = 0;
  var truncated = false;

  var rowIndex = 0;
  for (final rowTag in _tags(xml, 'row')) {
    rowIndex = int.tryParse(rowTag.attrs['r'] ?? '') ?? (rowIndex + 1);
    if (rowIndex < 1) continue;
    if (rowIndex > kXlsxMaxRows) {
      truncated = true;
      continue;
    }
    final row = rowIndex - 1;
    for (final cellTag in _tags(rowTag.xml, 'c')) {
      final ref = _cellRef(cellTag.attrs['r']);
      final col = ref?.col ?? _nextFreeCol(cells, row);
      if (col > kXlsxMaxCols) {
        truncated = true;
        continue;
      }
      final type = cellTag.attrs['t'];
      final value = _firstText(cellTag.xml, 'v');
      final formula = _formulaOf(cellTag.xml);
      final text = _flatten(_cellText(
        type: type,
        value: value,
        inline: type == 'inlineStr' ? _joinText(cellTag.xml) : null,
        shared: shared,
      ));
      if (text.isEmpty && formula == null) continue;
      cells.putIfAbsent(row, () => <int, XlsxCell>{})[col] = XlsxCell(
        row: row,
        col: col,
        text: text,
        formula: formula,
      );
      if (row + 1 > maxRow) maxRow = row + 1;
      if (col + 1 > maxCol) maxCol = col + 1;
    }
  }
  return XlsxSheet(
    name: name,
    rows: maxRow,
    cols: maxCol,
    cells: cells,
    truncated: truncated,
  );
}

String _cellText({
  required String? type,
  required String? value,
  required String? inline,
  required List<String> shared,
}) {
  switch (type) {
    case 's':
      final index = int.tryParse(value ?? '');
      if (index == null || index < 0 || index >= shared.length) return '';
      return shared[index];
    case 'inlineStr':
      return inline ?? '';
    case 'str': // kết quả chuỗi của công thức
    case 'e': // lỗi #DIV/0! — hiện nguyên mã lỗi như Excel
      return value ?? '';
    case 'b':
      return value == '1' ? 'TRUE' : 'FALSE';
    default:
      final raw = value ?? '';
      return raw.isEmpty ? '' : _numberText(raw);
  }
}

/// Số nguyên hiện `100` chứ không `100.0`; số lẻ giữ đúng dạng cache.
String _numberText(String raw) {
  final value = double.tryParse(raw);
  if (value == null) return raw;
  if (value.isFinite && value == value.roundToDouble() && value.abs() < 1e15) {
    return value.toInt().toString();
  }
  return value.toString();
}

/// Công thức của ô: chữ trong `<f>` (OOXML không lưu dấu `=`). Công thức dùng
/// chung `<f t="shared" si="n"/>` không có chữ ⇒ coi như không có.
String? _formulaOf(String cellXml) {
  final inner = _firstTag(cellXml, 'f');
  if (inner == null) return null;
  final text = _unescape(inner.trim());
  return text.isEmpty ? null : text;
}

/// Hàng/cột 0-based từ địa chỉ A1; null khi ref thiếu/sai.
({int row, int col})? _cellRef(String? ref) {
  if (ref == null) return null;
  final m = RegExp(r'^([A-Za-z]+)(\d+)$').firstMatch(ref);
  if (m == null) return null;
  var col = 0;
  for (final unit in m.group(1)!.toUpperCase().codeUnits) {
    col = col * 26 + (unit - 64);
  }
  final row = int.tryParse(m.group(2)!);
  if (row == null || row < 1) return null;
  return (row: row - 1, col: col - 1);
}

int _nextFreeCol(Map<int, Map<int, XlsxCell>> cells, int row) {
  final line = cells[row];
  if (line == null || line.isEmpty) return 0;
  return line.keys.reduce((a, b) => a > b ? a : b) + 1;
}

// ---------------------------------------------------------------------------
// Quét thẻ XML tối thiểu
// ---------------------------------------------------------------------------

class _XmlTag {
  const _XmlTag(this.attrs, this.xml);

  /// Attribute đã giữ nguyên tên (kể cả tiền tố namespace: `r:id`).
  final Map<String, String> attrs;

  /// Nội dung giữa thẻ mở và thẻ đóng ('' với thẻ tự đóng).
  final String xml;
}

/// Liệt kê mọi `<tag …>` / `<tag …/>`. Đủ cho hồ sơ OOXML đã kiểm (row/c
/// không lồng nhau, si không lồng nhau, t không lồng nhau).
List<_XmlTag> _tags(String xml, String tag) {
  final open = RegExp('<$tag\\b([^>]*?)(/?)>', dotAll: true);
  final close = '</$tag>';
  final out = <_XmlTag>[];
  for (final match in open.allMatches(xml)) {
    final head = match.group(1) ?? '';
    final selfClosed = match.group(2) == '/';
    var inner = '';
    if (!selfClosed) {
      final end = xml.indexOf(close, match.end);
      if (end < 0) continue;
      inner = xml.substring(match.end, end);
    }
    out.add(_XmlTag(_attrsOf(head), inner));
  }
  return out;
}

/// Nội dung của thẻ [tag] đầu tiên, null khi không có.
String? _firstTag(String xml, String tag) {
  final list = _tags(xml, tag);
  return list.isEmpty ? null : list.first.xml;
}

/// Chữ của thẻ [tag] đầu tiên (dùng cho `<v>`).
String _firstText(String xml, String tag) {
  final raw = _firstTag(xml, tag);
  return raw == null ? '' : _unescape(raw.trim());
}

/// Nối chữ của mọi `<t>` trong [xml] — rich text runs của sharedStrings.
String _joinText(String xml) {
  final buffer = StringBuffer();
  for (final t in _tags(xml, 't')) {
    buffer.write(_unescape(t.xml));
  }
  return buffer.toString();
}

Map<String, String> _attrsOf(String head) {
  final attrs = <String, String>{};
  // Tên attribute cho phép cả `:` để giữ nguyên tiền tố namespace (`r:id`).
  final pattern = RegExp(
    '([A-Za-z_][-A-Za-z0-9_.:]*)\\s*=\\s*"([^"]*)"'
    '|([A-Za-z_][-A-Za-z0-9_.:]*)\\s*=\\s*\'([^\']*)\'',
  );
  for (final m in pattern.allMatches(head)) {
    final key = m.group(1) ?? m.group(3);
    final value = m.group(2) ?? m.group(4);
    if (key != null && value != null) attrs[key] = _unescape(value);
  }
  return attrs;
}

/// Giải thực thể XML (`&amp; &lt; &gt; &quot; &apos; &#10; &#xA;`).
String _unescape(String raw) {
  if (!raw.contains('&')) return raw;
  final out = StringBuffer();
  var i = 0;
  while (i < raw.length) {
    if (raw.codeUnitAt(i) != 0x26) {
      out.write(raw[i]);
      i++;
      continue;
    }
    final semi = raw.indexOf(';', i + 1);
    if (semi < 0 || semi - i > 10) {
      out.write(raw[i]);
      i++;
      continue;
    }
    final body = raw.substring(i + 1, semi);
    final named = switch (body) {
      'amp' => '&',
      'lt' => '<',
      'gt' => '>',
      'quot' => '"',
      'apos' => "'",
      _ => null,
    };
    if (named != null) {
      out.write(named);
      i = semi + 1;
      continue;
    }
    final code = body.startsWith('#x') || body.startsWith('#X')
        ? int.tryParse(body.substring(2), radix: 16)
        : (body.startsWith('#') ? int.tryParse(body.substring(1)) : null);
    if (code == null || code == 0) {
      out.write(raw[i]);
      i++;
      continue;
    }
    out.writeCharCode(code);
    i = semi + 1;
  }
  return out.toString();
}

/// Chữ nội ô không được phá khuôn "mỗi hàng một dòng, ô nối TAB" của
/// [XlsxSheet.tableText]: TAB/xuống dòng (wrap text) quy về một dấu cách.
String _flatten(String text) => text.replaceAll(RegExp(r'[\t\r\n]+'), ' ');

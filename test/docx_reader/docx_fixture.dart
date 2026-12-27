// test/docx_reader/docx_fixture.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — Tự tạo fixture `.docx` trong test:
// không cam kết file nhị phân vào repo, không cần Word thật để chạy CI.
// Nén ZIP bằng `archive` (cùng package app đang dùng).

import 'dart:convert';

import 'package:archive/archive.dart';

const String _contentTypesHead =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension="rels" '
    'ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/word/document.xml" '
    'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>';

const String _contentTypesTail = '</Types>';

const String _relsRoot =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" '
    'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
    'Target="word/document.xml"/>'
    '</Relationships>';

const String wNs =
    'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
    'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" '
    'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
    'xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture" '
    'xmlns:v="urn:schemas-microsoft-com:vml"';

/// Bọc body thành `word/document.xml` hoàn chỉnh.
String wrapDocument(String body, {String sectPr = ''}) {
  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:document $wNs>'
      '<w:body>$body$sectPr</w:body>'
      '</w:document>';
}

const Map<String, String> _partContentTypes = <String, String>{
  'word/styles.xml':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml',
  'word/numbering.xml':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.numbering+xml',
  'word/header1.xml':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml',
  'word/footer1.xml':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml',
};

/// Dựng một gói `.docx` (ZIP) từ body document + các phần XML phụ.
List<int> buildDocx({
  required String body,
  String sectPr = '',
  Map<String, String> extraParts = const {},
}) {
  final contentTypes = StringBuffer(_contentTypesHead);
  for (final name in extraParts.keys) {
    final type = _partContentTypes[name];
    if (type != null) {
      contentTypes.write('<Override PartName="/$name" ContentType="$type"/>');
    }
  }
  contentTypes.write(_contentTypesTail);

  final archive = Archive();
  void add(String name, String xml) {
    final bytes = utf8.encode(xml);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add('[Content_Types].xml', contentTypes.toString());
  add('_rels/.rels', _relsRoot);
  add('word/document.xml', wrapDocument(body, sectPr: sectPr));
  extraParts.forEach(add);

  final encoded = ZipEncoder().encode(archive);
  if (encoded == null) throw StateError('fixture-zip-failed');
  return encoded;
}

// ── Các fixture cụ thể ────────────────────────────────────────

const String stylesXml =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
    '<w:style w:type="paragraph" w:styleId="Heading1">'
    '<w:name w:val="heading 1"/></w:style>'
    '<w:style w:type="paragraph" w:styleId="Heading2">'
    '<w:name w:val="heading 2"/></w:style>'
    '</w:styles>';

const String numberingXml =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<w:numbering xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
    '<w:abstractNum w:abstractNumId="0">'
    '<w:lvl w:ilvl="0"><w:numFmt w:val="bullet"/></w:lvl>'
    '</w:abstractNum>'
    '<w:abstractNum w:abstractNumId="1">'
    '<w:lvl w:ilvl="0"><w:numFmt w:val="decimal"/></w:lvl>'
    '</w:abstractNum>'
    '<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num>'
    '<w:num w:numId="2"><w:abstractNumId w:val="1"/></w:num>'
    '</w:numbering>';

/// 1×1 PNG trong suốt — đủ để `Image.memory` decode.
final List<int> tinyPng = base64.decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8'
  'z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// Tài liệu tiếng Việt + định dạng inline + tiêu đề + list + căn + entity.
List<int> vietnameseRichDocx() {
  const body = '''
<w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:t>Tài liệu tiếng Việt — Thử nghiệm Đọc Word</w:t></w:r></w:p>
<w:p><w:r><w:rPr><w:b/></w:rPr><w:t>Đoạn đậm</w:t></w:r><w:r><w:t xml:space="preserve"> và </w:t></w:r><w:r><w:rPr><w:i/></w:rPr><w:t>nghiêng</w:t></w:r><w:r><w:t xml:space="preserve">, </w:t></w:r><w:r><w:rPr><w:u w:val="single"/></w:rPr><w:t>gạch chân</w:t></w:r><w:r><w:t xml:space="preserve">, </w:t></w:r><w:r><w:rPr><w:strike/></w:rPr><w:t>gạch ngang</w:t></w:r><w:r><w:t>.</w:t></w:r></w:p>
<w:p><w:r><w:rPr><w:color w:val="FF0000"/><w:sz w:val="32"/></w:rPr><w:t>Màu đỏ cỡ 16pt</w:t></w:r></w:p>
<w:p><w:r><w:t>dòng một</w:t></w:r><w:r><w:br/></w:r><w:r><w:t>dòng hai</w:t></w:r></w:p>
<w:p><w:r><w:t>a &amp; b &lt; c &gt; d &quot;e&quot; &#273;&#7897;</w:t></w:r></w:p>
<w:p><w:pPr><w:numPr><w:ilvl w:val="0"/><w:numId w:val="1"/></w:numPr></w:pPr><w:r><w:t>Mục bullet</w:t></w:r></w:p>
<w:p><w:pPr><w:numPr><w:ilvl w:val="0"/><w:numId w:val="2"/></w:numPr></w:pPr><w:r><w:t>Mục đánh số</w:t></w:r></w:p>
<w:p><w:pPr><w:jc w:val="center"/></w:pPr><w:r><w:t>Canh giữa</w:t></w:r></w:p>
''';
  return buildDocx(
    body: body,
    extraParts: <String, String>{
      'word/styles.xml': stylesXml,
      'word/numbering.xml': numberingXml,
    },
  );
}

/// Bảng 2×2 + ảnh nhúng (binary) + header/footer.
List<int> tableImageHeaderDocx() {
  const rels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rIdImg" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" '
      'Target="media/image1.png"/>'
      '<Relationship Id="rIdHdr" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/header" '
      'Target="header1.xml"/>'
      '<Relationship Id="rIdFtr" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer" '
      'Target="footer1.xml"/>'
      '</Relationships>';
  const headerXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:hdr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:p><w:r><w:t>Trang: Tài liệu thử</w:t></w:r></w:p>'
      '</w:hdr>';
  const footerXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:ftr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:p><w:r><w:t>© In4Up</w:t></w:r></w:p>'
      '</w:ftr>';
  const body = '''
<w:tbl>
<w:tblGrid><w:gridCol w:w="4513"/><w:gridCol w:w="4513"/></w:tblGrid>
<w:tr><w:tc><w:p><w:r><w:t>Gốc</w:t></w:r></w:p></w:tc><w:tc><w:p><w:r><w:t>Dịch</w:t></w:r></w:p></w:tc></w:tr>
<w:tr><w:tc><w:p><w:r><w:t>Xin chào</w:t></w:r></w:p></w:tc><w:tc><w:p><w:r><w:t>Hello</w:t></w:r></w:p></w:tc></w:tr>
</w:tbl>
<w:p><w:r><w:drawing><wp:inline><wp:extent cx="952500" cy="952500"/><a:graphic><a:graphicData><a:blip r:embed="rIdImg"/></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>
<w:p><w:r><w:t>Đoạn sau ảnh</w:t></w:r></w:p>
''';
  const sectPr =
      '<w:sectPr><w:headerReference w:type="default" r:id="rIdHdr"/>'
      '<w:footerReference w:type="default" r:id="rIdFtr"/></w:sectPr>';

  final archive = Archive();
  void addText(String name, String xml) {
    final bytes = utf8.encode(xml);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  addText(
    '[Content_Types].xml',
    _contentTypesHead +
        '<Override PartName="/word/header1.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml"/>'
        '<Override PartName="/word/footer1.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml"/>'
        '<Override PartName="/word/media/image1.png" ContentType="image/png"/>' +
        _contentTypesTail,
  );
  addText('_rels/.rels', _relsRoot);
  addText('word/document.xml', wrapDocument(body, sectPr: sectPr));
  addText('word/_rels/document.xml.rels', rels);
  addText('word/header1.xml', headerXml);
  addText('word/footer1.xml', footerXml);
  archive.addFile(
    ArchiveFile('word/media/image1.png', tinyPng.length, tinyPng),
  );
  final encoded = ZipEncoder().encode(archive);
  if (encoded == null) throw StateError('fixture-zip-failed');
  return encoded;
}

/// Tài liệu lớn để đo tốc độ phân tích (400 đoạn trộn).
List<int> complexDocx({int paragraphs = 400}) {
  final buf = StringBuffer();
  for (var i = 0; i < paragraphs; i++) {
    final kind = i % 4;
    if (kind == 0) {
      buf.write(
        '<w:p><w:pPr><w:pStyle w:val="Heading2"/></w:pPr>'
        '<w:r><w:t>Chương $i — Nội dung tiếng Việt có dấu</w:t></w:r></w:p>',
      );
    } else if (kind == 1) {
      buf.write(
        '<w:p>'
        '<w:r><w:rPr><w:b/></w:rPr><w:t>Đậm $i</w:t></w:r>'
        '<w:r><w:t xml:space="preserve"> văn bản thường với </w:t></w:r>'
        '<w:r><w:rPr><w:i/><w:color w:val="1F4E79"/></w:rPr>'
        '<w:t>nghiêng màu xanh</w:t></w:r>'
        '<w:r><w:t>. Câu thử nghiệm số $i.</w:t></w:r>'
        '</w:p>',
      );
    } else if (kind == 2) {
      buf.write(
        '<w:p><w:r><w:t>Đoạn $i dòng một</w:t></w:r>'
        '<w:r><w:br/></w:r>'
        '<w:r><w:t>dòng hai có xuống dòng thật</w:t></w:r></w:p>',
      );
    } else {
      buf.write(
        '<w:p><w:pPr><w:jc w:val="both"/></w:pPr>'
        '<w:r><w:t>Đoạn căn đều $i — thử nghiệm biên bản học tập '
        'với nhiều từ dài để kiểm dàn chữ trên màn hình hẹp.</w:t></w:r></w:p>',
      );
    }
  }
  return buildDocx(
    body: buf.toString(),
    extraParts: <String, String>{'word/styles.xml': stylesXml},
  );
}

/// ZIP rỗng / sai cấu trúc (không có document.xml).
List<int> corruptZipDocx() {
  final archive = Archive();
  final bytes = utf8.encode('<not-a-document/>');
  archive.addFile(ArchiveFile('random.xml', bytes.length, bytes));
  final encoded = ZipEncoder().encode(archive);
  if (encoded == null) throw StateError('fixture-zip-failed');
  return encoded;
}

/// Giả `.doc` OLE cũ (magic D0 CF 11 E0).
List<int> legacyOleDoc() {
  return <int>[
    0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1,
    ...utf8.encode('WordDocument'),
    ...List<int>.filled(64, 0),
  ];
}

/// Giả `.docx` đặt mật khẩu (OLE + EncryptedPackage).
List<int> encryptedOleDoc() {
  return <int>[
    0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1,
    ...utf8.encode('EncryptedPackage'),
    ...utf8.encode('EncryptionInfo'),
    ...List<int>.filled(64, 0),
  ];
}

// ── Fixture tấn công/bất thường cho bộ chặn ZIP (HUB 25/12) ────
//
// Ba nhóm dưới đây KHÔNG phải tài liệu hợp lệ về nội dung — chúng dựng đúng
// hình dạng tệp để kiểm bộ chặn *trước khi giải nén* và bộ giải nén *có trần*.

/// **Bom nén thật**: một `word/document.xml` gồm toàn byte lặp, nén cực cao.
///
/// `megabytes = 8` ⇒ gói vài chục KB nhưng giải nén 8 MiB (tỉ lệ ~1000×),
/// vượt trần tỉ lệ 200× của `ZipSafetyGuard` ⇒ phải bị từ chối TRƯỚC khi
/// giải nén, không cấp phát 8 MiB.
List<int> zipBombDocx({int megabytes = 8}) {
  final filler = String.fromCharCodes(
    List<int>.filled(megabytes * 1024 * 1024, 0x41),
  );
  final xml = wrapDocument('<w:p><w:r><w:t>$filler</w:t></w:r></w:p>');
  final archive = Archive();
  final xmlBytes = utf8.encode(xml);
  archive.addFile(
    ArchiveFile('word/document.xml', xmlBytes.length, xmlBytes),
  );
  final encoded = ZipEncoder().encode(archive);
  if (encoded == null) throw StateError('fixture-zip-failed');
  return encoded;
}

/// Vị trí (offset) của một mục trong Central Directory; `-1` nếu không thấy.
int _cdEntryOffset(List<int> bytes, String entryName) {
  int u16(int i) => bytes[i] | (bytes[i + 1] << 8);
  int u32(int i) =>
      bytes[i] | (bytes[i + 1] << 8) | (bytes[i + 2] << 16) | (bytes[i + 3] << 24);

  var eocd = -1;
  for (var i = bytes.length - 22; i >= 0 && i > bytes.length - 22 - 0xFFFF; i--) {
    if (bytes[i] == 0x50 &&
        bytes[i + 1] == 0x4B &&
        bytes[i + 2] == 0x05 &&
        bytes[i + 3] == 0x06) {
      eocd = i;
      break;
    }
  }
  if (eocd < 0) return -1;
  final cdOffset = u32(eocd + 16);
  var pos = cdOffset;
  while (pos + 46 <= bytes.length) {
    if (bytes[pos] != 0x50 || bytes[pos + 1] != 0x4B) break;
    final nameLen = u16(pos + 28);
    final extraLen = u16(pos + 30);
    final commentLen = u16(pos + 32);
    final name = utf8.decode(
      bytes.sublist(pos + 46, pos + 46 + nameLen),
      allowMalformed: true,
    );
    if (name == entryName) return pos;
    pos += 46 + nameLen + extraLen + commentLen;
  }
  return -1;
}

int _u32At(List<int> bytes, int offset) =>
    bytes[offset] |
    (bytes[offset + 1] << 8) |
    (bytes[offset + 2] << 16) |
    (bytes[offset + 3] << 24);

void _putU32(List<int> bytes, int offset, int value) {
  bytes[offset] = value & 0xFF;
  bytes[offset + 1] = (value >> 8) & 0xFF;
  bytes[offset + 2] = (value >> 16) & 0xFF;
  bytes[offset + 3] = (value >> 24) & 0xFF;
}

/// Gói hợp lệ nhưng **kích thước khai báo bị giả mạo** ở Central Directory.
///
/// Đây là ca HUB nêu: "kích thước giả mạo" — bộ chặn phải bắt được từ bảng mục
/// lục, trước khi giải nén, và không được cấp phát theo con số khai báo.
List<int> fakeDeclaredSizeDocx({
  String entry = 'word/document.xml',
  int declaredUncompressed = 1024 * 1024 * 1024,
}) {
  final bytes = List<int>.from(vietnameseRichDocx());
  final pos = _cdEntryOffset(bytes, entry);
  if (pos < 0) throw StateError('fixture: không thấy mục $entry');
  _putU32(bytes, pos + 24, declaredUncompressed);
  return bytes;
}

/// Gói khai báo **số mục khổng lồ** trong End of Central Directory.
List<int> fakeEntryCountDocx({int declaredEntries = 20001}) {
  final bytes = List<int>.from(vietnameseRichDocx());
  var eocd = -1;
  for (var i = bytes.length - 22; i >= 0; i--) {
    if (bytes[i] == 0x50 &&
        bytes[i + 1] == 0x4B &&
        bytes[i + 2] == 0x05 &&
        bytes[i + 3] == 0x06) {
      eocd = i;
      break;
    }
  }
  if (eocd < 0) throw StateError('fixture: không thấy EOCD');
  bytes[eocd + 8] = declaredEntries & 0xFF;
  bytes[eocd + 9] = (declaredEntries >> 8) & 0xFF;
  bytes[eocd + 10] = declaredEntries & 0xFF;
  bytes[eocd + 11] = (declaredEntries >> 8) & 0xFF;
  return bytes;
}

/// Gói có **phần phụ khai báo cực lớn** (`word/styles.xml`).
List<int> hugeAuxPartDocx({int declaredUncompressed = 100 * 1024 * 1024}) {
  return fakeDeclaredSizeDocx(
    entry: 'word/styles.xml',
    declaredUncompressed: declaredUncompressed,
  );
}

// ── Metadata GIẢ NHỎ (HUB rà 26/12) ────────────────────────────
//
// Khác `fakeDeclaredSizeDocx` (khai 1 GiB ⇒ bắt được ngay từ bảng mục lục):
// hai fixture dưới đây khai **nhỏ hơn thật** — bảng mục lục nằm trong trần nên
// `ZipSafetyGuard.inspect` nói `ok`. Chỉ bộ đọc có trần TRONG lúc inflate mới
// chặn được, và phải chặn bằng cách cắt giữa dòng, không cấp phát theo dữ liệu
// thật.

/// Ghi đè kích thước khai báo của [entry] ở **cả** Central Directory lẫn local
/// file header — "giả mạo nhất quán", kiểu tấn công khó bắt nhất.
void _patchDeclaredSize(List<int> bytes, String entry, int declared) {
  final cd = _cdEntryOffset(bytes, entry);
  if (cd < 0) throw StateError('fixture: không thấy mục $entry');
  _putU32(bytes, cd + 24, declared); // Central Directory
  final localOffset = _u32At(bytes, cd + 42);
  if (localOffset >= 0 &&
      localOffset + 30 <= bytes.length &&
      bytes[localOffset] == 0x50 &&
      bytes[localOffset + 1] == 0x4B &&
      bytes[localOffset + 2] == 0x03 &&
      bytes[localOffset + 3] == 0x04) {
    _putU32(bytes, localOffset + 22, declared); // local file header
  }
}

/// `word/document.xml` khai [declaredUncompressed] nhưng giải nén ra
/// [megabytes] MiB.
///
/// `inspect` ⇒ `ok` (khai báo nhỏ nằm trong mọi trần). `ZipCappedReader` ⇒
/// `tooLarge` sau khi cắt ở trần, `producedBytes` chỉ hơn trần vài KiB.
List<int> lyingSizeDocx({
  int declaredUncompressed = 1024,
  int megabytes = 8,
}) {
  final filler = String.fromCharCodes(
    List<int>.filled(megabytes * 1024 * 1024, 0x41),
  );
  final xml = wrapDocument('<w:p><w:r><w:t>$filler</w:t></w:r></w:p>');
  final archive = Archive();
  final xmlBytes = utf8.encode(xml);
  archive.addFile(
    ArchiveFile('word/document.xml', xmlBytes.length, xmlBytes),
  );
  final encoded = ZipEncoder().encode(archive);
  if (encoded == null) throw StateError('fixture-zip-failed');
  final out = List<int>.from(encoded);
  _patchDeclaredSize(out, 'word/document.xml', declaredUncompressed);
  return out;
}

/// Dựng gói `.docx` có **một ảnh nhúng** `word/media/image1.png` với dữ liệu
/// tuỳ ý, quanh một đoạn chữ trước/sau ảnh.
List<int> imageDocxWith(List<int> imageData) {
  const body =
      '<w:p><w:r><w:t>Trước ảnh</w:t></w:r></w:p>'
      '<w:p><w:r><w:drawing><wp:inline><wp:extent cx="952500" cy="952500"/>'
      '<a:graphic><a:graphicData><a:blip r:embed="rIdImg"/></a:graphicData>'
      '</a:graphic></wp:inline></w:drawing></w:r></w:p>'
      '<w:p><w:r><w:t>Sau ảnh</w:t></w:r></w:p>';
  const rels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rIdImg" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" '
      'Target="media/image1.png"/>'
      '</Relationships>';

  final archive = Archive();
  void addText(String name, String xml) {
    final bytes = utf8.encode(xml);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  addText(
    '[Content_Types].xml',
    _contentTypesHead +
        '<Override PartName="/word/media/image1.png" ContentType="image/png"/>' +
        _contentTypesTail,
  );
  addText('_rels/.rels', _relsRoot);
  addText('word/document.xml', wrapDocument(body));
  addText('word/_rels/document.xml.rels', rels);
  archive.addFile(
    ArchiveFile('word/media/image1.png', imageData.length, imageData),
  );

  final encoded = ZipEncoder().encode(archive);
  if (encoded == null) throw StateError('fixture-zip-failed');
  return encoded;
}

/// PNG tối thiểu: chỉ header IHDR (khai kích thước pixel) — đủ để bộ dò đọc
/// kích thước mà KHÔNG cần dữ liệu điểm ảnh thật (đo đúng ca "tệp nhỏ, pixel
/// khổng lồ").
List<int> pngHeaderOnly({required int width, required int height}) {
  final b = <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  void u32be(int v) => b.addAll(<int>[
        (v >> 24) & 0xFF,
        (v >> 16) & 0xFF,
        (v >> 8) & 0xFF,
        v & 0xFF,
      ]);
  u32be(13);
  b.addAll('IHDR'.codeUnits);
  u32be(width);
  u32be(height);
  b.addAll(<int>[8, 6, 0, 0, 0]); // bit depth, color type, comp, filter, interlace
  u32be(0); // CRC (bộ dò KHÔNG kiểm CRC)
  b.addAll(<int>[0, 0, 0, 0]);
  b.addAll('IEND'.codeUnits);
  u32be(0);
  return b;
}

/// Ảnh khai **kích thước pixel khổng lồ** nhưng tệp bé (HUB rà 27/12):
/// 60000×60000 = 3,6 tỉ pixel ⇒ decode full ≈ 14 GB RAM. Trần byte không bắt
/// được ca này; trần pixel phải bắt.
List<int> hugePixelImageDocx({int width = 60000, int height = 60000}) =>
    imageDocxWith(pngHeaderOnly(width: width, height: height));

/// Ảnh bình thường (1×1) — để chứng minh không chặn nhầm.
List<int> tinyPixelImageDocx() => imageDocxWith(tinyPng);

/// Ảnh nhúng `word/media/image1.png` khai [declaredUncompressed] nhưng dữ liệu
/// giải nén ra [megabytes] MiB — tài liệu vẫn có chữ trước/sau ảnh.
///
/// Trần ảnh của parser (32 MiB) phải áp TRONG lúc inflate; ảnh bị bỏ, tài liệu
/// vẫn đọc được, không cấp phát theo dữ liệu thật.
List<int> lyingSizeImageDocx({
  int declaredUncompressed = 512,
  int megabytes = 4,
}) {
  final big = List<int>.filled(megabytes * 1024 * 1024, 0x41);
  final out = List<int>.from(imageDocxWith(big));
  _patchDeclaredSize(out, 'word/media/image1.png', declaredUncompressed);
  return out;
}

// ── Ca "bảng mục lục không dùng được" (HUB rà 27/12) ──────────

/// Bỏ Central Directory + End of Central Directory ⇒ **ZIP streaming** thật
/// (chỉ còn local file header). Đường đọc phải có trần và đối chiếu khai báo.
List<int> streamingDocx({List<int>? source}) {
  final bytes = List<int>.from(source ?? vietnameseRichDocx());
  final eocd = _eocdOffset(bytes);
  if (eocd < 0) throw StateError('fixture: không thấy EOCD');
  final cdOffset = _u32At(bytes, eocd + 16);
  if (cdOffset <= 0 || cdOffset > bytes.length) {
    throw StateError('fixture: CD offset lạ');
  }
  return bytes.sublist(0, cdOffset);
}

/// ZIP streaming mà local header khai **nhỏ** (1 KiB) còn dữ liệu là 8 MiB.
List<int> streamingLyingSizeDocx({
  int declaredUncompressed = 1024,
  int megabytes = 8,
}) =>
    streamingDocx(
      source: lyingSizeDocx(
        declaredUncompressed: declaredUncompressed,
        megabytes: megabytes,
      ),
    );

/// EOCD khai ZIP64 (sentinel 0xFFFFFFFF) ⇒ `unverified`; phải TỪ CHỐI chứ
/// không rơi xuống đường quét local header.
List<int> zip64Docx() {
  final bytes = List<int>.from(vietnameseRichDocx());
  final eocd = _eocdOffset(bytes);
  if (eocd < 0) throw StateError('fixture: không thấy EOCD');
  _putU32(bytes, eocd + 12, 0xFFFFFFFF); // cdSize
  _putU32(bytes, eocd + 16, 0xFFFFFFFF); // cdOffset
  return bytes;
}

/// Mục `word/document.xml` bật cờ MÃ HOÁ (bit 0) trong Central Directory.
List<int> encryptedEntryDocx({String entry = 'word/document.xml'}) {
  final bytes = List<int>.from(vietnameseRichDocx());
  final cd = _cdEntryOffset(bytes, entry);
  if (cd < 0) throw StateError('fixture: không thấy mục $entry');
  final flags = bytes[cd + 8] | (bytes[cd + 9] << 8);
  bytes[cd + 8] = (flags | 0x1) & 0xFF;
  bytes[cd + 9] = ((flags | 0x1) >> 8) & 0xFF;
  return bytes;
}

int _eocdOffset(List<int> bytes) {
  for (var i = bytes.length - 22; i >= 0; i--) {
    if (bytes[i] == 0x50 &&
        bytes[i + 1] == 0x4B &&
        bytes[i + 2] == 0x05 &&
        bytes[i + 3] == 0x06) {
      return i;
    }
  }
  return -1;
}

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

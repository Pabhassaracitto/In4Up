// test/epub_reader/epub_fixture.dart
//
// READER-EPUB-001 — Sách EPUB mẫu do chính bộ test dựng ra (chữ và ảnh tự tạo,
// không lấy từ sách của ai). Bộ ghi ZIP viết tay để dựng được cả gói hỏng, gói
// có đường dẫn nguy hiểm và gói khai kích thước gian.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

const String kSampleTitle = 'Sách mẫu In4Up';
const String kSampleAuthor = 'Nhóm In4Up';

/// PNG 1×1 điểm ảnh.
final Uint8List kSamplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

class ZipItem {
  ZipItem(
    this.name,
    this.bytes, {
    this.stored = false,
    this.encrypted = false,
    this.symlink = false,
    this.declaredSize,
  });

  factory ZipItem.text(String name, String text, {bool stored = false}) =>
      ZipItem(name, utf8.encode(text), stored: stored);

  final String name;
  final List<int> bytes;
  final bool stored;
  final bool encrypted;
  final bool symlink;

  /// Kích thước sau giải nén ghi trong chỉ mục; null = kích thước thật.
  final int? declaredSize;
}

Uint8List buildZip(List<ZipItem> items, {String comment = ''}) {
  final out = BytesBuilder();
  final central = BytesBuilder();
  for (final item in items) {
    final offset = out.length;
    final name = utf8.encode(item.name);
    final data =
        item.stored ? item.bytes : ZLibEncoder(raw: true).convert(item.bytes);
    final crc = _crc32(item.bytes);
    final size = item.declaredSize ?? item.bytes.length;
    final flags = 0x0800 | (item.encrypted ? 1 : 0);
    final method = item.stored ? 0 : 8;

    out
      ..add(_u32(0x04034b50))
      ..add(_u16(20))
      ..add(_u16(flags))
      ..add(_u16(method))
      ..add(_u32(0))
      ..add(_u32(crc))
      ..add(_u32(data.length))
      ..add(_u32(size))
      ..add(_u16(name.length))
      ..add(_u16(0))
      ..add(name)
      ..add(data);

    central
      ..add(_u32(0x02014b50))
      ..add(_u16(0x0314)) // Unix, để thuộc tính ngoài mang mode của tệp.
      ..add(_u16(20))
      ..add(_u16(flags))
      ..add(_u16(method))
      ..add(_u32(0))
      ..add(_u32(crc))
      ..add(_u32(data.length))
      ..add(_u32(size))
      ..add(_u16(name.length))
      ..add(_u16(0))
      ..add(_u16(0))
      ..add(_u16(0))
      ..add(_u16(0))
      ..add(_u32((item.symlink ? 0xA1FF : 0x81A4) << 16))
      ..add(_u32(offset))
      ..add(name);
  }

  final directory = central.toBytes();
  final directoryOffset = out.length;
  final note = utf8.encode(comment);
  out
    ..add(directory)
    ..add(_u32(0x06054b50))
    ..add(_u16(0))
    ..add(_u16(0))
    ..add(_u16(items.length))
    ..add(_u16(items.length))
    ..add(_u32(directory.length))
    ..add(_u32(directoryOffset))
    ..add(_u16(note.length))
    ..add(note);
  return out.toBytes();
}

ZipItem get mimetypeItem =>
    ZipItem.text('mimetype', 'application/epub+zip', stored: true);

ZipItem get containerItem => ZipItem.text('META-INF/container.xml', '''
<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>''');

String xhtml(String body, {String head = '<title>Mẫu</title>'}) => '''
<?xml version="1.0" encoding="utf-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
<head>$head</head>
<body>$body</body>
</html>''';

/// Số đoạn của chương hai, đủ dài để phải cuộn.
const int kLongChapterParagraphs = 60;

/// Sách ba chương, có mục lục EPUB 3, ảnh, liên kết chéo và nội dung chủ động.
List<ZipItem> sampleBookItems() => <ZipItem>[
      mimetypeItem,
      containerItem,
      ZipItem.text('OEBPS/content.opf', '''
<?xml version="1.0" encoding="utf-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:identifier id="id">urn:in4up:sample</dc:identifier>
    <dc:title>$kSampleTitle</dc:title>
    <dc:creator>$kSampleAuthor</dc:creator>
    <dc:language>vi</dc:language>
    <meta property="dcterms:modified">2026-01-01T00:00:00Z</meta>
  </metadata>
  <manifest>
    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
    <item id="c1" href="Text/chuong%201.xhtml" media-type="application/xhtml+xml"/>
    <item id="c2" href="Text/chuong2.xhtml" media-type="application/xhtml+xml"/>
    <item id="c3" href="Text/chuong3.xhtml" media-type="application/xhtml+xml"/>
    <item id="anh" href="Images/hinh.png" media-type="image/png"/>
  </manifest>
  <spine>
    <itemref idref="c1"/>
    <itemref idref="c2"/>
    <itemref idref="c3"/>
  </spine>
</package>'''),
      ZipItem.text('OEBPS/nav.xhtml', xhtml('''
<nav epub:type="landmarks"><ol><li><a href="Text/chuong3.xhtml">Bỏ qua</a></li></ol></nav>
<nav epub:type="toc"><ol>
  <li><a href="Text/chuong%201.xhtml">Chương một: Khởi đầu</a></li>
  <li><a href="Text/chuong2.xhtml">Chương hai: Đường dài</a>
    <ol><li><a href="Text/chuong2.xhtml#doan-40">Đoạn bốn mươi</a></li></ol>
  </li>
  <li><a href="Text/chuong3.xhtml">Chương ba: Kết</a></li>
</ol></nav>''')),
      ZipItem.text('OEBPS/Text/chuong 1.xhtml', xhtml('''
<h1>Khởi đầu</h1>
<p>Người đọc mở trang sách, <b>chậm rãi</b> và <i>thảnh thơi</i>.</p>
<script>document.write('MÃ CHẠY');</script>
<p><img src="../Images/hinh.png" alt="Hình minh hoạ"/></p>
<p><img src="https://example.invalid/theo-doi.png" alt="Ảnh trên mạng"/></p>
<p>Xem <a href="chuong2.xhtml#doan-40">đoạn bốn mươi</a> hoặc
<a href="https://example.invalid/">trang ngoài</a>.</p>''',
          head: '<title/><link rel="stylesheet" href="https://example.invalid/a.css"/>')),
      ZipItem.text(
        'OEBPS/Text/chuong2.xhtml',
        xhtml(<String>[
          '<h1>Đường dài</h1>',
          for (var i = 1; i <= kLongChapterParagraphs; i++)
            '<p id="doan-$i">Đoạn số $i của chương hai, viết đủ dài để chiếm '
                'chỗ trên màn hình và buộc người đọc phải cuộn xuống.</p>',
        ].join('\n')),
      ),
      ZipItem.text(
        'OEBPS/Text/chuong3.xhtml',
        xhtml('<h1>Kết</h1><p>Hết sách mẫu.</p>'),
      ),
      ZipItem('OEBPS/Images/hinh.png', kSamplePng, stored: true),
    ];

/// Gói tối thiểu với một chương [body]; thêm mục bằng [extra].
List<ZipItem> singleChapterItems(
  String body, {
  List<ZipItem> extra = const <ZipItem>[],
}) =>
    <ZipItem>[
      mimetypeItem,
      containerItem,
      ZipItem.text('OEBPS/content.opf', '''
<package xmlns="http://www.idpf.org/2007/opf" version="2.0">
  <manifest>
    <item id="c1" href="c1.xhtml" media-type="application/xhtml+xml"/>
    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
  </manifest>
  <spine toc="ncx"><itemref idref="c1"/></spine>
</package>'''),
      ZipItem.text('OEBPS/c1.xhtml', xhtml(body)),
      ...extra,
    ];

File writeEpub(Directory dir, String name, List<ZipItem> items) =>
    File('${dir.path}/$name')..writeAsBytesSync(buildZip(items));

List<int> _u16(int value) => <int>[value & 0xFF, (value >> 8) & 0xFF];

List<int> _u32(int value) => <int>[
      value & 0xFF,
      (value >> 8) & 0xFF,
      (value >> 16) & 0xFF,
      (value >> 24) & 0xFF,
    ];

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

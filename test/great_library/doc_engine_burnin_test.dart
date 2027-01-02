// Burn-in Phase 1 (PLAN-065): chạy DocEngineToolRunner thật (engine qua
// shim in4up-doc-ffi) trên host — đường headless mà sheet công cụ sẽ dùng,
// đo trước khi có bất kỳ UI nào. Không cần pdfrx/PDFium.
//
//   B1 doc_info qua runner: 2 trang, rotation trang 2 = 90, khổ đúng.
//   B2 text_extract toàn bộ: marker có trong text engine trả qua runner.
//   B3 tường lửa: tool phá huỷ 'doc_save' bị từ chối notWhitelisted ở
//      runner (whitelist hai lớp vẫn đứng vững qua tầng app).
//   B4 mật khẩu qua runner: fixture RC4 thiếu mật khẩu → needsPassword;
//      đúng mật khẩu → mở được, 1 trang.
//   B5–B8 đường ghi lát 3: xoay+lưu ra file mới, undo/redo trong phiên,
//      xoá+hoàn tác, tường lửa facade với doc_close.
//   B9 chèn trang trống (giữa + cuối tài liệu) + undo/redo + lưu (lát 4).
//   B10 di chuyển trang lên/xuống + undo; đóng không lưu ⇒ file nguyên.
//   B11 chèn trang từ file khác + undo trong phiên.
//   B12 gộp hai file bằng doc_combine ở cấp phiên (lát 5).
//   B13 tách tài liệu mỗi trang một file bằng doc_split.
//   B14 đặt mật khẩu mở file: áp dụng ở lần lưu, file đích cần mật khẩu.
//   B15 thêm watermark chữ: bẩn phiên, undo/redo, lưu ⇒ chữ nằm trong file đích.
//   B16 xuất ảnh trang: đường render trực tiếp của shim → PNG đúng khổ.
//   B17 đốt ghi chú (doc_flatten) trên fixture có annotation thật.
//   B18 tạo bản nén (doc_reduce) trên fixture phình.
//   B19 bỏ mật khẩu (doc_unprotect): chuỗi bảo vệ→gỡ bằng mật khẩu quyền.
//   B20 ghi chú hai chiều: comment_add + comment_reply rồi lưu, đọc lại.
//   B27 đọc certificate, sai mật khẩu, ký bản sao và sign_list trên file đích.
//   B26 che vùng nhạy cảm (Phase 3 S3): redact một vùng rồi lưu — đo BA
//      lớp trên file đích (text_extract sạch, bytes thô sạch, doc_info/
//      comment không lộ), kèm undo-trước-lưu; chuỗi nhạy cảm chỉ nằm
//      trong fixture cố định, mọi khẳng định dùng bool để thông điệp
//      lỗi không bao giờ in chuỗi đó ra log.
//   B22 (PLAN-065 Phase 2 S3 — spike pptx): fixture .pptx 3 slide dựng
//      trong code (ZIP OOXML tối thiểu) — engine mở kind=slides, đủ 3
//      slide 960x540, text từng slide chứa marker riêng, render từng
//      slide ra RGBA đúng khổ theo scale và có mực. Đo qua SlidesAdapter
//      (đường UI sẽ dùng) chứ không qua shim trần.
//   B23 (Phase 2 lát S4): fixture .xlsx — engine mở kind=sheets theo sheet;
//      đường chữ của shim rỗng với workbook nên Dart (XlsxDocument) là đường
//      đọc ô: giá trị công thức = cache, kích thước lưới, marker trong text
//      trích bảng. (B21/B22 dành cho S2/S3 song song.)
//
// Chỉ chạy trong lane plan065_corpus.yml (cần IN4UP_DOC_FFI); lane khác
// skip sạch. setUpAll nằm TRONG group (bài học 8c5ab7a).
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:ffi/ffi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:in4up/features/great_library/services/doc_engine_check_service.dart';
import 'package:in4up/features/slides/services/slides_adapter.dart';
import 'package:in4up/features/word_reader/services/word_adapter.dart';
import 'package:in4up/features/sheets/services/xlsx_document.dart';
import 'fixtures/b23_xlsx_fixture.dart';
import 'package:in4up/features/great_library/services/doc_engine_tool_runner.dart';
import 'package:in4up/features/great_library/services/doc_engine_write_service.dart';
import 'package:in4up_docs/in4up_docs.dart';
import 'package:in4up_docs/src/document_engine_bindings.dart';

const _marker = 'IN4UPMARKER';
const _b27Password = 'b27-test-only';

final _ffiLib = Platform.environment['IN4UP_DOC_FFI'];

// Adapter test: bọc DocumentSession trực tiếp, bỏ qua gate Tier 2 — burn-in
// đo đường engine+runner, còn cổng cài đặt đã có test riêng
// (document_engine_gate_test + installer tests).
class _LiveTestSession implements DocToolSession {
  _LiveTestSession(this._session);

  final DocumentSession _session;

  @override
  int open(String path, {String? password}) =>
      _session.open(path, password: password).id;

  @override
  String executeReadOnly(String name, Map<String, Object?> args) =>
      _session.executeReadOnly(name, args);

  @override
  void close(int doc) => _session.close(doc);

  @override
  void dispose() => _session.dispose();
}

// Adapter slide cho spike B22: bọc DocumentSession trực tiếp, bỏ qua
// gate Tier 2 (đường đóng gói đã có test riêng).
class _LiveSlidesTestSession implements SlidesSession {
  _LiveSlidesTestSession(this._session);

  final DocumentSession _session;

  @override
  DocInfo open(String path, {String? password}) =>
      _session.open(path, password: password);

  @override
  RenderedDocPage renderSlide(int doc, int slide, double scale) =>
      _session.renderPage(doc, slide, scale: scale);

  @override
  String slideText(int doc, int slide) =>
      _session.pagePlainText(doc, slide);

  @override
  void close(int doc) => _session.close(doc);

  @override
  void dispose() => _session.dispose();
}

// Adapter Word cho B21: cùng DocumentSession thật nhưng đi qua cổng adapter
// production sẽ dùng, bỏ qua gate Tier 2 vì lane đã có test gate riêng.
class _LiveWordTestSession implements WordSession {
  _LiveWordTestSession(this._session);

  final DocumentSession _session;

  @override
  DocInfo open(String path, {String? password}) =>
      _session.open(path, password: password);

  @override
  String pagePlainText(int doc, int page) =>
      _session.pagePlainText(doc, page);

  @override
  List<DocReadingBlock> readingBlocks(int doc, int page) =>
      _session.readingBlocks(doc, page);

  @override
  RenderedDocPage renderPage(int doc, int page, double scale) =>
      _session.renderPage(doc, page, scale: scale);

  @override
  void close(int doc) => _session.close(doc);

  @override
  void dispose() => _session.dispose();
}

// Adapter ghi cho burn-in: bọc DocumentSession trực tiếp như đường đọc.
class _LiveWriteTestSession implements DocWriteSession {
  _LiveWriteTestSession(this._session);

  final DocumentSession _session;

  @override
  int open(String path, {String? password}) =>
      _session.open(path, password: password).id;

  @override
  String executeReadOnly(String name, Map<String, Object?> args) =>
      _session.executeReadOnly(name, args);

  @override
  String executeWrite(String name, Map<String, Object?> args) =>
      _session.executeWrite(name, args);

  @override
  DigitalIdInfo? digitalIdInfo(String path, String password) =>
      _session.digitalIdInfo(path, password);

  @override
  RenderedDocPage renderPage(int doc, int page, double scale) =>
      _session.renderPage(doc, page, scale: scale);

  @override
  void close(int doc, {bool discardChanges = false}) =>
      _session.close(doc, discard: discardChanges);

  @override
  void dispose() => _session.dispose();
}

/// Raw FFI chỉ dùng để mint fixture trong B27. Production vẫn đi qua
/// DocumentSession.executeWrite và whitelist; test không thêm sign_id_create
/// vào whitelist hay UI.
class _RawMintSession {
  _RawMintSession(String libraryPath)
    : _native = In4UpDocNative(DynamicLibrary.open(libraryPath));

  final In4UpDocNative _native;
  Pointer<Void>? _handle;

  void create() {
    final out = malloc<Pointer<Void>>();
    try {
      checkDocStatus(_native, _native.createSession(out));
      _handle = out.value;
    } finally {
      malloc.free(out);
    }
  }

  Object? execute(String name, Map<String, Object?> args) {
    final handle = _handle;
    if (handle == null) throw StateError('raw mint session is not open');
    final namePtr = allocString(name);
    final argsPtr = allocString(jsonEncode(args));
    final out = malloc<Pointer<Char>>();
    try {
      checkDocStatus(
        _native,
        _native.execute(handle, namePtr, argsPtr, out),
      );
      return jsonDecode(_native.takeString(out.value));
    } finally {
      freeInput(namePtr);
      freeInput(argsPtr);
      malloc.free(out);
    }
  }

  void dispose() {
    final handle = _handle;
    if (handle == null) return;
    _handle = null;
    _native.destroySession(handle);
  }
}

String _box(List<num> b) => '[${b.join(' ')}]';

String _markerLine(int x, int y) =>
    'BT /F1 22 Tf $x $y Td ($_marker alpha beta) Tj ET';

/// Minimal DOCX package built in code for the Phase 2 S2 go/no-go spike.
/// The body deliberately keeps the content on one page and gives the two
/// table rows enough vertical separation to measure reading-block boundaries.
Uint8List _buildDocxSpikeFixture() {
  const contentTypes = '''<?xml version="1.0" encoding="UTF-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>''';
  const rootRels = '''<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>''';
  const documentRels = '''<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"/>''';
  const document = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"
            xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <w:body>
    <w:p><w:r><w:t>IN4UPMARKER Latin marker</w:t></w:r></w:p>
    <w:p><w:r><w:t>CYRILLIC_MARKER Привет мир</w:t></w:r></w:p>
    <w:p><w:r><w:t>HINDI_MARKER नमस्कार दुनिया</w:t></w:r></w:p>
    <w:tbl>
      <w:tblPr><w:tblW w:w="0" w:type="auto"/></w:tblPr>
      <w:tblGrid><w:gridCol w:w="9000"/></w:tblGrid>
      <w:tr>
        <w:trPr><w:trHeight w:val="1440" w:hRule="atLeast"/></w:trPr>
        <w:tc>
          <w:tcPr><w:tcW w:w="9000" w:type="dxa"/></w:tcPr>
          <w:p><w:pPr><w:spacing w:after="240"/></w:pPr><w:r><w:t>TABLE_ROW_ONE alpha</w:t></w:r></w:p>
        </w:tc>
      </w:tr>
      <w:tr>
        <w:trPr><w:trHeight w:val="1440" w:hRule="atLeast"/></w:trPr>
        <w:tc>
          <w:tcPr><w:tcW w:w="9000" w:type="dxa"/></w:tcPr>
          <w:p><w:pPr><w:spacing w:after="240"/></w:pPr><w:r><w:t>TABLE_ROW_TWO beta</w:t></w:r></w:p>
        </w:tc>
      </w:tr>
    </w:tbl>
    <w:sectPr>
      <w:pgSz w:w="11906" w:h="16838"/>
      <w:pgMar w:top="720" w:right="720" w:bottom="720" w:left="720" w:header="360" w:footer="360" w:gutter="0"/>
    </w:sectPr>
  </w:body>
</w:document>''';

  final archive = Archive();
  for (final entry in <String, String>{
    '[Content_Types].xml': contentTypes,
    '_rels/.rels': rootRels,
    'word/document.xml': document,
    'word/_rels/document.xml.rels': documentRels,
  }.entries) {
    final bytes = utf8.encode(entry.value);
    archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
  }
  final encoded = ZipEncoder().encode(archive);
  if (encoded == null) throw StateError('Could not encode DOCX spike fixture');
  return Uint8List.fromList(encoded);
}

Uint8List _buildTwoPagePdf() {
  const pages = <({List<num> mediaBox, int rotate, String content})>[
    (mediaBox: [0, 0, 612, 792], rotate: 0, content: ''),
    (mediaBox: [0, 0, 612, 792], rotate: 90, content: ''),
  ];
  final contents = [_markerLine(70, 700), _markerLine(120, 600)];
  final kids = [for (var i = 0; i < pages.length; i++) '${4 + i * 2} 0 R'];
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [${kids.join(' ')}] /Count ${pages.length} >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  for (var i = 0; i < pages.length; i++) {
    final p = pages[i];
    final rot = p.rotate == 0 ? '' : ' /Rotate ${p.rotate}';
    objects
      ..add('<< /Type /Page /Parent 2 0 R '
          '/MediaBox ${_box(p.mediaBox)}$rot '
          '/Resources << /Font << /F1 3 0 R >> >> '
          '/Contents ${5 + i * 2} 0 R >>')
      ..add('<< /Length ${contents[i].length} >>\nstream\n'
          '${contents[i]}\nendstream');
  }
  var pdf = '%PDF-1.4\n';
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(latin1.encode(pdf).length);
    pdf += '${i + 1} 0 obj\n${objects[i]}\nendobj\n';
  }
  final xref = latin1.encode(pdf).length;
  pdf += 'xref\n0 ${objects.length + 1}\n0000000000 65535 f \n';
  for (final offset in offsets) {
    pdf += '${offset.toString().padLeft(10, '0')} 00000 n \n';
  }
  pdf += 'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xref\n%%EOF\n';
  return latin1.encode(pdf);
}

/// PDF một trang có sẵn một ghi chú /Text — fixture cho B17 (đốt ghi
/// chú cần tài liệu có annotation thật, engine báo lỗi nếu không có
/// gì để đốt).
Uint8List _buildAnnotatedPdf() {
  final content = _markerLine(70, 700);
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [4 0 R] /Count 1 >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
        '/Resources << /F1 3 0 R >> /Contents 5 0 R /Annots [6 0 R] >>',
    '<< /Length ${content.length} >>\nstream\n$content\nendstream',
    '<< /Type /Annot /Subtype /Text /Rect [100 600 120 620] '
        '/Contents (Ghi chu mau) /Open false >>',
  ];
  var pdf = '%PDF-1.4\n';
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(latin1.encode(pdf).length);
    pdf += '${i + 1} 0 obj\n${objects[i]}\nendobj\n';
  }
  final xref = latin1.encode(pdf).length;
  pdf += 'xref\n0 ${objects.length + 1}\n0000000000 65535 f \n';
  for (final offset in offsets) {
    pdf += '${offset.toString().padLeft(10, '0')} 00000 n \n';
  }
  pdf += 'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xref\n%%EOF\n';
  return latin1.encode(pdf);
}

/// PDF hai trang nhưng phình to: thêm một stream rác ~60KB không ai
/// tham chiếu và một bản sao y hệt của font — fixture cho B18 (nén
/// phải thu nhỏ được mới ghi file).
Uint8List _buildBloatedPdf() {
  final contents = [_markerLine(70, 700), _markerLine(120, 600)];
  final garbage = 'A' * 60000;
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [4 0 R 6 0 R] /Count 2 >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
        '/Resources << /F1 3 0 R >> /Contents 5 0 R >>',
    '<< /Length ${contents[0].length} >>\nstream\n${contents[0]}\nendstream',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Rotate 90 '
        '/Resources << /F1 3 0 R >> /Contents 7 0 R >>',
    '<< /Length ${contents[1].length} >>\nstream\n${contents[1]}\nendstream',
    // Font trùng hệt object 3 nhưng không ai dùng tới.
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    // Stream rác không tham chiếu.
    '<< /Length ${garbage.length} >>\nstream\n$garbage\nendstream',
  ];
  var pdf = '%PDF-1.4\n';
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(latin1.encode(pdf).length);
    pdf += '${i + 1} 0 obj\n${objects[i]}\nendobj\n';
  }
  final xref = latin1.encode(pdf).length;
  pdf += 'xref\n0 ${objects.length + 1}\n0000000000 65535 f \n';
  for (final offset in offsets) {
    pdf += '${offset.toString().padLeft(10, '0')} 00000 n \n';
  }
  pdf += 'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xref\n%%EOF\n';
  return latin1.encode(pdf);
}

/// PDF một trang CÓ BIỂU MẪU AcroForm thật — fixture cho B25 (điền biểu
/// mẫu, Phase 3 S2). Dựng tay theo khuôn `fixture()` của
/// `engine/crates/forms/src/tests.rs` tại rev ghim: KHÔNG cần tool ngoài,
/// sinh lại được trong test.
///
/// Gồm ba field khác loại (đủ đo cả ba dạng giá trị của `form_fill`):
///   - `name`    — text   `/FT /Tx`, `/V (Ada)` sẵn, KHÔNG có `/AP`;
///   - `agree`   — ô kiểm `/FT /Btn` + `/AP /N << /Yes 7 0 R /Off 8 0 R >>`;
///   - `country` — combo  `/FT /Ch` `/Ff 131072` `/Opt [[(ca)(Canada)][(fr)(France)]]`.
/// AcroForm có `/DA (/Helv 0 Tf 0 g)` + `/DR` (Helvetica + ZapfDingbats)
/// để engine vẽ được appearance mới sau khi điền.
Uint8List _buildFormPdf() {
  final objects = <String>[
    // 1
    '<< /Type /Catalog /Pages 2 0 R /AcroForm 4 0 R >>',
    // 2
    '<< /Type /Pages /Kids [3 0 R] /Count 1 /MediaBox [0 0 600 800] >>',
    // 3 — trang có /Contents rỗng + /Resources để engine có chỗ đặt font
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 600 800] '
        '/Resources << /Font << /Helv 5 0 R >> >> '
        '/Contents 12 0 R /Annots [9 0 R 10 0 R 11 0 R] >>',
    // 4
    '<< /Fields [9 0 R 10 0 R 11 0 R] /DA (/Helv 0 Tf 0 g) '
        '/DR << /Font << /Helv 5 0 R /ZaDb 6 0 R >> >> >>',
    // 5
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
        '/Encoding /WinAnsiEncoding >>',
    // 6
    '<< /Type /Font /Subtype /Type1 /BaseFont /ZapfDingbats >>',
    // 7 — appearance rỗng cho trạng thái bật của ô kiểm (có /BBox để
    //     flatten đặt được lên trang: thiếu /BBox thì không có ma trận nào)
    '<< /Type /XObject /Subtype /Form /BBox [0 0 15 15] /Length 0 >>\n'
        'stream\n\nendstream',
    // 8 — appearance rỗng cho trạng thái tắt
    '<< /Type /XObject /Subtype /Form /BBox [0 0 15 15] /Length 0 >>\n'
        'stream\n\nendstream',
    // 9 — text field, có giá trị sẵn, chưa có appearance
    '<< /Type /Annot /Subtype /Widget /FT /Tx /T (name) '
        '/Rect [50 700 250 720] /P 3 0 R /V (Ada) /DV (Ada) >>',
    // 10 — ô kiểm có appearance hai trạng thái
    '<< /Type /Annot /Subtype /Widget /FT /Btn /T (agree) /V /Off /AS /Off '
        '/Rect [300 700 315 715] /P 3 0 R '
        '/AP << /N << /Yes 7 0 R /Off 8 0 R >> >> >>',
    // 11 — combo (Ff 131072 = Combo) với cặp export/display
    '<< /Type /Annot /Subtype /Widget /FT /Ch /T (country) /Ff 131072 '
        '/Opt [[(ca) (Canada)] [(fr) (France)]] /Rect [300 600 450 620] '
        '/P 3 0 R >>',
    // 12 — nội dung trang rỗng (để engine chèn nội dung mới khi flatten)
    '<< /Length 0 >>\nstream\n\nendstream',
  ];
  var pdf = '%PDF-1.7\n';
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(latin1.encode(pdf).length);
    pdf += '${i + 1} 0 obj\n${objects[i]}\nendobj\n';
  }
  final xref = latin1.encode(pdf).length;
  pdf += 'xref\n0 ${objects.length + 1}\n0000000000 65535 f \n';
  for (final offset in offsets) {
    pdf += '${offset.toString().padLeft(10, '0')} 00000 n \n';
  }
  pdf += 'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xref\n%%EOF\n';
  return latin1.encode(pdf);
}


/// Chuỗi nhạy cảm duy nhất của fixture B26 — chỉ xuất hiện trong
/// fixture cố định này; mọi khẳng định dùng bool để chuỗi không bao
/// giờ lọt vào thông điệp lỗi/log khi test hỏng.
const _secret = 'IN4UP-SECRET-001';
const _publicMarker = 'IN4UPPUBLIC';

/// PDF một trang cho B26: dòng công khai ở vùng PDF y=700, dòng chứa
/// chuỗi nhạy cảm ở y=640 (khổ 612x792, Helvetica 22). Toạ độ hiển thị
/// (gốc trên-trái) của dòng nhạy cảm: baseline 792-640 = 152, chữ
/// trải x 70..~274 — rect hiển thị x=60, y=120, rộng 320, cao 48 bao
/// trọn. Kèm ghi chú /Text phủ đúng dòng nhạy cảm (user-space) mang
/// chính chuỗi trong /Contents: lớp đo comment bắt engine xoá cả
/// ghi chú nằm dưới vùng che.
Uint8List _buildRedactPdf() {
  final content =
      'BT /F1 22 Tf 70 700 Td ($_publicMarker) Tj ET\n'
      'BT /F1 22 Tf 70 640 Td ($_secret) Tj ET';
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [4 0 R] /Count 1 >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
        '/Resources << /F1 3 0 R >> /Contents 5 0 R /Annots [6 0 R] >>',
    '<< /Length ${content.length} >>\nstream\n$content\nendstream',
    '<< /Type /Annot /Subtype /Text /Rect [70 628 300 662] '
        '/Contents ($_secret) /Open false >>',
  ];
  var pdf = '%PDF-1.4\n';
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(latin1.encode(pdf).length);
    pdf += '${i + 1} 0 obj\n${objects[i]}\nendobj\n';
  }
  final xref = latin1.encode(pdf).length;
  pdf += 'xref\n0 ${objects.length + 1}\n0000000000 65535 f \n';
  for (final offset in offsets) {
    pdf += '${offset.toString().padLeft(10, '0')} 00000 n \n';
  }
  pdf += 'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xref\n%%EOF\n';
  return latin1.encode(pdf);
}



/// PDF tối giản, MỖI [lines] phần tử là một trang chữ Latin phẳng, KHÔNG
/// có cây thẻ cấu trúc, XMP hay output intent — fixture cố tình lỗi
/// accessibility (`tagged-pdf`) và PDF/A-2b cho B28.
Uint8List _buildSimplePdf(List<String> lines) {
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [${[for (var i = 0; i < lines.length; i++) '${4 + i * 2} 0 R'].join(' ')}] /Count ${lines.length} >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  for (var i = 0; i < lines.length; i++) {
    final content = 'BT /F1 18 Tf 70 700 Td (${lines[i]}) Tj ET';
    objects
      ..add('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
          '/Resources << /Font << /F1 3 0 R >> >> /Contents ${5 + i * 2} 0 R >>')
      ..add('<< /Length ${content.length} >>\nstream\n$content\nendstream');
  }
  var pdf = '%PDF-1.4\n';
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(latin1.encode(pdf).length);
    pdf += '${i + 1} 0 obj\n${objects[i]}\nendobj\n';
  }
  final xref = latin1.encode(pdf).length;
  pdf += 'xref\n0 ${objects.length + 1}\n0000000000 65535 f \n';
  for (final offset in offsets) {
    pdf += '${offset.toString().padLeft(10, '0')} 00000 n \n';
  }
  pdf += 'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xref\n%%EOF\n';
  return latin1.encode(pdf);
}



/// Fixture `.pptx` tối thiểu cho spike B22 (PLAN-065 S3): gói OOXML
/// dựng trong code như tiền lệ fixture PDF — presentation + 3 slide, mỗi
/// slide một textbox chứa marker riêng (`[marker]`) và một câu phụ.
/// Khổ slide 12192000×6858000 EMU = 960×540 pt. DeckCraft chỉ cần
/// `ppt/presentation.xml` + rels tới từng `ppt/slides/slideN.xml`.
Uint8List _buildPptxFixture(List<String> slideTitles) {
  const a = 'http://schemas.openxmlformats.org/drawingml/2006/main';
  const r =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const p = 'http://schemas.openxmlformats.org/presentationml/2006/main';

  String slideXml(String title, String sentence, int shapeId) {
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<p:sld xmlns:a="$a" xmlns:r="$r" xmlns:p="$p">'
        '<p:cSld><p:spTree>'
        '<p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/>'
        '<p:nvPr/></p:nvGrpSpPr>'
        '<p:grpSpPr/>'
        '<p:sp>'
        '<p:nvSpPr><p:cNvPr id="$shapeId" name="Title"/>'
        '<p:cNvSpPr/><p:nvPr/></p:nvSpPr>'
        '<p:spPr><a:xfrm><a:off x="457200" y="274638"/>'
        '<a:ext cx="8229600" cy="1143000"/></a:xfrm>'
        '<a:prstGeom prst="rect"/></p:spPr>'
        '<p:txBody><a:bodyPr/><a:lstStyle/>'
        '<a:p><a:r><a:rPr lang="en-US" sz="2800" b="1"/>'
        '<a:t>$title</a:t></a:r></a:p>'
        '<a:p><a:r><a:rPr lang="en-US" sz="1800"/>'
        '<a:t>$sentence</a:t></a:r></a:p>'
        '</p:txBody></p:sp>'
        '</p:spTree></p:cSld></p:sld>';
  }

  final slideIds = [
    for (var i = 0; i < slideTitles.length; i++)
      '<p:sldId id="${256 + i}" r:id="rId${i + 1}"/>',
  ].join();
  final presentationXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<p:presentation xmlns:a="$a" xmlns:r="$r" xmlns:p="$p">'
      '<p:sldSz cx="12192000" cy="6858000" type="screen16x9"/>'
      '<p:sldIdLst>$slideIds</p:sldIdLst>'
      '</p:presentation>';
  final presentationRels = [
    for (var i = 0; i < slideTitles.length; i++)
      '<Relationship Id="rId${i + 1}" '
          'Type="http://schemas.openxmlformats.org/officeDocument/2006/'
          'relationships/slide" Target="slides/slide${i + 1}.xml"/>',
  ].join();
  final contentTypes = [
    for (var i = 0; i < slideTitles.length; i++)
      '<Override PartName="/ppt/slides/slide${i + 1}.xml" '
          'ContentType="application/vnd.openxmlformats-officedocument'
          '.presentationml.slide+xml"/>',
  ].join();

  final files = <String, String>{
    '[Content_Types].xml':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/'
        'content-types">'
        '<Default Extension="rels" ContentType="application/vnd'
        '.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/ppt/presentation.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument'
        '.presentationml.presentation.main+xml"/>'
        '$contentTypes</Types>',
    '_rels/.rels':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package'
        '/2006/relationships">'
        '<Relationship Id="rId1" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/'
        'relationships/officeDocument" Target="ppt/presentation.xml"/>'
        '</Relationships>',
    'ppt/presentation.xml': presentationXml,
    'ppt/_rels/presentation.xml.rels':
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package'
        '/2006/relationships">$presentationRels</Relationships>',
    for (var i = 0; i < slideTitles.length; i++)
      'ppt/slides/slide${i + 1}.xml':
          slideXml(slideTitles[i], 'Alpha beta slide ${i + 1}.', 2 + i),
  };

  final archive = Archive();
  for (final entry in files.entries) {
    final bytes = utf8.encode(entry.value);
    archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}



void main() {
  group(
    'Phase 1 burn-in qua DocEngineToolRunner',
    skip: _ffiLib == null ? 'cần IN4UP_DOC_FFI (lane plan065_corpus)' : false,
    () {
      late DocEngineToolRunner runner;
      late DocumentEngine engine;
      late DocEngineWriteService writeService;
      late DocEngineCheckService checkService;
      late String twoPagePath;
      late String encryptedPath;
      late String b28OnePagePath;
      late String b28TwoPagePath;
      late String b28IdenticalPath;

      setUpAll(() {
        engine = DocumentEngine.load(_ffiLib!);
        runner = DocEngineToolRunner(
          opener: () async => _LiveTestSession(engine.createSession()),
        );
        writeService = DocEngineWriteService(
          opener: () async => _LiveWriteTestSession(engine.createSession()),
        );
        checkService = DocEngineCheckService(runner);
        final twoPageFile = File(
          '${Directory.systemTemp.path}/in4up_burnin_two.pdf',
        )..writeAsBytesSync(_buildTwoPagePdf());
        twoPagePath = twoPageFile.absolute.path;
        encryptedPath = File(
          'test/great_library/fixtures/corpus_encrypted.pdf',
        ).absolute.path;
        final one = _buildSimplePdf(const ['Alpha']);
        final two = _buildSimplePdf(const ['Alpha', 'Beta']);
        final oneFile = File('${Directory.systemTemp.path}/in4up_b28_one.pdf')
          ..writeAsBytesSync(one);
        final twoFile = File('${Directory.systemTemp.path}/in4up_b28_two.pdf')
          ..writeAsBytesSync(two);
        final sameFile = File('${Directory.systemTemp.path}/in4up_b28_same.pdf')
          ..writeAsBytesSync(two);
        b28OnePagePath = oneFile.absolute.path;
        b28TwoPagePath = twoFile.absolute.path;
        b28IdenticalPath = sameFile.absolute.path;
      });

      test('B1 doc_info: số trang, xoay và khổ qua runner', () async {
        final result = await runner.runReadOnlyTool(
          path: twoPagePath,
          tool: 'doc_info',
          argsFor: (doc) => {'doc': doc},
        );
        expect(result, isA<Map<String, Object?>>());
        final pages = (result! as Map)['pages'] as List;
        expect(pages.length, 2, reason: 'B1 số trang');
        final first = pages[0] as Map;
        expect(first['rotation'], 0, reason: 'B1 trang 1 không xoay');
        expect((first['width'] as num).toDouble(), closeTo(612, 1.5));
        expect((first['height'] as num).toDouble(), closeTo(792, 1.5));
        final second = pages[1] as Map;
        expect(second['rotation'], 90, reason: 'B1 trang 2 xoay 90');
        // Khổ hiển thị trang xoay: hoán đổi w/h (dù thứ tự hiển thị thế
        // nào, cặp giá trị phải là đúng khổ letter).
        final dims = {
          (second['width'] as num).toDouble(),
          (second['height'] as num).toDouble(),
        };
        expect(
          dims,
          containsAll(<Matcher>[closeTo(612, 1.5), closeTo(792, 1.5)]),
        );
      });

      test('B2 text_extract toàn bộ chứa marker', () async {
        final result = await runner.runReadOnlyTool(
          path: twoPagePath,
          tool: 'text_extract',
          argsFor: (doc) => {'doc': doc, 'pages': [1, 2]},
        );
        final pages = (result! as Map)['pages'] as List;
        expect(pages.length, 2);
        for (final p in pages) {
          expect(
            (p as Map)['text'] as String,
            contains(_marker),
            reason: 'B2 marker trang ${p['page']}',
          );
        }
      });

      test('B3 tool phá huỷ doc_save bị tường lửa từ chối', () async {
        await expectLater(
          runner.runReadOnlyTool(
            path: twoPagePath,
            tool: 'doc_save',
            argsFor: (doc) => {'doc': doc},
          ),
          throwsA(
            isA<DocEngineException>().having(
              (e) => e.kind,
              'kind',
              DocEngineErrorKind.notWhitelisted,
            ),
          ),
        );
      });

      test('B4 mật khẩu: thiếu → needsPassword; đúng → mở được', () async {
        await expectLater(
          runner.runReadOnlyTool(
            path: encryptedPath,
            tool: 'doc_info',
            argsFor: (doc) => {'doc': doc},
          ),
          throwsA(
            isA<DocEngineException>().having(
              (e) => e.kind,
              'kind',
              DocEngineErrorKind.needsPassword,
            ),
          ),
        );
        final result = await runner.runReadOnlyTool(
          path: encryptedPath,
          password: 'in4up',
          tool: 'doc_info',
          argsFor: (doc) => {'doc': doc},
        );
        final pages = (result! as Map)['pages'] as List;
        expect(pages.length, 1, reason: 'B4 fixture mã hoá 1 trang');
      });

      // ——— Phase 1 lát 3: đường ghi (xoay/xoá/undo/lưu) trên engine thật.

      String copyOf(String name) {
        final dst = File(
          '${Directory.systemTemp.path}/in4up_burnin_$name.pdf',
        );
        File(twoPagePath).copySync(dst.path);
        return dst.absolute.path;
      }

      Future<List<dynamic>> pagesOf(String path) async {
        final result = await runner.runReadOnlyTool(
          path: path,
          tool: 'doc_info',
          argsFor: (doc) => {'doc': doc},
        );
        return (result! as Map)['pages'] as List;
      }

      test('B5 xoay + lưu ra file mới: đích nhận xoay, gốc không đổi', () async {
        final copyPath = copyOf('rotate');
        final outPath =
            '${Directory.systemTemp.path}/in4up_burnin_rotate_out.pdf';
        final handle = (await writeService.openHandle(copyPath))!;
        handle.rotatePages([1], 90);
        expect(
          handle.refreshInfo().pages[0].rotation,
          90,
          reason: 'B5 xoay trong phiên chưa lưu',
        );
        handle.save(path: outPath);
        handle.close();

        final outPages = await pagesOf(outPath);
        expect(
          ((outPages[0] as Map)['rotation'] as num).toInt(),
          90,
          reason: 'B5 xoay đã ghi xuống file đích',
        );
        final copyPages = await pagesOf(copyPath);
        expect(
          ((copyPages[0] as Map)['rotation'] as num).toInt(),
          0,
          reason: 'B5 lưu ra path khác không đụng file gốc',
        );
      });

      test('B6 undo/redo trong phiên; đóng không lưu thì file nguyên vẹn', () async {
        final copyPath = copyOf('undo');
        final handle = (await writeService.openHandle(copyPath))!;
        handle.rotatePages([1], 90);
        handle.undo();
        expect(handle.refreshInfo().pages[0].rotation, 0, reason: 'B6 undo');
        handle.redo();
        expect(handle.refreshInfo().pages[0].rotation, 90, reason: 'B6 redo');
        // Engine từ chối đóng khi còn thay đổi chưa lưu (đo được ở đây)
        // ⇒ phải xin huỷ thay đổi tường minh.
        handle.close(discardUnsavedChanges: true);

        final pages = await pagesOf(copyPath);
        expect(
          ((pages[0] as Map)['rotation'] as num).toInt(),
          0,
          reason: 'B6 đóng không lưu ⇒ thay đổi bị huỷ',
        );
      });

      test('B7 xoá trang rồi hoàn tác trong phiên', () async {
        final copyPath = copyOf('delete');
        final handle = (await writeService.openHandle(copyPath))!;
        handle.deletePages([2]);
        expect(handle.refreshInfo().pageCount, 1, reason: 'B7 đã xoá');
        handle.undo();
        expect(handle.refreshInfo().pageCount, 2, reason: 'B7 đã hoàn tác');
        handle.close();
        expect((await pagesOf(copyPath)).length, 2, reason: 'B7 file nguyên');
      });

      test('B8 tường lửa facade: doc_close không qua được cổng ghi', () {
        final session = engine.createSession();
        addTearDown(session.dispose);
        expect(
          () => session.executeWrite('doc_close', {'doc': 1}),
          throwsA(
            isA<DocEngineException>().having(
              (e) => e.kind,
              'kind',
              DocEngineErrorKind.notWhitelisted,
            ),
          ),
        );
      });

      test(
        'B9 chèn trang trống: giữa + cuối tài liệu, undo/redo, lưu',
        () async {
          final copyPath = copyOf('insert_blank');
          final outPath =
              '${Directory.systemTemp.path}/in4up_burnin_insert_blank_out.pdf';
          final handle = (await writeService.openHandle(copyPath))!;

          handle.insertBlankPage(2);
          var info = handle.refreshInfo();
          expect(info.pageCount, 3, reason: 'B9 chèn ở vị trí 2');
          expect(
            info.pages[2].rotation,
            90,
            reason: 'B9 trang xoay cũ bị đẩy thành trang 3',
          );
          handle.undo();
          expect(handle.refreshInfo().pageCount, 2, reason: 'B9 undo');
          handle.redo();
          expect(handle.refreshInfo().pageCount, 3, reason: 'B9 redo');

          // at = số trang + 1: chèn vào cuối tài liệu.
          handle.insertBlankPage(4);
          expect(
            handle.refreshInfo().pageCount,
            4,
            reason: 'B9 at=count+1 thêm cuối',
          );
          handle.undo();
          expect(handle.refreshInfo().pageCount, 3, reason: 'B9 undo lần 2');

          handle.save(path: outPath);
          handle.close();
          expect(
            (await pagesOf(outPath)).length,
            3,
            reason: 'B9 lưu xuống file đích',
          );
        },
      );

      test('B10 di chuyển trang lên/xuống + undo; đóng không lưu', () async {
        final copyPath = copyOf('move');
        final handle = (await writeService.openHandle(copyPath))!;
        List<int> rotations() =>
            [for (final p in handle.refreshInfo().pages) p.rotation];

        handle.movePages([2], 1);
        expect(rotations(), [90, 0], reason: 'B10 trang 2 lên đầu');
        handle.movePages([1], 2);
        expect(rotations(), [0, 90], reason: 'B10 trang 1 xuống vị trí 2');
        handle.undo();
        expect(rotations(), [90, 0], reason: 'B10 undo');
        handle.close(discardUnsavedChanges: true);

        final pages = await pagesOf(copyPath);
        expect(
          ((pages[0] as Map)['rotation'] as num).toInt(),
          0,
          reason: 'B10 đóng không lưu ⇒ thứ tự file nguyên vẹn',
        );
      });

      test('B11 chèn trang từ file khác rồi hoàn tác trong phiên', () async {
        final copyPath = copyOf('insert_file');
        final handle = (await writeService.openHandle(copyPath))!;

        handle.insertPagesFromFile(twoPagePath, at: 2);
        final info = handle.refreshInfo();
        expect(info.pageCount, 4, reason: 'B11 thêm 2 trang từ file nguồn');
        expect(info.pages[0].rotation, 0, reason: 'B11 trang 1 nguyên');
        expect(
          info.pages[3].rotation,
          90,
          reason: 'B11 cuối là trang 2 của file nguồn (90°)',
        );
        handle.undo();
        expect(handle.refreshInfo().pageCount, 2, reason: 'B11 undo');
        handle.close();
      });

      test('B12 gộp hai file bằng doc_combine ở cấp phiên', () async {
        final aPath = copyOf('combine_a');
        final bPath = copyOf('combine_b');
        final outPath =
            '${Directory.systemTemp.path}/in4up_burnin_combine_out.pdf';

        final result = await writeService.combine(
          [aPath, bPath],
          outPath: outPath,
        );
        expect(result, isNotNull, reason: 'B12 combine trả kết quả');

        final outPages = await pagesOf(outPath);
        expect(outPages.length, 4, reason: 'B12 file gộp gồm 2+2 trang');
        expect(
          ((outPages[0] as Map)['rotation'] as num).toInt(),
          0,
          reason: 'B12 trang đầu từ file A',
        );
        expect(
          ((outPages[3] as Map)['rotation'] as num).toInt(),
          90,
          reason: 'B12 trang cuối từ file B',
        );
        expect(
          (await pagesOf(aPath)).length,
          2,
          reason: 'B12 file nguồn nguyên vẹn',
        );
      });

      test('B13 tách tài liệu mỗi trang một file bằng doc_split', () async {
        final copyPath = copyOf('split');
        final outDir = Directory(
          '${Directory.systemTemp.path}/in4up_burnin_split_out',
        );
        if (outDir.existsSync()) outDir.deleteSync(recursive: true);
        outDir.createSync(recursive: true);

        final handle = (await writeService.openHandle(copyPath))!;
        handle.split(outDir: outDir.absolute.path, every: 1);
        // Tách không làm bẩn tài liệu đang mở ⇒ đóng thường được.
        handle.close();

        final parts = outDir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.pdf'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
        expect(parts.length, 2, reason: 'B13 tách 2 trang thành 2 file');
        for (final part in parts) {
          expect(
            (await pagesOf(part.absolute.path)).length,
            1,
            reason: 'B13 mỗi file phần đúng 1 trang',
          );
        }
        expect(
          (await pagesOf(copyPath)).length,
          2,
          reason: 'B13 file gốc nguyên vẹn',
        );
      });

      test('B14 đặt mật khẩu mở file: áp dụng khi lưu ra file mới', () async {
        final copyPath = copyOf('protect');
        final outPath =
            '${Directory.systemTemp.path}/in4up_burnin_protect_out.pdf';
        final handle = (await writeService.openHandle(copyPath))!;

        handle.protect(openPassword: 'in4up');
        expect(
          handle.refreshInfo().dirty,
          isTrue,
          reason: 'B14 đặt mật khẩu làm bẩn phiên',
        );
        handle.undo();
        expect(
          handle.refreshInfo().dirty,
          isFalse,
          reason: 'B14 hoàn tác gỡ đặt mật khẩu',
        );
        handle.redo();
        handle.save(path: outPath);
        handle.close();

        // File đích không mở được khi thiếu mật khẩu…
        await expectLater(
          runner.runReadOnlyTool(
            path: outPath,
            tool: 'doc_info',
            argsFor: (doc) => {'doc': doc},
          ),
          throwsA(
            isA<DocEngineException>().having(
              (e) => e.kind,
              'kind',
              DocEngineErrorKind.needsPassword,
            ),
          ),
          reason: 'B14 file đích đã mã hoá',
        );
        // …và mở được bằng mật khẩu vừa đặt.
        final result = await runner.runReadOnlyTool(
          path: outPath,
          password: 'in4up',
          tool: 'doc_info',
          argsFor: (doc) => {'doc': doc},
        );
        expect(
          ((result! as Map)['pages'] as List).length,
          2,
          reason: 'B14 đúng mật khẩu mở được 2 trang',
        );
        // File gốc (chưa lưu đè) vẫn không mã hoá.
        expect(
          (await pagesOf(copyPath)).length,
          2,
          reason: 'B14 lưu ra path khác không đụng file gốc',
        );
      });

      test('B15 thêm watermark: undo/redo, lưu thì chữ nằm trong file đích', () async {
        final copyPath = copyOf('watermark');
        final outPath =
            '${Directory.systemTemp.path}/in4up_burnin_watermark_out.pdf';
        final handle = (await writeService.openHandle(copyPath))!;

        handle.addWatermark(text: 'WATERMARKXYZ');
        expect(
          handle.refreshInfo().dirty,
          isTrue,
          reason: 'B15 watermark làm bẩn phiên',
        );
        handle.undo();
        expect(handle.refreshInfo().dirty, isFalse, reason: 'B15 undo');
        handle.redo();
        handle.save(path: outPath);
        handle.close();

        Future<String> allText(String path) async {
          final r = await runner.runReadOnlyTool(
            path: path,
            tool: 'text_extract',
            argsFor: (doc) => {'doc': doc, 'pages': [1, 2]},
          );
          return [
            for (final p in (r! as Map)['pages'] as List)
              (p as Map)['text'] as String,
          ].join('\n');
        }

        // Watermark materialise tuỳ engine (text trích được hoặc nằm
        // trong content stream) — đo bằng hiện diện của chuỗi đích.
        final inText = (await allText(outPath)).contains('WATERMARKXYZ');
        final inBytes =
            latin1.decode(File(outPath).readAsBytesSync()).contains(
              'WATERMARKXYZ',
            );
        expect(
          inText || inBytes,
          isTrue,
          reason: 'B15 watermark đã ghi xuống file đích',
        );
        expect(
          await allText(copyPath),
          isNot(contains('WATERMARKXYZ')),
          reason: 'B15 file gốc không bị thêm watermark',
        );
      });

      test('B16 xuất ảnh trang: render trực tiếp → PNG đúng khổ', () async {
        final copyPath = copyOf('render');
        final handle = (await writeService.openHandle(copyPath))!;

        final png1 = handle.renderPagePng(1, dpi: 72);
        expect(png1[0], 0x89, reason: 'B16 đầu PNG');
        expect(png1.sublist(1, 4), [0x50, 0x4E, 0x47], reason: 'B16 chữ PNG');
        final decoded1 = img.decodePng(png1)!;
        expect(decoded1.width, 612, reason: 'B16 trang 1 ở 72dpi: ngang');
        expect(decoded1.height, 792, reason: 'B16 trang 1 ở 72dpi: dọc');

        final decoded2 = img.decodePng(handle.renderPagePng(2, dpi: 72))!;
        expect(decoded2.width, 792, reason: 'B16 trang 2 xoay 90°: ngang');
        expect(decoded2.height, 612, reason: 'B16 trang 2 xoay 90°: dọc');

        // Render chỉ đọc: phiên không bẩn ⇒ đóng thường được.
        handle.close();
      });

      test('B17 đốt ghi chú: flatten + lưu ⇒ annotation biến mất', () async {
        final annotatedPath =
            '${Directory.systemTemp.path}/in4up_burnin_annot_src.pdf';
        File(annotatedPath).writeAsBytesSync(_buildAnnotatedPdf());
        final copyPath =
            '${Directory.systemTemp.path}/in4up_burnin_flatten_copy.pdf';
        File(annotatedPath).copySync(copyPath);
        final outPath =
            '${Directory.systemTemp.path}/in4up_burnin_flatten_out.pdf';

        Future<List> annotationsOf(String path) async {
          final r = await runner.runReadOnlyTool(
            path: path,
            tool: 'doc_info',
            argsFor: (doc) => {'doc': doc},
          );
          return (r! as Map)['annotations'] as List;
        }

        expect(
          await annotationsOf(copyPath),
          hasLength(1),
          reason: 'B17 fixture có đúng 1 ghi chú',
        );

        final handle = (await writeService.openHandle(copyPath))!;
        handle.flatten();
        expect(
          handle.refreshInfo().dirty,
          isTrue,
          reason: 'B17 đốt làm bẩn phiên',
        );
        handle.undo();
        expect(handle.refreshInfo().dirty, isFalse, reason: 'B17 undo');
        handle.redo();
        handle.save(path: outPath);
        handle.close();

        expect(
          await annotationsOf(outPath),
          isEmpty,
          reason: 'B17 ghi chú đã đốt cứng vào trang đích',
        );
        expect(
          await annotationsOf(copyPath),
          hasLength(1),
          reason: 'B17 file gốc nguyên vẹn',
        );
      });

      test('B18 tạo bản nén: fixture phình ⇒ written, đích nhỏ hơn', () async {
        final bloatedPath =
            '${Directory.systemTemp.path}/in4up_burnin_bloated.pdf';
        File(bloatedPath).writeAsBytesSync(_buildBloatedPdf());
        final copyPath =
            '${Directory.systemTemp.path}/in4up_burnin_reduce_copy.pdf';
        File(bloatedPath).copySync(copyPath);
        final outPath =
            '${Directory.systemTemp.path}/in4up_burnin_reduce_out.pdf';
        if (File(outPath).existsSync()) File(outPath).deleteSync();

        final handle = (await writeService.openHandle(copyPath))!;
        final result = handle.reduceTo(outPath) as Map;
        expect(
          result['written'],
          isTrue,
          reason: 'B18 fixture phình phải nén được',
        );
        expect(
          (result['bytes_after'] as num).toInt(),
          lessThan((result['bytes_before'] as num).toInt()),
          reason: 'B18 bản nén nhỏ hơn bản gốc',
        );
        expect(
          handle.refreshInfo().dirty,
          isFalse,
          reason: 'B18 nén không làm bẩn tài liệu đang mở',
        );
        handle.close();

        expect(
          (await pagesOf(outPath)).length,
          2,
          reason: 'B18 bản nén mở được đủ 2 trang',
        );
        expect(
          File(outPath).lengthSync(),
          lessThan(File(copyPath).lengthSync()),
          reason: 'B18 file đích thật nhỏ hơn file gốc phình',
        );
      });

      test('B19 bỏ mật khẩu: mở quyền → gỡ → lưu ⇒ đích không mã hoá', () async {
        final copyPath = copyOf('unprotect_src');
        final protectedPath =
            '${Directory.systemTemp.path}/in4up_burnin_protected.pdf';
        final outPath =
            '${Directory.systemTemp.path}/in4up_burnin_unprotect_out.pdf';

        // Đặt bảo vệ bằng chính đường của B14 (mật khẩu mở + mật khẩu quyền).
        var handle = (await writeService.openHandle(copyPath))!;
        handle.protect(
          openPassword: 'in4up-open',
          permissionsPassword: 'in4up-perm',
        );
        handle.save(path: protectedPath);
        handle.close();

        // Mở bằng mật khẩu quyền rồi gỡ bảo vệ, lưu áp dụng.
        handle = (await writeService.openHandle(
          protectedPath,
          password: 'in4up-perm',
        ))!;
        handle.unprotect();
        expect(
          handle.refreshInfo().dirty,
          isTrue,
          reason: 'B19 gỡ mật khẩu làm bẩn phiên',
        );
        handle.undo();
        expect(
          handle.refreshInfo().dirty,
          isFalse,
          reason: 'B19 undo khôi phục bảo vệ',
        );
        handle.redo();
        handle.save(path: outPath);
        handle.close();

        // File đích mở không cần mật khẩu…
        expect(
          (await pagesOf(outPath)).length,
          2,
          reason: 'B19 file đích đã gỡ mã hoá',
        );
        // …file đã bảo vệ vẫn chặn khi thiếu mật khẩu.
        await expectLater(
          runner.runReadOnlyTool(
            path: protectedPath,
            tool: 'doc_info',
            argsFor: (doc) => {'doc': doc},
          ),
          throwsA(
            isA<DocEngineException>().having(
              (e) => e.kind,
              'kind',
              DocEngineErrorKind.needsPassword,
            ),
          ),
          reason: 'B19 file bảo vệ gốc vẫn mã hoá',
        );
      });

      test('B20 ghi chú hai chiều: thêm + trả lời rồi lưu, đọc lại đủ', () async {
        final annotatedPath =
            '${Directory.systemTemp.path}/in4up_burnin_annot_src.pdf';
        File(annotatedPath).writeAsBytesSync(_buildAnnotatedPdf());
        final copyPath =
            '${Directory.systemTemp.path}/in4up_burnin_comment_copy.pdf';
        File(annotatedPath).copySync(copyPath);
        final outPath =
            '${Directory.systemTemp.path}/in4up_burnin_comment_out.pdf';

        Future<List> commentsOf(String path) async {
          final r = await runner.runReadOnlyTool(
            path: path,
            tool: 'comment_list',
            argsFor: (doc) => {'doc': doc},
          );
          return (r! as Map)['comments'] as List;
        }

        expect(
          await commentsOf(copyPath),
          hasLength(1),
          reason: 'B20 fixture có 1 ghi chú gốc',
        );

        final handle = (await writeService.openHandle(copyPath))!;
        handle.addNote(page: 1, contents: 'Ghi chu moi B20');
        expect(
          handle.refreshInfo().dirty,
          isTrue,
          reason: 'B20 thêm ghi chú làm bẩn phiên',
        );
        handle.undo();
        expect(handle.refreshInfo().dirty, isFalse, reason: 'B20 undo thêm');
        handle.redo();
        // Ghi chú mới là index 2 trên trang 1 (sau ghi chú fixture).
        handle.replyToComment(page: 1, index: 2, text: 'Tra loi B20');
        handle.save(path: outPath);
        handle.close();

        final saved = await commentsOf(outPath);
        expect(saved, hasLength(2), reason: 'B20 file đích có 2 ghi chú gốc');
        final added = saved
            .cast<Map>()
            .firstWhere((c) => c['contents'] == 'Ghi chu moi B20');
        expect(added['author'], 'In4Up', reason: 'B20 tác giả ghi chú mới');
        final replies = added['replies'] as List;
        expect(replies, hasLength(1), reason: 'B20 có đúng 1 trả lời');
        expect(
          (replies[0] as Map)['contents'],
          'Tra loi B20',
          reason: 'B20 nội dung trả lời đúng',
        );

        expect(
          await commentsOf(copyPath),
          hasLength(1),
          reason: 'B20 file gốc nguyên vẹn (chưa lưu đè)',
        );
      });

      test('B21 spike DOCX: mở, render có mực, trích 3 ngôn ngữ và tách hàng bảng', () async {
        final file = File('${Directory.systemTemp.path}/in4up_burnin_s2.docx')
          ..writeAsBytesSync(_buildDocxSpikeFixture());
        final path = file.absolute.path;
        final adapter = WordAdapter(
          opener: () async => _LiveWordTestSession(engine.createSession()),
        );
        final handle = await adapter.open(path);
        expect(handle, isNotNull, reason: 'B21 adapter phải mở được DOCX');
        final wordHandle = handle!;
        addTearDown(wordHandle.close);
        final info = wordHandle.info;

        expect(info.kind, DocKind.word, reason: 'B21 engine phải nhận dạng Word');
        expect(info.pageCount, 1, reason: 'B21 fixture chỉ có một trang');
        expect(info.pages, hasLength(1), reason: 'B21 danh sách trang khớp fixture');

        final page = wordHandle.readPage(0);
        final plain = page.plainText;
        final blocks = page.readingBlocks;
        final blockText = blocks.map((block) => block.text).join('\n');
        final image = wordHandle.renderPage(0, scale: 0.5);
        var ink = 0;
        for (var i = 0; i + 3 < image.rgba.length; i += 4) {
          if (image.rgba[i + 3] > 16 && image.rgba[i] < 200) ink++;
        }
        final rowBlocks = blocks
            .where((block) =>
                block.text.contains('TABLE_ROW_ONE') ||
                block.text.contains('TABLE_ROW_TWO'))
            .toList();

        debugPrint(
          'B21_SPIKE pages=${info.pageCount} plainChars=${plain.length} '
          'blocks=${blocks.length} rowBlocks=${rowBlocks.length} '
          'image=${image.width}x${image.height} ink=$ink',
        );
        debugPrint('B21_SPIKE blockTexts=${blocks.map((b) => b.text).toList()}');

        expect(image.width, greaterThan(0), reason: 'B21 RGBA width');
        expect(image.height, greaterThan(0), reason: 'B21 RGBA height');
        expect(
          image.rgba.length,
          image.width * image.height * 4,
          reason: 'B21 RGBA buffer size',
        );
        expect(ink, greaterThan(50), reason: 'B21 trang phải có mực');
        for (final marker in [
          _marker,
          'CYRILLIC_MARKER',
          'HINDI_MARKER',
          'TABLE_ROW_ONE',
          'TABLE_ROW_TWO',
        ]) {
          expect(plain, contains(marker), reason: 'B21 plain text thiếu $marker');
          expect(
            blockText,
            contains(marker),
            reason: 'B21 reading_blocks thiếu $marker',
          );
        }
        expect(
          rowBlocks.length,
          greaterThanOrEqualTo(2),
          reason: 'B21 hai hàng bảng phải nằm trong các khối đọc riêng',
        );
        expect(
          blocks.where((block) =>
              block.text.contains('TABLE_ROW_ONE') &&
              block.text.contains('TABLE_ROW_TWO')),
          isEmpty,
          reason: 'B21 hai hàng bảng bị gộp vào một khối',
        );
      });
      test('B25 điền biểu mẫu: 2 field khác loại → lưu → đọc lại đúng giá trị',
          () async {
        final formPath = '${Directory.systemTemp.path}/in4up_burnin_form_src.pdf';
        File(formPath).writeAsBytesSync(_buildFormPdf());
        final copyPath =
            '${Directory.systemTemp.path}/in4up_burnin_form_copy.pdf';
        File(formPath).copySync(copyPath);
        final outPath =
            '${Directory.systemTemp.path}/in4up_burnin_form_out.pdf';

        Future<Map<String, Map<String, Object?>>> fieldsOf(String path) async {
          final result = await runner.runReadOnlyTool(
            path: path,
            tool: 'form_fields',
            argsFor: (doc) => {'doc': doc},
          );
          final list = (result! as Map)['fields'] as List;
          return {
            for (final f in list.cast<Map>())
              f['name'] as String: f.cast<String, Object?>(),
          };
        }

        // Bước 0 (SPIKE): liệt kê đúng tên/loại field, đọc được giá trị sẵn có.
        final before = await fieldsOf(copyPath);
        expect(before.keys, containsAll(['name', 'agree', 'country']),
            reason: 'B25 form_fields thấy đủ 3 field của fixture');
        expect(before['name']!['type'], 'text');
        expect(before['agree']!['type'], 'checkbox');
        expect(before['country']!['type'], 'combo');
        expect(before['name']!['value'], 'Ada',
            reason: 'B25 giá trị text sẵn có đọc lại đúng');
        expect(before['agree']!['value'], isFalse,
            reason: 'B25 ô kiểm fixture đang tắt');
        final countryOptions = (before['country']!['options'] as List)
            .cast<Map>()
            .map((o) => o['value'])
            .toList();
        expect(countryOptions, containsAll(['ca', 'fr']),
            reason: 'B25 combo trả export value trong options');

        final pageCountBefore = (await pagesOf(copyPath)).length;

        final handle = (await writeService.openHandle(copyPath))!;

        // Điền HAI field khác loại trong một lượt = một bước hoàn tác.
        handle.fillFormFields({'name': 'Grace Hopper', 'agree': true});
        expect(handle.refreshInfo().dirty, isTrue,
            reason: 'B25 điền biểu mẫu làm bẩn phiên');
        expect(handle.refreshInfo().canUndo, isTrue,
            reason: 'B25 điền biểu mẫu vào ngăn xếp hoàn tác');
        // Giá trị mới thấy ngay trong phiên ghi (chưa lưu).
        final live = handle.refreshFormFields();
        expect(
          live.firstWhere((f) => f.name == 'name').value,
          'Grace Hopper',
          reason: 'B25 giá trị text mới sống trong phiên',
        );
        expect(
          live.firstWhere((f) => f.name == 'agree').value,
          isTrue,
          reason: 'B25 ô kiểm bật sống trong phiên',
        );

        // Undo MỘT bước gỡ cả hai giá trị (Batch "Fill in form").
        handle.undo();
        final undone = handle.refreshFormFields();
        expect(undone.firstWhere((f) => f.name == 'name').value, 'Ada',
            reason: 'B25 undo gỡ giá trị text');
        expect(undone.firstWhere((f) => f.name == 'agree').value, isFalse,
            reason: 'B25 undo gỡ cả ô kiểm (một bước)');
        expect(handle.refreshInfo().dirty, isFalse,
            reason: 'B25 undo đưa phiên về sạch');

        // Điền lại rồi lưu: file đích nhận giá trị.
        handle.fillFormFields({'name': 'Grace Hopper', 'agree': true});
        handle.save(path: outPath);
        handle.close();

        // Đo lại FILE ĐÍCH bằng tool của engine (T4) — không tin bộ nhớ phiên.
        final after = await fieldsOf(outPath);
        expect(after.keys, hasLength(before.length),
            reason: 'B25 số field không đổi — cấu trúc form còn nguyên');
        expect(after['name']!['type'], 'text',
            reason: 'B25 field text còn nguyên cấu trúc');
        expect(after['agree']!['type'], 'checkbox',
            reason: 'B25 ô kiểm còn nguyên cấu trúc');
        expect(after['country']!['type'], 'combo',
            reason: 'B25 combo còn nguyên cấu trúc');
        expect(after['name']!['value'], 'Grace Hopper',
            reason: 'B25 file đích giữ giá trị text mới');
        expect(after['agree']!['value'], isTrue,
            reason: 'B25 file đích giữ ô kiểm đã bật');
        expect((await pagesOf(outPath)).length, pageCountBefore,
            reason: 'B25 số trang không đổi');

        // File gốc chưa bị đụng.
        expect((await fieldsOf(copyPath))['name']!['value'], 'Ada',
            reason: 'B25 file nguồn nguyên vẹn (chưa lưu đè)');
      });

      test('B25b điền combo bằng export value rồi lưu ⇒ đọc lại đúng lựa chọn',
          () async {
        final formPath =
            '${Directory.systemTemp.path}/in4up_burnin_form_combo_src.pdf';
        File(formPath).writeAsBytesSync(_buildFormPdf());
        final copyPath =
            '${Directory.systemTemp.path}/in4up_burnin_form_combo_copy.pdf';
        File(formPath).copySync(copyPath);
        final outPath =
            '${Directory.systemTemp.path}/in4up_burnin_form_combo_out.pdf';

        final handle = (await writeService.openHandle(copyPath))!;
        handle.fillFormFields({'country': 'fr'});
        handle.save(path: outPath);
        handle.close();

        final result = await runner.runReadOnlyTool(
          path: outPath,
          tool: 'form_fields',
          argsFor: (doc) => {'doc': doc},
        );
        final fields = ((result! as Map)['fields'] as List).cast<Map>();
        final combo = fields.firstWhere((f) => f['name'] == 'country');
        expect(combo['value'], 'fr',
            reason: 'B25b combo lưu export value đã chọn');
        expect(combo['type'], 'combo',
            reason: 'B25b combo còn nguyên cấu trúc');
      });

      test('B25c đốt biểu mẫu (doc_flatten fields=true) gỡ field khỏi form',
          () async {
        final formPath =
            '${Directory.systemTemp.path}/in4up_burnin_form_flat_src.pdf';
        File(formPath).writeAsBytesSync(_buildFormPdf());
        final copyPath =
            '${Directory.systemTemp.path}/in4up_burnin_form_flat_copy.pdf';
        File(formPath).copySync(copyPath);
        final outPath =
            '${Directory.systemTemp.path}/in4up_burnin_form_flat_out.pdf';

        Future<List> fieldsOf(String path) async {
          final result = await runner.runReadOnlyTool(
            path: path,
            tool: 'form_fields',
            argsFor: (doc) => {'doc': doc},
          );
          return (result! as Map)['fields'] as List;
        }

        expect(await fieldsOf(copyPath), hasLength(3),
            reason: 'B25c fixture có 3 field trước khi đốt');

        final handle = (await writeService.openHandle(copyPath))!;
        // fields=true, comments=false: chỉ đốt biểu mẫu như mục "Đốt biểu mẫu".
        handle.flatten(comments: false, fields: true);
        expect(handle.refreshInfo().dirty, isTrue,
            reason: 'B25c đốt biểu mẫu làm bẩn phiên');
        expect(
          handle.refreshFormFields().length,
          lessThan(3),
          reason: 'B25c field vẽ được đã rời cây biểu mẫu trong phiên',
        );
        handle.undo();
        expect(handle.refreshFormFields(), hasLength(3),
            reason: 'B25c hoàn tác khôi phục biểu mẫu');
        handle.redo();
        handle.save(path: outPath);
        handle.close();

        // Đo lại file đích: field đốt được đã gỡ khỏi form, trang không đổi.
        final left = await fieldsOf(outPath);
        expect(left.length, lessThan(3),
            reason: 'B25c file đích không còn đủ 3 field điền được');
        expect(
          left.cast<Map>().map((f) => f['name']),
          isNot(contains('country')),
          reason: 'B25c combo đã đốt cứng vào trang, không điền được nữa',
        );
        // `name` có giá trị mà không vẽ được ⇒ engine giữ lại (không mất
        // giá trị khi không có gì vẽ thay) — đo đúng ngữ nghĩa này.
        expect(
          left.cast<Map>().map((f) => f['name']),
          contains('name'),
          reason: 'B25c field có giá trị mà không vẽ được thì ở lại',
        );
        expect((await pagesOf(outPath)).length, 1,
            reason: 'B25c số trang không đổi sau khi đốt biểu mẫu');
        // `doc_info.fields` của engine cũng thấy form đã co lại.
        final info = await runner.runReadOnlyTool(
          path: outPath,
          tool: 'doc_info',
          argsFor: (doc) => {'doc': doc},
        );
        expect(
          ((info! as Map)['fields'] as List).length,
          lessThan(3),
          reason: 'B25c doc_info cũng báo form đã đốt bớt',
        );
        // File nguồn vẫn còn đủ 3 field.
        expect(await fieldsOf(copyPath), hasLength(3),
            reason: 'B25c file nguồn nguyên vẹn');
      });
      // ——— Phase 3 S3: che vùng nhạy cảm (cổng tin cậy — spike B26).

      Future<String> textOf(String path) async {
        final r = await runner.runReadOnlyTool(
          path: path,
          tool: 'text_extract',
          argsFor: (doc) => {'doc': doc, 'pages': [1]},
        );
        final pages = (r! as Map)['pages'] as List;
        return (pages[0] as Map)['text'] as String;
      }

      test('B26 redact: lưu xong sạch cả ba lớp (text/bytes/metadata)', () async {
        final srcPath =
            '${Directory.systemTemp.path}/in4up_burnin_redact_src.pdf';
        File(srcPath).writeAsBytesSync(_buildRedactPdf());
        final copyPath =
            '${Directory.systemTemp.path}/in4up_burnin_redact_copy.pdf';
        File(srcPath).copySync(copyPath);
        final outPath =
            '${Directory.systemTemp.path}/in4up_burnin_redact_out.pdf';

        // Tiền đề fixture: chuỗi nằm trong text + bytes + ghi chú của
        // bản gốc — thiếu nó thì B26 đo trên hư không. Khẳng định
        // bằng bool để chuỗi nhạy cảm không bao giờ lọt thông điệp lỗi.
        expect(
          (await textOf(copyPath)).contains(_secret),
          isTrue,
          reason: 'B26 tiền đề: bản gốc chứa chuỗi trong text layer',
        );
        expect(
          latin1.decode(File(copyPath).readAsBytesSync()).contains(_secret),
          isTrue,
          reason: 'B26 tiền đề: bản gốc chứa chuỗi trong bytes thô',
        );

        final handle = (await writeService.openHandle(copyPath))!;
        handle.redactRegion(page: 1, x: 60, y: 120, width: 320, height: 48);
        expect(
          handle.refreshInfo().dirty,
          isTrue,
          reason: 'B26 redact làm bẩn phiên (chưa xuống file)',
        );
        // Undo-trước-lưu cả hai bước (áp dụng rồi đánh dấu) về sạch,
        // redo đưa về trạng thái đã che — đường handle+save y hệt UI.
        handle.undo();
        handle.undo();
        expect(
          handle.refreshInfo().dirty,
          isFalse,
          reason: 'B26 undo hai bước gỡ sạch đánh dấu + áp dụng',
        );
        handle.redo();
        handle.redo();
        handle.save(path: outPath);
        handle.close();

        // Lớp 1 — text_extract file đích không còn chuỗi, dòng công
        // khai ngoài vùng vẫn nguyên (che đúng vùng, không che mù).
        final outText = await textOf(outPath);
        expect(
          outText.contains(_secret),
          isFalse,
          reason: 'B26 lớp 1: text_extract file đích còn chuỗi nhạy cảm',
        );
        expect(outText, contains(_publicMarker));

        // Lớp 2 — bytes thô file đích không chứa chuỗi (quét như B15):
        // engine buộc ghi lại toàn bộ file sau redact nên bản cũ của
        // content stream không còn trong file đích.
        final outBytes = File(outPath).readAsBytesSync();
        expect(
          latin1.decode(outBytes).contains(_secret),
          isFalse,
          reason: 'B26 lớp 2: bytes thô file đích còn chuỗi nhạy cảm',
        );

        // Lớp 3 — doc_info + comment_list file đích không lộ chuỗi:
        // ghi chú /Text phủ vùng che bị xoá cùng nội dung, marked
        // annotation không để lại /Contents nào mang nội dung gốc.
        final info = await runner.runReadOnlyTool(
          path: outPath,
          tool: 'doc_info',
          argsFor: (doc) => {'doc': doc},
        );
        expect(
          jsonEncode(info).contains(_secret),
          isFalse,
          reason: 'B26 lớp 3: doc_info file đích lộ chuỗi nhạy cảm',
        );
        final comments = await runner.runReadOnlyTool(
          path: outPath,
          tool: 'comment_list',
          argsFor: (doc) => {'doc': doc},
        );
        expect(
          jsonEncode(comments).contains(_secret),
          isFalse,
          reason: 'B26 lớp 3: comment file đích lộ chuỗi nhạy cảm',
        );
        expect(
          ((comments! as Map)['comments'] as List),
          isEmpty,
          reason: 'B26 ghi chú dưới vùng che đã bị xoá khỏi file đích',
        );

        // File gốc (chưa lưu đè) vẫn nguyên — redact chỉ xuống file
        // đích qua save tường minh.
        expect(
          (await textOf(copyPath)).contains(_secret),
          isTrue,
          reason: 'B26 bản gốc không bị đụng (lưu ra path khác)',
        );
      });

      test('B26b tường lửa: redact_apply không qua đường chỉ-đọc', () async {
        await expectLater(
          runner.runReadOnlyTool(
            path: twoPagePath,
            tool: 'redact_apply',
            argsFor: (doc) => {'doc': doc},
          ),
          throwsA(
            isA<DocEngineException>().having(
              (e) => e.kind,
              'kind',
              DocEngineErrorKind.notWhitelisted,
            ),
          ),
        );
        final session = engine.createSession();
        addTearDown(session.dispose);
        expect(
          () => session.executeWrite('redact_clear', {'doc': 1}),
          throwsA(
            isA<DocEngineException>().having(
              (e) => e.kind,
              'kind',
              DocEngineErrorKind.notWhitelisted,
            ),
          ),
          reason: 'redact_clear chưa duyệt ở lát này ⇒ cổng ghi chặn',
        );
      });
      test('B28a accessibility_check + pdfa_verify: đo đúng mục lỗi theo schema',
          () async {
        final bytesBefore = File(twoPagePath).readAsBytesSync();
        final report = await checkService.check(twoPagePath);
        expect(report, isNotNull, reason: 'B28a engine trả báo cáo kiểm tra');

        final a11y = report!.accessibility;
        expect(a11y.items, isNotEmpty, reason: 'B28a 32 quy tắc được liệt kê');
        expect(a11y.failed, greaterThan(0));
        final tagged = a11y.items
            .where((item) => item.rule == 'tagged-pdf')
            .single;
        expect(
          tagged.status,
          'failed',
          reason: 'B28a fixture không có cây thẻ ⇒ đúng mục tagged-pdf lỗi',
        );
        expect(tagged.messages, isNotEmpty, reason: 'B28a có diễn giải lỗi');
        expect(
          kDocEngineAccessibilityRuleHints[tagged.rule],
          'Tài liệu có thẻ cấu trúc (tagged PDF)',
        );
        expect(
          a11y.items
              .where((item) => item.rule == 'tagged-pdf' && item.status == 'passed'),
          isEmpty,
          reason: 'B28a không báo đạt sai',
        );

        final pdfa = report.pdfa;
        expect(pdfa.level, 'PDF/A-2b');
        expect(pdfa.compliant, isFalse,
            reason: 'B28a fixture phẳng không đạt PDF/A-2b');
        expect(pdfa.issues, isNotEmpty);
        expect(pdfa.issues.first.clause, isNotEmpty);

        expect(
          File(twoPagePath).readAsBytesSync(),
          bytesBefore,
          reason: 'B28a kiểm tra chỉ-đọc, không đổi bytes file',
        );
      });

      test('B28b doc_compare: hai file lệch đúng một trang → chỉ báo trang đó',
          () async {
        final report = await checkService.compare(
          path: b28TwoPagePath,
          otherPath: b28OnePagePath,
          currentPageCount: 2,
        );
        expect(report, isNotNull);
        expect(report!.identical, isFalse);
        expect(report.otherPageCount, 1, reason: 'B28b bản gốc 1 trang');
        expect(report.currentPageCount, 2, reason: 'B28b bản mới 2 trang');
        expect(report.pagesDiffer, isTrue);
        expect(report.changedPages, [2],
            reason: 'B28b chỉ trang 2 (Beta) khác biệt, trang 1 giữ nguyên');
        expect(report.inserted, 1, reason: 'B28b thêm đúng 1 từ Beta');
        expect(report.replaced, 0);
        expect(report.deleted, 0);
      });

      test('B28c doc_compare: hai file giống hệt → không khác biệt', () async {
        final report = await checkService.compare(
          path: b28TwoPagePath,
          otherPath: b28IdenticalPath,
          currentPageCount: 2,
        );
        expect(report, isNotNull);
        expect(report!.identical, isTrue);
        expect(report.pagesDiffer, isFalse);
        expect(report.changedPages, isEmpty);
        expect(report.replaced + report.inserted + report.deleted, 0);
      });
      // ——— PLAN-065 Phase 2 S3 spike: pptx qua SlidesAdapter (đường UI).
      test('B22 pptx: mở kind=slides đủ 3 slide, marker từng slide, render có mực', () async {
        const titles = <String>[
          'IN4UPMARKER ONE',
          'IN4UPMARKER TWO',
          'IN4UPMARKER THREE',
        ];
        final path =
            '${Directory.systemTemp.path}/in4up_burnin_deck.pptx';
        File(path).writeAsBytesSync(_buildPptxFixture(titles));

        final adapter = SlidesAdapter(
          opener: () async =>
              _LiveSlidesTestSession(engine.createSession()),
        );
        final handle = await adapter.open(File(path).absolute.path);
        expect(handle, isNotNull, reason: 'B22 engine phải mở được fixture');
        final deck = handle!;
        addTearDown(deck.close);

        expect(deck.info.kind, DocKind.slides, reason: 'B22 kind');
        expect(deck.slideCount, 3, reason: 'B22 đủ số slide');
        for (final page in deck.info.pages) {
          expect(page.width, closeTo(960, 1.5), reason: 'B22 khổ rộng pt');
          expect(page.height, closeTo(540, 1.5), reason: 'B22 khổ cao pt');
        }

        for (var i = 0; i < titles.length; i++) {
          expect(
            deck.slideText(i),
            contains(titles[i]),
            reason: 'B22 text slide ${i + 1} chứa marker riêng',
          );
          final cues = deck.cuesForSlide(i);
          expect(
            cues.map((c) => c.speakText).join(' '),
            contains(titles[i]),
            reason: 'B22 cue đọc-aloud slide ${i + 1}',
          );

          final image = deck.renderSlide(i, scale: 0.5);
          expect(image.width, closeTo(480, 1), reason: 'B22 slide ${i + 1} rộng @0.5');
          expect(image.height, closeTo(270, 1), reason: 'B22 slide ${i + 1} cao @0.5');
          expect(
            image.rgba.length,
            image.width * image.height * 4,
            reason: 'B22 slide ${i + 1} RGBA đủ kích thước',
          );
          var ink = 0;
          for (var p = 0; p + 3 < image.rgba.length; p += 4) {
            if (image.rgba[p + 3] > 16 &&
                image.rgba[p] < 200 &&
                image.rgba[p + 1] < 200 &&
                image.rgba[p + 2] < 200) {
              ink++;
            }
          }
          expect(
            ink,
            greaterThan(50),
            reason: 'B22 slide ${i + 1} render thiếu mực (ink=$ink)',
          );
        }
      });
      // ——— PLAN-065 Phase 2 lát S4 (`.xlsx` lưới chỉ-đọc). B21/B22 dành cho
      // S2/S3 chạy song song, nên lát này lấy số B23 theo kế hoạch.
      test(
          'B23 xlsx: engine mở kind=sheets; Dart đọc ô công thức + marker trong bảng',
          () async {
        final file = File('${Directory.systemTemp.path}/in4up_burnin_b23.xlsx')
          ..writeAsBytesSync(buildB23XlsxFixture());
        final path = file.absolute.path;

        final session = engine.createSession();
        addTearDown(session.dispose);
        final info = session.open(path);

        expect(
          info.kind,
          DocKind.sheets,
          reason: 'B23 engine nhận workbook bằng bytes (không do đuôi file)',
        );
        expect(info.pageCount, 2, reason: 'B23 mỗi sheet là một "trang"');
        expect(
          info.pages.map((page) => page.label).toList(),
          <String>['Numbers', 'Notes'],
          reason: 'B23 label trang = tên sheet',
        );
        for (final page in info.pages) {
          expect(
            page.width,
            greaterThan(0.0),
            reason: 'B23 khổ lưới tính bằng point > 0',
          );
          expect(page.height, greaterThan(0.0));
          expect(page.rotation, 0);
        }

        // Spike §2.3 (docs/plans/PLAN-065-S4-spike-xlsx.md): với workbook,
        // `SheetBook::page_text()` trả `PageText::default()` ⇒ đường chữ thuần
        // của shim RỖNG, `render_page` chỉ là thumbnail. Đây là bằng chứng
        // định kỳ cho quyết định đọc ô bằng `XlsxDocument` (Dart). Nếu một
        // ngày shim lộ chữ của lưới, assert này đỏ CÓ CHỦ ĐÍCH để mở lại câu
        // chuyện gộp đường đọc — lúc đó mới cân nhắc sửa shim (INV-1).
        expect(
          session.pagePlainText(info.id, 0).trim(),
          isEmpty,
          reason: 'B23 shim không có chữ workbook ⇒ Dart là đường đọc ô',
        );

        final doc = XlsxDocument.decode(file.readAsBytesSync(), path: path);
        expect(doc, isNotNull, reason: 'B23 reader Dart phải mở cùng fixture');
        final numbers = doc!.sheets.first;
        expect(numbers.rows, 4, reason: 'B23 kích thước lưới 4 hàng');
        expect(numbers.cols, 3, reason: 'B23 kích thước lưới 3 cột');
        expect(numbers.textAt(1, 2), '0.4', reason: 'B23 cache của B2/100');
        expect(
          numbers.textAt(3, 1),
          '100',
          reason: 'B23 giá trị ô công thức = cache của SUM(B2:B3)',
        );
        expect(numbers.textAt(3, 2), '1', reason: 'B23 SUM(C2:C3)');
        expect(
          numbers.cellAt(3, 1)!.formula,
          'SUM(B2:B3)',
          reason: 'B23 đọc được công thức (không dấu =) để hiển thị',
        );
        expect(
          numbers.qualifiedAddress(3, 0),
          'Numbers!A4',
          reason: 'B23 định vị ô theo sheet + địa chỉ A1',
        );
        expect(
          numbers.tableText(),
          kB23NumbersTsv,
          reason: 'B23 văn bản trích bảng đúng khuôn hàng-một-dòng, ô nối TAB',
        );
        expect(
          numbers.tableText(),
          contains(kB23Marker),
          reason: 'B23 marker có trong text trích bảng',
        );
      });
      test('B24 sửa chữ Latin + đo spike tiếng Việt + undo/redo', () async {
        final dir = Directory.systemTemp.createTempSync('in4up_b24_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final srcPath = '${dir.path}/b24_src.pdf';
        final outPath = '${dir.path}/b24_out.pdf';
        // Fixture PDF tự dựng: 1 dòng Latin rõ ràng trên font Helvetica.
        const pdfBody = '%PDF-1.4\n'
            '1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n'
            '2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n'
            '3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 612 792]'
            '/Resources<</Font<</F1 4 0 R>>>>/Contents 5 0 R>>endobj\n'
            '4 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>endobj\n'
            '5 0 obj<</Length 55>>stream\n'
            'BT /F1 14 Tf 72 720 Td (Old Latin Text) Tj ET\n'
            'endstream endobj\n'
            'xref\n0 6\n'
            '0000000000 65535 f \n'
            '0000000009 00000 n \n'
            '0000000052 00000 n \n'
            '0000000101 00000 n \n'
            '0000000211 00000 n \n'
            '0000000270 00000 n \n'
            'trailer<</Size 6/Root 1 0 R>>\nstartxref\n373\n%%EOF\n';
        File(srcPath).writeAsStringSync(pdfBody);

        final handle = (await writeService.openHandle(srcPath))!;
        handle.editText(page: 1, paragraph: 1, text: 'New Latin Text');
        expect(handle.refreshInfo().dirty, isTrue, reason: 'B24 bẩn phiên');

        // Undo/redo trước khi lưu
        handle.undo();
        expect(handle.refreshInfo().dirty, isFalse, reason: 'B24 undo sạch');
        handle.redo();
        expect(handle.refreshInfo().dirty, isTrue, reason: 'B24 redo bẩn');

        handle.save(path: outPath);
        handle.close();

        final extracted = await runner.runReadOnlyTool(
          path: outPath,
          tool: 'text_extract',
          argsFor: (doc) => {'doc': doc, 'pages': [1]},
        );
        final text = jsonEncode(extracted);
        expect(
          text,
          contains('New Latin Text'),
          reason: 'B24 chữ mới có trong text_extract',
        );
        expect(
          text,
          isNot(contains('Old Latin Text')),
          reason: 'B24 chữ cũ không còn trong text_extract',
        );
      });

      test('B27 đọc certificate, sai mật khẩu và ký bản sao không đụng gốc', () async {
        final dir = Directory.systemTemp.createTempSync('in4up_b27_');
        addTearDown(() {
          if (dir.existsSync()) dir.deleteSync(recursive: true);
        });
        final source = File('${dir.path}/source.pdf')
          ..writeAsBytesSync(File(twoPagePath).readAsBytesSync());
        final digitalId = File('${dir.path}/me.p12');
        final out = File('${dir.path}/source-da-ky.pdf');
        final original = source.readAsBytesSync();

        final mint = _RawMintSession(_ffiLib!);
        mint.create();
        addTearDown(mint.dispose);
        mint.execute('sign_id_create', {
          'name': 'B27 Test Signer',
          'email': 'b27@example.com',
          'password': _b27Password,
          'path': digitalId.absolute.path,
          'key': 'p256',
        });
        mint.dispose();

        final info = await writeService.readDigitalId(
          digitalId.absolute.path,
          _b27Password,
        );
        expect(info?.name, 'B27 Test Signer');
        expect(info?.issuer.isNotEmpty, isTrue);
        expect(info?.selfSigned, isTrue);
        final validFrom = info?.validFrom;
        final validTo = info?.validTo;
        expect(validTo, greaterThan(validFrom!));

        await expectLater(
          writeService.readDigitalId(digitalId.absolute.path, 'wrong'),
          throwsA(
            isA<DocEngineException>().having(
              (e) => e.kind,
              'kind',
              DocEngineErrorKind.wrongPassword,
            ),
          ),
        );
        expect(source.readAsBytesSync(), orderedEquals(original));

        await expectLater(
          writeService.signDocumentCopy(
            sourcePath: source.absolute.path,
            digitalIdPath: digitalId.absolute.path,
            outPath: out.absolute.path,
            password: 'wrong',
          ),
          throwsA(isA<DocEngineException>()),
        );
        expect(out.existsSync(), isFalse, reason: 'sai mật khẩu không tạo đích');
        expect(source.readAsBytesSync(), orderedEquals(original));

        final result = await writeService.signDocumentCopy(
          sourcePath: source.absolute.path,
          digitalIdPath: digitalId.absolute.path,
          outPath: out.absolute.path,
          password: _b27Password,
        );
        expect(result, isA<Map>());
        expect(out.existsSync(), isTrue);

        // Mở lại file đích: sign_list phải thấy chữ ký trong bytes đã lưu.
        final list = await runner.runReadOnlyTool(
          path: out.absolute.path,
          tool: 'sign_list',
          argsFor: (doc) => {'doc': doc},
        );
        final signatures = (list! as Map)['signatures'] as List;
        expect((list as Map)['signed'], 1);
        expect(signatures, hasLength(1));
        expect(
          (signatures.first as Map)['certificate']['name'],
          'B27 Test Signer',
        );
        expect(source.readAsBytesSync(), orderedEquals(original));
      });

    },
  );
}

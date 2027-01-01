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
//   B22 (PLAN-065 Phase 2 S3 — spike pptx): fixture .pptx 3 slide dựng
//      trong code (ZIP OOXML tối thiểu) — engine mở kind=slides, đủ 3
//      slide 960x540, text từng slide chứa marker riêng, render từng
//      slide ra RGBA đúng khổ theo scale và có mực. Đo qua SlidesAdapter
//      (đường UI sẽ dùng) chứ không qua shim trần.
//
// Chỉ chạy trong lane plan065_corpus.yml (cần IN4UP_DOC_FFI); lane khác
// skip sạch. setUpAll nằm TRONG group (bài học 8c5ab7a).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:in4up/features/great_library/services/doc_engine_tool_runner.dart';
import 'package:in4up/features/great_library/services/doc_engine_write_service.dart';
import 'package:in4up/features/slides/services/slides_adapter.dart';
import 'package:in4up_docs/in4up_docs.dart';

const _marker = 'IN4UPMARKER';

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
  RenderedDocPage renderPage(int doc, int page, double scale) =>
      _session.renderPage(doc, page, scale: scale);

  @override
  void close(int doc, {bool discardChanges = false}) =>
      _session.close(doc, discard: discardChanges);

  @override
  void dispose() => _session.dispose();
}

String _box(List<num> b) => '[${b.join(' ')}]';

String _markerLine(int x, int y) =>
    'BT /F1 22 Tf $x $y Td ($_marker alpha beta) Tj ET';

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
      late String twoPagePath;
      late String encryptedPath;

      setUpAll(() {
        engine = DocumentEngine.load(_ffiLib!);
        runner = DocEngineToolRunner(
          opener: () async => _LiveTestSession(engine.createSession()),
        );
        writeService = DocEngineWriteService(
          opener: () async => _LiveWriteTestSession(engine.createSession()),
        );
        final twoPageFile = File(
          '${Directory.systemTemp.path}/in4up_burnin_two.pdf',
        )..writeAsBytesSync(_buildTwoPagePdf());
        twoPagePath = twoPageFile.absolute.path;
        encryptedPath = File(
          'test/great_library/fixtures/corpus_encrypted.pdf',
        ).absolute.path;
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
    },
  );
}

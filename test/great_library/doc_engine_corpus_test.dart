// S4 corpus đối chiếu (PLAN-065): cùng một file PDF, hai engine.
// pdfrx (PDFium, đường đọc hiện tại của app) làm chuẩn tham chiếu; engine
// Artefact qua shim in4up-doc-ffi làm đối tượng đo. File fixture dựng
// trong code (như pdf_real_viewer_test) — toàn bộ hình học đã biết trước.
//
// NGƯỠNG CHỐT TRƯỚC KHI CHẠY (ghi tại đây + PLAN-065 §10.2):
//   T1 số trang: engine == pdfrx trên mọi fixture.
//   T2 marker 'IN4UPMARKER' có trong text cả hai engine trích.
//   T3 IoU của word-rect engine (đã quy đổi qua lớp S6) so với rect của
//      pdfrx >= 0.50.
//   T4 kích thước trang hiển thị khớp trong sai số 1.5pt.
//   T5 file mã hoá: thiếu mật khẩu cả hai cùng từ chối (engine phải báo
//      kind needsPassword đọc được); đúng mật khẩu cùng mở được.
//   T6 render trên host: đúng kích thước theo scale + có mực (đường font
//      host sống — S6).
//
// Chỉ chạy trong lane plan065_corpus.yml (cần IN4UP_DOC_FFI trỏ tới
// libin4up_doc_ffi.so bản host + PDFium cho pdfrx); lane khác bỏ qua.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_docs/in4up_docs.dart';
import 'package:pdfium_flutter/pdfium_flutter.dart';
import 'package:pdfrx/pdfrx.dart';

const _marker = 'IN4UPMARKER';
const _encPassword = 'in4up';
final _ffiLib = Platform.environment['IN4UP_DOC_FFI'];

typedef _R = ({double left, double top, double right, double bottom});

class _Page {
  const _Page({
    required this.mediaBox,
    this.cropBox,
    this.rotate = 0,
    required this.content,
  });

  final List<num> mediaBox;
  final List<num>? cropBox;
  final int rotate;
  final String content;
}

String _box(List<num> b) => '[${b.join(' ')}]';

String _markerLine(int x, int y) =>
    'BT /F1 22 Tf $x $y Td ($_marker alpha beta) Tj ET';

Uint8List _buildPdf(List<_Page> pages) {
  final kids = [for (var i = 0; i < pages.length; i++) '${4 + i * 2} 0 R'];
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [${kids.join(' ')}] /Count ${pages.length} >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  for (var i = 0; i < pages.length; i++) {
    final p = pages[i];
    final crop = p.cropBox == null ? '' : ' /CropBox ${_box(p.cropBox!)}';
    final rot = p.rotate == 0 ? '' : ' /Rotate ${p.rotate}';
    objects
      ..add('<< /Type /Page /Parent 2 0 R '
          '/MediaBox ${_box(p.mediaBox)}$crop$rot '
          '/Resources << /Font << /F1 3 0 R >> >> '
          '/Contents ${5 + i * 2} 0 R >>')
      ..add('<< /Length ${p.content.length} >>\nstream\n'
          '${p.content}\nendstream');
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

double _iou(_R a, _R b) {
  final l = a.left > b.left ? a.left : b.left;
  final r = a.right < b.right ? a.right : b.right;
  final bot = a.bottom > b.bottom ? a.bottom : b.bottom;
  final top = a.top < b.top ? a.top : b.top;
  final iw = r - l;
  final ih = top - bot;
  final inter = (iw > 0 && ih > 0) ? iw * ih : 0.0;
  double area(_R x) {
    final w = x.right - x.left;
    final h = x.top - x.bottom;
    return (w > 0 && h > 0) ? w * h : 0.0;
  }

  final union = area(a) + area(b) - inter;
  return union <= 0 ? 0 : inter / union;
}

String _writeTemp(String name, Uint8List bytes) {
  final file = File('${Directory.systemTemp.path}/in4up_corpus_$name.pdf')
    ..writeAsBytesSync(bytes);
  return file.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DocumentEngine engine;
  late DocumentSession session;

  Future<_R> pdfrxWordRect(PdfDocument doc, int page, String word) async {
    final text = await doc.pages[page].loadText();
    if (text == null) {
      throw StateError('pdfrx loadText null ở trang $page');
    }
    final start = text.fullText.indexOf(word);
    if (start < 0) {
      throw StateError(
        'pdfrx không thấy "$word" ở trang $page: "${text.fullText}"',
      );
    }
    var left = double.infinity;
    var right = double.negativeInfinity;
    var top = double.negativeInfinity;
    var bottom = double.infinity;
    for (var i = start; i < start + word.length; i++) {
      final r = text.charRects[i];
      if (r.left < left) left = r.left;
      if (r.right > right) right = r.right;
      if (r.top > top) top = r.top;
      if (r.bottom < bottom) bottom = r.bottom;
    }
    return (left: left, top: top, right: right, bottom: bottom);
  }

  _R engineWordRect(DocInfo info, int page, String word) {
    final hits = session.findInPage(info.id, page, word);
    if (hits.isEmpty) {
      throw StateError('engine không thấy "$word" ở trang $page');
    }
    final infoPage = info.pages[page];
    final stored = engineDisplayRectsToStored(
      hits.first.rects,
      displayWidth: infoPage.width,
      displayHeight: infoPage.height,
      rotation: infoPage.rotation,
    );
    final r = stored.first;
    return (left: r.left, top: r.top, right: r.right, bottom: r.bottom);
  }

  Future<void> runCase(
    String name,
    List<_Page> pages, {
    int rectPage = 0,
  }) async {
    final path = _writeTemp(name, _buildPdf(pages));
    final pdoc = await PdfDocument.openFile(path);
    final info = session.open(path);
    addTearDown(() => session.close(info.id));

    // T1: số trang.
    expect(info.pages.length, pdoc.pages.length, reason: 'T1 $name');

    // T4: kích thước hiển thị từng trang.
    for (var i = 0; i < info.pages.length; i++) {
      final ep = info.pages[i];
      final pp = pdoc.pages[i];
      expect(
        (ep.width - pp.width).abs(),
        lessThanOrEqualTo(1.5),
        reason: 'T4 $name trang $i rộng: engine=${ep.width} '
            'pdfrx=${pp.width} (engine cao=${ep.height})',
      );
      expect(
        (ep.height - pp.height).abs(),
        lessThanOrEqualTo(1.5),
        reason: 'T4 $name trang $i cao: engine=${ep.height} '
            'pdfrx=${pp.height}',
      );
    }

    // T2: marker trong text cả hai.
    final pText = await pdoc.pages[rectPage].loadText();
    expect(pText, isNotNull, reason: 'T2 pdfrx $name: loadText null');
    expect(pText!.fullText, contains(_marker), reason: 'T2 pdfrx $name');
    expect(
      session.pagePlainText(info.id, rectPage),
      contains(_marker),
      reason: 'T2 engine $name',
    );

    // T3: IoU word-rect sau quy đổi.
    final eRect = engineWordRect(info, rectPage, _marker);
    final pRect = await pdfrxWordRect(pdoc, rectPage, _marker);
    final iou = _iou(eRect, pRect);
    expect(
      iou,
      greaterThanOrEqualTo(0.5),
      reason: 'T3 $name IoU=$iou engine=$eRect pdfrx=$pRect',
    );
  }

  group(
    'S4 corpus đối chiếu',
    skip: _ffiLib == null ? 'cần IN4UP_DOC_FFI (lane plan065_corpus)' : false,
    () {
      // Khởi tạo ngay trong group: khi group bị skip (lane khác thiếu env),
      // setUpAll không chạy — tránh nổ ở lane không có thư viện native.
      setUpAll(() async {
        engine = DocumentEngine.load(_ffiLib!);
        session = engine.createSession();
        // pdfrx trên host: nạp PDFium từ env + mock path_provider +
        // initialize — đúng khuôn pdf_real_viewer_test (lane panel).
        final nativeLibrary = Platform.environment['PDFIUM_TEST_LIBRARY'];
        expect(nativeLibrary, isNotNull, reason: 'CI must provide PDFium');
        loadPdfium(modulePath: nativeLibrary!);
        final dir = Directory.systemTemp.createTempSync('in4up_corpus_');
        const pathChannel =
            MethodChannel('plugins.flutter.io/path_provider');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
          pathChannel,
          (call) async => dir.path,
        );
        await pdfrxFlutterInitialize(dismissPdfiumWasmWarnings: true);
      });

      tearDownAll(() => session.dispose());

      test('trang thường 612x792', () async {
        await runCase('simple', [
          _Page(mediaBox: [0, 0, 612, 792], content: _markerLine(70, 700)),
        ]);
      });

      test('trang xoay 90', () async {
        await runCase('rot90', [
          _Page(
            mediaBox: [0, 0, 612, 792],
            rotate: 90,
            content: _markerLine(70, 700),
          ),
        ]);
      });

      test('trang xoay 270', () async {
        await runCase('rot270', [
          _Page(
            mediaBox: [0, 0, 612, 792],
            rotate: 270,
            content: _markerLine(70, 700),
          ),
        ]);
      });

      test('CropBox nhỏ hơn MediaBox', () async {
        await runCase('cropbox', [
          _Page(
            mediaBox: [0, 0, 612, 792],
            cropBox: [72, 72, 540, 720],
            content: _markerLine(120, 600),
          ),
        ]);
      });

      test('nhiều trang nhiều khổ, rect ở trang xoay 180', () async {
        await runCase(
          'multipage',
          [
            _Page(mediaBox: [0, 0, 612, 792], content: _markerLine(70, 700)),
            _Page(mediaBox: [0, 0, 420, 595], content: _markerLine(60, 500)),
            _Page(
              mediaBox: [0, 0, 612, 792],
              rotate: 180,
              content: _markerLine(70, 700),
            ),
          ],
          rectPage: 2,
        );
      });

      test('file mã hoá RC4: cùng từ chối, cùng mở đúng mật khẩu', () async {
        // Engine đòi đường dẫn TUYỆT ĐỐI (S4 đo được: open() từ chối
        // đường tương đối) — pdfrx thì nhận cả hai.
        final path =
            '${Directory.current.path}/test/great_library/fixtures/'
            'corpus_encrypted.pdf';
        await expectLater(PdfDocument.openFile(path), throwsA(anything));
        final pdoc = await PdfDocument.openFile(
          path,
          passwordProvider: () => _encPassword,
        );
        final pText = await pdoc.pages.first.loadText();
        expect(pText, isNotNull, reason: 'T5 pdfrx: loadText null');
        expect(pText!.fullText, contains(_marker), reason: 'T5 pdfrx');

        expect(
          () => session.open(path),
          throwsA(
            isA<DocEngineException>().having(
              (e) => e.kind,
              'kind',
              DocEngineErrorKind.needsPassword,
            ),
          ),
          reason: 'T5 engine thiếu mật khẩu phải đọc được',
        );
        final info = session.open(path, password: _encPassword);
        addTearDown(() => session.close(info.id));
        expect(
          session.pagePlainText(info.id, 0),
          contains(_marker),
          reason: 'T5 engine đúng mật khẩu',
        );
      });

      test('render host: đúng khổ theo scale và có mực', () {
        final path = _writeTemp(
          'render',
          _buildPdf([
            _Page(mediaBox: [0, 0, 612, 792], content: _markerLine(70, 700)),
          ]),
        );
        final info = session.open(path);
        addTearDown(() => session.close(info.id));
        final image = session.renderPage(info.id, 0, scale: 0.5);
        expect(image.width, closeTo(306, 1));
        expect(image.height, closeTo(396, 1));
        expect(image.rgba.length, image.width * image.height * 4);
        var ink = 0;
        for (var i = 0; i + 3 < image.rgba.length; i += 4) {
          if (image.rgba[i + 3] > 16 && image.rgba[i] < 200) ink++;
        }
        expect(ink, greaterThan(50), reason: 'T6 thiếu mực — đường font?');
      });
    },
  );
}

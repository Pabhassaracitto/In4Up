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
//
// Chỉ chạy trong lane plan065_corpus.yml (cần IN4UP_DOC_FFI); lane khác
// skip sạch. setUpAll nằm TRONG group (bài học 8c5ab7a).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/great_library/services/doc_engine_tool_runner.dart';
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

void main() {
  group(
    'Phase 1 burn-in qua DocEngineToolRunner',
    skip: _ffiLib == null ? 'cần IN4UP_DOC_FFI (lane plan065_corpus)' : false,
    () {
      late DocEngineToolRunner runner;
      late String twoPagePath;
      late String encryptedPath;

      setUpAll(() {
        final engine = DocumentEngine.load(_ffiLib!);
        runner = DocEngineToolRunner(
          opener: () async => _LiveTestSession(engine.createSession()),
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
    },
  );
}

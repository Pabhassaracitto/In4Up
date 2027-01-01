// Test thuần của DocEngineToolRunner (PLAN-065 Phase 1): opener giả lập
// phiên — kiểm tra thứ tự mở/chạy/đóng/huỷ, chuyển mật khẩu, null khi
// engine vắng, và lỗi engine được ném nguyên vẹn sau khi dọn dẹp.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/great_library/services/doc_engine_tool_runner.dart';
import 'package:in4up_docs/in4up_docs.dart';

class _FakeSession implements DocToolSession {
  final calls = <String>[];
  Object? openError;
  Object? executeError;
  String executeResult = '{"ok":true}';
  var closeCount = 0;
  var disposeCount = 0;
  var openCount = 0;

  @override
  int open(String path, {String? password}) {
    calls.add('open:$path:$password');
    if (openError != null) throw openError!;
    return 7 + openCount++;
  }

  @override
  String executeReadOnly(String name, Map<String, Object?> args) {
    calls.add('exec:$name:${args['doc']}');
    if (executeError != null) throw executeError!;
    return executeResult;
  }

  @override
  void close(int doc) {
    closeCount++;
    calls.add('close:$doc');
  }

  @override
  void dispose() {
    disposeCount++;
    calls.add('dispose');
  }
}

void main() {
  group('DocEngineToolRunner', () {
    test('engine vắng (opener null) → null, không đụng gì', () async {
      final fake = _FakeSession();
      final runner = DocEngineToolRunner(opener: () async => null);
      final result = await runner.runReadOnlyTool(
        path: '/tmp/a.pdf',
        tool: 'doc_info',
        argsFor: (doc) => {'doc': doc},
      );
      expect(result, isNull);
      expect(fake.calls, isEmpty);
    });

    test('thành công: mở → chạy (đúng doc id) → đóng → huỷ, mật khẩu qua', () async {
      final fake = _FakeSession()..executeResult = '{"pages":3}';
      final runner = DocEngineToolRunner(opener: () async => fake);
      final result = await runner.runReadOnlyTool(
        path: '/tmp/a.pdf',
        password: 'matkhau',
        tool: 'doc_info',
        argsFor: (doc) => {'doc': doc},
      );
      expect(result, {'pages': 3});
      expect(fake.calls, [
        'open:/tmp/a.pdf:matkhau',
        'exec:doc_info:7',
        'close:7',
        'dispose',
      ]);
    });

    test('kết quả JSON dạng danh sách được trả nguyên', () async {
      final fake = _FakeSession()..executeResult = '[1,2]';
      final runner = DocEngineToolRunner(opener: () async => fake);
      final result = await runner.runReadOnlyTool(
        path: '/tmp/a.pdf',
        tool: 'text_lines',
        argsFor: (doc) => {'doc': doc, 'page': 1},
      );
      expect(result, [1, 2]);
    });

    test('open ném: lỗi nguyên vẹn, đã huỷ phiên, không đóng tài liệu', () async {
      final fake = _FakeSession()
        ..openError = const DocEngineException(
          kind: DocEngineErrorKind.needsPassword,
        );
      final runner = DocEngineToolRunner(opener: () async => fake);
      await expectLater(
        runner.runReadOnlyTool(
          path: '/tmp/a.pdf',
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
      expect(fake.closeCount, 0);
      expect(fake.disposeCount, 1);
    });

    test('execute ném notWhitelisted: đóng + huỷ rồi mới ném lên', () async {
      final fake = _FakeSession()
        ..executeError = const DocEngineException(
          kind: DocEngineErrorKind.notWhitelisted,
        );
      final runner = DocEngineToolRunner(opener: () async => fake);
      await expectLater(
        runner.runReadOnlyTool(
          path: '/tmp/a.pdf',
          tool: 'doc_close',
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
      expect(fake.calls, [
        'open:/tmp/a.pdf:null',
        'exec:doc_close:7',
        'close:7',
        'dispose',
      ]);
    });
  });

  group('DocEngineToolRunner.runReadOnlyToolWithOther (S5)', () {
    test('mở đúng hai tài liệu, truyền hai id, đóng cả hai rồi huỷ phiên',
        () async {
      final fake = _FakeSession()..executeResult = '{"identical":true}';
      final runner = DocEngineToolRunner(opener: () async => fake);
      final result = await runner.runReadOnlyToolWithOther(
        path: '/tmp/new.pdf',
        password: 'p1',
        otherPath: '/tmp/old.pdf',
        otherPassword: 'p2',
        tool: 'doc_compare',
        argsFor: (doc, other) => {'doc': doc, 'other': other},
      );
      expect(result, {'identical': true});
      expect(fake.calls, [
        'open:/tmp/new.pdf:p1',
        'open:/tmp/old.pdf:p2',
        'exec:doc_compare:7',
        'close:8',
        'close:7',
        'dispose',
      ]);
    });

    test('engine vắng → null, không mở tài liệu nào', () async {
      final runner = DocEngineToolRunner(opener: () async => null);
      final result = await runner.runReadOnlyToolWithOther(
        path: '/tmp/new.pdf',
        otherPath: '/tmp/old.pdf',
        tool: 'doc_compare',
        argsFor: (doc, other) => {'doc': doc, 'other': other},
      );
      expect(result, isNull);
    });

    test('execute lỗi: vẫn đóng đủ hai tài liệu và huỷ phiên', () async {
      final fake = _FakeSession()
        ..executeError = const DocEngineException(
          kind: DocEngineErrorKind.engine,
        );
      final runner = DocEngineToolRunner(opener: () async => fake);
      await expectLater(
        runner.runReadOnlyToolWithOther(
          path: '/tmp/new.pdf',
          otherPath: '/tmp/old.pdf',
          tool: 'doc_compare',
          argsFor: (doc, other) => {'doc': doc, 'other': other},
        ),
        throwsA(isA<DocEngineException>()),
      );
      expect(fake.calls, [
        'open:/tmp/new.pdf:null',
        'open:/tmp/old.pdf:null',
        'exec:doc_compare:7',
        'close:8',
        'close:7',
        'dispose',
      ]);
    });
  });
}

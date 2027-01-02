// PLAN-065 Phase 1 — DocEngineWriteService/Handle với phiên giả:
// rotate/delete/undo/redo/save đi đúng tool + doc id, refreshInfo đọc
// cờ dirty/undo, đóng hai lần chỉ đóng một lần, thao tác sau đóng bị
// chặn tại chỗ (StateError).
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/great_library/services/doc_engine_write_service.dart';
import 'package:in4up_docs/in4up_docs.dart';

class _FakeWriteSession implements DocWriteSession {
  final calls = <String>[];
  Object? openError;
  bool requirePassword = false;
  var disposeCount = 0;

  // Trạng thái tài liệu giả: xoay từng trang + cờ bẩn + ngăn xếp undo.
  var rotations = <int>[0, 0];
  var dirty = false;
  final _undoStack = <({List<int> rotations, bool dirty})>[];
  final _redoStack = <({List<int> rotations, bool dirty})>[];

  void _pushUndo() {
    _undoStack.add((rotations: List.of(rotations), dirty: dirty));
    _redoStack.clear();
  }

  @override
  int open(String path, {String? password}) {
    calls.add('open:$path');
    if (openError != null) throw openError!;
    if (requirePassword && password != 'in4up') {
      throw const DocEngineException(
        kind: DocEngineErrorKind.needsPassword,
      );
    }
    return 5;
  }

  @override
  DigitalIdInfo? digitalIdInfo(String path, String password) => null;

  @override
  String executeReadOnly(String name, Map<String, Object?> args) {
    if (name != 'doc_info') throw StateError('tool không ngờ: $name');
    return jsonEncode({
      'document': {
        'name': 'x.pdf',
        'pages': rotations.length,
        'dirty': dirty,
        'undo': _undoStack.isNotEmpty,
        'redo': _redoStack.isNotEmpty,
      },
      'title': 'T',
      'pages': [
        for (var i = 0; i < rotations.length; i++)
          {
            'page': i + 1,
            'label': '${i + 1}',
            'width': 612,
            'height': 792,
            'rotation': rotations[i],
          },
      ],
    });
  }

  @override
  String executeWrite(String name, Map<String, Object?> args) {
    calls.add('write:$name:${args['doc']}');
    final pages = (args['pages'] as List?)?.cast<int>() ?? const <int>[];
    switch (name) {
      case 'page_rotate':
        _pushUndo();
        final degrees = args['degrees'] as int;
        for (final p in pages) {
          rotations[p - 1] = ((rotations[p - 1] + degrees) % 360 + 360) % 360;
        }
        dirty = true;
      case 'page_delete':
        _pushUndo();
        final sorted = [...pages]..sort((a, b) => b.compareTo(a));
        for (final p in sorted) {
          rotations.removeAt(p - 1);
        }
        dirty = true;
      case 'page_insert_blank':
        _pushUndo();
        rotations.insert((args['at'] as int) - 1, 0);
        dirty = true;
      case 'page_insert_file':
        // Giả: file nguồn luôn đóng góp đúng 1 trang tại `at`.
        _pushUndo();
        rotations.insert((args['at'] as int) - 1, 0);
        dirty = true;
      case 'page_move':
        _pushUndo();
        final to = args['to'] as int;
        final moved = [for (final p in pages) rotations[p - 1]];
        final sortedDesc = [...pages]..sort((a, b) => b.compareTo(a));
        for (final p in sortedDesc) {
          rotations.removeAt(p - 1);
        }
        rotations.insertAll((to - 1).clamp(0, rotations.length), moved);
        dirty = true;
      case 'edit_undo':
        if (_undoStack.isNotEmpty) {
          _redoStack.add((rotations: List.of(rotations), dirty: dirty));
          final prev = _undoStack.removeLast();
          rotations = prev.rotations;
          dirty = prev.dirty;
        }
      case 'edit_redo':
        if (_redoStack.isNotEmpty) {
          _undoStack.add((rotations: List.of(rotations), dirty: dirty));
          final next = _redoStack.removeLast();
          rotations = next.rotations;
          dirty = next.dirty;
        }
      case 'comment_add':
      case 'comment_reply':
        _pushUndo();
        dirty = true;
      case 'doc_unprotect':
        _pushUndo();
        dirty = true;
      case 'doc_reduce':
        return '{"written":true,"bytes_before":100,"bytes_after":50}';
      case 'doc_flatten':
        _pushUndo();
        dirty = true;
      case 'doc_watermark':
        _pushUndo();
        dirty = true;
      case 'doc_protect':
        _pushUndo();
        dirty = true;
      case 'doc_combine':
      case 'doc_split':
        // Giả: gộp/tách ghi ra file ngoài; tài liệu đang mở không đổi.
        break;
      case 'doc_save':
        calls.add('save:${args['path']}');
        dirty = false;
      default:
        throw StateError('tool ghi không ngờ: $name');
    }
    return '{"ok":true}';
  }


  @override
  RenderedDocPage renderPage(int doc, int page, double scale) {
    calls.add('render:$doc:$page');
    return RenderedDocPage(
      width: 2,
      height: 2,
      // 2x2 pixel đỏ đục — đủ để mã hoá PNG thật.
      rgba: Uint8List.fromList(<int>[
        255, 0, 0, 255, 255, 0, 0, 255,
        255, 0, 0, 255, 255, 0, 0, 255,
      ]),
    );
  }

  @override
  void close(int doc, {bool discardChanges = false}) =>
      calls.add('close:$doc:$discardChanges');

  @override
  void dispose() {
    disposeCount++;
    calls.add('dispose');
  }
}

class _FakeDigitalWriteSession extends _FakeWriteSession {
  DigitalIdInfo? info;
  Object? readError;
  Object? signError;
  String? readPath;
  bool? readPasswordMatches;
  String? openedPath;
  bool? sourcePasswordMatches;
  Map<String, Object?>? signArgs;
  bool? signingPasswordMatches;
  bool? lastDiscard;

  @override
  DigitalIdInfo? digitalIdInfo(String path, String password) {
    readPath = path;
    readPasswordMatches = password == 'cert-secret';
    final error = readError;
    if (error != null) throw error;
    return info;
  }

  @override
  int open(String path, {String? password}) {
    openedPath = path;
    sourcePasswordMatches = password == 'pdf-secret';
    return super.open(path, password: password);
  }

  @override
  String executeWrite(String name, Map<String, Object?> args) {
    if (name == 'sign_document') {
      signingPasswordMatches = args['password'] == 'cert-secret';
      signArgs = Map<String, Object?>.of(args)..remove('password');
      final error = signError;
      if (error != null) throw error;
      return jsonEncode({'path': args['out'], 'bytes': 123});
    }
    return super.executeWrite(name, args);
  }

  @override
  void close(int doc, {bool discardChanges = false}) {
    lastDiscard = discardChanges;
    super.close(doc, discardChanges: discardChanges);
  }
}

void main() {
  group('DocEngineWriteService', () {
    test('engine vắng (opener null) → handle null', () async {
      final service = DocEngineWriteService(opener: () async => null);
      expect(await service.openHandle('/tmp/x.pdf'), isNull);
    });

    test('mở hỏng (needsPassword): ném nguyên vẹn + đã huỷ phiên dở', () async {
      final fake = _FakeWriteSession()..requirePassword = true;
      final service = DocEngineWriteService(opener: () async => fake);
      await expectLater(
        service.openHandle('/tmp/x.pdf'),
        throwsA(
          isA<DocEngineException>().having(
            (e) => e.kind,
            'kind',
            DocEngineErrorKind.needsPassword,
          ),
        ),
      );
      expect(fake.disposeCount, 1);
    });

    test('xoay → refresh thấy xoay + dirty + undo; undo/redo ngược lại', () async {
      final fake = _FakeWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final handle = (await service.openHandle('/tmp/x.pdf'))!;

      handle.rotatePages([1], 90);
      var info = handle.refreshInfo();
      expect(info.pages[0].rotation, 90);
      expect(info.dirty, isTrue);
      expect(info.canUndo, isTrue);
      expect(fake.calls, contains('write:page_rotate:5'));

      handle.undo();
      info = handle.refreshInfo();
      expect(info.pages[0].rotation, 0);
      expect(info.dirty, isFalse);
      expect(info.canRedo, isTrue);

      handle.redo();
      expect(handle.refreshInfo().pages[0].rotation, 90);
      handle.close();
    });

    test('xoá trang giảm số trang; lưu hết bẩn và ghi path khi có', () async {
      final fake = _FakeWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final handle = (await service.openHandle('/tmp/x.pdf'))!;

      handle.deletePages([2]);
      expect(handle.refreshInfo().pageCount, 1);
      handle.undo();
      expect(handle.refreshInfo().pageCount, 2);

      handle.rotatePages([2], 90);
      handle.save(path: '/tmp/out.pdf');
      expect(handle.refreshInfo().dirty, isFalse);
      expect(fake.calls, contains('save:/tmp/out.pdf'));
      handle.close();
    });

    test('đóng hai lần chỉ đóng một lần; thao tác sau đóng bị chặn', () async {
      final fake = _FakeWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final handle = (await service.openHandle('/tmp/x.pdf'))!;

      handle.close();
      handle.close();
      expect(fake.calls.where((c) => c == 'close:5:false'), hasLength(1));
      expect(fake.disposeCount, 1);
      expect(() => handle.rotatePages([1], 90), throwsStateError);
      expect(() => handle.refreshInfo(), throwsStateError);
    });

    test('chèn trang trống / từ file / di chuyển đi đúng tool', () async {
      final fake = _FakeWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final handle = (await service.openHandle('/tmp/x.pdf'))!;

      handle.insertBlankPage(2);
      expect(handle.refreshInfo().pageCount, 3);
      expect(fake.calls, contains('write:page_insert_blank:5'));

      handle.movePages([3], 1);
      expect(fake.calls, contains('write:page_move:5'));

      handle.insertPagesFromFile('/tmp/other.pdf', at: 2);
      expect(handle.refreshInfo().pageCount, 4);
      expect(fake.calls, contains('write:page_insert_file:5'));
      handle.close();
    });

    test('tách tài liệu mở + gộp ở cấp phiên đi đúng tool', () async {
      final fake = _FakeWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final handle = (await service.openHandle('/tmp/x.pdf'))!;

      handle.split(outDir: '/tmp/parts', every: 2);
      expect(fake.calls, contains('write:doc_split:5'));

      final combined = await service.combine(
        ['/tmp/x.pdf', '/tmp/y.pdf'],
        outPath: '/tmp/z.pdf',
      );
      expect(combined, isNotNull);
      expect(fake.calls, contains('write:doc_combine:null'));
      handle.close();
    });

    test('đặt mật khẩu đi đúng tool, làm bẩn phiên, undo gỡ bẩn', () async {
      final fake = _FakeWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final handle = (await service.openHandle('/tmp/x.pdf'))!;

      handle.protect(openPassword: 's3cret');
      expect(fake.calls, contains('write:doc_protect:5'));
      expect(handle.refreshInfo().dirty, isTrue);
      handle.undo();
      expect(handle.refreshInfo().dirty, isFalse);
      handle.close();
    });

    test('thêm watermark đi đúng tool và làm bẩn phiên', () async {
      final fake = _FakeWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final handle = (await service.openHandle('/tmp/x.pdf'))!;

      handle.addWatermark(text: 'WATERMARKXYZ');
      expect(fake.calls, contains('write:doc_watermark:5'));
      expect(handle.refreshInfo().dirty, isTrue);
      handle.undo();
      expect(handle.refreshInfo().dirty, isFalse);
      handle.close();
    });

    test('xuất ảnh trang: render qua phiên + mã hoá PNG hợp lệ', () async {
      final fake = _FakeWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final handle = (await service.openHandle('/tmp/x.pdf'))!;

      final png = handle.renderPagePng(1);
      expect(png[0], 0x89);
      expect(png.sublist(1, 4), [0x50, 0x4E, 0x47]);
      expect(fake.calls, contains('render:5:0'));
      expect(handle.refreshInfo().dirty, isFalse, reason: 'render không bẩn');
      handle.close();
    });

    test('đốt ghi chú đi đúng tool và làm bẩn phiên', () async {
      final fake = _FakeWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final handle = (await service.openHandle('/tmp/x.pdf'))!;

      handle.flatten();
      expect(fake.calls, contains('write:doc_flatten:5'));
      expect(handle.refreshInfo().dirty, isTrue);
      handle.undo();
      expect(handle.refreshInfo().dirty, isFalse);
      handle.close();
    });

    test('tạo bản nén đi đúng tool, không làm bẩn phiên', () async {
      final fake = _FakeWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final handle = (await service.openHandle('/tmp/x.pdf'))!;

      final result = handle.reduceTo('/tmp/x-nen.pdf') as Map;
      expect(result['written'], isTrue);
      expect(fake.calls, contains('write:doc_reduce:5'));
      expect(handle.refreshInfo().dirty, isFalse);
      handle.close();
    });

    test('bỏ mật khẩu đi đúng tool và làm bẩn phiên (đối xứng đặt)', () async {
      final fake = _FakeWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final handle = (await service.openHandle('/tmp/x.pdf'))!;

      handle.unprotect();
      expect(fake.calls, contains('write:doc_unprotect:5'));
      expect(handle.refreshInfo().dirty, isTrue);
      handle.undo();
      expect(handle.refreshInfo().dirty, isFalse);
      handle.close();
    });

    test('thêm ghi chú + trả lời đi đúng tool và làm bẩn phiên', () async {
      final fake = _FakeWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final handle = (await service.openHandle('/tmp/x.pdf'))!;

      handle.addNote(page: 2, contents: 'Chú thích mới');
      expect(fake.calls, contains('write:comment_add:5'));
      expect(handle.refreshInfo().dirty, isTrue);

      handle.replyToComment(page: 2, index: 1, text: 'Đã rõ');
      expect(fake.calls, contains('write:comment_reply:5'));
      handle.close();
    });

    test('close(discardUnsavedChanges) truyền cờ huỷ thay đổi xuống phiên', () async {
      final fake = _FakeWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final handle = (await service.openHandle('/tmp/x.pdf'))!;
      handle.close(discardUnsavedChanges: true);
      expect(fake.calls, contains('close:5:true'));
    });

    test('S4a default destination và absolute path fail-closed', () {
      expect(
        defaultDigitalSignaturePath('/tmp/bao cao.pdf'),
        '/tmp/bao cao-da-ky.pdf',
      );
      expect(
        () => defaultDigitalSignaturePath('relative.pdf'),
        throwsArgumentError,
      );
    });

    test('S4a đọc certificate: null khi vắng, wrongPassword được giữ', () async {
      final absent = DocEngineWriteService(opener: () async => null);
      expect(await absent.readDigitalId('/tmp/me.p12', 'x'), isNull);

      final fake = _FakeDigitalWriteSession()
        ..info = const DigitalIdInfo(
          name: 'Test Signer',
          issuer: 'Test CA',
          validFrom: 10,
          validTo: 20,
          selfSigned: true,
          sha256: 'AA:BB',
        );
      final service = DocEngineWriteService(opener: () async => fake);
      final info = await service.readDigitalId('/tmp/me.p12', 'cert-secret');
      expect(info?.name, 'Test Signer');
      expect(fake.readPath, '/tmp/me.p12');
      expect(fake.readPasswordMatches, isTrue);
      expect(fake.disposeCount, 1);

      final wrong = _FakeDigitalWriteSession()
        ..readError = const DocEngineException(
          kind: DocEngineErrorKind.wrongPassword,
        );
      final wrongService = DocEngineWriteService(opener: () async => wrong);
      await expectLater(
        wrongService.readDigitalId('/tmp/me.p12', 'wrong'),
        throwsA(
          isA<DocEngineException>().having(
            (e) => e.kind,
            'kind',
            DocEngineErrorKind.wrongPassword,
          ),
        ),
      );
      expect(wrong.disposeCount, 1);
    });

    test('S4a ký bản sao dùng phiên riêng và đúng absolute id/out', () async {
      final fake = _FakeDigitalWriteSession();
      final service = DocEngineWriteService(opener: () async => fake);
      final result = await service.signDocumentCopy(
        sourcePath: '/tmp/x.pdf',
        digitalIdPath: '/tmp/me.p12',
        outPath: '/tmp/x-da-ky.pdf',
        password: 'cert-secret',
        sourcePassword: 'pdf-secret',
      );
      expect(result, isA<Map>());
      expect(fake.openedPath, '/tmp/x.pdf');
      expect(fake.sourcePasswordMatches, isTrue);
      expect(fake.signArgs?['doc'], 5);
      expect(fake.signArgs?['id'], '/tmp/me.p12');
      expect(fake.signArgs?['out'], '/tmp/x-da-ky.pdf');
      expect(fake.signingPasswordMatches, isTrue);
      expect(fake.signArgs, isNot(contains('password')));
      expect(fake.lastDiscard, isTrue);
      expect(fake.disposeCount, 1);
    });

    test('S4a map sai mật khẩu P12 khi sign_document về wrongPassword', () async {
      final fake = _FakeDigitalWriteSession()
        ..signError = const DocEngineException(
          kind: DocEngineErrorKind.engine,
          engineMessage: 'the digital ID password is incorrect',
        );
      final service = DocEngineWriteService(opener: () async => fake);
      await expectLater(
        service.signDocumentCopy(
          sourcePath: '/tmp/x.pdf',
          digitalIdPath: '/tmp/me.p12',
          outPath: '/tmp/x-da-ky.pdf',
          password: 'wrong',
        ),
        throwsA(
          isA<DocEngineException>().having(
            (e) => e.kind,
            'kind',
            DocEngineErrorKind.wrongPassword,
          ),
        ),
      );
      expect(fake.lastDiscard, isTrue);
      expect(fake.disposeCount, 1);
    });

    test('S4a không cho out trùng nguồn/chứng chỉ hoặc path tương đối', () async {
      var openerCalls = 0;
      final service = DocEngineWriteService(
        opener: () async {
          openerCalls++;
          return _FakeWriteSession();
        },
      );
      await expectLater(
        service.signDocumentCopy(
          sourcePath: '/tmp/x.pdf',
          digitalIdPath: '/tmp/me.p12',
          outPath: '/tmp/x.pdf',
          password: 'x',
        ),
        throwsArgumentError,
      );
      await expectLater(
        service.signDocumentCopy(
          sourcePath: '/tmp/x.pdf',
          digitalIdPath: '/tmp/me.p12',
          outPath: '/tmp/me.p12',
          password: 'x',
        ),
        throwsArgumentError,
      );
      await expectLater(
        service.signDocumentCopy(
          sourcePath: 'relative.pdf',
          digitalIdPath: '/tmp/me.p12',
          outPath: '/tmp/x-da-ky.pdf',
          password: 'x',
        ),
        throwsArgumentError,
      );
      expect(openerCalls, 0);
    });
  });
}

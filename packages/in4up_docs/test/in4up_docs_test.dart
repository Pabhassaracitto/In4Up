// Test thuần của in4up_docs: map lỗi, whitelist hai lớp, tên file thư viện
// theo OS và phân tích JSON của shim. Không nạp thư viện native thật (chưa
// có trên máy CI test thuần) — đường FFI được chứng minh ở workflow build
// Rust của PLAN-065.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_docs/in4up_docs.dart';

void main() {
  group('DocumentEngine.libraryFileNameFor', () {
    test('đúng tên file shim theo OS', () {
      expect(DocumentEngine.libraryFileNameFor('android'),
          'libin4up_doc_ffi.so');
      expect(DocumentEngine.libraryFileNameFor('linux'),
          'libin4up_doc_ffi.so');
      expect(DocumentEngine.libraryFileNameFor('windows'),
          'in4up_doc_ffi.dll');
      expect(DocumentEngine.libraryFileNameFor('macos'),
          'libin4up_doc_ffi.dylib');
      expect(DocumentEngine.libraryFileNameFor('ios'),
          'libin4up_doc_ffi.dylib');
    });
  });

  group('kindFromStatus / messageKeyForKind', () {
    test('map đủ mã của shim', () {
      expect(kindFromStatus(-1), DocEngineErrorKind.invalidArgument);
      expect(kindFromStatus(-2), DocEngineErrorKind.engine);
      expect(kindFromStatus(-3), DocEngineErrorKind.panic);
      expect(kindFromStatus(-4), DocEngineErrorKind.noDocument);
      expect(kindFromStatus(-5), DocEngineErrorKind.needsPassword);
      expect(kindFromStatus(-6), DocEngineErrorKind.wrongPassword);
      expect(kindFromStatus(0), DocEngineErrorKind.unknown);
      expect(kindFromStatus(42), DocEngineErrorKind.unknown);
    });

    test('mọi kind đều có khóa thông điệp không rỗng', () {
      for (final kind in DocEngineErrorKind.values) {
        expect(messageKeyForKind(kind), isNotEmpty, reason: kind.name);
        expect(
          DocEngineException(kind: kind).messageKey,
          messageKeyForKind(kind),
        );
      }
      expect(
        const DocEngineException(kind: DocEngineErrorKind.needsPassword)
            .messageKey,
        contains('mật khẩu'),
      );
    });
  });

  group('whitelist chỉ-đọc hai lớp', () {
    test('cần cả hai lớp cùng đồng ý', () {
      const runtime = {'doc_info', 'doc_close', 'text_extract'};
      // Có trong danh sách duyệt + runtime khai readOnly → cho chạy.
      expect(
        docToolMayRunReadOnly(name: 'doc_info', runtimeReadOnly: runtime),
        isTrue,
      );
      expect(
        docToolMayRunReadOnly(name: 'text_extract', runtimeReadOnly: runtime),
        isTrue,
      );
      // Runtime khai readOnly nhưng Dart chưa duyệt → chặn.
      expect(
        docToolMayRunReadOnly(name: 'doc_close', runtimeReadOnly: runtime),
        isFalse,
      );
      // Dart đã duyệt nhưng runtime không khai readOnly (bản engine khác)
      // → chặn.
      expect(
        docToolMayRunReadOnly(
            name: 'text_find', runtimeReadOnly: const <String>{}),
        isFalse,
      );
      // Tool ghi điển hình không bao giờ lọt.
      expect(
        docToolMayRunReadOnly(
            name: 'attachment_add', runtimeReadOnly: const <String>{}),
        isFalse,
      );
    });

    test('danh sách duyệt không chứa tool ghi đã biết', () {
      expect(kDocEngineReadOnlyTools, isNot(contains('attachment_add')));
      expect(kDocEngineReadOnlyTools, isNot(contains('doc_close')));
      expect(kDocEngineReadOnlyTools, contains('text_extract'));
      expect(kDocEngineReadOnlyTools, contains('doc_info'));
    });

    test('S5: ba tool kiểm tra/so sánh có thật được duyệt, tool ghi bị chặn', () {
      const s5 = {'accessibility_check', 'pdfa_verify', 'doc_compare'};
      for (final tool in s5) {
        expect(
          docToolMayRunReadOnly(name: tool, runtimeReadOnly: s5),
          isTrue,
          reason: tool,
        );
      }
      // Các tool cùng nhóm nhưng GHI FILE / ĐỔI TÀI LIỆU không được lọt.
      for (final writeTool in {
        'accessibility_report',
        'accessibility_fix',
        'accessibility_set_alt',
        'pdfa_convert',
        'doc_compare_report',
        'doc_compare_mark',
      }) {
        expect(
          docToolMayRunReadOnly(
              name: writeTool, runtimeReadOnly: {...s5, writeTool}),
          isFalse,
          reason: writeTool,
        );
        expect(kDocEngineWriteTools, isNot(contains(writeTool)));
      }
    });
  });

  group('whitelist ghi tường minh', () {
    test('chỉ cho tên đã duyệt + tồn tại ở runtime + không readOnly', () {
      const known = {'page_rotate', 'page_delete', 'doc_save', 'doc_close'};
      const readOnly = {'doc_close'};
      expect(
        docToolMayRunWrite(
          name: 'page_rotate',
          runtimeKnown: known,
          runtimeReadOnly: readOnly,
        ),
        isTrue,
      );
      // Chưa duyệt ở Dart → chặn dù runtime biết.
      expect(
        docToolMayRunWrite(
          name: 'doc_close',
          runtimeKnown: known,
          runtimeReadOnly: readOnly,
        ),
        isFalse,
      );
      // Runtime không có tool (bản engine khác) → chặn.
      expect(
        docToolMayRunWrite(
          name: 'page_delete',
          runtimeKnown: const <String>{},
          runtimeReadOnly: readOnly,
        ),
        isFalse,
      );
      // Runtime khai readOnly cho một tên đã duyệt → fail-closed, chặn.
      expect(
        docToolMayRunWrite(
          name: 'doc_save',
          runtimeKnown: {'doc_save'},
          runtimeReadOnly: {'doc_save'},
        ),
        isFalse,
      );
      // Tool chỉ-đọc đã duyệt ở đường read-only không lọt đường ghi.
      expect(
        docToolMayRunWrite(
          name: 'doc_info',
          runtimeKnown: {'doc_info'},
          runtimeReadOnly: const <String>{},
        ),
        isFalse,
      );
    });

    test('danh sách ghi tách bạch với danh sách chỉ-đọc', () {
      expect(
        kDocEngineWriteTools,
        containsAll([
          'page_rotate',
          'doc_save',
          'page_insert_blank',
          'page_insert_file',
          'page_move',
          'doc_combine',
          'doc_split',
          'doc_protect',
          'doc_watermark',
          'doc_flatten',
          'doc_reduce',
          'doc_unprotect',
          'comment_add',
          'comment_reply',
          'form_fill',
          'redact_mark',
          'redact_apply',
          'text_edit'
        ]),
      );
      expect(
        kDocEngineWriteTools.intersection(kDocEngineReadOnlyTools),
        isEmpty,
      );
    });

    test('tool chèn/di chuyển trang (lát 4) qua cổng khi runtime có', () {
      for (final name in [
        'page_insert_blank',
        'page_insert_file',
        'page_move',
        'doc_combine',
        'doc_split',
        'doc_protect',
        'doc_watermark',
        'doc_flatten',
        'doc_reduce',
        'doc_unprotect',
        'comment_add',
        'comment_reply',
        'form_fill',
        'redact_mark',
        'redact_apply',
        'text_edit'
      ]) {
        expect(
          docToolMayRunWrite(
            name: name,
            runtimeKnown: {name},
            runtimeReadOnly: const <String>{},
          ),
          isTrue,
          reason: name,
        );
      }
    });

    // PLAN-065 Phase 3 S2: lát điền biểu mẫu chỉ ĐẶT GIÁ TRỊ. Các tool
    // form dựng/xoá/đổi cấu trúc field (form_reset là destructive, kể cả
    // xoá biểu mẫu) KHÔNG được nới vào danh sách ghi ở lát này.
    test('lát S2: tool form đổi cấu trúc field bị chặn (chỉ form_fill được duyệt)', () {
      const structural = <String>[
        'form_reset',
        'form_add_field',
        'form_add_field_table',
        'form_delete_field',
        'form_set_props',
        'form_set_actions',
        'form_set_script',
        'form_set_image',
        'form_tab_order',
        'form_calculation_order',
        'form_detect_fields',
        'xfa_to_static',
      ];
      for (final name in structural) {
        expect(
          kDocEngineWriteTools,
          isNot(contains(name)),
          reason: '$name sửa cấu trúc field — ngoài phạm vi lát S2',
        );
        expect(
          docToolMayRunWrite(
            name: name,
            runtimeKnown: {name},
            runtimeReadOnly: const <String>{},
          ),
          isFalse,
          reason: name,
        );
      }
      // form_fields chỉ-đọc: đã duyệt đường đọc, không lọt đường ghi.
      expect(kDocEngineReadOnlyTools, contains('form_fields'));
      expect(
        docToolMayRunWrite(
          name: 'form_fields',
          runtimeKnown: const {'form_fields'},
          runtimeReadOnly: const <String>{},
        ),
        isFalse,
      );
    });

    test('form_fill fail-closed: thiếu runtime hoặc runtime khai readOnly', () {
      expect(
        docToolMayRunWrite(
          name: 'form_fill',
          runtimeKnown: const <String>{},
          runtimeReadOnly: const <String>{},
        ),
        isFalse,
        reason: 'engine không có tool ⇒ chặn',
      );
      expect(
        docToolMayRunWrite(
          name: 'form_fill',
          runtimeKnown: const {'form_fill'},
          runtimeReadOnly: const {'form_fill'},
        ),
        isFalse,
        reason: 'runtime khai readOnly ⇒ chặn (fail-closed hai chiều)',
      );
    });
  });

  group('phiên bản giao thức', () {
    test('chỉ chấp nhận đúng phiên bản shim hiện tại', () {
      expect(
        DocumentEngine.isSupportedApiVersion(
            DocumentEngine.supportedApiVersion),
        isTrue,
      );
      expect(DocumentEngine.isSupportedApiVersion(0), isFalse);
      expect(
          DocumentEngine.isSupportedApiVersion(
              DocumentEngine.supportedApiVersion + 1),
          isFalse);
    });
  });

  group('DocInfo.fromJson', () {
    test('đọc đầy đủ trường engine (fixture đúng định dạng shim)', () {
      final info = DocInfo.fromJson({
        'id': 7,
        'kind': 'pdf',
        'name': 'sach.pdf',
        'path': '/tmp/sach.pdf',
        'pageCount': 2,
        'pages': [
          {'width': 595.0, 'height': 842.0, 'label': 'i', 'rotation': 90},
          {'width': 595.0, 'height': 842.0, 'label': 'ii', 'rotation': 0},
        ],
        'title': 'Sách',
        'author': null,
        'subject': null,
        'keywords': null,
        'creator': 'test',
        'producer': null,
        'pdfVersion': '1.7',
        'fileSize': 1234,
        'encrypted': true,
        'tagged': false,
        'readOnlyReason': null,
        'allowsPrinting': true,
        'allowsCopying': false,
        'allowsAnnotation': true,
        'allowsFormFilling': true,
        'allowsAssembly': false,
        'dirty': false,
        'undo': null,
        'redo': null,
        'fields': 3,
        'hasOutline': true,
        'attachments': 1,
        'signed': false,
        'commentsHidden': false,
        'generation': 5,
      });
      expect(info.id, 7);
      expect(info.kind, DocKind.pdf);
      expect(info.pageCount, 2);
      expect(info.pages, hasLength(2));
      expect(info.pages.first.rotation, 90);
      expect(info.pages.first.label, 'i');
      expect(info.title, 'Sách');
      expect(info.author, isNull);
      expect(info.encrypted, isTrue);
      expect(info.allowsCopying, isFalse);
      expect(info.fields, 3);
      expect(info.generation, 5);
    });

    test('kind lạ rơi về unknown thay vì ném', () {
      expect(DocKind.fromWire('epub'), DocKind.unknown);
      expect(DocKind.fromWire(null), DocKind.unknown);
      expect(DocKind.fromWire('word'), DocKind.word);
      expect(DocKind.fromWire('slides'), DocKind.slides);
      expect(DocKind.fromWire('sheets'), DocKind.sheets);
    });

    test('thiếu khóa vẫn đọc được (JSON mỏng của engine cũ)', () {
      final info =
          DocInfo.fromJson({'id': 1, 'kind': 'word', 'name': 'a.docx'});
      expect(info.pageCount, 0);
      expect(info.pages, isEmpty);
      expect(info.path, isNull);
    });
  });

  group('outline / reading blocks / search / tools', () {
    test('outline entry', () {
      final entry = DocOutlineEntry.fromJson(
          {'title': 'Chương 1', 'level': 1, 'page': 4, 'children': 2});
      expect(entry.level, 1);
      expect(entry.page, 4);
      expect(entry.children, 2);
      final noPage =
          DocOutlineEntry.fromJson(
              {'title': 'Mục lục', 'level': 0, 'children': 0});
      expect(noPage.page, isNull);
    });

    test('reading block giữ glyph map', () {
      final block = DocReadingBlock.fromJson({
        'text': 'xin chào',
        'range': {'page': 3, 'start': 10, 'end': 18},
        'glyphOfChar': [10, 11, 12],
      });
      expect(block.text, 'xin chào');
      expect(block.page, 3);
      expect(block.start, 10);
      expect(block.glyphOfChar, [10, 11, 12]);
    });

    test('search hit giữ rect phẳng', () {
      final hit = DocSearchHit.fromJson({
        'range': {'page': 0, 'start': 2, 'end': 5},
        'rects': [1.5, 2.5, 3.5, 4.5],
        'context': '…xin chào…',
      });
      expect(hit.rects, [1.5, 2.5, 3.5, 4.5]);
      expect(hit.context, contains('xin chào'));
    });

    test('tool info + inputSchema đã phân tích', () {
      final tool = DocToolInfo.fromJson({
        'name': 'doc_info',
        'title': 'Inspect',
        'description': '…',
        'inputSchema': {
          'type': 'object',
          'properties': {'doc': {}}
        },
        'readOnly': true,
      });
      expect(tool.readOnly, isTrue);
      expect(tool.inputSchema, isA<Map<String, dynamic>>());
    });
  });

  group('S4a digital ID model and gates', () {
    test('DigitalIdInfo.fromJson giữ certificate và hạn Unix', () {
      final info = DigitalIdInfo.fromJson({
        'name': 'Nguyễn Văn A',
        'issuer': 'In4Up Test CA',
        'email': 'signer@example.com',
        'validFrom': 1700000000,
        'validTo': 1800000000,
        'selfSigned': true,
        'sha256': 'AA:BB',
        'problem': null,
      });
      expect(info.name, 'Nguyễn Văn A');
      expect(info.issuer, 'In4Up Test CA');
      expect(info.email, 'signer@example.com');
      expect(info.validFrom, 1700000000);
      expect(info.validTo, 1800000000);
      expect(info.selfSigned, isTrue);
      expect(info.sha256, 'AA:BB');
      expect(info.problem, isNull);
    });

    test('chỉ sign_document được thêm ở write; sign_list giữ read-only', () {
      expect(kDocEngineWriteTools, contains('sign_document'));
      expect(kDocEngineReadOnlyTools, contains('sign_list'));
      for (final name in [
        'sign_id_create',
        'sign_trust',
        'sign_windows_ids',
        'sign_keychain_ids',
      ]) {
        expect(kDocEngineWriteTools, isNot(contains(name)), reason: name);
      }
      expect(
        docToolMayRunReadOnly(
          name: 'sign_list',
          runtimeReadOnly: const {'sign_list'},
        ),
        isTrue,
      );
      expect(
        docToolMayRunWrite(
          name: 'sign_document',
          runtimeKnown: const {'sign_document'},
          runtimeReadOnly: const <String>{},
        ),
        isTrue,
      );
      expect(
        docToolMayRunWrite(
          name: 'sign_document',
          runtimeKnown: const {'sign_document'},
          runtimeReadOnly: const {'sign_document'},
        ),
        isFalse,
        reason: 'runtime khai readOnly phải fail-closed',
      );
    });
  });
}

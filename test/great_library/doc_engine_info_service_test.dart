// PLAN-065 Phase 1 — DocEngineToolsService: bóc doc_info/text_extract,
// null khi engine vắng, lỗi mật khẩu truyền nguyên qua runner.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/great_library/services/doc_engine_info_service.dart';
import 'package:in4up/features/great_library/services/doc_engine_tool_runner.dart';
import 'package:in4up_docs/in4up_docs.dart';

const _infoJson = {
  'document': {'name': 'bao-cao.pdf', 'pages': 2},
  'title': 'Báo cáo',
  'author': 'Tác giả A',
  'pages': [
    {'page': 1, 'label': '1', 'width': 612, 'height': 792, 'rotation': 0},
    {'page': 2, 'width': 792.0, 'height': 612, 'rotation': 90},
  ],
};

const _extractPages = [
  {'page': 1, 'text': 'Alpha page one'},
  {'page': 2, 'text': 'Beta page two'},
];

// Fixture form_fields đúng hình dạng engine trả (rev ghim, automation::forms):
// text giữ chuỗi; checkbox giữ bool; radio options là mảng export; combo
// options là cặp {value,label}.
const _formFieldsJson = {
  'count': 3,
  'fields': [
    {
      'name': 'ho_ten',
      'type': 'text',
      'value': 'Nguyễn A',
      'page': 1,
      'read_only': false,
      'required': true,
    },
    {
      'name': 'dong_y',
      'type': 'checkbox',
      'value': true,
      'page': 1,
      'read_only': false,
      'required': false,
    },
    {
      'name': 'quoc_gia',
      'type': 'combo',
      'value': 'ca',
      'page': 1,
      'options': [
        {'value': 'ca', 'label': 'Canada'},
        {'value': 'fr', 'label': 'France'},
      ],
      'editable': true,
    },
  ],
};

class _FakeSession implements DocToolSession {
  bool requirePassword = false;
  String goodPassword = 'in4up';

  @override
  int open(String path, {String? password}) {
    if (requirePassword && password != goodPassword) {
      throw const DocEngineException(
        kind: DocEngineErrorKind.needsPassword,
      );
    }
    return 3;
  }

  @override
  String executeReadOnly(String name, Map<String, Object?> args) {
    if (name == 'doc_info') return jsonEncode(_infoJson);
    if (name == 'text_extract') {
      final wanted = (args['pages'] as List?)?.cast<int>();
      final pages = wanted == null
          ? _extractPages
          : _extractPages
                .where((p) => wanted.contains(p['page']))
                .toList();
      return jsonEncode({'pages': pages});
    }
    if (name == 'form_fields') return jsonEncode(_formFieldsJson);
    throw StateError('tool không ngờ: $name');
  }

  @override
  void close(int doc) {}

  @override
  void dispose() {}
}

DocEngineToolsService _service(_FakeSession fake) => DocEngineToolsService(
  DocEngineToolRunner(opener: () async => fake),
);

void main() {
  group('DocEngineToolsService', () {
    test('fetchInfo bóc title/author/số trang/xoay, nhãn thiếu tự điền', () async {
      final info = await _service(_FakeSession()).fetchInfo('/tmp/x.pdf');
      expect(info, isNotNull);
      expect(info!.title, 'Báo cáo');
      expect(info.author, 'Tác giả A');
      expect(info.pageCount, 2);
      expect(info.pages[0].label, '1');
      expect(info.pages[1].label, '2', reason: 'thiếu label → số trang');
      expect(info.pages[1].rotation, 90);
      expect(info.pages[1].width, 792.0);
    });

    test('engine vắng (opener null) → null cho cả info lẫn extract', () async {
      final service = DocEngineToolsService(
        DocEngineToolRunner(opener: () async => null),
      );
      expect(await service.fetchInfo('/tmp/x.pdf'), isNull);
      expect(await service.extractText('/tmp/x.pdf'), isNull);
    });

    test('mật khẩu: thiếu ném needsPassword, đúng mở được', () async {
      final fake = _FakeSession()..requirePassword = true;
      final service = _service(fake);
      await expectLater(
        service.fetchInfo('/tmp/x.pdf'),
        throwsA(
          isA<DocEngineException>().having(
            (e) => e.kind,
            'kind',
            DocEngineErrorKind.needsPassword,
          ),
        ),
      );
      final info = await service.fetchInfo('/tmp/x.pdf', password: 'in4up');
      expect(info!.pageCount, 2);
    });

    test('extractText toàn bộ + theo trang, join có đầu mục trang', () async {
      final service = _service(_FakeSession());
      final all = await service.extractText('/tmp/x.pdf');
      expect(all!.length, 2);
      final joined = DocEngineToolsService.joinExtractedText(all);
      expect(joined, contains('--- Trang 1 ---'));
      expect(joined, contains('Alpha page one'));
      expect(joined, contains('--- Trang 2 ---'));

      final page2 = await service.extractText('/tmp/x.pdf', pages: [2]);
      expect(page2!.single.page, 2);
      expect(page2.single.text, 'Beta page two');
    });
  });

  group('parser chịu JSON lạ', () {
    test('info rỗng → mặc định an toàn', () {
      final info = parseDocEngineInfo(<String, Object?>{});
      expect(info.pageCount, 0);
      expect(info.title, isNull);
      expect(info.pages, isEmpty);
      expect(parseDocEngineInfo('không phải map').pageCount, 0);
    });

    test('extract không có pages → danh sách rỗng', () {
      expect(parseDocEngineExtract(null), isEmpty);
      expect(parseDocEngineExtract({'pages': 'x'}), isEmpty);
    });

    test('undo/redo: engine trả NHÃN chuỗi, không phải bool', () {
      // Đúng dạng `summary()` của engine (rev ghim, automation/src/lib.rs):
      // `"undo": d.can_undo()` — `Option<&str>` là nhãn bước kế tiếp,
      // `null` khi ngăn xếp rỗng.
      final withSteps = parseDocEngineInfo({
        'document': {
          'name': 'x.pdf',
          'pages': 1,
          'dirty': true,
          'undo': 'Rotate pages',
          'redo': 'Delete page',
        },
      });
      expect(withSteps.canUndo, isTrue,
          reason: 'nhãn chuỗi ⇒ có bước hoàn tác');
      expect(withSteps.canRedo, isTrue);
      expect(withSteps.undoLabel, 'Rotate pages');
      expect(withSteps.redoLabel, 'Delete page');

      final empty = parseDocEngineInfo({
        'document': {'pages': 1, 'dirty': false, 'undo': null, 'redo': null},
      });
      expect(empty.canUndo, isFalse);
      expect(empty.canRedo, isFalse);
      expect(empty.undoLabel, isNull);

      final blank = parseDocEngineInfo({
        'document': {'undo': '', 'redo': '   '},
      });
      expect(blank.canUndo, isFalse, reason: 'nhãn rỗng không tính là có bước');

      // Bool vẫn nhận (chỗ dựng tay trong test/ghi chú cũ).
      expect(parseDocEngineInfo({'document': {'undo': true}}).canUndo, isTrue);
      expect(
        parseDocEngineInfo({'document': {'undo': false}}).canUndo,
        isFalse,
      );
    });
  });

  group('parser comment_list', () {
    test('bóc ghi chú + trả lời lồng, giữ page/index 1-based', () {
      final comments = parseDocEngineComments({
        'count': 2,
        'comments': [
          {
            'id': 'ann-1',
            'page': 3,
            'index': 2,
            'type': 'Text',
            'author': 'Tác giả A',
            'contents': 'Chú thích gốc',
            'replies': [
              {'author': 'Người trả lời', 'contents': 'Đã rõ'},
            ],
          },
          {'page': 1, 'index': 1, 'contents': 'Không tác giả'},
        ],
      });
      expect(comments, hasLength(2));
      expect(comments[0].page, 3);
      expect(comments[0].index, 2);
      expect(comments[0].id, 'ann-1');
      expect(comments[0].author, 'Tác giả A');
      expect(comments[0].contents, 'Chú thích gốc');
      expect(comments[0].replies.single.contents, 'Đã rõ');
      expect(comments[0].replies.single.author, 'Người trả lời');
      expect(comments[1].author, isNull);
      expect(comments[1].replies, isEmpty);
    });

    test('JSON lạ → danh sách rỗng, không ném', () {
      expect(parseDocEngineComments(null), isEmpty);
      expect(parseDocEngineComments({'comments': 'x'}), isEmpty);
      expect(parseDocEngineComments('không phải map'), isEmpty);
    });
  });

  // PLAN-065 Phase 3 S2 — parser form_fields (điền biểu mẫu).
  group('parser form_fields', () {
    test('bóc đủ tên/loại/giá trị/nhãn theo đúng hình dạng engine', () {
      final fields = parseDocEngineFormFields(_formFieldsJson);
      expect(fields, hasLength(3));

      expect(fields[0].name, 'ho_ten');
      expect(fields[0].type, 'text');
      expect(fields[0].value, 'Nguyễn A');
      expect(fields[0].required, isTrue);
      expect(fields[0].readOnly, isFalse);
      expect(fields[0].page, 1);
      expect(fields[0].displayValue, 'Nguyễn A');

      expect(fields[1].name, 'dong_y');
      expect(fields[1].type, 'checkbox');
      expect(fields[1].value, isTrue);
      expect(fields[1].displayValue, 'true');

      expect(fields[2].name, 'quoc_gia');
      expect(fields[2].type, 'combo');
      expect(fields[2].editable, isTrue);
      expect(fields[2].options, ['ca', 'fr'],
          reason: 'options dạng {value,label} lấy value làm export');
    });

    test('radio: options mảng chuỗi export; value null khi chưa chọn', () {
      final fields = parseDocEngineFormFields({
        'fields': [
          {
            'name': 'mau_sac',
            'type': 'radio',
            'value': null,
            'options': ['do', 'xanh'],
          },
        ],
      });
      expect(fields.single.options, ['do', 'xanh']);
      expect(fields.single.value, isNull);
      expect(fields.single.displayValue, '');
    });

    test('list nhiều lựa chọn: value là mảng, multi_select bật', () {
      final fields = parseDocEngineFormFields({
        'fields': [
          {
            'name': 'so_thich',
            'type': 'list',
            'value': ['a', 'b'],
            'multi_select': true,
          },
        ],
      });
      expect(fields.single.multiSelect, isTrue);
      expect(fields.single.displayValue, 'a, b');
    });

    test('thiếu tên → bỏ field đó; JSON lạ → rỗng, không ném', () {
      expect(
        parseDocEngineFormFields({
          'fields': [
            {'type': 'text', 'value': 'x'},
            {'name': 'ok', 'type': 'text', 'value': 'y'},
          ],
        }).map((f) => f.name),
        ['ok'],
      );
      expect(parseDocEngineFormFields(null), isEmpty);
      expect(parseDocEngineFormFields({'fields': 'x'}), isEmpty);
      expect(parseDocEngineFormFields('không phải map'), isEmpty);
    });

    test('fetchFormFields qua cổng chỉ-đọc; engine vắng → null', () async {
      final fields = await _service(_FakeSession()).fetchFormFields('/tmp/x.pdf');
      expect(fields, isNotNull);
      expect(fields!.map((f) => f.name), ['ho_ten', 'dong_y', 'quoc_gia']);

      final absent = DocEngineToolsService(
        DocEngineToolRunner(opener: () async => null),
      );
      expect(await absent.fetchFormFields('/tmp/x.pdf'), isNull);
    });
  });
}

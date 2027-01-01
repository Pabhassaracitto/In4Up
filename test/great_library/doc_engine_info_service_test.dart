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
  });
}

// PLAN-065 Phase 2 S2 — adapter Word với fake session, không cần FFI.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/word_reader/services/word_adapter.dart';
import 'package:in4up/knowledge/models/evidence.dart';
import 'package:in4up_docs/in4up_docs.dart';

DocInfo _wordInfo({String kind = 'word', int pages = 2}) => DocInfo.fromJson({
      'id': 7,
      'kind': kind,
      'name': 'sample.docx',
      'pageCount': pages,
      'pages': [
        for (var i = 0; i < pages; i++)
          {
            'width': 612,
            'height': 792,
            'label': '${i + 1}',
            'rotation': 0,
          },
      ],
    });

DocReadingBlock _block(String text, int page) => DocReadingBlock.fromJson({
      'text': text,
      'range': {'page': page, 'start': 0, 'end': text.length},
      'glyphOfChar': <int>[],
    });

class _FakeWordSession implements WordSession {
  _FakeWordSession({this.kind = 'word', this.pages = 2});

  final String kind;
  final int pages;
  final openedPaths = <String>[];
  var closeCalls = 0;
  var disposeCalls = 0;
  var renderCalls = 0;

  @override
  DocInfo open(String path, {String? password}) {
    openedPaths.add(path);
    return _wordInfo(kind: kind, pages: pages);
  }

  @override
  String pagePlainText(int doc, int page) =>
      'plain page $page IN4UPMARKER';

  @override
  List<DocReadingBlock> readingBlocks(int doc, int page) => [
        _block('IN4UPMARKER CYRILLIC_MARKER Привет', page),
        _block('TABLE_ROW_ONE', page),
        _block('TABLE_ROW_TWO', page),
        _block('HINDI_MARKER नमस्कार', page),
      ];

  @override
  RenderedDocPage renderPage(int doc, int page, double scale) {
    renderCalls++;
    final width = (612 * scale).round();
    final height = (792 * scale).round();
    return RenderedDocPage(
      width: width,
      height: height,
      rgba: Uint8List(width * height * 4),
    );
  }

  @override
  void close(int doc) => closeCalls++;

  @override
  void dispose() => disposeCalls++;
}

void main() {
  group('WordAdapter (PLAN-065 S2)', () {
    test('engine vắng mặt trả null trong im lặng', () async {
      final adapter = WordAdapter(opener: () async => null);
      expect(await adapter.open('/tmp/sample.docx'), isNull);
      expect(await adapter.read('/tmp/sample.docx'), isNull);
    });

    test('path tương đối bị chặn trước khi mở phiên (INV 2)', () async {
      var openerCalls = 0;
      final adapter = WordAdapter(
        opener: () async {
          openerCalls++;
          return _FakeWordSession();
        },
      );
      await expectLater(adapter.open('sample.docx'), throwsArgumentError);
      await expectLater(
        adapter.open('relative/sample.docx'),
        throwsArgumentError,
      );
      expect(openerCalls, 0);
    });

    test('mở/read/render qua handle và đóng đúng một lần', () async {
      final session = _FakeWordSession();
      final adapter = WordAdapter(opener: () async => session);
      final handle = await adapter.open('/tmp/sample.docx');

      expect(handle, isNotNull);
      expect(handle!.info.kind, DocKind.word);
      expect(handle.pageCount, 2);
      expect(session.openedPaths, ['/tmp/sample.docx']);

      final page = handle.readPage(0);
      expect(page.plainText, contains('IN4UPMARKER'));
      expect(page.readingBlocks, hasLength(4));
      expect(page.text, contains('TABLE_ROW_ONE\n\nTABLE_ROW_TWO'));

      final rendered = handle.renderPage(1, scale: 0.5);
      expect(rendered.width, 306);
      expect(rendered.height, 396);
      expect(rendered.rgba.length, 306 * 396 * 4);
      expect(session.renderCalls, 1);

      expect(handle.locatorFor(1).kind, 'word');
      expect(handle.locatorFor(1).page, 2);
      handle.close();
      handle.close();
      expect(session.closeCalls, 1);
      expect(session.disposeCalls, 1);
      expect(() => handle.readPage(0), throwsStateError);
    });

    test('read trả snapshot văn bản và đã đóng phiên', () async {
      final session = _FakeWordSession();
      final adapter = WordAdapter(opener: () async => session);
      final document = await adapter.read('/tmp/sample.docx');

      expect(document, isNotNull);
      expect(document!.pages, hasLength(2));
      expect(document.text, contains('IN4UPMARKER'));
      expect(document.text, contains('CYRILLIC_MARKER'));
      expect(document.text, contains('Привет'));
      expect(document.text, contains('HINDI_MARKER'));
      expect(document.text, contains('TABLE_ROW_ONE\n\nTABLE_ROW_TWO'));
      expect(session.closeCalls, 1);
      expect(session.disposeCalls, 1);
    });

    test('kind lạ bị từ chối và phiên được huỷ', () async {
      final session = _FakeWordSession(kind: 'pdf');
      final adapter = WordAdapter(opener: () async => session);
      await expectLater(
        adapter.open('/tmp/not-word.pdf'),
        throwsArgumentError,
      );
      expect(session.closeCalls, 1);
      expect(session.disposeCalls, greaterThanOrEqualTo(1));
    });
  });

  group('wordLocatorFor', () {
    test('kind=word, trang 1-based và round-trip JSON', () {
      final locator = wordLocatorFor(0);
      expect(locator.kind, 'word');
      expect(locator.page, 1);
      expect(locator.documentKind, DocumentKind.word);
      final clone = EvidenceLocator.fromJson(locator.toJson());
      expect(clone, equals(locator));
      expect(clone.toJson()['kind'], 'word');
    });
  });
}

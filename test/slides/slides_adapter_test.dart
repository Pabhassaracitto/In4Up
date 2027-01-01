// PLAN-065 Phase 2 lát S3 — adapter pptx (test thuần với fake session):
// locator kind=slides, cue đọc-aloud từ bộ tách câu sẵn có, chặn path
// tương đối (INV 2), engine vắng mặt trả null, kind lạ bị từ chối.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/slides/services/slides_adapter.dart';
import 'package:in4up/knowledge/models/evidence.dart';
import 'package:in4up_docs/in4up_docs.dart';

DocInfo _info({required String kind, int pages = 3, int id = 7}) =>
    DocInfo.fromJson({
      'id': id,
      'kind': kind,
      'name': 'deck.pptx',
      'pages': [
        for (var i = 0; i < pages; i++)
          {'width': 960, 'height': 540, 'label': '${i + 1}', 'rotation': 0},
      ],
      'pageCount': pages,
    });

class _FakeSlidesSession implements SlidesSession {
  _FakeSlidesSession({
    this.kind = 'slides',
    this.texts = const [
      'IN4UPMARKER slide one. Alpha beta.',
      'IN4UPMARKER slide two.',
      'IN4UPMARKER slide three. Gamma delta.',
    ],
  });

  final String kind;
  final List<String> texts;
  final List<String> openedPaths = [];
  var closeCalls = 0;
  var disposeCalls = 0;
  var renderCalls = 0;

  @override
  DocInfo open(String path, {String? password}) {
    openedPaths.add(path);
    return _info(kind: kind, pages: texts.length);
  }

  @override
  RenderedDocPage renderSlide(int doc, int slide, double scale) {
    renderCalls++;
    final w = (960 * scale).round();
    final h = (540 * scale).round();
    return RenderedDocPage(
      width: w,
      height: h,
      rgba: Uint8List(w * h * 4),
    );
  }

  @override
  String slideText(int doc, int slide) => texts[slide];

  @override
  void close(int doc) => closeCalls++;

  @override
  void dispose() => disposeCalls++;
}

void main() {
  group('SlidesAdapter (PLAN-065 S3)', () {
    test('engine vắng mặt ⇒ open trả null trong im lặng', () async {
      final adapter = SlidesAdapter(opener: () async => null);
      expect(
        await adapter.open('/tmp/deck.pptx'),
        isNull,
      );
    });

    test('path tương đối bị chặn trước khi chạm opener (INV 2)', () async {
      var openerCalls = 0;
      final adapter = SlidesAdapter(
        opener: () async {
          openerCalls++;
          return _FakeSlidesSession();
        },
      );
      await expectLater(
        adapter.open('deck.pptx'),
        throwsArgumentError,
      );
      await expectLater(
        adapter.open('relative/deck.pptx'),
        throwsArgumentError,
      );
      expect(openerCalls, 0, reason: 'không được mở phiên cho path tương đối');
    });

    test('mở pptx thật giả: render/text/cue đi qua handle; đóng đúng một lần', () async {
      final session = _FakeSlidesSession();
      final adapter = SlidesAdapter(opener: () async => session);
      final handle = await adapter.open('/tmp/deck.pptx');

      expect(handle, isNotNull);
      expect(handle!.info.kind, DocKind.slides);
      expect(handle.slideCount, 3);
      expect(session.openedPaths, ['/tmp/deck.pptx']);

      final rendered = handle.renderSlide(1, scale: 0.5);
      expect(rendered.width, 480);
      expect(rendered.height, 270);
      expect(rendered.rgba.length, 480 * 270 * 4);
      expect(session.renderCalls, 1);

      expect(handle.slideText(0), contains('IN4UPMARKER'));

      // Cue đọc-aloud: tách câu từ chữ slide bằng bộ tách câu sẵn có.
      final cues = handle.cuesForSlide(0);
      expect(cues, isNotEmpty);
      expect(cues.first.speakText, contains('IN4UPMARKER'));
      expect(cues.first.pageIndex, 0);
      expect(handle.cuesForSlide(2).map((c) => c.speakText).join(' '),
          contains('Gamma delta'));

      handle.close();
      handle.close();
      expect(session.closeCalls, 1, reason: 'đóng hai lần = đóng một');
      expect(session.disposeCalls, 1);
      expect(() => handle.slideText(0), throwsStateError);
    });

    test('slide không chữ ⇒ cue rỗng (không gọi TTS thừa)', () async {
      final adapter = SlidesAdapter(
        opener: () async => _FakeSlidesSession(texts: const ['', '  ']),
      );
      final handle = (await adapter.open('/tmp/blank.pptx'))!;
      expect(handle.cuesForSlide(0), isEmpty);
      expect(handle.cuesForSlide(1), isEmpty);
      handle.close();
    });

    test('kind lạ (pdf trá hình) bị từ chối và phiên bị huỷ', () async {
      final session = _FakeSlidesSession(kind: 'pdf');
      final adapter = SlidesAdapter(opener: () async => session);
      await expectLater(
        adapter.open('/tmp/not-a-deck.pdf'),
        throwsArgumentError,
      );
      expect(session.disposeCalls, greaterThanOrEqualTo(1));
    });
  });

  group('slidesLocatorFor — trục kind của EvidenceLocator', () {
    test('kind=slides, page 1-based theo slide', () {
      expect(slidesLocatorFor(0).kind, 'slides');
      expect(slidesLocatorFor(0).page, 1);
      expect(slidesLocatorFor(4).page, 5);
      expect(slidesLocatorFor(4).docKind, 'slides');
    });

    test('locator slides round-trip qua JSON', () {
      final locator = slidesLocatorFor(1);
      final clone = EvidenceLocator.fromJson(locator.toJson());
      expect(clone, equals(locator));
      expect(clone.toJson()['kind'], 'slides');
    });
  });
}

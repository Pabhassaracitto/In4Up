// PLAN-065 Phase 2 lát S3 — SlidesViewerScreen: điều hướng slide,
// trình chiếu toàn màn hình và đọc-aloud slide hiện tại, với fake
// session (không cần thư viện native) + fake speech driver.
//
// Nhãn qua uiText nên bơm locale vi + delegate Global* như app thật.
// Mọi nút điều khiển nằm ở thanh dưới/AppBar luôn thấy được (không nằm
// dưới fold) — không cần scrollUntilVisible; INV 5 vẫn được tôn trọng
// bằng cách KHÔNG dùng drag pixel cố định ở bất cứ đâu.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/slides/services/slides_adapter.dart';
import 'package:in4up/features/slides/slides_viewer_screen.dart';
import 'package:in4up/knowledge/models/evidence.dart';
import 'package:in4up_docs/in4up_docs.dart';

class _FakeSlidesSession implements SlidesSession {
  static const texts = <String>[
    'IN4UPMARKER slide mot. Alpha beta.',
    'IN4UPMARKER slide hai. Gamma delta.',
    'IN4UPMARKER slide ba.',
  ];

  @override
  DocInfo open(String path, {String? password}) => DocInfo.fromJson({
        'id': 7,
        'kind': 'slides',
        'name': 'deck.pptx',
        'title': 'Deck mau',
        'pages': [
          for (var i = 0; i < texts.length; i++)
            {'width': 960, 'height': 540, 'label': '${i + 1}', 'rotation': 0},
        ],
        'pageCount': texts.length,
      });

  @override
  RenderedDocPage renderSlide(int doc, int slide, double scale) {
    // RGBA 8x6 đặc hoàn toàn — đủ cho decodeImageFromPixels ở test.
    final rgba = Uint8List(8 * 6 * 4);
    for (var i = 0; i < rgba.length; i += 4) {
      rgba[i] = 30;
      rgba[i + 1] = 60;
      rgba[i + 2] = 90;
      rgba[i + 3] = 255;
    }
    return RenderedDocPage(width: 8, height: 6, rgba: rgba);
  }

  @override
  String slideText(int doc, int slide) => texts[slide];

  @override
  void close(int doc) {}

  @override
  void dispose() {}
}

class _FakeSpeechDriver implements SlidesSpeechDriver {
  final List<List<String>> speakCalls = [];
  var stopCalls = 0;
  var pauseCalls = 0;
  var resumeCalls = 0;
  Completer<void>? _pending;

  @override
  Future<void> speakLines(
    List<String> lines, {
    void Function(int index)? onLineChanged,
  }) {
    speakCalls.add(List.of(lines));
    onLineChanged?.call(0);
    _pending = Completer<void>();
    return _pending!.future;
  }

  @override
  Future<void> pause() async => pauseCalls++;

  @override
  Future<void> resume() async => resumeCalls++;

  @override
  Future<void> stop() async {
    stopCalls++;
    if (_pending != null && !_pending!.isCompleted) {
      _pending!.complete();
    }
  }
}

Future<void> _pumpDeck(
  WidgetTester tester, {
  SlidesSessionOpener? opener,
  SlidesSpeechDriver? speechDriver,
  void Function(EvidenceLocator)? onLocatorChanged,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: SlidesViewerScreen(
        pptxPath: '/tmp/deck.pptx',
        adapter: SlidesAdapter(
          opener: opener ?? () async => _FakeSlidesSession(),
        ),
        speechDriver: speechDriver ?? _FakeSpeechDriver(),
        onLocatorChanged: onLocatorChanged,
      ),
    ),
  );
  await _settle(tester);
}

/// `decodeImageFromPixels` hoàn tất bằng async THẬT của engine nên không
/// trôi trong FakeAsync mặc định của testWidgets — phải nhả vào runAsync
/// rồi mới pumpAndSettle (đúng tiền lệ karaoke/listen queue tests).
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pumpAndSettle();
}

Finder _tip(String tooltip) => find.byTooltip(tooltip);

/// IconButton mang tooltip [tooltip] — byTooltip trả RawTooltip bên trong
/// IconButton nên phải leo lên tổ tiên thay vì cast trực tiếp.
IconButton _buttonWithTip(WidgetTester tester, String tooltip) =>
    tester.widget<IconButton>(
      find.ancestor(
        of: _tip(tooltip),
        matching: find.byType(IconButton),
      ),
    );

/// Chữ thuần của slide đang hiện (lớp text của màn hình là SelectableText).
String _visibleSlideText(WidgetTester tester) =>
    tester.widget<SelectableText>(find.byType(SelectableText).first).data ??
    '';

void main() {
  testWidgets('điều hướng slide trước/sau + locator kind=slides', (tester) async {
    final locators = <EvidenceLocator>[];
    await _pumpDeck(tester, onLocatorChanged: locators.add);

    expect(find.text('Deck mau'), findsOneWidget);
    expect(find.text('Slide 1 / 3'), findsOneWidget);
    expect(_visibleSlideText(tester), contains('IN4UPMARKER slide mot'));
    // Slide đầu: nút Trước tắt.
    expect(_buttonWithTip(tester, 'Slide trước').onPressed, isNull);

    await tester.tap(_tip('Slide sau'));
    await _settle(tester);
    expect(find.text('Slide 2 / 3'), findsOneWidget);
    expect(_visibleSlideText(tester), contains('slide hai'));
    expect(locators.last.kind, 'slides');
    expect(locators.last.page, 2);

    await tester.tap(_tip('Slide sau'));
    await _settle(tester);
    expect(find.text('Slide 3 / 3'), findsOneWidget);
    expect(
      _buttonWithTip(tester, 'Slide sau').onPressed,
      isNull,
      reason: 'slide cuối: nút Sau tắt',
    );

    await tester.tap(_tip('Slide trước'));
    await _settle(tester);
    expect(find.text('Slide 2 / 3'), findsOneWidget);
    expect(locators.last.page, 2);
  });

  testWidgets('present mode: toàn màn hình từng slide, thoát bằng nút', (tester) async {
    await _pumpDeck(tester);

    await tester.tap(_tip('Trình chiếu'));
    await _settle(tester);

    expect(find.text('Deck mau'), findsNothing, reason: 'AppBar ẩn khi trình chiếu');
    expect(_tip('Thoát trình chiếu'), findsOneWidget);

    await tester.tap(_tip('Slide sau'));
    await _settle(tester);
    expect(find.text('Slide 2 / 3'), findsOneWidget);

    await tester.tap(_tip('Thoát trình chiếu'));
    await _settle(tester);
    expect(find.text('Deck mau'), findsOneWidget);
    expect(find.text('Slide 2 / 3'), findsOneWidget, reason: 'giữ nguyên slide đang xem');
  });

  testWidgets('đọc-aloud slide hiện tại bằng cue sẵn có; dừng được', (tester) async {
    final driver = _FakeSpeechDriver();
    await _pumpDeck(tester, speechDriver: driver);

    await tester.tap(_tip('Slide sau'));
    await _settle(tester);

    await tester.tap(_tip('Đọc slide hiện tại'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(driver.speakCalls, hasLength(1));
    expect(
      driver.speakCalls.single.join(' '),
      contains('IN4UPMARKER slide hai'),
      reason: 'đọc chữ của slide 2, không phải slide 1',
    );

    await tester.tap(_tip('Dừng đọc'));
    await _settle(tester);
    expect(driver.stopCalls, greaterThanOrEqualTo(1));
  });

  testWidgets('engine vắng mặt: hiện lối mở quản lý gói thay vì lỗi mơ hồ', (tester) async {
    await _pumpDeck(tester, opener: () async => null);

    expect(
      find.text('Document Engine chưa được cài trên máy này.'),
      findsOneWidget,
    );
    expect(find.text('Mở quản lý gói engine'), findsOneWidget);
  });
}

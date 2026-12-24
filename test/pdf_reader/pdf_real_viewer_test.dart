import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:hive/hive.dart';
import 'package:pdfium_flutter/pdfium_flutter.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/app_theme.dart';
import 'package:in4up/features/mascot/mascot_bubble_visibility.dart';
import 'package:in4up/features/pdf_reader/pdf_reader_controller.dart';
import 'package:in4up/features/pdf_reader/pdf_reader_screen.dart';
import 'package:in4up/features/pdf_reader/models/pdf_sentence_cue.dart';
import 'package:in4up/features/pdf_reader/services/pdf_text_extractor.dart';
import 'package:in4up/features/pdf_reader/widgets/pdf_page_translate_panel.dart';
import 'package:in4up/features/pdf_reader/widgets/pdf_toolbar.dart';
import 'package:in4up/features/translation/cache/translation_cache.dart';
import 'package:in4up/features/translation/engines/translation_engine.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../translation/support/translation_fakes.dart';

// Text-bearing PDF built in test code (one list of lines per page); no user
// document or network.
List<int> fixturePdf([
  List<List<String>> pages = const [
    ['Hello real PDF selection'],
  ],
]) {
  final kids = [for (var i = 0; i < pages.length; i++) '${4 + i * 2} 0 R'];
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [${kids.join(' ')}] /Count ${pages.length} >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  for (var i = 0; i < pages.length; i++) {
    final content =
        'BT /F1 22 Tf 70 700 Td (${pages[i].join(') Tj 0 -40 Td (')}) Tj ET';
    objects
      ..add('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
          '/Resources << /Font << /F1 3 0 R >> >> /Contents ${5 + i * 2} 0 R >>')
      ..add('<< /Length ${content.length} >>\nstream\n$content\nendstream');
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
  pdf += 'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n';
  return latin1.encode(pdf);
}

String _sentence(int number) => 'Hello world, this is sentence number $number.';

String _translated(int number, String target) => target == 'JA'
    ? '翻訳された文、番号$number。'
    : 'Xin chào, đây là bản dịch của câu số $number.';

/// Trả bản dịch riêng cho từng câu và từng ngôn ngữ để bắt được trang lẫn
/// ngôn ngữ cũ (engine giả dùng chung trả một câu cho tất cả).
class _PageEngine extends RecordingTranslationEngine {
  _PageEngine() : super('google_free');

  @override
  Future<TranslationResult> translate({
    required String text,
    required String targetLang,
    String sourceLang = 'auto',
  }) async {
    await super.translate(
        text: text, targetLang: targetLang, sourceLang: sourceLang);
    final number = int.parse(RegExp(r'number (\d+)').firstMatch(text)![1]!);
    return TranslationResult.success(
      original: text,
      translated: _translated(number, targetLang),
      engine: name,
      detectedLang: sourceLang,
      targetLang: targetLang,
    );
  }
}

Future<void> _until(bool Function() ready, String what) async {
  for (var i = 0; i < 500 && !ready(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  expect(ready(), isTrue, reason: what);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Chạy `PdfReaderController` thật trên lớp chữ do PDFium đọc; chỉ engine dịch
  // là giả. Đứng trước test giao diện để PDFium khởi động ngoài đồng hồ giả.
  group('XLAT-CACHE-AUDIT-001 — dịch trang PDF, đổi ngôn ngữ, kết quả muộn', () {
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    late Directory dir;
    late _PageEngine engine;
    late TranslationService service;
    late PdfDocument document;
    late PdfReaderController reader;

    setUpAll(() {
      final nativeLibrary = Platform.environment['PDFIUM_TEST_LIBRARY'];
      expect(nativeLibrary, isNotNull, reason: 'CI must provide PDFium');
      loadPdfium(modulePath: nativeLibrary!);
    });

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await TranslationCache().clear();
      dir = await Directory.systemTemp.createTemp('pdf-translate-test-');
      Hive.init(dir.path);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, (call) async => dir.path);
      await pdfrxFlutterInitialize(dismissPdfiumWasmWarnings: true);
      final file = File('${dir.path}/two-pages.pdf');
      await file.writeAsBytes(fixturePdf([
        [_sentence(1), _sentence(2)],
        [_sentence(3), _sentence(4)],
      ]));
      engine = _PageEngine();
      service = translationTestService(google: engine)
        ..configure(sourceLang: 'EN', targetLang: 'VI');
      TranslationService.debugSetInstance(service);
      document = await PdfDocument.openFile(file.path);
      reader = PdfReaderController(pdfPath: file.path);
      await reader.onDocumentLoaded(document);
      await _until(
          () => reader.hasTextLayer && !reader.isLoadingWords, 'mở PDF');
      expect(reader.totalPages, 2);
    });

    tearDown(() async {
      if (!reader.isDisposed) reader.dispose();
      await document.dispose();
      TranslationService.debugSetInstance(null);
      service.dispose();
      await Hive.close();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, null);
      await dir.delete(recursive: true);
    });

    void expectPage(int page, String target) {
      expect(reader.currentPage, page);
      expect(reader.pageTranslations.map((line) => line.translation), [
        _translated(page * 2 + 1, target),
        _translated(page * 2 + 2, target),
      ]);
    }

    Future<void> idle() =>
        _until(() => !reader.isTranslatingPage, 'dịch xong trang');

    /// Mở panel dịch và dừng ở câu đầu, khi engine chưa trả lời.
    Future<Completer<void>> openPanelWithSlowEngine() async {
      final gate = Completer<void>();
      final entered = Completer<void>();
      engine
        ..waitFor = gate.future
        ..onCall = () {
          if (!entered.isCompleted) entered.complete();
        };
      reader.showPageTranslatePanel();
      await entered.future;
      engine.waitFor = null; // chỉ câu đầu bị giữ lại
      return gate;
    }

    test('đổi ngôn ngữ rồi lật trang: không trang nào còn bản dịch cũ, đổi lại '
        'không gọi engine', () async {
      reader.showPageTranslatePanel();
      await idle();
      expectPage(0, 'VI');
      reader.onPageChanged(1);
      await idle();
      expectPage(1, 'VI');

      // Đúng hai lệnh của nút chọn ngôn ngữ trên thanh công cụ PDF.
      service.configure(targetLang: 'JA');
      await reader.retranslateCurrentPage();
      expectPage(1, 'JA');
      reader.onPageChanged(0);
      await idle();
      expectPage(0, 'JA');

      final calls = engine.calls;
      service.configure(targetLang: 'VI');
      await reader.retranslateCurrentPage();
      expectPage(0, 'VI');
      reader.onPageChanged(1);
      await idle();
      expectPage(1, 'VI');
      expect(engine.calls, calls, reason: 'mọi câu tiếng Việt đã có bản đệm');
    });

    test('đổi ngôn ngữ khi engine chưa trả lời: kết quả muộn không đè trang mới',
        () async {
      final gate = await openPanelWithSlowEngine();
      service.configure(targetLang: 'JA');
      await reader.retranslateCurrentPage();
      expectPage(0, 'JA');

      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expectPage(0, 'JA');
      expect(engine.log, [
        'EN>VI:${_sentence(1)}',
        'EN>JA:${_sentence(1)}',
        'EN>JA:${_sentence(2)}',
      ]);
    });

    test('lật trang rồi đóng panel khi engine chưa trả lời: kết quả muộn của '
        'trang cũ bị bỏ', () async {
      final gate = await openPanelWithSlowEngine();
      reader.onPageChanged(1);
      await idle();
      expectPage(1, 'VI');
      reader.hidePageTranslatePanel();

      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expectPage(1, 'VI');
      expect(reader.isTranslatingPage, isFalse);
      expect(engine.log, [
        'EN>VI:${_sentence(1)}',
        'EN>VI:${_sentence(3)}',
        'EN>VI:${_sentence(4)}',
      ]);
      reader.onPageChanged(0);
      expect(reader.pageTranslations, isEmpty);
    });

    test('nơi khác đổi ngôn ngữ giữa chừng: trang không lẫn hai thứ tiếng',
        () async {
      final gate = await openPanelWithSlowEngine();
      service.configure(targetLang: 'JA');
      gate.complete();
      await idle();
      expectPage(0, 'JA');
    });

    test('đóng PDF khi engine chưa trả lời: kết quả muộn bị bỏ, không dịch tiếp',
        () async {
      final gate = await openPanelWithSlowEngine();
      reader.dispose();
      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(engine.log, ['EN>VI:${_sentence(1)}']);
    });
  });

  testWidgets('real PDF viewer remains visible when translating and selecting', (tester) async {
    final nativeLibrary = Platform.environment['PDFIUM_TEST_LIBRARY'];
    expect(nativeLibrary, isNotNull, reason: 'CI must provide PDFium');
    loadPdfium(modulePath: nativeLibrary!);
    SharedPreferences.setMockInitialValues({});
    late Directory hiveDir;
    await tester.runAsync(() async {
      hiveDir = await Directory.systemTemp.createTemp('pdf-screen-test-');
      Hive.init(hiveDir.path);
      await Hive.openBox<String>('pdf_annotations');
      await File('${hiveDir.path}/fixture.pdf').writeAsBytes(fixturePdf());
    });
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => hiveDir.path);
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, null);
      await Hive.close();
      await hiveDir.delete(recursive: true);
    });
    MascotBubbleVisibility.instance.debugReset(visible: true);
    final service = translationTestService(google: RecordingTranslationEngine('google_free'));
    TranslationService.debugSetInstance(service);
    addTearDown(() { TranslationService.debugSetInstance(null); service.dispose(); });
    final vocab = VocabularyProvider();
    addTearDown(vocab.dispose);
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixturePath = '${hiveDir.path}/fixture.pdf';
    const imageKey = Key('reader-image');
    await tester.pumpWidget(RepaintBoundary(key: imageKey, child: ChangeNotifierProvider<VocabularyProvider>.value(
      value: vocab,
      child: MaterialApp(
        theme: AppTheme.dark(), locale: const Locale('vi'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [AppLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        home: PdfReaderScreen(pdfPath: fixturePath),
      ),
    )));
    await tester.pump(const Duration(milliseconds: 300));
    final controller = tester.widget<PdfToolbar>(find.byType(PdfToolbar)).controller;
    // PDFium loads asynchronously on a native isolate: give it real time as
    // well as frames; don't silently pass with a loading or error placeholder.
    for (var i = 0; i < 100 && !controller.isDocumentLoaded; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
      final error = tester.takeException();
      if (error != null) throw error;
    }
    expect(controller.isDocumentLoaded, isTrue, reason: 'real PDF must load');
    expect(controller.totalPages, greaterThan(0));
    expect(find.byType(PdfViewer), findsOneWidget);
    Future<int> brightPixels() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(imageKey));
      final count = await tester.runAsync(() async {
        final image = await boundary.toImage();
        final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        final bytes = pixels!.buffer.asUint8List();
        var bright = 0;
        for (var i = 0; i < bytes.length; i += 4) {
          if (bytes[i] > 220 && bytes[i + 1] > 220 && bytes[i + 2] > 220) bright++;
        }
        return bright;
      });
      return count!;
    }
    // Wait for native page rasterization, not just the presence of a widget.
    var before = 0;
    for (var i = 0; i < 100 && before < 20000; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
      before = await brightPixels();
    }
    expect(before, greaterThan(20000), reason: 'rendered white PDF page must be visible; measured $before bright pixels');
    // The toolbar can scroll on a narrow phone; reach the real translate button.
    await tester.ensureVisible(find.byIcon(Icons.translate));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(Icons.translate));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.byType(PdfPageTranslatePanel), findsOneWidget);
    expect(find.byType(PdfViewer), findsOneWidget);
    var translatedPixels = 0;
    for (var i = 0; i < 50 && translatedPixels < 20000; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
      translatedPixels = await brightPixels();
    }
    final panelRect = tester.getRect(find.byType(PdfPageTranslatePanel));
    final viewerRect = tester.getRect(find.byType(PdfViewer));
    expect(translatedPixels, greaterThan(20000), reason: 'PDF must stay visible: before=$before after=$translatedPixels panel=$panelRect viewer=$viewerRect');
    expect(find.byType(PdfToolbar), findsOneWidget);
    controller.hidePageTranslatePanel();
    await tester.pump(const Duration(milliseconds: 300));
    // Use pdfrx's actual delegate and selection callback, not a controller
    // simulation. This exercises selection extraction and its async sync path.
    final viewer = tester.widget<PdfViewer>(find.byType(PdfViewer));
    expect(viewer.controller!.isReady, isTrue);
    Object? selectionError;
    var selectionFinished = false;
    viewer.controller!.textSelectionDelegate.selectAllText().then((_) {
      selectionFinished = true;
    }, onError: (Object error) {
      selectionError = error;
      selectionFinished = true;
    });
    for (var i = 0; i < 100 && !controller.hasSelection; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
      final error = tester.takeException();
      if (error != null) throw error;
    }
    expect(selectionFinished, isTrue, reason: 'selection operation completed');
    expect(selectionError, isNull);
    expect(controller.hasSelection, isTrue, reason: 'pdfrx selection reached the reader');
    expect(controller.selectedText, contains('Hello real PDF selection'));
    expect(tester.takeException(), isNull);
    expect(find.byType(PdfToolbar), findsOneWidget);
    expect(find.textContaining('Hello real PDF selection'), findsWidgets);
    expect(find.byType(PdfViewer), findsOneWidget);
    expect(tester.getSize(find.byType(PdfViewer)).width, greaterThan(300));
    expect(tester.getSize(find.byType(PdfViewer)).height, greaterThan(400));
    var selectedPixels = 0;
    for (var i = 0; i < 50 && selectedPixels < 20000; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
      selectedPixels = await brightPixels();
    }
    expect(selectedPixels, greaterThan(20000), reason: 'PDF bright pixels before=$before after selection=$selectedPixels');
    // THƯ-31/PDF-SPEECH-AUDIT-001: trên PDFium THẬT, rect của pdfrx có
    // top > bottom (không gian PDF) nên `Rect.height` âm. Tách câu phải cho
    // lineRects vẽ được (karaoke tô sáng + tự cuộn dựa vào đây) — bộ lọc
    // toạ độ cũ đo bằng height màn hình từng loại sạch mọi ô chữ. Test thuần
    // ở pdf_sentence_splitting_test chỉ mô phỏng; khẳng định ở đây chạy trên
    // PDFium thật do CI cung cấp (PDFIUM_TEST_LIBRARY).
    final sentenceCues = await tester.runAsync<List<PdfSentenceCue>>(() async {
      final doc = await PdfDocument.openFile(fixturePath);
      try {
        return await PdfTextExtractor().extractSentences(doc.pages[0], 0);
      } finally {
        await doc.dispose();
      }
    });
    expect(sentenceCues, isNotNull);
    expect(sentenceCues, isNotEmpty, reason: 'fixture PDF phải tách được câu');
    expect(
      sentenceCues!.every((cue) => cue.lineRects.isNotEmpty),
      isTrue,
      reason: 'lineRects rỗng trên PDF thật = karaoke mất highlight',
    );
    expect(sentenceCues.every((cue) => cue.isUsable), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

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
import 'package:in4up/features/pdf_reader/pdf_reader_screen.dart';
import 'package:in4up/features/pdf_reader/models/pdf_sentence_cue.dart';
import 'package:in4up/features/pdf_reader/services/pdf_text_extractor.dart';
import 'package:in4up/features/pdf_reader/widgets/pdf_page_translate_panel.dart';
import 'package:in4up/features/pdf_reader/widgets/pdf_toolbar.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../translation/support/translation_fakes.dart';

// One-page, text-bearing PDF built in test code; no user document or network.
List<int> fixturePdf() {
  final content = 'BT /F1 22 Tf 70 700 Td (Hello real PDF selection) Tj ET';
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    '<< /Length ${content.length} >>\nstream\n$content\nendstream',
  ];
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

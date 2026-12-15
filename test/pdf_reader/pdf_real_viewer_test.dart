import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import 'package:pdfium_flutter/pdfium_flutter.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/app_theme.dart';
import 'package:in4up/features/mascot/mascot_bubble_visibility.dart';
import 'package:in4up/features/pdf_reader/pdf_reader_screen.dart';
import 'package:in4up/features/pdf_reader/pdf_reader_controller.dart';
import 'package:in4up/features/pdf_reader/widgets/pdf_page_translate_panel.dart';
import 'package:in4up/features/pdf_reader/widgets/pdf_toolbar.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../translation/support/translation_fakes.dart';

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
    await tester.pumpWidget(ChangeNotifierProvider<VocabularyProvider>.value(
      value: vocab,
      child: MaterialApp(
        theme: AppTheme.dark(), locale: const Locale('vi'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [AppLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        home: PdfReaderScreen(pdfPath: File('reference/meditation vocabulary.pdf').absolute.path),
      ),
    ));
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
    // The toolbar can scroll on a narrow phone; reach the real translate button.
    await tester.ensureVisible(find.byIcon(Icons.translate));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(Icons.translate));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.byType(PdfPageTranslatePanel), findsOneWidget);
    expect(find.byType(PdfViewer), findsOneWidget);
    expect(find.byType(PdfToolbar), findsOneWidget);
    controller.hidePageTranslatePanel();
    controller.applyViewerSelection(text: 'hello', fragments: const [PdfSelectionFragment(pageIndex: 0, startOffset: 0, endOffset: 5, bounds: Rect.zero)]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.byType(PdfToolbar), findsOneWidget);
    expect(find.textContaining('hello'), findsWidgets);
    expect(find.byType(PdfViewer), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

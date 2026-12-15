import 'dart:io';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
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
  testWidgets('real reader rebuilds for translation and selection', (tester) async {
    SharedPreferences.setMockInitialValues({});
    late Directory hiveDir;
    await tester.runAsync(() async {
      hiveDir = await Directory.systemTemp.createTemp('pdf-screen-test-');
      Hive.init(hiveDir.path);
      await Hive.openBox<String>('pdf_annotations');
    });
    addTearDown(() async { await Hive.close(); await hiveDir.delete(recursive: true); });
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
    // File missing deliberately: tests route and its real controller without
    // requiring platform PDFium. Not a substitute for a real PDF device test.
    await tester.pumpWidget(ChangeNotifierProvider<VocabularyProvider>.value(
      value: vocab,
      child: MaterialApp(
        theme: AppTheme.dark(), locale: const Locale('vi'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [AppLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        home: const PdfReaderScreen(pdfPath: '/missing-reader-fixture.pdf'),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    final controller = tester.widget<PdfToolbar>(find.byType(PdfToolbar)).controller;
    // The toolbar can scroll on a narrow phone; reach the real translate button.
    await tester.ensureVisible(find.byIcon(Icons.translate));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(Icons.translate));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.byType(PdfPageTranslatePanel), findsOneWidget);
    expect(find.byType(PdfToolbar), findsOneWidget);
    controller.hidePageTranslatePanel();
    controller.applyViewerSelection(text: 'hello', fragments: const [PdfSelectionFragment(pageIndex: 0, startOffset: 0, endOffset: 5, bounds: Rect.zero)]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.byType(PdfToolbar), findsOneWidget);
    expect(find.textContaining('hello'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

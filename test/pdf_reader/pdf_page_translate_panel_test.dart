import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/pdf_reader/models/pdf_page_translation.dart';
import 'package:in4up/features/pdf_reader/pdf_reader_controller.dart';
import 'package:in4up/features/pdf_reader/widgets/pdf_page_translate_panel.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:provider/provider.dart';
import 'package:in4up/features/translation/translation_service.dart';

import '../translation/support/translation_fakes.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PanelController extends ChangeNotifier implements PdfReaderController {
  bool visible = false;
  bool translating = false;
  String? error;
  List<PdfPageSentenceTranslation> translations = [];

  @override
  int get currentPage => 0;
  @override
  int get totalPages => 1;
  @override
  bool get pageTranslatePanelVisible => visible;
  @override
  bool get isTranslatingPage => translating;
  @override
  double get pageTranslateProgress => 0;
  @override
  String? get pageTranslateError => error;
  @override
  List<PdfPageSentenceTranslation> get pageTranslations => translations;
  @override
  int get pageTranslatedCount => translations.where((t) => t.hasTranslation).length;
  @override
  void hidePageTranslatePanel() { visible = false; notifyListeners(); }
  @override
  Future<void> translateCurrentPage({bool force = false}) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TranslationService service;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    service = translationTestService(google: RecordingTranslationEngine('google_free'));
    TranslationService.debugSetInstance(service);
  });
  tearDown(() {
    TranslationService.debugSetInstance(null);
    service.dispose();
  });

  testWidgets('PDF translation panel leaves page visible while opening and closing', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = _PanelController();
    final vocabulary = VocabularyProvider();
    addTearDown(controller.dispose);
    addTearDown(vocabulary.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<VocabularyProvider>.value(
      value: vocabulary,
      child: MaterialApp(home: Scaffold(body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Stack(children: [
          const Positioned.fill(child: ColoredBox(key: Key('pdf-page'), color: Colors.white)),
          Positioned(top: 0, child: TextButton(
            key: const Key('translate-button'),
            onPressed: () { controller.visible = true; controller.translating = true; controller.notifyListeners(); },
            child: const Text('translate'),
          )),
          Positioned(left: 0, right: 0, bottom: 0, child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (controller.pageTranslatePanelVisible)
                PdfPageTranslatePanel(controller: controller, onOpenInReadMode: () {}),
              const SizedBox(height: 80, child: Text('playback controls')),
            ],
          )),
        ]),
      ))),
    ));
    await tester.tap(find.byKey(const Key('translate-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.byType(PdfPageTranslatePanel), findsOneWidget);
    expect(find.byKey(const Key('pdf-page')), findsOneWidget);
    expect(tester.getSize(find.byType(PdfPageTranslatePanel)).height, lessThanOrEqualTo(306));
    controller.translating = false;
    controller.translations = const [PdfPageSentenceTranslation(
      pageIndex: 0, original: 'A page of text.', translation: 'Một trang văn bản.', bounds: Rect.zero,
    )];
    controller.notifyListeners();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('A page of text.'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(PdfPageTranslatePanel), findsNothing);
    expect(find.byKey(const Key('pdf-page')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:in4up/features/pdf_reader/models/pdf_word_info.dart';
import 'package:in4up/features/pdf_reader/pdf_reader_controller.dart';
import 'package:in4up/features/pdf_reader/widgets/pdf_word_tap_sheet.dart';
import 'package:in4up/features/word_lookup/services/word_insight_service.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Controller extends ChangeNotifier implements PdfReaderController {
  @override
  String get fileName => "fixture.pdf";
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    WordInsightService.resetForTest();
    WordInsightService.dictionaryRevisionOverride = () => 0;
    WordInsightService.dictionaryLookupOverride = (_) async => [];
    WordInsightService.dictionaryNamesOverride = () => {};
    WordInsightService.onlineLookupOverride = (_) async => null;
    WordInsightService.offlineMeaningOverride = (_) => 'xin chào';
    WordInsightService.offlineIpaOverride = (_) async => null;
    WordInsightService.targetLanguageOverride = () => 'VI';
  });
  tearDown(WordInsightService.resetForTest);
  for (final glass in [true, false]) {
    testWidgets('PDF word sheet displays selected word with glass=$glass', (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = _Controller();
      final vocab = VocabularyProvider();
      addTearDown(controller.dispose);
      addTearDown(vocab.dispose);
      await AppGlassSettings.setEnabled(glass);
      await tester.pumpWidget(ChangeNotifierProvider<VocabularyProvider>.value(
        value: vocab,
        child: MaterialApp(
        theme: AppTheme.dark(glass: glass),
        locale: const Locale('vi'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [AppLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        home: Scaffold(body: Builder(builder: (context) =>
          TextButton(onPressed: () => PdfWordTapSheet.show(context,
            const PdfWordInfo(text: 'Hello', bounds: Rect.zero, pageIndex: 0), controller),
            child: const Text('open'))))),
      ));
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.text('Hello'), findsWidgets);
      final rect = tester.getRect(find.text('Hello').first);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(720));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}

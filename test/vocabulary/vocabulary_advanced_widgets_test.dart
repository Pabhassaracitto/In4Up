import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/services/vocabulary/vocabulary_reconciliation.dart';
import 'package:in4up/widgets/vocabulary_review_screen.dart';
import 'package:in4up/widgets/local_expression_suggestions.dart';
import 'package:in4up/widgets/vocabulary_type_selector.dart';
import 'package:in4up/models/vocabulary_type.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/l10n/app_localizations.dart';

void main() {
  late Directory root;
  late VocabularyProvider provider;
  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('vocab-advanced-ui-');
    Hive.init(root.path);
    await Hive.openBox<String>('vocabulary_v2');
    await Hive.openBox<String>('vocabulary_form_link_ops_v1');
    await Hive.openBox('settings');
  });
  tearDownAll(() async { await Hive.close(); await root.delete(recursive: true); });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    provider = VocabularyProvider();
  });
  tearDown(() async {
    provider.dispose();
    await Hive.box<String>('vocabulary_v2').clear();
    if (Hive.isBoxOpen('vocabulary_form_link_ops_v1')) {
      await Hive.box<String>('vocabulary_form_link_ops_v1').clear();
    }
  });
  testWidgets('review is opt-in, confirms and undoes on a small viewport', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final base = WordEntry(id: 'base', word: 'study', meaning: 'learn');
    final surface = WordEntry(id: 'surface', word: 'studied', meaning: 'learned');
    provider.allWords.addAll([base, surface]);
    final operationErrors = <Object>[];
    final expectedPlan = VocabularyReconciliation.preview(provider.allWords);
    expect(expectedPlan, hasLength(1));
    expect(VocabularyReconciliation.isCurrent(expectedPlan.single, provider.allWords), isTrue);
    await tester.pumpWidget(ChangeNotifierProvider.value(value: provider,
      child: MaterialApp(home: VocabularyReviewScreen(
        onOperationError: operationErrors.add,
      ))));
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    expect(base.surfaceForms, isEmpty);
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
    await tester.runAsync(() async {
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed!.call();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await Hive.box<String>('vocabulary_form_link_ops_v1').flush();
      await Hive.box<String>('vocabulary_v2').flush();
      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while (provider.latestUndoableFormLinkReceipt == null &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull,
        reason: 'The review action should be either processing or completed.');
    expect(operationErrors, isEmpty, reason: operationErrors.join('\\n'));
    expect(find.textContaining('Liên kết đã đổi'), findsOneWidget);
    expect(provider.latestUndoableFormLinkReceipt?.count, 1,
        reason: operationErrors.join('\\n'));
    expect(base.surfaceForms, ['studied']);
    expect(provider.resolveSurfaceForm('studied'), same(surface));
    await tester.runAsync(() async {
      tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Hoàn tác đợt cuối'),
      ).onPressed!.call();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await Hive.box<String>('vocabulary_form_link_ops_v1').flush();
      await Hive.box<String>('vocabulary_v2').flush();
      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while (provider.latestUndoableFormLinkReceipt != null &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
    expect(base.surfaceForms, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('expression dictionary is collapsed and never writes on preview', (tester) async {
    var choices = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: LocalExpressionSuggestions(text: 'a piece of cake', language: 'en',
        onSelected: (_) => choices++),
    ))));
    expect(choices, 0);
    await tester.tap(find.text('Local expression readings'));
    await tester.pumpAndSettle();
    expect(find.textContaining('In4Up editorial lexicon v1'), findsOneWidget);
    await tester.tap(find.byTooltip('Choose this reading'));
    expect(choices, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets('selection type suggestion is deterministic and overridable', (tester) async {
    expect(suggestVocabularyType('word').type, VocabularyType.word);
    expect(suggestVocabularyType('take care of').type, VocabularyType.phrase);
    expect(suggestVocabularyType('Take care of it!').type, VocabularyType.sentence);
    expect(suggestVocabularyType('A line\nbreak').type, VocabularyType.sentence);
    var selected = VocabularyType.phrase;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: VocabularyTypeSelector(
        value: selected,
        onChanged: (type) => selected = type,
      )),
    ));
    await tester.tap(find.text('Sentence'));
    expect(selected, VocabularyType.sentence);
    expect(tester.takeException(), isNull);
  });

  test('advanced chrome has native priority translations and English fallback', () {
    for (final key in ['Rà soát từ vựng cục bộ', 'Từ loại', 'Nhãn nghĩa',
      'Tạo mục nghĩa riêng', 'Xác nhận liên kết đã chọn', 'Hoàn tác đợt cuối',
      'Nghĩa cụm từ từ dữ liệu cục bộ',
      'Loại mục (gợi ý theo vùng chữ; có thể đổi)',
      'Cụm/câu được lưu và ôn như mục riêng; không đổi đánh giá từng từ.']) {
      final en = AppUITranslations.translate(key, 'en');
      expect(en, isNot(key));
      for (final locale in ['hi', 'zh', 'zh-TW', 'si', 'my', 'th', 'ja']) {
        final translated = AppUITranslations.translate(key, locale);
        expect(translated, isNot(key), reason: '$locale: $key');
        expect(translated, isNot(en), reason: '$locale: $key');
      }
      expect(AppUITranslations.translate(key, 'bn'), isNot(key));
    }
  });
}

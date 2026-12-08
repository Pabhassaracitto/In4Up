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
  testWidgets('review is opt-in and restores durable undo on a small viewport', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final base = WordEntry(id: 'base', word: 'study', meaning: 'learn');
    final surface = WordEntry(id: 'surface', word: 'studied', meaning: 'learned');
    provider.allWords.addAll([base, surface]);
    final expectedPlan = VocabularyReconciliation.preview(provider.allWords);
    expect(expectedPlan, hasLength(1));
    expect(VocabularyReconciliation.isCurrent(expectedPlan.single, provider.allWords), isTrue);
    await tester.pumpWidget(ChangeNotifierProvider.value(value: provider,
      child: const MaterialApp(home: VocabularyReviewScreen())));
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    expect(base.surfaceForms, isEmpty);
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);

    FormLinkReceipt? receipt;
    await tester.runAsync(() async {
      receipt = await provider.confirmFormLinks(expectedPlan);
    });
    expect(receipt?.count, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(ChangeNotifierProvider.value(value: provider,
      child: const MaterialApp(home: VocabularyReviewScreen())));
    expect(base.surfaceForms, ['studied']);
    expect(provider.resolveSurfaceForm('studied'), same(surface));
    expect(provider.latestUndoableFormLinkReceipt?.count, 1);
    // LƯU Ý: màn hình import `localized_material.dart`, trong đó `Text` là
    // shim dịch — nó KHÔNG render chuỗi gốc mà render bản dịch theo locale.
    // Widget test chạy ở locale mặc định `en`, nên nút hiện "Undo last batch".
    // Tìm chuỗi tiếng Việt là tìm sai thứ (đây chính là lỗi làm job đỏ, không
    // phải lỗi hiển thị/restoration). Dùng chính bảng dịch để tra cho chắc.
    final undoLabel = AppUITranslations.translate('Hoàn tác đợt cuối', 'en');
    expect(undoLabel, isNot('Hoàn tác đợt cuối'),
        reason: 'shim dịch đang bật — nếu bằng nhau thì test dưới vô nghĩa');
    expect(find.text(undoLabel), findsOneWidget);

    var undone = 0;
    await tester.runAsync(() async {
      undone = await provider.undoFormLinks(receipt!);
    });
    expect(undone, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(ChangeNotifierProvider.value(value: provider,
      child: const MaterialApp(home: VocabularyReviewScreen())));
    expect(base.surfaceForms, isEmpty);
    expect(find.widgetWithText(TextButton, undoLabel), findsNothing);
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

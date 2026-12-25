import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/widgets/vocab_quick_save_sheet.dart';

void main() {
  testWidgets('lemma is opt-in, IPA is cleared on change, source example survives', (tester) async {
    VocabQuickSaveData? saved;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Builder(builder: (context) =>
      TextButton(onPressed: () async {
        saved = await VocabQuickSaveSheet.show(context, word: 'studied',
            meaning: 'source definition', phonetic: '/studied/',
            sourceContext: 'They studied yesterday.');
      }, child: const Text('open')),
    ))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // VOCAB-IMG-002 — nguyên nhân THẬT của job đỏ vocabulary-form-regressions
    // (vá 2026-12-09, lần 2):
    //
    // Sheet dựng các field trong `ListView(children: [...])`. ListView chỉ dựng
    // phần tử NẰM TRONG viewport, nên khi picker ảnh 120px được chèn lên đầu
    // danh sách, các TextField phía dưới (Dạng gốc / Nghĩa) KHÔNG được dựng ⇒
    // `find.byType(TextField).first` ném StateError "Bad state: No element".
    // `ensureVisible` không cứu được vì phần tử chưa tồn tại để cuộn tới.
    //
    // Cách đúng: dựng sheet ở khung cao hơn (màn hình thật của điện thoại cao
    // hơn 600px mặc định của flutter_test) rồi mới thao tác.
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpAndSettle();

    final canonical = tester.widget<TextField>(find.byType(TextField).first).controller!;
    expect(canonical.text, 'studied');
    final chip = find.widgetWithText(ActionChip, 'study');
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pump();
    expect(canonical.text, 'study');
    final saveButton = find.byType(FilledButton);
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(saved?.canonicalText, 'study');
    expect(saved?.example, 'They studied yesterday.');
    expect(saved?.phonetic, isEmpty);
    expect(saved?.meaning, isEmpty);
  });

  testWidgets('empty canonical text disables save and keep-separate restores source', (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: VocabQuickSaveSheet(
        word: 'studied', phonetic: '/source/', sourceContext: 'They studied.',
      )),
    ));
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpAndSettle();
    final canonical = find.byType(TextField).first;
    final controller = tester.widget<TextField>(canonical).controller!;
    await tester.enterText(canonical, '');
    await tester.pump();
    final saveBtn = find.byType(FilledButton);
    await tester.ensureVisible(saveBtn);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(saveBtn).onPressed, isNull);
    final restore = find.text('Keep the selected form as a separate entry');
    await tester.ensureVisible(restore);
    await tester.tap(restore);
    await tester.pump();
    expect(controller.text, 'studied');
    await tester.ensureVisible(saveBtn);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(saveBtn).onPressed, isNotNull);
  });

  test('new chrome has native translations and English fallback, not Vietnamese', () {
    for (final source in [
      'Dạng gốc / mục từ lưu',
      'Giữ nguyên hoặc chọn dạng gốc phù hợp ngữ cảnh',
      'Chỉ dùng chung đánh giá sau khi bạn xác nhận. Nguồn và lịch sử ôn được giữ nguyên.',
      'Giữ dạng đã chọn thành mục riêng',
      'Mục từ đã có: chỉ bổ sung chỗ trống và ngữ cảnh, không gộp điểm ôn.',
      'Đánh giá dùng chung với mục từ',
      'Biến thể đã xác nhận (bấm × để bỏ liên kết)',
      'Bỏ liên kết biến thể',
    ]) {
      final english = AppUITranslations.translate(source, 'en');
      expect(english, isNot(source));
      for (final locale in ['hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja']) {
        final native = AppUITranslations.translate(source, locale);
        expect(native, isNot(source), reason: locale);
        expect(native, isNot(english), reason: locale);
      }
      expect(AppUITranslations.translate(source, 'bn'), english);
    }
  });
}

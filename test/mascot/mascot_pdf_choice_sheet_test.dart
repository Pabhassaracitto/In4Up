import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/mascot/widgets/mascot_pdf_choice_sheet.dart';
import 'package:in4up/screens/read_mode/models/recent_file.dart';

void main() {
  RecentFile entry(String id, String path) => RecentFile(
    id: id,
    title: 'Trang chủ',
    type: RecentFileType.localPdf,
    localPath: path,
    lastOpened: DateTime.utc(2026, 12, 3),
  );

  testWidgets(
    'sheet shows raw duplicate titles/paths and returns selected record',
    (tester) async {
      final a = entry('a', '/one/book.pdf');
      final b = entry('b', '/two/book.pdf');
      RecentFile? selected;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          home: Scaffold(
            body: MascotPdfChoiceSheet(
              candidates: [a, b],
              onSelected: (file) {
                selected = file;
              },
              onCancel: () {},
            ),
          ),
        ),
      );
      expect(find.text('Choose a PDF to open'), findsOneWidget);
      expect(find.text('Trang chủ', findRichText: true), findsNWidgets(2));
      expect(find.text('Home', findRichText: true), findsNothing);
      await tester.tap(find.text('/two/book.pdf', findRichText: true));
      expect(selected, same(b));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cancel does not choose a book; compact layout remains scrollable',
    (tester) async {
      var cancelled = false;
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MascotPdfChoiceSheet(
              candidates: List.generate(
                30,
                (i) => entry('$i', '/books/$i.pdf'),
              ),
              onSelected: (_) => fail('cancel must not select'),
              onCancel: () {
                cancelled = true;
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('Cancel'));
      expect(cancelled, isTrue);
      expect(find.byType(ListView), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test('choice chrome has all eight priority-locale translations', () {
    for (final locale in ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja']) {
      expect(
        AppUITranslations.translate('Chọn PDF để mở', locale),
        isNot('Chọn PDF để mở'),
      );
    }
  });
}

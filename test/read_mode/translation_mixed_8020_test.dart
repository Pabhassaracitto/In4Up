// I4U-20-80 — Trộn 80/20: widget test cho TranslationLineDisplay.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_language.dart';
import 'package:in4up/features/translation/translation_display_mode.dart';
import 'package:in4up/features/translation/translation_toolbar.dart';

void main() {
  Widget buildDisplay({
    required TranslationDisplayMode mode,
    String original = 'Sáng nay thằng bé vẫn bước ra khỏi chăn ấm.',
    String? translation,
    bool inverse = false,
    bool blur = false,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: TranslationLineDisplay(
          originalText: original,
          translatedText: translation,
          displayMode: mode,
          blurTranslation: blur,
          targetLanguage: AppLanguageCatalog.vietnamese,
          mixed8020Inverse: inverse,
          originalWidget: const Text('ORIGINAL'),
        ),
      ),
    );
  }

  group('Trộn 80/20 — hiển thị dòng trộn', () {
    testWidgets('chèn từ mới vào nền và hiện dòng trộn', (tester) async {
      await tester.pumpWidget(buildDisplay(
        mode: TranslationDisplayMode.mixed8020,
        translation: 'The boy still steps out of the warm blanket.',
      ));

      // Dòng trộn chứa từ mới được chèn (20%) và từ nền (80%).
      expect(find.textContaining('boy'), findsOneWidget);
      expect(find.textContaining('chăn'), findsOneWidget);
      // Không hiện nguyên bản/dịch riêng lẻ (chưa bấm bật).
      expect(find.text('ORIGINAL'), findsNothing);
    });

    testWidgets('chạm dòng trộn hiện nguyên bản + bản dịch, chạm lại thu lại',
        (tester) async {
      await tester.pumpWidget(buildDisplay(
        mode: TranslationDisplayMode.mixed8020,
        translation: 'The boy still steps out of the warm blanket.',
      ));

      expect(find.text('ORIGINAL'), findsNothing);
      await tester.tap(find.textContaining('chăn'));
      await tester.pumpAndSettle();
      expect(find.text('ORIGINAL'), findsOneWidget);
      expect(
          find.text('The boy still steps out of the warm blanket.'),
          findsOneWidget);

      await tester.tap(find.textContaining('chăn'));
      await tester.pumpAndSettle();
      expect(find.text('ORIGINAL'), findsNothing);
    });

    testWidgets('chiều inverse: nền là bản dịch, chèn từ văn bản gốc',
        (tester) async {
      await tester.pumpWidget(buildDisplay(
        mode: TranslationDisplayMode.mixed8020,
        original: 'Sáng nay thằng bé vẫn bước ra khỏi chăn ấm.',
        translation: 'The boy still steps out of the warm blanket.',
        inverse: true,
      ));

      // Nền tiếng Anh (80%), từ tiếng Việt được chèn vào.
      expect(find.textContaining('blanket'), findsOneWidget);
      expect(find.textContaining('Sáng'), findsOneWidget);
      await tester.tap(find.textContaining('blanket'));
      await tester.pumpAndSettle();
      expect(find.text('ORIGINAL'), findsOneWidget);
    });

    testWidgets('không có bản dịch ⇒ chỉ hiện nguyên bản (không chèn bậy)',
        (tester) async {
      await tester.pumpWidget(buildDisplay(
        mode: TranslationDisplayMode.mixed8020,
        translation: null,
      ));

      expect(find.text('ORIGINAL'), findsOneWidget);
    });

    testWidgets('làm mờ ⇒ từ chèn mờ, chạm hiện lại từ chèn', (tester) async {
      await tester.pumpWidget(buildDisplay(
        mode: TranslationDisplayMode.mixed8020,
        translation: 'The boy still steps out of the warm blanket.',
        blur: true,
      ));

      // Chưa bật: chỉ dòng trộn (từ chèn mờ nhưng vẫn có mặt).
      expect(find.textContaining('boy'), findsOneWidget);
      expect(find.text('ORIGINAL'), findsNothing);

      await tester.tap(find.textContaining('boy'));
      await tester.pumpAndSettle();
      expect(find.text('ORIGINAL'), findsOneWidget);
    });
  });
}

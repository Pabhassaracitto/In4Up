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
    bool replace = false,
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
          mixed8020Replace: replace,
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

    testWidgets('ANDROID-1.37.0-TRỘN-TRẮNG: dòng trộn collapse KHÔNG throw '
        'và KHÔNG có nền đặc (mờ/trong suốt)', (tester) async {
      await tester.pumpWidget(buildDisplay(
        mode: TranslationDisplayMode.mixed8020,
        translation: 'The boy still steps out of the warm blanket.',
      ));

      // Dòng trộn hiện ra.
      expect(find.textContaining('boy'), findsOneWidget);

      // Walk toàn bộ cây dưới InkWell (dòng trộn): không DecoratedBox nào
      // có color đặc (alpha = 1) — nền trắng tinh che chữ là lỗi gốc.
      final inkWell = find.byType(InkWell);
      expect(inkWell, findsOneWidget);
      final decorations = tester.widgetList<DecoratedBox>(
        find.descendant(
            of: inkWell, matching: find.byType(DecoratedBox)),
      );
      for (final box in decorations) {
        final decoration = box.decoration;
        if (decoration is! BoxDecoration) continue;
        final color = decoration.color;
        expect(
          color == null || color.a < 1,
          isTrue,
          reason: 'collapsed mixed line có nền đặc ($color) — '
              'BUG ANDROID-1.37.0-TRỘN-TRẮNG tái phát',
        );
      }
    });

    testWidgets('replace: chỉ thay cặp tương ứng đáng tin cậy — giữ nguyên phần còn lại',
        (tester) async {
      await tester.pumpWidget(buildDisplay(
        mode: TranslationDisplayMode.mixed8020,
        original: 'câu hỏi này cần được trả lời đúng',
        translation: 'question this must be answered correctly',
        replace: true,
      ));

      // Dòng trộn thay theo nghĩa theo alignment vị trí (monotonic):
      // «này»→«this», «trả lời»→«answered» (tỷ lệ 20%, chọn đều);
      // các từ không có tương đương đáng tin cậy giữ nguyên.
      expect(find.text('câu hỏi this cần được answered đúng'),
          findsOneWidget);
      // Không thay theo vị trí (không «question» chèn vào giữa câu).
      expect(find.textContaining('question'), findsNothing);
    });

    testWidgets('ANDROID-1.37.0-TRỘN-TRẮNG: data adversarial không throw '
        '(chỉ punctuation / newline / CJK / rất dài)', (tester) async {      final cases = <({String original, String translation})>[
        (original: '... !!! ??? ——', translation: 'Hello world test.'),
        (
            original: 'Dòng 1\nDòng 2\nDòng 3.',
            translation: 'Line one\nLine two\nLine three.'),
        (
            original: '这是一段中文测试文本。',
            translation: 'This is an English test sentence.'),
        (
            original: 'a ' * 400,
            translation: 'word ' * 400),
        (original: 'x', translation: 'single'),
        (original: '.', translation: '!'),
      ];
      for (final c in cases) {
        await tester.pumpWidget(buildDisplay(
          mode: TranslationDisplayMode.mixed8020,
          original: c.original,
          translation: c.translation,
        ));
        // Không throw: cây build hoàn tất — hoặc dòng trộn, hoặc fallback
        // nguyên bản (widget đã biết tốt).
        expect(
          find.byType(InkWell).evaluate().length +
              find.text('ORIGINAL').evaluate().length,
          greaterThan(0),
          reason: 'case "${c.original.length > 20 ? c.original.substring(0, 20) : c.original}" không render '
              'đúng một trong hai nhánh',
        );
      }
    });
  });
}

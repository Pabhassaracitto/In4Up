// READ-ICONIZE-002 — Iconize ra Tab Đọc (dòng không box, WordTapPlainText).
//
// Vì sao test này tồn tại: trước đây Iconize chỉ sống trong panel dịch PDF
// (IconizeSentenceText — Text thường). Tab Đọc vẽ dòng bằng MỘT RichText có
// toán offset riêng (IPA WidgetSpan + displaySpans cho chạm từ), nên icon
// phải đi qua đúng toán đó: thay chữ bằng icon KHÔNG được làm lệch chỉ số
// ký tự mà `_wordAt` dùng để đổi toạ độ chạm → từ.
//
// Ba thứ được giữ khỏi lùi:
//   1. KEEP-TEXT — mọi đường lỗi (không có kết quả / kết quả của dòng khác /
//      span không khớp đúng offset từ / builder trả null) ⇒ giữ nguyên chữ.
//   2. A11Y — icon thay chữ nhưng screen reader vẫn đọc ĐÚNG TỪ GỐC
//      (Semantics label = surface form, blueprint nguyên tắc #6).
//   3. SOURCE-SCAN — dòng Tab Đọc phải đi qua IconizeSentenceScope, và
//      toggle "Icon hóa" phải có mặt trong TranslationToolbar (cả hai
//      layout hẹp/rộng) — không có toggle thì tính năng "có mà như không".
//
// Decode SVG thật không chạy trong test ⇒ dùng iconizeIconBuilderOverride
// (cùng kỹ thuật với iconized_rich_text_test.dart): kiểm CẤU TRÚC, không
// kiểm pixel.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/iconize/models/iconize_span.dart';
import 'package:in4up/models/word_analysis.dart';
import 'package:in4up/screens/read_mode/widgets/word_tap_plain_text.dart';
import 'package:in4up/services/syntax_highlighter_service.dart';

const _content = 'The cat drinks milk today.';
// "cat" [4,7) — "milk" [15,19)

List<AnalyzedWord> _words() => SyntaxHighlighterService.tokenizeText(_content)
    .map((word) => AnalyzedWord(word: word, wordType: WordType.noun))
    .toList();

IconizeSpan _span(int start, int end, String surface) => IconizeSpan(
      start: start,
      end: end,
      surfaceForm: surface,
      lemma: surface,
      pos: 'NOUN',
      concreteness: 5.0,
      iconAssetRef: 'bundle:fake',
      source: IconizeSource.localTwemoji,
    );

IconizeResult _result({String plainText = _content, List<IconizeSpan>? spans}) =>
    IconizeResult(
      plainText: plainText,
      spans: spans ?? [_span(4, 7, 'cat'), _span(15, 19, 'milk')],
      density: IconizeDensity.medium,
      actualIconPercent: 40,
    );

Widget _host({
  IconizeResult? result,
  IconizeIconBuilder? iconBuilder,
  Map<int, InlineSpan> wordIpa = const {},
}) {
  return MaterialApp(
    home: Scaffold(
      body: WordTapPlainText(
        content: _content,
        words: _words(),
        wordIpa: wordIpa,
        lineIndex: 0,
        fontSize: 20,
        textColor: Colors.black,
        wordStyle: (_, __) => const TextStyle(),
        iconizeResult: result,
        iconizeIconBuilderOverride: iconBuilder,
      ),
    ),
  );
}

/// RichText gốc của dòng (con trực tiếp của WordTapPlainText — KHÔNG phải
/// RichText do Text/IPA con sinh ra).
RichText _lineRichText(WidgetTester tester) => tester.widget<RichText>(
      find
          .descendant(
            of: find.byType(WordTapPlainText),
            matching: find.byType(RichText),
          )
          .first,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget iconBox(BuildContext _, IconizeSpan span, double size) => SizedBox(
        key: ValueKey('iconize-${span.lemma}'),
        width: size,
        height: size,
      );

  testWidgets('từ khớp span ⇒ icon thay chữ, chữ còn lại giữ nguyên',
      (tester) async {
    await tester.pumpWidget(_host(result: _result(), iconBuilder: iconBox));

    expect(find.byKey(const ValueKey('iconize-cat')), findsOneWidget);
    expect(find.byKey(const ValueKey('iconize-milk')), findsOneWidget);

    final plain = _lineRichText(tester).text.toPlainText();
    // Hai từ icon hóa thành placeholder; phần còn lại nguyên văn.
    expect(plain.contains('cat'), isFalse);
    expect(plain.contains('milk'), isFalse);
    expect(plain.contains('The '), isTrue);
    expect(plain.contains(' drinks '), isTrue);
    expect(plain.contains(' today.'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a11y — icon vẫn đọc ĐÚNG TỪ GỐC qua Semantics', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(result: _result(), iconBuilder: iconBox));
    expect(find.bySemanticsLabel('cat'), findsOneWidget);
    expect(find.bySemanticsLabel('milk'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('keep-text — không có kết quả ⇒ dòng vẽ y như cũ',
      (tester) async {
    await tester.pumpWidget(_host(result: null, iconBuilder: iconBox));
    expect(_lineRichText(tester).text.toPlainText(), _content);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keep-text — kết quả của DÒNG KHÁC bị bỏ qua', (tester) async {
    await tester.pumpWidget(_host(
      result: _result(plainText: 'A different sentence with cat inside.'),
      iconBuilder: iconBox,
    ));
    expect(find.byKey(const ValueKey('iconize-cat')), findsNothing);
    expect(_lineRichText(tester).text.toPlainText(), _content);
  });

  testWidgets('keep-text — span lệch offset (không trùng ranh giới từ) bị bỏ',
      (tester) async {
    await tester.pumpWidget(_host(
      // [5,7) lệch 1 ký tự so với từ "cat" [4,7) ⇒ không đoán, giữ chữ.
      result: _result(spans: [_span(5, 7, 'at')]),
      iconBuilder: iconBox,
    ));
    expect(find.byKey(const ValueKey('iconize-at')), findsNothing);
    expect(_lineRichText(tester).text.toPlainText(), _content);
  });

  testWidgets('keep-text — builder trả null ⇒ giữ chữ cho từ đó',
      (tester) async {
    await tester.pumpWidget(_host(
      result: _result(),
      iconBuilder: (context, span, size) =>
          span.lemma == 'cat' ? iconBox(context, span, size) : null,
    ));
    expect(find.byKey(const ValueKey('iconize-cat')), findsOneWidget);
    final plain = _lineRichText(tester).text.toPlainText();
    expect(plain.contains('milk'), isTrue, reason: 'builder null → giữ chữ');
  });

  testWidgets('IPA bật — icon và tầng IPA cùng cột, không nổ layout',
      (tester) async {
    await tester.pumpWidget(_host(
      result: _result(),
      iconBuilder: iconBox,
      wordIpa: {
        1: const TextSpan(text: 'kæt'), // "cat" là từ thứ 2 (index 1)
      },
    ));
    expect(find.byKey(const ValueKey('iconize-cat')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('SOURCE-SCAN — dây nối Tab Đọc không bị tháo', () {
    test('TextLineWidget bọc dòng bằng IconizeSentenceScope', () {
      final src = File('lib/screens/read_mode/widgets/text_line_widget.dart')
          .readAsStringSync();
      expect(src.contains('IconizeSentenceScope('), isTrue,
          reason: 'dòng Tab Đọc phải đi qua scope — toggle tắt thì scope '
              'trả null và dòng vẽ y như cũ');
      expect(src.contains('iconizeResult: iconizeResult'), isTrue);
      expect(src.contains('iconizeBundle: iconizeBundle'), isTrue);
    });

    test('TranslationToolbar có IconizeToggleButton ở cả hai layout', () {
      final src = File('lib/features/translation/translation_toolbar.dart')
          .readAsStringSync();
      expect('IconizeToggleButton()'.allMatches(src).length,
          greaterThanOrEqualTo(2),
          reason: 'toggle phải có mặt cả layout hẹp lẫn rộng — thiếu nút '
              'thì user không bật được Icon hóa ở Tab Đọc');
    });

    test('WordTapPlainText không gắn gesture riêng lên icon (chạm = chạm từ)',
        () {
      final src = File('lib/screens/read_mode/widgets/word_tap_plain_text.dart')
          .readAsStringSync();
      // Icon nằm trong Semantics + WidgetSpan, KHÔNG GestureDetector riêng:
      // chạm rơi xuống RenderParagraph ⇒ vẫn là chạm từ (phát âm + pop).
      final iconBranch = src.substring(
        src.indexOf('final iconWidget = _iconFor'),
        src.indexOf('} else if (ipa == null)'),
      );
      expect(iconBranch.contains('GestureDetector'), isFalse);
      expect(iconBranch.contains('Semantics('), isTrue);
    });
  });
}

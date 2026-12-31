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

import 'package:flutter/gestures.dart'
    show kDoubleTapTimeout, kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/features/iconize/models/iconize_span.dart';
import 'package:in4up/features/word_lookup/services/word_insight_service.dart';
import 'package:in4up/models/text_item.dart';
import 'package:in4up/models/word_analysis.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/screens/read_mode/controllers/read_mode_controller.dart';
import 'package:in4up/screens/read_mode/services/playback_controller.dart';
import 'package:in4up/screens/read_mode/widgets/read_word_ipa.dart';
import 'package:in4up/screens/read_mode/widgets/word_mini_pop.dart';
import 'package:in4up/screens/read_mode/widgets/word_tap_plain_text.dart';
import 'package:in4up/services/syntax_highlighter_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

// ── Fakes cho nhóm TƯƠNG TÁC (cùng khuôn với read_line_ipa_test) ───────────

class _Reader extends TextProvider {
  final spoken = <String>[];
  @override
  final lines = [TextItem(id: 'line', content: _content)];
  @override
  Future<void> speak(String text, {int? lineIndex, String? language}) async {
    spoken.add(text);
  }
}

class _Player extends ChangeNotifier implements PlayerProvider {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Playback extends ChangeNotifier implements PlaybackController {
  @override
  final activeLineNotifier = ValueNotifier(-1);
  @override
  final isSourceNotifier = ValueNotifier(true);
  @override
  void dispose() {
    activeLineNotifier.dispose();
    isSourceNotifier.dispose();
    super.dispose();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Controller extends ChangeNotifier implements ReadModeController {
  @override
  int getLineStartOffset(int lineIndex) => 0;
  @override
  void removeFloatingMenu() {}
  @override
  void showFloatingMenu(OverlayEntry entry, BuildContext context) =>
      entry.dispose();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Vocab extends ChangeNotifier implements VocabularyProvider {
  @override
  bool hasWord(String word) => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Dựng WordTapPlainText TRONG bộ provider thật (tap/giữ-kéo chạy đủ đường:
/// speak + WordMiniPop + selectTextWithOffsets) — icon qua override builder
/// để khỏi decode SVG trong test.
Future<_Reader> _mountInteractive(
  WidgetTester tester, {
  IconizeResult? result,
  IconizeIconBuilder? iconBuilder,
  Map<int, InlineSpan> wordIpa = const {},
}) async {
  final tp = _Reader();
  final pp = _Player();
  final playback = _Playback();
  final vocab = _Vocab();
  final controller = _Controller();
  addTearDown(() {
    tp.dispose();
    pp.dispose();
    playback.dispose();
    vocab.dispose();
    controller.dispose();
  });
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<TextProvider>.value(value: tp),
      ChangeNotifierProvider<PlayerProvider>.value(value: pp),
      ChangeNotifierProvider<PlaybackController>.value(value: playback),
      ChangeNotifierProvider<ReadModeController>.value(value: controller),
      ChangeNotifierProvider<VocabularyProvider>.value(value: vocab),
    ],
    child: MaterialApp(
      theme: ThemeData.dark(),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 600,
            child: WordTapPlainText(
              content: _content,
              words: _words(),
              wordIpa: wordIpa,
              lineIndex: 0,
              fontSize: 20,
              wordStyle: (_, __) => const TextStyle(),
              iconizeResult: result,
              iconizeIconBuilderOverride: iconBuilder,
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return tp;
}

/// RenderParagraph của dòng (để đổi "từ trong văn bản hiển thị" → toạ độ).
RenderParagraph _para(WidgetTester tester) =>
    tester.renderObject<RenderParagraph>(
      find
          .descendant(
            of: find.byType(WordTapPlainText),
            matching: find.byType(RichText),
          )
          .first,
    );

/// Toạ độ GLOBAL giữa chữ [word] trong văn bản HIỂN THỊ (sau khi icon đã
/// thay chữ bằng placeholder) — đo bằng chính RenderParagraph, không đoán.
Offset _wordCenter(WidgetTester tester, String word) {
  final para = _para(tester);
  final plain = para.text.toPlainText();
  final start = plain.indexOf(word);
  expect(start, greaterThanOrEqualTo(0), reason: '"$word" phải còn trong dòng');
  final boxes = para.getBoxesForSelection(
    TextSelection(baseOffset: start, extentOffset: start + word.length),
  );
  expect(boxes, isNotEmpty);
  return para.localToGlobal(boxes.first.toRect().center);
}

/// Giữa hai cú chạm đơn: đóng pop (không che dòng) + chờ QUA cửa sổ chạm
/// đúp — không chờ thì cú thứ hai thành double-tap (đọc nguyên dòng).
///
/// PHẢI chờ bằng THỜI GIAN THẬT (`runAsync` + `Future.delayed`):
/// `LineTapClassifier.registerTap` nhận `DateTime.now()` của đồng hồ THẬT,
/// còn `tester.pump(duration)` chỉ tiến đồng hồ ảo của fake async — pump
/// 300ms ảo thì hai cú chạm vẫn chỉ cách nhau vài chục ms thật ⇒ bị coi là
/// chạm đúp (CI đã bắt được đúng ca này ở lần chạy đầu).
Future<void> _cooldown(WidgetTester tester) async {
  WordMiniPop.dismiss();
  await tester.runAsync(() =>
      Future<void>.delayed(kDoubleTapTimeout + const Duration(milliseconds: 80)));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // TextProvider thật đọc storage khi khởi tạo — mở Hive NGOÀI fake async
  // (cùng lý do với read_line_ipa_test).
  late Directory storage;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await Directory.systemTemp.createTemp('read_iconize_test_');
    Hive.init(storage.path);
    await Hive.openBox('settings');
  });
  tearDownAll(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // WordMiniPop mở sau mỗi cú chạm từ — chặn mọi đường mạng/từ điển thật.
    WordInsightService.dictionaryLookupOverride = (_) async => [];
    WordInsightService.onlineLookupOverride = (_) async => null;
    WordInsightService.offlineIpaOverride = (_) async => null;
    WordInsightService.offlineMeaningOverride = (_) => 'Test definition';
    WordInsightService.targetLanguageOverride = () => 'VI';
  });
  tearDown(() {
    WordMiniPop.dismiss();
    WordInsightService.resetForTest();
  });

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

  group('TƯƠNG TÁC THẬT — chạm/giữ-kéo trên dòng có icon (HUB yêu cầu)', () {
    testWidgets('chạm giữa / nửa TRÁI / nửa PHẢI icon → đều đọc đúng "cat"',
        (tester) async {
      final tp = await _mountInteractive(tester,
          result: _result(), iconBuilder: iconBox);
      final rect = tester.getRect(find.byKey(const ValueKey('iconize-cat')));

      await tester.tapAt(rect.center);
      await tester.pump();
      expect(tp.spoken, ['cat']);

      await _cooldown(tester);
      await tester.tapAt(Offset(rect.left + 2, rect.center.dy));
      await tester.pump();
      expect(tp.spoken, ['cat', 'cat'],
          reason: 'mép trái placeholder: caret = displayStart ⇒ vẫn là từ');

      await _cooldown(tester);
      await tester.tapAt(Offset(rect.right - 2, rect.center.dy));
      await tester.pump();
      expect(tp.spoken, ['cat', 'cat', 'cat'],
          reason: 'mép phải: caret = displayStart+1 == end ⇒ vẫn là từ');
      expect(tester.takeException(), isNull);
    });

    testWidgets('từ LIỀN KỀ trước/sau icon không bị trôi offset',
        (tester) async {
      final tp = await _mountInteractive(tester,
          result: _result(), iconBuilder: iconBox);

      await tester.tapAt(_wordCenter(tester, 'The'));
      await tester.pump();
      expect(tp.spoken, ['The']);

      await _cooldown(tester);
      await tester.tapAt(_wordCenter(tester, 'drinks'));
      await tester.pump();
      expect(tp.spoken, ['The', 'drinks'],
          reason: 'từ ngay SAU icon — placeholder 1 ký tự, toán removed '
              'phải giữ displaySpans khớp');

      await _cooldown(tester);
      await tester.tapAt(_wordCenter(tester, 'today'));
      await tester.pump();
      expect(tp.spoken, ['The', 'drinks', 'today'],
          reason: 'từ sau HAI icon — offset dồn hai lần vẫn đúng');
      expect(tester.takeException(), isNull);
    });

    testWidgets('chạm TẦNG IPA dưới icon → vẫn là từ "cat" (rect qua '
        '_ipaWordKeys, không rơi vào caret lân cận)', (tester) async {
      final tp = await _mountInteractive(
        tester,
        result: _result(),
        iconBuilder: iconBox,
        wordIpa: {
          1: const TextSpan(text: 'kæt', style: TextStyle(fontSize: 12)),
        },
      );
      final ipa = find.descendant(
        of: find.byType(WordTapPlainText),
        matching: find.byType(ReadWordIpa),
      );
      expect(ipa, findsOneWidget);
      // Chạm đúng giữa tầng IPA (DƯỚI icon — ngoài hàng chữ chính).
      await tester.tapAt(tester.getCenter(ipa));
      await tester.pump();
      expect(tp.spoken, ['cat']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('GIỮ-KÉO NGANG QUA icon: vùng chọn trả VĂN BẢN GỐC '
        '(copy/tra từ đúng chữ, không có placeholder)', (tester) async {
      final tp = await _mountInteractive(tester,
          result: _result(), iconBuilder: iconBox);

      final gesture =
          await tester.startGesture(_wordCenter(tester, 'The'));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      expect(tp.selectedTextInfo, isNotNull,
          reason: 'giữ một từ phải vào chế độ chọn');

      await gesture.moveTo(_wordCenter(tester, 'drinks'));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(tp.selectedTextInfo!.text, 'The cat drinks',
          reason: 'selection lấy từ content gốc theo offset từ — từ bị '
              'icon hóa vẫn ra CHỮ, không ra ký tự placeholder');
      expect(tp.selectedTextInfo!.lineIndex, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('GIỮ trên CHÍNH icon → mỏ neo là từ icon, kéo tiếp qua '
        'icon thứ hai vẫn đúng', (tester) async {
      final tp = await _mountInteractive(tester,
          result: _result(), iconBuilder: iconBox);
      final cat = tester.getRect(find.byKey(const ValueKey('iconize-cat')));

      final gesture = await tester.startGesture(cat.center);
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      expect(tp.selectedTextInfo, isNotNull);
      expect(tp.selectedTextInfo!.text, 'cat',
          reason: 'mỏ neo phải là đúng từ dưới icon');

      final milk = tester.getRect(find.byKey(const ValueKey('iconize-milk')));
      await gesture.moveTo(milk.center);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tp.selectedTextInfo!.text, 'cat drinks milk');
      expect(tester.takeException(), isNull);
    });

    testWidgets('FALLBACK đường render THẬT: có kết quả nhưng KHÔNG có '
        'bundle (mất asset) ⇒ giữ chữ, chạm vẫn là chạm từ', (tester) async {
      // KHÔNG override builder ⇒ đi qua buildIconizeSpanIcon thật:
      // iconAssetRef "bundle:fake" + iconsBundle == null → trả null → giữ
      // chữ (SVG hỏng ở tầng decode đã có máy bắt riêng:
      // test/iconize/iconized_rich_text_broken_svg_test.dart — chung một
      // builder với đường này).
      final tp = await _mountInteractive(tester, result: _result());
      final plain = _para(tester).text.toPlainText();
      expect(plain, _content, reason: 'keep-text: không mất chữ nào');

      await tester.tapAt(_wordCenter(tester, 'cat'));
      await tester.pump();
      expect(tp.spoken, ['cat']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('icon + semantics khi TƯƠNG TÁC: sau khi chạm, label vẫn là '
        'từ gốc (pop không nuốt node)', (tester) async {
      final handle = tester.ensureSemantics();
      final tp = await _mountInteractive(tester,
          result: _result(), iconBuilder: iconBox);
      final rect = tester.getRect(find.byKey(const ValueKey('iconize-cat')));
      await tester.tapAt(rect.center);
      await tester.pump();
      expect(tp.spoken, ['cat']);
      expect(find.bySemanticsLabel('cat'), findsWidgets);
      handle.dispose();
    });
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

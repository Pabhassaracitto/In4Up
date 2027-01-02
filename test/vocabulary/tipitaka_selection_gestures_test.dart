// THƯ-52 (TIPI-TAP-WORDLIST-001) — phản hồi HUB trên PR #415: cần widget
// test cử chỉ THẬT (không chỉ gọi hàm), vì thứ dễ hỏng nhất là tương tác:
// long-press/kéo chọn, chạm lặp, chạm trong vùng cuộn, chữ Unicode, chữ lớn,
// màn nhỏ và nhãn cho TalkBack.
//
// Nguyên tắc chung: chạm MỘT điểm = tra từ; kéo/bôi = chọn cụm như cũ; cú
// chạm dọn vùng chọn KHÔNG được mở sheet; cuộn không bị hiểu thành chạm.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_lookup_target.dart';
import 'package:in4up/features/tipitaka/widgets/tipitaka_selectable_text.dart';
import 'package:in4up/features/tipitaka/widgets/tipitaka_word_lookup_sheet.dart';

const _pali = 'Evaṁ me sutaṁ: dhammaṁ deseti.';
const _vi = 'Tôi nghe như vầy: Ngài thuyết pháp.';
const _mixed = 'Thầy giảng “dhammaṁ” 🙂 rồi nghỉ.';

Widget _host(Widget child, {Size size = const Size(800, 600)}) => MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: size.width,
          height: size.height,
          child: child,
        ),
      ),
    );

/// Bộ thu ghi lại mọi sự kiện widget báo lên.
class _Spy {
  final taps = <int>[];
  final ranges = <TextSelection>[];

  Widget build(String text, {double textScale = 1.0}) => Builder(
        // Giữ MediaQuery của app (kích thước/insets) và chỉ đổi cỡ chữ.
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: TipitakaSelectableText(
            key: ValueKey<String>(text),
            text: text,
            style: const TextStyle(fontSize: 18),
            onWordTap: taps.add,
            onRangeSelected: ranges.add,
          ),
        ),
      );
}

void main() {
  late _Spy spy;

  setUp(() => spy = _Spy());

  testWidgets('chạm một từ → báo đúng offset của từ dưới ngón tay',
      (tester) async {
    await tester.pumpWidget(_host(spy.build(_pali)));
    final rect = tester.getRect(find.byType(TipitakaSelectableText));

    // Chạm gần đầu dòng ⇒ từ đầu tiên.
    await tester.tapAt(rect.topLeft + const Offset(4, 10));
    await tester.pumpAndSettle();

    expect(spy.taps, hasLength(1));
    expect(spy.ranges, isEmpty, reason: 'chạm một điểm không phải chọn cụm');
    final target = tipitakaTapTargetAt(_pali, spy.taps.single);
    expect(target, isNotNull);
    expect(target!.word, 'Evaṁ',
        reason: 'offset báo lên phải rơi vào từ thật dưới ngón tay');
  });

  testWidgets('chạm hai từ khác nhau (chạm lặp) → hai sự kiện, không bị nuốt',
      (tester) async {
    await tester.pumpWidget(_host(spy.build(_pali)));
    final rect = tester.getRect(find.byType(TipitakaSelectableText));

    await tester.tapAt(rect.topLeft + const Offset(4, 10));
    await tester.pumpAndSettle();
    await tester.tapAt(rect.topLeft + const Offset(120, 10));
    await tester.pumpAndSettle();

    expect(spy.taps, hasLength(2),
        reason: 'mỗi lần chạm phải báo một lần, không có cờ chặn dính lại');
    expect(spy.taps[1], greaterThan(spy.taps[0]),
        reason: 'chạm xa hơn về bên phải phải cho offset lớn hơn');
  });

  testWidgets('long-press rồi KÉO chọn cụm → báo TextSelection, không tra từ',
      (tester) async {
    await tester.pumpWidget(_host(spy.build(_pali)));
    final rect = tester.getRect(find.byType(TipitakaSelectableText));
    final start = rect.topLeft + const Offset(6, 10);

    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 700));
    await gesture.moveBy(const Offset(90, 0));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(spy.ranges, isNotEmpty,
        reason: 'kéo chọn phải đi đường chọn cụm như trước THƯ-52');
    // Kéo có thể báo nhiều lần cập nhật vùng chọn; lần cuối phải là vùng thật.
    expect(spy.ranges.last.isCollapsed, isFalse);
    expect(spy.taps, isEmpty,
        reason: 'thao tác chọn cụm không được biến thành "chạm tra từ"');
  });

  testWidgets('cú chạm DỌN vùng chọn không mở sheet (một lần duy nhất)',
      (tester) async {
    await tester.pumpWidget(_host(spy.build(_pali)));
    final rect = tester.getRect(find.byType(TipitakaSelectableText));

    final gesture = await tester.startGesture(rect.topLeft + const Offset(6, 10));
    await tester.pump(const Duration(milliseconds: 700));
    await gesture.moveBy(const Offset(80, 0));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(spy.ranges, isNotEmpty);

    // Chạm ĐÚNG vào vùng đang chọn ⇒ chỉ để bỏ chọn.
    await tester.tapAt(rect.topLeft + const Offset(6, 10));
    await tester.pumpAndSettle();
    expect(spy.taps, isEmpty, reason: 'chạm dọn chọn không phải chạm tra từ');

    // Chạm sang từ KHÁC ⇒ phải tra từ ngay, không phải chạm hai lần.
    await tester.tapAt(rect.topLeft + const Offset(150, 10));
    await tester.pumpAndSettle();
    expect(spy.taps, hasLength(1),
        reason: 'chạm ngoài vùng chọn là tra từ, không bị cờ dọn chọn nuốt');
  });

  testWidgets('chữ Unicode (Pāḷi có dấu, tiếng Việt, emoji) — offset luôn hợp lệ',
      (tester) async {
    for (final text in <String>[_pali, _vi, _mixed]) {
      spy.taps.clear();
      await tester.pumpWidget(_host(spy.build(text)));
      final rect = tester.getRect(find.byType(TipitakaSelectableText));
      await tester.tapAt(rect.topLeft + const Offset(20, 10));
      await tester.pumpAndSettle();
      expect(spy.taps, hasLength(1));
      final offset = spy.taps.single;
      expect(offset, inInclusiveRange(0, text.length));
      final target = tipitakaTapTargetAt(text, offset);
      expect(target, isNotNull,
          reason: 'chạm vào chữ "$text" phải ra một từ, không rơi vào hư không');
      expect(target!.word.trim(), isNotEmpty);
      expect(text.substring(target.start, target.end), target.word,
          reason: 'biên UTF-16 trả về phải cắt đúng từ trong chuỗi gốc');
    }
  });

  testWidgets('chữ LỚN (textScaler 2.0) vẫn chạm ra từ', (tester) async {
    await tester.pumpWidget(_host(spy.build(_pali, textScale: 2)));
    final rect = tester.getRect(find.byType(TipitakaSelectableText));
    await tester.tapAt(rect.topLeft + const Offset(6, 18));
    await tester.pumpAndSettle();
    expect(spy.taps, hasLength(1));
    expect(tipitakaTapTargetAt(_pali, spy.taps.single), isNotNull);
  });

  testWidgets('MÀN NHỎ 320×480: khối chữ vẫn chạm được từ', (tester) async {
    await tester.pumpWidget(
      _host(spy.build(_vi), size: const Size(320, 480)),
    );
    final rect = tester.getRect(find.byType(TipitakaSelectableText));
    expect(rect.width, lessThanOrEqualTo(320));
    await tester.tapAt(rect.topLeft + const Offset(6, 10));
    await tester.pumpAndSettle();
    expect(spy.taps, hasLength(1));
    expect(tipitakaTapTargetAt(_vi, spy.taps.single)!.word, 'Tôi');
  });

  testWidgets('CUỘN trong danh sách không bị hiểu là chạm tra từ',
      (tester) async {
    await tester.pumpWidget(_host(
      ListView(
        children: [
          for (var i = 0; i < 30; i++)
            Padding(
              padding: const EdgeInsets.all(6),
              child: i == 0
                  ? spy.build(_pali)
                  : Text('dòng $i — nội dung khác để cuộn'),
            ),
        ],
      ),
    ));
    final rect = tester.getRect(find.byType(TipitakaSelectableText));

    // Vuốt dọc để cuộn danh sách: KHÔNG được tính là chạm.
    await tester.dragFrom(rect.center, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(spy.taps, isEmpty,
        reason: 'vuốt cuộn là thao tác cuộn, không phải chạm tra từ');
  });

  testWidgets('sheet hành động có NHÃN đọc được cho TalkBack', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TipitakaWordLookupSheet(
          word: 'dhammaṁ',
          languageLabel: 'Pāḷi',
          citation: 'DN 1.1',
          source: TipitakaLookupSource.none,
          sourceName: '',
          isWholeCluster: false,
          showRating: false,
          onAction: (_) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // Mỗi hành động là một mục CÓ NHÃN CHỮ và bấm được — trình đọc màn hình
    // đọc đúng nhãn đó, không phải icon trần vô nghĩa. Locale của test là `en`
    // (xem `tipitaka_tap_wordlist_test.dart`), nên đối chiếu bản dịch thật.
    for (final key in <String>['Lưu từ vào Worklist', 'Sao chép kèm trích dẫn']) {
      final label = AppUITranslations.translate(key, 'en');
      final finder = find.widgetWithText(ListTile, label);
      expect(finder, findsOneWidget, reason: 'thiếu hành động "$key"');
      expect(tester.widget<ListTile>(finder).onTap, isNotNull,
          reason: '"$key" phải bấm được (TalkBack cần hành động, không chỉ chữ)');
    }
    // Nguồn không có ⇒ KHÔNG có nút tra giả.
    expect(
      find.widgetWithText(
          ListTile, AppUITranslations.translate('Tra từ điển', 'en')),
      findsNothing,
    );
    semantics.dispose();
  });
}

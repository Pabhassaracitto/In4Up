// AI-MODEL-KIND-001 — WIDGET TEST cho việc GOM NHÓM ô chọn model.
//
// HUB yêu cầu bằng chứng RIÊNG (bình luận PR #414): test màu nút gạt không
// chứng minh gì về model. Tệp này dựng ĐÚNG hộp thoại sản phẩm
// (`_ProviderFormDialog` qua `buildProviderFormDialogForTest`) trong theme
// production rồi kiểm trên CÂY WIDGET THẬT.
//
// PHẠM VI — nói rõ để không ai đọc quá lời:
//   Thay đổi này chỉ GOM NHÓM và GHI NHÃN. Bốn ô chọn vẫn dùng chung một
//   danh sách `_models` (`List<String>` thuần, KHÔNG có metadata năng lực),
//   nên nó KHÔNG lọc và KHÔNG ngăn người dùng chọn sai loại model. Test ở
//   đây kiểm đúng chừng đó: thứ tự nhóm, nhãn nhóm, và bốn ô giữ nguyên
//   `value`/`onChanged` của riêng mình sau khi bị gom.
//
// Chạy: flutter test test/ai/ai_model_group_widget_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/app_theme.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/screens/settings/ai_providers_screen.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cấu hình có SẴN bốn model KHÁC NHAU: nếu việc gom nhóm nối nhầm dây, ô này
/// sẽ hiện giá trị của ô kia và test đổ ngay.
const AiProviderConfig _cauHinh = AiProviderConfig(
  id: 'nguon-thu',
  label: 'Nguồn thử',
  baseUrl: 'https://vi-du.invalid/v1',
  chatModel: 'model-chat',
  translationModel: 'model-dich',
  sttModel: 'model-stt',
  ttsModel: 'model-doc',
);

const List<String> _khoaNhom = [
  'ai-model-group-llm',
  'ai-model-group-stt',
  'ai-model-group-tts',
];

Widget _host(
  Widget child, {
  double width = 400,
  double height = 900,
  double textScale = 1.0,
  Locale locale = const Locale('vi'),
}) {
  return MaterialApp(
    locale: locale,
    theme: AppTheme.dark(),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        // Hộp thoại dùng `DraggableScrollableSheet` ⇒ phải có chiều cao BỊ
        // CHẶN, không bọc trong `SingleChildScrollView`.
        child: Scaffold(
          body: SizedBox(width: width, height: height, child: child),
        ),
      ),
    ),
  );
}

/// Dựng hộp thoại thật và cuộn tới khối «Model theo năng lực».
Future<void> _moHopThoai(
  WidgetTester tester, {
  double width = 400,
  double textScale = 1.0,
  Locale locale = const Locale('vi'),
}) async {
  await tester.pumpWidget(_host(
    buildProviderFormDialogForTest(existing: _cauHinh),
    width: width,
    textScale: textScale,
    locale: locale,
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 150));

  // Hộp thoại là `DraggableScrollableSheet` > `ListView`: danh sách dựng
  // LƯỜI, phần tử ngoài khung nhìn CHƯA TỒN TẠI trong cây. Vòng CI trước
  // đỏ đúng vì chuyện này — `find.byType(ModelPickerField)` trả 0, không
  // phải vì nhóm hỏng. Phải cuộn cho tới khi khối model được dựng.
  final moc = find.byKey(const Key('ai-model-group-llm'));
  if (moc.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      moc,
      240,
      // `.first` = `ListView` của hộp thoại: nó là TỔ TIÊN nên đứng trước
      // trong thứ tự duyệt, còn mỗi `TextField` của biểu mẫu cũng tạo một
      // `Scrollable` riêng — `.last` sẽ bắt nhầm vào ô nhập.
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 80,
    );
  }
  await tester.ensureVisible(moc);
  await tester.pump();
}

/// Mọi chuỗi hiển thị trong nhánh con của [khoa]. Dự án dùng lớp `Text` đệm
/// của `localized_material` nên `find.text` không bắt được; đọc qua
/// `RichText` là cách duy nhất chắc chắn.
/// Loại luôn glyph của `Icon`: `Icon` cũng dựng `RichText`, nội dung là một
/// ký tự trong vùng dùng riêng (U+E000–U+F8FF) — vòng CI trước test `locale
/// en` đỏ oan vì tưởng đó là một nhãn rỗng.
bool _laChuThat(String t) =>
    t.trim().isNotEmpty &&
    !t.runes.any((c) => c >= 0xE000 && c <= 0xF8FF);

List<String> _chuTrong(WidgetTester tester, String khoa) {
  return tester
      .widgetList<RichText>(find.descendant(
        of: find.byKey(Key(khoa)),
        matching: find.byType(RichText),
      ))
      .map((w) => w.text.toPlainText())
      .where(_laChuThat)
      .toList();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AI-MODEL-KIND-001 — gom nhóm ô chọn model', () {
    testWidgets('ba tiêu đề nhóm dựng đúng thứ tự, ôm đúng ô chọn',
        (tester) async {
      await _moHopThoai(tester);

      for (final khoa in _khoaNhom) {
        expect(find.byKey(Key(khoa)), findsOneWidget,
            reason: 'Thiếu tiêu đề nhóm $khoa.');
      }

      // Cột chứa tiêu đề + ô chọn: đọc THỨ TỰ CON thật trong cây widget.
      final cot = tester.widget<Column>(find
          .ancestor(
            of: find.byKey(const Key('ai-model-group-llm')),
            matching: find.byType(Column),
          )
          .first);

      String moTa(Widget w) {
        if (w is ModelPickerField) return 'o:${w.value}';
        final k = w.key;
        if (k is ValueKey<String>) return 'nhom:${k.value}';
        return w.runtimeType.toString();
      }

      expect(
        cot.children.map(moTa).toList(),
        <String>[
          'nhom:ai-model-group-llm',
          'o:model-chat',
          'o:model-dich',
          'nhom:ai-model-group-stt',
          'o:model-stt',
          'nhom:ai-model-group-tts',
          'o:model-doc',
        ],
        reason: 'Gom nhóm phải giữ ĐÚNG ô dưới ĐÚNG tiêu đề, và mỗi ô giữ '
            'giá trị của riêng nó (không nối chéo dây).',
      );
    });

    testWidgets('tiêu đề nhóm: việc bằng tiếng Việt trước, mã kỹ thuật sau',
        (tester) async {
      await _moHopThoai(tester);

      final mong = {
        'ai-model-group-llm': ('Hiểu & viết chữ', 'LLM'),
        'ai-model-group-stt': ('Nghe thành chữ', 'STT'),
        'ai-model-group-tts': ('Đọc chữ thành tiếng', 'TTS'),
      };

      for (final e in mong.entries) {
        final chu = _chuTrong(tester, e.key).join(' | ');
        expect(chu, contains(e.value.$1),
            reason: '${e.key} phải nêu VIỆC bằng tiếng Việt: $chu');
        expect(chu, contains(e.value.$2),
            reason: '${e.key} phải có huy hiệu mã kỹ thuật: $chu');
        // Phân biệt bằng CHỮ + BIỂU TƯỢNG, không bằng màu.
        expect(
          find.descendant(of: find.byKey(Key(e.key)), matching: find.byType(Icon)),
          findsOneWidget,
          reason: '${e.key} phải có biểu tượng riêng (không phân biệt bằng màu).',
        );
      }
    });

    testWidgets('bốn ô chọn giữ nguyên value và onChanged của riêng mình',
        (tester) async {
      await _moHopThoai(tester);

      List<ModelPickerField> doc() => tester
          .widgetList<ModelPickerField>(find.byType(ModelPickerField))
          .toList();

      final truoc = doc();
      expect(truoc.length, 4, reason: 'Phải còn đủ 4 ô chọn sau khi gom nhóm.');
      expect(truoc.map((e) => e.label).toSet().length, 4,
          reason: 'Bốn ô phải có bốn nhãn khác nhau.');
      expect(truoc.map((e) => e.value).toList(),
          ['model-chat', 'model-dich', 'model-stt', 'model-doc']);

      // Gọi THẲNG handler của ô STT: chứng minh dây còn nối đúng trường state
      // mà không phụ thuộc vào thao tác mở bảng chọn.
      truoc[2].onChanged('model-stt-moi');
      await tester.pump();

      final sau = doc();
      expect(sau[2].value, 'model-stt-moi',
          reason: 'onChanged của ô STT phải ghi vào đúng state của nó.');
      expect(sau.map((e) => e.value).toList(),
          ['model-chat', 'model-dich', 'model-stt-moi', 'model-doc'],
          reason: 'Đổi một ô không được làm lây sang ô khác.');
    });

    testWidgets('bốn ô vẫn dùng CHUNG một danh sách model (chưa lọc theo loại)',
        (tester) async {
      await _moHopThoai(tester);

      final o = tester
          .widgetList<ModelPickerField>(find.byType(ModelPickerField))
          .toList();
      // Ghim đúng phạm vi HUB nêu: đây là nhãn, KHÔNG phải bộ lọc. Nếu sau
      // này thật sự lọc theo năng lực, test này sẽ đỏ và phải viết lại —
      // đó là ý đồ, để không ai mô tả quá lời về tính năng.
      for (final e in o) {
        expect(e.models, same(o.first.models),
            reason: 'Chưa có metadata năng lực: 4 ô vẫn chung một danh sách.');
      }
    });
  });

  group('AI-MODEL-KIND-001 — chữ lớn, màn hẹp, ngôn ngữ khác', () {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('textScaler $scale trên màn 320 px: không tràn',
          (tester) async {
        tester.view.physicalSize = const Size(320, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await _moHopThoai(tester, width: 320, textScale: scale);

        // In nguyên văn lỗi: log runner nằm ở blob storage bị chặn egress nên
        // thông điệp này là thứ duy nhất đọc được qua annotation khi CI đỏ.
        final loi = tester.takeException();
        expect(loi, isNull,
            reason: 'textScaler $scale trên 320 px làm vỡ bố cục nhóm: $loi');

        for (final khoa in _khoaNhom) {
          expect(tester.getSize(find.byKey(Key(khoa))).width,
              lessThanOrEqualTo(320.0),
              reason: '$khoa rộng quá 320 px khi textScaler $scale.');
        }
      });
    }

    testWidgets('locale en: vẫn đủ ba nhóm, mã kỹ thuật không bị dịch',
        (tester) async {
      await _moHopThoai(tester, locale: const Locale('en'));

      expect(tester.takeException(), isNull);
      for (final khoa in _khoaNhom) {
        expect(find.byKey(Key(khoa)), findsOneWidget);
      }
      final ma = {'llm': 'LLM', 'stt': 'STT', 'tts': 'TTS'};
      for (final e in ma.entries) {
        final chu = _chuTrong(tester, 'ai-model-group-${e.key}');
        expect(chu, contains(e.value),
            reason: 'Mã ${e.value} là thuật ngữ, không dịch: $chu');
        // Tiêu đề = MÔ TẢ VIỆC + huy hiệu mã ⇒ phải có đúng hai chuỗi, và
        // chuỗi mô tả việc không được rỗng hay trùng chính cái mã.
        final viec = chu.where((t) => t != e.value).toList();
        expect(viec, hasLength(1),
            reason: 'Nhóm ${e.key} ở locale en: $chu');
        expect(viec.single.trim(), isNotEmpty,
            reason: 'Nhóm ${e.key} mất phần mô tả việc ở locale en.');
      }
    });
  });
}

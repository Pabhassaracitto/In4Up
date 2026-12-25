import 'package:flutter/material.dart' as material;
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/tab_palette.dart';
import 'package:in4up/features/dictionary/services/dict_css_policy.dart';
import 'package:in4up/features/dictionary/services/dict_original_html.dart';
import 'package:in4up/features/dictionary/services/dict_text_cleaner.dart';
import 'package:in4up/features/dictionary/widgets/dict_breadcrumb.dart';
import 'package:in4up/features/dictionary/widgets/dict_definition_view.dart';
import 'package:in4up/features/dictionary/widgets/dict_entry_palette.dart';
import 'package:in4up/features/dictionary/widgets/dict_headword.dart';

/// DICT-002-EUDIC-PARITY — khoá BẰNG SỐ những gì task này đổi.
///
/// Vì sao test này tồn tại (thay vì chỉ chụp ảnh trước/sau):
///   * "khớp màu Eudic" là một yêu cầu **cảm tính** — nếu không có test, lần
///     sau ai đó đổi `warning` thành `success` thì ảnh chụp cũ vẫn đúng, còn
///     app thì đã khác. Test dưới đây khoá ĐÚNG vai → token cho từng thuộc
///     tính (số thứ tự nghĩa, câu ví dụ, vạch trích dẫn, icon loa, từ khoá,
///     hộp phiên âm, breadcrumb) ở CẢ nền tối và nền sáng.
///   * Mọi ngưỡng tương phản được ĐO bằng WCAG (`contrastRatio`) trên nền
///     thật của từng theme, không phải "trông ổn".
///
/// Ghi chú trung thực: ảnh Eudic do owner gửi là **mô tả bằng lời** (hổ phách,
/// cam, xanh lá, xám, lam…), không có pixel để lấy mã hex. Vì vậy test không
/// khẳng định "bằng Eudic" — nó khẳng định (a) vai nào mang token nào và
/// (b) tương phản đo được của từng vai trên từng nền.
void main() {
  // Ba mức nền tối người dùng chọn được (BackgroundDarkness = deep/standard/soft).
  const darkSurfaces = <String, material.Color>{
    'modal Đậm #021629': material.Color(0xFF021629),
    'modal Vừa #12283C': material.Color(0xFF12283C),
    'modal Nhẹ #1E354A': material.Color(0xFF1E354A),
    'elevated Vừa #0B1B2B': material.Color(0xFF0B1B2B),
  };
  const lightSurface = material.Color(0xFFFFFFFF);

  List<DictPosGroup> groups() => <DictPosGroup>[
        const DictPosGroup(
          pos: 'adj',
          senses: <DictSense>[
            DictSense('hạnh phúc', examples: <String>['a happy child']),
            DictSense('vui vẻ', examples: <String>['happy ending']),
          ],
        ),
      ];

  group('bảng vai → token: tương phản ĐO ĐƯỢC trên mọi nền tối', () {
    test('mọi vai CHỮ đạt AA 4.5:1 trên cả ba mức nền + tầng elevated', () {
      final p = DictEntryPalette.dark;
      final roles = <String, material.Color>{
        'headword': p.headword,
        'phoneticText': p.phoneticText,
        'posText': p.posText,
        'senseNumber': p.senseNumber,
        'senseText': p.senseText,
        'exampleText': p.exampleText,
        'metaText': p.metaText,
      };
      for (final surface in darkSurfaces.entries) {
        for (final role in roles.entries) {
          final ratio = contrastRatio(role.value, surface.value);
          expect(ratio, greaterThanOrEqualTo(4.5),
              reason: '${role.key} trên ${surface.key} chỉ '
                  '${ratio.toStringAsFixed(2)}:1 — dưới AA');
        }
      }
    });

    test('vạch trích dẫn + icon loa đạt 3:1 (ngưỡng hình) trên mọi nền', () {
      final p = DictEntryPalette.dark;
      for (final surface in darkSurfaces.entries) {
        expect(contrastRatio(p.exampleBar, surface.value),
            greaterThanOrEqualTo(3.0),
            reason: 'vạch ví dụ trên ${surface.key}');
        expect(contrastRatio(p.exampleSpeaker, surface.value),
            greaterThanOrEqualTo(3.0),
            reason: 'icon loa trên ${surface.key}');
      }
    });

    test('phiên âm nằm trong HỘP xám: chữ trong hộp vẫn ≥ 4.5:1', () {
      final p = DictEntryPalette.dark;
      final ratio = contrastRatio(p.phoneticText, p.phoneticSurface);
      expect(ratio, greaterThanOrEqualTo(4.5),
          reason: 'chữ phiên âm trên nền hộp phiên âm chỉ '
              '${ratio.toStringAsFixed(2)}:1');
      // Hộp phải KHÁC nền modal, nếu không "hộp" chỉ là chữ trôi tự do.
      expect(p.phoneticSurface, isNot(AppColors.surfaceModal));
    });

    test('các vai đến từ token ĐÃ CÓ (không thêm mã màu mới)', () {
      final p = DictEntryPalette.dark;
      expect(p.headword, AppColors.gold);
      expect(p.senseNumber, AppColors.warning);
      expect(p.senseText, AppColors.textPrimary);
      expect(p.exampleText, AppColors.textMuted);
      expect(p.exampleBar, TabPalette.read.color);
      expect(p.exampleSpeaker, AppColors.accentRemember);
      expect(p.posText, AppColors.categoryVideo);
    });
  });

  group('bảng vai → token: nền SÁNG (WordAnalysisSheet trắng)', () {
    test('mọi vai chữ + hình đạt ngưỡng trên #FFFFFF', () {
      final p = DictEntryPalette.light;
      final textRoles = <String, material.Color>{
        'headword': p.headword,
        'posText': p.posText,
        'senseNumber': p.senseNumber,
        'senseText': p.senseText,
        'exampleText': p.exampleText,
        'metaText': p.metaText,
      };
      for (final role in textRoles.entries) {
        expect(contrastRatio(material.Color.alphaBlend(role.value, lightSurface), lightSurface),
            greaterThanOrEqualTo(4.5),
            reason: '${role.key} trên nền trắng chỉ '
                '${contrastRatio(material.Color.alphaBlend(role.value, lightSurface), lightSurface).toStringAsFixed(2)}'
                ':1');
      }
      expect(contrastRatio(p.exampleBar, lightSurface),
          greaterThanOrEqualTo(3.0));
      expect(contrastRatio(p.exampleSpeaker, lightSurface),
          greaterThanOrEqualTo(3.0));
    });

    test('biến thể sáng KHÁC biến thể tối nhưng giữ huệ màu', () {
      final dark = DictEntryPalette.dark;
      final light = DictEntryPalette.light;
      expect(light.headword, isNot(dark.headword));
      // Dùng lại token tối trên nền trắng chỉ đạt 1.57:1 (vàng Bodhi) ⇒ phải
      // là màu đã hạ sáng, không phải token y nguyên.
      expect(contrastRatio(dark.headword, lightSurface), lessThan(4.5));
      final hue = (material.HSLColor.fromColor(light.headword).hue -
              material.HSLColor.fromColor(dark.headword).hue)
          .abs();
      expect(hue < 12 || hue > 348, isTrue,
          reason: 'huệ màu lệch quá xa: $hue°');
    });
  });

  group('DictDefinitionView — màu + khối đã đổi (nền tối)', () {
    Future<void> pump(
      WidgetTester tester, {
      bool light = false,
      void Function(String)? onPlay,
      DictEntryPalette? palette,
    }) =>
        tester.pumpWidget(material.MaterialApp(
          home: material.Scaffold(
            body: material.SingleChildScrollView(
              child: DictDefinitionView(
                groups: groups(),
                compact: false,
                light: light,
                palette: palette,
                onSpeakExample: onPlay,
              ),
            ),
          ),
        ));

    testWidgets('số thứ tự nghĩa CAM, chữ nghĩa NGÀ (không còn lam nhạt)',
        (tester) async {
      await pump(tester);
      final number = tester.widget<material.Text>(find.text('1.').first);
      expect(number.style!.color, DictEntryPalette.dark.senseNumber);
      final sense = tester.widget<material.Text>(find.text('hạnh phúc'));
      expect(sense.style!.color, DictEntryPalette.dark.senseText);
      // Đánh số lại từ 1 ở mỗi nhóm loại từ (chuẩn từ điển in).
      expect(find.text('2.'), findsOneWidget);
    });

    testWidgets('câu ví dụ: xám + nghiêng + vạch trích dẫn LAM 2px',
        (tester) async {
      await pump(tester);
      final example = tester.widget<material.Text>(find.text('a happy child'));
      expect(example.style!.color, DictEntryPalette.dark.exampleText);
      expect(example.style!.fontStyle, material.FontStyle.italic);

      final bars = tester
          .widgetList<material.Container>(
              find.byKey(DictDefinitionView.exampleBarKey))
          .toList();
      expect(bars.length, 2, reason: 'mỗi câu ví dụ một khối trích dẫn');
      for (final bar in bars) {
        final border = (bar.decoration! as material.BoxDecoration).border!;
        final left = (border as material.Border).left;
        expect(left.color, DictEntryPalette.dark.exampleBar);
        expect(left.width, 2);
      }
    });

    testWidgets('không có onSpeakExample ⇒ KHÔNG vẽ icon loa giả',
        (tester) async {
      await pump(tester);
      expect(find.byKey(DictDefinitionView.exampleSpeakerKey), findsNothing);
    });

    testWidgets('có onSpeakExample ⇒ icon loa LỤC + bấm là nghe đúng câu',
        (tester) async {
      final played = <String>[];
      await pump(tester, onPlay: played.add);
      final icons = tester.widgetList<material.Icon>(
          find.byKey(DictDefinitionView.exampleSpeakerKey));
      expect(icons.length, 2);
      for (final icon in icons) {
        expect(icon.color, DictEntryPalette.dark.exampleSpeaker);
      }
      await tester.tap(find.text('happy ending'));
      await tester.pump();
      expect(played, <String>['happy ending']);
    });

    testWidgets('nền sáng dùng bảng SÁNG, không dùng token tối',
        (tester) async {
      await pump(tester, light: true);
      final number = tester.widget<material.Text>(find.text('1.').first);
      expect(number.style!.color, DictEntryPalette.light.senseNumber);
      final sense = tester.widget<material.Text>(find.text('hạnh phúc'));
      expect(sense.style!.color, DictEntryPalette.light.senseText);
    });
  });

  group('DictHeadword — từ khoá hổ phách + phiên âm trong HỘP', () {
    testWidgets('màu từ khoá + hộp phiên âm đúng token, cả hai nền',
        (tester) async {
      for (final palette in <DictEntryPalette>[
        DictEntryPalette.dark,
        DictEntryPalette.light,
      ]) {
        await tester.pumpWidget(material.MaterialApp(
          home: material.Scaffold(
            body: DictHeadword(
              headword: 'happy',
              phonetic: 'ˈhæpi',
              palette: palette,
            ),
          ),
        ));
        final word = tester.widget<material.Text>(find.text('happy'));
        expect(word.style!.color, palette.headword);
        final box = tester.widget<material.Container>(
            find.byKey(DictHeadword.phoneticBoxKey));
        final decoration = box.decoration! as material.BoxDecoration;
        expect(decoration.color, palette.phoneticSurface);
        expect((decoration.border! as material.Border).top.color,
            palette.phoneticBorder);
        final ipa = tester.widget<material.Text>(find.text('ˈhæpi'));
        expect(ipa.style!.color, palette.phoneticText);
      }
    });
  });

  group('DictBreadcrumb — thứ tự khối của ảnh Eudic', () {
    test('bộ » chữ cái đầu » từ, đúng thứ tự', () {
      expect(
        DictBreadcrumb.label(
          dictionaryName: 'English-Vietnamese',
          headword: 'happy',
        ),
        'English-Vietnamese » H » happy',
      );
    });

    testWidgets('vẽ đúng chuỗi + nền dải + màu chữ', (tester) async {
      await tester.pumpWidget(material.MaterialApp(
        home: material.Scaffold(
          body: DictBreadcrumb(
            dictionaryName: 'Lạc Việt',
            headword: 'happy',
            palette: DictEntryPalette.dark,
          ),
        ),
      ));
      expect(find.text('Lạc Việt » H » happy'), findsOneWidget);
      final container = tester.widget<material.Container>(
        find
            .descendant(
              of: find.byType(DictBreadcrumb),
              matching: find.byType(material.Container),
            )
            .first,
      );
      expect(container.color, DictEntryPalette.dark.crumbSurface);
      final text = tester.widget<material.Text>(find.text('Lạc Việt » H » happy'));
      expect(text.style!.color, DictEntryPalette.dark.metaText);
    });
  });

  group('khung bản gốc (WebView) — nền/chữ/link lấy từ token', () {
    test('CSS sinh ra dùng đúng HEX của token, cả hai theme', () {
      final dark = DictOriginalHtml.build(
        definition: '<p>happy</p>',
        stylesheet: '',
      );
      expect(dark, contains('background:${DictOriginalHtml.cssHex(AppColors.surfaceModal)}'));
      expect(dark, contains('color:${DictOriginalHtml.cssHex(AppColors.textPrimary)}'));
      expect(dark, contains('a{color:${DictOriginalHtml.cssHex(TabPalette.read.color)}}'));
      // Không còn hex tự đặt của bản cũ.
      expect(dark.toLowerCase(), isNot(contains('#10151c')));
      expect(dark.toLowerCase(), isNot(contains('#90caf9')));

      final light = DictOriginalHtml.build(
        definition: '<p>happy</p>',
        stylesheet: '',
        darkSurface: false,
      );
      expect(light, contains('background:#FFFFFF'));
      // Link trên nền sáng phải được hạ sáng để đọc được (lam gốc 2.94:1).
      expect(light, isNot(contains('a{color:#419DE2}')));
    });

    test('màu link nền sáng đạt AA trên #FFFFFF', () {
      final fixed = readableOnLightSurface(TabPalette.read.color);
      expect(contrastRatio(fixed, const material.Color(0xFFFFFFFF)),
          greaterThanOrEqualTo(4.5));
    });

    test('readableOnDarkSurface đo trên nền MODAL (không phải #10151C cũ)',
        () {
      // #888888 đạt 5.17:1 trên nền cũ #10151C nhưng chỉ 4.25:1 trên tầng
      // modal #12283C. Nếu hàm vẫn đo trên nền cũ, nó trả về NGUYÊN màu và
      // chữ sẽ dưới AA trên nền thật ⇒ test này bắt đúng chỗ lệch đó.
      const grey = material.Color(0xFF888888);
      final fixed = readableOnDarkSurface(grey);
      expect(fixed, isNot(grey));
      expect(contrastRatio(fixed, AppColors.surfaceModal),
          greaterThanOrEqualTo(4.5));
    });
  });
}

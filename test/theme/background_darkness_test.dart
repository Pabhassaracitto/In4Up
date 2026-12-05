// GLASS-TAB-003 — ba mức đậm NỀN, giữ nguyên năm màu tab.
//
// Câu hỏi test này trả lời: *cho người dùng đổi độ tối của nền có làm vỡ
// tương phản không?* Trả lời bằng số, không bằng mắt.
//
// Ràng buộc: mọi mức nền phải giữ
//   · 5 màu tab  ≥ 4.5:1  (tab là chữ + icon)
//   · màu phụ     ≥ 4.5:1  (trừ danger chỉ 4.32 — đã pin ở test khác)
//   · chữ chính (ivory) ≥ 4.5:1
//
// Nếu ai thêm một mức "sáng hơn nữa" mà không đo, test này đỏ.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/tab_palette.dart';

double _lin(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _lum(Color c) {
  final r = _lin(c.r), g = _lin(c.g), b = _lin(c.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  final hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// OKLCH của một màu — dùng để so hue/chroma theo cảm nhận, không theo RGB.
///
/// Ở nền gần đen, HSV không dùng được: nó tính hue từ (max-min) nên khi
/// max-min chỉ còn 10–15 đơn vị 8-bit thì hue nhảy hàng độ dù màu không đổi
/// sắc. OKLCH có gốc cảm nhận nên ổn định đúng chỗ này.
({double h, double c}) _oklch(Color color) {
  double lin(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  final r = lin(color.r), g = lin(color.g), b = lin(color.b);
  final l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
  final m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
  final s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;
  double cbrt(double x) => math.pow(x.abs(), 1 / 3).toDouble() * (x < 0 ? -1 : 1);
  final l_ = cbrt(l), m_ = cbrt(m), s_ = cbrt(s);
  final a = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_;
  final bb = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_;
  return (
    h: (math.atan2(bb, a) * 180 / math.pi) % 360,
    c: math.sqrt(a * a + bb * bb),
  );
}

void main() {
  group('BA MỨC NỀN — thứ tự và dẫn xuất', () {
    test('đúng ba mức, đậm → vừa → nhẹ', () {
      expect(BackgroundDarkness.values.length, 3);
      expect(BackgroundDarkness.values[0].label, 'Đậm');
      expect(BackgroundDarkness.values[1].label, 'Vừa');
      expect(BackgroundDarkness.values[2].label, 'Nhẹ');
    });

    test('mức "Vừa" PHẢI trùng khít bộ token tĩnh hiện tại', () {
      // Đây là ràng buộc then chốt: mặc định không được đổi gì so với trước
      // GLASS-TAB-003, nếu không mọi test cũ đo trên `#12283C` sẽ lệch.
      const standard = BackgroundDarkness.standard;
      expect(standard.base, AppColors.bgBase);
      expect(standard.elevated, AppColors.surfaceElevated);
      expect(standard.modal, AppColors.surfaceModal);
      expect(standard.glassDeep, AppColors.glassDeep);
      expect(standard.glassSheet, AppColors.glassSheet);
      expect(standard.glassCard, AppColors.glassCard);
    });

    test('mức đậm dần thì độ sáng giảm dần (đơn điệu)', () {
      final ls = [
        for (final t in BackgroundDarkness.values) _lum(t.base),
      ];
      expect(ls[0], lessThan(ls[1]), reason: 'Đậm phải tối hơn Vừa');
      expect(ls[1], lessThan(ls[2]), reason: 'Vừa phải tối hơn Nhẹ');
    });

    test('ba tầng trong CÙNG một mức nền vẫn tăng dần độ sáng', () {
      for (final t in BackgroundDarkness.values) {
        expect(_lum(t.base), lessThan(_lum(t.elevated)),
            reason: '${t.label}: surfaceElevated phải sáng hơn bgBase');
        expect(_lum(t.elevated), lessThan(_lum(t.modal)),
            reason: '${t.label}: surfaceModal phải sáng hơn surfaceElevated');
      }
    });

    test('darker/lighter đúng hai đầu', () {
      expect(BackgroundDarkness.deep.darker, isNull);
      expect(BackgroundDarkness.soft.lighter, isNull);
      expect(BackgroundDarkness.standard.darker, BackgroundDarkness.deep);
      expect(BackgroundDarkness.standard.lighter, BackgroundDarkness.soft);
    });
  });

  group('TƯƠNG PHẢN — mọi mức nền giữ được bảng màu', () {
    // RÀNG BUỘC THẬT — thanh tab của shell nằm trên TẦNG 1 (`elevated`:
    // `AppleGlassSurface(solidColor: AppSurfaceTone.elevated)` trong
    // `main_shell.dart`), và đôi khi đặt trực tiếp trên canvas. KHÔNG nằm
    // trên modal (tầng 2 chỉ chứa chữ thường của sheet/dialog).
    //
    // Bản đầu của test này đo trên `modal` và vì thế bắt trần sáng xuống còn
    // ≥ +0.035 — chặt hơn thực tế gấp 2.5 lần, làm ba mức nền quá giống nhau
    // (người dùng phản hồi "chỉ thay đổi một xíu"). Đo đúng tầng là điều kiện
    // để mức "Nhẹ" đủ khác mà vẫn đạt AA.
    test('5 màu tab ≥ 4.5:1 trên CARD (tầng 1) của cả ba mức', () {
      for (final tone in BackgroundDarkness.values) {
        for (final tab in TabPalette.all) {
          final r = _contrast(tab.color, tone.elevated);
          expect(r, greaterThanOrEqualTo(4.5),
              reason: 'Nền «${tone.label}»: tab ${tab.name} chỉ '
                  '${r.toStringAsFixed(2)}:1 trên thanh tab — người dùng đổi '
                  'mức nền sẽ không đọc được tab này');
        }
      }
    });

    test('5 màu tab ≥ 4.5:1 trên canvas (tầng 0)', () {
      // Chữ/icon tab có chỗ đặt trực tiếp trên canvas, không chỉ trên card.
      for (final tone in BackgroundDarkness.values) {
        for (final tab in TabPalette.all) {
          final r = _contrast(tab.color, tone.base);
          expect(r, greaterThanOrEqualTo(4.5),
              reason: 'Nền «${tone.label}» (canvas): tab ${tab.name} chỉ '
                  '${r.toStringAsFixed(2)}:1');
        }
      }
    });

    // Ba mức phải THỰC SỰ khác nhau. Test này khoá đúng điều người dùng phản
    // hồi: bản ±0.030 chỉ cho canvas tương phản 1.05× giữa Đậm và Vừa — nhìn
    // không ra, dù về mặt kỹ thuật là "có đổi".
    test('hai mức kề nhau tách biệt ≥1.08× trên canvas (mắt thấy được)', () {
      final order = BackgroundDarkness.values;
      for (var i = 1; i < order.length; i++) {
        final lo = order[i - 1], hi = order[i];
        final canvas = _contrast(lo.base, hi.base);
        final card = _contrast(lo.elevated, hi.elevated);
        expect(canvas, greaterThanOrEqualTo(1.08),
            reason: '«${lo.label}» và «${hi.label}» chỉ khác ${canvas.toStringAsFixed(2)}× '
                'trên canvas — dưới 1.08× thì mắt không nhận ra, và người dùng '
                'sẽ nói "chọn rồi mà chẳng thấy gì đổi"');
        expect(card, greaterThanOrEqualTo(1.08),
            reason: '«${lo.label}» và «${hi.label}» chỉ khác ${card.toStringAsFixed(2)}× '
                'trên card');
      }
    });

    test('màu phụ đạt AA trên cả ba mức', () {
      // `danger` ngoại lệ đã pin ở `design_tokens_test.dart` (4.32 trên mức
      // Vừa) — vẫn đo ở đây để nếu ai đổi nó thì lộ ngay.
      for (final tone in BackgroundDarkness.values) {
        for (final e in const [
          (name: 'success', color: AppColors.success),
          (name: 'warning', color: AppColors.warning),
          (name: 'categoryGrammar', color: AppColors.categoryGrammar),
          (name: 'categoryPhoneme', color: AppColors.categoryPhoneme),
          (name: 'categoryVideo', color: AppColors.categoryVideo),
        ]) {
          // Mức «Nhẹ» là nơi màu phụ chết đầu tiên: chúng vốn đã nhạt, và
          // modal sáng nhất trong ba tầng. Ở `#293F55` cả năm màu đều rơi
          // xuống ~3.9:1 — đỏ ở CI, đúng. Đã hạ riêng tầng modal xuống
          // `#1E354A` (dựng lại bằng OKLCH, không nhân hệ số RGB — nhân hệ số
          // làm chroma rơi 0.0474→0.0415, vượt ngưỡng 0.005 ở test hue bên
          // dưới). Canvas giữ nguyên để ba mức vẫn tách biệt.
          final r = _contrast(e.color, tone.modal);
          expect(r, greaterThanOrEqualTo(4.5),
              reason: 'Nền «${tone.label}»: ${e.name} chỉ '
                  '${r.toStringAsFixed(2)}:1');
        }
        final dg = _contrast(AppColors.danger, tone.modal);
        expect(dg, greaterThanOrEqualTo(3.0),
            reason: 'Nền «${tone.label}»: danger chỉ ${dg.toStringAsFixed(2)}:1 '
                '— dưới 3.0 thì không làm được cả icon');
      }
    });

    test('chữ chính (ivory) ≥ 7:1 trên mọi mức — chữ phải đọc thoải mái', () {
      for (final tone in BackgroundDarkness.values) {
        final r = _contrast(AppColors.ivory, tone.base);
        expect(r, greaterThanOrEqualTo(7.0),
            reason: 'Nền «${tone.label}»: chữ ivory chỉ '
                '${r.toStringAsFixed(2)}:1 (cần ≥7 cho thân bài)');
      }
    });
  });

  group('KHÔNG đổi hue — ba mức chỉ khác độ sáng', () {
    test('cả ba mức nằm trong cùng một họ hue (chênh ≤ 3°)', () {
      // ĐO BẰNG OKLCH, KHÔNG phải HSV. Ở vùng gần đen, HSV đọc hue từ chênh
      // lệch vài đơn vị 8-bit nên nó nhảy loạn: đo được mức Đậm base 214.3°
      // so với mức Nhẹ 208.8° — "lệch 5.5°" trong khi mắt không thấy gì và
      // OKLCH của chính hai màu đó chỉ lệch 2.2°. HSV còn đổi "hue" khi chỉ
      // đổi độ sáng, đó chính là thứ test này muốn phủ định.
      final lch = <String, ({double h, double c})>{};
      for (final t in BackgroundDarkness.values) {
        for (final (name, color) in [
          ('base', t.base),
          ('elevated', t.elevated),
          ('modal', t.modal),
        ]) {
          lch['${t.label}/$name'] = _oklch(color);
        }
      }

      double gap(double a, double b) {
        final d = (a - b).abs() % 360;
        return d > 180 ? 360 - d : d;
      }

      for (final layer in ['base', 'elevated', 'modal']) {
        final hDeep = lch['Đậm/$layer']!.h;
        final hSoft = lch['Nhẹ/$layer']!.h;
        expect(gap(hDeep, hSoft), lessThanOrEqualTo(3.0),
            reason: 'tầng $layer: mức Đậm lệch ${gap(hDeep, hSoft).toStringAsFixed(1)}° '
                'so với mức Nhẹ — đổi độ đậm không được đổi sắc nền (nền phải '
                'là "Đại dương sâu" ở mọi mức), nếu không nó thành theme khác '
                'chứ không phải độ đậm');
        // Chroma phải gần như không đổi: chỉ dời L, giữ C và H.
        final cDeep = lch['Đậm/$layer']!.c;
        final cSoft = lch['Nhẹ/$layer']!.c;
        expect((cDeep - cSoft).abs(), lessThan(0.005),
            reason: 'tầng $layer: chroma đổi ${cDeep.toStringAsFixed(3)} → '
                '${cSoft.toStringAsFixed(3)} — chỉ được dời độ sáng, không '
                'được làm nền "bão hoà hơn" hay "xám hơn"');
      }
    });

    test('không mức nào sáng đến mức chữ trắng mất tác dụng', () {
      // Sàn tối của app: nếu nền quá sáng, cả hệ "chữ ivory trên nền tối"
      // (dùng ở hàng trăm chỗ) sụp. Ngưỡng L ≤ .03 cho canvas.
      for (final t in BackgroundDarkness.values) {
        expect(_lum(t.base), lessThan(0.03),
            reason: 'Mức ${t.label} có độ sáng nền ${_lum(t.base).toStringAsFixed(4)} '
                '— quá sáng so với thiết kế "nền tối, chữ ngà"');
      }
    });
  });

  group('RUNTIME — AppSurfaceTone phản ứng đúng', () {
    tearDown(AppSurfaceTone.reset);

    test('mặc định là Vừa (không đổi gì so với trước)', () {
      AppSurfaceTone.reset();
      expect(AppSurfaceTone.current, BackgroundDarkness.standard);
      expect(AppSurfaceTone.base, AppColors.bgBase);
      expect(AppSurfaceTone.modal, AppColors.surfaceModal);
    });

    test('đổi mức thì cả sáu getter đổi theo', () {
      AppSurfaceTone.set(BackgroundDarkness.deep);
      expect(AppSurfaceTone.base, BackgroundDarkness.deep.base);
      expect(AppSurfaceTone.elevated, BackgroundDarkness.deep.elevated);
      expect(AppSurfaceTone.modal, BackgroundDarkness.deep.modal);
      expect(AppSurfaceTone.glassDeep, BackgroundDarkness.deep.glassDeep);
      expect(AppSurfaceTone.glassSheet, BackgroundDarkness.deep.glassSheet);
      expect(AppSurfaceTone.glassCard, BackgroundDarkness.deep.glassCard);
    });

    test('notifier chỉ báo khi giá trị THẬT SỰ đổi', () {
      AppSurfaceTone.reset();
      var notifications = 0;
      void listener() => notifications++;
      AppSurfaceTone.level.addListener(listener);
      addTearDown(() => AppSurfaceTone.level.removeListener(listener));

      AppSurfaceTone.set(BackgroundDarkness.standard); // trùng → không báo
      expect(notifications, 0);
      AppSurfaceTone.set(BackgroundDarkness.soft);
      expect(notifications, 1);
      AppSurfaceTone.set(BackgroundDarkness.soft); // trùng → không báo
      expect(notifications, 1);
    });
  });

  group('làm mới giao diện', () {
    testWidgets('widget tự nghe thì vẽ lại khi mức đổi', (tester) async {
      AppSurfaceTone.reset();
      var builds = 0;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ValueListenableBuilder<BackgroundDarkness>(
            valueListenable: AppSurfaceTone.level,
            builder: (context, tone, _) {
              builds++;
              return ColoredBox(color: AppSurfaceTone.base);
            },
          ),
        ),
      );
      expect(builds, 1);

      AppSurfaceTone.set(BackgroundDarkness.deep);
      await tester.pump();
      // Đọc trực tiếp getter KHÔNG tự gây dựng lại (không phải InheritedWidget)
      // — cái làm nó vẽ lại là listener ở trên. Không có bước này thì người
      // chọn "Đậm" vẫn thấy nền cũ cho tới khi đổi tab.
      expect(builds, 2);
      final box = tester.widget<ColoredBox>(find.byType(ColoredBox));
      expect(box.color, BackgroundDarkness.deep.base);
    });

    testWidgets('const widget con KHÔNG vẽ lại — đây là cái bẫy', (tester) async {
      AppSurfaceTone.reset();
      var parentBuilds = 0;

      // Mô phỏng `home: const MainShell()` nằm dưới `MaterialApp`: dù mức đổi,
      // Flutter thấy cùng instance nên không dựng lại cây con.
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ValueListenableBuilder<BackgroundDarkness>(
            valueListenable: AppSurfaceTone.level,
            builder: (context, tone, child) {
              parentBuilds++;
              return child!;
            },
            child: const SizedBox.shrink(),
          ),
        ),
      );
      final before = parentBuilds;

      AppSurfaceTone.set(BackgroundDarkness.soft);
      await tester.pump();
      // Builder CÓ chạy lại (parent tăng) nhưng `child` là cùng instance, nên
      // không có gì bên trong nó được vẽ lại. Đó là lý do shell phải bọc
      // `_ShellToneReload` thay vì dựa vào `home:` dựng lại.
      expect(parentBuilds, before + 1);
    });
  });
}

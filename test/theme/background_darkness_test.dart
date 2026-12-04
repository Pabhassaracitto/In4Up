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
    test('5 màu tab ≥ 4.5:1 trên surfaceModal của CẢ BA mức', () {
      for (final tone in BackgroundDarkness.values) {
        for (final tab in TabPalette.all) {
          if (tab.chroma == 0) {
            // `home` là xám (chroma 0) — vẫn phải đạt như mọi tab khác.
          }
          final r = _contrast(tab.color, tone.modal);
          expect(r, greaterThanOrEqualTo(4.5),
              reason: 'Nền «${tone.label}»: tab ${tab.name} chỉ '
                  '${r.toStringAsFixed(2)}:1 — người dùng đổi mức nền sẽ '
                  'không đọc được tab này');
        }
      }
    });

    test('5 màu tab ≥ 4.5:1 cả trên canvas (nền level 0)', () {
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
      double hueOf(Color c) {
        final mx = math.max(c.r, math.max(c.g, c.b));
        final mn = math.min(c.r, math.min(c.g, c.b));
        if (mx == mn) return 0;
        double h;
        if (mx == c.r) {
          h = ((c.g - c.b) / (mx - mn)) % 6;
        } else if (mx == c.g) {
          h = (c.b - c.r) / (mx - mn) + 2;
        } else {
          h = (c.r - c.g) / (mx - mn) + 4;
        }
        return (h * 60) % 360;
      }

      final hues = [for (final t in BackgroundDarkness.values) hueOf(t.base)];
      for (var i = 1; i < hues.length; i++) {
        final d = (hues[i] - hues[0]).abs() % 360;
        final gap = d > 180 ? 360 - d : d;
        expect(gap, lessThanOrEqualTo(3.0),
            reason: 'Mức ${BackgroundDarkness.values[i].label} lệch hue '
                '${gap.toStringAsFixed(1)}° so với mức Đậm — đổi độ đậm '
                'không được đổi sắc nền (nền phải là "Đại dương sâu" ở mọi '
                'mức), nếu không nó thành theme khác chứ không phải độ đậm');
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

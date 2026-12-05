// GLASS-TAB-003 #32 — accent workspace phải TRỎ VỀ bảng màu Sara.
//
// Trước đây nhóm `accent*` là bảng Material gốc (#6C63FF indigo, #B388FF
// purple, #2196F3 blue, #26C6DA cyan, #FFB300 amber, #4CAF50 green) — đúng
// nhóm "xanh còn sót sau đợt đổi màu Sara". Ba lỗi đo được:
//
//   1. `accentPrimary #6C63FF` chỉ 3.49:1 trên `surfaceModal` và 3.08:1 trên
//      card của mức nền "Nhẹ" — dưới AA cho chữ.
//   2. `accentUnderstand #FFB300` có hue 77.9°, chỉ cách tab Hiểu `#C38D17`
//      (80.1°) 2.1° với chroma tương đương: trong tab Hiểu, accent KHÔNG
//      phân biệt được với màu tab. Trỗi kiểu này không xấu — nó MẤT TÍN HIỆU.
//   3. Hue 279.8° / 298.7° / 208.3° không có trong ngôn ngữ màu của Sara.
//
// Test này khoá cả ba: accent đúng là màu tab cùng tên, và đủ tương phản.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/tab_palette.dart';

double _lin(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _lum(Color c) =>
    0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b);

double _contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  final hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

double _hue(Color c) {
  final r = _lin(c.r), g = _lin(c.g), b = _lin(c.b);
  final l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
  final m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
  final s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;
  double cbrt(double x) =>
      math.pow(x.abs(), 1 / 3).toDouble() * (x < 0 ? -1 : 1);
  final l_ = cbrt(l), m_ = cbrt(m), s_ = cbrt(s);
  final a = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_;
  final bb = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_;
  return (math.atan2(bb, a) * 180 / math.pi) % 360;
}

void main() {
  group('accent workspace ⇒ bảng Sara', () {
    test('accentRead/accentPrimary đúng là màu tab Đọc', () {
      expect(AppColors.accentRead, TabPalette.read.color);
      expect(AppColors.accentPrimary, TabPalette.read.color,
          reason: 'accentPrimary là màu hành động chung (AI Chat, nút chính); '
              'trước đây là indigo #6C63FF — 3.49:1 trên modal, trượt AA');
    });

    test('accentUnderstand/Remember/Speak đúng là màu tab cùng tên', () {
      expect(AppColors.accentUnderstand, TabPalette.understand.color,
          reason: 'trước đây #FFB300 chỉ cách tab Hiểu 2.1° hue — trỗi, '
              'không phân biệt được trong chính tab Hiểu');
      expect(AppColors.accentRemember, TabPalette.remember.color);
      // Trước đây hai màu tím khác nhau (#6C63FF và #B388FF) cho cùng một
      // khái niệm "Nghe/Nói".
      expect(AppColors.accentListen, TabPalette.listen.color);
      expect(AppColors.accentSpeak, TabPalette.listen.color);
    });

    test('không accent nào trượt AA trên bất kỳ mức nền nào', () {
      // Dùng tầng CARD (1) vì đó là nơi accent thực sự đặt (nút, chip, icon
      // trên thanh và card). Đo trên modal chỉ để chắc chắn dư địa.
      const accents = {
        'accentPrimary': AppColors.accentPrimary,
        'accentListen': AppColors.accentListen,
        'accentSpeak': AppColors.accentSpeak,
        'accentRead': AppColors.accentRead,
        'accentWrite': AppColors.accentWrite,
        'accentUnderstand': AppColors.accentUnderstand,
        'accentRemember': AppColors.accentRemember,
      };
      for (final tone in BackgroundDarkness.values) {
        for (final e in accents.entries) {
          final r = _contrast(e.value, tone.elevated);
          expect(r, greaterThanOrEqualTo(4.5),
              reason: 'Nền «${tone.label}»: ${e.key} chỉ '
                  '${r.toStringAsFixed(2)}:1 trên card — accent dùng làm chữ '
                  'và icon, cần ≥4.5');
        }
      }
    });

    test('mỗi accent nằm trong họ hue của bảng Sara (không xanh lạc quẻ)', () {
      // Các hue hợp lệ: xám (home), tím Nghe ~300°, lam Đọc ~245°, vàng Hiểu
      // ~80°, lục Nhớ ~150°, lam ngọc success ~219°. Bất kỳ accent nào lệch
      // quá 12° so với MỌI mốc trên là màu ngoài hệ.
      const anchors = [300.1, 244.6, 80.1, 149.9, 218.9];
      double gap(double a, double b) {
        final d = (a - b).abs() % 360;
        return d > 180 ? 360 - d : d;
      }

      const accents = {
        'accentPrimary': AppColors.accentPrimary,
        'accentListen': AppColors.accentListen,
        'accentSpeak': AppColors.accentSpeak,
        'accentRead': AppColors.accentRead,
        'accentWrite': AppColors.accentWrite,
        'accentUnderstand': AppColors.accentUnderstand,
        'accentRemember': AppColors.accentRemember,
      };
      for (final e in accents.entries) {
        final h = _hue(e.value);
        final nearest = anchors.map((a) => gap(h, a)).reduce(math.min);
        expect(nearest, lessThanOrEqualTo(12.0),
            reason: '${e.key} có hue ${h.toStringAsFixed(1)}° — cách mốc Sara '
                'gần nhất ${nearest.toStringAsFixed(1)}°, ngoài hệ màu');
      }
    });

    test('accentUnderstand KHÔNG còn trỗi vào tab Hiểu', () {
      // Đây là lỗi gốc: #FFB300 (77.9°) vs tab Hiểu #C38D17 (80.1°) = 2.1°.
      // Ngưỡng 2.1° là trỗi; từ 3° trở lên thì mắt bắt đầu phân biệt được khi
      // hai màu KHÔNG cạnh nhau, nhưng accent trong tab phải TRÙNG màu tab,
      // nên kiểm bằng đẳng thức ở test trên là đủ mạnh hơn.
      final h = _hue(AppColors.accentUnderstand);
      final ht = _hue(TabPalette.understand.color);
      final d = (h - ht).abs() % 360;
      final gap = d > 180 ? 360 - d : d;
      expect(gap, lessThan(1.0),
          reason: 'accentUnderstand phải TRÙNG màu tab Hiểu, không chỉ "gần"');
    });
  });
}

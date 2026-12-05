// DESIGN-TOKENS-001 — bộ token thiết kế cho Flutter.
//
// Bối cảnh: chủ dự án báo "màu, font chữ đang có vấn đề". Đo được:
//   • `Colors.grey[800]` trên nền `#06121E` = 1.88:1 (gần vô hình).
//   • `Colors.grey[900]` = 1.17:1.
//   • `TextTheme` chỉ khai 9/15 slot ⇒ 6 slot rơi về mặc định Material.
//   • Không có breakpoint tablet.
// Test này pin những con số đó, để không quay lại trạng thái cũ.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/design_tokens.dart';

String _read(String p) => File(p).readAsStringSync();

void main() {
  group('DESIGN-TOKENS-001 — bảng màu', () {
    test('mọi mức chữ đạt AA 4.5:1 trên MỌI bậc nền', () {
      // Nếu ai đó đổi nền sáng lên hoặc chữ tối đi, test này đỏ trước khi
      // người dùng phải nheo mắt.
      for (final tone in DesignTokens.tones) {
        for (final surface in DesignTokens.surfaces) {
          final r = tone.contrastWith(surface.color);
          expect(r, greaterThanOrEqualTo(4.5),
              reason: '${tone.name} trên ${surface.name} chỉ $r:1');
        }
      }
    });

    test('màu chữ trên nền được TÍNH, không đoán', () {
      // Nền sáng (jade, gold) phải ra chữ tối. Trước đây `onPrimary` hard-code
      // `Colors.white` ⇒ chữ trắng trên vàng chỉ 1.57:1.
      expect(DesignTokens.accent.onColor, Colors.black);
      expect(const TokenColor(AppColors.gold).onColor, Colors.black);
      expect(DesignTokens.canvas.onColor, Colors.white);

      expect(DesignTokens.accent.contrastWith(DesignTokens.accent.onColor),
          greaterThanOrEqualTo(4.5));
    });

    test('jade là ĐIỂM NHẤN DUY NHẤT — không thêm màu thứ 8', () {
      // frontend-design: "spend your boldness in one place". Màn nhiều nút
      // (AB loop, đọc + tra từ điển) chỉ được có một màu nói "bấm tôi".
      expect(DesignTokens.tones.length, 3);
      expect(DesignTokens.surfaces.length, 3);
      expect(DesignTokens.accent.color, AppColors.jade);
    });

    test('accent yếu không bị làm CHỮ khi chưa đủ AA', () {
      // Lịch sử: test này từng KHẲNG ĐỊNH accentListen chỉ 3.49:1 và danger
      // 4.32:1 trên bậc nền cao nhất — tức là biến một lỗi thành hợp đồng.
      // Hệ quả: không ai nâng được accentListen lên AA mà không làm đỏ CI.
      //
      // GLASS-TAB-003 đã đưa accentListen về bảng tab (#A886E1): 5.14:1 trên
      // surfaceOverlay — ĐẠT AA cho chữ. Giờ ràng buộc đúng là: accent nào
      // CHƯA đủ 4.5 thì không được dùng làm chữ, KHÔNG phải "phải ở dưới 4.5".
      expect(
          const TokenColor(AppColors.accentListen)
              .contrastWith(DesignTokens.surfaceOverlay.color),
          greaterThanOrEqualTo(4.5),
          reason: 'accentListen phải đạt AA — đợt GLASS-TAB-003 đã nâng nó');

      // danger: CÒN dưới AA (4.32:1) và điều đó đã pin ở
      // tab_harmony_no_shout_test.dart, nơi ghi rõ điều kiện gỡ pin: khi nào
      // danger đạt 4.5 thì gỡ cả hai. Ở đây chỉ khẳng định nó không rơi
      // xuống dưới 3:1 (mất khả năng làm icon).
      expect(
          const TokenColor(AppColors.danger)
              .contrastWith(DesignTokens.surfaceOverlay.color),
          greaterThanOrEqualTo(3.0));
    });
  });

  group('DESIGN-TOKENS-001 — chữ', () {
    test('TextTheme đủ 15 slot, không slot nào rơi về Material', () {
      final theme = DesignTokens.textTheme();
      final slots = <String, TextStyle?>{
        'displayLarge': theme.displayLarge,
        'displayMedium': theme.displayMedium,
        'displaySmall': theme.displaySmall,
        'headlineLarge': theme.headlineLarge,
        'headlineMedium': theme.headlineMedium,
        'headlineSmall': theme.headlineSmall,
        'titleLarge': theme.titleLarge,
        'titleMedium': theme.titleMedium,
        'titleSmall': theme.titleSmall,
        'bodyLarge': theme.bodyLarge,
        'bodyMedium': theme.bodyMedium,
        'bodySmall': theme.bodySmall,
        'labelLarge': theme.labelLarge,
        'labelMedium': theme.labelMedium,
        'labelSmall': theme.labelSmall,
      };
      for (final e in slots.entries) {
        expect(e.value, isNotNull, reason: '${e.key} bị bỏ trống');
        expect(e.value!.fontSize, isNotNull, reason: '${e.key} thiếu fontSize');
        expect(e.value!.color, isNotNull, reason: '${e.key} thiếu màu');
      }
    });

    test('không cỡ chữ nào dưới 11sp', () {
      for (final e in DesignTokens.typeScale.entries) {
        expect(e.value, greaterThanOrEqualTo(11.0), reason: '${e.key} = ${e.value}');
      }
    });

    test('giãn dòng theo VAI: đọc lâu thoáng, tiêu đề chặt', () {
      expect(DesignTokens.lineHeight['body'], greaterThanOrEqualTo(1.5));
      expect(DesignTokens.lineHeight['body'], lessThanOrEqualTo(1.75));
      expect(DesignTokens.lineHeight['display']!, lessThan(1.3));
    });

    test('bề rộng khối chữ đọc nằm trong 65–75ch', () {
      // 680pt ở 15sp ≈ 68 ký tự — đúng khoảng đọc dễ nhất.
      expect(DesignTokens.readingMeasure, inInclusiveRange(560, 760));
    });

    test('theme thật dùng DesignTokens.textTheme, không dùng bản 9 slot', () {
      final theme = _read('lib/core/theme/app_theme.dart');
      expect(theme.contains('textTheme: DesignTokens.textTheme()'), isTrue);
      expect(theme.contains('AppTypography.darkTextTheme()'), isFalse,
          reason: 'bản 9 slot làm 6 slot rơi về Roboto mặc định');
    });
  });

  group('DESIGN-TOKENS-001 — bố cục tablet', () {
    test('ba lớp thiết bị theo Apple HIG', () {
      expect(DesignTokens.deviceClassOf(390), DeviceClass.compact);
      expect(DesignTokens.deviceClassOf(599), DeviceClass.compact);
      expect(DesignTokens.deviceClassOf(600), DeviceClass.regular);
      expect(DesignTokens.deviceClassOf(834), DeviceClass.regular);
      expect(DesignTokens.deviceClassOf(1024), DeviceClass.large);
      expect(DesignTokens.deviceClassOf(1366), DeviceClass.large);
    });

    test('lề ngang TĂNG theo lớp thiết bị, không dùng một số cho mọi cỡ', () {
      final c = DesignTokens.gutter(DeviceClass.compact);
      final r = DesignTokens.gutter(DeviceClass.regular);
      final l = DesignTokens.gutter(DeviceClass.large);
      expect(c, lessThan(r));
      expect(r, lessThan(l));
      expect(c, greaterThanOrEqualTo(16.0));
    });

    test('lưới thẻ 1 · 2 · 3 cột — tăng theo chỗ có thật', () {
      expect(DesignTokens.gridColumns(DeviceClass.compact), 1);
      expect(DesignTokens.gridColumns(DeviceClass.regular), 2);
      expect(DesignTokens.gridColumns(DeviceClass.large), 3);
    });

    test('tablet lớn chuyển tab sang rail dọc; máy nhỏ giữ bottom bar', () {
      expect(DesignTokens.usesNavigationRail(DeviceClass.compact), isFalse);
      expect(DesignTokens.usesNavigationRail(DeviceClass.regular), isFalse);
      expect(DesignTokens.usesNavigationRail(DeviceClass.large), isTrue);
    });

    test('khối nội dung có bề rộng tối đa trên tablet (không dòng dài vô tận)', () {
      expect(DesignTokens.contentWidth(DeviceClass.compact), double.infinity);
      expect(DesignTokens.contentWidth(DeviceClass.regular).isFinite, isTrue);
      expect(DesignTokens.contentWidth(DeviceClass.large).isFinite, isTrue);
    });
  });

  group('DESIGN-TOKENS-001 — dọn màu không đọc được', () {
    test('đã dọn 108 chỗ grey tối ở 45 file', () {
      // Ratchet số lượng: không cho tăng trở lại.
      final result = Process.runSync('python3', ['tool/design_lint.py']);
      expect(result.exitCode, 0,
          reason: 'design_lint phải xanh: ${result.stdout}');
    });

    test('không còn Colors.grey[800] trong màn đọc từ vựng', () {
      // Ví dụ cụ thể đã sửa: icon + nhãn "Chưa lưu từ nào" trước đây dùng
      // grey[800]/grey[700] trên nền #06121E ⇒ 1.88:1 và 3.05:1.
      final src = _read('lib/screens/read_mode/read_mode_screen.dart');
      expect(RegExp(r'Colors\.grey\[\s*[6-9]00\s*\]').hasMatch(src), isFalse);
    });
  });
}

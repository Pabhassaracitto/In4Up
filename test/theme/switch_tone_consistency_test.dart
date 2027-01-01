import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// I4U-SWITCH-TONE-001 — cổng giữ MÀU NÚT GẠT nhất quán.
///
/// Bối cảnh (owner báo 2026-11-24): trong CÙNG một màn, nút gạt khi bật hiện
/// màu khác nhau — «Thứ tự nguồn phát» thì đúng, «Đọc nguyên văn» thì lạc.
///
/// Nguyên nhân đo được: `activeColor` (API cũ) và `activeThumbColor` (API
/// mới) đều chỉ đổi **núm**, KHÔNG đổi thanh. Thanh vẫn lấy `AppColors.jade`
/// từ `SwitchThemeData` trong `app_theme.dart:286`. Tương phản núm/thanh:
///
/// | núm                        | trên thanh jade | kết quả          |
/// |----------------------------|-----------------|------------------|
/// | `glassDeep` (theme lo)     | **10.53:1**     | đạt, thấy rõ     |
/// | `AppColors.jade`           | **1.00:1**      | núm TÀNG HÌNH    |
/// | `TabPalette.read/listen`   | **1.64:1**      | mờ, lạc màu      |
/// | `AppColors.success`        | **1.55:1**      | mờ               |
/// | `Colors.white`             | **1.79:1**      | mờ               |
///
/// Luật: nút gạt KHÔNG được đổi màu núm một mình. Muốn khác thì đổi CẢ THANH
/// (`activeTrackColor`) rồi mới chọn núm tương phản — như `_EngineOrderSection`
/// trong `tts_settings_section.dart` (tính núm theo độ sáng thanh) hoặc
/// `shell_ui_settings_screen.dart`. Để trống thì theme lo, vừa nhất quán vừa
/// đạt tương phản.
void main() {
  /// Lấy thân ngoặc mở tại `start` (đã ăn dấu `(`).
  String than(String s, int start) {
    var depth = 1;
    var j = start;
    while (j < s.length && depth > 0) {
      if (s[j] == '(') {
        depth++;
      } else if (s[j] == ')') {
        depth--;
      }
      j++;
    }
    return s.substring(start, j);
  }

  // multiLine: true — Dart/JS KHÔNG nhận inline flag kiểu `(?m)` của Python.
  final boLoc = RegExp(r'^\s*//.*$', multiLine: true);
  // `(?:\.adaptive)?` — thiếu nhánh này thì lọt `Switch.adaptive(`.
  final widgetGat = RegExp(
      r'\b(SwitchListTile|CupertinoSwitch|Switch)(?:\.adaptive)?\s*(?:<[^>]*>)?\s*\(');
  // `\b` bắt buộc: không có nó thì `inactiveTrackColor` bị nhận nhầm là
  // `activeTrackColor` và nút gạt hỏng lọt lưới.
  final coThanh = RegExp(r'\bactiveTrackColor\s*:');
  // `\b` cũng loại `inactiveColor` / `inactiveThumbColor`.
  final doiNum = RegExp(r'\b(activeColor|activeThumbColor)\s*:');

  test('nút gạt không đổi màu núm một mình (núm chìm vào thanh jade)', () {
    final viPham = <String>[];

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final src = entity.readAsStringSync().replaceAll(boLoc, '');

      for (final m in widgetGat.allMatches(src)) {
        final body = than(src, m.end);
        if (coThanh.hasMatch(body)) continue; // chủ ý: đã đổi cả thanh
        final hit = doiNum.firstMatch(body);
        if (hit == null) continue;
        final dong = '\n'.allMatches(src.substring(0, m.start)).length + 1;
        viPham.add('${entity.path}:$dong (${hit.group(1)})');
      }
    }

    expect(
      viPham,
      isEmpty,
      reason: 'Nút gạt đổi màu NÚM mà không đổi THANH.\n'
          '`activeColor`/`activeThumbColor` chỉ đổi núm; thanh vẫn là jade từ '
          'SwitchThemeData ⇒ núm chìm (1.00–1.79:1 thay vì 10.53:1).\n'
          'Cách sửa: BỎ dòng đó để theme lo, hoặc đổi CẢ `activeTrackColor` '
          'rồi chọn núm tương phản.\n'
          'Vi phạm:\n  ${viPham.join('\n  ')}',
    );
  });

  test('theme vẫn giữ SwitchThemeData làm nguồn sự thật cho nút gạt', () {
    final theme = File('lib/core/theme/app_theme.dart').readAsStringSync();
    expect(theme, contains('switchTheme: SwitchThemeData('),
        reason: 'Xoá SwitchThemeData là bỏ luôn chuẩn màu nút gạt toàn app.');
    expect(theme, contains('AppColors.jade'),
        reason: 'Thanh khi bật phải là jade — cổng trên dựa vào mốc này.');
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// SWITCH-TONE-001 — cổng giữ MÀU NÚT GẠT nhất quán.
///
/// Bối cảnh (owner báo 2026-11-24): trong CÙNG một màn, nút gạt khi bật hiện
/// màu khác nhau — «Thứ tự nguồn phát» thì đúng, «Đọc nguyên văn» thì lạc.
///
/// Nguyên nhân đo được: `Switch.activeColor` KHÔNG đổi màu track, nó đổi màu
/// **thumb**. Track vẫn lấy `AppColors.jade` từ `SwitchThemeData` trong
/// `app_theme.dart`. Nên:
///
/// | thumb đặt bằng activeColor | trên track jade | kết quả          |
/// |----------------------------|-----------------|------------------|
/// | `glassDeep` (theme lo)     | **6.77:1**      | đạt, thấy rõ     |
/// | `AppColors.jade`           | **1.00:1**      | thumb tàng hình  |
/// | `TabPalette.read/listen`   | **1.64:1**      | mờ, lạc màu      |
/// | `Color(0xFF64B5F6)`        | **1.24:1**      | mờ, lạc bảng màu |
///
/// Luật: nút gạt KHÔNG được đặt `activeColor` một mình. Muốn đổi màu bật thì
/// đặt `activeTrackColor` (đổi track) VÀ `activeThumbColor` (giữ tương phản)
/// — như `_EngineOrderSection` trong `tts_settings_section.dart` đang làm
/// đúng, hoặc như `shell_ui_settings_screen.dart` tính thumb theo độ sáng.
///
/// Không có ngoại lệ nào được phép: để trống thì theme lo, vừa nhất quán vừa
/// đạt tương phản.
void main() {
  /// Lấy thân ngoặc mở tại `start` (đã ăn dấu `(`).
  String than(String s, int start, {int gioiHan = 4000}) {
    var depth = 1;
    var j = start;
    while (j < s.length && depth > 0) {
      if (s[j] == '(') {
        depth++;
      } else if (s[j] == ')') {
        depth--;
      }
      j++;
      if (j - start > gioiHan) break;
    }
    return s.substring(start, j);
  }

  final boLoc = RegExp(r'(?m)^\s*//.*$');
  final widgetGat =
      RegExp(r'\b(SwitchListTile|CupertinoSwitch|Switch)\s*(?:<[^>]*>)?\s*\(');
  // (?<!Track)(?<!Thumb) để không bắt activeTrackColor / activeThumbColor.
  final activeColorDonDoc = RegExp(r'(?<!Track)(?<!Thumb)\bactiveColor\s*:');

  test('nút gạt không đặt activeColor một mình (thumb chìm vào track jade)',
      () {
    final viPham = <String>[];

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final src = entity.readAsStringSync().replaceAll(boLoc, '');

      for (final m in widgetGat.allMatches(src)) {
        final body = than(src, m.end);
        if (body.contains('activeTrackColor:')) continue; // chủ ý, có track
        if (!activeColorDonDoc.hasMatch(body)) continue;
        final dong = '\n'.allMatches(src.substring(0, m.start)).length + 1;
        viPham.add('${entity.path}:$dong');
      }
    }

    expect(
      viPham,
      isEmpty,
      reason: 'Nút gạt đặt `activeColor` mà không đặt `activeTrackColor`.\n'
          '`activeColor` đổi THUMB, track vẫn là jade từ SwitchThemeData ⇒ '
          'thumb chìm (1.00–1.64:1 thay vì 6.77:1).\n'
          'Cách sửa: BỎ `activeColor` để theme lo, hoặc đặt CẢ CẶP '
          '`activeTrackColor` + `activeThumbColor`.\n'
          'Vi phạm:\n  ${viPham.join('\n  ')}',
    );
  });

  test('theme vẫn giữ SwitchThemeData làm nguồn sự thật cho nút gạt', () {
    final theme = File('lib/core/theme/app_theme.dart').readAsStringSync();
    expect(theme, contains('switchTheme: SwitchThemeData('),
        reason: 'Xoá SwitchThemeData là bỏ luôn chuẩn màu nút gạt toàn app.');
    expect(theme, contains('AppColors.jade'),
        reason: 'Track khi bật phải là jade — cổng trên dựa vào mốc này.');
  });
}

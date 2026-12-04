// PLAN-057 · ADR-0055 — Kiểm thử Kiến trúc 5 Cụm Nút Chức năng Tĩnh chuẩn
// Apple HIG cho Tab Đọc (`ReadBottomDock`) & Tab Nghe (`ListenModeScreen` +
// `MainShell`), cùng phủ đủ 8 ngôn ngữ ưu tiên (Quy tắc vàng #5).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/core/language/generated_priority_native_pack.dart';

String _read(String path) => File(path).readAsStringSync();

String _code(String path) => _read(path)
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

void main() {
  group('Pha 1 — Tab Đọc: Apple Books 5-Slot Studio Dock (không cuộn ngang)', () {
    final dock = _code('lib/screens/read_mode/widgets/read_bottom_dock.dart');

    test('hàng dock chính KHÔNG còn SingleChildScrollView cuộn ngang', () {
      expect(
        dock.contains('scrollDirection: Axis.horizontal'),
        isFalse,
        reason: 'Dock 5 nút cố định chuẩn Apple Books không được cuộn ngang ẩn nút',
      );
    });

    test('đủ 5 cụm nút chuẩn Apple Books với vùng chạm >= 44pt', () {
      for (final key in [
        "Key('read-bottom-dock')",
        "Key('read-bottom-dock-play')",
        "Key('read-bottom-dock-expand')",
        "Key('read-bottom-dock-translate')",
        "Key('read-bottom-dock-ipa')",
        "Key('read-bottom-dock-display')",
        "Key('read-bottom-dock-tools')",
      ]) {
        expect(dock.contains(key), isTrue, reason: 'Thiếu $key');
      }
      expect(dock.contains("textIcon: 'Aa'"), isTrue);
      expect(dock.contains("textIcon: 'IPA'"), isTrue);
      expect(dock.contains('AppSpacing.minTouchTarget'), isTrue);
    });

    test('cỡ chữ A−/A+ chuyển vào _AppleBooksFontStepper trong ngăn Aa', () {
      expect(dock.contains("Key('read-dock-font-stepper')"), isTrue);
      expect(dock.contains("Key('read-dock-font-decrease')"), isTrue);
      expect(dock.contains("Key('read-dock-font-increase')"), isTrue);
      expect(dock.contains('tp.setFontSize(tp.fontSize - 2)'), isTrue);
      expect(dock.contains('tp.setFontSize(tp.fontSize + 2)'), isTrue);
    });

    test('Đánh dấu & Từ đã lưu nằm gọn trong ngăn Công cụ đọc (•••)', () {
      expect(dock.contains("Key('read-dock-bookmarks')"), isTrue);
      expect(dock.contains("Key('read-dock-wordlist')"), isTrue);
      expect(dock.contains('SegmentsListSheet.show(context)'), isTrue);
      expect(dock.contains('onToggleWordlist'), isTrue);
    });

    test('vẫn giữ nguyên cấm 4 widget animation gây lỗi GPU', () {
      for (final banned in [
        'AnimatedSize(',
        'AnimatedSlide(',
        'AnimatedOpacity(',
        'ClipRect(',
      ]) {
        expect(dock.contains(banned), isFalse, reason: 'Cấm $banned trên dock');
      }
    });
  });

  group('Pha 2 — Tab Nghe: Apple Podcasts 5-Slot Studio & Gọn Header', () {
    final listen = _code('lib/screens/listen_mode/listen_mode_screen.dart');
    final shell = _code('lib/screens/main_shell.dart');

    test('hàng điều khiển học nghe là 5 nút tĩnh, không cuộn ngang 8 màu', () {
      final barStart = listen.indexOf('class _SmartActionBarState');
      final barEnd = listen.indexOf('Widget _buildInlinePanel');
      expect(barStart, greaterThan(-1));
      expect(barEnd, greaterThan(barStart));
      final bar = listen.substring(barStart, barEnd);

      expect(
        bar.contains('scrollDirection: Axis.horizontal'),
        isFalse,
        reason: 'Studio Bar 5 nút không cuộn ngang',
      );
      for (final key in [
        "Key('listen-studio-speed')",
        "Key('listen-studio-loop')",
        "Key('listen-studio-lyrics')",
        "Key('listen-studio-soundlist')",
        "Key('listen-studio-more')",
      ]) {
        expect(bar.contains(key), isTrue, reason: 'Thiếu nút $key');
      }
      // Lời thoại thông minh: chưa có lời -> Tạo lời, có lời -> Lời thoại
      expect(bar.contains("label: 'Lời thoại'"), isTrue);
      expect(bar.contains("label: 'Tạo lời'"), isTrue);
    });

    test('bảng Tiện ích phòng nghe (•••) không chép trùng AB Loop & Tốc độ', () {
      final sheetStart = listen.indexOf('class _AdvancedSheet');
      final sheetEnd = listen.indexOf('class _SheetSection');
      expect(sheetStart, greaterThan(-1));
      expect(sheetEnd, greaterThan(sheetStart));
      final sheet = listen.substring(sheetStart, sheetEnd);

      expect(sheet.contains('ABLoopControls()'), isFalse,
          reason: 'AB Loop đã có nút riêng trên Studio Bar');
      expect(sheet.contains('SpeedControlWidget()'), isFalse,
          reason: 'Tốc độ đã có nút riêng trên Studio Bar');
      expect(sheet.contains("Key('listen-more-add-mark')"), isTrue);
      expect(sheet.contains("Key('listen-more-open-ai')"), isTrue);
      expect(sheet.contains('_RepeatPanel('), isTrue);
      expect(sheet.contains('_SleepPanel('), isTrue);
    });

    test('MainShell ẩn thanh Nguồn & không in lặp tên bài khi đang phát ở Tab Nghe', () {
      expect(
        shell.contains('if (_listenModeIndex == 0 &&\n        context.watch<PlayerProvider>().currentSongPath != null)'),
        isTrue,
      );
      expect(shell.contains('showingListenPlayer'), isTrue);
    });
  });

  group('Quy tắc vàng #5 — toàn bộ chuỗi mới có đủ 8 ngôn ngữ ưu tiên', () {
    const locales = ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja'];
    const keys = [
      '1 dòng',
      'Giảm cỡ chữ',
      'Tăng cỡ chữ',
      'AI & sửa lời',
      'Lời thoại',
      'Lời thoại ({value0})',
      'Tiện ích phòng nghe',
      'Đánh dấu mốc hiện tại',
      'Tạo & sửa lời AI',
      'Lặp lại bài nghe',
      'Điều khiển bằng giọng nói',
      'Âm mục',
      'Thêm',
      'Tạo lời',
    ];

    test('generatedPriorityNativePack dịch đầy đủ không rơi về tiếng Việt', () {
      for (final key in keys) {
        final entry = generatedPriorityNativePack[key];
        expect(entry, isNotNull, reason: 'Thiếu pack cho "$key"');
        for (final locale in locales) {
          expect(
            (entry![locale] ?? '').trim().isNotEmpty,
            isTrue,
            reason: '"$key" thiếu locale $locale',
          );
        }
      }
      expect(
        AppUITranslations.translate('Lời thoại (42)', 'en'),
        'Transcript (42)',
      );
      expect(
        AppUITranslations.translate('Lời thoại (42)', 'ja'),
        '字幕 (42)',
      );
    });
  });
}

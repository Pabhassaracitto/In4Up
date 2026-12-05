// READ-FONT-001 — font có chân cho vùng đọc.
// READ-DOCK-GHOST-001 — panel dock không "sống lại" sau khi thoát app.
//
// Cả hai đều là yêu cầu trực tiếp của chủ dự án (2026-11-24), mô tả bằng hành
// vi nhìn thấy được:
//   • «font chữ có chân để người dùng lựa chọn»
//   • «thanh công cụ bottom … hay bị thừa ra một đoạn trống … gấp 3 lần kích
//     thước box Đọc cả bài»

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/read_chrome_layout.dart';

String _read(String p) => File(p).readAsStringSync();

String _code(String p) => _read(p)
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

void main() {
  group('READ-FONT-001 — font có chân', () {
    test('enum chỉ hứa những font đã đóng gói trong app', () {
      // `sans` = font hệ thống; `serif` = NotoSerifTipitaka đã có sẵn cho
      // Tipiṭaka. Không có lựa chọn nào trỏ tới font không tồn tại — bấm vào
      // mà không thấy gì đổi là kiểu lỗi tệ nhất.
      expect(ReadFontFamily.values.length, 2);
      expect(ReadFontFamily.sans.fontFamily, isNull);
      expect(ReadFontFamily.serif.fontFamily, 'NotoSerifTipitaka');

      final pubspec = _read('pubspec.yaml');
      expect(pubspec.contains('family: NotoSerifTipitaka'), isTrue,
          reason: 'Font có chân phải thật sự được khai báo trong pubspec');
      expect(
        File('assets/fonts/noto_serif/NotoSerif-Regular.ttf').existsSync(),
        isTrue,
        reason: 'File font phải tồn tại — không hứa suông',
      );
    });

    test('mặc định là serif (có chân), vẫn cho đổi sang sans', () {
      expect(ReadFontFamily.fromStorage(null), ReadFontFamily.serif);
      expect(ReadFontFamily.fromStorage(''), ReadFontFamily.serif);
      expect(ReadFontFamily.fromStorage('rác'), ReadFontFamily.serif);
      expect(ReadFontFamily.fromStorage('sans'), ReadFontFamily.sans);
      expect(ReadFontFamily.fromStorage('serif'), ReadFontFamily.serif);
    });

    test('lựa chọn được lưu bền (đóng app mở lại vẫn giữ)', () {
      final storage = _code('lib/services/storage_service.dart');
      expect(storage.contains('read_font_family_v1'), isTrue);
      expect(storage.contains('saveReadFontFamily'), isTrue);
      expect(storage.contains('getReadFontFamily'), isTrue);
      expect(storage.contains("defaultValue: 'serif'"), isTrue);
    });

    test('TextProvider phát font xuống vùng đọc', () {
      final tp = _code('lib/providers/text_provider.dart');
      expect(tp.contains('ReadFontFamily _readFontFamily'), isTrue);
      expect(tp.contains('String? get readFontFamilyName'), isTrue);
      expect(tp.contains('setReadFontFamily'), isTrue);
      expect(tp.contains('ReadFontFamily.fromStorage'), isTrue);
    });

    test('font đi xuyên hết các lớp vẽ chữ (không nửa vời)', () {
      final line = _code('lib/screens/read_mode/widgets/text_line_widget.dart');
      expect(line.contains('fontFamily: tp.readFontFamilyName'), isTrue,
          reason: 'Thiếu ở _LineData ⇒ không có dòng nào đổi font');
      expect(line.contains('fontFamily: data.fontFamily'), isTrue,
          reason: 'baseStyle + ColoredTextWidget + WordTapPlainText đều cần');

      for (final path in [
        'lib/screens/read_mode/widgets/colored_text_widget.dart',
        'lib/screens/read_mode/widgets/word_tap_plain_text.dart',
      ]) {
        final src = _code(path);
        expect(src.contains('final String? fontFamily'), isTrue,
            reason: '$path chưa nhận fontFamily');
        expect(src.contains('fontFamily: fontFamily') ||
            src.contains('fontFamily: widget.fontFamily'), isTrue,
            reason: '$path nhận nhưng chưa dùng để vẽ');
      }
    });

    test('chọn được ngay trong lúc đọc, nhãn tự vẽ bằng chính font đó', () {
      final dock = _code('lib/screens/read_mode/widgets/read_bottom_dock.dart');
      expect(dock.contains('class _ReadFontFamilyPicker'), isTrue);
      expect(dock.contains('tp.setReadFontFamily(family)'), isTrue);
      expect(dock.contains('fontFamily: family.fontFamily'), isTrue,
          reason: 'Nhãn chip phải hiện đúng kiểu chữ để thấy trước khi chọn');
      expect(dock.contains("context.uiText('Có chân')"), isTrue);
    });

    test('font có chân KHÔNG làm nặng thêm APK', () {
      // Noto Serif vốn đã đóng gói cho Tipiṭaka ⇒ chọn nó không thêm asset.
      final pubspec = _read('pubspec.yaml');
      final serifDecls = RegExp(r'family: NotoSerifTipitaka').allMatches(pubspec);
      expect(serifDecls.length, 1, reason: 'Không khai báo font serif thứ hai');
    });
  });

  group('READ-DOCK-GHOST-001 — panel dock không sống lại', () {
    test('mở panel là việc trong phiên, thu gọn khi khởi động', () {
      final store = _code('lib/services/read_chrome_layout_store.dart');
      expect(store.contains('collapseToolsForSession'), isTrue);
      expect(store.contains('if (!current.toolsExpanded) return;'), isTrue,
          reason: 'Đã gọn thì không được ghi đĩa vô ích');

      final shell = _code('lib/screens/main_shell.dart');
      final idx = shell.indexOf('ReadChromeLayoutStore.instance.load();');
      expect(idx, greaterThan(-1));
      final after = shell.substring(idx, idx + 700);
      expect(after.contains('collapseToolsForSession'), isTrue,
          reason: 'Phải thu gọn NGAY sau khi đọc lại layout — đó là chỗ '
              'panel cũ sống lại');
    });

    test('ép toolsState về collapsed nhưng GIỮ phần còn lại', () {
      final store = _code('lib/services/read_chrome_layout_store.dart');
      final start = store.indexOf('Future<void> collapseToolsForSession');
      final block = store.substring(start, store.indexOf('\n  }', start));
      expect(block.contains('collapsedTools('), isTrue);
      expect(block.contains('open: false'), isTrue);
      // Không reset toàn bộ: người dùng đã chọn vị trí công cụ / tuỳ biến.
      expect(block.contains('ReadChromeLayout.defaults'), isFalse,
          reason: 'Reset cả layout sẽ xoá lựa chọn hợp lệ của người dùng');
    });

    test('panel vẫn đóng được bằng 1 chạm (nút X trong dải tab)', () {
      final dock = _code('lib/screens/read_mode/widgets/read_bottom_dock.dart');
      expect(dock.contains('Icons.close_rounded'), isTrue);
      expect(dock.contains('collapsedTools(panel: layout.lastPanel, open: false)'),
          isTrue);
    });

    test('layout mặc định là gọn — không ai phải đi đóng panel lần đầu', () {
      expect(ReadChromeLayout.defaults.toolsExpanded, isFalse);
    });
  });
}

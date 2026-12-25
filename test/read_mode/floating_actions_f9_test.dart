// test/read_mode/floating_actions_f9_test.dart
//
// TPI-LEARN-002 F9 — (#22) popup chọn của Tab Đọc: cắt ký tự biên ngay cửa
// ngõ + ô xem trước SỬA ĐƯỢC trước khi lưu/tra/sao chép; (bonus) icon Dịch
// trên thanh chọn chạy qua ReadTextActionRunner dùng chung.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('floating_text_actions F9 (#22 + bonus)', () {
    late String source;

    setUp(() {
      source = File('lib/screens/read_mode/widgets/floating_text_actions.dart')
          .readAsStringSync();
    });

    test('cắt dấu câu biên ngay show() — mọi hành động nhận chuỗi sạch', () {
      expect(source, contains('trimBoundaryPunct(selectedText)'));
      expect(source, contains('selectedText: cleanText'));
    });

    test('ô xem trước là TextField — hành động đọc _text đã sửa', () {
      expect(source, contains('late final TextEditingController _editCtrl;'));
      expect(source, contains('controller: _editCtrl'));
      expect(source, contains('String get _text => _editCtrl.text.trim();'));
      // Sao nhanh/Lưu đầy đủ/Sao chép dùng chuỗi đã sửa, không text gốc.
      expect(source, contains('text: word,'));
      // VOCAB-SAVE-AUDIT-001: _saveFull bắt chuỗi đã sửa vào biến cục bộ
      // TRƯỚC khi mở sheet/gỡ thanh nổi — controller của thanh bị dispose
      // khi gỡ, nên builder không được đọc _text lúc dựng sheet nữa.
      expect(source, contains('final text = _text;'));
      expect(source, contains('selectedText: text'));
      expect(source, contains('ClipboardData(text: _text)'));
      // Offset dời theo vết cắt để TextProvider vẫn trúng vùng chữ thật.
      expect(source, contains('selectedInfo.startOffset + lead'));
    });

    test('icon Dịch chạy ReadTextActionRunner.translate', () {
      expect(source, contains('Icons.translate'));
      expect(source, contains('ReadTextAction.translate'));
      expect(source, contains('ReadTextActionRunner.run('));
    });

    test('helper trimBoundaryPunct tồn tại (unit test ở test/core)', () {
      final trim = File('lib/core/language/selection_text_trim.dart');
      expect(trim.existsSync(), isTrue);
      expect(trim.readAsStringSync(), contains('String trimBoundaryPunct('));
    });
  });
}

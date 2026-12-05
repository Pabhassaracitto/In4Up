// test/core/selection_text_trim_test.dart
//
// TPI-LEARN-002 F9 (#22) — cắt ký tự BIÊN khỏi chuỗi vừa chọn ở cửa ngõ
// popup Tab Đọc: `speak."` → `speak`, giữ nguyên dấu GIỮA từ và chuỗi
// toàn dấu câu.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/selection_text_trim.dart';

void main() {
  group('trimBoundaryPunct', () {
    test('cắt ký tự biên hai đầu (dấu câu, ngoặc, khoảng trắng)', () {
      expect(trimBoundaryPunct('speak."'), 'speak');
      expect(trimBoundaryPunct('"hello"'), 'hello');
      expect(trimBoundaryPunct('(dhamma)'), 'dhamma');
      expect(trimBoundaryPunct('«satthā»'), 'satthā');
      expect(trimBoundaryPunct('  word, '), 'word');
      expect(trimBoundaryPunct('end...'), 'end');
      expect(trimBoundaryPunct('-start-'), 'start');
    });

    test('giữ nguyên dấu GIỮA từ', () {
      expect(trimBoundaryPunct("don't"), "don't");
      expect(trimBoundaryPunct('well-known'), 'well-known');
      expect(trimBoundaryPunct('cà-phê'), 'cà-phê');
      expect(trimBoundaryPunct('word.2'), 'word.2');
      expect(trimBoundaryPunct('v1.2.3'), 'v1.2.3');
    });

    test('chuỗi toàn dấu câu giữ NGUYÊN (không có gì để lưu/tra)', () {
      expect(trimBoundaryPunct('...'), '...');
      expect(trimBoundaryPunct('—'), '—');
      expect(trimBoundaryPunct(' !!!  '), '!!!');
    });

    test('rỗng / toàn khoảng trắng ⇒ rỗng', () {
      expect(trimBoundaryPunct(''), '');
      expect(trimBoundaryPunct('   '), '');
    });

    test('Pāli / nhiều từ không bị đổi chữ', () {
      expect(trimBoundaryPunct('dhammā satthā'), 'dhammā satthā');
      expect(trimBoundaryPunct('ti,'), 'ti');
      expect(trimBoundaryPunct('«Dhamma sugata»'), 'Dhamma sugata');
    });
  });
}

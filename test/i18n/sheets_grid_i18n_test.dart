// test/i18n/sheets_grid_i18n_test.dart
//
// PLAN-065 Phase 2 lát S4 — máy bắt INV-4 cho màn lưới `.xlsx`:
// mọi nhãn Việt trong `lib/features/sheets/**` phải tra ra English, và phải
// được đăng ký ở CẢ HAI file (`tool/legacy_ui_english_overrides.json` và
// `lib/core/language/generated_legacy_ui_fallbacks.dart`) với giá trị khớp
// nguyên văn. `test/locale_chrome_no_vietnamese_test.dart` chỉ soi catalog đã
// sinh nên không tự phát hiện nhãn mới của lát này.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/core/language/generated_legacy_ui_fallbacks.dart';

/// Ký tự chỉ có ở tiếng Việt (không trùng dấu Romance fr/es/pt/it).
final RegExp _viDiacritics = RegExp(
  r'[àảãáạăằắẳẵặâầấẩẫậèẻẽéẹêềếểễệìỉĩíịòọỏõóôồốổỗộơờớởỡợùủũúụừứửữựỳỷỹđ]',
  caseSensitive: false,
);

const List<String> _sources = <String>[
  'lib/features/sheets/sheets_grid_screen.dart',
];

/// Nhãn nội suy: không quét literal được (có `${}`) ⇒ test tra trực tiếp bằng
/// chuỗi đã điền số, đúng như runtime sẽ gọi `uiText`.
const Map<String, String> _interpolated = <String, String>{
  'Đã chép bảng, 3 dòng': 'Table copied, 3 rows',
  'Kết quả 2 / 5': 'Match 2 / 5',
  'Bảng 2': 'Sheet 2',
  'Lưới chỉ hiển thị tối đa 20000 hàng × 256 cột':
      'The grid shows at most 20000 rows × 256 columns',
};

/// Đổi chuỗi đã điền số về khóa template đã đăng ký: mỗi dãy số thành
/// `{value0}`, `{value1}`, … đúng thứ tự (khuôn của `AppUITranslations`).
String _templateKey(String filled) {
  var index = 0;
  return filled.replaceAllMapped(
    RegExp(r'(?<=\D)\d+(?=\D|$)'),
    (_) => '{value${index++}}',
  );
}

Map<String, dynamic> _overridesJson() =>
    jsonDecode(File('tool/legacy_ui_english_overrides.json').readAsStringSync())
        as Map<String, dynamic>;

Iterable<String> _uiLabels() sync* {
  final pattern = RegExp(r"uiText\(\s*'((?:[^'\\\n$]|\\.){3,}?)'\s*[,)]");
  for (final path in _sources) {
    final src = File(path)
        .readAsStringSync()
        // Bỏ comment để nhãn trong ghi chú không bị tính.
        .replaceAll(RegExp(r'//[^\n]*'), '');
    for (final match in pattern.allMatches(src)) {
      final label = match.group(1)!;
      if (_viDiacritics.hasMatch(label)) yield label;
    }
  }
}

void main() {
  group('S4 lưới xlsx — INV-4 i18n đủ hai file', () {
    test('mọi nhãn uiText của màn lưới dịch ra English được', () {
      final labels = _uiLabels().toList();
      // Chống "xanh giả": phải thật sự quét được nhãn.
      expect(labels.length, greaterThan(8),
          reason: 'không quét được nhãn UI nào từ $_sources');
      final untranslated = <String>[
        for (final label in labels)
          if (AppUITranslations.translate(label, 'en') == label) label,
      ];
      expect(
        untranslated,
        isEmpty,
        reason: 'Nhãn chưa đăng ký sẽ hiện nguyên tiếng Việt khi locale ≠ vi:\n'
            '${untranslated.join('\n')}',
      );
    });

    test('nhãn nội suy khớp template đã đăng ký', () {
      final untranslated = <String, String>{};
      _interpolated.forEach((source, expected) {
        final actual = AppUITranslations.translate(source, 'en');
        if (actual != expected) untranslated[source] = actual;
      });
      expect(
        untranslated,
        isEmpty,
        reason: 'Template nội suy phải dịch được và điền đúng placeholder:\n'
            '$untranslated',
      );
    });

    test('catalog JSON và Dart đăng ký giống nhau nguyên văn', () {
      final json = _overridesJson();
      final needed = <String>{..._uiLabels(), ..._interpolated.keys};
      expect(needed.length, greaterThan(8));
      final mismatched = <String>[];
      for (final key in needed) {
        final templateKey = _templateKey(key);
        final jsonValue = json[key] ?? json[templateKey];
        final dartValue = generatedLegacyUiEnglishFallbacks[key] ??
            generatedLegacyUiEnglishFallbacks[templateKey];
        if (jsonValue == null || dartValue == null) {
          mismatched.add('$key (json=${jsonValue != null}, dart=${dartValue != null})');
        } else if (jsonValue != dartValue) {
          mismatched.add('$key (json=$jsonValue / dart=$dartValue)');
        }
      }
      expect(
        mismatched,
        isEmpty,
        reason: 'INV-4: chuỗi mới phải có ở cả hai file, giá trị khớp nhau:\n'
            '${mismatched.join('\n')}',
      );
    });

    test('bản dịch English không chứa ký tự tiếng Việt (Rule 5)', () {
      final vi = RegExp(r'[đĐơƠưƯ]');
      final needed = <String>{..._uiLabels(), ..._interpolated.keys};
      final violations = <String>[];
      for (final key in needed) {
        final value = generatedLegacyUiEnglishFallbacks[key];
        if (value != null && vi.hasMatch(value)) violations.add('$key → $value');
      }
      expect(violations, isEmpty);
    });
  });
}

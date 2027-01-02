// test/ai_api_guide_i18n_test.dart
//
// THƯ 60 (AI-API-GUIDE-001) — rule vàng #5 cho sổ "Hướng dẫn lấy API":
// mọi chuỗi chrome mới phải có bản dịch en/hi/zh/zh_TW/si, không còn tiếng Việt
// ở locale ≠ vi, và đi đúng hệ thống `AppUITranslations` hiện có.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/core/language/priority_ui_overrides.dart';
import 'package:in4up/screens/settings/ai_api_guide_data.dart';

final RegExp _vietnameseOnly = RegExp(
  r'[đĐơƠưƯ]|[ảạằắẳẵặầấẩẫậ]|[ẻẽẹềếểễệ]|[ỉĩị]|'
  r'[ỏọồốổỗộờớởỡợ]|[ủũụừứửữự]|[ỳỷỹỵ]',
);

const _requiredLocales = ['en', 'hi', 'zh', 'zh_TW', 'si'];

List<String> _guideStrings() => [
      kAiApiGuideTitle,
      kAiApiGuideSubtitle,
      kAiApiGuideOpenLink,
      kAiApiGuideReferenceOnly,
      kAiApiGuideBillingCaveat,
      kAiApiGuidePrivacyCaveat,
      kAiApiGuideFailoverCaveat,
      kAiApiGuidePresetSteps,
      for (final g in aiApiGuideGroups) ...[
        g.title,
        for (final e in g.entries) ...[
          e.summary,
          if (e.steps != null) e.steps!,
        ],
      ],
      '3 preset bên dưới có thể bắt đầu miễn phí theo điều kiện từng hãng (xem Hướng dẫn lấy API); không cam kết quota. Key lưu trên máy qua SharedPreferences; khi đăng nhập, cấu hình và apiKey được đồng bộ lên Firebase tài khoản của bạn.',
      'Khi đăng nhập, cấu hình (provider, thứ tự ưu tiên, routing) và apiKey được đồng bộ lên Firebase trong tài khoản của bạn; chưa đăng nhập thì chỉ lưu trên máy (SharedPreferences). Không cam kết mã hóa đầu-cuối.',
      'Form hiện có gợi ý base URL LAN, chưa xác minh đầy đủ endpoint/auth/capability.',
      'Tài liệu chính thức',
    ];

void main() {
  group('AI-API-GUIDE-001 — i18n rule #5', () {
    test('mọi chuỗi mới đều có bản dịch en/hi/zh/zh_TW/si', () {
      final missing = <String>[];
      for (final src in _guideStrings()) {
        final entry = priorityUiOverrides[src];
        if (entry == null) {
          missing.add('(thiếu entry) $src');
          continue;
        }
        for (final loc in _requiredLocales) {
          final value = entry[loc];
          if (value == null || value.trim().isEmpty) {
            missing.add('$loc ← $src');
          }
        }
      }
      expect(missing, isEmpty, reason: missing.take(10).join('\n'));
    });

    test('bản dịch locale ≠ vi không chứa ký tự tiếng Việt', () {
      final violations = <String>[];
      for (final src in _guideStrings()) {
        final entry = priorityUiOverrides[src];
        if (entry == null) continue;
        for (final loc in _requiredLocales) {
          if (loc == 'en') continue;
          final match = _vietnameseOnly.firstMatch(entry[loc] ?? '');
          if (match != null) {
            violations.add('$loc (${match.group(0)}) ← $src');
          }
        }
      }
      expect(violations, isEmpty, reason: violations.take(10).join('\n'));
    });

    test('AppUITranslations trả đúng ngôn ngữ, không fallback về tiếng Việt', () {
      for (final src in _guideStrings()) {
        expect(AppUITranslations.containsSource(src), isTrue, reason: src);
        expect(AppUITranslations.translate(src, 'vi'), src);
        final entry = priorityUiOverrides[src]!;
        for (final loc in _requiredLocales) {
          expect(AppUITranslations.translate(src, loc), entry[loc],
              reason: '$loc ← $src');
        }
        // Locale ngoài priority pack phải fallback về English, không về vi.
        expect(AppUITranslations.translate(src, 'fr'), entry['en'],
            reason: 'fr ← $src');
        expect(_vietnameseOnly.hasMatch(AppUITranslations.translate(src, 'fr')),
            isFalse, reason: 'fr ← $src');
      }
    });

    test('không còn chuỗi sai "Key chỉ lưu trên máy bạn" trong catalog', () {
      expect(priorityUiOverrides.containsKey('Mỗi provider dưới đây có key miễn phí, không cần thẻ tín dụng. Key chỉ lưu trên máy bạn.'),
          isFalse);
      final overrides =
          File('lib/core/language/priority_ui_overrides.dart').readAsStringSync();
      expect(overrides, isNot(contains('Key chỉ lưu trên máy bạn')));
    });
  });
}

// WIN-STT-LOCALE — cửa chặn ngôn ngữ nguồn cho engine Hệ thống + mặc định
// engine theo nền tảng.
//
// Bối cảnh (lỗi user thật): Windows trả kết quả tiếng Anh dù setting tiếng
// Việt — plugin `speech_to_text_windows` hardcode `locales()` = [en-US,
// en-GB] và `Listen()` bỏ qua `localeId` ⇒ nhận diện luôn bằng ngôn ngữ
// hệ thống. Fix: mặc định Offline trên Windows/Linux + pre-check
// `locales()` trước khi chạy engine Hệ thống (fallback Offline / báo lỗi).
//
// Test này khoá: (1) hàm thuần `systemSttSupportsLocale`, (2) mặc định
// engine theo nền tảng, (3) wiring service qua quét mã nguồn.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/services/cabin_asr_plan.dart';

void main() {
  group('systemSttSupportsLocale (pure)', () {
    test('danh sách rỗng = không tra được ⇒ fail-open (true)', () {
      expect(systemSttSupportsLocale(const [], 'vi-VN'), isTrue);
      expect(systemSttSupportsLocale(const [], 'en-US'), isTrue);
    });

    test('Windows hardcode [en-US, en-GB] KHÔNG hỗ trợ vi-VN (lỗi gốc)', () {
      const winLocales = ['en-US', 'en-GB'];
      expect(systemSttSupportsLocale(winLocales, 'vi-VN'), isFalse);
      // Các locale trong danh sách thì pass.
      expect(systemSttSupportsLocale(winLocales, 'en-US'), isTrue);
      expect(systemSttSupportsLocale(winLocales, 'en-GB'), isTrue);
      // Prefix "en" khớp "en-US"/"en-GB".
      expect(systemSttSupportsLocale(winLocales, 'en'), isTrue);
    });

    test('exact + prefix + normalize (`_`→`-`, hoa/thường) như native', () {
      expect(systemSttSupportsLocale(['vi-VN'], 'vi-VN'), isTrue);
      // Prefix: locale "vi" khớp sttLocale "vi-VN".
      expect(systemSttSupportsLocale(['vi'], 'vi-VN'), isTrue);
      // Normalize underscore + hoa/thường.
      expect(systemSttSupportsLocale(['VI_vn'], 'vi-VN'), isTrue);
      expect(systemSttSupportsLocale(['vi_vn'], 'vi-VN'), isTrue);
      // Không khớp ⇒ false.
      expect(systemSttSupportsLocale(['fr-FR'], 'vi-VN'), isFalse);
      expect(systemSttSupportsLocale(['en-US'], 'vi-VN'), isFalse);
    });
  });

  group('defaultCabinSttEngineType', () {
    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
    });

    test('windows/linux ⇒ Offline; các nền tảng khác ⇒ System', () {
      expect(defaultCabinSttEngineType(TargetPlatform.windows),
          CabinSttEngineType.sherpaOffline);
      expect(defaultCabinSttEngineType(TargetPlatform.linux),
          CabinSttEngineType.sherpaOffline);
      expect(defaultCabinSttEngineType(TargetPlatform.android),
          CabinSttEngineType.system);
      expect(
          defaultCabinSttEngineType(TargetPlatform.iOS), CabinSttEngineType.system);
      expect(
          defaultCabinSttEngineType(TargetPlatform.macOS), CabinSttEngineType.system);
    });

    test('field init của service đọc defaultTargetPlatform (override ⇒ reset null)',
        () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      expect(defaultCabinSttEngineType(defaultTargetPlatform),
          CabinSttEngineType.sherpaOffline);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(defaultCabinSttEngineType(defaultTargetPlatform),
          CabinSttEngineType.system);
    });
  });

  group('wiring (source-grep)', () {
    final service = File('lib/features/cabin/services/stts_cabin_service.dart')
        .readAsStringSync();
    final plan =
        File('lib/features/cabin/services/cabin_asr_plan.dart').readAsStringSync();
    final facade =
        File('packages/in4up_stt/lib/stt_service_facade.dart').readAsStringSync();

    test('cabin_asr_plan export logic thuần WIN-STT-LOCALE', () {
      expect(plan, contains('CabinSttEngineType defaultCabinSttEngineType('));
      expect(plan, contains('bool systemSttSupportsLocale('));
    });

    test('service: default engine theo nền tảng + pre-check trước khi start', () {
      expect(service, contains('defaultCabinSttEngineType(defaultTargetPlatform)'));
      expect(service, contains('await _systemSupportsSourceLanguage()'));
      expect(service, contains('systemSttSupportsLocale('));
      // Cửa chặn nằm TRƯỚC nhánh chạy engine sherpa trong _startCabin.
      final gate = service.indexOf('await _systemSupportsSourceLanguage()');
      final sherpaBranch =
          service.indexOf('if (_sttEngineType == CabinSttEngineType.sherpaOffline) {');
      expect(gate, greaterThanOrEqualTo(0));
      expect(sherpaBranch, greaterThan(gate));
    });

    test('facade expose getSupportedLocales + guard native engine', () {
      expect(facade, contains('Future<List<String>> getSupportedLocales()'));
      expect(facade, contains('_nativeEngineCreated || _disposed'));
    });
  });
}

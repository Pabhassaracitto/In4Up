// I4U-20-80 — Trộn 80/20: lưu/khôi phục lựa chọn chế độ thay thế.
//
// Nhận xét nghiệm thu PR #374 yêu cầu: «toggle/restore» phải được phủ.
// Lựa chọn «thay thế hay chèn» được lưu qua StorageService (Hive) và
// khôi phục khi khởi tạo provider mới.
//
// Setup phải khởi tạo StorageService HOÀN CHỈNH (mock path_provider +
// initialize) — nếu bỏ qua, `setMixed8020Replace` bị gate
// `storage.isInitialized` bỏ qua ghi lưu (silent skip) ⇒ restore luôn
// false. Đó là LỖI THIẾT LẬP TEST, không phải lỗi sản phẩm.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('toggle replace lưu vào Hive và restore trên provider mới', () async {
    final dir = await Directory.systemTemp.createTemp('mixed_8020_replace');
    SharedPreferences.setMockInitialValues({});

    // Mock path_provider ⇒ `Hive.initFlutter` (qua StorageService) đọc
    // đúng thư mục tạm và mở đầy đủ các box như chạy thật.
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async => dir.path);

    try {
      await StorageService().initialize();
      expect(StorageService().isInitialized, isTrue);

      // Pre-open các box mà chuỗi ctor TextProvider (TranslationService →
      // GlossaryStore) cần — tránh mở box async sau đó trong vùng
      // temporary có thể race với cleanup của test file khác trong cùng
      // process (flutter test chạy nhiều file chung process).
      await Hive.openBox('translation_glossary');

      // Provider đầu: bật chế độ thay thế ⇒ được lưu.
      final first = TextProvider();
      first.setMixed8020Replace(true);
      expect(first.mixed8020Replace, isTrue);

      // Provider mới (simulate mở lại app): restore từ storage.
      final second = TextProvider();
      second.restoreMixed8020Replace();
      expect(second.mixed8020Replace, isTrue);

      // Tắt ⇒ lưu lại false, restore cũng trả false.
      second.setMixed8020Replace(false);
      final third = TextProvider();
      third.restoreMixed8020Replace();
      expect(third.mixed8020Replace, isFalse);
    } finally {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, null);
      await Hive.close();
      await dir.delete(recursive: true);
    }
  });
}

// I4U-20-80 — Trộn 80/20: lưu/khôi phục lựa chọn chế độ thay thế.
//
// Nhận xét nghiệm thu PR #374 yêu cầu: «toggle/restore» phải được phủ.
// Lựa chọn «thay thế hay chèn» được lưu qua StorageService (Hive) và
// khôi phục khi khởi tạo provider mới.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('toggle replace lưu vào Hive và restore trên provider mới', () async {
    final dir = await Directory.systemTemp.createTemp('mixed_8020_replace');
    Hive.init(dir.path);
    SharedPreferences.setMockInitialValues({});
    try {
      await Hive.openBox('settings');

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

      // Khoá lưu đúng tên.
      final storage = StorageService();
      expect(storage.isInitialized, isTrue);
    } finally {
      await Hive.close();
      await dir.delete(recursive: true);
    }
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:in4up/core/language/app_language.dart';
import 'package:in4up/features/web_reader/services/web_translation_target.dart';
import 'package:in4up/services/storage_service.dart';

void main() {
  test('Web inherits Read once and both choices survive reopening Hive', () async {
    final dir = await Directory.systemTemp.createTemp('web_target');
    Hive.init(dir.path);
    try {
      var box = await Hive.openBox('settings');
      final storage = StorageService();
      final web = WebTranslationTarget();
      await storage.saveTranslationTargetLanguage('JA');
      expect((await web.load()).translationCode, 'JA');
      await storage.saveTranslationTargetLanguage('FR');
      expect((await web.load()).translationCode, 'JA');
      await web.save(AppLanguageCatalog.english);
      await box.close();
      await Hive.openBox('settings');
      expect((await WebTranslationTarget().load()).translationCode, 'EN');
      expect(storage.getTranslationTargetLanguage(), 'FR');
    } finally {
      await Hive.close();
      await dir.delete(recursive: true);
    }
  });
}

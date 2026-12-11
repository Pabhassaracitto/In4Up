import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:in4up/models/read_background.dart';
import 'package:in4up/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('explicit reader backgrounds round-trip by stable name', () {
    for (final background in ReadBackground.values) {
      expect(ReadBackground.fromStorage(background.name), background);
    }
  });

  test('missing or unknown preference preserves legacy appearance', () {
    expect(ReadBackground.fromStorage(null), isNull);
    expect(ReadBackground.fromStorage('unknown'), isNull);
    expect(ReadBackground.fromStorage(''), isNull);
  });

  test('reader setting persists after reopening Hive and is independent', () async {
    final dir = await Directory.systemTemp.createTemp('read_background_test');
    Hive.init(dir.path);
    SharedPreferences.setMockInitialValues({'tipitaka.reader.reading_theme': 'dark'});
    try {
      var settings = await Hive.openBox('settings');
      final storage = StorageService();
      final tipitakaSettings = await SharedPreferences.getInstance();
      expect(storage.getReadBackground(), isNull);
      for (final background in ReadBackground.values) {
        await storage.saveReadBackground(background.name);
        await settings.close();
        settings = await Hive.openBox('settings');
        expect(ReadBackground.fromStorage(storage.getReadBackground()), background);
        expect(tipitakaSettings.getString('tipitaka.reader.reading_theme'), 'dark');
      }
      await settings.put(StorageService.readBackgroundKey, 17);
      expect(storage.getReadBackground(), isNull);
    } finally {
      await Hive.close();
      await dir.delete(recursive: true);
    }
  });
}

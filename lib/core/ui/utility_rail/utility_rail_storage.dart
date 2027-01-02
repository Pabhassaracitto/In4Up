import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Khe lưu trạng thái của thanh tiện ích.
///
/// Tách khỏi `SharedPreferences` để test được bằng bộ nhớ thuần (xem
/// `test/utility_rail_store_test.dart`), không cần plugin.
abstract class UtilityRailStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

/// Bản thật: `SharedPreferences`, cùng kiểu với các `*Prefs` trong repo
/// (ví dụ `lib/features/tts/edge_voice_prefs.dart:12`).
class SharedPreferencesUtilityRailStorage implements UtilityRailStorage {
  const SharedPreferencesUtilityRailStorage();

  @override
  Future<String?> read(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  @override
  Future<void> write(String key, String? value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, value);
    }
  }
}

/// Khe lưu trong RAM — **chỉ để test**; không chạm plugin nền tảng.
@visibleForTesting
class MemoryUtilityRailStorage implements UtilityRailStorage {
  final Map<String, String?> _data = <String, String?>{};

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String? value) async {
    _data[key] = value;
  }
}

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:in4up/features/tipitaka/models/word_difficulty.dart';

/// Lưu trữ đánh giá độ khó từ vựng Pāli do người dùng tự chấm ngay trong reader
/// Tipiṭaka.
///
/// Mục tiêu: người học "kiểm soát từ vựng" — đánh giá nhanh từng từ (dễ/trung
/// bình/khó), xem màu ngay trong văn bản, và làm mờ từ dễ để tập trung từ khó.
/// Dữ liệu là của người học (không phải của kinh điển) nên lưu riêng trong
/// `SharedPreferences`, **không** đụng schema DB Tipiṭaka — an toàn qua import
/// DB mới (cùng một từ Pāli vẫn khớp khoá chuẩn hoá).
class TipitakaWordDifficultyStore extends ChangeNotifier {
  TipitakaWordDifficultyStore._();

  static final TipitakaWordDifficultyStore instance =
      TipitakaWordDifficultyStore._();

  static const String _kMap = 'tipitaka.word_difficulty.v1';

  final Map<String, String> _levels = {};
  bool _loaded = false;

  /// Đã nạp xong từ `SharedPreferences` chưa (lần đầu là async).
  bool get isLoaded => _loaded;

  /// Đọc mức độ đã lưu của một từ (khoá đã chuẩn hoá).
  TipitakaWordLevel levelFor(String normalizedWord) {
    final value = _levels[normalizedWord];
    if (value == null) return TipitakaWordLevel.none;
    return TipitakaWordLevel.values.firstWhere(
      (level) => level.name == value,
      orElse: () => TipitakaWordLevel.none,
    );
  }

  /// Có từ nào được đánh giá trong kinh này không (dùng bật/tắt nhẹ UI).
  bool hasAny() => _levels.isNotEmpty;

  /// Nạp từ đĩa một lần. An toàn gọi nhiều lần.
  Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kMap);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            _levels[entry.key.toString()] = entry.value.toString();
          }
        }
      }
    } catch (_) {
      // Lỗi đọc là best-effort: coi như chưa có đánh giá.
    }
    _loaded = true;
    notifyListeners();
  }

  /// Gán mức độ. Truyền [TipitakaWordLevel.none] tương đương [removeLevel].
  Future<void> setLevel(String normalizedWord, TipitakaWordLevel level) async {
    if (level == TipitakaWordLevel.none) {
      await removeLevel(normalizedWord);
      return;
    }
    _levels[normalizedWord] = level.name;
    notifyListeners();
    await _persist();
  }

  /// Xoá đánh giá của một từ.
  Future<void> removeLevel(String normalizedWord) async {
    if (!_levels.containsKey(normalizedWord)) return;
    _levels.remove(normalizedWord);
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kMap, jsonEncode(_levels));
    } catch (_) {
      // Lỗi ghi là best-effort.
    }
  }
}

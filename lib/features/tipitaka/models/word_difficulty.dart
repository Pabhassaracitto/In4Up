import 'package:flutter/material.dart';

/// Mức độ khó của một từ Pāli do người dùng tự đánh giá ngay trong reader
/// Tipiṭaka. Tái dùng thang màu đã có ở module Learn by Heart (FSRS):
/// dễ = xanh dương, khó = đỏ — để nhận diện học tập nhất quán giữa các tab.
enum TipitakaWordLevel {
  /// Chưa đánh giá (mặc định, giữ màu chữ bình thường).
  none,

  /// Từ dễ — đã thuộc, không cần ôn nhiều.
  easy,

  /// Từ trung bình.
  medium,

  /// Từ khó — cần tập trung.
  hard,
}

extension TipitakaWordLevelExtension on TipitakaWordLevel {
  /// Nhãn chrome (Rule #5 i18n — đã đăng ký trong
  /// `lib/core/language/priority_ui_overrides.dart`).
  String get label {
    switch (this) {
      case TipitakaWordLevel.none:
        return 'Chưa đánh giá';
      case TipitakaWordLevel.easy:
        return 'Dễ';
      case TipitakaWordLevel.medium:
        return 'Trung bình';
      case TipitakaWordLevel.hard:
        return 'Khó';
    }
  }

  /// Màu nhận diện, đồng bộ với FSRS (xanh dương → cam → đỏ).
  Color get color {
    switch (this) {
      case TipitakaWordLevel.none:
        return const Color(0xFF5E5546); // trung tính, giống onSurfaceVariant
      case TipitakaWordLevel.easy:
        return const Color(0xFF1E88E5); // xanh dương
      case TipitakaWordLevel.medium:
        return const Color(0xFFFB8C00); // cam
      case TipitakaWordLevel.hard:
        return const Color(0xFFE53935); // đỏ
    }
  }
}

/// Chuẩn hoá một token từ Pāli thành khoá tra cứu độ khó: viết thường, bỏ dấu
/// câu đầu/cuối, nhưng **giữ nguyên dấu Pāli** (ā ī ū ṅ ṇ ṃ ḷ ḍ ṭ ñ ṣ ś) để
/// "dhammā" và "dhamma" không bị gộp nhầm. "dhammā," → "dhammā".
String normalizeTipitakaWord(String token) {
  final lower = token.toLowerCase();
  final paliLetter = RegExp(r'[a-zāīūṅṇṃḷḍṭñṣś]');
  var start = 0;
  var end = lower.length;
  while (start < end &&
      !paliLetter.hasMatch(lower[start])) {
    start++;
  }
  while (end > start &&
      !paliLetter.hasMatch(lower[end - 1])) {
    end--;
  }
  return lower.substring(start, end);
}

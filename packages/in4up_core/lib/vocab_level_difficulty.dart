import 'package:flutter/material.dart';

// Gốc từ enum DifficultyLevel trong word_analysis.dart [2]
enum DifficultyLevel { easy, medium, hard, veryHard }

/// Chuẩn hoá một token thành khoá tra cứu từ vựng dùng chung toàn app.
///
/// Thống nhất đường GHI độ khó (tab Đọc `markWordDifficulty`, Tipiṭaka rating)
/// với đường ĐỌC lại khi hydrate (`SyntaxHighlighterService.cleanToken`) — cả
/// hai phải ra **cùng một chuỗi**, nếu không màu độ khó ghi hôm nay sẽ mất vào
/// ngày mai với từ có dấu.
///
/// Luật (giống `cleanToken` — không đổi ngữ nghĩa, chỉ gom về một chỗ):
///  * giữ nguyên `\p{L}` (chữ), `\p{M}` (dấu tổ hợp), `\p{N}` (số) và `'`
///    (apostrophe nội tại: *don't*) — **không** cắt dấu tiếng Việt hay Pāli
///    (`cá` ≠ `c`, `dhammā` ≠ `dhamma`);
///  * bỏ mọi ký tự khác (dấu câu, khoảng trắng, ngoặc) — *không* thay bằng
///    khoảng trắng để khớp đúng phép hydrate;
///  * hạ chữ thường.
///
/// Regex dùng cờ `unicode: true` — cũng chính là cách
/// `SyntaxHighlighterService._nonWordRe` đang làm (`\p{…}` không chạy được
/// khi tắt cờ).
String normalizeVocabKey(String raw) =>
    raw.replaceAll(_nonWordRe, '').toLowerCase();

final RegExp _nonWordRe = RegExp(
  r"[^\p{L}\p{M}\p{N}']+",
  unicode: true,
);

extension DifficultyLevelExtra on DifficultyLevel {
  // Nhãn tiếng Việt [3]
  String get label {
    switch (this) {
      case DifficultyLevel.easy:
        return 'Dễ';
      case DifficultyLevel.medium:
        return 'Trung bình';
      case DifficultyLevel.hard:
        return 'Khó';
      case DifficultyLevel.veryHard:
        return 'Rất khó';
    }
  }

  // Màu sắc định dạng [3]
  Color get color {
    switch (this) {
      case DifficultyLevel.easy:
        return const Color(0xFF4CAF50);
      case DifficultyLevel.medium:
        return const Color(0xFFFF9800);
      case DifficultyLevel.hard:
        return const Color(0xFFF44336);
      case DifficultyLevel.veryHard:
        return const Color(0xFF9C27B0);
    }
  }

  // Tốc độ đọc TTS tương ứng (Dùng để đồng bộ hóa độ khó STT/Shadowing) [4]
  double get ttsSpeed {
    switch (this) {
      case DifficultyLevel.easy:
        return 1.0;
      case DifficultyLevel.medium:
        return 0.85;
      case DifficultyLevel.hard:
        return 0.70;
      case DifficultyLevel.veryHard:
        return 0.60;
    }
  }

  // Số lần lặp lại mặc định [3]
  int get repeatCount {
    switch (this) {
      case DifficultyLevel.easy:
        return 1;
      case DifficultyLevel.medium:
        return 3;
      case DifficultyLevel.hard:
        return 5;
      case DifficultyLevel.veryHard:
        return 8;
    }
  }
}

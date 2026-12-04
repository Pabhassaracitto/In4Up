// TPI-LEARN-002 F5 — độ phủ từ vựng của sách Tipiṭaka + thứ tự ôn từ khó.
//
// Kế thừa `YtCoverageService` (YouTube): "cấp độ" của một nội dung = tỉ lệ
// từ nội dung người dùng đã biết / tổng số từ nội dung — trả lời đúng câu
// "sách này có vừa sức tôi không?" mà không cần bảng tần suất.
//
// Ở Tipiṭaka, "đã biết" = đã đánh giá **Dễ** trong reader (store dùng chung
// với tab Đọc từ F1). File này thuần Dart (không plugin) nên unit test được
// trong CI; phần đọc DB/persist nằm ở widget gọi (reader/library).

import 'package:in4up_core/vocab_level_difficulty.dart';

/// Nhóm độ phủ dùng cho nhãn/màu — ngưỡng theo kinh nghiệm đọc hiểu
/// (giống YouTube): ≥ 95% đọc trôi chảy; 85–95% còn phải tra vài từ;
/// dưới 85% là "thử thách".
enum TipitakaCoverageBand { easy, fair, hard, unknown }

/// Kết quả đo độ phủ của một tập đoạn văn.
class TipitakaCoverage {
  const TipitakaCoverage({required this.known, required this.tokens});

  /// Số lượt xuất hiện của từ người dùng đã biết (đánh giá Dễ).
  final int known;

  /// Tổng số lượt xuất hiện của từ nội dung.
  final int tokens;

  /// 0..1. `tokens == 0` ⇒ 0 (không có gì để đo).
  double get ratio => tokens == 0 ? 0 : known / tokens;

  int get percent => (ratio * 100).round();

  TipitakaCoverageBand get band {
    if (tokens == 0) return TipitakaCoverageBand.unknown;
    if (ratio >= 0.95) return TipitakaCoverageBand.easy;
    if (ratio >= 0.85) return TipitakaCoverageBand.fair;
    return TipitakaCoverageBand.hard;
  }
}

/// Từ "nội dung" của một đoạn Pāli: tách theo khoảng trắng rồi chuẩn hoá
/// bằng khoá dùng chung ([normalizeVocabKey] — khớp đúng khoá store ghi,
/// giữ dấu Pāli/Việt), bỏ rỗng và token 1 ký tự (dấu câu sót).
///
/// Trùng lặp được giữ — độ phủ tính theo **lượt xuất hiện** (giống YouTube:
/// một từ lặp 50 lần không được tính như một từ).
List<String> tipitakaContentTokens(String text) {
  final out = <String>[];
  for (final raw in text.split(RegExp(r'\s+'))) {
    final word = normalizeVocabKey(raw);
    if (word.length < 2) continue;
    out.add(word);
  }
  return out;
}

/// Tính độ phủ từ danh sách token đã chuẩn hoá (xem [tipitakaContentTokens]).
///
/// [isKnown] nhận khoá đã chuẩn hoá — reader/library truyền
/// `(w) => store.levelFor(w) == DifficultyLevel.easy`.
TipitakaCoverage computeTipitakaCoverage({
  required List<String> tokens,
  required bool Function(String normalizedWord) isKnown,
}) {
  var known = 0;
  for (final token in tokens) {
    if (isKnown(token)) known++;
  }
  return TipitakaCoverage(known: known, tokens: tokens.length);
}

/// Thứ tự "ôn từ khó": khó → dễ — giống `speakDifficultWordsFirst` của tab
/// Đọc (sort theo `index` giảm dần), hoà thì theo bảng chữ cái cho ổn định
/// giữa các lần chạy.
List<String> orderDifficultWordsFirst(Map<String, DifficultyLevel> ratings) {
  final words = ratings.keys.toList()
    ..sort((a, b) {
      final byLevel = ratings[b]!.index.compareTo(ratings[a]!.index);
      return byLevel != 0 ? byLevel : a.compareTo(b);
    });
  return words;
}

// READ-WORD-STATS-01 — khoá cách ĐẾM từ của tab Đọc.
//
// YÊU CẦU OWNER (audit v1.37.0): "thêm thống kê từ như tab từ của youtube
// nơi người dùng thấy và quản lý từ đang học - khó, từ đã học - dễ".
//
// Con số thống kê sai thì tệ hơn không có thống kê: người dùng mất niềm tin
// vào cả tính năng đánh giá. Ba quy tắc được khoá ở đây:
//
//   1. Đếm theo TỪ KHÁC NHAU, không theo lần xuất hiện. "the" xuất hiện 40
//      lần trong bài không phải là 40 từ đã biết.
//   2. Từ xuất hiện nhiều lần chỉ được đếm MỘT lần, ở mức khó nhất đã gán.
//   3. So khớp KHÔNG phân biệt hoa/thường — "Study" ở đầu câu và "study"
//      ở giữa câu là cùng một từ; nếu không, người dùng thấy hai dòng riêng
//      cho cùng một từ và không hiểu tại sao.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';

import 'package:in4up/models/word_analysis.dart';
import 'package:in4up/screens/read_mode/sheets/read_word_stats_sheet.dart';

AnalyzedWord _w(String word, {DifficultyLevel? difficulty}) {
  return AnalyzedWord(
    word: word,
    originalWord: word,
    userDifficulty: difficulty,
  );
}

void main() {
  group('đếm theo từ khác nhau, không theo lần xuất hiện', () {
    test('một từ lặp 3 lần → đếm là 1', () {
      final stats = computeReadWordStats([
        [_w('the', difficulty: DifficultyLevel.easy)],
        [_w('the', difficulty: DifficultyLevel.easy)],
        [_w('the', difficulty: DifficultyLevel.easy)],
      ]);
      final easy = stats.firstWhere((s) => s.label == 'Đã biết (dễ)');
      expect(easy.count, 1,
          reason: 'ba lần xuất hiện vẫn là MỘT từ đã biết');
    });

    test('ba từ khác nhau → đếm là 3', () {
      final stats = computeReadWordStats([
        [
          _w('apple', difficulty: DifficultyLevel.easy),
          _w('banana', difficulty: DifficultyLevel.easy),
          _w('cherry', difficulty: DifficultyLevel.hard),
        ],
      ]);
      expect(stats.firstWhere((s) => s.label == 'Đã biết (dễ)').count, 2);
      expect(stats.firstWhere((s) => s.label == 'Đang học (khó)').count, 1);
    });

    test('không phân biệt hoa/thường', () {
      // "Study" đầu câu và "study" giữa câu là CÙNG một từ.
      final stats = computeReadWordStats([
        [_w('Study', difficulty: DifficultyLevel.medium)],
        [_w('study', difficulty: DifficultyLevel.medium)],
      ]);
      final medium = stats.firstWhere((s) => s.label == 'Tạm được (vừa)');
      expect(medium.count, 1);
    });
  });

  group('tổng các nhóm phải khớp tổng từ', () {
    test('không rơi rớt từ nào khi cộng dồn', () {
      final stats = computeReadWordStats([
        [
          _w('a', difficulty: DifficultyLevel.easy),
          _w('b', difficulty: DifficultyLevel.medium),
          _w('c', difficulty: DifficultyLevel.hard),
          _w('d', difficulty: DifficultyLevel.veryHard),
          _w('e'),
          _w('f'),
        ],
      ]);
      final total = stats.fold<int>(0, (a, s) => a + s.count);
      expect(total, 6,
          reason: 'mỗi từ khác nhau phải rơi vào đúng một nhóm');
    });

    test('chưa đánh giá gì → tất cả vào "Chưa đánh giá"', () {
      final stats = computeReadWordStats([
        [_w('x'), _w('y'), _w('z')],
      ]);
      expect(stats.firstWhere((s) => s.label == 'Chưa đánh giá').count, 3);
      expect(stats.where((s) => s.label != 'Chưa đánh giá').every((s) => s.count == 0),
          isTrue);
    });

    test('văn bản rỗng → mọi nhóm bằng 0, không crash', () {
      // Màn thống kê mở được cả khi chưa phân tích xong — không được ném lỗi.
      final stats = computeReadWordStats(const []);
      expect(stats.every((s) => s.count == 0), isTrue);
    });
  });

  group('từ chưa gán độ khó nhưng đã từng gán khó', () {
    test('lần xuất hiện sau KHÔNG xoá mức đã gán trước đó', () {
      // Trong cùng một bài, người dùng đánh dấu "hard" ở dòng 1 rồi từ đó
      // xuất hiện lại ở dòng 5 (chưa gán). Nếu lấy giá trị của lần cuối thì
      // từ biến mất khỏi nhóm "khó" — người dùng thấy công sức của mình bị
      // xoá. Phải giữ mức đã gán.
      final stats = computeReadWordStats([
        [_w('resilience', difficulty: DifficultyLevel.hard)],
        [_w('resilience')],
      ]);
      expect(stats.firstWhere((s) => s.label == 'Đang học (khó)').count, 1,
          reason: 'mức khó đã gán không được bị lần xuất hiện sau ghi đè');
      expect(stats.firstWhere((s) => s.label == 'Chưa đánh giá').count, 0);
    });
  });

  group('totalUniqueWords', () {
    test('đếm từ duy nhất, bỏ khoảng trắng và rỗng', () {
      final n = totalUniqueWords(['the', 'The', '  ', 'cat', 'cat', 'dog']);
      expect(n, 3, reason: 'the/The, cat, dog');
    });

    test('danh sách rỗng → 0', () {
      expect(totalUniqueWords(const []), 0);
    });
  });
}

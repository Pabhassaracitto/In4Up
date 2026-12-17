// I4U-20-80 — Trộn 80/20 (Contextual Code-Switching) — unit test thuần.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/translation/mixed_language_8020.dart';

void main() {
  group('buildMixed8020 — chèn từ khóa vào nền', () {
    test('chèn từ mới vào câu nền và đánh dấu đúng vị trí', () {
      final result = buildMixed8020(
        'Sáng nay trời mưa tầm tã mà thằng bé vẫn bước ra khỏi chăn ấm.',
        'reluctant',
      );
      expect(result.hasKeywords, isTrue);
      expect(result.text.contains('reluctant'), isTrue);
      // Vị trí highlight phải khớp với từ trong kết quả.
      expect(result.keywords, hasLength(1));
      final span = result.keywords.single;
      expect(result.text.substring(span.start, span.end), 'reluctant');
      // Nền vẫn giữ các từ quen thuộc.
      expect(result.text.contains('chăn ấm'), isTrue);
    });

    test('tỷ lệ 20%: nền 20 từ ⇒ 5 từ chèn', () {
      final background = List.generate(
          20, (i) => 'word$i').join(' ');
      final insert = List.generate(
          10, (i) => 'target$i').join(' ');
      final result = buildMixed8020(background, insert);
      expect(result.keywords, hasLength(5));
      // Tổng số từ ≈ nền + 5 ⇒ tỷ lệ từ mới ≈ 20%.
      final total = result.text.split(' ').length;
      expect(total, 25);
    });

    test('lọc trợ từ tiếng Anh và tiếng Việt', () {
      final result = buildMixed8020(
        'Tôi rất thích học tiếng Anh mỗi ngày và luôn cố gắng tập nói thật nhiều.',
        'the quick brown fox và jumps over',
      );
      final words = result.keywords.map((s) => s.word).toSet();
      expect(words.contains('the'), isFalse);
      expect(words.contains('và'), isFalse);
      expect(words.contains('quick'), isTrue);
      expect(words.contains('brown'), isTrue);
      expect(words.contains('fox'), isTrue);
      expect(words.contains('jumps'), isTrue);
    });

    test('bỏ từ đã có trong nền (chỉ chèn từ xa lạ)', () {
      final result = buildMixed8020(
        'I really love apples every single day now.',
        'apples are delicious and juicy',
      );
      final words = result.keywords.map((s) => s.word).toSet();
      expect(words.contains('apples'), isFalse);
      expect(words.contains('delicious'), isTrue);
      expect(words.contains('juicy'), isTrue);
    });

    test('chèn SAU dấu câu (không chèn giữa từ và dấu)', () {
      final result = buildMixed8020(
        'I like cats, and dogs.',
        'pets',
      );
      expect(result.text.contains('cats, pets'), isTrue);
      expect(result.text.contains('catspet'), isFalse);
    });

    test('nền rỗng ⇒ trả nguyên ngôn ngữ mới, không chèn', () {
      final result = buildMixed8020('', 'reluctant');
      expect(result.text, 'reluctant');
      expect(result.hasKeywords, isFalse);
    });

    test('ngôn ngữ mới rỗng ⇒ trả nguyên nền, không chèn', () {
      final background = 'Sáng nay trời mưa.';
      final result = buildMixed8020(background, '   ');
      expect(result.text, background);
      expect(result.hasKeywords, isFalse);
    });

    test('toàn bộ từ mới là trợ từ ⇒ không chèn bậy', () {
      final background = 'This is a simple test sentence.';
      final result = buildMixed8020(background, 'the and of to in');
      expect(result.text, background);
      expect(result.hasKeywords, isFalse);
    });

    test('các span nằm trong giới hạn và không chồng lấn', () {
      final result = buildMixed8020(
        'Đây là một câu nền dài đủ để chèn nhiều từ khóa mới vào trong.',
        'apple banana cherry dragon elderberry',
      );
      final spans = result.keywords;
      expect(spans, isNotEmpty);
      for (final span in spans) {
        expect(span.start, greaterThanOrEqualTo(0));
        expect(span.end, lessThanOrEqualTo(result.text.length));
        expect(span.end, greaterThan(span.start));
      }
      for (var i = 1; i < spans.length; i++) {
        expect(spans[i].start, greaterThanOrEqualTo(spans[i - 1].end));
      }
    });

    test('giữ nguyên chính tả từ mới khi chèn', () {
      final result = buildMixed8020(
        'The little house stood quietly by the river.',
        'Reluctant',
      );
      expect(result.keywords.single.word, 'Reluctant');
      expect(result.text.contains('Reluctant'), isTrue);
    });

    test('giới hạn số từ chèn theo maxKeywords', () {
      final background =
          List.generate(40, (i) => 'w$i').join(' ');
      final insert =
          List.generate(30, (i) => 'k$i').join(' ');
      final result = buildMixed8020(background, insert, maxKeywords: 4);
      expect(result.keywords.length, lessThanOrEqualTo(4));
    });

    test('từ mới lặp lại được giữ (lặp lại làm sâu dấu vết trí nhớ)', () {
      final result = buildMixed8020(
        'Một câu nền dài đủ để chèn từ mới nhiều lần vào đúng ngữ cảnh.',
        'reluctant reluctant reluctant',
      );
      // nền 10 từ ⇒ chèn 3 (nền × 0.25).
      expect(result.keywords, hasLength(3));
      for (final span in result.keywords) {
        expect(span.word, 'reluctant');
      }
    });

    test('chèn đều nhau trên nền (không dồn vào đầu câu)', () {
      final result = buildMixed8020(
        'one two three four five six seven eight nine ten',
        'alpha beta gamma',
      );
      // 3 từ chèn vào 3 vị trí khác nhau, không cùng một chỗ.
      final starts = result.keywords.map((s) => s.start).toSet();
      expect(starts.length, result.keywords.length);
      expect(result.text.startsWith('alpha'), isFalse);
    });
  });

  group('buildMixed8020 — replace: thay thế theo nghĩa (không đoán vị trí)', () {
    test('VI nền ⇒ EN: chỉ thay cặp tương ứng đáng tin cậy, kết quả đầy đủ',
        () {
      // Từ điển cặp: câu hỏi→question, cần→must, trả lời→answer(ed),
      // đúng→correct(ly). «này→this» KHÔNG thay vì «this» bị lọc trợ từ
      // ở phía insert ⇒ giữ nguyên — không đoán theo vị trí.
      final result = buildMixed8020(
        'câu hỏi này cần được trả lời đúng',
        'question this must be answered correctly',
        replace: true,
      );
      expect(result.text, 'câu hỏi này must được trả lời correctly');
      expect(result.keywords.map((s) => s.word).toSet(),
          {'must', 'correctly'});
    });

    test('EN nền ⇒ VI: thay cặp tương ứng, kết quả đầy đủ', () {
      final result = buildMixed8020(
        'seven questions must be answered correctly',
        'bảy câu hỏi phải được trả lời đúng',
        replace: true,
      );
      // 6 từ × 20% ⇒ 1 thay thế. Cặp được chọn đều trong các cặp tìm
      // được: «must→phải». Các từ khác giữ nguyên.
      expect(result.text, 'seven questions phải be answered correctly');
      expect(result.keywords.single.word, 'phải');
    });

    test('EN nền ⇒ VI: tỷ lệ 50% thay nhiều cặp, cụm đa âm tiết giữ nguyên',
        () {
      final result = buildMixed8020(
        'seven questions must be answered correctly',
        'bảy câu hỏi phải được trả lời đúng',
        ratio: 0.5,
        replace: true,
      );
      // 6 từ × 50% ⇒ 3 thay thế: bảy / phải / trả lời (cụm đa âm tiết
      // «trả lời» thay nguyên cụm, không tách âm tiết).
      expect(result.text, 'bảy questions phải be trả lời correctly');
      expect(result.keywords.map((s) => s.word).toSet(),
          {'bảy', 'phải', 'trả lời'});
    });

    test('tỷ lệ 20%: nền 20 từ ⇒ đúng 4 từ được thay (20% tổng)', () {
      // 10 cụm «câu này» (20 token). «câu→question» có trong insert;
      // «này→this» không (this là trợ từ) ⇒ 10 cặp khả thi, thay 20% = 4.
      final background = List.generate(10, (_) => 'câu này').join(' ');
      final insert = List.generate(10, (_) => 'question').join(' ');
      final result = buildMixed8020(background, insert, replace: true);
      expect(result.text.split(' '), hasLength(20));
      expect(result.keywords, hasLength(4));
      expect(result.text.split(' ').where((w) => w == 'question').length, 4);
      expect(result.text.split(' ').where((w) => w == 'câu').length, 6);
      expect(result.text.split(' ').where((w) => w == 'này').length, 10);
    });

    test('cụm đa âm tiết: «trả lời» thay nguyên cụm, không tách âm tiết', () {
      final result = buildMixed8020(
        'anh ấy trả lời câu hỏi này',
        'he answers the question this',
        replace: true,
      );
      // «anh ấy→he» và «trả lời→answers» là cặp đáng tin cậy; «câu
      // hỏi/này» không có tương đương trong insert (the/this bị lọc) ⇒
      // giữ nguyên. 7 từ × 20% ⇒ 1 thay thế (chọn đều: «answers»).
      expect(result.text, 'anh ấy answers câu hỏi này');
    });

    test('giữ đúng dấu câu và khoảng trắng khi thay thế', () {
      final result = buildMixed8020(
        'I like cats, and I love dogs.',
        'thích mèo và yêu chó',
        replace: true,
      );
      // like→thích, love→yêu là cặp đáng tin cậy. 7 từ × 20% ⇒ 1 thay
      // (chọn đều: «yêu»). Dấu câu, khoảng trắng không bị dính/lệch.
      expect(result.text, 'I like cats, and I yêu dogs.');
    });

    test('giữ viết hoa đầu câu: từ mới lên hoa khi thay thế từ đầu câu', () {
      final result = buildMixed8020(
        'Câu hỏi này',
        'question this',
        replace: true,
      );
      expect(result.text, 'Question này');
      expect(result.keywords.single.word, 'Question');
    });

    test('không có cặp tương ứng đáng tin cậy ⇒ giữ nguyên nền (fallback)',
        () {
      // «reluctant» không có tương đương nào trong từ điển cặp ⇒ không
      // đoán vị trí, giữ nguyên nền.
      final background = 'câu hỏi này cần được trả lời đúng';
      final result = buildMixed8020(
        background,
        'reluctant eager willing',
        replace: true,
      );
      expect(result.text, background);
      expect(result.hasKeywords, isFalse);
    });

    test('từ nền không có trong từ điển ⇒ giữ nguyên, không thay bừa', () {
      final result = buildMixed8020(
        'thằng bé vẫn bước ra khỏi chăn ấm',
        'the boy still steps out of the warm blanket',
        replace: true,
      );
      // Không từ nào trong nền có tương đương đáng tin cậy trong
      // từ điển ⇒ giữ nguyên toàn bộ (không thay «boy» vào chỗ «bé»).
      expect(result.text, 'thằng bé vẫn bước ra khỏi chăn ấm');
      expect(result.hasKeywords, isFalse);
    });

    test('nền rỗng ⇒ trả nguyên ngôn ngữ mới, không thay thế', () {
      final result = buildMixed8020('', 'question', replace: true);
      expect(result.text, 'question');
      expect(result.hasKeywords, isFalse);
    });

    test('các span nằm trong giới hạn và không chồng lấn', () {
      final result = buildMixed8020(
        'câu hỏi này cần được trả lời đúng và câu hỏi kia cần trả lời',
        'question this must be answered correctly',
        ratio: 0.5,
        replace: true,
      );
      var cursor = 0;
      for (final span in result.keywords) {
        expect(span.start, greaterThanOrEqualTo(cursor));
        expect(span.end, lessThanOrEqualTo(result.text.length));
        expect(span.end, greaterThan(span.start));
        expect(result.text.substring(span.start, span.end), span.word);
        cursor = span.end;
      }
    });
  });
});
}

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

  group('buildMixed8020 — replace: thay thế từ nền (không chèn lặp)', () {
    test('thay thế từ nền bằng từ mới — không còn từ gốc song song', () {
      // Nền Việt: từ Anh thay thế từ Việt tại vị trí tương ứng.
      final result = buildMixed8020(
        'câu hỏi này cần được trả lời đúng',
        'question this must be answered correctly',
        replace: true,
      );
      expect(result.hasKeywords, isTrue);
      // Từ bị thay thế không còn đứng cạnh từ mới (không «question hỏi»).
      expect(result.text.contains('question hỏi'), isFalse);
      expect(result.text.contains('hỏi question'), isFalse);
      for (final span in result.keywords) {
        expect(result.text.substring(span.start, span.end), span.word);
      }
    });

    test('thay thế ngược: nền Anh nhận từ Việt', () {
      final result = buildMixed8020(
        'seven questions must be answered correctly',
        'bảy câu hỏi phải được trả lời đúng',
        replace: true,
      );
      expect(result.hasKeywords, isTrue);
      // Từ Anh bị thay thế không còn đứng cạnh từ Việt mới.
      expect(result.text.contains('seven bảy'), isFalse);
      expect(result.text.contains('bảy seven'), isFalse);
      expect(result.text.contains('questions câu'), isFalse);
      expect(result.text.contains('câu questions'), isFalse);
    });

    test('tỷ lệ 20%: nền 20 từ ⇒ 5 từ được thay thế (tổng vẫn 20 từ)', () {
      final background = List.generate(20, (i) => 'w$i').join(' ');
      final insert = List.generate(10, (i) => 't$i').join(' ');
      final result = buildMixed8020(background, insert, replace: true);
      expect(result.keywords, hasLength(5));
      expect(result.text.split(' ').length, 20);
    });

    test('giữ đúng dấu câu và khoảng trắng khi thay thế', () {
      final result = buildMixed8020(
        'I like cats, and I love dogs.',
        'thích mèo và yêu chó',
        replace: true,
      );
      // Dấu câu và khoảng trắng không bị dính/lệch.
      expect(result.text.contains(', '), isTrue);
      expect(result.text.endsWith('.'), isTrue);
      expect(result.text.contains('  '), isFalse);
    });

    test('giữ viết hoa đầu câu: từ mới lên hoa khi thay thế từ đầu câu', () {
      // Nền chỉ 1 từ (đầu câu, hoa) ⇒ từ mới thay thế và lên hoa đầu.
      final result = buildMixed8020(
        'Please.',
        'đừng',
        replace: true,
      );
      expect(result.text, 'Đừng.');
      expect(result.keywords.single.word, 'Đừng');
    });

    test('nền rỗng ⇒ trả nguyên ngôn ngữ mới, không thay thế', () {
      final result = buildMixed8020('', 'reluctant', replace: true);
      expect(result.text, 'reluctant');
      expect(result.hasKeywords, isFalse);
    });

    test('không từ khóa nào đáng thay ⇒ trả nguyên nền', () {
      final background = 'This is a simple test sentence.';
      final result = buildMixed8020(
        background,
        'the and of to in',
        replace: true,
      );
      expect(result.text, background);
      expect(result.hasKeywords, isFalse);
    });

    test('các span nằm trong giới hạn và không chồng lấn', () {
      final result = buildMixed8020(
        'Đây là một câu nền dài đủ để thay thế nhiều từ trong câu này.',
        'reluctant eager willing ready',
        replace: true,
      );
      var cursor = 0;
      for (final span in result.keywords) {
        expect(span.start, greaterThanOrEqualTo(cursor));
        expect(span.end, lessThanOrEqualTo(result.text.length));
        expect(span.end, greaterThan(span.start));
        cursor = span.end;
      }
    });
  });
}

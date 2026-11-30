// test/mascot/mascot_tutor_test.dart
//
// MASCOT-007 — test gia sư thuần: khối giải thích có trích nguồn, quiz bốc
// từ + chấm SM-2 quality (chấm xong caller reviewWord ĐÚNG MỘT LẦN).

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/mascot_context_builder.dart';
import 'package:in4up/features/mascot/mascot_prompts.dart';
import 'package:in4up/features/mascot/mascot_tutor.dart';

void main() {
  group('MASCOT-007 khối gia sư giải thích', () {
    test('có từ + nguồn đang mở → block chứa trích dẫn nguồn', () {
      final block = buildMascotTutorExplainBlock(
        word: 'impermanence',
        meaningHint: 'sự vô thường',
        sentence: 'All conditioned things are impermanent.',
        sourceTitle: 'Dhammapada chapter 20',
      );
      expect(block, contains('impermanence'));
      expect(block, contains('All conditioned things are impermanent.'));
      expect(block, contains('Dhammapada chapter 20'));
    });

    test('không có nghĩa/câu/nguồn → vẫn tạo được block từ từ', () {
      final block = buildMascotTutorExplainBlock(word: 'anasava');
      expect(block, contains('anasava'));
      expect(block, isNot(contains('Nguồn đang mở')));
    });

    test('one-shot gia sư: persona nguyên vẹn + block + ngữ cảnh, đúng trần',
        () {
      final data = MascotContextData(
        surface: 'Đọc · Đọc',
        documentTitle: 'Kinh Medio',
        documentExcerpt: 'The five aggregates are subject to change. ' * 30,
        dueWordCount: 3,
        streakDays: 5,
      );
      final prompt = buildMascotDefaultSystemPrompt();
      final tutorBlock = buildMascotTutorExplainBlock(
        word: 'aggregate',
        sentence: 'The five aggregates are subject to change.',
        sourceTitle: 'Kinh Medio',
      );
      final oneShot = buildMascotTutorOneShotContext(
        data,
        systemPrompt: prompt,
        tutorBlock: tutorBlock,
      );
      expect(oneShot, contains('aggregate'));
      expect(oneShot, contains('[GIA SƯ'));
      expect(oneShot.startsWith(prompt.substring(0, 40)), isTrue,
          reason: 'persona phải đứng đầu nguyên vẹn');
      expect(oneShot.length, lessThanOrEqualTo(kMascotOneShotMaxChars));
    });

    test('block rỗng → trả one-shot chuẩn như P1', () {
      final data = MascotContextData(surface: 'Trang chủ');
      final prompt = buildMascotDefaultSystemPrompt();
      final standard = buildMascotOneShotContext(data, systemPrompt: prompt);
      final withEmpty = buildMascotTutorOneShotContext(
        data,
        systemPrompt: prompt,
        tutorBlock: '   ',
      );
      expect(withEmpty, standard);
    });
  });

  group('MASCOT-007 quiz từ đến hạn', () {
    final dueWords = [
      const MascotTutorWord(id: 'w1', word: 'mindfulness', meaning: 'chánh niệm'),
      const MascotTutorWord(id: 'w2', word: 'equanimity', meaning: 'tâm xả'),
      const MascotTutorWord(id: 'w3', word: 'concentration', meaning: 'thiền định'),
      const MascotTutorWord(id: 'w4', word: 'craving', meaning: 'khát ái'),
    ];

    test('bốc từ: đủ count, không vượt danh sách', () {
      expect(pickMascotQuizWords(dueWords, 3).length, 3);
      expect(pickMascotQuizWords(dueWords, 99).length, 4);
      expect(pickMascotQuizWords(dueWords, 0), isEmpty);
      expect(pickMascotQuizWords(const [], 3), isEmpty);
    });

    test('chấm: khớp nguyên nghĩa (không dấu) → đúng, quality 5', () {
      final grade = gradeMascotQuizAnswer('chánh niệm', 'Chánh Niệm!');
      expect(grade.correct, isTrue);
      expect(grade.quality, 5);
    });

    test('chấm: khớp một phần → đúng, quality 4', () {
      final grade = gradeMascotQuizAnswer('chánh niệm', 'chánh');
      expect(grade.correct, isTrue);
      expect(grade.quality, 4);
    });

    test('chấm: nghĩa chứa câu trả lời dài hơn → đúng quality 4', () {
      final grade = gradeMascotQuizAnswer('sự vô thường của các pháp',
          'vô thường của các');
      expect(grade.correct, isTrue);
      expect(grade.quality, 4);
    });

    test('không chấp nhận phủ định hay chuỗi con bên trong từ', () {
      for (final pair in [
        ('tốt', 'không tốt'),
        ('good', 'not good'),
        ('không tốt', 'tốt'),
        ('heart', 'art'),
      ]) {
        final grade = gradeMascotQuizAnswer(pair.$1, pair.$2);
        expect(grade.correct, isFalse, reason: '${pair.$1} / ${pair.$2}');
        expect(grade.quality, 1);
      }
    });

    test('giữ nguyên chữ ngoài Latin để chấm chính xác', () {
      for (final word in ['中文', '日本語', 'සිංහල', 'हिन्दी', 'မြန်မာ']) {
        final grade = gradeMascotQuizAnswer(word, word);
        expect(grade.correct, isTrue, reason: word);
        expect(grade.quality, 5);
      }
      expect(gradeMascotQuizAnswer('中文', '日文').correct, isFalse);
    });

    test('chấm: sai → quality 1', () {
      final grade = gradeMascotQuizAnswer('chánh niệm', 'sai bét rồi');
      expect(grade.correct, isFalse);
      expect(grade.quality, 1);
    });

    test('chấm: trả lời rỗng → quality 0', () {
      expect(gradeMascotQuizAnswer('chánh niệm', ''), 
          const MascotQuizGrade(correct: false, quality: 0));
      expect(gradeMascotQuizAnswer('chánh niệm', '   '), 
          const MascotQuizGrade(correct: false, quality: 0));
    });

    test('normalize bỏ dấu câu + khoảng trắng thừa', () {
      expect(normalizeMascotQuizAnswer('  Chánh  Niệm!  '), 'chanh niem');
    });

    test('mọi grade quality nằm trong khoảng SM-2 0–5', () {
      final answers = ['', 'chánh niệm', 'niem', 'zzz', 'chanh niem cua ta'];
      for (final a in answers) {
        final g = gradeMascotQuizAnswer('chánh niệm', a);
        expect(g.quality, inInclusiveRange(0, 5));
      }
    });
  });
}

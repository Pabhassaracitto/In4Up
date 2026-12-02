import 'package:flutter/material.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tipitaka/models/word_difficulty.dart';

void main() {
  group('normalizeTipitakaWord', () {
    test('strips trailing punctuation but keeps Pāli diacritics', () {
      expect(normalizeTipitakaWord('dhammā,'), 'dhammā');
      expect(normalizeTipitakaWord('dhammā.'), 'dhammā');
    });

    test('strips surrounding parentheses/quotes', () {
      expect(normalizeTipitakaWord('(Buddha)'), 'buddha');
      expect(normalizeTipitakaWord('“sutta”'), 'sutta');
    });

    test('lower-cases and is diacritic-sensitive', () {
      // dhammā and dhamma must NOT collapse — Pāli length marks are meaningful.
      expect(normalizeTipitakaWord('Dhammā'), 'dhammā');
      expect(normalizeTipitakaWord('Dhamma'), 'dhamma');
      expect(normalizeTipitakaWord('dhammā'), isNot(equals('dhamma')));
    });

    test('empty / punctuation-only tokens normalize to empty', () {
      expect(normalizeTipitakaWord('“'), isEmpty);
      expect(normalizeTipitakaWord(''), isEmpty);
    });

    test('is the shared key — identical to normalizeVocabKey', () {
      // TPI-LEARN-002: Tipiṭaka không còn khoá riêng; hai tên một hàm.
      expect(normalizeTipitakaWord('Cá.'), normalizeVocabKey('Cá.'));
      expect(normalizeTipitakaWord('ānāpānasati!'),
          normalizeVocabKey('ānāpānasati!'));
    });
  });

  group('DifficultyLevel (khuôn dùng chung — TPI-LEARN-002)', () {
    test('colors match the shared app palette (Đọc/wordlist/PDF/Web)', () {
      expect(
        DifficultyLevel.easy.color,
        const Color(0xFF4CAF50),
      );
      expect(
        DifficultyLevel.hard.color,
        const Color(0xFFF44336),
      );
      expect(
        DifficultyLevel.veryHard.color,
        const Color(0xFF9C27B0),
      );
      expect(
        DifficultyLevel.medium.color,
        isNot(equals(DifficultyLevel.easy.color)),
      );
    });

    test('labels are stable for i18n registration', () {
      expect(DifficultyLevel.easy.label, 'Dễ');
      expect(DifficultyLevel.medium.label, 'Trung bình');
      expect(DifficultyLevel.hard.label, 'Khó');
      expect(DifficultyLevel.veryHard.label, 'Rất khó');
    });
  });
}

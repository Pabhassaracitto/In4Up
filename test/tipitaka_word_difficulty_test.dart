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
  });

  group('TipitakaWordLevel', () {
    test('colors follow the easy→hard gradient', () {
      // Dễ = xanh dương, Khó = đỏ — đồng bộ với FSRS.
      expect(
        TipitakaWordLevel.easy.color,
        const Color(0xFF1E88E5),
      );
      expect(
        TipitakaWordLevel.hard.color,
        const Color(0xFFE53935),
      );
      expect(
        TipitakaWordLevel.none.color,
        isNot(equals(TipitakaWordLevel.easy.color)),
      );
    });

    test('labels are stable for i18n registration', () {
      expect(TipitakaWordLevel.easy.label, 'Dễ');
      expect(TipitakaWordLevel.medium.label, 'Trung bình');
      expect(TipitakaWordLevel.hard.label, 'Khó');
      expect(TipitakaWordLevel.none.label, 'Chưa đánh giá');
    });
  });
}

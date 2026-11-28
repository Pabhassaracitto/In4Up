// test/mascot/mascot_tour_help_test.dart
//
// MASCOT-008 — test tour registry + FAQ offline (thuần).

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/mascot_help_index.dart';
import 'package:in4up/features/mascot/mascot_tour_registry.dart';

void main() {
  group('MASCOT-008 tour registry', () {
    test('≥3 lộ trình + onboarding — mỗi tour đủ bước', () {
      expect(kMascotTours.length, greaterThanOrEqualTo(4));
      for (final tour in kMascotTours) {
        expect(tour.steps, isNotEmpty, reason: tour.id);
        expect(mascotTourById(tour.id), same(tour), reason: tour.id);
        for (final step in tour.steps) {
          expect(kMascotTourTargetKeys.contains(step.targetKey), isTrue,
              reason: '${tour.id}/${step.id}');
        }
      }
    });

    test('onboarding đúng 3 bước, bỏ qua được (mỗi bước có target riêng)', () {
      final ob = mascotTourById('onboarding');
      expect(ob, isNotNull);
      expect(ob!.steps.length, 3);
      final keys = ob.steps.map((s) => s.targetKey).toSet();
      expect(keys.length, 3);
    });

    test('kho bước dùng chung: không có bước nào nhắm key lạ', () {
      for (final step in kMascotTourStepCatalog) {
        expect(kMascotTourTargetKeys, contains(step.targetKey));
      }
    });

    test('tour id lạ → null (không crash)', () {
      expect(mascotTourById('tour_khong_ton_tai'), isNull);
    });
  });

  group('MASCOT-008 FAQ offline', () {
    test('hỏi "cách mở file" (có dấu) → khớp offline + có tour', () {
      final answer = matchMascotHelp('Cho mình hỏi cách mở file PDF?');
      expect(answer, isNotNull);
      expect(answer!.tour?.id, 'tour_read_create');
      expect(answer.answer, isNotEmpty);
    });

    test('hỏi "cách ôn từ" → khớp tour_review_garden', () {
      final answer = matchMascotHelp('ôn từ đến hạn thế nào');
      expect(answer!.tour?.id, 'tour_review_garden');
    });

    test('mẫu dài cụ thể thắng mẫu ngắn (ón từ vs sara)', () {
      // "on tu" và "sara" cùng chứa trong câu này — "on tu" dài hơn phải thắng.
      final answer = matchMascotHelp('sara on tu the nao');
      expect(answer!.question, 'Cách ôn từ đến hạn?');
    });

    test('câu ngoài FAQ → null để rớt LLM như thường', () {
      expect(matchMascotHelp('Kinh Medio kể về điều gì?'), isNull);
      expect(matchMascotHelp(''), isNull);
    });

    test('không dấu vẫn khớp (chuẩn hoá cùng mascotNormalizeCommand)', () {
      final answer = matchMascotHelp('cach on tu');
      expect(answer, isNotNull);
    });
  });
}

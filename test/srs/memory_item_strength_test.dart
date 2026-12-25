import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/memory_mode/models/memory_item.dart';
import 'package:in4up/screens/memory_mode/models/memory_stage.dart';

void main() {
  group('MemoryItem.strength', () {
    test('uses the exponential recency decay for old reviews', () {
      const reviewAgeHours = 7200;
      final item = MemoryItem(
        id: 'old-review',
        word: 'remember',
        stage: MemoryStage.bloom,
        correctCount: 50,
        totalReviews: 100,
        lastReviewedAt: DateTime.now().subtract(
          const Duration(hours: reviewAgeHours),
        ),
        createdAt: DateTime(2024),
      );

      // The integer-hour age is stable even if the assertion runs a few
      // seconds after construction.
      final expectedRecency = math.exp(
        -0.693 * reviewAgeHours / MemoryStage.bloom.reviewIntervalHours,
      );
      final expected = 1.0 * 0.4 + 0.5 * 0.3 + expectedRecency * 0.3;
      expect(item.strength, closeTo(expected, 1e-7));
    });

    test('seven half-lives do not rebound towards full strength', () {
      const halfLives = 7;
      final hours = MemoryStage.bloom.reviewIntervalHours * halfLives;
      final item = MemoryItem(
        id: 'seven-half-lives',
        word: 'decay',
        stage: MemoryStage.bloom,
        correctCount: 10,
        totalReviews: 10,
        lastReviewedAt: DateTime.now().subtract(Duration(hours: hours)),
        createdAt: DateTime(2024),
      );
      expect(item.strength, closeTo(0.702346, 0.0001));
    });

    test('returns zero when there are no reviews and no review timestamp', () {
      final item = MemoryItem(
        id: 'new',
        word: 'new',
        stage: MemoryStage.seed,
        createdAt: DateTime(2024),
      );

      expect(item.strength, 0);
    });
  });
}

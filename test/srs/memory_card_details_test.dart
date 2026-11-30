import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/memory_mode/models/memory_item.dart';
import 'package:in4up/screens/memory_mode/models/memory_stage.dart';

void main() {
  test('editing card text preserves scheduling and media', () {
    final created = DateTime(2025, 1, 1);
    final next = DateTime(2025, 2, 1);
    final original = MemoryItem(
      id: 'one', word: 'word', meaning: 'old', phonetic: '/old/',
      example: 'old example', imageUrl: 'image', stage: MemoryStage.seed,
      totalReviews: 7, correctCount: 4, easeFactor: 2.1,
      createdAt: created, nextReviewAt: next,
    );
    final edited = original.withDetails(meaning: 'new', phonetic: '', example: 'example');
    expect(edited.meaning, 'new');
    expect(edited.phonetic, '');
    expect(edited.example, 'example');
    expect(edited.id, original.id);
    expect(edited.word, original.word);
    expect(edited.imageUrl, original.imageUrl);
    expect(edited.totalReviews, original.totalReviews);
    expect(edited.correctCount, original.correctCount);
    expect(edited.easeFactor, original.easeFactor);
    expect(edited.createdAt, created);
    expect(edited.nextReviewAt, next);
  });
}

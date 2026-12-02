import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/memory_mode/models/garden_row_layout.dart';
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

  test('ADR-0069 D4: buildAdaptiveGardenRows preserves stage column caps regardless of sort order', () {
    MemoryItem makeItem(String id, MemoryStage stage) => MemoryItem(
          id: id,
          word: id,
          stage: stage,
          createdAt: DateTime(2026, 1, 1),
          nextReviewAt: DateTime(2099, 1, 1),
        );

    final mixed = [
      makeItem('apple', MemoryStage.bloom),
      makeItem('banana', MemoryStage.seed),
      makeItem('cherry', MemoryStage.sprout),
      makeItem('date', MemoryStage.tree),
      makeItem('elderberry', MemoryStage.bloom),
      makeItem('fig', MemoryStage.bloom),
      makeItem('grape', MemoryStage.bloom),
      makeItem('honeydew', MemoryStage.bloom),
    ];

    final rows = buildAdaptiveGardenRows(mixed);
    expect(rows.map((r) => r.map((i) => i.id).toList()).toList(), [
      ['apple'],
      ['banana'],
      ['cherry', 'date'],
      ['elderberry', 'fig', 'grape', 'honeydew'],
    ]);

    for (final row in rows) {
      for (final card in row) {
        expect(
          row.length,
          lessThanOrEqualTo(maxColumnsForStage(card.stage)),
          reason: '${card.id} (${card.stage}) must never exceed its stage column cap',
        );
      }
    }
  });

  test('ADR-0069 D4/D6: bloom font floor >= 12sp, textOpacity >= 0.88, and natural Vietnamese stage label', () {
    final mastered = MemoryItem(
      id: 'bloom-1',
      word: 'serenity',
      stage: MemoryStage.bloom,
      createdAt: DateTime(2026, 1, 1),
      nextReviewAt: DateTime(2099, 1, 1),
    );
    expect(mastered.getFontSize(16), greaterThanOrEqualTo(12.0));
    expect(MemoryStage.seed.label, 'Hạt giống');
    for (final stage in MemoryStage.values) {
      expect(stage.textOpacity, greaterThanOrEqualTo(0.88));
    }
  });
}

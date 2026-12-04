import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/tipitaka_source_anchor.dart';
import 'package:in4up/models/vocab_context.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/screens/memory_mode/models/garden_row_layout.dart';
import 'package:in4up/screens/memory_mode/models/memory_context_audio_logic.dart';
import 'package:in4up/screens/memory_mode/models/memory_item.dart';
import 'package:in4up/screens/memory_mode/models/memory_stage.dart';
import 'package:in4up/screens/memory_mode/models/memory_vocab_sync_logic.dart';
import 'package:in4up/screens/understand_mode/models/sentence_inspector_logic.dart';
import 'package:in4up/screens/understand_mode/models/understand_input_mode.dart';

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

  group('ADR-0069 D1 (P1.1) — VocabularyProvider ⇄ MemoryController sync & unified counts', () {
    test('buildMemoryItemFromWordEntry preserves metadata, dual media, and 3-axis SM-2 integrity', () {
      final now = DateTime(2026, 12, 2, 10, 0);
      final entry = WordEntry(
        id: 'w1',
        word: '  Mindfulness  ',
        meaning: ' Chánh niệm ',
        phonetic: '/ˈmaɪnd.fəl.nəs/',
        example: 'Practice mindfulness daily.',
        imageUrl: 'img/main.webp',
        imageUrl2: 'img/sub.webp',
        understand: 0.9,
        listen: 0.85,
        read: 0.88,
        contexts: [
          VocabContext(
            id: 'c1',
            sourceType: 'pdf',
            sourceName: 'Dhamma.pdf',
            surroundingText: 'Mindfulness brings clarity.',
            encounteredAt: now,
          ),
        ],
        topics: ['meditation'],
      );

      final planted = buildMemoryItemFromWordEntry(entry, now: now);
      expect(planted.word, 'Mindfulness');
      expect(planted.meaning, 'Chánh niệm');
      expect(planted.phonetic, '/ˈmaɪnd.fəl.nəs/');
      expect(planted.example, 'Practice mindfulness daily.');
      expect(planted.context, 'Mindfulness brings clarity.');
      expect(planted.imageUrl, 'img/main.webp');
      expect(planted.imageUrl2, 'img/sub.webp');
      expect(planted.sourceFile, 'Dhamma.pdf');
      expect(planted.stage, MemoryStage.bloom);
      expect(planted.tags, contains('meditation'));

      // Quy tắc vàng #2: 3 trục SM-2 gốc của WordEntry không bị biến đổi.
      expect(entry.understand, 0.9);
      expect(entry.listen, 0.85);
      expect(entry.read, 0.88);
    });

    test('syncMemoryItemWithWordEntry enriches missing fields non-destructively and is idempotent', () {
      final now = DateTime(2026, 12, 2, 12, 0);
      final existing = MemoryItem(
        id: 'm1',
        word: 'equanimity',
        meaning: 'Xả (ghi chú riêng)',
        stage: MemoryStage.tree,
        createdAt: DateTime(2026, 11, 1),
        nextReviewAt: DateTime(2026, 12, 10),
      );
      final entry = WordEntry(
        id: 'w2',
        word: 'Equanimity',
        meaning: 'Bình tâm',
        phonetic: '/ˌiː.kwəˈnɪm.ə.ti/',
        example: 'Maintain equanimity.',
      );

      final firstSync = syncMemoryItemWithWordEntry(existing, entry, now: now);
      expect(firstSync, isNotNull);
      // Giữ nguyên nghĩa riêng của người dùng, chỉ điền IPA & ví dụ còn trống.
      expect(firstSync!.meaning, 'Xả (ghi chú riêng)');
      expect(firstSync.phonetic, '/ˌiː.kwəˈnɪm.ə.ti/');
      expect(firstSync.example, 'Maintain equanimity.');
      expect(firstSync.stage, MemoryStage.tree);
      expect(firstSync.nextReviewAt, DateTime(2026, 12, 10));

      // Lần đồng bộ thứ hai trả về null (idempotent — không gây vòng lặp rebuild).
      final secondSync = syncMemoryItemWithWordEntry(firstSync, entry, now: now);
      expect(secondSync, isNull);
    });

    test('computeUnifiedRememberCounts deduplicates shared words and honors most recent review', () {
      final now = DateTime(2026, 12, 2, 12, 0);

      // 1. Từ mới lưu ở cả 2 kho (chưa ôn lần nào) -> tính đúng 1 từ đến hạn, không nhân đôi.
      final sharedNewEntry = WordEntry(
        id: 'e1',
        word: 'compassion',
        meaning: 'bi mẫn',
      );
      final sharedNewItem = buildMemoryItemFromWordEntry(
        sharedNewEntry,
        now: now.subtract(const Duration(minutes: 5)),
      );

      // 2. Từ đã vừa được ôn ở Vườn Nhớ (nextReviewAt ở tương lai) -> không còn báo đến hạn ảo.
      final reviewedInGardenEntry = WordEntry(
        id: 'e2',
        word: 'wisdom',
        meaning: 'trí tuệ',
      );
      final reviewedInGardenItem = MemoryItem(
        id: 'm2',
        word: 'WISDOM',
        meaning: 'trí tuệ',
        totalReviews: 1,
        correctCount: 1,
        createdAt: now.subtract(const Duration(days: 1)),
        lastReviewedAt: now.subtract(const Duration(minutes: 1)),
        nextReviewAt: now.add(const Duration(days: 3)),
      );

      // 3. Từ chỉ có ở Vườn Nhớ và đang đến hạn.
      final gardenOnlyDue = MemoryItem(
        id: 'm3',
        word: 'patience',
        meaning: 'kham nhẫn',
        createdAt: now.subtract(const Duration(days: 2)),
        nextReviewAt: now.subtract(const Duration(hours: 1)),
      );

      final counts = computeUnifiedRememberCounts(
        vocabWords: [sharedNewEntry, reviewedInGardenEntry],
        memoryItems: [sharedNewItem, reviewedInGardenItem, gardenOnlyDue],
        now: now,
      );

      expect(counts.totalWords, 3);
      expect(counts.dueCount, 2); // compassion + patience (wisdom đã vừa ôn)
    });
  });

  group('ADR-0069 D4 (P1.3) — UnderstandInputMode multimodal resolver', () {
    test('resolves empty, audioOnly, textOnly, and synced modes cleanly', () {
      expect(
        resolveUnderstandInputMode(hasAudio: false, hasText: false),
        UnderstandInputMode.empty,
      );
      expect(
        resolveUnderstandInputMode(hasAudio: true, hasText: false),
        UnderstandInputMode.audioOnly,
      );
      expect(
        resolveUnderstandInputMode(hasAudio: false, hasText: true),
        UnderstandInputMode.textOnly,
      );
      expect(
        resolveUnderstandInputMode(hasAudio: true, hasText: true),
        UnderstandInputMode.synced,
      );

      final sentences = buildUnderstandPlainSentences(
        rawLines: ['  First line. ', '', '   ', 'Second line.'],
        translations: ['Dòng một.', null, '', '  Dòng hai.  '],
      );
      expect(sentences.length, 2);
      expect(sentences[0].sourceIndex, 0);
      expect(sentences[0].text, 'First line.');
      expect(sentences[0].translation, 'Dòng một.');
      expect(sentences[1].sourceIndex, 3);
      expect(sentences[1].text, 'Second line.');
      expect(sentences[1].translation, 'Dòng hai.');
    });
  });

  group('ADR-0069 D3/D5 (P2.1 & P2.2) — Sentence Inspector & Native Audio Clip logic', () {
    test('tokenizeInspectableWords and computeSentenceClipRange preserve exact offsets and LRC bounds', () {
      const sentence = "Don't lose mindfulness, chánh niệm!";
      final spans = tokenizeInspectableWords(sentence);
      expect(spans.map((s) => s.surface).toList(), [
        "Don't",
        'lose',
        'mindfulness',
        'chánh',
        'niệm',
      ]);
      for (final s in spans) {
        expect(sentence.substring(s.startOffset, s.endOffset), s.surface);
      }

      final range = computeSentenceClipRange(
        timestamps: const [
          Duration(seconds: 5),
          Duration(seconds: 11),
        ],
        index: 0,
      );
      expect(range.start, const Duration(seconds: 5));
      expect(range.end, const Duration(seconds: 11));
    });

    test('VocabContext.fromAudioClip, resolveMemoryAudioClip, BCP-47 & Golden Rule #3 source descriptors', () {
      final now = DateTime(2026, 12, 2, 16, 0);
      final clipCtx = VocabContext.fromAudioClip(
        audioPath: '/audio/retreat.mp3',
        sourceTitle: 'Retreat Talk',
        start: const Duration(seconds: 12),
        end: const Duration(seconds: 17),
        surroundingText: 'Serenity arises in silence.',
        lineIndex: 4,
      );
      final roundTrip = VocabContext.fromJson(clipCtx.toJson());
      expect(roundTrip.hasAudioClip, isTrue);
      expect(roundTrip.audioStartDuration, const Duration(seconds: 12));
      expect(roundTrip.audioEndDuration, const Duration(seconds: 17));

      final entry = WordEntry(
        id: 'w-p2',
        word: 'serenity',
        meaning: 'Sự thanh tịnh',
        language: 'ja',
        contexts: [roundTrip],
        tipitakaAnchors: const [
          TipitakaSourceAnchor(
            sourceDatabaseId: 'db1',
            bookId: 1,
            bookCode: 'dn1',
            segmentId: 10,
            reference: 'DN 1',
            paragraphNo: 10,
            startOffset: 0,
            endOffset: 8,
            selectedText: 'serenity',
          ),
        ],
      );

      final planted = buildMemoryItemFromWordEntry(entry, now: now);
      expect(planted.hasAudioClip, isTrue);
      expect(planted.audioStart, const Duration(seconds: 12));
      expect(planted.audioEnd, const Duration(seconds: 17));

      final resolvedClip = resolveMemoryAudioClip(planted, entry: entry);
      expect(resolvedClip?.formattedRange, '00:12 – 00:17');
      expect(resolveBcp47LanguageTag(entry.language), 'ja-JP');

      final sourceDesc = resolveMemorySourceDescriptor(planted, entry: entry);
      expect(sourceDesc?.kind, MemorySourceKind.audioClip);
      expect(sourceDesc?.actionLabel, 'Mở đoạn nghe');
    });
  });
}

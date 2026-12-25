// lib/screens/memory_mode/models/memory_vocab_sync_logic.dart
//
// ADR-0069 (D1) · PLAN-063 (P1.1 — REMEMBER-SYNC-P1):
// Cầu đồng bộ phi phá hủy (idempotent, non-destructive) giữa VocabularyProvider
// (WordEntry — 3 trục SM-2 độc lập Hiểu · Nghe · Đọc theo Quy tắc vàng #2)
// và MemoryController (MemoryItem — Vườn Nhớ).
//
// Tách thuần logic dữ liệu (không phụ thuộc plugin/storage) để unit test trực tiếp.

import '../../../models/vocab_context.dart';
import '../../../models/word_entry.dart';
import 'memory_item.dart';
import 'memory_stage.dart';

/// Khóa chuẩn hóa để đối sánh từ/cụm giữa hai kho (không phân biệt hoa thường,
/// giữ khoảng trắng đơn giữa các từ để không trộn lẫn cụm từ nhiều từ; đặt tên
/// riêng để không đụng `normalizeVocabKey` đơn-token của `in4up_core`).
String normalizeRememberEntryKey(String raw) =>
    raw.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// Thống kê hợp nhất không trùng lặp giữa [VocabularyProvider] và [MemoryController].
class RememberUnifiedCounts {
  final int totalWords;
  final int dueCount;

  const RememberUnifiedCounts({
    required this.totalWords,
    required this.dueCount,
  });
}

/// Ánh xạ vùng thành thạo 3 chiều của [WordEntry] sang giai đoạn cây trong Vườn Nhớ.
/// Không sửa đổi 3 trục SM-2 gốc của [WordEntry].
MemoryStage mapZoneToMemoryStage(
  MasteryZone zone, {
  required int totalReviews,
}) {
  switch (zone) {
    case MasteryZone.mastered:
      return MemoryStage.bloom;
    case MasteryZone.understandListen:
    case MasteryZone.understandRead:
    case MasteryZone.listenRead:
      return totalReviews >= 6 ? MemoryStage.bud : MemoryStage.branch;
    case MasteryZone.understandOnly:
    case MasteryZone.listenOnly:
    case MasteryZone.readOnly:
      return totalReviews >= 3 ? MemoryStage.tree : MemoryStage.sprout;
    case MasteryZone.blindSpot:
      return totalReviews > 0 ? MemoryStage.sprout : MemoryStage.seed;
  }
}

/// Khởi tạo [MemoryItem] từ [WordEntry] khi gieo mầm tự động vào Vườn Nhớ.
MemoryItem buildMemoryItemFromWordEntry(
  WordEntry entry, {
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  final latestCtx = entry.latestContext;
  final firstContext = latestCtx?.surroundingText.trim();
  final sourceName = latestCtx?.sourceName?.trim();
  final audioCtx = _latestAudioContext(entry);
  final mergedTags = <String>{
    ...entry.tags.map((t) => t.trim()).where((t) => t.isNotEmpty),
    ...entry.topics.map((t) => t.trim()).where((t) => t.isNotEmpty),
  }.toList();

  final hasReviewed = entry.totalReviews > 0;
  final nextReviewAt = entry.isDue
      ? clock
      : (entry.nextReview ?? clock.add(const Duration(hours: 24)));

  return MemoryItem(
    id: 'vocab_${entry.id}',
    word: entry.word.trim(),
    meaning: entry.meaning.trim().isEmpty ? null : entry.meaning.trim(),
    phonetic: (entry.phonetic ?? '').trim().isEmpty
        ? null
        : entry.phonetic!.trim(),
    example: (entry.example ?? '').trim().isEmpty
        ? null
        : entry.example!.trim(),
    context: (firstContext == null || firstContext.isEmpty)
        ? null
        : firstContext,
    imageUrl: (entry.imageUrl ?? '').trim().isEmpty
        ? null
        : entry.imageUrl!.trim(),
    imageUrl2: (entry.imageUrl2 ?? '').trim().isEmpty
        ? null
        : entry.imageUrl2!.trim(),
    audioPath: audioCtx?.resolvedAudioPath,
    audioStart: audioCtx?.audioStartDuration,
    audioEnd: audioCtx?.audioEndDuration,
    stage: mapZoneToMemoryStage(entry.zone, totalReviews: entry.totalReviews),
    correctCount: entry.correctReviews,
    totalReviews: entry.totalReviews,
    incorrectCount: (entry.totalReviews - entry.correctReviews).clamp(0, 999999),
    easeFactor: entry.easeFactor.clamp(1.3, 3.0),
    createdAt: entry.createdAt,
    lastReviewedAt: hasReviewed ? entry.lastReviewed : null,
    nextReviewAt: nextReviewAt,
    wordType: entry.vocabType.name,
    sourceFile: (sourceName == null || sourceName.isEmpty) ? null : sourceName,
    // THU-30 (MEMORY-REVIEW-AUDIT-001, quan sát 1): context PDF mang
    // `pageIndexHint` (0-based) chứ không có `lineIndexHint`, nên trước đây
    // MemoryItem gieo từ wordlist PDF bị mất thông tin trang — fallback
    // «Mở PDF» không còn đích trang khi không khớp được WordEntry lúc ôn.
    // Chỉ bổ sung khi trống (non-destructive), không bịa vị trí khi thiếu.
    sourceLine: audioCtx?.lineIndexHint ??
        latestCtx?.lineIndexHint ??
        latestCtx?.pageIndexHint,
    tags: mergedTags,
  );
}

VocabContext? _latestAudioContext(WordEntry entry) {
  if (entry.contexts.isEmpty) return null;
  final sorted = List<VocabContext>.from(entry.contexts)
    ..sort((a, b) => b.encounteredAt.compareTo(a.encounteredAt));
  for (final ctx in sorted) {
    if (ctx.hasAudioClip) return ctx;
  }
  return null;
}

/// Bổ sung metadata còn trống và đồng bộ lịch ôn mới hơn từ [WordEntry] sang
/// [MemoryItem] hiện có. Trả về `null` nếu không có bất kỳ thay đổi nào (idempotent).
MemoryItem? syncMemoryItemWithWordEntry(
  MemoryItem existing,
  WordEntry entry, {
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();

  String? pickNonEmpty(String? current, String? incoming) {
    final c = (current ?? '').trim();
    if (c.isNotEmpty) return current;
    final i = (incoming ?? '').trim();
    return i.isEmpty ? current : i;
  }

  final latestCtx = entry.latestContext;
  final firstContext = latestCtx?.surroundingText.trim();
  final audioCtx = _latestAudioContext(entry);
  final nextMeaning = pickNonEmpty(existing.meaning, entry.meaning);
  final nextPhonetic = pickNonEmpty(existing.phonetic, entry.phonetic);
  final nextExample = pickNonEmpty(existing.example, entry.example);
  final nextContext = pickNonEmpty(existing.context, firstContext);
  final nextImage1 = pickNonEmpty(existing.imageUrl, entry.imageUrl);
  final nextImage2 = pickNonEmpty(existing.imageUrl2, entry.imageUrl2);
  final fillAudio = !existing.hasAudioClip && audioCtx != null;
  final nextAudioPath =
      fillAudio ? audioCtx.resolvedAudioPath : existing.audioPath;
  final nextAudioStart =
      fillAudio ? audioCtx.audioStartDuration : existing.audioStart;
  final nextAudioEnd =
      fillAudio ? audioCtx.audioEndDuration : existing.audioEnd;
  final nextSourceFile =
      pickNonEmpty(existing.sourceFile, latestCtx?.sourceName);
  // THU-30 (MEMORY-REVIEW-AUDIT-001, quan sát 1): bổ sung `pageIndexHint`
  // của context PDF vào chuỗi dự phòng — context PDF không có `lineIndexHint`
  // nên trước đây MemoryItem hợp nhất giữ `sourceLine: null` dù biết trang.
  final nextSourceLine = existing.sourceLine ??
      audioCtx?.lineIndexHint ??
      latestCtx?.lineIndexHint ??
      latestCtx?.pageIndexHint;

  var nextStage = existing.stage;
  var nextLastReviewed = existing.lastReviewedAt;
  var nextDueAt = existing.nextReviewAt;
  var nextTotalReviews = existing.totalReviews;
  var nextCorrect = existing.correctCount;

  // Nếu người học vừa ôn từ này trong ReviewTab (3 chiều SM-2) mới hơn lần ôn
  // gần nhất ở Vườn Nhớ, đồng bộ mốc hẹn ôn để không bắt ôn lặp ngay lập tức.
  final entryReviewed = entry.totalReviews > 0 ? entry.lastReviewed : null;
  final entryIsNewer = entryReviewed != null &&
      (existing.lastReviewedAt == null ||
          entryReviewed.isAfter(existing.lastReviewedAt!));
  if (entryIsNewer) {
    nextLastReviewed = entryReviewed;
    nextDueAt = entry.isDue
        ? clock
        : (entry.nextReview ?? clock.add(const Duration(hours: 24)));
    final mappedStage = mapZoneToMemoryStage(
      entry.zone,
      totalReviews: entry.totalReviews,
    );
    if (mappedStage.index > nextStage.index) {
      nextStage = mappedStage;
    }
    if (entry.totalReviews > nextTotalReviews) {
      nextTotalReviews = entry.totalReviews;
      nextCorrect = entry.correctReviews;
    }
  }

  final metadataChanged = nextMeaning != existing.meaning ||
      nextPhonetic != existing.phonetic ||
      nextExample != existing.example ||
      nextContext != existing.context ||
      nextImage1 != existing.imageUrl ||
      nextImage2 != existing.imageUrl2 ||
      nextAudioPath != existing.audioPath ||
      nextAudioStart != existing.audioStart ||
      nextAudioEnd != existing.audioEnd ||
      nextSourceFile != existing.sourceFile ||
      nextSourceLine != existing.sourceLine;

  final scheduleChanged = nextStage != existing.stage ||
      nextLastReviewed != existing.lastReviewedAt ||
      nextDueAt != existing.nextReviewAt ||
      nextTotalReviews != existing.totalReviews ||
      nextCorrect != existing.correctCount;

  if (!metadataChanged && !scheduleChanged) {
    return null;
  }

  return MemoryItem(
    id: existing.id,
    word: existing.word,
    meaning: nextMeaning,
    phonetic: nextPhonetic,
    example: nextExample,
    context: nextContext,
    imageUrl: nextImage1,
    imageUrl2: nextImage2,
    audioPath: nextAudioPath,
    audioStart: nextAudioStart,
    audioEnd: nextAudioEnd,
    stage: nextStage,
    correctCount: nextCorrect,
    totalReviews: nextTotalReviews,
    incorrectCount: existing.incorrectCount,
    easeFactor: existing.easeFactor,
    createdAt: existing.createdAt,
    lastReviewedAt: nextLastReviewed,
    nextReviewAt: nextDueAt,
    wordType: existing.wordType,
    cefrLevel: existing.cefrLevel,
    sourceFile: nextSourceFile,
    sourceLine: nextSourceLine,
    tags: existing.tags,
  );
}

/// Tính một nguồn sự thật duy nhất cho `totalWords` và `dueCount` trên Tab Nhớ:
/// - Gộp theo khóa từ chuẩn hóa (không đếm trùng một từ có ở cả hai kho).
/// - Với từ có ở cả hai kho, kho nào có `lastReviewedAt` mới hơn phản ánh
///   trạng thái vừa ôn tập gần nhất của người học.
RememberUnifiedCounts computeUnifiedRememberCounts({
  required Iterable<WordEntry> vocabWords,
  required Iterable<MemoryItem> memoryItems,
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  final vocabByKey = <String, WordEntry>{};
  for (final entry in vocabWords) {
    final key = normalizeRememberEntryKey(entry.word);
    if (key.isEmpty) continue;
    vocabByKey.putIfAbsent(key, () => entry);
  }

  final memoryByKey = <String, MemoryItem>{};
  for (final item in memoryItems) {
    final key = normalizeRememberEntryKey(item.word);
    if (key.isEmpty) continue;
    memoryByKey.putIfAbsent(key, () => item);
  }

  final allKeys = <String>{...vocabByKey.keys, ...memoryByKey.keys};
  var dueCount = 0;

  bool isMemoryItemDueAt(MemoryItem item) {
    final dueAt = item.nextReviewAt;
    if (dueAt == null) return true;
    return clock.isAfter(dueAt);
  }

  for (final key in allKeys) {
    final entry = vocabByKey[key];
    final item = memoryByKey[key];

    if (entry != null && item == null) {
      if (entry.isDue) dueCount++;
      continue;
    }
    if (item != null && entry == null) {
      if (isMemoryItemDueAt(item)) dueCount++;
      continue;
    }
    if (entry != null && item != null) {
      if (entry.isRetiredFromWidget) continue;
      final entryReviewedAt = entry.totalReviews > 0 ? entry.lastReviewed : null;
      final itemReviewedAt = item.totalReviews > 0 ? item.lastReviewedAt : null;

      if (itemReviewedAt != null &&
          (entryReviewedAt == null || itemReviewedAt.isAfter(entryReviewedAt))) {
        if (isMemoryItemDueAt(item)) dueCount++;
      } else if (entryReviewedAt != null &&
          (itemReviewedAt == null || entryReviewedAt.isAfter(itemReviewedAt))) {
        if (entry.isDue) dueCount++;
      } else {
        if (entry.isDue && isMemoryItemDueAt(item)) dueCount++;
      }
    }
  }

  return RememberUnifiedCounts(
    totalWords: allKeys.length,
    dueCount: dueCount,
  );
}

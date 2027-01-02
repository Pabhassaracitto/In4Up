// VOCAB-TOPIC-REVIEW-001 (THƯ-34) — phạm vi chủ đề của hàng ôn.
//
// Thuần dữ liệu (không UI, không storage). MỘT phạm vi dùng chung cho Ôn tập
// SM-2 (`ReviewTab`) và Vườn Nhớ; không phải bộ lọc hiển thị của WordList
// (`VocabularyProvider.filterTopic`), nên xem danh sách không làm đổi hàng ôn.

import 'word_entry.dart';

/// Tất cả chủ đề, hoặc một tập chủ đề được chọn (từ thuộc ÍT NHẤT một).
///
/// So khớp nguyên văn, giống bộ lọc của WordList: «Pali» và «pali» vẫn là hai
/// chủ đề. Gộp chủ đề trùng là việc riêng, không làm ngầm ở đây.
class ReviewTopicScope {
  const ReviewTopicScope.all() : topics = const <String>{};

  ReviewTopicScope.of(Iterable<String> topics)
      : topics = Set.unmodifiable(topics.where((t) => t.isNotEmpty));

  /// Rỗng = tất cả chủ đề (kể cả từ chưa gắn chủ đề).
  final Set<String> topics;

  bool get isAll => topics.isEmpty;

  bool includes(WordEntry entry) =>
      isAll || entry.topics.any(topics.contains);

  /// Bật/tắt một chủ đề; bỏ chọn chủ đề cuối cùng thì trở về tất cả.
  ReviewTopicScope toggled(String topic) => ReviewTopicScope.of(
        topics.contains(topic)
            ? topics.where((t) => t != topic)
            : [...topics, topic],
      );
}

/// Một thẻ trong hàng ôn SM-2: một từ × một kỹ năng.
class ReviewQueueItem {
  const ReviewQueueItem({required this.word, required this.skill});

  final WordEntry word;
  final Skill skill;
}

/// Các thẻ đến hạn trong [scope], thẻ trễ nhất trước. Lọc chủ đề TRƯỚC khi cắt
/// [limit], nên thẻ ngoài phạm vi không chiếm chỗ của thẻ được chọn.
List<ReviewQueueItem> buildReviewQueue(
  Iterable<WordEntry> words, {
  Skill? skill,
  ReviewTopicScope scope = const ReviewTopicScope.all(),
  int limit = 20,
}) {
  final items = [
    for (final word in words)
      if (scope.includes(word))
        for (final s in word.dueSkills)
          if (skill == null || s == skill) ReviewQueueItem(word: word, skill: s),
  ]..sort((a, b) => a.word
      .skillDaysUntilDue(a.skill)
      .compareTo(b.word.skillDaysUntilDue(b.skill)));
  return items.take(limit).toList();
}

/// Số thẻ đến hạn trong [scope] (không cắt theo giới hạn phiên).
int countDueReviews(
  Iterable<WordEntry> words, {
  Skill? skill,
  ReviewTopicScope scope = const ReviewTopicScope.all(),
}) =>
    words.where(scope.includes).fold(
        0,
        (sum, w) =>
            sum +
            (skill == null ? w.dueSkills.length : (w.isSkillDue(skill) ? 1 : 0)));

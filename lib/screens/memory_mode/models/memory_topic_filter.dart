// VOCAB-TOPIC-REVIEW-001 (THƯ-34) — lọc thẻ Vườn Nhớ theo chủ đề của WordList.

import '../../../models/review_topic_scope.dart';
import '../../../models/word_entry.dart';
import 'memory_item.dart';

/// Trả về hàm kiểm một thẻ có thuộc [scope] hay không.
///
/// Chủ đề đọc từ [WordEntry.topics] hiện tại, KHÔNG từ `MemoryItem.tags`: tags
/// chỉ chụp lúc gieo mầm, trộn cả tag khác và không cập nhật khi sửa chủ đề.
///
/// Thẻ được đối chiếu với đúng từ mà kết quả chấm sẽ ghi về (id `vocab_…`
/// trước, rồi mới tới mặt chữ — như `applyMemoryReviewOutcome`), nên hai từ
/// cùng mặt chữ khác ngôn ngữ không làm đổi tiến độ của từ ngoài phạm vi.
/// Thẻ không có trong WordList thì không có chủ đề: chỉ hiện khi ôn tất cả.
bool Function(MemoryItem) memoryTopicFilter(
  Iterable<WordEntry> words,
  ReviewTopicScope scope,
) {
  if (scope.isAll) return (_) => true;

  final byId = <String, WordEntry>{};
  final byText = <String, List<WordEntry>>{};
  for (final word in words) {
    byId.putIfAbsent('vocab_${word.id}', () => word);
    byText.putIfAbsent(_textKey(word.word), () => []).add(word);
  }
  return (item) {
    final linked = byId[item.id];
    if (linked != null) return scope.includes(linked);
    return byText[_textKey(item.word)]?.any(scope.includes) ?? false;
  };
}

String _textKey(String text) => text.trim().toLowerCase();

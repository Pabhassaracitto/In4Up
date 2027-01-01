// VOCAB-TOPIC-MANAGE-001 (THƯ-54) — quản lý XÓA / GỘP chủ đề Wordlist an toàn.
//
// Service THUẦN DỮ LIỆU (không Flutter widget, không Hive): lập kế hoạch xem
// trước và tínhdiff chỉ trên `WordEntry.topics` + metadata chủ đề. Không đụng
// từ, nghĩa, ví dụ, ảnh, ngữ cảnh, ngôn ngữ, thời gian học hay lịch sử SM-2.
//
// Nguyên tắc an toàn:
//   * So khớp CHÍNH XÁC từng ký tự — không fold hoa/thường, không chuẩn hoá
//     Unicode, không tự gộp tên gần giống hay hai ngôn ngữ.
//   * Xoá = gỡ đúng nhãn nguồn, giữ nguyên thứ tự các nhãn còn lại.
//   * Gộp = thay nhãn nguồn bằng nhãn đích TẠI VỊ TRÍ CỦA NGUỒN; nếu từ đã
//     có đích thì bỏ nguồn, không tạo trùng. Chủ đề chính (`topic` =
//     `topics.first`) vì thế giữ được vị trí sớm nhất trong cặp {nguồn, đích}.
//   * Nhãn rỗng bị bỏ qua; từ đa chủ đề / đa ngôn ngữ không bị ảnh hưởng
//     ngoài đúng nhãn được chọn.
//   * Kế hoạch + journal before/after là nền tảng để provider ghi theo lô,
//     rollback khi lỗi giữa lô, phục hồi sau kill/restart và hoàn tác bền vững.

import '../../models/review_topic_scope.dart';
import '../../models/word_entry.dart';

enum TopicOperationKind { delete, merge }

enum TopicPlanFailure { emptySource, emptyTarget, sameName, sourceMissing }

enum TopicMutationFailure { plan, stale, write, rollbackIncomplete }

class TopicPlanException implements Exception {
  const TopicPlanException(this.failure);

  final TopicPlanFailure failure;

  @override
  String toString() => 'TopicPlanException($failure)';
}

class TopicWriteException implements Exception {
  const TopicWriteException(this.detail);

  final String detail;

  @override
  String toString() => 'TopicWriteException($detail)';
}

/// Thay đổi nhãn của ĐÚNG MỘT từ — dùng cho xem trước và cho journal.
class TopicWordChange {
  const TopicWordChange({
    required this.wordId,
    required this.word,
    required this.language,
    required this.before,
    required this.after,
  });

  final String wordId;
  final String word;
  final String language;
  final List<String> before;
  final List<String> after;

  Map<String, dynamic> toJson() => {
        'wordId': wordId,
        'word': word,
        'language': language,
        'before': before,
        'after': after,
      };

  factory TopicWordChange.fromJson(Map<String, dynamic> json) =>
      TopicWordChange(
        wordId: json['wordId'] as String,
        word: json['word'] as String? ?? '',
        language: json['language'] as String? ?? '',
        before: (json['before'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
        after: (json['after'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}

/// Tác động ngoài nhãn trên từ: metadata, bộ lọc phiên, phạm vi ôn phiên.
class TopicChangeImpact {
  const TopicChangeImpact({
    required this.customTopicsBefore,
    required this.customTopicsAfter,
    required this.filterTopicBefore,
    required this.filterTopicAfter,
    required this.scopeBefore,
    required this.scopeAfter,
    required this.scopeBecomesAll,
  });

  final Set<String> customTopicsBefore;
  final Set<String> customTopicsAfter;
  final String? filterTopicBefore;
  final String? filterTopicAfter;
  final ReviewTopicScope scopeBefore;
  final ReviewTopicScope scopeAfter;
  final bool scopeBecomesAll;

  bool get scopeChanged =>
      !_sameStringSet(scopeBefore.topics, scopeAfter.topics);

  Map<String, dynamic> toJson() => {
        'customTopicsBefore': customTopicsBefore.toList()..sort(),
        'customTopicsAfter': customTopicsAfter.toList()..sort(),
        'filterTopicBefore': filterTopicBefore,
        'filterTopicAfter': filterTopicAfter,
        'scopeBefore': scopeBefore.topics.toList()..sort(),
        'scopeAfter': scopeAfter.topics.toList()..sort(),
        'scopeBecomesAll': scopeBecomesAll,
      };

  factory TopicChangeImpact.fromJson(Map<String, dynamic> json) =>
      TopicChangeImpact(
        customTopicsBefore: (json['customTopicsBefore'] as List? ?? const [])
            .map((e) => e.toString())
            .toSet(),
        customTopicsAfter: (json['customTopicsAfter'] as List? ?? const [])
            .map((e) => e.toString())
            .toSet(),
        filterTopicBefore: json['filterTopicBefore'] as String?,
        filterTopicAfter: json['filterTopicAfter'] as String?,
        scopeBefore: ReviewTopicScope.of(
            (json['scopeBefore'] as List? ?? const []).map((e) => e.toString())),
        scopeAfter: ReviewTopicScope.of(
            (json['scopeAfter'] as List? ?? const []).map((e) => e.toString())),
        scopeBecomesAll: json['scopeBecomesAll'] as bool? ?? false,
      );
}

class TopicChangePlan {
  const TopicChangePlan({
    required this.kind,
    required this.source,
    required this.target,
    required this.targetIsNew,
    required this.changes,
    required this.impact,
  });

  final TopicOperationKind kind;
  final String source;
  final String? target;
  final bool targetIsNew;
  final List<TopicWordChange> changes;
  final TopicChangeImpact impact;

  int get affectedWordCount => changes.length;

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'source': source,
        'target': target,
        'targetIsNew': targetIsNew,
        'changes': changes.map((c) => c.toJson()).toList(),
        'impact': impact.toJson(),
      };

  factory TopicChangePlan.fromJson(Map<String, dynamic> json) =>
      TopicChangePlan(
        kind: TopicOperationKind.values.firstWhere(
          (k) => k.name == json['kind'],
          orElse: () => TopicOperationKind.delete,
        ),
        source: json['source'] as String,
        target: json['target'] as String?,
        targetIsNew: json['targetIsNew'] as bool? ?? false,
        changes: (json['changes'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => TopicWordChange.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        impact: TopicChangeImpact.fromJson(
            Map<String, dynamic>.from(json['impact'] as Map? ?? const {})),
      );
}

/// Bản ghi bền vững trong box `vocab_topic_ops_v1`.
///
/// Vòng đời: `pending` (đã ghi ý định trước khi đụng dữ liệu) → `applied`
/// (mọi lượt ghi từ + metadata thành công) → `rolledBack` (hoàn tác / phục hồi
/// sau lỗi hoặc kill). `failed` = rollback cũng chưa xong, sẽ được thử lại
/// khi khởi động lại (fail-closed).
class TopicOperationJournal {
  const TopicOperationJournal({
    required this.id,
    required this.plan,
    required this.status,
    required this.createdAt,
    this.appliedAt,
  });

  static const String statusPending = 'pending';
  static const String statusApplied = 'applied';
  static const String statusRolledBack = 'rolledBack';
  static const String statusFailed = 'failed';

  /// Ý định HOÀN TÁC đã ghi bền trước khi đụng dữ liệu (phản hồi HUB
  /// 2026-12-31): kill giữa undo để lại `undoing` — khởi động lại sẽ TIẾP
  /// TỤC hoàn tác idempotent (từng từ ở before ⇒ bỏ qua; ở after ⇒ trả về
  /// before; lệch cả hai ⇒ giữ `undoing` để thử lại), thay vì bỏ lô nửa
  /// vời như khi chỉ phục hồi `pending`/`failed`.
  static const String statusUndoing = 'undoing';

  final String id;
  final TopicChangePlan plan;
  final String status;
  final DateTime createdAt;
  final DateTime? appliedAt;

  TopicOperationJournal copyWith({
    String? status,
    DateTime? appliedAt,
  }) =>
      TopicOperationJournal(
        id: id,
        plan: plan,
        status: status ?? this.status,
        createdAt: createdAt,
        appliedAt: appliedAt ?? this.appliedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'plan': plan.toJson(),
        'status': status,
        'createdAt': createdAt.toIso8601String(),
        if (appliedAt != null) 'appliedAt': appliedAt!.toIso8601String(),
      };

  factory TopicOperationJournal.fromJson(Map<String, dynamic> json) =>
      TopicOperationJournal(
        id: json['id'] as String,
        plan: TopicChangePlan.fromJson(
            Map<String, dynamic>.from(json['plan'] as Map)),
        status: json['status'] as String? ?? statusPending,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        appliedAt: json['appliedAt'] is String
            ? DateTime.tryParse(json['appliedAt'] as String)
            : null,
      );
}

class TopicMutationResult {
  const TopicMutationResult({
    required this.ok,
    this.journal,
    this.planFailure,
    this.failure,
    this.rolledBack = false,
  });

  const TopicMutationResult.success(TopicOperationJournal journal)
      : ok = true,
        journal = journal,
        planFailure = null,
        failure = null,
        rolledBack = false;

  const TopicMutationResult.invalid(TopicPlanFailure failure)
      : ok = false,
        journal = null,
        planFailure = failure,
        failure = TopicMutationFailure.plan,
        rolledBack = true;

  const TopicMutationResult.stale()
      : ok = false,
        journal = null,
        planFailure = null,
        failure = TopicMutationFailure.stale,
        rolledBack = true;

  const TopicMutationResult.writeFailed({required this.rolledBack})
      : ok = false,
        journal = null,
        planFailure = null,
        failure = TopicMutationFailure.write;

  final bool ok;
  final TopicOperationJournal? journal;
  final TopicPlanFailure? planFailure;
  final TopicMutationFailure? failure;
  final bool rolledBack;
}

/// So sánh danh sách nhãn NGUYÊN VĂN, theo thứ tự; null được coi là rỗng.
bool sameTopicList(Iterable<String>? a, Iterable<String>? b) {
  final la = a?.toList() ?? const <String>[];
  final lb = b?.toList() ?? const <String>[];
  if (la.length != lb.length) return false;
  for (var i = 0; i < la.length; i++) {
    if (la[i] != lb[i]) return false;
  }
  return true;
}

bool _sameStringSet(Set<String> a, Set<String> b) =>
    a.length == b.length && a.containsAll(b);

/// Gỡ đúng [source] khỏi danh sách nhãn, giữ nguyên thứ tự các nhãn khác.
List<String> removeTopicLabel(Iterable<String> topics, String source) =>
    topics.where((t) => t.trim().isNotEmpty && t != source).toList();

/// Thay [source] bằng [target] tại vị trí của [source]; gộp nhãn khi từ đã
/// có cả hai, không tạo trùng, giữ vị trí sớm nhất trong cặp {source, target}.
List<String> mergeTopicLabel(
  Iterable<String> topics,
  String source,
  String target,
) {
  final out = <String>[];
  final seen = <String>{};
  var replaced = false;
  for (final raw in topics) {
    final t = raw.trim();
    if (t.isEmpty) continue;
    if (t == source) {
      if (!replaced) {
        replaced = true;
        if (seen.add(target)) out.add(target);
      }
      continue;
    }
    if (seen.add(t)) out.add(t);
  }
  return out;
}

/// Lập kế hoạch xem trước. Không ghi gì; ném [TopicPlanException] khi đầu vào
/// không hợp lệ (trống, trùng tên chính xác, nguồn không còn tồn tại).
TopicChangePlan planTopicChange({
  required Iterable<WordEntry> words,
  required Set<String> customTopics,
  required TopicOperationKind kind,
  required String source,
  String? target,
  String? filterTopic,
  ReviewTopicScope? reviewTopicScope,
}) {
  final src = source.trim();
  if (src.isEmpty) throw const TopicPlanException(TopicPlanFailure.emptySource);
  String? dst;
  if (kind == TopicOperationKind.merge) {
    dst = (target ?? '').trim();
    if (dst.isEmpty) throw const TopicPlanException(TopicPlanFailure.emptyTarget);
    if (dst == src) throw const TopicPlanException(TopicPlanFailure.sameName);
  }

  final wordList = words.toList();
  final all = <String>{...customTopics};
  for (final w in wordList) {
    all.addAll(w.topics.where((t) => t.trim().isNotEmpty));
  }
  if (!all.contains(src)) {
    throw const TopicPlanException(TopicPlanFailure.sourceMissing);
  }

  final changes = <TopicWordChange>[];
  for (final w in wordList) {
    if (!w.topics.contains(src)) continue;
    final after = kind == TopicOperationKind.delete
        ? removeTopicLabel(w.topics, src)
        : mergeTopicLabel(w.topics, src, dst!);
    if (sameTopicList(w.topics, after)) continue;
    changes.add(TopicWordChange(
      wordId: w.id,
      word: w.word,
      language: w.language,
      before: List.of(w.topics),
      after: after,
    ));
  }

  final targetIsNew = kind == TopicOperationKind.merge && !all.contains(dst!);
  final customAfter = {...customTopics}..remove(src);
  if (kind == TopicOperationKind.merge && targetIsNew) {
    customAfter.add(dst!);
  }

  final filterAfter = filterTopic == src
      ? (kind == TopicOperationKind.merge ? dst : null)
      : filterTopic;

  final scope = reviewTopicScope ?? const ReviewTopicScope.all();
  ReviewTopicScope scopeAfter = scope;
  var scopeBecomesAll = false;
  if (!scope.isAll && scope.topics.contains(src)) {
    if (kind == TopicOperationKind.delete) {
      scopeAfter =
          ReviewTopicScope.of(scope.topics.where((t) => t != src));
      scopeBecomesAll = scopeAfter.isAll;
    } else {
      scopeAfter = ReviewTopicScope.of(
          [...scope.topics.where((t) => t != src), dst!]);
    }
  }

  return TopicChangePlan(
    kind: kind,
    source: src,
    target: dst,
    targetIsNew: targetIsNew,
    changes: changes,
    impact: TopicChangeImpact(
      customTopicsBefore: {...customTopics},
      customTopicsAfter: customAfter,
      filterTopicBefore: filterTopic,
      filterTopicAfter: filterAfter,
      scopeBefore: scope,
      scopeAfter: scopeAfter,
      scopeBecomesAll: scopeBecomesAll,
    ),
  );
}

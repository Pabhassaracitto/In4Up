import 'package:flutter/foundation.dart';

/// Bài tập mà một nguồn bên ngoài muốn mở sẵn trong tab Viết.
enum WritingTaskType {
  dictation,
  cloze,
  rewrite,
  summary,

  /// WRITE-TRANSLATE-001 (owner 2026-11-24) — luyện dịch một câu giữa ngôn
  /// ngữ nguồn của tài liệu và ngôn ngữ đích của người học. Chỉ có ở Writing
  /// Studio (không handoff từ reader), nên không xuất hiện trong luồng
  /// `WritingSourceRequest` của reader.
  translate,
}

/// Nơi người học vừa chọn nội dung để luyện viết.
enum WritingSourceKind {
  web,
  pdf,
  text,
}

/// Handoff nhẹ từ reader sang Writing Studio.
///
/// Đây chỉ là ý định mở bài. [WritingAssignment] mới là contract quyết định
/// chính xác text nào được hiển thị và text nào được đưa vào scorer.
@immutable
class WritingSourceRequest {
  final WritingTaskType task;
  final WritingSourceKind kind;
  final String sourceLabel;
  final bool isExcerpt;

  const WritingSourceRequest({
    required this.task,
    required this.kind,
    required this.sourceLabel,
    required this.isExcerpt,
  });
}

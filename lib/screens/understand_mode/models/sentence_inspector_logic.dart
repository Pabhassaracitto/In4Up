// lib/screens/understand_mode/models/sentence_inspector_logic.dart
//
// ADR-0069 (D5) · PLAN-063 (P2.1 — UNDERSTAND-INSPECTOR-P2):
// Logic thuần (không phụ thuộc plugin/IO) cho ngăn «Giải phẫu câu tại chỗ»
// (Inline Sentence Inspector) trong Tab Hiểu — hoạt động đồng nhất ở cả chế độ
// Karaoke Đồng bộ lẫn chế độ Văn bản độc lập (Text-only), hoàn toàn không sửa
// vào cụm tệp `karaoke_*` dùng chung với Tab Nghe.

/// Ba góc nhìn chuyên sâu bên trong Inline Sentence Inspector.
enum SentenceInspectorTab {
  words,
  grammar,
  sara,
}

/// Một token từ/cụm khả chạm kèm vị trí ký tự chính xác `[startOffset..endOffset]`
/// trong câu gốc (để neo thẳng vào `StructureSection` của `features/grammar`).
class SentenceWordSpan {
  final String surface;
  final String normalized;
  final int startOffset;
  final int endOffset;

  const SentenceWordSpan({
    required this.surface,
    required this.normalized,
    required this.startOffset,
    required this.endOffset,
  });
}

/// Dữ liệu câu đang giải phẫu trong Tab Hiểu (hợp nhất Karaoke LRC & Text-only).
class UnderstandInspectedSentence {
  final int index;
  final int totalCount;
  final String text;
  final String? translation;
  final String? audioPath;
  final Duration? audioStart;
  final Duration? audioEnd;
  final String? sourceTitle;
  final String? sourceRef;
  final String? sourceRefType;
  final int? sourceLineIndex;

  const UnderstandInspectedSentence({
    required this.index,
    required this.totalCount,
    required this.text,
    this.translation,
    this.audioPath,
    this.audioStart,
    this.audioEnd,
    this.sourceTitle,
    this.sourceRef,
    this.sourceRefType,
    this.sourceLineIndex,
  });

  bool get hasAudioClip =>
      (audioPath ?? '').trim().isNotEmpty && audioStart != null;
}

final RegExp _inspectableWordPattern = RegExp(
  r"[\p{L}\p{M}\p{N}]+(?:['’-][\p{L}\p{M}\p{N}]+)*",
  unicode: true,
);

/// Tách các từ khả chạm trong [sentence] đồng thời bảo toàn tuyệt đối chỉ mục
/// ký tự `[startOffset..endOffset]` trên chuỗi gốc.
List<SentenceWordSpan> tokenizeInspectableWords(String sentence) {
  if (sentence.trim().isEmpty) return const [];
  final spans = <SentenceWordSpan>[];
  for (final match in _inspectableWordPattern.allMatches(sentence)) {
    final surface = match.group(0) ?? '';
    final normalized = surface
        .replaceAll('’', "'")
        .toLowerCase()
        .trim();
    if (normalized.isEmpty) continue;
    spans.add(
      SentenceWordSpan(
        surface: surface,
        normalized: normalized,
        startOffset: match.start,
        endOffset: match.end,
      ),
    );
  }
  return spans;
}

/// Tính đoạn cắt âm thanh `[start..end]` chuẩn xác cho câu thứ [index] trong
/// danh sách mốc thời gian LRC (dùng cho cả Lặp câu A–B lẫn Gieo vào Vườn Nhớ).
({Duration start, Duration end}) computeSentenceClipRange({
  required List<Duration> timestamps,
  required int index,
  Duration? trackDuration,
}) {
  if (timestamps.isEmpty) {
    return (start: Duration.zero, end: const Duration(seconds: 4));
  }
  final safeIndex = index.clamp(0, timestamps.length - 1);
  final start = timestamps[safeIndex];
  Duration? end;
  for (var j = safeIndex + 1; j < timestamps.length; j++) {
    if (timestamps[j] > start) {
      end = timestamps[j];
      break;
    }
  }
  if (end == null) {
    if (trackDuration != null &&
        trackDuration > start + const Duration(milliseconds: 500)) {
      end = trackDuration;
    } else {
      end = start + const Duration(seconds: 4);
    }
  }
  return (start: start, end: end);
}

/// Tìm chỉ mục dòng đang giải phẫu hợp lệ trong phạm vi `[0..lineCount - 1]`.
int resolveActiveInspectorIndex({
  required int lineCount,
  int? explicitSelection,
  required int fallbackCurrentIndex,
}) {
  if (lineCount <= 0) return -1;
  if (explicitSelection != null &&
      explicitSelection >= 0 &&
      explicitSelection < lineCount) {
    return explicitSelection;
  }
  if (fallbackCurrentIndex >= 0 && fallbackCurrentIndex < lineCount) {
    return fallbackCurrentIndex;
  }
  return 0;
}

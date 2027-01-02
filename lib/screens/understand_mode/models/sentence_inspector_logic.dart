// lib/screens/understand_mode/models/sentence_inspector_logic.dart
//
// ADR-0069 (D5) · PLAN-063 (P2.1 — UNDERSTAND-INSPECTOR-P2):
// Logic thuần (không phụ thuộc plugin/IO) cho ngăn «Giải phẫu câu tại chỗ»
// (Inline Sentence Inspector) trong Tab Hiểu — hoạt động đồng nhất ở cả chế độ
// Karaoke Đồng bộ lẫn chế độ Văn bản độc lập (Text-only), hoàn toàn không sửa
// vào cụm tệp `karaoke_*` dùng chung với Tab Nghe.

import '../../../models/subtitle_visibility.dart';
import '../../../providers/karaoke_settings_provider.dart';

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

/// Chốt chặn #2 (LISTEN-DESIGN3-01 × Design 2):
/// Tab Nghe giữ nguyên `KaraokeSettingsProvider` gốc (2 trục Gốc × Dịch + các
/// preset «Luyện nghe» / «Chép chính tả»). Khi sang Tab Hiểu:
///   - Dòng gốc LUÔN hiển thị rõ (`SubtitleVisibility.clear`) để các preset ẩn
///     hoặc làm mờ bên Tab Nghe không bao giờ làm trống hay nhoè Tab Hiểu.
///   - Lớp Dịch có pill điều khiển riêng bên Tab Hiểu ([translationOverride]):
///     khi `null` thì kế thừa ý định bật/tắt bản dịch nhưng luôn hiển thị rõ
///     (`clear`); khi khác `null` thì bật/tắt độc lập mà không ghi đè cấu hình
///     của Tab Nghe.
KaraokeStyle resolveUnderstandKaraokeStyle(
  KaraokeStyle listenStyle, {
  bool? translationOverride,
}) {
  final showTranslation = translationOverride ?? listenStyle.showTranslation;
  return listenStyle.copyWith(
    sourceVisibility: SubtitleVisibility.clear,
    translationVisibility:
        showTranslation ? SubtitleVisibility.clear : SubtitleVisibility.hidden,
  );
}

/// ─────────────────────────────────────────────────────────────────────────
/// PLAN-063 (P2.2) · «Neo 1 chạm» từ Tab Đọc sang Tab Hiểu
/// (UNDERSTAND-ANCHOR-P2)
///
/// Tab Hiểu có HAI bề mặt nội dung: Karaoke LRC (`UnderstandProvider.lrcLines`)
/// và Văn bản độc lập (`TextProvider.lines`). Câu người dùng đang đứng bên Tab
/// Đọc có thể rơi vào bề mặt này hoặc bề mặt kia, nên neo phải TỰ PHÂN GIẢI
/// chứ không đoán.
///
/// Nguyên tắc: thà KHÔNG mở ngăn «Giải phẫu câu» còn hơn mở nó ở câu sai.
/// Vì vậy chỉ số ngoài dải ⇒ [InspectorAnchorSurface.none], không kẹp về 0
/// (kẹp về 0 là im lặng chỉ vào câu đầu — đúng kiểu lỗi khó phát hiện).
enum InspectorAnchorSurface {
  /// Câu neo nằm trong lời bài hát đã có mốc thời gian.
  lrc,

  /// Câu neo nằm trong văn bản (chưa có lời / chưa khớp mốc).
  text,

  /// Không neo được — màn hình phải giữ nguyên trạng thái, và nơi gọi phải
  /// nói rõ lý do thay vì mở tab Hiểu trống.
  none,
}

/// Kết quả phân giải một yêu cầu neo.
class InspectorAnchor {
  final InspectorAnchorSurface surface;
  final int lineIndex;

  const InspectorAnchor(this.surface, this.lineIndex);

  bool get isResolved => surface != InspectorAnchorSurface.none;

  @override
  String toString() => 'InspectorAnchor($surface, $lineIndex)';
}

/// Phân giải chỉ số dòng được yêu cầu vào đúng bề mặt của Tab Hiểu.
///
/// Ưu tiên LRC khi chỉ số còn nằm trong dải LRC (để ngăn «Giải phẫu câu» có
/// audio clip + mốc thời gian). Nếu LRC ngắn hơn văn bản (lời chưa đủ) thì rơi
/// xuống bề mặt văn bản — vẫn đúng câu, chỉ mất phần audio.
InspectorAnchor resolveInspectorAnchor({
  required int? requestedLineIndex,
  required int lrcLineCount,
  required int textLineCount,
}) {
  final requested = requestedLineIndex;
  if (requested == null || requested < 0) {
    return const InspectorAnchor(InspectorAnchorSurface.none, -1);
  }
  if (lrcLineCount > 0 && requested < lrcLineCount) {
    return InspectorAnchor(InspectorAnchorSurface.lrc, requested);
  }
  if (textLineCount > 0 && requested < textLineCount) {
    return InspectorAnchor(InspectorAnchorSurface.text, requested);
  }
  return const InspectorAnchor(InspectorAnchorSurface.none, -1);
}

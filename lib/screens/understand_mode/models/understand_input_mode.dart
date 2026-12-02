// lib/screens/understand_mode/models/understand_input_mode.dart
//
// ADR-0069 (D4) · PLAN-063 (P1.3 — UNDERSTAND-MULTIMODAL-P1):
// Mô hình cổng đầu vào đa phương thức của Tab Hiểu (thuần Dart, không phụ thuộc plugin).

enum UnderstandInputMode {
  /// Chưa nạp cả âm thanh lẫn văn bản -> hiển thị màn chào/hướng dẫn.
  empty,

  /// Đã có âm thanh nhưng chưa có văn bản/LRC -> mở thẳng bàn học âm thanh,
  /// thanh sóng âm + thanh đáy 5 nút + tạo LRC AI / nạp văn bản tại chỗ.
  audioOnly,

  /// Đã có văn bản nhưng chưa có tệp âm thanh -> mở thẳng không gian đọc hiểu
  /// từng câu + nghe mẫu TTS + Hỏi AI theo câu + luyện Shadowing chấm điểm.
  textOnly,

  /// Đã có cả âm thanh và văn bản/LRC -> chế độ đồng bộ Karaoke + Shadowing chuẩn.
  synced,
}

UnderstandInputMode resolveUnderstandInputMode({
  required bool hasAudio,
  required bool hasText,
}) {
  if (hasAudio && hasText) return UnderstandInputMode.synced;
  if (hasAudio) return UnderstandInputMode.audioOnly;
  if (hasText) return UnderstandInputMode.textOnly;
  return UnderstandInputMode.empty;
}

class UnderstandPlainSentence {
  final int sourceIndex;
  final String text;
  final String? translation;

  const UnderstandPlainSentence({
    required this.sourceIndex,
    required this.text,
    this.translation,
  });
}

/// Trích xuất danh sách câu không rỗng để hiển thị và luyện tập ở chế độ Text-only.
List<UnderstandPlainSentence> buildUnderstandPlainSentences({
  required List<String> rawLines,
  List<String?> translations = const [],
}) {
  final result = <UnderstandPlainSentence>[];
  for (var i = 0; i < rawLines.length; i++) {
    final trimmed = rawLines[i].trim();
    if (trimmed.isEmpty) continue;
    final tr = i < translations.length ? translations[i]?.trim() : null;
    result.add(
      UnderstandPlainSentence(
        sourceIndex: i,
        text: trimmed,
        translation: (tr == null || tr.isEmpty) ? null : tr,
      ),
    );
  }
  return result;
}

// lib/features/mascot/mascot_tutor.dart
//
// MASCOT-007 — Gia sư theo ngữ cảnh (PLAN-053 §6.2/§9 P3): file THUẦN gồm
// (1) khối ngữ cảnh gia sư cho lượt «giải thích từ đang mở» (trích ĐÚNG nguồn
// đang đọc), (2) quiz từ đến hạn: bốc từ + chấm điểm — chấm xong caller gọi
// `VocabularyProvider.reviewWord(id, quality)` ĐÚNG MỘT LẦN/từ (không tự chế
// SRS, không gộp SM-2 — ADR-0041 D1).
//
// Quiz là DETERMINISTIC (offline, không LLM): hỏi–đáp chữ, chấm theo khớp
// nghĩa; vai gia sư «hỏi ngược, chia bước, không làm hộ» nằm ở persona prompt
// (mascot_prompts.dart) cho các lượt đi qua LLM.

import 'dart:math';

import 'mascot_context_builder.dart';
import 'mascot_intent_registry.dart' show mascotFoldVietnameseAccents;

/// Trần ký tự cho khối gia sư đính kèm one-shot context.
const int kMascotTutorBlockMaxChars = 700;

/// Từ dùng cho quiz — caller bóc từ `WordEntry` thật (id/word/meaning).
class MascotTutorWord {
  final String id;
  final String word;
  final String meaning;

  const MascotTutorWord({
    required this.id,
    required this.word,
    required this.meaning,
  });
}

/// Khối ngữ cảnh gia sư — trích NGUỒN ĐANG MỞ (từ + câu chứa + tiêu đề tài
/// liệu) để Sara giải thích có dẫn chiếu, không bịa (nghiệm thu §9 P3).
String buildMascotTutorExplainBlock({
  required String word,
  String? meaningHint,
  String? sentence,
  String? sourceTitle,
}) {
  final buffer = StringBuffer();
  buffer.writeln('[GIA SƯ — TỪ NGƯỜI DÙNG ĐANG MỞ]');
  buffer.writeln('- Từ: ${word.trim()}');
  final hint = meaningHint?.trim() ?? '';
  if (hint.isNotEmpty) {
    buffer.writeln('- Gợi ý nội bộ (nghĩa trong từ điển — không đọc lại nguyên'
        ' văn, hãy hỏi ngược và gợi mở từng bước): $hint');
  }
  final sent = sentence?.trim() ?? '';
  if (sent.isNotEmpty) {
    buffer.writeln('- Câu chứa từ trong tài liệu: "${truncateAtSentenceBoundary(sent, 200)}"');
  }
  final title = sourceTitle?.trim() ?? '';
  if (title.isNotEmpty) {
    buffer.writeln('- Nguồn đang mở: $title');
  }
  buffer.writeln('- Hãy giải thích theo vai gia sư: hỏi ngược người dùng đã '
      'đoán chưa, chia bước nhỏ, dùng chính câu trong tài liệu làm ví dụ.');
  return buffer.toString().trim();
}

/// Ghép khối gia sư vào one-shot context. ƯU TIÊN: persona (systemPrompt) →
/// khối gia sư (trích nguồn đang mở — lý do trực tiếp của lượt hỏi) → ngữ
/// cảnh app chung. Trần tổng [kMascotOneShotMaxChars] không đổi; vượt thì cắt
/// phần đuôi (ngữ cảnh app) ở biên câu, KHÔNG cắt persona/khối gia sư.
String buildMascotTutorOneShotContext(
  MascotContextData data, {
  required String systemPrompt,
  required String tutorBlock,
}) {
  final standard = buildMascotOneShotContext(data, systemPrompt: systemPrompt);
  final block = tutorBlock.trim();
  if (block.isEmpty) return standard;
  if (systemPrompt.length > kMascotOneShotMaxChars - 2) {
    return standard;
  }
  final budget = min(
    kMascotTutorBlockMaxChars,
    kMascotOneShotMaxChars - systemPrompt.length - 2,
  );
  if (budget <= 0) return standard;
  final cut = truncateAtSentenceBoundary(block, budget);
  if (cut.isEmpty) return standard;

  final base = '$systemPrompt\n\n$cut';
  final remaining = kMascotOneShotMaxChars - base.length - 2;
  if (remaining <= 0) return base;
  final ctxBlock = buildMascotContextBlock(data);
  final ctxCut = truncateAtSentenceBoundary(
    ctxBlock,
    min(remaining, kMascotContextMaxChars),
  );
  if (ctxCut.isEmpty) return base;
  return '$base\n\n$ctxCut';
}

/// Bốc [count] từ đến hạn cho một phiên quiz — giữ thứ tự ổn định để test
/// được (danh sách đã sắp sẵn từ caller); không trộn ngẫu nhiên v1.
List<MascotTutorWord> pickMascotQuizWords(
  List<MascotTutorWord> dueWords,
  int count,
) {
  final limit = count.clamp(0, dueWords.length);
  return dueWords.sublist(0, limit);
}

/// Kết quả chấm một câu trả lời quiz.
class MascotQuizGrade {
  /// Đúng nghĩa hay chưa (khớp chính xác hoặc khớp một phần).
  final bool correct;

  /// Điểm SM-2 quality 0–5 — gọi `reviewWord(id, quality)` đúng một lần.
  final int quality;

  const MascotQuizGrade({required this.correct, required this.quality});

  @override
  bool operator ==(Object other) =>
      other is MascotQuizGrade &&
      other.correct == correct &&
      other.quality == quality;

  @override
  int get hashCode => Object.hash(correct, quality);
}

/// Chuẩn hoá câu trả lời để so khớp: không dấu, bỏ dấu câu, khoảng trắng đơn.
String normalizeMascotQuizAnswer(String raw) {
  final normalized = mascotFoldVietnameseAccents(raw);
  return normalized
      .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Grade exact normalized meanings and conservative whole-word fragments.
///
/// A contained substring is not necessarily an answer: "not good" is not
/// "good", and "art" is not "heart". Extended answers are not interpreted
/// semantically, and partial answers to a negative meaning cannot be graded
/// reliably. They need the exact meaning instead of a falsely positive grade.
MascotQuizGrade gradeMascotQuizAnswer(String expectedMeaning, String answer) {
  final expected = normalizeMascotQuizAnswer(expectedMeaning);
  final given = normalizeMascotQuizAnswer(answer);
  if (given.isEmpty || expected.isEmpty) {
    return const MascotQuizGrade(correct: false, quality: 0);
  }
  if (given == expected) {
    return const MascotQuizGrade(correct: true, quality: 5);
  }

  // Restrict partials to complete space-delimited words in the meaning. Do
  // not infer that extra user text has the same meaning as the expected text.
  // Refuse partials of negative meanings because omitted negation reverses it.
  const negativeWords = {
    'khong', 'chua', 'chang', 'not', 'no', 'never', 'without',
    'neither', 'nor', 'cannot', 'dont', 'cant', 'isnt', 'arent',
  };
  final expectedWords = expected.split(' ');
  if (expectedWords.any(negativeWords.contains)) {
    return const MascotQuizGrade(correct: false, quality: 1);
  }
  if (given.length >= 3 &&
      expectedWords.length > 1 &&
      ' $expected '.contains(' $given ')) {
    return const MascotQuizGrade(correct: true, quality: 4);
  }
  return const MascotQuizGrade(correct: false, quality: 1);
}

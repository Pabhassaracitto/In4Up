// lib/screens/understand_mode/services/understand_ai_coach_launcher.dart
//
// Glue giữa workspace tab Hiểu và sheet "Trợ lý hiểu bài": đọc state hiện có
// (UnderstandProvider + TextProvider), dựng UnderstandAiContext SNAPSHOT rồi
// mở sheet. Không ghi âm, không upload audio, không thay đổi state của
// player/understand — chỉ đọc.
//
// [buildUnderstandAiContextFromProviders] tách riêng nhận provider qua tham
// số để unit test được mà không cần dựng cả widget tree.
//
// ADR-0069 (D4) · PLAN-063 (P1.3): Khi chưa có LRC (`understand.lrcLines` rỗng)
// nhưng người học đang mở văn bản ở `TextProvider`, tự động fallback sang các
// dòng văn bản thực tế để AI Coach hoạt động trọn vẹn trong chế độ Text-only.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../features/understand_ai/understand_ai_context.dart';
import '../../../features/understand_ai/understand_ai_coach_sheet.dart';
import '../../../providers/text_provider.dart';
import '../understand_provider.dart';

/// Rút trích danh sách dòng phục vụ AI Coach: ưu tiên LRC nếu đã có, ngược lại
/// lấy danh sách câu không rỗng từ [TextProvider].
List<String> resolveUnderstandAiLines({
  required UnderstandProvider understand,
  TextProvider? text,
}) {
  if (understand.lrcLines.isNotEmpty) {
    return understand.lrcLines.map((line) => line.text).toList();
  }
  if (text == null || text.lines.isEmpty) {
    return const [];
  }
  return text.lines
      .map((line) => line.content.trim())
      .where((line) => line.isNotEmpty)
      .toList();
}

/// Dựng context cho AI Coach từ provider của tab Hiểu.
///
/// [text] optional: dùng để lấy tiêu đề tài liệu và fallback câu văn bản khi
/// chưa có LRC (test truyền null vẫn giữ nguyên hành vi cũ).
UnderstandAiContext buildUnderstandAiContextFromProviders({
  required UnderstandProvider understand,
  TextProvider? text,
  int focusLineIndex = -1,
}) {
  final usingLrc = understand.lrcLines.isNotEmpty;
  final lines = resolveUnderstandAiLines(understand: understand, text: text);
  final currentIdx = usingLrc
      ? understand.currentLineIndex
      : (lines.isEmpty
          ? -1
          : (text?.currentLineIndex ?? 0).clamp(0, lines.length - 1));

  return UnderstandAiContext.fromLineTexts(
    lines: lines,
    currentLineIndex: currentIdx,
    focusLineIndex: focusLineIndex,
    sourceTitle: text?.currentDocument?.title,
    learningMode: understand.learningMode,
  );
}

/// Mở sheet "Trợ lý hiểu bài" từ workspace header hoặc từ từng thẻ câu.
Future<void> openUnderstandAiCoach(
  BuildContext context, {
  int focusLineIndex = -1,
}) async {
  final understand = context.read<UnderstandProvider>();
  final text = context.read<TextProvider>();
  final lines = resolveUnderstandAiLines(understand: understand, text: text);
  final aiContext = buildUnderstandAiContextFromProviders(
    understand: understand,
    text: text,
    focusLineIndex: focusLineIndex,
  );
  await showUnderstandAiCoachSheet(
    context: context,
    aiContext: aiContext,
    lines: lines,
  );
}

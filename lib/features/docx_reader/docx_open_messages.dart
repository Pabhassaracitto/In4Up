// lib/features/docx_reader/docx_open_messages.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — Câu chữ cho từng lý do không mở được
// tệp Word. Tách riêng để i18n quét được (cùng cấu trúc
// `epub_open_messages.dart` của THƯ-37).

import 'package:in4up/core/language/localized_material.dart';

import 'docx_models.dart';

String docxIssueMessage(BuildContext context, DocxIssue issue) {
  return switch (issue) {
    DocxIssue.missing => context.uiText('Không còn tệp Word trên máy.'),
    DocxIssue.empty => context.uiText('Tệp Word rỗng hoặc tải dở.'),
    DocxIssue.unreadable =>
      context.uiText('Không đọc được tệp Word. Kiểm tra quyền truy cập.'),
    DocxIssue.tooLarge =>
      context.uiText('Tệp Word quá lớn để mở an toàn.'),
    DocxIssue.notDocx =>
      context.uiText('Đây không phải tệp .docx hợp lệ. Chọn lại tệp .docx.'),
    DocxIssue.corrupt => context.uiText('Tệp Word bị hỏng cấu trúc.'),
    DocxIssue.encrypted =>
      context.uiText('Tệp .docx đang đặt mật khẩu — hãy gỡ mật khẩu rồi mở lại.'),
    DocxIssue.legacyDoc => context.uiText(
        'Định dạng .doc cũ (Word 97–2003) chưa hỗ trợ — lưu thành .docx hoặc .txt.'),
    DocxIssue.noReadableContent =>
      context.uiText('Không tìm thấy nội dung đọc được trong tệp này.'),
  };
}

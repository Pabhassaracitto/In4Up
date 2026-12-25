// lib/features/epub_reader/widgets/epub_open_messages.dart
//
// READER-EPUB-001 — Câu chữ cho từng lý do không mở được EPUB.

import 'package:in4up/core/language/localized_material.dart';

import '../epub_models.dart';

String epubIssueMessage(BuildContext context, EpubIssue issue) {
  return switch (issue) {
    EpubIssue.missing => context.uiText(
        'Không còn file EPUB trên máy. Thêm lại từ Thiết bị.'),
    EpubIssue.empty => context.uiText(
        'File EPUB rỗng hoặc tải dở. Chọn lại file khác.'),
    EpubIssue.unreadable => context.uiText(
        'Không đọc được file EPUB. Kiểm tra lại quyền truy cập.'),
    EpubIssue.tooLarge => context.uiText(
        'Sách EPUB này quá lớn để mở an toàn.'),
    EpubIssue.notEpub => context.uiText(
        'Đây không phải file EPUB hợp lệ. Chọn lại file .epub.'),
    EpubIssue.corrupt => context.uiText(
        'File EPUB bị hỏng. Tải lại sách rồi thử lần nữa.'),
    EpubIssue.unsafePath => context.uiText(
        'File EPUB này chứa đường dẫn không an toàn nên đã bị chặn.'),
    EpubIssue.drmProtected => context.uiText(
        'Sách này có khoá bản quyền (DRM). In4Up không hỗ trợ mở sách có khoá.'),
    EpubIssue.noReadableContent => context.uiText(
        'Không tìm thấy chương nào đọc được trong sách này.'),
    EpubIssue.storageFailed => context.uiText(
        'Không lưu được sách vào ứng dụng. Kiểm tra dung lượng trống.'),
  };
}

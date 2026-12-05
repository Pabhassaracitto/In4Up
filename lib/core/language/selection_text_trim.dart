// lib/core/language/selection_text_trim.dart
//
// TPI-LEARN-002 F9 (#22) — làm sạch chuỗi VỪA CHỌN ở cửa ngõ popup:
// `speak."` → `speak`, `«dhamma»` → `dhamma`, `(well-known)` → `well-known`.
//
// Nguyên tắc:
//  * CHỈ cắt ký tự biên (mọi ký tự không phải chữ/số/nguyên âm dài ở đầu/cuối);
//  * GIỮ nguyên dấu GIỮA từ — `don't`, `well-known`, `cà-phê` không đổi;
//  * Chuỗi toàn dấu câu (`...`, `—`) giữ NGUYÊN (không có gì để lưu/tra);
//  * Thuần, không state — unit-test được; dùng chung cho tab Đọc và Tipiṭaka.

/// Cắt dấu câu/ký tự biên khỏi [raw] (đã trim khoảng trắng hai đầu).
/// Kết quả rỗng (toàn dấu câu) ⇒ trả lại chuỗi đã trim ban đầu.
String trimBoundaryPunct(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return trimmed;
  final stripped = trimmed
      .replaceFirst(RegExp(r"^[^\p{L}\p{M}\p{N}']+", unicode: true), '')
      .replaceFirst(RegExp(r"[^\p{L}\p{M}\p{N}']+$", unicode: true), '');
  // Toàn dấu câu (`...`, `«»`): không còn chữ/số ⇒ giữ nguyên.
  return stripped.isEmpty ? trimmed : stripped;
}

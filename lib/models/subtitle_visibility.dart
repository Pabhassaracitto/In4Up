// lib/models/subtitle_visibility.dart
//
// Design 3 — Tab Nghe: ba mức hiển thị cho MỖI lớp phụ đề (Gốc × Dịch),
// kế thừa mô hình `TranscriptVisibility` của tab Viết
// (WRITE-TRANSLATE-001 / DISCUSSION-read-tab-ux §3: rõ → mờ → ẩn).
//
// Enum riêng trong lib/models thay vì import từ write_studio_widgets.dart
// để provider/karaoke không phụ thuộc file widget của tab Đọc, và để tab
// Viết/Đọc sau này hợp nhất vào enum này (PSRC-244 — làm mờ bản gốc ở
// tab Đọc) mà không vỡ API. Ngữ nghĩa 3 trạng thái, thứ tự `next` và icon
// giống hệt TranscriptVisibility.

import 'package:flutter/material.dart' show IconData, Icons;

/// Mức hiển thị của một lớp phụ đề (bản gốc hoặc bản dịch).
///
/// - [clear] — chữ rõ, đọc được (mặc định của lớp Gốc).
/// - [blurred] — chữ nhoè: giữ nguyên cao dòng/chiều dài nhưng không đọc
///   được; bấm vào lớp để hiện tạm (technique: double-shadow smear của
///   YT-AUDIT-02 / IN4-98, KHÔNG ImageFilter — xem karaoke_lyrics_line.dart).
/// - [hidden] — ẩn hẳn; dòng Gốc vẫn giữ chỗ (Opacity 0) để cuộn không nhảy,
///   dòng đang phát hiện icon bấm để hiện; lớp Dịch ẩn hẳn như
///   `TranslationDisplayMode.hidden` của tab Đọc (không dựng khối).
enum SubtitleVisibility { clear, blurred, hidden }

extension SubtitleVisibilityCycle on SubtitleVisibility {
  /// Vòng lặp rõ → mờ → ẩn → rõ, đúng như `TranscriptVisibility.next`.
  SubtitleVisibility get next => switch (this) {
        SubtitleVisibility.clear => SubtitleVisibility.blurred,
        SubtitleVisibility.blurred => SubtitleVisibility.hidden,
        SubtitleVisibility.hidden => SubtitleVisibility.clear,
      };

  /// Icon trạng thái — cùng glyph với TranscriptCard (tab Viết):
  /// visibility / blur_on / visibility_off.
  IconData get icon => switch (this) {
        SubtitleVisibility.clear => Icons.visibility_outlined,
        SubtitleVisibility.blurred => Icons.blur_on_outlined,
        SubtitleVisibility.hidden => Icons.visibility_off_outlined,
      };

  /// Mô tả trạng thái — tái dùng nguyên văn tooltip đã có 8 locale trong
  /// priority pack (không thêm chrome tiếng Việt trần — Golden Rule #5).
  String get chromeLabel => switch (this) {
        SubtitleVisibility.clear => 'Đang rõ · bấm để làm mờ',
        SubtitleVisibility.blurred => 'Đang mờ · bấm để ẩn hẳn',
        SubtitleVisibility.hidden => 'Đang ẩn · bấm để hiện rõ',
      };
}

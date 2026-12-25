// lib/models/sentence_structure_display_mode.dart
import 'package:flutter/material.dart';

/// Chế độ hiển thị **nhãn cấu trúc câu** trong Read Mode (READ-GRAM-001 P2).
///
/// Theo đúng khuôn [IpaDisplayMode] — owner đã chốt 2026-09-24 (§10.3):
/// nhãn cấp dòng **mặc định OFF**, và phải có **nút bật/tắt nhanh trên thanh
/// công cụ đáy** cạnh nút IPA, **không** đặt trong Cài đặt.
///
/// Tách khỏi [IpaDisplayMode] vì hai lớp có vòng đời khác nhau: IPA là phiên âm
/// xếp dưới dòng, còn cấu trúc câu là nhãn **thụt lề/khung** quanh cụm từ.
enum SentenceStructureDisplayMode {
  /// Ẩn hoàn toàn (MẶC ĐỊNH — owner chốt).
  hidden,

  /// Chỉ dòng đang đọc / dòng hiện tại.
  activeLine,

  /// Toàn bộ văn bản.
  all;

  /// Nhãn UI (vi) — dịch qua `context.uiText(label)`.
  String get label {
    switch (this) {
      case SentenceStructureDisplayMode.hidden:
        return 'Tắt';
      case SentenceStructureDisplayMode.activeLine:
        return 'Dòng hiện tại';
      case SentenceStructureDisplayMode.all:
        return 'Toàn văn bản';
    }
  }

  IconData get icon {
    switch (this) {
      case SentenceStructureDisplayMode.hidden:
        return Icons.account_tree_outlined;
      case SentenceStructureDisplayMode.activeLine:
        return Icons.account_tree;
      case SentenceStructureDisplayMode.all:
        return Icons.schema;
    }
  }

  /// Cycle: Tắt → Dòng hiện tại → Toàn văn bản → Tắt …
  SentenceStructureDisplayMode get next {
    final values = SentenceStructureDisplayMode.values;
    return values[(index + 1) % values.length];
  }

  /// Có phải vẽ nhãn cho **dòng** có chỉ số [lineIndex] không?
  ///
  /// - `hidden` ⇒ không bao giờ vẽ.
  /// - `activeLine` ⇒ chỉ dòng đang đọc.
  /// - `all` ⇒ mọi dòng.
  ///
  /// Tách thành hàm thuần để test được không cần widget.
  bool showsLine(int lineIndex, int activeLineIndex) {
    switch (this) {
      case SentenceStructureDisplayMode.hidden:
        return false;
      case SentenceStructureDisplayMode.activeLine:
        return lineIndex == activeLineIndex;
      case SentenceStructureDisplayMode.all:
        return true;
    }
  }
}

// YT-LR-002 — Model phụ đề / từ vựng của chế độ học YouTube.
//
// Tách từ `yt_player_screen.dart` (presentation file) sang `models/` để widget
// bảng tra từ (`widgets/yt_word_panel.dart`) dùng được mà không tạo import
// vòng với màn hình chính.
//
// LƯU Ý i18n: file này KHÔNG phải presentation file nên gate
// `tool/generate_legacy_ui_fallbacks.py` không quét literal ở đây. Vì vậy không
// được chứa nhãn tiếng Việt hiển thị ra UI — mọi nhãn nằm ở call-site
// `uiText()` trong widget.

import 'package:flutter/material.dart';
import '../../../core/theme/tab_palette.dart';
import '../../../core/theme/app_colors.dart';
// ─── Word knowledge state ─────────────────────────────────
enum WordState { unknown, known, learning, ignored }

class LrWord {
  final String text;
  final String type; // noun, verb, adj, adv, prep, conj, other

  /// Xếp hạng tần suất **thật** trong kho từ vựng (1 = phổ biến nhất).
  ///
  /// `0` = chưa biết. Trước đây trường này bị **bịa** bằng `rank = 100` rồi
  /// cộng 40 cho mỗi từ trong dòng (`100, 140, 180…`) ⇒ từ hiếm và từ phổ
  /// biến nhận cùng một số, nhóm "1-100 / 101-200" trong tab Từ vựng là rác.
  /// Nay lấy từ [difficulty] đã lưu của người dùng; không có thì để `0`.
  final int langRank;
  WordState state;

  LrWord({
    required this.text,
    required this.type,
    required this.langRank,
    this.state = WordState.unknown,
  });

  Color get typeColor {
    switch (type) {
      case 'verb':
        return AppColors.success; // xanh lá
      case 'noun':
        return AppColors.warning; // cam
      case 'proper':
        return TabPalette.forMode(TabPalette.listen, 2); // tím
      case 'adj':
        return TabPalette.listen.color; // xanh
      case 'adv':
        return AppColors.warning; // vàng
      case 'prep':
      case 'conj':
        return const Color(0xFF78909C); // xám
      // YT-AUDIT-08 (IN4-100): các từ loại mới có nhãn riêng ⇒ cần màu
      // riêng để chip và chữ không rớt về trắng (trông như "không có loại").
      case 'pron':
        return const Color(0xFF00BCD4); // cyan
      case 'det':
        return const Color(0xFF8D6E63); // nâu
      case 'num':
        return const Color(0xFFE91E63); // hồng
      case 'intj':
        return AppColors.danger; // cam đỏ
      default:
        return Colors.white;
    }
  }

  // Nhãn từ loại KHÔNG nằm ở file model này: gate i18n
  // (`tool/generate_legacy_ui_fallbacks.py`) chỉ quét literal trong file
  // presentation, nên nhãn phải nằm ở call-site của `uiText()` — xem
  // `_typeLabel` trong `widgets/yt_word_panel.dart`.
}

// ─── Subtitle line ────────────────────────────────────────
class SubtitleLine {
  final Duration start;
  final Duration end;
  final String text;
  final String? translation;

  /// Văn bản GỐC của dòng (khi track là "rolling window" thì [text] chỉ là
  /// phần MỚI, còn [fullText] là cả cửa sổ). Dùng cho tab VĂN BẢN.
  final String fullText;

  final List<LrWord> words;

  SubtitleLine({
    required this.start,
    required this.end,
    required this.text,
    this.translation,
    String? fullText,
    required this.words,
  }) : fullText = fullText ?? text;
}

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tab_palette.dart';
import '../services/dict_css_policy.dart' show readableOnLightSurface;

/// DICT-002-EUDIC-PARITY — bảng "VAI → TOKEN" cho một trang từ điển.
///
/// ── Vì sao có file này ────────────────────────────────────────────────────
/// Người sở hữu gửi ảnh chụp từ điển chạy trong **Eudic** và yêu cầu khớp
/// *màu chữ / màu điểm nhấn / thứ tự khối* — **không** khớp nền (nền đen trong
/// ảnh là theme hệ thống của Eudic, không phải màu của từ điển).
///
/// Trước file này, mỗi widget tự chọn màu: `Colors.white` cho headword,
/// `Color(0xFF64B5F6)` cho số thứ tự nghĩa, `Colors.grey[400]` cho câu ví dụ,
/// `Color(0xFFCE93D8)` cho nhãn loại từ… Nghĩa là cùng một "vai" trong từ
/// điển lại mang màu khác nhau ở sheet kết quả và ở trang chi tiết, và không
/// chỗ nào đo được tương phản.
///
/// Nay mọi vai đọc từ **một** bảng: [DictEntryPalette.dark] cho các bề mặt
/// tối của app (tầng modal / elevated trong `surface_tone.dart`), và
/// [DictEntryPalette.light] cho bề mặt sáng (`WordAnalysisSheet` màu trắng).
///
/// ── Không thêm mã màu mới ────────────────────────────────────────────────
/// Mọi màu dưới đây là token ĐÃ CÓ. Bề mặt sáng không dùng lại được token tối
/// (vàng `#F4C95D` trên trắng chỉ **1.57:1**), nên biến thể sáng đi qua
/// [readableOnLightSurface]: giữ nguyên hue + saturation, hạ dần độ sáng HSL
/// cho tới khi đạt ngưỡng — cùng nguyên tắc với `readableOnDarkSurface` trong
/// `services/dict_css_policy.dart`. Cách này sinh biến thể màu có đo tương phản, không thêm token; số
/// tương phản được test đo lại, không phải chọn bằng mắt.
///
/// ── Số đo (WCAG, nền tối `#12283C` = AppSurfaceTone.modal) ────────────────
/// | Vai | Token | Hex | Tương phản |
/// |---|---|---|---|
/// | headword (hổ phách) | `gold` | `#F4C95D` | 9.58:1 |
/// | phiên âm | `textSecondary` | `#CBD5E1` | 10.14:1 |
/// | hộp phiên âm | `glassOceanMid` | `#163148` | nền |
/// | số thứ tự nghĩa (cam) | `warning` | `#E0843E` | 5.41:1 |
/// | nghĩa | `textPrimary` | `#F8F4EA` | 13.71:1 |
/// | câu ví dụ (xám) | `textMuted` | `#94A3B8` | 5.87:1 |
/// | vạch trích dẫn (lam) | tab Đọc (`read`) | `#419DE2` | 5.12:1 |
/// | loa ví dụ (lục) | `accentRemember` | `#4BA964` | 5.13:1 |
/// | nhãn loại từ | `categoryVideo` | `#CD8D6D` | 5.47:1 |
///
/// Trên nền trắng, mọi vai chữ đều đạt ≥ 4.5:1 sau khi hạ sáng (test
/// `test/dictionary/dict_eudic_parity_test.dart` đo lại từng vai).
@immutable
class DictEntryPalette {
  const DictEntryPalette({
    required this.isLight,
    required this.headword,
    required this.phoneticText,
    required this.phoneticSurface,
    required this.phoneticBorder,
    required this.posText,
    required this.posSurface,
    required this.posBorder,
    required this.senseNumber,
    required this.senseText,
    required this.exampleText,
    required this.exampleBar,
    required this.exampleSpeaker,
    required this.metaText,
    required this.divider,
    required this.crumbSurface,
  });

  /// `true` khi bảng này dùng cho bề mặt SÁNG.
  final bool isLight;

  /// Từ khoá — Eudic tô hổ phách đậm; đây là token vàng Bodhi của app.
  final Color headword;

  /// Phiên âm IPA — nằm trong hộp xám như ảnh Eudic.
  final Color phoneticText;
  final Color phoneticSurface;
  final Color phoneticBorder;

  /// Nhãn loại từ (`tính từ`, `noun`…) — Eudic dùng nền nâu, chữ sáng.
  final Color posText;
  final Color posSurface;
  final Color posBorder;

  /// Số thứ tự nghĩa (`1.`, `2.`…) và chấm tròn ở chế độ cô đọng.
  /// Eudic: cam đậm.
  final Color senseNumber;

  /// Chữ của nghĩa — Eudic: trắng (nay: ngà `textPrimary`).
  final Color senseText;

  /// Câu ví dụ — Eudic: xám, in nghiêng.
  final Color exampleText;

  /// Vạch dọc bên trái khối ví dụ — Eudic: xanh dương.
  final Color exampleBar;

  /// Icon loa trước câu ví dụ — Eudic: xanh lá.
  final Color exampleSpeaker;

  /// Nhãn phụ (số nghĩa của nhóm, "Nguồn:", breadcrumb).
  final Color metaText;

  /// Đường kẻ ngăn khối.
  final Color divider;

  /// Dải breadcrumb phía trên khung "bản gốc" (`📖 » bộ » H » happy`).
  ///
  /// Owner mô tả dải ĐỎ; chưa xác định được mã màu hay ý nghĩa từ ảnh.
  /// Tạm dùng nền hộp của app; đây là sai khác được ghi trong báo cáo.
  final Color crumbSurface;

  // ── Bảng tối (mặc định của app) ─────────────────────────────────────────

  /// Bề mặt tối: tầng modal `#12283C`, tầng elevated `#0B1B2B`.
  static final DictEntryPalette dark = DictEntryPalette(
    isLight: false,
    headword: AppColors.gold,
    phoneticText: AppColors.textSecondary,
    phoneticSurface: AppColors.glassOceanMid,
    phoneticBorder: AppColors.borderSubtle,
    posText: AppColors.categoryVideo,
    posSurface: AppColors.categoryVideo.withValues(alpha: 0.16),
    posBorder: AppColors.categoryVideo.withValues(alpha: 0.45),
    senseNumber: AppColors.warning,
    senseText: AppColors.textPrimary,
    exampleText: AppColors.textMuted,
    // `TabPalette.read.color` KHÔNG phải biểu thức hằng ⇒ cả bảng phải khai
    // bằng `final` (design_lint chặn hằng bọc trường instance).
    exampleBar: TabPalette.read.color,
    // Lục sáng nhất trong bảng token. Trùng hue tab Nhớ có chủ đích: đây là
    // icon 16sp trên sheet toàn màn (không có thanh tab cạnh nó), và phương
    // án thay thế gần nhất `success` (#14A9CA) đọc ra lam/cyan chứ
    // không phải "xanh lá" như ảnh Eudic.
    exampleSpeaker: AppColors.accentRemember,
    metaText: AppColors.textMuted,
    divider: AppColors.borderSubtle,
    crumbSurface: AppColors.glassOceanMid,
  );

  // ── Bảng sáng (WordAnalysisSheet, nền trắng) ────────────────────────────
  //
  // Không dùng lại token tối: đo được `#F4C95D` 1.57:1, `#E0843E` 2.79:1,
  // `#419DE2` 2.94:1, `#4BA964` 2.93:1 trên trắng — đều dưới AA. Mỗi màu
  // được hạ sáng bằng [readableOnLightSurface] (giữ hue, hạ L theo bước).

  /// Bề mặt sáng (`#FFFFFF`).
  static final DictEntryPalette light = DictEntryPalette(
    isLight: true,
    headword: readableOnLightSurface(AppColors.gold),
    phoneticText: Colors.black54,
    phoneticSurface: const Color(0x0D000000),
    phoneticBorder: const Color(0x1F000000),
    posText: readableOnLightSurface(AppColors.categoryVideo),
    posSurface: AppColors.categoryVideo.withValues(alpha: 0.10),
    posBorder: AppColors.categoryVideo.withValues(alpha: 0.35),
    senseNumber: readableOnLightSurface(AppColors.warning),
    senseText: Colors.black87,
    exampleText: Colors.black54,
    exampleBar: readableOnLightSurface(TabPalette.read.color),
    exampleSpeaker: readableOnLightSurface(AppColors.accentRemember),
    metaText: Colors.black54,
    divider: const Color(0x14000000),
    crumbSurface: const Color(0x0D000000),
  );

  static DictEntryPalette of({required bool light}) =>
      light ? DictEntryPalette.light : DictEntryPalette.dark;
}

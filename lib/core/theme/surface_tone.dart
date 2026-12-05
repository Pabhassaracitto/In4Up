import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_colors.dart';

/// GLASS-TAB-003 — ba mức đậm của NỀN, giữ nguyên hue (Đại dương sâu, H≈210°).
///
/// Vì sao chỉ đổi nền mà không đổi màu tab
/// ────────────────────────────────────────────────────────────────────────────
/// Màu tab là **tín hiệu**: thấy `#A886E1` là biết đang ở tab Nghe. Đổi nó thì
/// ngôn ngữ điều hướng mất nghĩa (lý do đã từ chối "cho chọn màu tab").
///
/// Nhưng **độ tối của nền** là sở thích, không phải tín hiệu. Cùng hue 210°,
/// chỉ khác L — người dùng đọc lâu thấy dễ chịu hơn thì đổi được.
///
/// Ràng buộc cứng: mọi mức phải GIỮ TƯƠNG PHẢN đủ cho 5 màu tab + màu phụ.
/// Đo bằng `test/theme/background_darkness_test.dart`; dải chọn hẹp có chủ đích
/// — rộng hơn thì AA vỡ ở mép sáng.
enum BackgroundDarkness {
  /// L 0.148/0.187/0.239 — tối nhất. OLED tiết kiệm pin, phòng tối.
  ///
  /// Dẫn xuất từ `standard` bằng cách HẠ L của cả ba tầng 0.030 trong OKLCH,
  /// GIỮ nguyên C và H (249°/250°/248°). Không chọn tay bằng mắt.
  deep('Đậm', Color(0xFF020B17), Color(0xFF051424), Color(0xFF0B2134)),

  /// Mặc định hiện tại — `#06121E` / `#0B1B2B` / `#12283C`.
  /// L 0.178/0.217/0.269, C 0.031/0.038/0.047, H 249°/250°/248°.
  standard('Vừa', Color(0xFF06121E), Color(0xFF0B1B2B), Color(0xFF12283C)),

  /// L 0.208/0.247/0.299 — sáng hơn, dễ đọc nơi nhiều ánh sáng.
  ///
  /// Đây là mức sáng NHẤT còn an toàn: nâng thêm 0.010 nữa thì tab Hiểu
  /// (`#C38D17`, màu tối nhất trong bảng) rơi xuống 4.47:1 — dưới AA. Con số
  /// đó do `test/theme/background_darkness_test.dart` đo, không phải ước lượng.
  soft('Nhẹ', Color(0xFF0C1925), Color(0xFF122233), Color(0xFF193044));

  const BackgroundDarkness(this.label, this.base, this.elevated, this.modal);

  /// Nhãn tiếng Việt — UI hiển thị qua `context.uiText`.
  final String label;

  /// Level 0 — canvas.
  final Color base;

  /// Level 1 — card / dock / toolbar.
  final Color elevated;

  /// Level 2 — sheet / dialog.
  final Color modal;

  /// Dẫn xuất cho surface kính: kính lấy đúng ba mức nền của cùng mức đậm,
  /// để `glassDeep`/`glassSheet`/`glassCard` không lệch khỏi `base/elevated/
  /// modal` khi người dùng đổi mức (chúng vốn CÙNG giá trị ở bản `standard`).
  Color get glassDeep => base;
  Color get glassSheet => elevated;
  Color get glassCard => modal;

  /// Mức ngay dưới (dùng cho nút "đậm hơn" trong UI).
  BackgroundDarkness? get darker =>
      index == 0 ? null : BackgroundDarkness.values[index - 1];

  /// Mức ngay trên.
  BackgroundDarkness? get lighter =>
      index == BackgroundDarkness.values.length - 1
          ? null
          : BackgroundDarkness.values[index + 1];
}

/// Trạng thái runtime cho mức nền. Mặc định `standard` = không đổi gì so với
/// trước GLASS-TAB-003, nên mọi test cũ vẫn đo trên đúng `#12283C`.
///
/// Cố ý KHÔNG dùng `InheritedWidget`: nền được đọc trong hàng trăm `const`-free
/// getter ở nơi không có `BuildContext` (custom painter, service, theme builder).
/// `ValueNotifier` + `ValueListenableBuilder` ở gốc cây là đủ và rẻ.
abstract final class AppSurfaceTone {
  /// Mức đang chọn. Mặc định `standard`.
  static final ValueNotifier<BackgroundDarkness> level =
      ValueNotifier<BackgroundDarkness>(BackgroundDarkness.standard);

  /// Đọc nhanh mức hiện tại.
  static BackgroundDarkness get current => level.value;

  // ── Ba getter dùng thay cho `AppColors.bgBase` v.v. ở nơi cần ĐỔI THEO MỨC ──
  //
  // Chú ý: `AppColors.bgBase` vẫn là `static const` và vẫn dùng được — dùng nó
  // khi màu phải là HẰNG (trong `const` constructor). Ba getter này dùng khi
  // bề mặt phải phản ứng với lựa chọn của người dùng.
  static Color get base => current.base;
  static Color get elevated => current.elevated;
  static Color get modal => current.modal;
  static Color get glassDeep => current.glassDeep;
  static Color get glassSheet => current.glassSheet;
  static Color get glassCard => current.glassCard;

  /// Đặt mức. Tự bỏ qua nếu trùng (không rebuild vô ích).
  static void set(BackgroundDarkness next) {
    if (level.value == next) return;
    level.value = next;
  }

  /// Khôi phục mặc định — dùng trong test để không rò trạng thái giữa các case.
  @visibleForTesting
  static void reset() => level.value = BackgroundDarkness.standard;
}

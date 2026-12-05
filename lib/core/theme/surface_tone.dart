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
  /// L 0.105/0.142/0.195 — tối nhất. Hạ L của cả ba tầng 0.075 trong OKLCH,
  /// GIỮ nguyên C và H (250.1°/249.3°/248.1°). Không chọn tay bằng mắt.
  ///
  /// Vì sao 0.075 mà không phải 0.030 (bản đầu): 0.030 chỉ cho canvas tương
  /// phản **1.05×** so với mức Vừa — đo được, và đó là quá nhạt để mắt nhận
  /// ra. Ở 0.075 được **1.09×** cho canvas, còn card/modal tách rõ hơn nữa
  /// (1.14× / 1.21×) — người dùng thấy khác biệt thật khi bấm chọn.
  /// Không hạ sâu hơn: quá 0.080 thì canvas thành đen tuyền, mất hẳn sắc
  /// "đại dương sâu" (hue đo lại nhảy 5–6° do lượng tử 8-bit).
  deep('Đậm', Color(0xFF00040D), Color(0xFF000A19), Color(0xFF021629)),

  /// Mặc định hiện tại — `#06121E` / `#0B1B2B` / `#12283C`.
  /// L 0.178/0.217/0.269, C 0.031/0.038/0.047, H 248.9°/250.0°/247.8°.
  standard('Vừa', Color(0xFF06121E), Color(0xFF0B1B2B), Color(0xFF12283C)),

  /// L 0.267/0.306/0.360 — sáng hơn rõ rệt, dễ đọc nơi nhiều ánh sáng.
  ///
  /// Nâng L cả ba tầng 0.090. Đây là mức sáng **NHẤT còn an toàn**, và biên
  /// được đo chứ không phải đoán:
  ///
  ///   ΔL +0.090 → tab trên card 4.52:1  ✓ (vừa đủ AA)
  ///   ΔL +0.105 → tab trên card 4.27:1  ✗
  ///
  /// Tầng modal phải hạ RIÊNG, không theo base: ở `#293F55` thì năm màu phụ
  /// (success 3.90, warning 3.89, categoryGrammar 3.87, categoryPhoneme 3.98,
  /// categoryVideo 3.94) đều trượt AA 4.5 — vùng nhẹ nhất là nơi màu phụ chết
  /// đầu tiên, vì chúng vốn đã nhạt.
  ///
  /// `#1E354A` đưa màu tệ nhất lên 4.51:1 trong khi canvas giữ nguyên độ sáng
  /// để ba mức vẫn tách biệt. Con số này KHÔNG lấy bằng cách nhân hệ số RGB —
  /// cách đó (ra `#223447`) làm CHROMA rơi 0.0474 → 0.0415, lệch 0.0059, vượt
  /// ngưỡng 0.005 của test "chỉ dời L, giữ C và H", và CI đỏ đúng. Phải dựng
  /// lại bằng OKLCH: giữ nguyên C 0.0476 và H 247.9°, chỉ đặt L 0.320.
  ///
  /// Ràng buộc thật là **tab trên CARD**, không phải trên modal: thanh tab của
  /// shell dùng `AppSurfaceTone.elevated` (tầng 1); modal (tầng 2) chỉ chứa
  /// chữ thường. Bản đầu tôi đo nhầm trên modal nên tưởng trần là +0.035 —
  /// thực tế rộng gấp 2.5 lần. Số do `background_darkness_test.dart` đo.
  soft('Nhẹ', Color(0xFF1A2734), Color(0xFF203142), Color(0xFF1E354A));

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

// lib/core/theme/design_tokens.dart
//
// DESIGN-TOKENS-001 (owner 2026-11-24) — bộ token thiết kế DUY NHẤT cho
// Flutter, sinh từ kho tri thức `docs/skills/ui-ux-pro-max` và giữ tư duy
// của `docs/skills/frontend-design`.
//
// ── Vì sao có file này ────────────────────────────────────────────────────
// Trước đây theme trải rải ở 4 file (colors / typography / spacing / radius)
// nhưng KHÔNG có gì bắt buộc màn hình phải dùng. Kết quả đo được:
//   • 333 chỗ `Colors.grey[600..900]` — trên nền `#06121E` thì `grey[800]`
//     chỉ đạt tương phản 1.88:1, tức GẦN NHƯ VÔ HÌNH (WCAG cần ≥4.5 cho chữ,
//     ≥3.0 cho icon). Đây chính là "màu đang có vấn đề".
//   • 1052 chỗ `Colors.white` thay vì `AppColors.ivory` (`#F8F4EA`).
//   • `TextTheme` chỉ khai 9/15 slot ⇒ 6 slot rơi về mặc định Material
//     (Roboto, xám) ⇒ chữ "lạc tông" ở những màn không set style.
//   • Không có breakpoint tablet: `main_shell` chia đều 5 tab ở mọi bề rộng.
//
// ── Nguyên tắc của frontend-design được áp ở đây ─────────────────────────
// "Spend your boldness in one place. Let one element be the memorable thing,
//  keep everything around it quiet and disciplined."
//   → Một điểm nhấn duy nhất: **jade**. Không thêm accent mới. Màn càng nhiều
//     nút (AB loop, vừa đọc vừa tra từ điển) thì càng ít quyền dùng accent —
//     chỉ jade, còn lại là 3 mức ngà/xám đã kiểm tương phản.
//
// "Structural devices encode useful information rather than decorate it."
//   → Mỗi một trong 3 mức surface là một bậc thị giác thật (canvas/mặt nổi/
//     modal), không phải trang trí.
//
// ── Vì sao KHÔNG lấy palette của skill ───────────────────────────────────
// `design_system.py` trả về palette cho *landing page*, và trả về KHÁC NHAU
// mỗi lần chạy (indigo → orange). Màu phải là quyết định có chủ đích của
// thương hiệu, không phải mẫu sinh tự động. Skill được dùng làm bộ quy tắc
// và bài kiểm tra (xem `tool/design_lint.py`), không phải nguồn màu.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_radius.dart';
import 'app_spacing.dart';

/// Một vai màu kèm màu chữ đặt trên nó.
///
/// `on*` được TÍNH từ màu nền, không đoán: nền sáng → chữ tối, nền tối →
/// chữ sáng. Nhờ vậy không bao giờ có "chữ trắng trên vàng" (1.57:1) như
/// cấu hình cũ.
@immutable
class TokenColor {
  const TokenColor(this.color, {this.name = ''});

  final Color color;
  final String name;

  /// Độ sáng tương đối theo WCAG 2.1.
  double get luminance {
    double ch(int v) {
      final c = v / 255.0;
      return c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * ch((color.r * 255).round()) +
        0.7152 * ch((color.g * 255).round()) +
        0.0722 * ch((color.b * 255).round());
  }

  /// Màu chữ đặt trên [TokenColor] này — chọn trắng hay đen, cái nào tương
  /// phản cao hơn thì dùng.
  Color get onColor {
    final vsWhite = _contrast(Colors.white);
    final vsBlack = _contrast(Colors.black);
    return vsWhite >= vsBlack ? Colors.white : Colors.black;
  }

  double _contrast(Color other) {
    final a = luminance;
    final b = TokenColor(other).luminance;
    final hi = math.max(a, b);
    final lo = math.min(a, b);
    return (hi + 0.05) / (lo + 0.05);
  }

  /// Tương phản với một màu khác (dùng trong test/kiểm tra).
  double contrastWith(Color other) => _contrast(other);

  @override
  String toString() => 'TokenColor($name)';
}

/// Bộ token thiết kế — nguồn sự thật duy nhất cho màu, chữ, khoảng cách và
/// bố cục theo từng lớp thiết bị.
abstract final class DesignTokens {
  // ══ 1. MÀU ═══════════════════════════════════════════════════════════════
  //
  // 3 bậc surface + 3 mức chữ + 1 điểm nhấn. Không có màu thứ 8 nào được
  // thêm vào mà không đo tương phản (xem tool/design_lint.py).

  static const TokenColor canvas = TokenColor(AppColors.bgBase, name: 'canvas');
  static const TokenColor surfaceRaised =
      TokenColor(AppColors.surfaceElevated, name: 'surfaceRaised');
  static const TokenColor surfaceOverlay =
      TokenColor(AppColors.surfaceModal, name: 'surfaceOverlay');

  static const TokenColor textPrimary = TokenColor(AppColors.textPrimary, name: 'textPrimary');
  static const TokenColor textSecondary =
      TokenColor(AppColors.textSecondary, name: 'textSecondary');
  static const TokenColor textTertiary = TokenColor(AppColors.textMuted, name: 'textTertiary');

  /// Điểm nhấn DUY NHẤT của sản phẩm. Mọi vai khác (tab, trạng thái) chỉ là
  /// biến thể của cùng một họ ngọc bích khi ở màn đọc/tra từ.
  static const TokenColor accent = TokenColor(AppColors.jade, name: 'accent');

  static const List<TokenColor> tones = [
    textPrimary,
    textSecondary,
    textTertiary,
  ];

  static const List<TokenColor> surfaces = [canvas, surfaceRaised, surfaceOverlay];

  /// Chữ trên từng bậc surface — dùng thay cho `Colors.white` rải rác.
  static Color onSurface(int tier) => const [
        AppColors.textPrimary,
        AppColors.textPrimary,
        AppColors.textPrimary,
      ][tier.clamp(0, 2)];

  // ══ 2. CHỮ ═══════════════════════════════════════════════════════════════
  //
  // Thang chữ Apple HIG, mở rộng từ 9 lên ĐỦ 15 slot để không slot nào rơi
  // về mặc định Material. Mọi cỡ ≥ 11sp (repo có ratchet riêng).

  /// Thang chữ đầy đủ. Giá trị theo điểm (pt ≈ sp ở Flutter).
  static const Map<String, double> typeScale = {
    'displayLarge': 34,
    'displayMedium': 28,
    'displaySmall': 24,
    'headlineLarge': 22,
    'headlineMedium': 20,
    'headlineSmall': 18,
    'titleLarge': 17,
    'titleMedium': 16,
    'titleSmall': 15,
    'bodyLarge': 15,
    'bodyMedium': 14,
    'bodySmall': 13,
    'labelLarge': 13,
    'labelMedium': 12,
    'labelSmall': 11,
  };

  /// Độ cao dòng theo VAI, không theo cỡ — thứ giá trị này thật sự mã hoá.
  ///
  /// Chữ tiêu đề cần chặt (1.15–1.25) để khối tiêu đề đọc như một hình;
  /// chữ đọc (body) cần thoáng 1.5–1.75 cho người đọc lâu; nhãn nút cần
  /// 1.2 vì bấm chứ không đọc.
  static const Map<String, double> lineHeight = {
    'display': 1.15,
    'headline': 1.20,
    'title': 1.25,
    'body': 1.55,
    'label': 1.20,
  };

  /// Trọng lượng theo vai — 3 mức thay vì 5, để mắt phân cấp được.
  static const Map<String, FontWeight> weight = {
    'display': FontWeight.w800,
    'headline': FontWeight.w700,
    'title': FontWeight.w700,
    'body': FontWeight.w400,
    'label': FontWeight.w600,
  };

  /// Bề rộng tối đa của khối chữ đọc.
  ///
  /// Quy tắc 65–75ch của ngành; ở tablet nếu không chặn, dòng chữ kéo dài
  /// hết 1024pt thì mắt mất dấu khi nhảy dòng. 680 là giá trị đã dùng thành
  /// công ở `read_voice_settings_page` — dùng lại cho nhất quán.
  static const double readingMeasure = 680;

  // ══ 3. KHOẢNG CÁCH ═══════════════════════════════════════════════════════

  static const double space1 = AppSpacing.xs; // 4
  static const double space2 = AppSpacing.sm; // 8
  static const double space3 = AppSpacing.md; // 12
  static const double space4 = AppSpacing.lg; // 16
  static const double space5 = AppSpacing.xl; // 24
  static const double space6 = AppSpacing.xxl; // 32

  /// Nhịp dọc giữa các nhóm nội dung — 1 giá trị, không tùy nghi.
  static const double sectionGap = AppSpacing.xl;

  // ══ 4. BO GÓC ════════════════════════════════════════════════════════════

  static const double radiusControl = AppRadius.control;
  static const double radiusCard = AppRadius.card;
  static const double radiusSheet = AppRadius.sheet;

  // ══ 5. BỐ CỤC THEO LỚP THIẾT BỊ ══════════════════════════════════════════
  //
  // Apple HIG: compact < 600pt, regular ≥ 600pt (tablet), large ≥ 1024pt.

  static const double compactMax = 600;
  static const double regularMin = 600;
  static const double largeMin = 1024;

  static DeviceClass deviceClassOf(double width) {
    if (width >= largeMin) return DeviceClass.large;
    if (width >= regularMin) return DeviceClass.regular;
    return DeviceClass.compact;
  }

  /// Lề ngang của vùng nội dung theo lớp thiết bị.
  ///
  /// Điện thoại 16pt; tablet 24pt; màn lớn 32pt. Không dùng một số cho mọi
  /// cỡ — đó là lý do giao diện tablet hiện trông như điện thoại phóng to.
  static double gutter(DeviceClass cls) => switch (cls) {
        DeviceClass.compact => AppSpacing.lg,
        DeviceClass.regular => AppSpacing.xl,
        DeviceClass.large => AppSpacing.xxl,
      };

  /// Số cột lưới thẻ (thư viện, bộ từ).
  ///
  /// 1 · 2 · 3 — tăng theo chỗ có thật, không nhồi.
  static int gridColumns(DeviceClass cls) => switch (cls) {
        DeviceClass.compact => 1,
        DeviceClass.regular => 2,
        DeviceClass.large => 3,
      };

  /// Có nên chuyển thanh tab sang cột dọc bên trái không.
  ///
  /// Tablet đặt 5 tab dưới đáy là bắt ngón tay du lịch xa nhất có thể; đưa
  /// sang rail dọc thì ngón cái ở ngay cạnh nội dung. Từ `large` mới bật để
  /// không phá thói quen trên máy tính bảng nhỏ.
  static bool usesNavigationRail(DeviceClass cls) => cls == DeviceClass.large;

  /// Bề rộng tối đa cho khối nội dung đọc/soạn, để không có dòng chữ dài
  /// ngoài tầm mắt trên tablet.
  static double contentWidth(DeviceClass cls) => switch (cls) {
        DeviceClass.compact => double.infinity,
        DeviceClass.regular => readingMeasure,
        DeviceClass.large => readingMeasure + 120,
      };

  // ══ 6. ĐỘ NÉT CỦA BỀ MẶT KÍNH ═══════════════════════════════════════════

  /// Ba mức "thị giác" cho màn nhiều nút: chỉ mức 1 là có nền đặc, mức 2–3
  /// là đường kẻ/viền. Nhờ vậy trình phát AB loop hay màn vừa đọc vừa tra từ
  /// điển không biến thành một rừng nút cùng độ nổi.
  static const Map<String, double> emphasisAlpha = {
    'primary': 0.10,
    'secondary': 0.05,
    'tertiary': 0.0,
  };

  // ══ 7. TextTheme ĐẦY ĐỦ ══════════════════════════════════════════════════

  /// Sinh `TextTheme` từ [typeScale] — đủ 15 slot, không slot nào bỏ trống.
  static TextTheme textTheme({Color primary = AppColors.textPrimary}) {
    TextStyle style(String slot, Color color) {
      final role = switch (slot) {
        String s when s.startsWith('display') => 'display',
        String s when s.startsWith('headline') => 'headline',
        String s when s.startsWith('title') => 'title',
        String s when s.startsWith('body') => 'body',
        _ => 'label',
      };
      return TextStyle(
        fontSize: typeScale[slot],
        fontWeight: weight[role],
        height: lineHeight[role],
        color: color,
        letterSpacing: role == 'display' || role == 'headline' ? -0.4 : 0,
      );
    }

    return TextTheme(
      displayLarge: style('displayLarge', primary),
      displayMedium: style('displayMedium', primary),
      displaySmall: style('displaySmall', primary),
      headlineLarge: style('headlineLarge', primary),
      headlineMedium: style('headlineMedium', primary),
      headlineSmall: style('headlineSmall', primary),
      titleLarge: style('titleLarge', primary),
      titleMedium: style('titleMedium', primary),
      titleSmall: style('titleSmall', primary),
      bodyLarge: style('bodyLarge', AppColors.textSecondary),
      bodyMedium: style('bodyMedium', AppColors.textSecondary),
      bodySmall: style('bodySmall', AppColors.textTertiary),
      labelLarge: style('labelLarge', AppColors.textSecondary),
      labelMedium: style('labelMedium', AppColors.textSecondary),
      labelSmall: style('labelSmall', AppColors.textTertiary),
    );
  }
}

/// Lớp thiết bị theo bề rộng điểm ảnh logic — Apple HIG.
enum DeviceClass {
  /// Điện thoại dọc, điện thoại ngang cỡ nhỏ (< 600pt).
  compact,

  /// Máy tính bảng dọc / gập mở (600–1023pt).
  regular,

  /// Máy tính bảng ngang, desktop web (≥ 1024pt).
  large,
}

/// Truy cập lớp thiết bị từ cây widget.
extension DesignTokensContext on BuildContext {
  /// Lớp thiết bị suy ra từ bề rộng hiện tại.
  DeviceClass get deviceClass =>
      DesignTokens.deviceClassOf(MediaQuery.sizeOf(this).width);

  /// Lề ngang đúng cho lớp thiết bị hiện tại.
  double get deviceGutter => DesignTokens.gutter(deviceClass);
}

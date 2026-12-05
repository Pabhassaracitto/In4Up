// lib/core/theme/tab_accent.dart
//
// TAB-ACCENT-001 (owner 2026-11-24) — màu chủ đạo của TAB đang mở, phát xuống
// toàn bộ cây con bằng `InheritedWidget`.
//
// ── Vấn đề nó giải ────────────────────────────────────────────────────────
// `AppleGlassSurface` có tham số `accentTint`, nhưng mặc định là jade
// (`#53D6BD`). Chỉ thanh nav được truyền accent thật (main_shell.dart), còn
// MỌI sheet/dialog/panel rơi về jade. Kết quả: ở tab Đọc (xanh dương) mở bảng
// cài đặt lại ra màu xanh ngọc — màu không còn chức năng định vị.
//
// ── Vì sao InheritedWidget chứ không phải truyền tay ──────────────────────
// Có >100 điểm gọi showAppGlassModalSheet / showAppGlassDialog. Truyền
// `accent:` qua từng chỗ là 100 cơ hội để quên, và quên thì KHÔNG có lỗi biên
// dịch — chỉ lặng lẽ ra jade. Đặt accent vào cây widget thì mọi bề mặt con
// đọc được mà không phải sửa chỗ gọi nào.
//
// ── Vì sao KHÔNG bỏ jade ─────────────────────────────────────────────────
// Jade là màu ĐỘC QUYỀN của Sara (chat sheet, linh vật, câu trả lời của Sara).
// Khi jade xuất hiện ở mọi bề mặt, tín hiệu "đây là Sara" bị pha loãng. Nên:
//   • bề mặt thuộc một tab  → accent của tab đó
//   • bề mặt của Sara       → jade (giữ nguyên)
//   • bề mặt toàn cục (Cài đặt chung, About, xác nhận hệ thống)
//                           → jade (trung tính, có thương hiệu)

import 'package:flutter/widgets.dart';

import 'app_colors.dart';

/// Phát [accent] xuống cây con. `null` = không thuộc tab nào → dùng jade.
class TabAccentScope extends InheritedWidget {
  const TabAccentScope({
    super.key,
    required this.accent,
    required super.child,
  });

  /// Màu chủ đạo của tab đang mở. `null` = bề mặt toàn cục.
  final Color? accent;

  /// Accent đang có hiệu lực; `null` nếu ngoài mọi tab.
  static Color? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TabAccentScope>()?.accent;

  /// Accent để TÔ bề mặt: accent của tab, hoặc jade khi không thuộc tab nào.
  ///
  /// Dùng hàm này thay cho `AppColors.jade` ở mọi chỗ "mặc định" — nhờ vậy
  /// quy tắc phân vai chỉ nằm ở MỘT nơi.
  static Color surfaceTintOf(BuildContext context) =>
      maybeOf(context) ?? AppColors.jade;

  /// GLASS-TAB-001 — màu tab đã pha 45% jade.
  ///
  /// Đây là màu dùng cho **vân gương, quầng sáng, tay nắm** — những chỗ mà
  /// nếu dùng màu tab thuần thì bề mặt mất "chất Sara", còn nếu dùng jade
  /// thuần thì 5 tab lại giống hệt nhau. Pha 45% là điểm cân bằng, khoá bằng
  /// test ΔH trong `test/theme/glass_tab_harmony_test.dart`.
  ///
  /// Không thuộc tab nào (bề mặt toàn cục) ⇒ jade thuần, không pha.
  static Color glowTintOf(BuildContext context) {
    final accent = maybeOf(context);
    if (accent == null) return AppColors.jade;
    return Color.alphaBlend(AppColors.jade.withValues(alpha: 0.45), accent);
  }

  @override
  bool updateShouldNotify(TabAccentScope oldWidget) =>
      oldWidget.accent != accent;
}

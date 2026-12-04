import 'package:flutter/material.dart';

/// 3-tier Apple HIG Dark Mode color system & semantic workspace tokens.
///
/// GLASS-SYNC-001 (owner 2026-11-24) — nền tảng màu nay là **bảng màu Sara
/// (Jade · Deep Ocean)** thay cho xanh tím cũ:
///
///   * `#06121E` — đại dương sâu (canvas)
///   * `#0B1B2B` — mặt kính chìm (AppBar / dock / drawer / panel)
///   * `#12283C` — mặt kính nổi (card / sheet / dialog / bubble)
///   * `#53D6BD` — ngọc bích (jade): vân phản chiếu + viền sáng
///   * `#F8F4EA` — ngà (ivory): chữ chính
///   * `#F4C95D` — vàng Bodhi: điểm nhấn
///
/// Vì mọi bề mặt đều tối (L* thấp), chữ trắng/ngà KHÔNG BAO GIỜ chạm vào
/// vùng sáng chói — đây là gốc của luật «gương sáng không trùng chữ trắng»
/// (xem `app_glass.dart` — sàn tối tối thiểu 0.74 alpha).
abstract final class AppColors {
  // ── 3-Tier Elevated Dark Surfaces (Sara Jade palette) ──────────────────
  /// Level 0: Root Scaffold / canvas background — đại dương sâu.
  static const Color bgBase = Color(0xFF06121E);

  /// Level 1: Cards, workspace headers, bottom docks, toolbars.
  static const Color surfaceElevated = Color(0xFF0B1B2B);

  /// Level 2: Modal bottom sheets, dialogs, floating bubbles & popovers.
  static const Color surfaceModal = Color(0xFF12283C);

  // ── Sara Jade Glass tokens (single source of truth cho hiệu ứng gương) ──
  /// Đại dương sâu nhất — đáy gradient kính.
  static const Color glassDeep = Color(0xFF06121E);

  /// Mặt kính chìm — nền sheet Sara (`_kSheetBg` cũ trong chat Sara).
  static const Color glassSheet = Color(0xFF0B1B2B);

  /// Mặt kính nổi — nền card Sara (`_kCardBg` cũ trong chat Sara).
  static const Color glassCard = Color(0xFF12283C);

  /// Tầng trung gian đại dương (avatar Sara `#163148`).
  static const Color glassOceanMid = Color(0xFF163148);

  /// Ngọc bích — vân phản chiếu, viền sáng, con trỏ. Chữ sáng trên nền này
  /// đạt tương phản ≥ 8:1 nên dùng được cho cả chữ lẫn icon.
  static const Color jade = Color(0xFF53D6BD);

  /// Ngọc bích nhạt (highlight specular).
  static const Color jadeSoft = Color(0xFF8FE6D4);

  /// Ngà — chữ chính (thay trắng tinh để dịu mắt trên nền đại dương).
  static const Color ivory = Color(0xFFF8F4EA);

  /// Vàng Bodhi — điểm nhấn thứ cấp (huy hiệu, streak, icon Sara).
  static const Color gold = Color(0xFFF4C95D);

  // ── Semantic Workspace Accents ─────────────────────────────────────────
  static const Color accentPrimary = Color(0xFF6C63FF);
  static const Color accentListen = Color(0xFF6C63FF);
  static const Color accentSpeak = Color(0xFFB388FF);
  static const Color accentRead = Color(0xFF2196F3);
  static const Color accentWrite = Color(0xFF26C6DA);
  static const Color accentUnderstand = Color(0xFFFFB300);
  static const Color accentRemember = Color(0xFF4CAF50);

  // ── Status & Feedback ──────────────────────────────────────────────────
  static const Color success = Color(0xFF66BB6A);
  static const Color warning = Color(0xFFFFB300);
  static const Color danger = Color(0xFFEF5350);

  // ── Typography & Hairline Borders ──────────────────────────────────────
  static const Color textPrimary = Color(0xFFF8F4EA);
  static const Color textSecondary = Color(0xFFCBD5E1);
  static const Color textMuted = Color(0xFF94A3B8);

  /// 1px hairline border (`rgba(255, 255, 255, 0.07)`).
  static const Color borderSubtle = Color(0x12FFFFFF);
  static const Color borderStrong = Color(0x24FFFFFF);

  /// Viền ngọc bích của mặt kính (0.28 alpha) — luôn đủ mảnh để không thành
  /// mảng sáng lớn sau lưng chữ.
  static const Color borderJade = Color(0x4753D6BD);
}

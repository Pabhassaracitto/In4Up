// lib/core/theme/tab_palette.dart
//
// GLASS-TAB-001 (owner 2026-11-24) — phân màu 5 tab, hệ gương đặc biệt
// theo chuẩn Apple, với jade của Sara được ưu tiên *có chừng mực*.
//
// ── Vấn đề của bảng màu cũ ────────────────────────────────────────────────
// Năm tab dùng năm màu lấy từ Material (indigo, blue, amber, green) — đó là
// năm lựa chọn rời rạc, không phải một hệ. Đo được ba lỗi:
//
//   1. `accentListen #6C63FF` chỉ đạt **3.49:1** trên `surfaceModal`
//      ⇒ dưới ngưỡng AA 4.5:1. Chữ trên kính tab Nghe không đọc được.
//   2. Home dùng `Colors.white` — không phải một màu, mà là "không có màu".
//   3. Độ sáng/chroma mỗi màu một khác ⇒ khi nhìn 5 tab cạnh nhau, mắt đọc
//      chúng như 5 thương hiệu khác nhau chứ không phải một app.
//
// ── Cách sửa: một họ, khác hue ────────────────────────────────────────────
// Năm màu được sinh trong OKLCH với **cùng chroma C = 0.135** và **cùng độ
// tương phản đích 5.1:1** trên `surfaceModal`. Chỉ hue thay đổi. Nhờ vậy:
//   • nhìn như một bộ (cùng "độ đậm"), không phải năm màu ngẫu nhiên;
//   • mọi màu đạt AA trên mọi bậc nền kính;
//   • khoảng cách hue ≥ 40° ⇒ mắt phân biệt được, kể cả người mù màu đỏ-lục
//     ở mức trung bình (blue/amber/violet tách rõ khỏi green).
//
// ── Jade của Sara: ưu tiên có chừng mực ───────────────────────────────────
// Jade (#53D6BD, hue 178°) KHÔNG bị bỏ, và KHÔNG bị thay bằng màu tab ở các
// bề mặt của Sara. Nhưng nó cũng không còn tràn ra mọi bề mặt:
//
//   • Bề mặt của Sara (chat, linh vật, câu trả lời)   → jade (độc quyền)
//   • Bề mặt của tab (dock, sheet, panel, header)      → màu tab
//   • Tầng nền ambient (quầng sáng sau shell)          → 2/3 jade + 1/3 tab
//     ⇒ mọi tab vẫn nằm trong "đại dương ngọc bích", nhưng mỗi tab có
//       hướng sáng riêng. Đây là chỗ jade được ưu tiên có chừng mực.
//
// ── Vì sao tab Nhớ dùng green chứ không phải jade ─────────────────────────
// Jade và green chỉ cách nhau 28° hue — nếu tab Nhớ dùng jade, nó sẽ đọc
// thành "Sara" chứ không phải "Nhớ". Chọn green (150°) giữ jade độc quyền
// cho Sara, đúng yêu cầu "ưu tiên Sara nhưng có chừng mực".

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Một màu tab kèm các dẫn xuất đã tính sẵn — không call-site nào phải tự
/// trộn alpha, vì trộn tay là chỗ sinh ra "mỗi màn một sắc".
@immutable
class TabAccent {
  const TabAccent({
    required this.name,
    required this.color,
    required this.glow,
    required this.hue,
    required this.chroma,
  });

  /// Tên dùng trong test/log, không hiện cho người dùng.
  final String name;

  /// Màu chủ đạo — đã đo đạt AA trên mọi bậc nền kính.
  final Color color;

  /// Màu "quầng sáng": cùng hue, nhạt hơn — dùng cho lớp sheen/vân gương.
  final Color glow;

  /// Hue trong OKLCH (chỉ để test khoá khoảng cách màu).
  final double hue;

  /// Chroma trong OKLCH — bằng nhau cho cả 5 tab.
  final double chroma;

  /// Độ sáng tương đối WCAG 2.x — cùng công thức với Flutter `Color.luminance`
  /// và với `tool/gen_tab_palette.py`, nên con số trong test khớp con số trong
  /// công cụ sinh bảng.
  double get luminance => _relativeLuminance(color);

  /// Tương phản WCAG với một màu nền.
  double contrastWith(Color background) {
    final other = _relativeLuminance(background);
    final hi = luminance > other ? luminance : other;
    final lo = luminance > other ? other : luminance;
    return (hi + 0.05) / (lo + 0.05);
  }

  @override
  String toString() => 'TabAccent($name)';
}

/// Kênh sRGB (0..1) → tuyến tính, theo WCAG.
double _channel(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

/// Độ sáng tương đối WCAG của một màu (0 = đen, 1 = trắng).
double _relativeLuminance(Color color) =>
    0.2126 * _channel(color.r) +
    0.7152 * _channel(color.g) +
    0.0722 * _channel(color.b);

/// Bảng màu 5 tab — nguồn sự thật duy nhất.
abstract final class TabPalette {
  // Sinh trong OKLCH: C = 0.135, contrast đích 5.1:1 trên surfaceModal.
  // Không sửa tay từng mã — đổi hue rồi tính lại, xem
  // `tool/gen_tab_palette.py` (chạy lại sẽ ra đúng bảng dưới).

  /// Home — trung tính. Không phải "không có màu" mà là màu **trầm**:
  /// xám L=0.676, đủ sáng để làm chữ mà không chói.
  ///
  /// Năm khối dưới đây sinh bởi `tool/gen_tab_palette.py` (OKLCH, C=0.135,
  /// contrast đích 5.1:1 trên surfaceModal). Đừng sửa mã hex bằng tay —
  /// sửa hue trong tool rồi chạy lại.
  static const TabAccent home = TabAccent(
    name: 'home',
    color: Color(0xFF979797),
    glow: Color(0xFFB7B7B7),
    hue: 0,
    chroma: 0,
  );
  static const TabAccent listen = TabAccent(
    name: 'listen',
    color: Color(0xFFA886E1),
    glow: Color(0xFFBFACE6),
    hue: 300,
    chroma: 0.135,
  );
  static const TabAccent read = TabAccent(
    name: 'read',
    color: Color(0xFF419DE2),
    glow: Color(0xFF8ABEEA),
    hue: 245,
    chroma: 0.135,
  );
  static const TabAccent understand = TabAccent(
    name: 'understand',
    color: Color(0xFFC38D17),
    glow: Color(0xFFD4B279),
    hue: 80,
    chroma: 0.135,
  );
  static const TabAccent remember = TabAccent(
    name: 'remember',
    color: Color(0xFF4BA964),
    glow: Color(0xFF91C79B),
    hue: 150,
    chroma: 0.135,
  );
  static const List<TabAccent> all = [home, listen, read, understand, remember];

  /// Màu của Sara — độc quyền, không thuộc bảng tab.
  ///
  /// Đặt ở đây để test có thể khẳng định "không tab nào dùng jade".
  static const Color saraJade = AppColors.jade;

  /// Biến thể theo CHẾ ĐỘ CON của tab. Trước đây `_currentAccent` trả về
  /// `0xFFB388FF` / `0xFF26C6DA` / amber cho các chế độ con — đó lại là những
  /// màu thứ sáu, thứ bảy. Nay mọi chế độ con ở trong cùng hue của tab, chỉ
  /// đổi nhẹ độ sáng để vẫn đọc ra "cùng một tab".
  static Color forMode(TabAccent base, int modeIndex) {
    switch (modeIndex) {
      case 0:
        return base.color;
      case 1:
        // Chế độ con thứ nhất: sáng hơn một bậc, cùng hue.
        return base.glow;
      default:
        // Chế độ con thứ hai: bậc giữa — vẫn cùng hue, vẫn đọc ra "cùng tab",
        // nhưng phân biệt được với hai bậc trên. Trước đây chế độ này mượn
        // amber của tab Hiểu (`#FFB300`), tức là màu của tab khác rò rỉ sang.
        return Color.lerp(base.color, base.glow, 0.55) ?? base.glow;
    }
  }
}

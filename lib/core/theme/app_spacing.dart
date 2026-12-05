/// 8pt spatial grid & minimum touch target constants (Apple HIG ≥ 44×44pt).
abstract final class AppSpacing {
  static const double xxs = 2.0;
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;

  /// Apple HIG minimum interactive hit target (44×44pt).
  static const double minTouchTarget = 44.0;

  /// Bề rộng drawer thư viện (trái và phải) theo bề rộng màn hình.
  ///
  /// GLASS-TAB-003 — trước đây drawer Nghe đặt `width: screenWidth * 0.82`.
  /// Trên điện thoại 400pt thì 0.82 = 328pt (hợp lý), nhưng trên window/Linux
  /// 1920pt thì thành **1574pt** — drawer phủ gần hết màn, trông như một tấm
  /// bìa dày dán vào cạnh phải và che nội dung đang đọc.
  ///
  /// Nay: giữ 82% cho màn hẹp, nhưng chặn trần 420pt. 420 là bề rộng đọc
  /// thoải mái cho một danh sách — rộng hơn thì mắt phải quét ngang vô ích.
  static double drawerWidthFor(double screenWidth) {
    final pct = screenWidth * 0.82;
    return pct < 420.0 ? pct : 420.0;
  }
}

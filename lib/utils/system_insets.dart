// lib/utils/system_insets.dart
//
// SAFE-INSET-001 (2026-11-08) — chống hiện tượng "thanh nội dung / bottom bar
// chìm dưới thanh điều hướng của hệ thống" (Android gesture bar, 3-button nav,
// iOS home indicator).
//
// VÌ SAO CẦN: từ `targetSdk 35` (android/app/build.gradle.kts) Android 15 ép
// **edge-to-edge** — cửa sổ app vẽ TRÀN xuống dưới thanh điều hướng hệ
// thống.
// Bất kỳ widget nào neo bằng `Positioned(bottom: 0)` / `Padding(bottom: 84)`
// mà không cộng thêm vùng inset hệ thống sẽ bị **che một phần hoặc toàn bộ**.
// `Scaffold.bottomNavigationBar` thì Flutter tự chừa; nhưng thanh neo đáy tự
// dựng trong `Stack` (bar TTS của PDF, chú giải web reader, floating bar…)
// thì **KHÔNG** — phải tự cộng.
//
// QUY ƯỚC:
//   * Thanh/dock neo đáy ⇒ bọc `BottomSafeArea` (không tự viết SafeArea nữa,
//     để một nguồn sự thật duy nhất + test pin được).
//   * Widget `Positioned(bottom: N)` neo đáy ⇒ đổi `N` thành
//     `bottomInsetOffset(context, N)`.
//   * Padding đáy của nội dung để né thanh neo đáy ⇒ dùng `bottomInsetExtra`.
//
// Dùng `MediaQuery.paddingOf` (KHÔNG phải `viewPaddingOf`) cho khớp ngữ nghĩa
// của `SafeArea`: khi bàn phím mở, `padding.bottom` = 0 vì bàn phím đã phủ
// vùng thanh điều hướng, nên thanh neo đáy không bị đẩy lên 2 lần.
//
// ───────────────────────────────────────────────────────────────────────────────
// SAFE-EDGE-001 (THƯ 19, 2026-12-12) — vá đúng 4 lỗ hổng đo được trên helper này.
// Giao diện VẪN tràn màn hình (edge-to-edge, owner đã duyệt); chỉ nội dung/chữ/
// vùng chạm chừa vùng hệ thống. Bốn lỗ hổng dưới đây khiến "chừa vùng an toàn"
// đúng trên giấy nhưng SAI trên máy thật:
//
//   A. `viewPadding` vs `padding`. Khi status bar/nav bar bị ẩn (fullscreen có
//      chủ ý, bàn phím mở) hoặc khi cụm đáy của `Scaffold` đã ăn mất inset,
//      `padding` = 0 còn `viewPadding` ≠ 0. Cần "vùng bị hệ thống che" ⇒ phải
//      đọc `viewPadding` (safe-area SAU inset vẫn đúng, chỉ thành 0 khoảng đệm).
//   B. `displayFeatures`. Tai thỏ / cutout nằm NGANG (máy xoay ngang, tablet
//      khoét lỗ) nằm trong `MediaQuery.displayFeatures`, KHÔNG nằm trong
//      `padding`. `SafeArea` của Flutter cũng chừa cả `displayFeatures` — trước
//      đây helper chỉ chừa `padding` ⇒ rail/legend/nội dung lọt dưới cutout.
//   C. `viewInsets` (bàn phím). Sheet/panel neo đáy phải nâng LÊN trên bàn
//      phím, không chỉ chừa nav bar.
//   D. `maintainBottomViewPadding`. `Scaffold.bottomNavigationBar` /
//      persistent footer của Flutter giữ inset đáy khi bàn phím mở; helper cũ
//      coi như "bàn phím đã phủ" nên có thể cộng đúp. Thêm dạng `*Stable` cho
//      nơi neo vào đáy CỦA MỘT Ô (bottom nav/persistent footer).
//
// Nguyên tắc chống cộng đúp (quan trọng hơn cả 4 điều trên): một inset chỉ được
// chừa MỘT lần trên đường từ gốc tới widget. `Scaffold.body` đã bị Flutter cắt
// inset đáy khi có `bottomNavigationBar`/`persistentFooterButtons`; do đó helper
// dùng `padding` (đã trừ phần cụm đáy đã ăn) chứ KHÔNG dùng `viewPadding` mù
// quáng. Nơi đọc `viewPadding` phải là nơi KHÔNG nằm dưới cụm đáy (ngăn kéo,
// route toàn màn hình, overlay root).

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Vùng chiếm đáy của thanh điều hướng hệ thống (0 nếu không có).
///
/// Đọc `padding` (KHÔNG phải `viewPadding`) là CỐ Ý: ở trong `Scaffold.body`,
/// `padding.bottom` đã trừ phần `bottomNavigationBar`/persistent footer đã ăn,
/// nên thanh neo đáy nằm trong body không bị cộng đúp. KHÔNG có biến thể đọc
/// `viewPadding` cho cạnh đáy: widget nằm dưới `SafeArea`/`Scaffold` đã được
/// chừa một lần, đọc thêm `viewPadding` là cộng đúp (xem [systemTopInset] cho
/// ngoại lệ DUY NHẤT — thanh tự dựng ở đỉnh, nơi `Scaffold` không hề chừa).
double systemBottomInset(BuildContext context) =>
    MediaQuery.paddingOf(context).bottom;

/// Vùng đỉnh bị status bar / khe tai thỏ chiếm (0 nếu không có).
///
/// Dùng `viewPadding` chứ không phải `padding`: đây là "bao nhiêu chỗ bị chiếm"
/// để một thanh TỰ DỰNG (không phải `Scaffold.appBar`) chừa ra. `padding` có thể
/// đã bị `Scaffold` cắt mất (body) hoặc = 0 khi thanh trạng thái đang ẩn — cả
/// hai trường hợp đều làm thanh tự dựng chui xuống dưới vùng giờ/pin.
///
/// ⚠️ CHỈ dùng cho thanh nằm NGOÀI `Scaffold.appBar` và ngoài mọi `SafeArea`:
/// nơi đã chừa đỉnh rồi thì hàm này trả ~0 (SafeArea/Scaffold gỡ cả `padding`
/// lẫn `viewPadding`), còn nơi CHƯA chừa thì `padding.top` vẫn có thể = 0 dù
/// vẫn bị status bar che — đó chính là lý do phải có hàm này.
double systemTopInset(BuildContext context) =>
    MediaQuery.viewPaddingOf(context).top;

/// Vùng đáy của BÀN PHÍM (0 khi bàn phím đóng).
///
/// Sheet/panel neo đáy phải nâng lên trên bàn phím, nếu không ô nhập cuối bị
/// che. `viewInsets` đã bao gồm vùng thanh điều hướng mà bàn phím phủ lên, nên
/// dùng [keyboardAwareBottomOffset] thay vì tự cộng cả hai.
double systemKeyboardInset(BuildContext context) =>
    MediaQuery.viewInsetsOf(context).bottom;

/// Vùng bị chừa ở MỘT CẠNH ngang (tai thỏ / cutout / thanh điều hướng dọc),
/// 0 nếu không có.
///
/// `MediaQuery.padding` đã bao gồm phần cutout hệ thống báo vào `WindowInsets`
/// — nhưng KHÔNG phải lúc nào cũng vậy: một số máy chỉ báo cutout qua
/// `displayFeatures` (foldable, tablet khoét lỗ) và để `padding` = 0. Vì vậy
/// lấy `max(padding, phần displayFeature LỌT VÀO cửa sổ hiện tại)`.
///
/// Chỉ tính `displayFeature` có giao với cửa sổ: ở desktop/multi-window, feature
/// có thể nằm ngoài cửa sổ (toạ độ màn hình) — cộng bừa sẽ tạo khoảng trống
/// không có lý do.
double systemHorizontalInset(BuildContext context, {bool left = true}) {
  final media = MediaQuery.maybeOf(context);
  if (media == null) return 0;
  final fromPadding = left ? media.padding.left : media.padding.right;
  final window = Rect.fromLTWH(0, 0, media.size.width, media.size.height);
  var fromFeatures = 0.0;
  for (final feature in media.displayFeatures) {
    final overlap = feature.bounds.intersect(window);
    if (overlap.isEmpty) continue;
    // CHỈ tính feature THẬT SỰ dính mép đang xét. Thiếu bước này thì một
    // cutout ở mép TRÁI cũng "lọt vào cửa sổ" và bị tính cho mép PHẢI thành
    // `width - overlap.left` = cả chiều rộng màn hình ⇒ chừa một dải trống
    // bằng nửa màn hình (và test đơn vị đỏ: mong 0, ra 800).
    if (left) {
      if (overlap.left > 0) continue;
      fromFeatures = math.max(fromFeatures, overlap.right);
    } else {
      if (overlap.right < media.size.width) continue;
      fromFeatures = math.max(fromFeatures, media.size.width - overlap.left);
    }
  }
  return math.max(fromPadding, fromFeatures);
}

/// `EdgeInsets` cho `Positioned`/`Padding` khi phải nằm trên cả thanh điều
/// hướng LẪN bàn phím: `base + max(nav, keyboard)`.
///
/// Cộng `nav + keyboard` là SAI (bàn phím vốn đã phủ vùng nav) ⇒ hở một khoảng
/// đúng bằng chiều cao thanh điều hướng.
double keyboardAwareBottomOffset(BuildContext context, [double base = 0]) {
  final media = MediaQuery.maybeOf(context);
  if (media == null) return base < 0 ? 0 : base;
  final inset = math.max(media.padding.bottom, media.viewInsets.bottom);
  final value = base + inset;
  return value < 0 ? 0 : value;
}

/// Giá trị `bottom` cho `Positioned`: [base] + inset hệ thống, clamp ≥ 0.
double bottomInsetOffset(BuildContext context, [double base = 0]) {
  final value = base + systemBottomInset(context);
  return value < 0 ? 0 : value;
}

/// `EdgeInsets` đáy đã cộng inset hệ thống (giữ nguyên các cạnh khác).
EdgeInsets bottomInsetExtra(BuildContext context, EdgeInsets base) =>
    base + EdgeInsets.only(bottom: systemBottomInset(context));

/// Bọc thanh/dock neo đáy: luôn chừa đúng vùng thanh điều hướng hệ thống.
///
/// [minimum] — sàn tối thiểu (ví dụ 8 để thanh không dính sát mép trên
/// máy không có thanh điều hướng).
///
/// [keyboardAware] (SAFE-EDGE-001) — khi BẬT, vùng chừa = `max(nav, bàn phím)`
/// thay vì chỉ `nav`. Dùng cho dock có ô nhập/tìm kiếm: bàn phím mở mà dock chỉ
/// chừa nav bar thì ô nhập nằm sau bàn phím. Mặc định TẮT để không đổi hành vi
/// của các thanh không có ô nhập (tránh đẩy thanh lên vô ích khi đang gõ ở nơi
/// khác trên màn).
class BottomSafeArea extends StatelessWidget {
  const BottomSafeArea({
    super.key,
    required this.child,
    this.minimum = 0,
    this.keyboardAware = false,
    this.includeHorizontal = false,
  });

  final Widget child;
  final double minimum;
  final bool keyboardAware;
  final bool includeHorizontal;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.maybeOf(context);
    // `keyboardAware` = "bao nhiêu đáy đang bị chiếm": thanh điều hướng
    // (`padding`) hoặc bàn phím (`viewInsets`) — lấy MAX, không cộng.
    // KHÔNG dùng `viewPadding` ở đây: khi bàn phím mở, `Scaffold` (chế độ
    // resize mặc định) đã thu body lại ⇒ cộng thêm sẽ đẩy thanh lên vô ích.
    final inset = media == null
        ? 0.0
        : keyboardAware
            ? math.max(media.padding.bottom, media.viewInsets.bottom)
            : media.padding.bottom;
    final pad = inset > minimum ? inset : minimum;
    final left = includeHorizontal && media != null
        ? systemHorizontalInset(context, left: true)
        : 0.0;
    final right = includeHorizontal && media != null
        ? systemHorizontalInset(context, left: false)
        : 0.0;
    // Padding 0 vẫn trả về widget con nguyên vẹn (không tạo thêm layout layer
    // khi máy không có thanh điều hướng) — giữ chi phí bằng 0 ở trường hợp phổ
    // biến trên desktop/web.
    if (pad <= 0 && left <= 0 && right <= 0) return child;
    return Padding(
      padding: EdgeInsets.only(left: left, right: right, bottom: pad),
      child: child,
    );
  }
}

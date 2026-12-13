// lib/utils/system_bars.dart
//
// SAFE-EDGE-001 (THƯ 19) — style thanh trạng thái / thanh điều hướng đi theo
// BỀ MẶT THẬT đang hiện, không theo một giả định "app luôn tối".
//
// HUB review 2026-12-13 chỉ ra: bản đầu đặt icon SÁNG + `contrastEnforced =
// false` cố định cho cả app. Nhưng màn PDF đổi nền quanh trang theo chủ đề đọc
// (`PdfReaderTheme.day` `#E6E6E9`, `sepia` `#C9B48F`) và #356 (THƯ-10) đang mở
// rộng nền sáng/sepia. Icon trắng trên `#E6E6E9` = **1.25:1** ⇒ vô hình; còn
// tắt lớp bảo vệ của hệ thống trên mọi bề mặt là tắt bảo vệ mù quáng.
//
// HUB nghiệm thu 2026-12-13 (lượt 2) chỉ ra tiếp ba chỗ SAI của bản "một màu":
//  1. `pdf_reader_screen` bọc TOÀN route bằng màu CANVAS. Nhưng khi chrome hiện,
//     `PdfToolbar` nằm `Positioned(top: 0)` và tô tầng `elevated` của bảng màu
//     (mặc định `#0B1B2B`) *gồm cả* `systemTopInset` ⇒ pixel sau status bar là
//     TOOLBAR, không phải canvas. Icon tối (chọn cho canvas ngày) trên nền tối.
//  2. Thanh ĐÁY thì ngược lại: khi chrome ẩn, thanh TTS trượt xuống dưới màn
//     hình nên pixel sau thanh điều hướng là CANVAS. Status và navigation bar
//     là HAI bề mặt khác nhau, phải chọn độc lập.
//  3. Route tối (`AiChatScreen` push từ `_openSara`) nằm TRÊN PDF: registry cũ
//     vẫn giữ bề mặt PDF cho tới `dispose` ⇒ thanh tối trên nền tối.
//
// Bốn tầng ở đây:
//  1. `SystemBarSurface` (`surface_brightness.dart`) — LOGIC THUẦN: màu nền ⇒
//     icon sáng/tối + có bật lớp bảo vệ hay không (test đơn vị WCAG).
//  2. `SystemBarsRegistry` — các LỚP đang sống; mỗi lớp khai báo **độc lập**
//     bề mặt đỉnh và bề mặt đáy; lớp ĐĂNG KÝ SAU CÙNG thắng (route phủ lên
//     route). Giá trị `null` = "lớp này không biết" ⇒ rơi xuống lớp dưới, cuối
//     cùng là nền app.
//  3. `SystemBarStyleScope` — widget khai báo; `topBackgroundArgb`/
//     `bottomBackgroundArgb` là phần "bề mặt thật": thanh nào đang bị lớp phủ
//     (toolbar/thanh TTS) che thì khai màu CỦA LỚP PHỦ đó, không phải canvas.
//  4. `applySystemBarsStyle()` — nói với hệ thống (platform channel).
//
// Nhờ tầng 3, route phủ lên (AiChat, dialog toàn màn hình…) chỉ cần MỘT scope
// khai báo nền của nó là cả hai thanh tự đúng — không phải sửa từng call-site.

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, visibleForTesting;
import 'package:flutter/services.dart' show SystemChrome, SystemUiOverlayStyle;
import 'package:flutter/widgets.dart';

import 'surface_brightness.dart';

/// Nền mặc định của app khi không bề mặt nào khai báo — trùng `bgBase` của
/// bảng màu app (`#06121E`, mức "Vừa" của `BackgroundDarkness.standard`).
///
/// Hằng số ở đây thay vì import bảng màu để tệp này chỉ phụ thuộc Flutter core;
/// nhóm `SystemBarSurface` trong `test/system/bottom_nav_inset_test.dart` so nó
/// với `bgBase` thật trong bảng màu app, nên đổi bảng màu mà quên chỗ này thì test đỏ,
/// không im lặng lệch.
const int kDefaultSystemBarBackground = 0xFF06121E;

/// Một lớp bề mặt: nền nằm sau thanh TRÊN và nền nằm sau thanh ĐÁY.
///
/// Hai cạnh **độc lập** (HUB nghiệm thu lượt 2): PDF ngày có toolbar tối ở
/// đỉnh nhưng canvas sáng ở đáy ⇒ hai thanh phải chọn icon khác nhau.
/// `null` = lớp này không biết bề mặt cạnh đó ⇒ kế thừa lớp dưới.
class SystemBarLayer {
  const SystemBarLayer({required this.top, required this.bottom});

  /// Lớp khai báo một màu cho cả hai thanh (đa số màn: nền đồng nhất).
  const SystemBarLayer.uniform(int backgroundArgb)
      : top = backgroundArgb,
        bottom = backgroundArgb;

  final int? top;
  final int? bottom;

  @override
  bool operator ==(Object other) =>
      other is SystemBarLayer && other.top == top && other.bottom == bottom;

  @override
  int get hashCode => Object.hash(top, bottom);

  @override
  String toString() => 'SystemBarLayer(top: $top, bottom: $bottom)';
}

/// Các lớp bề mặt đang sống, xếp theo thứ tự đăng ký.
///
/// `List` + "phần tử cuối thắng" (không phải `Set`): hai route cùng nền sáng mở
/// chồng nhau thì đóng cái trên phải quay lại đúng cái dưới, kể cả khi hai màu
/// giống nhau (đăng ký trùng vẫn phải đếm).
abstract final class SystemBarsRegistry {
  static final List<SystemBarLayer> _registered = <SystemBarLayer>[];

  /// Màu nền cho thanh TRÊN lúc này (đã kế thừa lớp dưới nếu lớp trên `null`).
  static int get resolvedTop => _resolve((layer) => layer.top);

  /// Màu nền cho thanh ĐÁY lúc này (đã kế thừa lớp dưới nếu lớp trên `null`).
  static int get resolvedBottom => _resolve((layer) => layer.bottom);

  static int _resolve(int? Function(SystemBarLayer) side) {
    for (var i = _registered.length - 1; i >= 0; i--) {
      final value = side(_registered[i]);
      if (value != null) return value;
    }
    return kDefaultSystemBarBackground;
  }

  /// Số lớp đang đăng ký (test + chẩn đoán).
  @visibleForTesting
  static int get depth => _registered.length;

  /// Đăng ký một lớp; trả về khi nào nên gọi [remove].
  static void add(SystemBarLayer layer) => _registered.add(layer);

  /// Bỏ **một** lần đăng ký của đúng lớp này (từ cuối lên).
  ///
  /// Bỏ theo giá trị chứ không theo index: `dispose` của route dưới có thể chạy
  /// sau route trên trong lúc pop, nên index đã lệch.
  static void remove(SystemBarLayer layer) {
    final index = _registered.lastIndexOf(layer);
    if (index >= 0) _registered.removeAt(index);
  }

  /// Chỉ dùng trong test — dọn trạng thái toàn cục giữa các ca.
  @visibleForTesting
  static void reset() => _registered.clear();
}

/// Style đã đặt gần nhất, để không gọi platform channel trùng.
///
/// KHÔNG phải cờ "đặt một lần rồi thôi": bề mặt đổi thì [applySystemBarsStyle]
/// phải gọi lại — đó chính là phần sửa của lần này.
String? _lastAppliedKey;

/// Cửa sau CHỈ để test: quên style đã đặt để ca kế tiếp bắt được payload thật.
/// Không dùng trong mã sản phẩm.
abstract final class SystemBarsDebug {
  @visibleForTesting
  static void resetStyleCacheForTest() => _lastAppliedKey = null;
}

/// Nói với hệ thống style thanh trạng thái / thanh điều hướng cho bề mặt hiện
/// tại (hoặc cho [topBackgroundArgb]/[bottomBackgroundArgb] nếu truyền vào).
///
/// Giữ hai quyết định Owner đã duyệt: **tràn màn hình** (không bật/tắt
/// edge-to-edge ở đây — Android 15 đã ép sẵn) và **thanh trong suốt** để nền app
/// phủ tới mép thay vì một dải màu lạ.
void applySystemBarsStyle({int? topBackgroundArgb, int? bottomBackgroundArgb}) {
  if (kIsWeb) return;
  if (!(defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS)) {
    return;
  }

  // `SystemBarStyleScope` gọi hàm này trong `initState` (chưa có context hợp
  // lệ để đọc `MediaQuery`) ⇒ chỉ đọc registry. Vì vậy MỌI chỗ cần style khác
  // nền app phải đi qua scope, không gọi trực tiếp hàm này với màu riêng.
  final top = SystemBarSurface.forBackground(
      topBackgroundArgb ?? SystemBarsRegistry.resolvedTop);
  final bottom = SystemBarSurface.forBackground(
      bottomBackgroundArgb ?? SystemBarsRegistry.resolvedBottom);
  final key = 'T:${top.luminance.name}|${top.contrastEnforced}'
      '|B:${bottom.luminance.name}|${bottom.contrastEnforced}';
  if (key == _lastAppliedKey) return;
  _lastAppliedKey = key;

  const transparent = Color(SystemBarSurface.transparentArgb);
  final topIcon = top.iconIsLight ? Brightness.light : Brightness.dark;
  final bottomIcon = bottom.iconIsLight ? Brightness.light : Brightness.dark;

  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: transparent,
      statusBarIconBrightness: topIcon,
      // iOS đọc trường này với nghĩa NGƯỢC: `dark` ⇒ icon thanh trạng thái SÁNG.
      statusBarBrightness:
          top.iconIsLight ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: transparent,
      systemNavigationBarDividerColor: transparent,
      systemNavigationBarIconBrightness: bottomIcon,
      // Nền tối do app TỰ vẽ ⇒ lớp phủ của hệ thống chỉ tạo dải xám dưới thanh
      // 3 nút. Nền sáng (PDF day/sepia, web) ⇒ để hệ thống tự bảo vệ.
      systemNavigationBarContrastEnforced: bottom.contrastEnforced,
      systemStatusBarContrastEnforced: top.contrastEnforced,
    ),
  );
}

/// Khai báo "vùng này có nền … cho thanh hệ thống".
///
/// Đăng ký khi `initState`/đổi màu, gỡ khi `dispose` ⇒ rời màn sáng thì style
/// tự quay về bề mặt bên dưới (cuối cùng là nền app tối), không cần màn nào
/// nhớ "trả lại style".
class SystemBarStyleScope extends StatefulWidget {
  const SystemBarStyleScope({
    super.key,
    required this.backgroundArgb,
    this.topBackgroundArgb,
    this.bottomBackgroundArgb,
    required this.child,
  });

  /// Màu nền THẬT của bề mặt (không phải màu theme) — dùng cho cả hai thanh
  /// khi không khai báo riêng cạnh nào.
  final int backgroundArgb;

  /// Bề mặt riêng cho thanh TRÊN — dùng khi lớp phủ đỉnh (toolbar/app bar) có
  /// màu khác canvas phía sau thanh đáy.
  final int? topBackgroundArgb;

  /// Bề mặt riêng cho thanh ĐÁY.
  final int? bottomBackgroundArgb;

  final Widget child;

  @override
  State<SystemBarStyleScope> createState() => _SystemBarStyleScopeState();
}

class _SystemBarStyleScopeState extends State<SystemBarStyleScope> {
  late SystemBarLayer _registered;

  SystemBarLayer _layerOf(SystemBarStyleScope widget) => SystemBarLayer(
        top: widget.topBackgroundArgb ?? widget.backgroundArgb,
        bottom: widget.bottomBackgroundArgb ?? widget.backgroundArgb,
      );

  void _reregister(SystemBarLayer next) {
    SystemBarsRegistry.remove(_registered);
    _registered = next;
    SystemBarsRegistry.add(_registered);
    // Không cần xoá cache: nếu style sau khi đổi TRÙNG style đang áp thì gửi
    // lại là vô nghĩa (hệ thống đã đúng), còn khác thì cache không chặn.
    applySystemBarsStyle();
  }

  @override
  void initState() {
    super.initState();
    _registered = _layerOf(widget);
    SystemBarsRegistry.add(_registered);
    applySystemBarsStyle();
  }

  @override
  void didUpdateWidget(SystemBarStyleScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _layerOf(widget);
    if (next == _registered) return;
    // Đổi chủ đề đọc (PDF day ⇄ sepia ⇄ dark) hoặc ẩn/hiện chrome tại chỗ:
    // thay đăng ký, không thêm — nếu thêm thì mỗi lần đổi lại chồng thêm một
    // lớp và rời màn sẽ không trả được style.
    _reregister(next);
  }

  @override
  void dispose() {
    SystemBarsRegistry.remove(_registered);
    // Lớp dưới trùng style đang áp ⇒ không cần gửi lại; khác ⇒ gửi bình thường.
    applySystemBarsStyle();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

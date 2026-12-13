// lib/utils/system_bars.dart
//
// SAFE-EDGE-001 (THƯ 19) — style thanh trạng thái / thanh điều hướng đi theo
// BỀ MẶT THẬT đang hiện, không theo một giả định "app luôn tối".
//
// HUB review 2026-12-13 chỉ ra: bản đầu đặt icon SÁNG + `contrastEnforced =
// false` cố định cho cả app. Nhưng màn PDF đổi nền quanh trang theo chủ đề đọc
// (`PdfReaderTheme.day` `#E6E6E9`, `sepia` `#C9B48F`) và #356 (THƯ-10) đang mở
// rộng nền sáng/sepia. Icon trắng trên `#E6E6E9` = **1.16:1** ⇒ vô hình; còn
// tắt lớp bảo vệ của hệ thống trên mọi bề mặt là tắt bảo vệ mù quáng.
//
// Ba tầng ở đây:
//  1. `SystemBarSurface` (trong `surface_brightness.dart`) — LOGIC THUẦN: màu
//     nền ⇒ icon sáng/tối + có bật lớp bảo vệ hay không (test đơn vị WCAG).
//  2. `SystemBarsRegistry` — các bề mặt đang sống, bề mặt ĐĂNG KÝ SAU CÙNG
//     thắng (màn phủ lên màn). Rời màn ⇒ trả lại bề mặt trước, hết ⇒ nền app.
//  3. `applySystemBarsStyle()` — nói với hệ thống (platform channel).
//
// Vì sao dùng registry thay vì mỗi màn tự gọi: rời màn PDF (nền sáng) mà không
// ai trả style về thì icon tối nằm lại trên nền tối của shell — đúng lỗi "thanh
// hệ thống không nhìn rõ" nhưng theo chiều ngược. Registry làm việc trả lại đó
// tự động khi `dispose`.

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

/// Các bề mặt đang sống, xếp theo thứ tự đăng ký.
///
/// `List` + "phần tử cuối thắng" (không phải `Set`): hai route cùng nền sáng mở
/// chồng nhau thì đóng cái trên phải quay lại đúng cái dưới, kể cả khi hai màu
/// giống nhau (đăng ký trùng vẫn phải đếm).
abstract final class SystemBarsRegistry {
  static final List<int> _registered = <int>[];

  /// Màu nền mà thanh hệ thống PHẢI dùng lúc này.
  static int get resolvedBackground =>
      _registered.isEmpty ? kDefaultSystemBarBackground : _registered.last;

  /// Số bề mặt đang đăng ký (test + chẩn đoán).
  @visibleForTesting
  static int get depth => _registered.length;

  /// Đăng ký một bề mặt; trả về khi nào nên gọi [remove].
  static void add(int backgroundArgb) => _registered.add(backgroundArgb);

  /// Bỏ **một** lần đăng ký của đúng màu này (từ cuối lên).
  ///
  /// Bỏ theo giá trị chứ không theo index: `dispose` của route dưới có thể chạy
  /// sau route trên trong lúc pop, nên index đã lệch.
  static void remove(int backgroundArgb) {
    final index = _registered.lastIndexOf(backgroundArgb);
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
/// tại (hoặc cho [backgroundArgb] nếu truyền vào).
///
/// Giữ hai quyết định Owner đã duyệt: **tràn màn hình** (không bật/tắt
/// edge-to-edge ở đây — Android 15 đã ép sẵn) và **thanh trong suốt** để nền app
/// phủ tới mép thay vì một dải màu lạ.
void applySystemBarsStyle({int? backgroundArgb}) {
  if (kIsWeb) return;
  if (!(defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS)) {
    return;
  }

  // `SystemBarStyleScope` gọi hàm này trong `initState` (chưa có context hợp
  // lệ để đọc `MediaQuery`) ⇒ chỉ đọc registry. Vì vậy MỌI chỗ cần style khác
  // nền app phải đi qua scope, không gọi trực tiếp hàm này với màu riêng.
  final surface = SystemBarSurface.forBackground(
      backgroundArgb ?? SystemBarsRegistry.resolvedBackground);
  final key = '${surface.luminance.name}|${surface.iconIsLight}|'
      '${surface.contrastEnforced}';
  if (key == _lastAppliedKey) return;
  _lastAppliedKey = key;

  final iconBrightness =
      surface.iconIsLight ? Brightness.light : Brightness.dark;
  const transparent = Color(SystemBarSurface.transparentArgb);

  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: transparent,
      statusBarIconBrightness: iconBrightness,
      // iOS đọc trường này với nghĩa NGƯỢC: `dark` ⇒ icon thanh trạng thái SÁNG.
      statusBarBrightness:
          surface.iconIsLight ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: transparent,
      systemNavigationBarDividerColor: transparent,
      systemNavigationBarIconBrightness: iconBrightness,
      // Nền tối do app TỰ vẽ ⇒ lớp phủ của hệ thống chỉ tạo dải xám dưới thanh
      // 3 nút. Nền sáng (PDF day/sepia, web) ⇒ để hệ thống tự bảo vệ.
      systemNavigationBarContrastEnforced: surface.contrastEnforced,
      systemStatusBarContrastEnforced: surface.contrastEnforced,
    ),
  );
}

/// Khai báo "vùng này có nền [backgroundArgb]" cho thanh hệ thống.
///
/// Đăng ký khi `initState`/đổi màu, gỡ khi `dispose` ⇒ rời màn sáng thì style
/// tự quay về bề mặt bên dưới (cuối cùng là nền app tối), không cần màn nào
/// nhớ "trả lại style".
class SystemBarStyleScope extends StatefulWidget {
  const SystemBarStyleScope({
    super.key,
    required this.backgroundArgb,
    required this.child,
  });

  /// Màu nền THẬT của bề mặt (không phải màu theme).
  final int backgroundArgb;

  final Widget child;

  @override
  State<SystemBarStyleScope> createState() => _SystemBarStyleScopeState();
}

class _SystemBarStyleScopeState extends State<SystemBarStyleScope> {
  late int _registered;

  @override
  void initState() {
    super.initState();
    _registered = widget.backgroundArgb;
    SystemBarsRegistry.add(_registered);
    applySystemBarsStyle();
  }

  @override
  void didUpdateWidget(SystemBarStyleScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.backgroundArgb == widget.backgroundArgb) return;
    // Đổi chủ đề đọc (PDF day ⇄ sepia ⇄ dark) tại chỗ: thay đăng ký, không
    // thêm — nếu thêm thì mỗi lần đổi màu lại chồng thêm một lớp.
    SystemBarsRegistry.remove(_registered);
    _registered = widget.backgroundArgb;
    SystemBarsRegistry.add(_registered);
    applySystemBarsStyle();
  }

  @override
  void dispose() {
    SystemBarsRegistry.remove(_registered);
    applySystemBarsStyle();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// PSRC-UPDATE-001 — tự kiểm tra bản mới khi mở app.
//
// Vì sao phải trì hoãn chứ không kiểm tra ngay: lúc `main()` vừa chạy xong
// `runApp`, cây widget chưa dựng, chưa có Navigator để mở sheet. Mở sheet
// vào đúng khoảnh khắc người dùng đang chờ màn đầu hiện ra là trải nghiệm
// tệ nhất có thể — họ chưa thấy app đã thấy hộp thoại.
//
// Nên chờ một nhịp: ưu tiên frame đầu + một khoảng lặng ngắn. Nếu app bị
// đóng trong khoảng đó thì không có gì xảy ra — đúng ý.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../services/update_check_service.dart';
import 'update_available_dialog.dart';

/// Navigator key toàn cục — app đã có một cái, nhưng nó nằm trong `main.dart`
/// và việc truyền nó xuống đây sẽ tạo vòng import. Lấy qua callback thay vì
/// import vòng: `AutoUpdatePrompt.install(navigatorKey)`.
class AutoUpdatePrompt {
  AutoUpdatePrompt._();

  /// Navigator key do `main.dart` bơm vào. Null nghĩa là chưa cài đặt —
  /// khi đó `scheduleIfDue()` không làm gì (an toàn cho test và cho web).
  static GlobalKey<NavigatorState>? _navigatorKey;

  /// Cờ chống chạy hai lần trong cùng một tiến trình (hot restart, v.v.).
  static bool _scheduledThisRun = false;

  static void install(GlobalKey<NavigatorState> key) {
    _navigatorKey = key;
  }

  /// Đặt lịch kiểm tra. Không await — gọi từ `main()` sau `runApp`.
  static Future<void> scheduleIfDue({
    Duration delay = const Duration(seconds: 4),
    UpdateCheckService? service,
    bool showSheet = true,
  }) async {
    if (_scheduledThisRun) return;
    _scheduledThisRun = true;

    // Trên Web không có cơ chế cài lại bằng hệ điều hành, và việc hiện
    // «bản mới» cho người dùng web thường chỉ gây bối rối («tải về đâu?»).
    // Bản web tự cập nhật khi họ tải lại trang, nên bỏ qua hoàn toàn.
    if (kIsWeb) return;

    final key = _navigatorKey;
    if (key == null) return; // chưa cài đặt ⇒ không có gì để hiện

    // Chờ frame đầu để app kịp hiện màn hình chính.
    await WidgetsBinding.instance.endOfFrame;
    await Future<void>.delayed(delay);

    final svc = service ?? UpdateCheckService.instance;
    final result = await svc.check();
    if (!result.hasUpdate) return;

    final context = key.currentContext;
    if (context == null) return; // app đã đóng hoặc chưa gắn Navigator
    if (!context.mounted) return;

    if (!showSheet) return;
    unawaited(showUpdateAvailableSheet(context, result: result, service: svc));
  }

  /// Chỉ dùng cho test: xoá trạng thái đã lên lịch.
  @visibleForTesting
  static void resetForTest() {
    _scheduledThisRun = false;
    _navigatorKey = null;
  }
}

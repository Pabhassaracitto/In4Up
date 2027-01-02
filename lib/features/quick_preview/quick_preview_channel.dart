// lib/features/quick_preview/quick_preview_channel.dart
//
// PLAN-065 S3 — client Dart cho mặt ĐIỀU KHIỂN của thẻ Quick Preview.
//
// Dùng lại đúng channel điều khiển của bong bóng dịch màn hình
// (`in4up/screentranslate`, xem ScreenTranslateChannel) — thêm hai method
// `showQuickPreview`/`dismissQuickPreview` vào cùng một khuôn channel thay
// vì dựng hệ overlay/channel thứ hai. Điểm chặn sản xuất là warm-intent ở
// MainActivity (native), còn client này là đường điều khiển từ Dart và là
// bề mặt để test channel khoá hợp đồng với Kotlin:
//
//  - `showQuickPreview` trả `true` khi thẻ đã giơ được; `false` khi thiếu
//    quyền overlay / không phải PDF-Office / native không có mặt — nơi gọi
//    phải MỞ THẲNG như PSRC-222 (INV: thiếu quyền thì tính năng tự ẩn,
//    không bao giờ hiện nút chết hay tự xin quyền).
//  - Mọi lỗi channel được nuốt và quy về `false`, đúng khuôn
//    ScreenTranslateChannel._boolCall.

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/services.dart';

import '../screen_translate/screen_translate_models.dart';
import 'quick_preview_gate.dart';

/// Tên method + khoá payload của hai method Quick Preview trên control
/// channel. Kotlin phía bên kia (`ScreenTranslatePlugin`) đọc đúng các
/// chuỗi này — invariant test khoá hai bên.
class QuickPreviewProtocol {
  const QuickPreviewProtocol._();

  static const String methodShowQuickPreview = 'showQuickPreview';
  static const String methodDismissQuickPreview = 'dismissQuickPreview';

  static const String argLocalPath = 'localPath';
  static const String argDisplayName = 'displayName';
  static const String argMimeType = 'mimeType';
  static const String argOriginalUri = 'originalUri';
}

/// Client phía Dart cho thẻ Quick Preview.
///
/// Nhận [MethodChannel] qua constructor để test bơm channel giả
/// (`TestDefaultBinaryMessengerBinding`) mà không cần thiết bị.
class QuickPreviewChannel {
  QuickPreviewChannel({
    MethodChannel? channel,
    bool Function()? platformSupportedOverride,
  })  : _channel = channel ??
            const MethodChannel(ScreenTranslateProtocol.controlChannel),
        _platformSupportedOverride = platformSupportedOverride;

  final MethodChannel _channel;

  /// Seam cho test chạy trên host VM (không phải Android): mặc định null ⇒
  /// dùng [platformSupported] thật. Chỉ test channel giả mới bơm hàm này.
  final bool Function()? _platformSupportedOverride;

  bool get _supported => _platformSupportedOverride?.call() ?? platformSupported;

  /// CHỈ Android: iOS không cho overlay toàn hệ thống, desktop/web không có
  /// cửa sổ nổi trên app khác. Cùng khuôn `platformSupported` của bong bóng.
  static bool get platformSupported => !kIsWeb && Platform.isAndroid;

  /// Giơ thẻ Quick Preview cho một tệp đã bền hoá.
  ///
  /// Trả `true` = thẻ đã nổi (nơi gọi KHÔNG mở reader bây giờ — chờ người
  /// dùng vuốt lên/chạm thẻ). Trả `false` = không giơ được vì bất kỳ lý do
  /// nào (thiếu quyền, không thuộc PDF/Office, build native cũ) — nơi gọi
  /// mở thẳng như PSRC-222, không hỏi thêm, không xin quyền.
  Future<bool> show({
    required String localPath,
    required String displayName,
    String? mimeType,
    String? originalUri,
  }) {
    // Cổng quyết định thuần Dart chặn trước cả khi gọi native: tệp ngoài
    // PDF/Office thì không tốn một chuyến channel, và iOS/web tự ẩn tại đây.
    if (!platformSupported ||
        !QuickPreviewGate.isDocumentDisplayName(displayName)) {
      return Future<bool>.value(false);
    }
    return _boolCall(
      QuickPreviewProtocol.methodShowQuickPreview,
      <String, Object?>{
        QuickPreviewProtocol.argLocalPath: localPath,
        QuickPreviewProtocol.argDisplayName: displayName,
        if (mimeType != null) QuickPreviewProtocol.argMimeType: mimeType,
        if (originalUri != null)
          QuickPreviewProtocol.argOriginalUri: originalUri,
      },
    );
  }

  /// Tắt thẻ đang nổi (nếu có). Luỗi channel bị nuốt: tắt thẻ là hành động
  /// vệ sinh, không được làm hỏng luồng mở file của nơi gọi.
  Future<bool> dismiss() =>
      _boolCall(QuickPreviewProtocol.methodDismissQuickPreview);

  Future<bool> _boolCall(String method, [Map<String, Object?>? args]) async {
    if (!platformSupported) return false;
    try {
      final value = await _channel.invokeMethod<bool>(method, args);
      return value ?? false;
    } on MissingPluginException {
      // Build cũ chưa có native method: coi như không giơ được thẻ.
      debugPrint('ℹ️ quickpreview: native chưa đăng ký method $method');
      return false;
    } on PlatformException catch (e) {
      debugPrint('❌ quickpreview.$method: ${e.code} ${e.message}');
      return false;
    }
  }
}

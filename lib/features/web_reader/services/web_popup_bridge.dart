// lib/features/web_reader/services/web_popup_bridge.dart
//
// WEB-LOGIN-INAPP-001 — cầu Dart ↔ `WebPopupPlugin.kt` (kênh `in4up/web_popup`).
//
// Android-only: webview_flutter không có cửa sổ thứ hai; plugin native bọc
// WebChromeClient của khung đọc để popup đăng nhập chạy trong WebView con thật
// (giữ `window.opener`). Nền tảng khác ⇒ mọi lời gọi trả `false` và khung đọc
// giữ luồng cũ (WEB-AUTH-HANDOFF).

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'web_inapp_login.dart';

/// Phía khung đọc xử lý yêu cầu từ native.
abstract class WebPopupHost {
  /// Popup muốn mở trang đăng nhập [url]. Trả cách mở.
  Future<WebPopupMode> onAuthPopup(Uri url);

  /// Người dùng bấm "Mở trong trình duyệt" trên thanh popup.
  Future<void> onPopupFallback(Uri? url);

  /// User-Agent tương thích cho popup (khi [WebPopupMode.compat]).
  String? get compatUserAgent;
}

class WebPopupBridge {
  WebPopupBridge._();

  static const MethodChannel _channel = MethodChannel('in4up/web_popup');
  static final Map<int, WebPopupHost> _hosts = <int, WebPopupHost>{};
  static bool _handlerSet = false;

  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  /// Định danh native của WebView Android (`AndroidWebViewController
  /// .webViewIdentifier`). Đọc động để không phải khai báo trực tiếp
  /// webview_flutter_android trong pubspec.
  static int? webViewIdOf(WebViewController controller) {
    if (!isSupported) return null;
    try {
      final dynamic platform = controller.platform;
      final dynamic id = platform.webViewIdentifier;
      return id is int ? id : null;
    } catch (e) {
      debugPrint('WebPopupBridge.webViewIdOf: $e');
      return null;
    }
  }

  /// Bọc WebChromeClient của WebView [id]. `false` ⇒ chưa sẵn sàng / không
  /// hỗ trợ (Android < 8, plugin đổi API) — gọi lại sau khi trang đầu nạp.
  static Future<bool> attach(
    int id,
    WebPopupHost host, {
    required Map<String, String> labels,
  }) async {
    if (!isSupported) return false;
    _ensureHandler();
    _hosts[id] = host;
    try {
      final ok = await _channel.invokeMethod<bool>('attach', <String, Object?>{
        'id': id,
        'labels': labels,
      });
      return ok ?? false;
    } catch (e) {
      debugPrint('WebPopupBridge.attach: $e');
      return false;
    }
  }

  static void detach(int id) => _hosts.remove(id);

  /// Đặt User-Agent tương thích cho khung CHÍNH ([userAgent] `null` ⇒ trả về
  /// mặc định). Gồm cả client hints (brand) — Dart `setUserAgent` không làm được.
  static Future<bool> setMainCompat(int id, String? userAgent) async {
    if (!isSupported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'setMainCompat',
        <String, Object?>{'id': id, 'userAgent': userAgent},
      );
      return ok ?? false;
    } catch (e) {
      debugPrint('WebPopupBridge.setMainCompat: $e');
      return false;
    }
  }

  static void _ensureHandler() {
    if (_handlerSet) return;
    _handlerSet = true;
    _channel.setMethodCallHandler(_onCall);
  }

  static Future<Object?> _onCall(MethodCall call) async {
    final args = (call.arguments as Map?) ?? const <Object?, Object?>{};
    final id = (args['id'] as num?)?.toInt();
    final host = id == null ? null : _hosts[id];
    final url = Uri.tryParse((args['url'] as String?) ?? '');
    switch (call.method) {
      case 'authPopup':
        if (host == null || url == null) {
          return <String, Object?>{'mode': WebPopupMode.cancel.wire};
        }
        final mode = await host.onAuthPopup(url);
        return <String, Object?>{
          'mode': mode.wire,
          'userAgent': mode == WebPopupMode.compat ? host.compatUserAgent : null,
        };
      case 'popupFallback':
        await host?.onPopupFallback(url);
        return null;
    }
    return null;
  }
}

// lib/features/web_reader/services/web_inapp_login.dart
//
// WEB-LOGIN-INAPP-001 — đăng nhập NGAY TRONG khung đọc web (ADR-0094).
//
// Vì sao: WEB-AUTH-HANDOFF-001/002 đưa bước đăng nhập Google sang trình duyệt
// (Custom Tabs). Trình duyệt và WebView của app có kho cookie + IndexedDB RIÊNG
// ⇒ đăng nhập xong quay lại app, khung đọc vẫn chưa đăng nhập, mất từ điển /
// đọc to / lưu từ trên trang cần đăng nhập. Người dùng muốn đăng nhập bằng
// chính app.
//
// Hai mảnh:
//   1. Cửa sổ popup THẬT (native `WebPopupPlugin.kt`): `window.open` của nút
//      "Đăng nhập bằng Google" (GSI) / Firebase `signInWithPopup` mở trong một
//      WebView con giữ `window.opener` ⇒ site nhận kết quả ngay trong khung đọc.
//   2. "Chế độ tương thích đăng nhập Google" — TÙY CHỌN, MẶC ĐỊNH TẮT, người
//      dùng tự bật sau khi đọc cảnh báo. Google chặn OAuth trong WebView nhúng
//      (`403 disallowed_useragent`, nhận diện qua `; wv` trong User-Agent và
//      brand "Android WebView" của client hints). Bật chế độ này ⇒ app tự nhận
//      là Chrome (UA + client hints) CHỈ trên trang đăng nhập và các tên miền
//      người dùng đã chọn "đăng nhập trong app". Trái chính sách của Google —
//      Google có thể chặn bất cứ lúc nào; luôn còn nút "Mở trong trình duyệt".
//
// File này THUẦN (không plugin, IO chỉ SharedPreferences ở store) ⇒ test CI.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'web_auth_handoff.dart';

/// Cách mở một popup đăng nhập — giá trị truyền qua kênh `in4up/web_popup`.
enum WebPopupMode {
  /// Hiện popup trong app, giữ nguyên User-Agent của WebView.
  plain('plain'),

  /// Hiện popup trong app với User-Agent tương thích Chrome.
  compat('compat'),

  /// Đóng popup, mở trang site bằng trình duyệt (luồng cũ).
  browser('browser'),

  /// Đóng popup, ở lại khung đọc.
  cancel('cancel');

  const WebPopupMode(this.wire);
  final String wire;
}

class WebInAppLogin {
  WebInAppLogin._();

  /// User-Agent kiểu Chrome từ User-Agent mặc định của Android WebView.
  ///
  /// `Mozilla/5.0 (Linux; Android 14; Pixel 7 Build/UQ1A; wv) AppleWebKit/537.36
  /// (KHTML, like Gecko) Version/4.0 Chrome/120.0.6099.230 Mobile Safari/537.36`
  /// ⇒ `Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 (KHTML,
  /// like Gecko) Chrome/120.0.6099.230 Mobile Safari/537.36`.
  ///
  /// Trả `null` khi chuỗi không giống UA của WebView (không đoán bừa).
  static String? chromeLikeUserAgent(String? webViewUserAgent) {
    final ua = (webViewUserAgent ?? '').trim();
    if (ua.isEmpty || !ua.contains('Chrome/')) return null;
    var out = ua
        .replaceAll(RegExp(r';\s*wv\)'), ')')
        .replaceAll(RegExp(r'\s+Build/[^;)]*'), '')
        .replaceAll(RegExp(r'Version/\d+(\.\d+)*\s+'), '');
    out = out.replaceAll(RegExp(r'\s{2,}'), ' ');
    return out;
  }

  /// Popup tới trang đăng nhập (khớp `WebPopupPlugin.isPopupAuthUrl` Kotlin).
  static bool isPopupAuthUrl(Uri uri) => WebAuthHandoff.isLoginNavigation(uri);

  /// Khung CHÍNH tại [uri] có cần User-Agent tương thích không.
  ///
  /// Chỉ khi người dùng ĐÃ BẬT chế độ tương thích VÀ:
  ///   • [uri] thuộc tên miền đã chọn "đăng nhập trong app" ([hosts]); hoặc
  ///   • [uri] là trang đăng nhập / nhà cung cấp danh tính và trang site gần
  ///     nhất ([siteHost]) thuộc [hosts] (đang giữa luồng đăng nhập).
  static bool wantsCompat({
    required Uri? uri,
    required bool enabled,
    required Iterable<String> hosts,
    String? siteHost,
  }) {
    if (!enabled || uri == null) return false;
    if (uri.scheme != 'https' && uri.scheme != 'http') return false;
    if (WebAuthHandoff.hostMatches(uri.host, hosts)) return true;
    final midLogin = WebAuthHandoff.isIdentityProviderHost(uri.host) ||
        WebAuthHandoff.isLoginNavigation(uri);
    return midLogin &&
        siteHost != null &&
        WebAuthHandoff.hostMatches(siteHost, hosts);
  }

  /// Có thể bỏ qua sheet hỏi và đăng nhập thẳng trong app không.
  static bool skipPrompt({
    required String? siteHost,
    required bool enabled,
    required Iterable<String> hosts,
  }) =>
      enabled &&
      siteHost != null &&
      WebAuthHandoff.hostMatches(siteHost, hosts);

  /// Chế độ popup tương ứng lựa chọn "đăng nhập trong app".
  static WebPopupMode popupModeFor({required bool compatEnabled}) =>
      compatEnabled ? WebPopupMode.compat : WebPopupMode.plain;
}

/// Cài đặt đăng nhập trong app — local-first (SharedPreferences).
///
///   • [compatEnabled]: chế độ tương thích Google (MẶC ĐỊNH TẮT).
///   • [hosts]: tên miền người dùng đã chọn "đăng nhập trong app" khi chế độ
///     tương thích đang bật — lần sau đăng nhập thẳng, không hỏi lại.
class WebInAppLoginStore {
  WebInAppLoginStore._();
  static final WebInAppLoginStore instance = WebInAppLoginStore._();

  static const String _compatKey = 'web_reader_google_compat_v1';
  static const String _hostsKey = 'web_reader_inapp_login_hosts_v1';

  bool? _compat;
  Set<String>? _hosts;

  bool get compatEnabled => _compat ?? false;
  Set<String> get hosts => Set.unmodifiable(_hosts ?? const <String>{});

  Future<void> load() async {
    if (_compat != null && _hosts != null) return;
    try {
      final sp = await SharedPreferences.getInstance();
      _compat = sp.getBool(_compatKey) ?? false;
      _hosts = (sp.getStringList(_hostsKey) ?? const <String>[])
          .map(WebAuthHandoff.normalizeHost)
          .where((h) => h.isNotEmpty)
          .toSet();
    } catch (e) {
      debugPrint('WebInAppLoginStore.load: $e');
      _compat ??= false;
      _hosts ??= <String>{};
    }
  }

  Future<void> setCompatEnabled(bool value) async {
    await load();
    _compat = value;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(_compatKey, value);
    } catch (e) {
      debugPrint('WebInAppLoginStore.setCompatEnabled: $e');
    }
  }

  Future<void> addHost(String host) async {
    final h = WebAuthHandoff.normalizeHost(host);
    if (h.isEmpty) return;
    await load();
    await _saveHosts({..._hosts!, h});
  }

  Future<void> removeHost(String host) async {
    final h = WebAuthHandoff.normalizeHost(host);
    await load();
    await _saveHosts(
      _hosts!.where((s) => s != h && !h.endsWith('.$s')).toSet(),
    );
  }

  Future<void> _saveHosts(Set<String> set) async {
    _hosts = set;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setStringList(_hostsKey, set.toList()..sort());
    } catch (e) {
      debugPrint('WebInAppLoginStore._saveHosts: $e');
    }
  }

  @visibleForTesting
  void resetCacheForTest() {
    _compat = null;
    _hosts = null;
  }
}

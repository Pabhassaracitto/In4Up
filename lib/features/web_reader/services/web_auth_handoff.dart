// lib/features/web_reader/services/web_auth_handoff.dart
//
// WEB-AUTH-HANDOFF-001 — Trang cần đăng nhập Google/Firebase (vd. class.vicasa.org,
// spage.vn) báo "Unable to process request due to missing initial state" khi mở
// trong Tab Web.
//
// Nguyên nhân gốc (KHÔNG sửa được bằng cờ WebView):
//   1. Firebase `signInWithRedirect` lưu "initial state" vào sessionStorage của
//      origin trang, rồi chuyển sang `<authDomain>/__/auth/handler` → Google →
//      quay về. WebView nhúng phân vùng storage (Storage Partitioning) và chặn
//      cookie bên thứ ba ⇒ khi quay về, state đã mất ⇒ lỗi "missing initial state".
//   2. Google chặn OAuth trong WebView nhúng (`disallowed_useragent`, chính sách
//      từ 2016/2021). Giả User-Agent chỉ là đánh đố tạm thời và vi phạm chính
//      sách Google ⇒ KHÔNG làm.
//   3. Reader cũ chặn mọi điều hướng subframe ⇒ iframe hỗ trợ của Firebase Auth
//      (`/__/auth/iframe`) và reCAPTCHA cũng bị chặn.
//
// Giải pháp: nhận diện điều hướng đăng nhập → KHÔNG cho WebView đi tiếp → mở lại
// TRANG GỐC (không phải URL OAuth — state nằm ở sessionStorage của WebView, mở URL
// OAuth ở nơi khác vẫn lỗi) bằng trình duyệt hệ thống trong app (Chrome Custom
// Tabs / SFSafariViewController). Cookie + storage dùng chung với trình duyệt máy
// ⇒ đăng nhập một lần, lần sau vẫn còn phiên.
//
// File này THUẦN (không plugin, không IO ngoài SharedPreferences ở store) ⇒ test CI.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Nhận diện URL đăng nhập / OAuth và URL hỗ trợ đăng nhập.
class WebAuthHandoff {
  WebAuthHandoff._();

  /// Đường dẫn handler chuẩn của Firebase Auth (mọi authDomain, kể cả tên miền
  /// riêng như `class.vicasa.org/__/auth/handler`).
  static const String _firebaseHandlerPath = '/__/auth/handler';
  static const String _firebaseIframePath = '/__/auth/iframe';

  /// Điều hướng KHUNG CHÍNH này có phải bước đăng nhập OAuth không.
  ///
  /// Chỉ khớp các luồng mà WebView nhúng chắc chắn thất bại (Google / Firebase
  /// redirect / Apple / Microsoft / Facebook). Trang đăng nhập bằng mật khẩu
  /// thường của chính site thì KHÔNG khớp — vẫn chạy trong reader.
  static bool isLoginNavigation(Uri uri) {
    if (uri.scheme != 'https' && uri.scheme != 'http') return false;
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();

    if (path.startsWith(_firebaseHandlerPath)) return true;

    if (host == 'accounts.google.com') {
      return path.startsWith('/o/oauth2') ||
          path.startsWith('/signin') ||
          path.startsWith('/servicelogin') ||
          path.startsWith('/v3/signin') ||
          path.startsWith('/accountchooser');
    }
    if (host == 'appleid.apple.com') return path.startsWith('/auth');
    if (host == 'login.microsoftonline.com' || host == 'login.live.com') {
      return true;
    }
    if (host == 'www.facebook.com' ||
        host == 'facebook.com' ||
        host == 'm.facebook.com') {
      return path.contains('/dialog/oauth');
    }
    return false;
  }

  /// Subframe cần cho phép để Firebase Auth / reCAPTCHA hoạt động (reader cũ
  /// chặn MỌI điều hướng subframe — đây là danh sách mở có chủ đích, hẹp).
  static bool isAuthSupportFrame(Uri uri) {
    if (uri.scheme != 'https') return false;
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();
    if (path.startsWith(_firebaseIframePath)) return true;
    if ((host == 'www.google.com' || host == 'www.recaptcha.net') &&
        path.startsWith('/recaptcha')) {
      return true;
    }
    if (host == 'accounts.google.com' && path.startsWith('/gsi')) return true;
    if (host == 'apis.google.com') return true;
    return false;
  }

  /// URL TRANG GỐC cần mở lại bằng trình duyệt.
  ///
  /// Ưu tiên [currentUrl] (trang người dùng đang đứng khi bấm "Đăng nhập"). Nếu
  /// rỗng hoặc chính nó là URL đăng nhập, thử đọc tham số quay về trong
  /// [loginUri] (`redirectUrl` của Firebase, `continue`, `redirect_uri`, …).
  /// Trả `null` khi không xác định được — caller sẽ mở chính [loginUri].
  static Uri? originToReopen({
    required String currentUrl,
    required Uri loginUri,
  }) {
    final current = Uri.tryParse(currentUrl.trim());
    if (current != null &&
        (current.scheme == 'https' || current.scheme == 'http') &&
        current.host.isNotEmpty &&
        !isLoginNavigation(current)) {
      return current;
    }
    for (final key in const [
      'redirectUrl',
      'continue',
      'redirect_uri',
      'return_to',
      'returnUrl',
    ]) {
      final raw = loginUri.queryParameters[key];
      if (raw == null || raw.isEmpty) continue;
      final candidate = Uri.tryParse(raw);
      if (candidate == null || candidate.host.isEmpty) continue;
      if (candidate.scheme != 'https' && candidate.scheme != 'http') continue;
      if (isLoginNavigation(candidate)) continue;
      // Bỏ bớt query/fragment chứa token OAuth: chỉ giữ origin + path.
      return Uri(
        scheme: candidate.scheme,
        host: candidate.host,
        port: candidate.hasPort ? candidate.port : null,
        path: candidate.path.isEmpty ? '/' : candidate.path,
      );
    }
    return null;
  }

  /// Chuẩn hoá host để ghi nhớ: lowercase, bỏ `www.`.
  static String normalizeHost(String host) {
    final h = host.trim().toLowerCase();
    return h.startsWith('www.') ? h.substring(4) : h;
  }

  /// [host] có thuộc một tên miền đã ghi nhớ không (khớp cả subdomain).
  static bool hostMatches(String host, Iterable<String> savedHosts) {
    final h = normalizeHost(host);
    if (h.isEmpty) return false;
    for (final saved in savedHosts) {
      final s = normalizeHost(saved);
      if (s.isEmpty) continue;
      if (h == s || h.endsWith('.$s')) return true;
    }
    return false;
  }
}

/// Danh sách tên miền người dùng chọn "Luôn mở bằng trình duyệt".
///
/// Local-first (SharedPreferences), không đồng bộ: vài dòng chuỗi, đổi máy chỉ
/// cần chọn lại một lần khi trang hỏi.
class WebExternalSitesStore {
  WebExternalSitesStore._();
  static final WebExternalSitesStore instance = WebExternalSitesStore._();

  static const String _key = 'web_reader_external_hosts_v1';

  Set<String>? _cache;

  /// Bản sao đồng bộ (rỗng khi chưa [load]) — dùng cho kiểm tra nhanh.
  Set<String> get cached => Set.unmodifiable(_cache ?? const <String>{});

  Future<Set<String>> load() async {
    final c = _cache;
    if (c != null) return Set.unmodifiable(c);
    try {
      final sp = await SharedPreferences.getInstance();
      _cache = (sp.getStringList(_key) ?? const <String>[])
          .map(WebAuthHandoff.normalizeHost)
          .where((h) => h.isNotEmpty)
          .toSet();
    } catch (e) {
      debugPrint('WebExternalSitesStore.load: $e');
      _cache = <String>{};
    }
    return Set.unmodifiable(_cache!);
  }

  Future<bool> contains(String host) async =>
      WebAuthHandoff.hostMatches(host, await load());

  Future<void> add(String host) async {
    final h = WebAuthHandoff.normalizeHost(host);
    if (h.isEmpty) return;
    final set = {...await load(), h};
    await _save(set);
  }

  Future<void> remove(String host) async {
    final h = WebAuthHandoff.normalizeHost(host);
    final set = (await load())
        .where((s) => s != h && !h.endsWith('.$s'))
        .toSet();
    await _save(set);
  }

  Future<void> _save(Set<String> set) async {
    _cache = set;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setStringList(_key, set.toList()..sort());
    } catch (e) {
      debugPrint('WebExternalSitesStore._save: $e');
    }
  }

  @visibleForTesting
  void resetCacheForTest() => _cache = null;
}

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
// WEB-AUTH-HANDOFF-002 (audit 1.36.0 trên máy thật):
//   • spage.vn dùng nút Google Identity Services: bấm ⇒ `window.open` popup
//     `accounts.google.com/gsi/select`. webview_flutter Android KHÔNG có cửa sổ
//     thứ hai — popup bị nạp đè vào CHÍNH khung đọc (mất `window.opener`).
//     `/gsi/select` không nằm trong danh sách chặn ⇒ người dùng đăng nhập Google
//     ngay trong reader, `currentUrl` thành trang Google, rồi handoff mở lại
//     TRANG GOOGLE (không phải spage.vn) ⇒ lạc tới `google.com/search` màn đen.
//     ⇒ mọi điều hướng khung chính tới `accounts.google.com` đều là bước đăng
//     nhập; không bao giờ mở lại trang của nhà cung cấp danh tính (IdP) — dùng
//     trang SITE gần nhất ([originToReopen] `lastSiteUrl`).
//   • class.vicasa.org đứng mãi ở "Đang chuyển sang trang Google": trang muốn
//     thoát WebView bằng `intent://…` / `googlechrome://…` (hoặc bước đăng nhập
//     bị chặn mà người dùng đóng sheet). WebView không hiểu scheme lạ ⇒ nạp lỗi
//     im lặng ⇒ trang treo. ⇒ [classifyNonWebScheme] chuyển các scheme này
//     thành hành động thật (mở trình duyệt / app ngoài), và reader nạp lại
//     trang khi người dùng ở lại hoặc quay về từ trình duyệt.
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

    // Khung CHÍNH tới accounts.google.com chỉ xảy ra khi đăng nhập: OAuth,
    // chọn tài khoản, hoặc popup Google Identity Services (`/gsi/select`,
    // `/gsi/transform`) bị nạp đè vào reader. `/gsi/client` là script — không
    // bao giờ là trang — nên để nguyên.
    if (host == 'accounts.google.com') {
      return !path.startsWith('/gsi/client');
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

  /// Host của nhà cung cấp danh tính — trang của họ KHÔNG BAO GIỜ là "trang
  /// gốc" để mở lại (mở riêng `accounts.google.com/gsi/select` không có trang
  /// gọi ⇒ Google đẩy về `google.com/search`, màn hình đen).
  static bool isIdentityProviderHost(String host) {
    final h = host.trim().toLowerCase();
    return h == 'accounts.google.com' ||
        h == 'accounts.youtube.com' ||
        h == 'appleid.apple.com' ||
        h == 'login.microsoftonline.com' ||
        h == 'login.live.com';
  }

  /// Trang này có phải trang của SITE (đáng nhớ làm trang gốc) không.
  static bool isSitePage(Uri? uri) =>
      uri != null &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.host.isNotEmpty &&
      !isIdentityProviderHost(uri.host) &&
      !isLoginNavigation(uri);

  /// URL TRANG GỐC cần mở lại bằng trình duyệt.
  ///
  /// Ưu tiên [currentUrl] (trang người dùng đang đứng khi bấm "Đăng nhập"),
  /// rồi [lastSiteUrl] (trang site gần nhất — khi popup đăng nhập đã nạp đè
  /// vào reader thì [currentUrl] là trang Google). Không được thì đọc tham số
  /// quay về trong [loginUri] (`redirectUrl` của Firebase, `continue`, …).
  /// Trả `null` khi không xác định được — caller sẽ mở chính [loginUri].
  static Uri? originToReopen({
    required String currentUrl,
    required Uri loginUri,
    String? lastSiteUrl,
  }) {
    for (final raw in [currentUrl, lastSiteUrl ?? '']) {
      final candidate = Uri.tryParse(raw.trim());
      if (isSitePage(candidate)) return candidate;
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
      if (!isSitePage(candidate)) continue;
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

  /// Điều hướng khung chính tới scheme mà WebView KHÔNG tự xử lý được.
  ///
  /// Trả `null` khi WebView nạp bình thường (http/https/about/data/blob/…).
  /// Ngược lại trả hành động thay thế — nạp vào WebView thì lỗi im lặng và
  /// trang đứng mãi (vd. "Đang chuyển sang trang Google" của class.vicasa.org).
  static WebSchemeAction? classifyNonWebScheme(String url) {
    final raw = url.trim();
    final colon = raw.indexOf(':');
    if (colon <= 0) return null;
    final scheme = raw.substring(0, colon).toLowerCase();
    if (_webViewSchemes.contains(scheme)) return null;

    switch (scheme) {
      case 'intent':
        return _classifyIntent(raw);
      case 'googlechrome':
      case 'googlechromes':
        // `googlechrome://navigate?url=X` hoặc `googlechromes://host/path`.
        final uri = Uri.tryParse(raw);
        final nav = uri?.queryParameters['url'];
        final target = nav != null && nav.isNotEmpty
            ? Uri.tryParse(nav)
            : Uri.tryParse(
                '${scheme == 'googlechromes' ? 'https' : 'http'}'
                '${raw.substring(colon)}',
              );
        return _browserAction(target, raw);
      case 'x-safari-https':
      case 'x-safari-http':
        return _browserAction(
          Uri.tryParse(raw.substring('x-safari-'.length)),
          raw,
        );
    }
    final uri = Uri.tryParse(raw);
    if (uri == null) return null;
    return WebSchemeAction.external(uri);
  }

  static const Set<String> _webViewSchemes = {
    'http',
    'https',
    'about',
    'data',
    'blob',
    'javascript',
    'file',
  };

  static WebSchemeAction? _browserAction(Uri? target, String raw) {
    if (target != null &&
        (target.scheme == 'https' || target.scheme == 'http') &&
        target.host.isNotEmpty) {
      return WebSchemeAction.browser(target);
    }
    final uri = Uri.tryParse(raw);
    return uri == null ? null : WebSchemeAction.external(uri);
  }

  /// `intent://HOST/PATH#Intent;scheme=https;package=…;S.browser_fallback_url=…;end`
  static WebSchemeAction? _classifyIntent(String raw) {
    final marker = raw.indexOf('#Intent;');
    final body = raw.substring('intent:'.length, marker < 0 ? raw.length : marker);
    final params = <String, String>{};
    if (marker >= 0) {
      for (final part in raw.substring(marker + '#Intent;'.length).split(';')) {
        if (part == 'end') break;
        final eq = part.indexOf('=');
        if (eq <= 0) continue;
        params[part.substring(0, eq)] = part.substring(eq + 1);
      }
    }
    Uri? fallback;
    final fb = params['S.browser_fallback_url'];
    if (fb != null && fb.isNotEmpty) {
      String decoded;
      try {
        decoded = Uri.decodeComponent(fb);
      } on Object {
        decoded = fb; // mã hoá % hỏng — dùng nguyên văn
      }
      final u = Uri.tryParse(decoded);
      if (u != null &&
          (u.scheme == 'https' || u.scheme == 'http') &&
          u.host.isNotEmpty) {
        fallback = u;
      }
    }
    final innerScheme = (params['scheme'] ?? '').toLowerCase();
    if (innerScheme == 'https' || innerScheme == 'http') {
      // Trang muốn mở CHÍNH nó trong trình duyệt thật (thường để đăng nhập).
      final target = Uri.tryParse('$innerScheme:$body');
      if (target != null && target.host.isNotEmpty) {
        return WebSchemeAction.browser(target);
      }
    }
    if (innerScheme.isNotEmpty && body.startsWith('//')) {
      final app = Uri.tryParse('$innerScheme:$body');
      if (app != null) return WebSchemeAction.external(app, fallback: fallback);
    }
    if (fallback != null) return WebSchemeAction.browserFallback(fallback);
    return null; // intent hỏng — chặn im lặng còn hơn nạp lỗi.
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

/// Việc cần làm thay cho việc nạp một scheme lạ vào WebView.
enum WebSchemeActionKind {
  /// Mở [WebSchemeAction.target] (http/https) bằng trình duyệt — trang yêu cầu
  /// rời WebView (thường để đăng nhập Google).
  openInBrowser,

  /// Mở app ngoài (mailto:, tel:, market:, zalo:, …); không được thì nạp
  /// [WebSchemeAction.fallback] (nếu có) vào khung đọc.
  launchExternal,

  /// Intent không mở được app nhưng có `browser_fallback_url` — nạp vào khung
  /// đọc như Chrome làm.
  loadFallback,
}

@immutable
class WebSchemeAction {
  const WebSchemeAction._(this.kind, this.target, {this.fallback});

  factory WebSchemeAction.browser(Uri target) =>
      WebSchemeAction._(WebSchemeActionKind.openInBrowser, target);
  factory WebSchemeAction.external(Uri target, {Uri? fallback}) =>
      WebSchemeAction._(WebSchemeActionKind.launchExternal, target,
          fallback: fallback);
  factory WebSchemeAction.browserFallback(Uri fallback) =>
      WebSchemeAction._(WebSchemeActionKind.loadFallback, fallback);

  final WebSchemeActionKind kind;
  final Uri target;
  final Uri? fallback;

  @override
  String toString() => 'WebSchemeAction($kind, $target, fallback: $fallback)';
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

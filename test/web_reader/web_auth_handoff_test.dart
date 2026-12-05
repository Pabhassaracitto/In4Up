// WEB-AUTH-HANDOFF-001 — nhận diện bước đăng nhập Google/Firebase trong Tab Web
// để mở lại trang gốc bằng trình duyệt hệ thống (Custom Tabs / SFSafariVC),
// thay vì để WebView báo "Unable to process request due to missing initial state".

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/web_reader/services/web_auth_handoff.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('isLoginNavigation', () {
    test('Firebase redirect handler (authDomain mặc định và tên miền riêng)', () {
      expect(
        WebAuthHandoff.isLoginNavigation(Uri.parse(
            'https://vicasa-app.firebaseapp.com/__/auth/handler?apiKey=x&providerId=google.com')),
        isTrue,
      );
      expect(
        WebAuthHandoff.isLoginNavigation(
            Uri.parse('https://class.vicasa.org/__/auth/handler?x=1')),
        isTrue,
      );
    });

    test('Google OAuth / chọn tài khoản', () {
      for (final url in const [
        'https://accounts.google.com/o/oauth2/v2/auth?client_id=a',
        'https://accounts.google.com/o/oauth2/auth?client_id=a',
        'https://accounts.google.com/signin/oauth?x=1',
        'https://accounts.google.com/v3/signin/identifier?x=1',
        'https://accounts.google.com/ServiceLogin?continue=x',
        'https://accounts.google.com/AccountChooser?continue=x',
      ]) {
        expect(WebAuthHandoff.isLoginNavigation(Uri.parse(url)), isTrue,
            reason: url);
      }
    });

    test('Apple / Microsoft / Facebook OAuth', () {
      expect(
          WebAuthHandoff.isLoginNavigation(
              Uri.parse('https://appleid.apple.com/auth/authorize?x=1')),
          isTrue);
      expect(
          WebAuthHandoff.isLoginNavigation(Uri.parse(
              'https://login.microsoftonline.com/common/oauth2/v2.0/authorize')),
          isTrue);
      expect(
          WebAuthHandoff.isLoginNavigation(
              Uri.parse('https://www.facebook.com/v18.0/dialog/oauth?x=1')),
          isTrue);
    });

    test('trang thường KHÔNG bị chặn (kể cả trang login mật khẩu của site)', () {
      for (final url in const [
        'https://class.vicasa.org/',
        'https://class.vicasa.org/login',
        'https://spage.vn/',
        'https://www.google.com/search?q=dhamma',
        'https://accounts.google.com/gsi/client',
        'https://www.facebook.com/somepage',
        'https://suttacentral.net/mn1/en/sujato',
        'about:blank',
      ]) {
        expect(WebAuthHandoff.isLoginNavigation(Uri.parse(url)), isFalse,
            reason: url);
      }
    });
  });

  group('isAuthSupportFrame', () {
    test('cho phép iframe Firebase Auth, reCAPTCHA, Google Sign-In', () {
      for (final url in const [
        'https://vicasa-app.firebaseapp.com/__/auth/iframe?apiKey=x',
        'https://www.google.com/recaptcha/api2/anchor?k=x',
        'https://www.recaptcha.net/recaptcha/api2/anchor?k=x',
        'https://accounts.google.com/gsi/iframe/select',
        'https://apis.google.com/js/api.js',
      ]) {
        expect(WebAuthHandoff.isAuthSupportFrame(Uri.parse(url)), isTrue,
            reason: url);
      }
    });

    test('vẫn chặn iframe quảng cáo / tracker', () {
      for (final url in const [
        'https://googleads.g.doubleclick.net/pagead/ads?x=1',
        'https://www.google.com/search?q=x',
        'http://www.google.com/recaptcha/api2/anchor',
        'https://example.com/__/auth/handler',
      ]) {
        expect(WebAuthHandoff.isAuthSupportFrame(Uri.parse(url)), isFalse,
            reason: url);
      }
    });
  });

  group('originToReopen', () {
    final login = Uri.parse(
        'https://vicasa-app.firebaseapp.com/__/auth/handler?providerId=google.com'
        '&redirectUrl=https%3A%2F%2Fclass.vicasa.org%2Fcourses%3Ftoken%3Dabc');

    test('ưu tiên trang người dùng đang đứng (state ở đó, không phải URL OAuth)',
        () {
      expect(
        WebAuthHandoff.originToReopen(
          currentUrl: 'https://class.vicasa.org/dashboard',
          loginUri: login,
        ),
        Uri.parse('https://class.vicasa.org/dashboard'),
      );
    });

    test('trang hiện tại rỗng / là trang login ⇒ đọc redirectUrl, bỏ query token',
        () {
      expect(
        WebAuthHandoff.originToReopen(currentUrl: '', loginUri: login),
        Uri.parse('https://class.vicasa.org/courses'),
      );
      expect(
        WebAuthHandoff.originToReopen(
          currentUrl: 'https://accounts.google.com/o/oauth2/auth?x=1',
          loginUri: login,
        ),
        Uri.parse('https://class.vicasa.org/courses'),
      );
    });

    test('Google continue=…', () {
      final g = Uri.parse(
          'https://accounts.google.com/ServiceLogin?continue=https%3A%2F%2Fspage.vn%2Fhoc');
      expect(
        WebAuthHandoff.originToReopen(currentUrl: '', loginUri: g),
        Uri.parse('https://spage.vn/hoc'),
      );
    });

    test('không xác định được ⇒ null (caller mở chính URL đăng nhập)', () {
      expect(
        WebAuthHandoff.originToReopen(
          currentUrl: '',
          loginUri: Uri.parse('https://accounts.google.com/o/oauth2/auth'),
        ),
        isNull,
      );
    });
  });

  // WEB-AUTH-HANDOFF-002 — audit 1.36.0 trên máy thật.
  group('spage.vn: popup Google Identity Services nạp đè vào reader', () {
    test('mọi trang accounts.google.com ở khung chính là bước đăng nhập', () {
      for (final url in const [
        'https://accounts.google.com/gsi/select?client_id=1.apps.googleusercontent.com&ux_mode=popup',
        'https://accounts.google.com/gsi/transform',
        'https://accounts.google.com/signin/oauth/id?authuser=0',
        'https://accounts.google.com/InteractiveLogin?continue=x',
        'https://accounts.google.com/',
      ]) {
        expect(WebAuthHandoff.isLoginNavigation(Uri.parse(url)), isTrue,
            reason: url);
      }
    });

    test('không mở lại trang Google — dùng trang spage.vn gần nhất', () {
      final target = WebAuthHandoff.originToReopen(
        currentUrl:
            'https://accounts.google.com/gsi/select?client_id=1&ux_mode=popup',
        loginUri: Uri.parse('https://accounts.google.com/v3/signin/identifier'),
        lastSiteUrl: 'https://spage.vn/login',
      );
      expect(target, Uri.parse('https://spage.vn/login'));
    });

    test('trang IdP / trang đăng nhập không phải "trang site"', () {
      expect(WebAuthHandoff.isSitePage(Uri.parse('https://spage.vn/login')),
          isTrue);
      expect(
          WebAuthHandoff.isSitePage(
              Uri.parse('https://accounts.google.com/gsi/select')),
          isFalse);
      expect(
          WebAuthHandoff.isSitePage(
              Uri.parse('https://class.vicasa.org/__/auth/handler?x=1')),
          isFalse);
      expect(WebAuthHandoff.isSitePage(Uri.parse('about:blank')), isFalse);
      expect(WebAuthHandoff.isSitePage(null), isFalse);
    });

    test('continue= trỏ về trang Google thì bỏ qua', () {
      expect(
        WebAuthHandoff.originToReopen(
          currentUrl: '',
          loginUri: Uri.parse(
              'https://accounts.google.com/ServiceLogin?continue=https%3A%2F%2Faccounts.google.com%2Fgsi%2Fselect'),
        ),
        isNull,
      );
    });
  });

  group('class.vicasa.org: trang tự thoát WebView bằng scheme lạ', () {
    test('http/https/about/data/blob/javascript ⇒ WebView tự nạp (null)', () {
      for (final url in const [
        'https://class.vicasa.org/',
        'http://example.com',
        'about:blank',
        'data:text/html,hi',
        'blob:https://class.vicasa.org/1234',
        'javascript:void(0)',
        '',
        'class.vicasa.org',
      ]) {
        expect(WebAuthHandoff.classifyNonWebScheme(url), isNull, reason: url);
      }
    });

    test('intent://…;scheme=https;package=com.android.chrome ⇒ mở trình duyệt',
        () {
      final a = WebAuthHandoff.classifyNonWebScheme(
          'intent://class.vicasa.org/login?next=%2F#Intent;scheme=https;package=com.android.chrome;end');
      expect(a?.kind, WebSchemeActionKind.openInBrowser);
      expect(a?.target, Uri.parse('https://class.vicasa.org/login?next=%2F'));
    });

    test('googlechrome:// và x-safari-https:// ⇒ mở trình duyệt', () {
      final a = WebAuthHandoff.classifyNonWebScheme(
          'googlechrome://navigate?url=https%3A%2F%2Fspage.vn%2Flogin');
      expect(a?.kind, WebSchemeActionKind.openInBrowser);
      expect(a?.target, Uri.parse('https://spage.vn/login'));

      final b = WebAuthHandoff.classifyNonWebScheme(
          'googlechromes://class.vicasa.org/');
      expect(b?.kind, WebSchemeActionKind.openInBrowser);
      expect(b?.target, Uri.parse('https://class.vicasa.org/'));

      final c = WebAuthHandoff.classifyNonWebScheme(
          'x-safari-https://class.vicasa.org/');
      expect(c?.kind, WebSchemeActionKind.openInBrowser);
      expect(c?.target, Uri.parse('https://class.vicasa.org/'));
    });

    test('intent tới app khác: mở app, lùi về browser_fallback_url', () {
      final a = WebAuthHandoff.classifyNonWebScheme(
          'intent://chat/123#Intent;scheme=zalo;package=com.zing.zalo;'
          'S.browser_fallback_url=https%3A%2F%2Fzalo.me%2F123;end');
      expect(a?.kind, WebSchemeActionKind.launchExternal);
      expect(a?.target.scheme, 'zalo');
      expect(a?.fallback, Uri.parse('https://zalo.me/123'));

      final b = WebAuthHandoff.classifyNonWebScheme(
          'intent:#Intent;action=x;S.browser_fallback_url=https%3A%2F%2Fexample.com%2Fp;end');
      expect(b?.kind, WebSchemeActionKind.loadFallback);
      expect(b?.target, Uri.parse('https://example.com/p'));

      expect(WebAuthHandoff.classifyNonWebScheme('intent:#Intent;end'), isNull);
    });

    test('mailto:, tel:, market: ⇒ mở app ngoài', () {
      for (final url in const [
        'mailto:hello@vicasa.org',
        'tel:+84123456789',
        'market://details?id=com.android.chrome',
      ]) {
        final a = WebAuthHandoff.classifyNonWebScheme(url);
        expect(a?.kind, WebSchemeActionKind.launchExternal, reason: url);
        expect(a?.target, Uri.parse(url), reason: url);
      }
    });
  });

  group('hostMatches / normalizeHost', () {
    test('bỏ www., khớp subdomain, không khớp nhầm hậu tố', () {
      expect(WebAuthHandoff.normalizeHost('WWW.Spage.VN'), 'spage.vn');
      expect(WebAuthHandoff.hostMatches('www.spage.vn', {'spage.vn'}), isTrue);
      expect(WebAuthHandoff.hostMatches('class.vicasa.org', {'vicasa.org'}),
          isTrue);
      expect(WebAuthHandoff.hostMatches('notvicasa.org', {'vicasa.org'}),
          isFalse);
      expect(WebAuthHandoff.hostMatches('', {'vicasa.org'}), isFalse);
    });
  });

  group('WebExternalSitesStore', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      WebExternalSitesStore.instance.resetCacheForTest();
    });

    test('thêm → nhớ qua phiên → bỏ ghi nhớ', () async {
      final store = WebExternalSitesStore.instance;
      expect(await store.contains('class.vicasa.org'), isFalse);

      await store.add('www.Class.Vicasa.org');
      expect(await store.contains('class.vicasa.org'), isTrue);
      expect(store.cached, {'class.vicasa.org'});

      store.resetCacheForTest(); // giả lập mở lại app
      expect(await store.contains('class.vicasa.org'), isTrue);

      await store.remove('class.vicasa.org');
      expect(await store.contains('class.vicasa.org'), isFalse);
    });
  });
}

// WEB-LOGIN-INAPP-001 — đăng nhập ngay trong khung đọc web (ADR-0094):
// UA tương thích (tùy chọn, mặc định tắt), khi nào đổi UA, khi nào bỏ qua sheet.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/web_reader/services/web_inapp_login.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('chromeLikeUserAgent', () {
    test('bỏ dấu hiệu WebView (; wv, Build/…, Version/4.0)', () {
      const wv = 'Mozilla/5.0 (Linux; Android 14; Pixel 7 Build/UQ1A.240205.004; wv) '
          'AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 '
          'Chrome/120.0.6099.230 Mobile Safari/537.36';
      expect(
        WebInAppLogin.chromeLikeUserAgent(wv),
        'Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/120.0.6099.230 Mobile Safari/537.36',
      );
    });

    test('UA không có Build/ vẫn bỏ được ; wv', () {
      const wv = 'Mozilla/5.0 (Linux; Android 10; K; wv) AppleWebKit/537.36 '
          '(KHTML, like Gecko) Version/4.0 Chrome/124.0.0.0 Mobile Safari/537.36';
      final out = WebInAppLogin.chromeLikeUserAgent(wv)!;
      expect(out.contains('; wv'), isFalse);
      expect(out.contains('Version/4.0'), isFalse);
      expect(out, contains('Chrome/124.0.0.0 Mobile Safari/537.36'));
      expect(out, startsWith('Mozilla/5.0 (Linux; Android 10; K)'));
    });

    test('không đoán bừa khi không phải UA Chromium', () {
      expect(WebInAppLogin.chromeLikeUserAgent(null), isNull);
      expect(WebInAppLogin.chromeLikeUserAgent(''), isNull);
      expect(WebInAppLogin.chromeLikeUserAgent('Mozilla/5.0 (iPhone) Safari'), isNull);
    });
  });

  group('isPopupAuthUrl (khớp WebPopupPlugin.kt)', () {
    test('popup GSI / Firebase / OAuth là trang đăng nhập', () {
      for (final url in const [
        'https://accounts.google.com/gsi/select?client_id=x',
        'https://accounts.google.com/o/oauth2/v2/auth?client_id=x',
        'https://class.vicasa.org/__/auth/handler?apiKey=x',
        'https://appleid.apple.com/auth/authorize?x=1',
        'https://login.microsoftonline.com/common/oauth2/v2.0/authorize',
        'https://www.facebook.com/v18.0/dialog/oauth?x=1',
      ]) {
        expect(WebInAppLogin.isPopupAuthUrl(Uri.parse(url)), isTrue, reason: url);
      }
    });

    test('popup thường về khung chính như cũ', () {
      for (final url in const [
        'https://spage.vn/bai-hoc/1',
        'https://accounts.google.com/gsi/client',
        'https://www.youtube.com/watch?v=x',
        'about:blank',
      ]) {
        expect(WebInAppLogin.isPopupAuthUrl(Uri.parse(url)), isFalse, reason: url);
      }
    });
  });

  group('wantsCompat', () {
    final hosts = {'spage.vn'};

    test('TẮT (mặc định) ⇒ không bao giờ đổi UA', () {
      expect(
        WebInAppLogin.wantsCompat(
          uri: Uri.parse('https://accounts.google.com/gsi/select'),
          enabled: false,
          hosts: hosts,
          siteHost: 'spage.vn',
        ),
        isFalse,
      );
      expect(
        WebInAppLogin.wantsCompat(
          uri: Uri.parse('https://spage.vn/login'),
          enabled: false,
          hosts: hosts,
        ),
        isFalse,
      );
    });

    test('BẬT ⇒ chỉ tên miền đã chọn + bước đăng nhập của chúng', () {
      expect(
        WebInAppLogin.wantsCompat(
          uri: Uri.parse('https://www.spage.vn/login'),
          enabled: true,
          hosts: hosts,
        ),
        isTrue,
      );
      expect(
        WebInAppLogin.wantsCompat(
          uri: Uri.parse('https://accounts.google.com/o/oauth2/auth?x=1'),
          enabled: true,
          hosts: hosts,
          siteHost: 'spage.vn',
        ),
        isTrue,
      );
      // Trang đăng nhập Google nhưng site gốc KHÔNG được chọn ⇒ giữ nguyên UA.
      expect(
        WebInAppLogin.wantsCompat(
          uri: Uri.parse('https://accounts.google.com/o/oauth2/auth?x=1'),
          enabled: true,
          hosts: hosts,
          siteHost: 'example.com',
        ),
        isFalse,
      );
      // Trang khác hẳn ⇒ giữ nguyên UA.
      expect(
        WebInAppLogin.wantsCompat(
          uri: Uri.parse('https://vnexpress.net/'),
          enabled: true,
          hosts: hosts,
          siteHost: 'spage.vn',
        ),
        isFalse,
      );
    });
  });

  test('skipPrompt chỉ khi chế độ tương thích bật và site đã chọn', () {
    expect(
      WebInAppLogin.skipPrompt(siteHost: 'spage.vn', enabled: true, hosts: {'spage.vn'}),
      isTrue,
    );
    expect(
      WebInAppLogin.skipPrompt(siteHost: 'spage.vn', enabled: false, hosts: {'spage.vn'}),
      isFalse,
    );
    expect(
      WebInAppLogin.skipPrompt(siteHost: null, enabled: true, hosts: {'spage.vn'}),
      isFalse,
    );
    expect(
      WebInAppLogin.popupModeFor(compatEnabled: true),
      WebPopupMode.compat,
    );
    expect(
      WebInAppLogin.popupModeFor(compatEnabled: false),
      WebPopupMode.plain,
    );
  });

  group('WebInAppLoginStore', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      WebInAppLoginStore.instance.resetCacheForTest();
    });

    test('mặc định TẮT, không có tên miền', () async {
      await WebInAppLoginStore.instance.load();
      expect(WebInAppLoginStore.instance.compatEnabled, isFalse);
      expect(WebInAppLoginStore.instance.hosts, isEmpty);
    });

    test('lưu công tắc + tên miền (chuẩn hoá www.)', () async {
      final store = WebInAppLoginStore.instance;
      await store.setCompatEnabled(true);
      await store.addHost('www.Spage.vn');
      store.resetCacheForTest();
      await store.load();
      expect(store.compatEnabled, isTrue);
      expect(store.hosts, {'spage.vn'});
      await store.removeHost('spage.vn');
      expect(store.hosts, isEmpty);
    });
  });

  test('giá trị kênh native ổn định', () {
    expect(
      WebPopupMode.values.map((m) => m.wire).toList(),
      ['plain', 'compat', 'browser', 'cancel'],
    );
  });
}

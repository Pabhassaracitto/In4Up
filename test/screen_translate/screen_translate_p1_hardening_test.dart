// P1 (củng cố tin cậy) — test thuần cho B4 (nội dung bảo mật), B5 (loại trừ
// ứng dụng) và B7 (cutout/insets). Chạy trên host VM, không cần thiết bị.
//
// B4 có hai đường: (a) cờ `secureDetected` từ native ⇒ short-circuit TRƯỚC
// OCR; (b) heuristic frame đồng nhất tối ⇒ chỉ tham vấn KHI OCR không thấy
// chữ (chống false-positive trên màn hình tối có ít chữ). Test "short-circuit"
// chứng minh controller trả đúng trạng thái — đúng hợp đồng "báo rõ thay vì
// im lặng" của XLAT-SCR-003.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/ocr/ocr_service.dart';
import 'package:in4up/features/screen_translate/screen_translate_controller.dart';
import 'package:in4up/features/screen_translate/screen_translate_geometry.dart';
import 'package:in4up/features/screen_translate/screen_translate_models.dart';
import 'package:in4up/features/screen_translate/screen_translate_prefs.dart';
import 'package:in4up/features/translation/engines/translation_engine.dart';

/// Fake OCR: ghi nhận có được gọi, trả khung rỗng (thành công).
ScreenOcrRunner fakeOcr({required void Function() onCall}) =>
    ({
      required Uint8List pixels,
      required int width,
      required int height,
    }) async {
      onCall();
      return const OcrBlocksResult();
    };

void main() {
  group('B7 — mapCaptureRectToOverlay kẹp vào vùng an toàn (insets)', () {
    test('có inset dưới ⇒ khung bị kẹp trên mép an toàn', () {
      const geometry = ScreenCaptureGeometry(
        captureWidth: 1080,
        captureHeight: 2400,
        screenWidth: 1080,
        screenHeight: 2400,
        devicePixelRatio: 2.75,
        safeInsetBottom: 120,
      );
      final rect = mapCaptureRectToOverlay(
        const OcrBlockRect(left: 1000, top: 2300, right: 1070, bottom: 2380),
        geometry,
      );
      expect(rect.right, lessThanOrEqualTo(1080));
      expect(rect.bottom, lessThanOrEqualTo(2400 - 120));
    });

    test('khung nằm HẲN trong vùng inset ⇒ bị kéo về, không vượt mép an toàn',
        () {
      // Khối dưới cùng (top=2300 đã > maxY=2280): clamp hai đầu đều ra 2280,
      // `max(top+1, …)` từng đẩy bottom lên 2281 — đè 1px vào thanh điều hướng.
      // B7 bắt buộc: bottom ≤ 2280 VÀ khung vẫn ≥ 1px.
      const geometry = ScreenCaptureGeometry(
        captureWidth: 1080,
        captureHeight: 2400,
        screenWidth: 1080,
        screenHeight: 2400,
        safeInsetBottom: 120,
      );
      final rect = mapCaptureRectToOverlay(
        const OcrBlockRect(left: 100, top: 2350, right: 500, bottom: 2399),
        geometry,
      );
      expect(rect.bottom, lessThanOrEqualTo(2280));
      expect(rect.top, lessThanOrEqualTo(rect.bottom - 1),
          reason: 'khung vẫn phải ≥ 1px');
      expect(rect.top, greaterThanOrEqualTo(0));
    });

    test('inset lỡn xỡn (>= kích thước màn hình) không đảo ngược khoảng', () {
      const geometry = ScreenCaptureGeometry(
        captureWidth: 100,
        captureHeight: 100,
        screenWidth: 100,
        screenHeight: 100,
        safeInsetLeft: 200,
        safeInsetRight: 200,
      );
      final rect = mapCaptureRectToOverlay(
        const OcrBlockRect(left: 10, top: 10, right: 20, bottom: 20),
        geometry,
      );
      expect(rect.left, lessThanOrEqualTo(rect.right));
      expect(rect.top, lessThanOrEqualTo(rect.bottom));
    });

    test('fromMap đọc đủ 4 khoá inset', () {
      final g = ScreenCaptureGeometry.fromMap(<Object?, Object?>{
        'width': 1080,
        'height': 2400,
        'safeInsetLeft': 12,
        'safeInsetTop': 48,
        'safeInsetRight': 0,
        'safeInsetBottom': 96,
      });
      expect(g.safeInsetLeft, 12);
      expect(g.safeInsetTop, 48);
      expect(g.safeInsetRight, 0);
      expect(g.safeInsetBottom, 96);
    });

    test('inset = 0 ⇒ hành vi cũ (full-screen)', () {
      const geometry = ScreenCaptureGeometry(
        captureWidth: 1080,
        captureHeight: 2400,
        screenWidth: 1080,
        screenHeight: 2400,
        devicePixelRatio: 2.75,
      );
      final rect = mapCaptureRectToOverlay(
        const OcrBlockRect(left: 1000, top: 2300, right: 1070, bottom: 2390),
        geometry,
      );
      expect(rect.bottom, lessThanOrEqualTo(2400));
    });
  });

  group('B4 — isUniformCaptureFrame (phát hiện màn hình bảo mật)', () {
    Uint8List solid(int w, int h, int r, int g, int b) {
      final bytes = Uint8List(w * h * 4);
      for (var i = 0; i < w * h; i++) {
        bytes[i * 4] = r;
        bytes[i * 4 + 1] = g;
        bytes[i * 4 + 2] = b;
        bytes[i * 4 + 3] = 255;
      }
      return bytes;
    }

    test('frame đen đồng nhất ⇒ đồng nhất (secure)', () {
      expect(isUniformCaptureFrame(solid(10, 10, 0, 0, 0), 10, 10), isTrue);
    });

    test('frame có khối sáng lớn ⇒ KHÔNG đồng nhất', () {
      final buf = solid(100, 100, 0, 0, 0);
      for (var y = 40; y < 60; y++) {
        for (var x = 40; x < 60; x++) {
          final i = (y * 100 + x) * 4;
          buf[i] = 255;
          buf[i + 1] = 255;
          buf[i + 2] = 255;
        }
      }
      // >2% mẫu khác biệt ⇒ có nội dung thực.
      expect(isUniformCaptureFrame(buf, 100, 100), isFalse);
    });

    test('kích thước sai ⇒ false (không ném)', () {
      expect(isUniformCaptureFrame(Uint8List(4), 10, 10), isFalse);
      expect(isUniformCaptureFrame(solid(10, 10, 0, 0, 0), 0, 0), isFalse);
    });

    test('maxLightSum: đồng nhất TỐI mới là secure, đồng nhất SÁNG thì không',
        () {
      // Đen tuyệt đối (FLAG_SECURE) ⇒ qua ngưỡng tối.
      expect(
        isUniformCaptureFrame(
          solid(10, 10, 0, 0, 0),
          10,
          10,
          maxLightSum: kSecureCaptureMaxLightSum,
        ),
        isTrue,
      );
      // Trang trắng trống: đồng nhất nhưng SÁNG ⇒ không phải secure (noText).
      expect(
        isUniformCaptureFrame(
          solid(10, 10, 255, 255, 255),
          10,
          10,
          maxLightSum: kSecureCaptureMaxLightSum,
        ),
        isFalse,
      );
      // Nền tối app (#121212 ⇒ tổng 54) vượt ngưỡng 48 ⇒ không secure.
      expect(
        isUniformCaptureFrame(
          solid(10, 10, 18, 18, 18),
          10,
          10,
          maxLightSum: kSecureCaptureMaxLightSum,
        ),
        isFalse,
      );
    });
  });

  group('B5 — isScreenTranslatePackageBlocked (loại trừ ứng dụng)', () {
    test('bàn phím mặc định bị chặn dù user chưa cấu hình', () {
      expect(
        isScreenTranslatePackageBlocked('com.android.inputmethod.latin', {}),
        isTrue,
      );
    });

    test('app mật khẩu mặc định bị chặn', () {
      expect(isScreenTranslatePackageBlocked('com.bitwarden.android', {}), isTrue);
    });

    test('gói thường KHÔNG bị chặn', () {
      expect(
        isScreenTranslatePackageBlocked('com.google.android.apps.maps', {}),
        isFalse,
      );
    });

    test('không phân biệt hoa/thường', () {
      expect(
        isScreenTranslatePackageBlocked(
          'COM.ANDROID.INPUTMETHOD.LATIN',
          {},
        ),
        isTrue,
      );
    });

    test('user thêm gói riêng cũng bị chặn', () {
      expect(
        isScreenTranslatePackageBlocked(
          'com.example.bank',
          {'com.example.bank'},
        ),
        isTrue,
      );
    });

    test('null / rỗng ⇒ false', () {
      expect(isScreenTranslatePackageBlocked(null, {}), isFalse);
      expect(isScreenTranslatePackageBlocked('', {}), isFalse);
    });
  });

  group('ScreenTranslateController — P1 short-circuit (không im lặng)', () {
    Map<Object?, Object?> frame({
      required Uint8List pixels,
      int width = 4,
      int height = 4,
      int screenWidth = 8,
      int screenHeight = 8,
      String? topPackageName,
      bool alreadyBgra = false,
      bool secureDetected = false,
    }) =>
        <Object?, Object?>{
          'pixels': pixels,
          'width': width,
          'height': height,
          'rowStride': width * 4,
          'screenWidth': screenWidth,
          'screenHeight': screenHeight,
          'devicePixelRatio': 2.0,
          'targetLanguage': 'VI',
          'locale': 'en',
          if (alreadyBgra) 'alreadyBgra': true,
          if (topPackageName != null) 'topPackageName': topPackageName,
          if (secureDetected) 'secureDetected': true,
        };

    test('B5 — gói loại trừ ⇒ screenExcluded, KHÔNG gọi OCR', () async {
      var ocrCalled = false;
      final c = ScreenTranslateController(
        excludedPackages: {'com.example.bank'},
        localeCode: 'en',
        ocrRunner: fakeOcr(onCall: () => ocrCalled = true),
      );
      final r = await c.handleFrame(
        frame(pixels: Uint8List(4 * 4 * 4), topPackageName: 'com.example.bank'),
      );
      expect(r.status, ScreenTranslateStatus.screenExcluded);
      expect(ocrCalled, isFalse);
    });

    test('B4 — native báo secureDetected ⇒ secureContent, KHÔNG gọi OCR',
        () async {
      var ocrCalled = false;
      final c = ScreenTranslateController(
        localeCode: 'en',
        ocrRunner: fakeOcr(onCall: () => ocrCalled = true),
      );
      // Frame CÓ nội dung (chứng minh short-circuit do CỜ, không do heuristic).
      final w = 40;
      final h = 40;
      final buf = Uint8List(w * h * 4);
      for (var i = 0; i < buf.length; i += 4) {
        buf[i] = (i ~/ 4) % 251; // gradients ⇒ không đồng nhất
      }
      final r = await c.handleFrame(
        frame(
          pixels: buf,
          width: w,
          height: h,
          alreadyBgra: true,
          secureDetected: true,
        ),
      );
      expect(r.status, ScreenTranslateStatus.secureContent);
      expect(ocrCalled, isFalse);
    });

    test('B4 — frame đồng nhất tối + OCR rỗng ⇒ secureContent (sau OCR)',
        () async {
      var ocrCalled = false;
      final c = ScreenTranslateController(
        localeCode: 'en',
        ocrRunner: fakeOcr(onCall: () => ocrCalled = true),
      );
      final r = await c.handleFrame(
        frame(pixels: Uint8List(4 * 4 * 4), alreadyBgra: true),
      );
      expect(r.status, ScreenTranslateStatus.secureContent);
      // Heuristic chạy SAU OCR (chỉ khi OCR không thấy chữ).
      expect(ocrCalled, isTrue);
    });

    test('B4 — frame đồng nhất SÁNG + OCR rỗng ⇒ noText, KHÔNG báo secure',
        () async {
      var ocrCalled = false;
      final c = ScreenTranslateController(
        localeCode: 'en',
        ocrRunner: fakeOcr(onCall: () => ocrCalled = true),
      );
      final white = Uint8List.fromList(List<int>.filled(4 * 4 * 4, 255));
      final r = await c.handleFrame(
        frame(pixels: white, alreadyBgra: true),
      );
      expect(ocrCalled, isTrue);
      expect(r.status, ScreenTranslateStatus.noText);
    });

    test('frame bình thường (có nội dung) ⇒ đi tiếp vào OCR, đúng trạng thái',
        () async {
      var ocrCalled = false;
      final c = ScreenTranslateController(
        localeCode: 'en',
        ocrRunner: fakeOcr(onCall: () => ocrCalled = true),
        translator: (text, target) async => TranslationResult.success(
          original: text,
          translated: 'x',
          engine: 'test',
        ),
      );
      final w = 100;
      final h = 100;
      final buf = Uint8List(w * h * 4); // đen
      for (var y = 40; y < 60; y++) {
        for (var x = 40; x < 60; x++) {
          final i = (y * w + x) * 4;
          buf[i] = 255;
          buf[i + 1] = 255;
          buf[i + 2] = 255;
        }
      }
      final r = await c.handleFrame(
        frame(pixels: buf, width: w, height: h, screenWidth: 200, screenHeight: 200),
      );
      expect(ocrCalled, isTrue);
      // OCR fake trả rỗng ⇒ noText, không bị báo secureContent.
      expect(r.status, isNot(ScreenTranslateStatus.secureContent));
      expect(r.status, ScreenTranslateStatus.noText);
    });
  });
}

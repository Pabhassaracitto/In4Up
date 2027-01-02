// test/quick_preview/quick_preview_channel_test.dart
//
// PLAN-065 S3 — test channel của QuickPreviewChannel trên control channel
// dùng chung với bong bóng (`in4up/screentranslate`) bằng messenger giả:
//   1. Native báo đã giơ thẻ → show() = true (nơi gọi chờ vuốt/chạm thẻ).
//   2. Native báo không giơ được (thiếu quyền) → show() = false → nơi gọi
//      mở thẳng PSRC-222. Đây là trạng thái "thiếu quyền → mở thẳng".
//   3. Native chưa có method (build cũ) → show() = false, không ném.
// Cộng thêm: khoá chính xác tên method/khoá payload mà Kotlin đọc, dismiss,
// và chặn trước ở Dart cho tệp ngoài PDF/Office.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/quick_preview/quick_preview_channel.dart';
import 'package:in4up/features/screen_translate/screen_translate_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channelName = 'in4up_test/quick_preview_control';
  const channel = MethodChannel(channelName);

  final binding =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    binding.setMockMethodCallHandler(channel, null);
  });

  // Host VM không phải Android ⇒ platformSupported thật là false; test bơm
  // override qua seam của client (prod không truyền gì nên giữ đúng khuôn).
  QuickPreviewChannel client() => QuickPreviewChannel(
        channel: channel,
        platformSupportedOverride: () => true,
      );

  test('dùng đúng control channel của bong bóng dịch màn hình', () {
    expect(
      ScreenTranslateProtocol.controlChannel,
      'in4up/screentranslate',
      reason: 'Quick Preview thêm method vào channel sẵn có, không dựng channel thứ hai',
    );
    expect(QuickPreviewProtocol.methodShowQuickPreview, 'showQuickPreview');
    expect(QuickPreviewProtocol.methodDismissQuickPreview, 'dismissQuickPreview');
  });

  test('có quyền → native giơ thẻ: show() true và payload đúng khoá Kotlin đọc', () async {
    MethodCall? seen;
    binding.setMockMethodCallHandler(channel, (call) async {
      seen = call;
      return true;
    });

    final shown = await client().show(
      localPath: '/data/files/in4up_incoming/giao_trinh.pdf',
      displayName: 'giao_trinh.pdf',
      mimeType: 'application/pdf',
      originalUri: 'content://provider/doc/1',
    );

    expect(shown, isTrue);
    expect(seen?.method, 'showQuickPreview');
    final args = seen?.arguments as Map<Object?, Object?>;
    expect(args['localPath'], '/data/files/in4up_incoming/giao_trinh.pdf');
    expect(args['displayName'], 'giao_trinh.pdf');
    expect(args['mimeType'], 'application/pdf');
    expect(args['originalUri'], 'content://provider/doc/1');
  });

  test('thiếu quyền → native trả false: show() false để nơi gọi mở thẳng', () async {
    binding.setMockMethodCallHandler(channel, (call) async => false);

    final shown = await client().show(
      localPath: '/data/files/in4up_incoming/bai.docx',
      displayName: 'bai.docx',
    );

    expect(shown, isFalse);
  });

  test('native chưa có method (MissingPlugin) → false, không ném exception', () async {
    // Không đăng ký handler nào: invokeMethod ném MissingPluginException,
    // đúng khuôn _boolCall của ScreenTranslateChannel.
    final shown = await client().show(
      localPath: '/data/files/in4up_incoming/bai.pdf',
      displayName: 'bai.pdf',
    );
    expect(shown, isFalse);
  });

  test('thu hồi quyền giữa phiên → show() lại thành false (mở thẳng) và dismiss được', () async {
    var granted = true;
    binding.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'showQuickPreview':
          return granted;
        case 'dismissQuickPreview':
          return true;
        default:
          return null;
      }
    });

    expect(
      await client().show(localPath: '/x/a.pdf', displayName: 'a.pdf'),
      isTrue,
      reason: 'trước khi thu hồi: thẻ giơ được',
    );

    granted = false; // user vừa tắt quyền overlay trong Settings
    expect(
      await client().show(localPath: '/x/a.pdf', displayName: 'a.pdf'),
      isFalse,
      reason: 'sau thu hồi: không giơ thẻ nữa, mở thẳng',
    );
    expect(await client().dismiss(), isTrue);
  });

  test('tệp ngoài PDF/Office bị chặn ở Dart trước khi gọi native', () async {
    var nativeCalls = 0;
    binding.setMockMethodCallHandler(channel, (call) async {
      nativeCalls++;
      return true;
    });

    final shown = await client().show(
      localPath: '/x/bai_nghe.mp3',
      displayName: 'bai_nghe.mp3',
      mimeType: 'audio/mpeg',
    );

    expect(shown, isFalse);
    expect(nativeCalls, 0, reason: 'không thuộc PDF/Office thì không tốn chuyến channel');
  });
}

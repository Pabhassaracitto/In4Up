// test/quick_preview/quick_preview_manifest_test.dart
//
// PLAN-065 S3 — invariant test đăng ký Android + khoá chéo Dart↔Kotlin theo
// khuôn test/files/incoming_file_open_test.dart (PSRC-222):
//   1. Manifest: service QuickPreviewOverlayService + FGS specialUse +
//      quyền SYSTEM_ALERT_WINDOW (dùng chung với bong bóng — quyền đã có từ
//      trước, lát này không thêm quyền mới).
//   2. Kotlin service: TYPE_APPLICATION_OVERLAY, kiểm quyền hai lần, tự gỡ
//      khi thu hồi quyền (detach listener), PdfRenderer trang đầu, cử chỉ
//      vuốt lên mở / vuốt xuống đóng, PendingIntent BAL khi mở reader.
//   3. MainActivity: chặn warm-intent trước khi giao Dart, moveTaskToBack,
//      nhánh ACTION_OPEN giao payload cho PSRC-222 router, đường thẳng giữ
//      nguyên khi hụt điều kiện.
//   4. Plugin: hai method showQuickPreview/dismissQuickPreview trên control
//      channel dùng chung.
//   5. Khớp tập đuôi PDF/Office giữa Dart gate và Kotlin service, khoá
//      payload với QuickPreviewChannel, chuỗi native đủ Anh + Việt.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/quick_preview/quick_preview_gate.dart';

String _read(String path) => File(path).readAsStringSync();

const _servicePath =
    'android/app/src/main/kotlin/com/in4up/screentranslate/QuickPreviewOverlayService.kt';
const _mainActivityPath =
    'android/app/src/main/kotlin/com/in4up/MainActivity.kt';
const _pluginPath =
    'android/app/src/main/kotlin/com/in4up/screentranslate/ScreenTranslatePlugin.kt';
const _manifestPath = 'android/app/src/main/AndroidManifest.xml';

/// Lấy các chuỗi nằm trong một khai báo tập hợp theo tên: Dart khai
/// `= <String>{ 'pdf', ... }`, Kotlin khai `= setOf( "pdf", ... )` — trích
/// đúng phần thân của khai báo đầu tiên sau marker rồi lấy mọi token chuỗi
/// (cả nháy đơn lẫn nháy kép).
Set<String> _extractQuotedSet(String source, String marker) {
  final at = source.indexOf(marker);
  expect(at, greaterThanOrEqualTo(0), reason: 'Không thấy $marker');
  final brace = source.indexOf('{', at);
  final paren = source.indexOf('setOf(', at);
  final String body;
  if (paren >= 0 && (brace < 0 || paren < brace)) {
    body = source.substring(paren, source.indexOf(')', paren));
  } else {
    expect(brace, greaterThanOrEqualTo(0), reason: 'Không thấy thân tập hợp của $marker');
    body = source.substring(brace, source.indexOf('}', brace));
  }
  return RegExp(r'''["']([a-z0-9]+)["']''')
      .allMatches(body)
      .map((m) => m.group(1)!)
      .toSet();
}

void main() {
  group('PLAN-065 S3 — bất biến Manifest', () {
    test('đăng ký QuickPreviewOverlayService dạng FGS specialUse, không exported', () {
      final manifest = _read(_manifestPath);

      expect(manifest, contains('SYSTEM_ALERT_WINDOW'),
          reason: 'Quyền overlay dùng chung với bong bóng phải còn nguyên');
      expect(
        manifest,
        contains(
          'android:name="com.in4up.screentranslate.QuickPreviewOverlayService"',
        ),
      );
      // Đoạn khai báo service phải mang specialUse (targetSdk 35 bắt buộc
      // khai foregroundServiceType nếu không sẽ vỡ lúc startForeground).
      final at = manifest.indexOf('QuickPreviewOverlayService');
      final declaration = manifest.substring(at, at + 600);
      expect(declaration, contains('android:foregroundServiceType="specialUse"'));
      expect(declaration, contains('android:exported="false"'));
      expect(declaration.contains('FOREGROUND_SERVICE_SPECIAL_USE'), isFalse,
          reason: 'Quyền FGS khai một lần ở đầu manifest, không khai trùng trong service');
      expect(
        manifest,
        contains('android.permission.FOREGROUND_SERVICE_SPECIAL_USE'),
        reason: 'specialUse cần quyền FGS tương ứng (đã có từ bong bóng)',
      );
    });
  });

  group('PLAN-065 S3 — bất biến Kotlin service', () {
    final service = _read(_servicePath);

    test('vẽ bằng TYPE_APPLICATION_OVERLAY trong FGS specialUse', () {
      expect(service, contains('TYPE_APPLICATION_OVERLAY'));
      expect(service, contains('FOREGROUND_SERVICE_TYPE_SPECIAL_USE'));
      expect(service, contains('startForeground('));
    });

    test('kiểm quyền overlay hai lần và không bao giờ tự xin quyền', () {
      // Lần 1 ở startFromActivity, lần 2 ở onStartCommand/showCard: quyền có
      // thể bị thu hồi giữa hai lần kiểm.
      final checks = RegExp(r'hasOverlayPermission\(').allMatches(service).length;
      expect(checks, greaterThanOrEqualTo(3),
          reason: 'kiểm ở cổng vào, ở onStartCommand và trước addView');
      expect(service, contains('Settings.canDrawOverlays'));
      expect(service.contains('ACTION_MANAGE_OVERLAY_PERMISSION'), isFalse,
          reason: 'INV: không tự mở màn hình xin quyền hệ thống');
    });

    test('thu hồi quyền giữa phiên → thẻ tự gỡ (detach listener)', () {
      expect(service, contains('cardDetachListener'));
      expect(service, contains('onViewDetachedFromWindow'));
      expect(service, contains('addOnAttachStateChangeListener(cardDetachListener)'));
      // Nhánh thu hồi thật phải dừng service, không giữ FGS rỗng.
      final detachAt = service.indexOf('onViewDetachedFromWindow');
      final afterDetach = service.substring(detachAt, detachAt + 1200);
      expect(afterDetach, contains('teardownSelf()'));
    });

    test('thumbnail trang đầu bằng PdfRenderer trên luồng nền, lỗi thì null lặng', () {
      expect(service, contains('PdfRenderer'));
      expect(service, contains('openPage(0)'));
      expect(service, contains('renderFirstPageThumbnail'));
      expect(service, contains('Thread {'));
    });

    test('vuốt lên/chạm = mở reader; vuốt xuống/đóng = tắt thẻ', () {
      expect(service, contains('SWIPE_THRESHOLD_DP'));
      expect(service, contains('openReaderFromCard'));
      expect(service, contains('dismissCard'));
      expect(service, contains('quick_preview_open_hint'));
    });

    test('mở reader từ nền qua PendingIntent + opt-in BAL (bài học FLAG_MUTABLE)', () {
      expect(service, contains('MODE_BACKGROUND_ACTIVITY_START_ALLOWED'));
      expect(service, contains('FLAG_MUTABLE'));
      expect(service, contains('backgroundActivityPendingIntent'));
      expect(service, contains('ACTION_OPEN'));
    });
  });

  group('PLAN-065 S3 — bất biến MainActivity (điểm chặn PSRC-222)', () {
    final mainKt = _read(_mainActivityPath);

    test('warm intent đủ điều kiện: giơ thẻ + moveTaskToBack, chưa giao Dart', () {
      expect(mainKt, contains('tryShowQuickPreview(payload)'));
      expect(mainKt, contains('moveTaskToBack(true)'));
      expect(mainKt, contains('if (!isInitialLaunch && tryShowQuickPreview(payload))'),
          reason: 'Chỉ chặn đường warm; cold start giữ nguyên mở thẳng');
    });

    test('chạm/vuốt thẻ: ACTION_OPEN quay vào đúng PSRC-222 router', () {
      expect(mainKt, contains('quickPreviewOpenPayload'));
      expect(mainKt, contains('QuickPreviewOverlayService.ACTION_OPEN'));
      expect(mainKt, contains('deliverIncomingPayload'),
          reason: 'giao qua kênh in4up/files như đường mở thường');
      expect(mainKt, contains('"quick_preview_open"'),
          reason: 'nguồn payload phân biệt với android_view/android_send');
    });

    test('hụt điều kiện (thiếu quyền/không phải PDF-Office) rơi về mở thẳng', () {
      expect(mainKt, contains('QuickPreviewOverlayService.startFromActivity'));
      final at = mainKt.indexOf('tryShowQuickPreview(payload)');
      final window = mainKt.substring(at, at + 400);
      expect(window, contains('return@post'),
          reason: 'chỉ return khi thẻ đã giơ; còn lại chảy xuống đường cũ ngay dưới');
    });
  });

  group('PLAN-065 S3 — khoá chéo Dart ↔ Kotlin', () {
    test('plugin đăng ký đúng hai method trên control channel dùng chung', () {
      final plugin = _read(_pluginPath);
      expect(plugin, contains('"showQuickPreview"'));
      expect(plugin, contains('"dismissQuickPreview"'));
      expect(plugin, contains('QuickPreviewOverlayService.startFromActivity'));
      expect(plugin, contains('const val CHANNEL = "in4up/screentranslate"'),
          reason: 'channel khai một chỗ trong companion CHANNEL của plugin dùng chung');
    });

    test('tập đuôi PDF/Office của Dart gate và Kotlin service trùng khớp', () {
      final dartGate = _read('lib/features/quick_preview/quick_preview_gate.dart');
      final kotlinSet = _extractQuotedSet(_read(_servicePath), 'DOCUMENT_EXTENSIONS');
      final dartSet = _extractQuotedSet(dartGate, 'documentExtensions');

      expect(kotlinSet, isNotEmpty);
      expect(dartSet, kotlinSet,
          reason: 'Lệch tập đuôi là lệch hành vi im lặng giữa hai tầng');
      expect(dartSet, QuickPreviewGate.documentExtensions);
    });

    test('khoá payload showQuickPreview trùng giữa Dart và Kotlin', () {
      final dartChannel =
          _read('lib/features/quick_preview/quick_preview_channel.dart');
      final plugin = _read(_pluginPath);
      for (final key in <String>['localPath', 'displayName', 'mimeType', 'originalUri']) {
        expect(dartChannel, contains("'$key'"), reason: 'Dart thiếu khoá $key');
        expect(plugin, contains('"$key"'), reason: 'Kotlin thiếu khoá $key');
      }
    });

    test('chuỗi native của thẻ có đủ bản Anh (mặc định) và bản Việt', () {
      final en = _read('android/app/src/main/res/values/strings_quick_preview.xml');
      final vi =
          _read('android/app/src/main/res/values-vi/strings_quick_preview.xml');
      for (final key in <String>[
        'quick_preview_title',
        'quick_preview_channel',
        'quick_preview_open_hint',
        'quick_preview_close',
      ]) {
        expect(en, contains(key), reason: 'EN thiếu $key');
        expect(vi, contains(key), reason: 'VI thiếu $key');
      }
    });

    test('không có chuỗi UI tiếng Việt trần nào trong Dart của lát (INV i18n)', () {
      // Gate + channel không chứa chuỗi hiển thị nào cho người dùng: mọi chữ
      // trên thẻ là chuỗi native đã có ở trên. Khoá điều này để lát sau thêm
      // chuỗi Dart thì buộc đi đúng hai catalog uiText/AppLocalizations.
      final gate = _read('lib/features/quick_preview/quick_preview_gate.dart');
      final channel =
          _read('lib/features/quick_preview/quick_preview_channel.dart');
      for (final src in <String>[gate, channel]) {
        expect(RegExp(r"Text\(\s*'[^']*[àáảãạăâèéêìíòóôõùúüýđ][^']*'").hasMatch(src), isFalse);
      }
    });
  });
}

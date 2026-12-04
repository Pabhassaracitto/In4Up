// §6 (owner 2026-11-24) — «Thêm từ từ màn hình chính», IPA tự điền.
//
// Ba tầng, ba cách kiểm khác nhau:
//   1. Dart (chạy được ngay): deep link `add_word` → điều hướng, dedup,
//      danh mục hành động. Test thật, không phải source-pin.
//   2. Kotlin/XML (không có compiler ở máy này): source-pin — canh để lần sửa
//      layout sau không âm thầm gỡ nút hoặc gỡ `EXTRA_TEXT`.
//   3. Hợp đồng hành vi: IPA phải do APP điền, không phải widget.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/home_widgets/models/widget_action_link.dart';
import 'package:in4up/features/home_widgets/models/widget_quick_action.dart';

String _read(String path) => File(path).readAsStringSync();

/// Bỏ dòng comment để pin không khớp nhầm vào lời bình luận.
String _code(String path) => _read(path)
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

void main() {
  group('§6 — deep link add_word', () {
    test('mở ô nhập từ trống khi không có w', () {
      final req = WidgetActionDeepLink.parse('in4up://action/add_word');
      expect(req?.kind, WidgetActionKind.addWord);
      expect(req?.wordHint, isNull);
    });

    test('điền sẵn từ khi có w hoặc word', () {
      expect(
        WidgetActionDeepLink.parse('in4up://action/add_word?w=serenity')
            ?.wordHint,
        'serenity',
      );
      expect(
        WidgetActionDeepLink.parse('in4up://action/add_word?word=serenity')
            ?.wordHint,
        'serenity',
      );
    });

    test('w cắt về 64 ký tự — dữ liệu lạ từ ngoài app', () {
      final long = 'a' * 200;
      final req = WidgetActionDeepLink.parse('in4up://action/add_word?w=$long');
      expect(req?.wordHint?.length, 64);
    });

    test('giữ nguyên dấu tiếng Việt trong w', () {
      final req = WidgetActionDeepLink.parse(
        'in4up://action/add_word?w=${Uri.encodeQueryComponent('từ bi')}',
      );
      expect(req?.wordHint, 'từ bi');
    });

    test('mọi hành động trong danh mục đều có deep link phân biệt', () {
      final uris = <String>{};
      for (final action in WidgetQuickActionId.values) {
        expect(action.sourceTitle.trim().isNotEmpty, isTrue,
            reason: '${action.name} thiếu nhãn');
        expect(action.sourceSubtitle.trim().isNotEmpty, isTrue,
            reason: '${action.name} thiếu mô tả');
        final uri = action.deepLinkUri;
        expect(uri.startsWith('in4up://'), isTrue);
        uris.add(uri);
      }
      expect(uris.length, WidgetQuickActionId.values.length);
    });

    test('addWord có thể ghim như mọi lối tắt khác', () {
      final action = WidgetQuickActionId.fromWireKey('add_word');
      expect(action, WidgetQuickActionId.addWord);
      expect(action?.deepLinkUri, 'in4up://action/add_word?src=widget');
    });
  });

  group('§6 — widget Android (source pin)', () {
    test('layout có nút + Từ và icon riêng', () {
      final layout = _read(
        'android/app/src/main/res/layout/widget_quick_bar.xml',
      );
      expect(layout.contains('@+id/btn_add_word'), isTrue);
      expect(layout.contains('@drawable/ic_widget_add_word'), isTrue);
      expect(
        File('android/app/src/main/res/drawable/ic_widget_add_word.xml')
            .existsSync(),
        isTrue,
      );
    });

    test('provider gắn PendingIntent cho nút đó', () {
      final kt = _code(
        'android/app/src/main/kotlin/com/in4up/widgets/QuickBarWidgetProvider.kt',
      );
      expect(kt.contains('R.id.btn_add_word'), isTrue);
      expect(kt.contains('in4up://action/add_word?src=widget'), isTrue);
    });

    test('mọi ngôn ngữ đều có nhãn cho nút', () {
      for (final dir in [
        'values',
        'values-vi',
        'values-hi',
        'values-zh-rCN',
        'values-zh-rTW',
        'values-si',
        'values-my',
        'values-th',
        'values-ja',
      ]) {
        final path = 'android/app/src/main/res/$dir/strings_widgets.xml';
        final xml = _read(path);
        expect(xml.contains('name="widget_add_word_short"'), isTrue,
            reason: '$path thiếu nhãn nút');
        expect(xml.contains('name="widget_add_word_desc"'), isTrue,
            reason: '$path thiếu mô tả trợ năng');
      }
    });

    test('icon key add_word được native ánh xạ', () {
      final store = _code(
        'android/app/src/main/kotlin/com/in4up/widgets/HomeWidgetStore.kt',
      );
      expect(store.contains('"add_word" -> R.drawable.ic_widget_add_word'),
          isTrue);
    });
  });

  group('§6 — chia sẻ văn bản thuần từ app khác', () {
    test('ACTION_SEND có EXTRA_TEXT được nhận, có EXTRA_STREAM thì không', () {
      final kt = _code(
        'android/app/src/main/kotlin/com/in4up/MainActivity.kt',
      );
      expect(kt.contains('private fun sharedPlainText('), isTrue);
      // Có tệp ⇒ để IncomingFileResolver xử lý, không biến thành tra từ.
      expect(kt.contains('Intent.EXTRA_STREAM'), isTrue);
      expect(kt.contains('Intent.EXTRA_TEXT'), isTrue);
      // Giới hạn độ dài cho dữ liệu lạ.
      expect(kt.contains('32768'), isTrue);
    });

    test('onNewIntent cũng nhận ACTION_SEND (app đang chạy)', () {
      final kt = _code(
        'android/app/src/main/kotlin/com/in4up/MainActivity.kt',
      );
      final start = kt.indexOf('override fun onNewIntent(');
      expect(start, greaterThan(-1));
      final block = kt.substring(start, start + 1800);
      expect(block.contains('Intent.ACTION_SEND'), isTrue);
      expect(block.contains('sharedPlainText('), isTrue);
    });

    test('xoá EXTRA_TEXT sau khi chuyển — xoay màn không xử lý lần hai', () {
      final kt = _read(
        'android/app/src/main/kotlin/com/in4up/MainActivity.kt',
      );
      expect(kt.contains('intent.removeExtra(Intent.EXTRA_TEXT)'), isTrue);
    });

    test('không đụng EXTRA_PROCESS_TEXT cũ (tương thích 100%)', () {
      final kt = _read(
        'android/app/src/main/kotlin/com/in4up/MainActivity.kt',
      );
      expect(kt.contains('Intent.EXTRA_PROCESS_TEXT'), isTrue);
      expect(kt.contains('Intent.ACTION_PROCESS_TEXT'), isTrue);
    });
  });

  group('§6 — IPA tự điền là việc của APP, không phải widget', () {
    test('sheet thêm từ đọc đúng cài đặt ipa_save_source', () {
      final dart = _code('lib/screens/tools/quick_add_word_sheet.dart');
      expect(dart.contains('getIpaSaveSource()'), isTrue);
      expect(dart.contains('IpaResolver.resolve('), isTrue);
      // Tôn trọng lựa chọn "Tắt": không lách qua đường khác.
      expect(dart.contains('IpaSaveMode.off'), isTrue);
      expect(dart.contains('return null;'), isTrue);
    });

    test('không ghi đè IPA người dùng đã có', () {
      final dart = _code('lib/screens/tools/quick_add_word_sheet.dart');
      expect(dart.contains("entry.phonetic?.trim() ?? ''"), isTrue);
      expect(dart.contains('if (existing.isNotEmpty) return existing;'), isTrue);
    });

    test('lưu qua VocabularyBridge — một đường lưu dùng chung', () {
      final dart = _code('lib/screens/tools/quick_add_word_sheet.dart');
      expect(dart.contains('VocabularyBridge.addContextual('), isTrue);
    });

    test('ô nhập tự bật bàn phím (một chạm là gõ được ngay)', () {
      final dart = _code('lib/screens/tools/quick_add_word_sheet.dart');
      expect(dart.contains('requestFocus()'), isTrue);
      expect(dart.contains('viewInsetsOf(context).bottom'), isTrue,
          reason: 'Bàn phím phải được chừa chỗ, không che nút Lưu');
    });
  });
}

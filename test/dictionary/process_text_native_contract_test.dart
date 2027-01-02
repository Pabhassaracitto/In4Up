import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final native = File('android/app/src/main/kotlin/com/in4up/MainActivity.kt').readAsStringSync();
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
  test('one Android PROCESS_TEXT route handles both cold and warm starts', () {
    expect(RegExp('android\\.intent\\.action\\.PROCESS_TEXT').allMatches(manifest).length, 1);
    expect(native, contains('getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)'));
    expect(native, contains('it.length <= 32768'));
    expect(native, contains('processChannel == null || !processTextListenerReady'));
    expect(native, contains('processTextListenerReady = true'));
    expect(native, contains('outState.putString(STATE_PENDING_PROCESS_TEXT, it)'));
    expect(native, contains('savedInstanceState.getString(STATE_PENDING_PROCESS_TEXT)'));
    expect(native, contains('val link = intent.dataString'));
    expect(native, contains('channel == null || !deepLinkListenerReady'));
    expect(native, isNot(contains('processTextLink(')));
  });
  test('dictionary bubble is explicitly controlled, read only and does not capture data', () {
    final service = File('android/app/src/main/kotlin/com/in4up/dictionary/DictionaryBubbleService.kt').readAsStringSync();
    final plugin = File('android/app/src/main/kotlin/com/in4up/dictionary/DictionaryBubblePlugin.kt').readAsStringSync();
    final worker = File('lib/features/dictionary/services/dict_bubble_entrypoint.dart').readAsStringSync();
    expect(manifest, contains('com.in4up.dictionary.DictionaryBubbleService'));
    final serviceBlock = manifest.split('com.in4up.dictionary.DictionaryBubbleService')[1].split('</service>')[0];
    expect(serviceBlock, contains('android:exported="false"'));
    expect(serviceBlock, contains('android:foregroundServiceType="specialUse"'));
    expect(service, contains('START_NOT_STICKY'));
    expect(service, contains('TYPE_APPLICATION_OVERLAY'));
    expect(service, contains('generation++'));
    expect(service, contains('lookupInFlight'));
    expect(service, contains('engine?.destroy()'));
    expect(service, isNot(contains('MediaProjection')));
    expect(service, isNot(contains('ClipboardManager')));
    expect(plugin, contains('Settings.canDrawOverlays'));
    expect(worker, contains('DictBubbleLookup.lookup'));
    expect(worker, isNot(contains('DictionaryService.instance')));
  });

  // THƯ-50 — smart collapse + meaning-first seams in the native service.
  // (Hành vi kéo/bounds/xoay của overlay chỉ kiểm được trên máy thật; đây là
  // hợp đồng cấu trúc để các seam đó không bị xoá âm thầm.)
  test('dictionary bubble remembers position and stays resize/rotation safe', () {
    final service = File('android/app/src/main/kotlin/com/in4up/dictionary/DictionaryBubbleService.kt').readAsStringSync();
    final lookup = File('lib/features/dictionary/services/dict_bubble_lookup.dart').readAsStringSync();
    expect(service, contains('KEY_POS_X'));
    expect(service, contains('putInt(KEY_POS_X'));
    expect(service, contains('bubbleBounds()'));
    expect(service, contains('registerDisplayListener'));
    expect(service, contains('onConfigurationChanged'));
    expect(service, contains('panelTargetSize()'));
    expect(service, contains('renderResult()'));
    expect(service, contains('parseEntries'));
    // Finite recovery (phản hồi Hub): timeout phải qua guard + restart worker,
    // không chỉ ẩn UI — callback cũ bị bỏ qua bằng id/generation.
    expect(service, contains('DictBubbleLookupGuard'));
    expect(service, contains('lookupGuard.timeout'));
    expect(service, contains('restartWorker()'));
    expect(service, contains('R.string.dict_bubble_show_more'));
    expect(service, contains('R.string.dict_bubble_show_less'));
    expect(lookup, contains('DictBubbleEntry.fromEntry'));
    // Off stays off: the service never asks to be restarted by the system.
    expect(service, contains('START_NOT_STICKY'));
    expect(service, isNot(contains('ClipboardManager')));
    expect(service, isNot(contains('MediaProjection')));
  });

  test('dict_bubble_show_more/less strings exist in every bubble locale', () {
    const dirs = ['values', 'values-vi', 'values-hi', 'values-ja', 'values-my',
      'values-si', 'values-th', 'values-zh', 'values-zh-rTW'];
    for (final dir in dirs) {
      final file = File('android/app/src/main/res/$dir/strings_dictionary_bubble.xml');
      expect(file.existsSync(), isTrue, reason: dir);
      final body = file.readAsStringSync();
      expect(body, contains('dict_bubble_show_more'), reason: dir);
      expect(body, contains('dict_bubble_show_less'), reason: dir);
    }
    final dflt = File('android/app/src/main/res/values/strings_dictionary_bubble.xml').readAsStringSync();
    expect(dflt, contains('Show more'));
    // Locale rule #5: non-vi locales must not carry Vietnamese UI text.
    expect(dflt, isNot(contains('Xem thêm')));
    final vi = File('android/app/src/main/res/values-vi/strings_dictionary_bubble.xml').readAsStringSync();
    expect(vi, contains('Xem thêm'));
  });

}

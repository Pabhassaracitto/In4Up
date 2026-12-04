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

}

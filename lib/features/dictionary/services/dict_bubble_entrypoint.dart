import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'dict_bubble_lookup.dart';

/// A background engine used only by the Android overlay. No runApp, network,
/// clipboard, provider initialization or writable DictionaryService singleton.
@pragma('vm:entry-point')
Future<void> dictionaryBubbleMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('in4up/dictionary_bubble/worker');
  channel.setMethodCallHandler((call) async {
    if (call.method != 'lookup') throw MissingPluginException();
    final value = call.arguments;
    if (value is! String) return const DictBubbleResult(invalidQuery: true).toMap();
    return (await DictBubbleLookup.lookup(value)).toMap();
  });
  // The engine can start Dart before native has attached its handler.
  for (var i = 0; i < 50; i++) {
    try {
      await channel.invokeMethod<void>('ready');
      return;
    } on MissingPluginException {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
}

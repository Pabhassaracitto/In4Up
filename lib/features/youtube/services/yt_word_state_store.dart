import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../models/yt_subtitle.dart' show WordState;

/// Shared, per-word access to the existing YouTube state map. All callers in
/// this process serialize read/modify/write: no screen may replace a stale
/// copy of the whole map. Unknown keys and values are preserved verbatim.
class YtWordStateStore extends ChangeNotifier {
  YtWordStateStore._(this._read, this._write);

  @visibleForTesting
  YtWordStateStore.forTest({
    required Future<String?> Function() read,
    required Future<void> Function(String) write,
  }) : this._(read, write);

  static final YtWordStateStore instance = YtWordStateStore._(_readHive, _writeHive);
  static const _boxName = 'yt_lr_word_states';
  static const _mapKey = 'map';

  static Future<Box<String>> _box() async {
    if (Hive.isBoxOpen(_boxName)) return Hive.box<String>(_boxName);
    return Hive.openBox<String>(_boxName);
  }
  static Future<String?> _readHive() async => (await _box()).get(_mapKey);
  static Future<void> _writeHive(String value) async => (await _box()).put(_mapKey, value);

  final Future<String?> Function() _read;
  final Future<void> Function(String) _write;
  Future<void> _tail = Future<void>.value();
  Map<String, WordState> _states = const {};

  Map<String, WordState> get states => Map.unmodifiable(_states);
  static String normalize(String text) => text.trim().toLowerCase();
  WordState stateOf(String text) => _states[normalize(text)] ?? WordState.unknown;

  Future<T> _enqueue<T>(Future<T> Function() operation) {
    final done = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        done.complete(await operation());
      } catch (error, stack) {
        done.completeError(error, stack);
      }
    });
    return done.future;
  }

  Map<String, dynamic> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    final value = jsonDecode(raw);
    if (value is! Map<String, dynamic>) throw const FormatException('Invalid word state map');
    return value;
  }

  void _publish(Map<String, dynamic> raw) {
    final next = <String, WordState>{};
    for (final entry in raw.entries) {
      final state = switch (entry.value) {
        'known' => WordState.known,
        'learning' => WordState.learning,
        'ignored' => WordState.ignored,
        _ => WordState.unknown,
      };
      if (state != WordState.unknown) next[normalize(entry.key)] = state;
    }
    _states = Map.unmodifiable(next);
    notifyListeners();
  }

  Future<void> refresh() => _enqueue(() async {
    _publish(_decode(await _read()));
  });

  /// Throws on storage/format failure and publishes only after a successful
  /// write. A failed operation never blocks later queued operations.
  Future<void> setStateFor(String word, WordState state) => _enqueue(() async {
    final key = normalize(word);
    if (key.isEmpty) throw ArgumentError.value(word, 'word', 'Empty word');
    final map = _decode(await _read());
    // Older maps may contain mixed-case keys. Replace all aliases of this
    // particular word without touching any other stored value.
    map.removeWhere((storedKey, _) => normalize(storedKey) == key);
    if (state == WordState.unknown) {
      map.remove(key);
    } else {
      map[key] = state.name;
    }
    await _write(jsonEncode(map));
    _publish(map);
  });
}

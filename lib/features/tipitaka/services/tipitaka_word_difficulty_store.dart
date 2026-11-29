import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:in4up/features/tipitaka/models/word_difficulty.dart';

/// Global word ratings and the books in which the learner explicitly rated them.
/// A book profile is not a census of its vocabulary: older global ratings have
/// no known provenance and are deliberately not attributed to any book.
class TipitakaWordDifficultyStore extends ChangeNotifier {
  TipitakaWordDifficultyStore._();

  @visibleForTesting
  TipitakaWordDifficultyStore.forTesting();

  static final TipitakaWordDifficultyStore instance =
      TipitakaWordDifficultyStore._();

  static const String _kMap = 'tipitaka.word_difficulty.v1';
  static const String _kBooks = 'tipitaka.word_difficulty.books.v1';

  final Map<String, String> _levels = {};
  final Map<String, Set<String>> _bookWords = {};
  bool _loaded = false;
  Future<void>? _loading;
  Future<void> _writes = Future.value();

  bool get isLoaded => _loaded;

  TipitakaWordLevel levelFor(String normalizedWord) {
    final value = _levels[normalizedWord];
    return TipitakaWordLevel.values.firstWhere(
      (level) => level.name == value,
      orElse: () => TipitakaWordLevel.none,
    );
  }

  bool hasAny() => _levels.isNotEmpty;

  /// Counts unique rated words, using their current global level.
  Map<TipitakaWordLevel, int> profileForBook(String bookKey) {
    final counts = <TipitakaWordLevel, int>{};
    for (final word in _bookWords[bookKey] ?? <String>{}) {
      final level = levelFor(word);
      if (level != TipitakaWordLevel.none) {
        counts[level] = (counts[level] ?? 0) + 1;
      }
    }
    return counts;
  }

  Future<void> ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kMap);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            if (entry.key is String && entry.value is String) {
              _levels[entry.key as String] = entry.value as String;
            }
          }
        }
      }
      final booksRaw = prefs.getString(_kBooks);
      if (booksRaw != null) {
        final decoded = jsonDecode(booksRaw);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            if (entry.key is String && entry.value is List) {
              _bookWords[entry.key as String] =
                  (entry.value as List).whereType<String>().toSet();
            }
          }
        }
      }
    } catch (_) {
      // Ratings are optional; a broken preference must not block the reader.
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> setLevel(String normalizedWord, TipitakaWordLevel level,
      {String? bookKey}) async {
    await ensureLoaded();
    if (normalizedWord.isEmpty) return;
    if (level == TipitakaWordLevel.none) {
      await removeLevel(normalizedWord);
      return;
    }
    _levels[normalizedWord] = level.name;
    if (bookKey != null && bookKey.isNotEmpty) {
      _bookWords.putIfAbsent(bookKey, () => <String>{}).add(normalizedWord);
    }
    notifyListeners();
    await _persist();
  }

  Future<void> removeLevel(String normalizedWord) async {
    await ensureLoaded();
    if (_levels.remove(normalizedWord) == null) return;
    for (final words in _bookWords.values) {
      words.remove(normalizedWord);
    }
    _bookWords.removeWhere((_, words) => words.isEmpty);
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() {
    // Capture each snapshot and serialize writes, so rapid ratings cannot
    // overwrite a newer state with an older asynchronous write.
    final levels = jsonEncode(_levels);
    final books = jsonEncode(_bookWords.map(
      (key, words) => MapEntry(key, words.toList()..sort()),
    ));
    _writes = _writes.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kMap, levels);
        await prefs.setString(_kBooks, books);
      } catch (_) {
        // Best effort; state remains usable in memory.
      }
    });
    return _writes;
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../models/vocab_context.dart';
import '../../../models/vocabulary_type.dart';
import '../../../providers/vocabulary_bridge.dart';

/// Facade đọc–ghi độ khó từ của reader Tipiṭaka.
///
/// TPI-LEARN-002: trước đây store có enum + SharedPreferences riêng
/// (`tipitaka.word_difficulty.v1`) ⇒ cùng một từ, tab Đọc nói "Trung bình"
/// còn Tipiṭaka không biết gì (bài học đã ghi ở `yt_player_screen.dart`).
/// Nay:
///
///  * **Ghi** luôn đi qua `VocabularyBridge.upsertDifficulty` — đường dùng
///    chung của Đọc/PDF/Web/YouTube/wordlist — khi bridge đã sẵn sàng;
///  * **Đọc** = overlay từ `VocabularyProvider` (authoritative), thắng bản
///    legacy trong prefs (fallback khi bridge chưa init — ví dụ test);
///  * **Migration 1 lần** đẩy ratings cũ vào kho chung, đánh dấu cờ
///    `tipitaka.word_difficulty.migrated.v1` (dữ liệu cũ GIỮ lại làm dấu
///    vết — không xoá, hồi phục được);
///  * **Provenance theo sách** (`profileForBook` cho study rail) vẫn nằm ở
///    prefs `tipitaka.word_difficulty.books.v1` — việc riêng của Tipiṭaka,
///    không cần kho chung biết.
///
/// Không đổi schema DB Tipiṭaka, không đổi FSRS/SM-2.
class TipitakaWordDifficultyStore extends ChangeNotifier {
  TipitakaWordDifficultyStore._();

  @visibleForTesting
  TipitakaWordDifficultyStore.forTesting();

  static final TipitakaWordDifficultyStore instance =
      TipitakaWordDifficultyStore._();

  static const String _kMap = 'tipitaka.word_difficulty.v1';
  static const String _kBooks = 'tipitaka.word_difficulty.books.v1';
  static const String _kMigrated = 'tipitaka.word_difficulty.migrated.v1';

  /// Ratings do reader này ghi (mirror cục bộ — dùng khi bridge chưa init và
  /// làm nguồn cho migration). Khi bridge sẵn sàng thì overlay chung thắng.
  final Map<String, DifficultyLevel> _legacy = {};

  /// Overlay từ kho chung — dựng lại mỗi khi `VocabularyProvider` notify.
  final Map<String, DifficultyLevel> _shared = {};

  /// Từ đã chấm trong sách nào (provenance cho rail thư viện).
  final Map<String, Set<String>> _bookWords = {};

  bool _loaded = false;
  bool _attached = false;
  bool _migrated = false;
  bool _disposed = false;
  Future<void>? _loading;
  Future<void> _writes = Future.value();

  bool get isLoaded => _loaded;

  /// `null` = chưa đánh giá.
  DifficultyLevel? levelFor(String normalizedWord) {
    final key = normalizeVocabKey(normalizedWord);
    if (key.isEmpty) return null;
    return _shared[key] ?? _legacy[key];
  }

  bool hasAny() => _shared.isNotEmpty || _legacy.isNotEmpty;

  /// Số từ ĐÁNH GIÁ trong sách (unique) theo mức hiện tại — không phải bản
  /// đồ toàn bộ từ vựng của sách.
  Map<DifficultyLevel, int> profileForBook(String bookKey) {
    final counts = <DifficultyLevel, int>{};
    for (final word in _bookWords[bookKey] ?? <String>{}) {
      final level = levelFor(word);
      if (level != null) {
        counts[level] = (counts[level] ?? 0) + 1;
      }
    }
    return counts;
  }

  /// Mức hiện tại của các từ đã chấm trong sách (TPI-LEARN-002 F5) — đầu
  /// vào cho "ôn từ khó của sách này" và cho việc quyết định có hiện độ
  /// phủ ở thư viện hay không.
  Map<String, DifficultyLevel> ratingsForBook(String bookKey) {
    final out = <String, DifficultyLevel>{};
    for (final word in _bookWords[bookKey] ?? <String>{}) {
      final level = levelFor(word);
      if (level != null) out[word] = level;
    }
    return out;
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
              final level = _levelFromName(entry.value as String);
              if (level != null) {
                _legacy[normalizeVocabKey(entry.key as String)] = level;
              }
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
                  (entry.value as List)
                      .whereType<String>()
                      .map(normalizeVocabKey)
                      .where((word) => word.isNotEmpty)
                      .toSet();
            }
          }
        }
      }
      _migrated = prefs.getBool(_kMigrated) ?? false;
    } catch (_) {
      // Ratings are optional; a broken preference must not block the reader.
    }
    _loaded = true;
    _attachToBridge();
    _notify();
  }

  /// Gắn vào kho chung: ngay nếu bridge đã init, hoặc một lần khi init chạy
  /// (main_shell) — sau đó migration + lắng nghe đổi dữ liệu xuyên tab.
  void _attachToBridge() {
    if (_attached || _disposed) return;
    VocabularyBridge.addReadyListener(_onBridgeReady);
  }

  void _onBridgeReady() {
    if (_attached || _disposed || !VocabularyBridge.isReady) return;
    _attached = true;
    VocabularyBridge.notifier?.addListener(_onVocabularyChanged);
    final changed = _rebuildShared();
    unawaited(_migrateLegacyToShared());
    if (changed) _notify();
  }

  void _onVocabularyChanged() {
    if (_disposed) return;
    if (_rebuildShared()) _notify();
  }

  /// Dựng lại overlay từ kho chung; trả về true nếu có thay đổi.
  bool _rebuildShared() {
    if (!VocabularyBridge.isReady) return false;
    final next = <String, DifficultyLevel>{};
    for (final entry in VocabularyBridge.exportDifficultyMap().entries) {
      final key = normalizeVocabKey(entry.key);
      if (key.isEmpty) continue;
      final level = _levelFromName(entry.value);
      if (level != null) next[key] = level;
    }
    if (next.length == _shared.length &&
        next.entries.every((e) => _shared[e.key] == e.value)) {
      return false;
    }
    _shared
      ..clear()
      ..addAll(next);
    return true;
  }

  /// Đẩy ratings legacy vào kho chung MỘT LẦN; khoá kho chung đã có
  /// (user chấm ở tab Đọc) không bị ghi đè. Sau đó đánh dấu đã migration.
  Future<void> _migrateLegacyToShared() async {
    if (_migrated || _disposed || !VocabularyBridge.isReady) return;
    try {
      for (final entry in _legacy.entries) {
        if (_shared.containsKey(entry.key)) continue;
        VocabularyBridge.upsertDifficulty(
          text: entry.key,
          difficulty: entry.value,
          language: 'pi',
          topic: 'Tipitaka',
          context: _bookContextFor(entry.key),
        );
      }
      _migrated = true;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kMigrated, true);
      if (_rebuildShared()) _notify();
    } catch (e) {
      debugPrint('tipitaka difficulty migration failed: $e');
    }
  }

  /// Gắn provenance "từ này đã chấm trong sách nào" vào ngữ cảnh kho chung
  /// (mẫu `sourceRef` của YouTube: `youtube:<id>` → `tipitaka:<bookKey>`).
  VocabContext? _bookContextFor(String word) {
    for (final book in _bookWords.entries) {
      if (book.value.contains(word)) {
        return VocabContext.fromStory(
          storyTitle: 'Tipitaka',
          lineIndex: 0,
          surroundingText: word,
          sourceRef: book.key,
          sourceRefType: 'tipitaka',
          anchorText: word,
        );
      }
    }
    return null;
  }

  Future<void> setLevel(
    String normalizedWord,
    DifficultyLevel level, {
    String? bookKey,
    String language = 'pi',
  }) async {
    await ensureLoaded();
    final key = normalizeVocabKey(normalizedWord);
    if (key.isEmpty || _disposed) return;
    _legacy[key] = level;
    if (bookKey != null && bookKey.isNotEmpty) {
      _bookWords.putIfAbsent(bookKey, () => <String>{}).add(key);
    }
    _notify();
    await _persist();
    if (VocabularyBridge.isReady) {
      VocabularyBridge.upsertDifficulty(
        text: key,
        difficulty: level,
        language: language,
        topic: 'Tipitaka',
        // TPI-LEARN-002 F9 (#23) — cụm nhiều từ (đa âm tiết/idiom) phải
        // phân loại 'phrase' như tab Đọc: input có khoảng trắng ⇒ phrase;
        // key sau normalize đã bỏ khoảng trắng nên nhận diện từ INPUT.
        forceType: normalizedWord.contains(RegExp(r'\s'))
            ? VocabularyType.phrase
            : null,
        context: bookKey == null || bookKey.isEmpty
            ? null
            : VocabContext.fromStory(
                storyTitle: 'Tipitaka',
                lineIndex: 0,
                surroundingText: key,
                sourceRef: bookKey,
                sourceRefType: 'tipitaka',
                anchorText: key,
              ),
      );
      if (_rebuildShared()) _notify();
    }
  }

  Future<void> removeLevel(String normalizedWord) async {
    await ensureLoaded();
    final key = normalizeVocabKey(normalizedWord);
    if (key.isEmpty || _disposed) return;
    var changed = _legacy.remove(key) != null;
    // Map.remove trả về giá trị (DifficultyLevel?), không phải bool.
    if (_shared.remove(key) != null) changed = true;
    for (final words in _bookWords.values) {
      if (words.remove(key)) changed = true;
    }
    _bookWords.removeWhere((_, words) => words.isEmpty);
    if (VocabularyBridge.isReady) {
      final entry = VocabularyBridge.findByWord(key);
      if (entry != null && entry.userDifficulty != null) {
        VocabularyBridge.updateDifficulty(entry.id, null);
        if (_rebuildShared()) changed = true;
      }
    }
    if (!changed) return;
    _notify();
    await _persist();
  }

  static DifficultyLevel? _levelFromName(String name) {
    for (final level in DifficultyLevel.values) {
      if (level.name == name) return level;
    }
    return null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _persist() {
    // Capture each snapshot and serialize writes, so rapid ratings cannot
    // overwrite a newer state with an older asynchronous write.
    final levels = jsonEncode(_legacy.map(
      (key, level) => MapEntry(key, level.name),
    ));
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

  @override
  void dispose() {
    _disposed = true;
    VocabularyBridge.notifier?.removeListener(_onVocabularyChanged);
    super.dispose();
  }
}

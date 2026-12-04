// lib/screens/memory_mode/services/memory_vocab_audio.dart
//
// AUDIT v1.30.1 (mục 8) & ADR-0069 / PLAN-063 (D2, P2.2):
//   • Công tắc toàn cục «Tự đọc» trên MemoryTopBar tách biệt khỏi nút loa cục
//     bộ trên từng thẻ.
//   • P2.2: Ưu tiên phát đoạn cắt âm thanh người thật gốc `audioPath
//     [audioStart..audioEnd]` của câu chứa từ (nếu tệp tồn tại trên thiết bị),
//     tự động fallback mượt sang TTS theo thẻ ngôn ngữ `BCP-47` khi thiếu tệp
//     hoặc không có đoạn cắt.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../features/tts/tts_service.dart';
import '../../../models/word_entry.dart';
import '../models/memory_context_audio_logic.dart';
import '../models/memory_item.dart';

/// Khoá SharedPreferences cho công tắc «tự đọc từ vựng».
const String kMemoryVocabAutoReadPrefKey = 'memory_vocab_auto_read';

/// Ngôn ngữ mặc định dùng để đọc từ vựng khi chưa biết mã ngôn ngữ bài học.
const String kMemoryVocabSpeakLanguage = 'auto';

/// Đọc (nói) một mục từ vựng bằng TTS (kèm mã ngôn ngữ `BCP-47` nếu có).
///
/// Không ném lỗi ra UI: máy thiếu engine TTS chỉ im lặng — thẻ nhớ vẫn dùng
/// được, đây là tiện ích phụ.
Future<void> speakMemoryVocab(
  String word, {
  String language = kMemoryVocabSpeakLanguage,
}) async {
  final trimmed = word.trim();
  if (trimmed.isEmpty) return;
  final bcp47 = resolveBcp47LanguageTag(language);
  try {
    await TtsService().speak(
      trimmed,
      language: bcp47,
      matchVoiceLanguage: true,
    );
  } catch (e) {
    debugPrint('Memory vocab audio: $e');
  }
}

/// Công tắc «tự đọc từ vựng» & bộ điều phối phát âm thanh thẻ nhớ (ưu tiên
/// đoạn cắt người thật `[audioStart..audioEnd]` trước khi fallback TTS).
class MemoryVocabAudio {
  MemoryVocabAudio._()
      : _readPreference = _readSavedAutoRead,
        _writePreference = _writeSavedAutoRead,
        _stopPlayback = null,
        _speakWord = ((word) => speakMemoryVocab(word)),
        _speakWordWithLanguage = speakMemoryVocab,
        _playClipOverride = null;

  @visibleForTesting
  MemoryVocabAudio.test({
    required Future<bool> Function() readPreference,
    required Future<void> Function(bool) writePreference,
    required Future<void> Function() stopPlayback,
    required Future<void> Function(String) speakWord,
    Future<void> Function(String word, {String language})?
        speakWordWithLanguage,
    Future<bool> Function(String path, {Duration? start, Duration? end})?
        playClip,
  })  : _readPreference = readPreference,
        _writePreference = writePreference,
        _stopPlayback = stopPlayback,
        _speakWord = speakWord,
        _speakWordWithLanguage = speakWordWithLanguage,
        _playClipOverride = playClip;

  static final MemoryVocabAudio instance = MemoryVocabAudio._();

  /// Seam tĩnh phục vụ kiểm thử widget của `WordDetailSheet` / `FlashcardPresenter`.
  @visibleForTesting
  static Future<bool> Function(MemoryResolvedAudioClip clip)?
      playClipTestOverride;

  @visibleForTesting
  static Future<void> Function(String word, String language)? speakTestOverride;

  final Future<bool> Function() _readPreference;
  final Future<void> Function(bool) _writePreference;
  final Future<void> Function()? _stopPlayback;
  final Future<void> Function(String) _speakWord;
  final Future<void> Function(String word, {String language})?
      _speakWordWithLanguage;
  final Future<bool> Function(String path, {Duration? start, Duration? end})?
      _playClipOverride;

  /// Khởi tạo lười để không mở plugin native trong môi trường host unit test.
  AudioPlayer? _clipPlayer;
  int _clipGeneration = 0;

  static Future<bool> _readSavedAutoRead() async =>
      (await SharedPreferences.getInstance())
              .getBool(kMemoryVocabAutoReadPrefKey) ??
          false;

  static Future<void> _writeSavedAutoRead(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kMemoryVocabAutoReadPrefKey, value);
  }

  final ValueNotifier<bool> autoRead = ValueNotifier<bool>(false);

  Future<void>? _loadFuture;
  Future<void> _saveFuture = Future<void>.value();
  Future<void> _stopFuture = Future<void>.value();
  int _revision = 0;

  /// Allows a view awaiting preference storage to discard an obsolete action.
  int get revision => _revision;

  /// Share an in-flight load between the garden and an opening review session.
  Future<void> ensureLoaded() => _loadFuture ??= _load();

  Future<void> _load() async {
    final revision = _revision;
    try {
      final saved = await _readPreference();
      // A user action that happened while preferences were loading wins.
      if (revision == _revision) autoRead.value = saved;
    } catch (e) {
      debugPrint('MemoryVocabAudio load: $e');
      _loadFuture = null;
    }
  }

  /// Turn off audio immediately, rather than waiting for preference storage.
  /// Serialize writes so a slow earlier write cannot restore an obsolete value.
  Future<void> setAutoRead(bool value) async {
    if (autoRead.value == value) return;
    autoRead.value = value;
    _revision++;
    if (!value) {
      // Stops themselves are serialized too; otherwise an older slow stop can
      // silence playback started after a newer stop has completed.
      _stopFuture = _stopFuture.then((_) => _stopNow());
    }
    _saveFuture = _saveFuture.then((_) async {
      try {
        await _writePreference(value);
      } catch (e) {
        debugPrint('MemoryVocabAudio save: $e');
      }
    });
    await Future.wait([_saveFuture, _stopFuture]);
  }

  Future<void> _stopNow() async {
    _clipGeneration++;
    final overrideStop = _stopPlayback;
    if (overrideStop != null) {
      try {
        await overrideStop();
      } catch (_) {}
      return;
    }
    try {
      await _clipPlayer?.stop();
    } catch (_) {}
    try {
      await TtsService().stop();
    } catch (_) {}
  }

  /// Toggle and read immediately only if this is still the latest action.
  Future<void> toggleFor({required String word}) async {
    await ensureLoaded();
    final next = !autoRead.value;
    final saving = setAutoRead(next);
    final revision = _revision;
    await saving;
    if (next && autoRead.value && revision == _revision) {
      await _speakWord(word);
    }
  }

  /// ADR-0069 (D2) — công tắc toàn cục «Tự đọc» trên MemoryTopBar: bật/tắt
  /// trạng thái xuyên Vườn & Danh sách, không gắn nhầm vào nút loa từng thẻ.
  Future<void> toggleAutoRead() async {
    await ensureLoaded();
    await setAutoRead(!autoRead.value);
  }

  /// ADR-0069 (D2) — hành động cục bộ đọc TTS cho từ (không đảo trạng thái
  /// [autoRead]). Truyền [languageCode] để chuẩn hóa sang `BCP-47`.
  Future<void> speakOnce(
    String word, {
    String? languageCode,
  }) async {
    final trimmed = word.trim();
    if (trimmed.isEmpty) return;
    await _stopFuture;
    final bcp47 = resolveBcp47LanguageTag(languageCode);
    final staticSpeak = speakTestOverride;
    if (staticSpeak != null && _stopPlayback == null) {
      await staticSpeak(trimmed, bcp47);
      return;
    }
    final withLang = _speakWordWithLanguage;
    if (withLang != null && bcp47 != kMemoryVocabSpeakLanguage) {
      await withLang(trimmed, language: bcp47);
    } else if (withLang != null && _stopPlayback == null) {
      await withLang(trimmed, language: bcp47);
    } else {
      await _speakWord(trimmed);
    }
  }

  /// ADR-0069 · PLAN-063 (P2.2) — ưu tiên phát đoạn cắt âm thanh gốc
  /// `[audioStart..audioEnd]` của câu chứa từ; nếu không có clip hoặc tệp gốc
  /// không khả dụng trên thiết bị thì tự động fallback sang TTS chuẩn `BCP-47`.
  ///
  /// Trả về `true` nếu đã phát đoạn cắt âm thanh gốc, `false` nếu dùng TTS.
  Future<bool> speakItem(
    MemoryItem item, {
    WordEntry? entry,
    String? languageCode,
  }) async {
    await _stopFuture;
    final clip = resolveMemoryAudioClip(item, entry: entry);
    if (clip != null) {
      final played = await playContextClip(clip);
      if (played) return true;
    }
    await speakOnce(
      item.word,
      languageCode: languageCode ?? entry?.language,
    );
    return false;
  }

  /// Phát trực tiếp đoạn cắt âm thanh gốc `[clip.start..clip.end]`.
  /// Trả về `false` (không ném lỗi) nếu tệp không tồn tại hoặc player lỗi.
  Future<bool> playContextClip(MemoryResolvedAudioClip clip) async {
    await _stopFuture;
    if (!isValidAudioClipRange(
      audioPath: clip.audioPath,
      start: clip.start,
      end: clip.end,
    )) {
      return false;
    }

    final staticClip = playClipTestOverride;
    if (staticClip != null && _playClipOverride == null) {
      return staticClip(clip);
    }

    final override = _playClipOverride;
    if (override != null) {
      try {
        return await override(
          clip.audioPath,
          start: clip.start,
          end: clip.end,
        );
      } catch (e) {
        debugPrint('MemoryVocabAudio test clip error: $e');
        return false;
      }
    }

    return _playNativeClipOnDisk(
      clip.audioPath,
      start: clip.start,
      end: clip.end,
    );
  }

  Future<bool> _playNativeClipOnDisk(
    String path, {
    Duration? start,
    Duration? end,
  }) async {
    final token = ++_clipGeneration;
    try {
      final file = File(path);
      if (!file.existsSync()) return false;

      try {
        await TtsService().stop();
      } catch (_) {}
      if (token != _clipGeneration) return false;

      final player = _clipPlayer ??= AudioPlayer();
      await player.stop();
      if (token != _clipGeneration) return false;

      final duration = await player.setFilePath(path);
      if (token != _clipGeneration) return false;

      final validStart = start != null && start >= Duration.zero ? start : null;
      Duration? validEnd = end;
      if (validEnd != null && duration != null && validEnd > duration) {
        validEnd = duration;
      }
      if (validStart != null && duration != null && validStart >= duration) {
        return false;
      }
      if (validStart != null && validEnd != null && validEnd <= validStart) {
        validEnd = null;
      }

      await player.setClip(start: validStart, end: validEnd);
      if (token != _clipGeneration) return false;
      await player.setLoopMode(LoopMode.off);
      if (token != _clipGeneration) return false;
      await player.seek(Duration.zero);
      if (token != _clipGeneration) return false;
      unawaited(player.play());
      return true;
    } catch (e) {
      debugPrint('MemoryVocabAudio clip fallback to TTS ($path): $e');
      return false;
    }
  }
}

// lib/screens/memory_mode/services/memory_vocab_audio.dart
//
// AUDIT v1.30.1 (mục 8) — «SRS chưa có âm thanh từ vựng: icon loa tự đọc từ
// vựng; chạm vào nó thì tắt tự động đọc».
//
// Trước đây vườn nhớ (SRS) hoàn toàn im lặng: không có loa, không có cách
// nghe phát âm của từ đang ôn, dù mọi bề mặt khác (từ điển, PDF wordlist, tab
// Đọc) đều đã có `TtsService`.
//
// Hành vi được chốt ở đây (một chỗ, test được trên host VM nếu cần tách tiếp):
//   • Bấm loa lần đầu  → BẬT tự đọc + đọc NGAY từ đó (một hành động = hai
//     điều người dùng muốn, không phải bấm thêm lần nữa).
//   • Bấm loa lần nữa  → TẮT tự đọc + dừng audio đang phát (không để tiếng
//     chạy tiếp sau khi đã bảo tắt).
//   • Tự đọc = mỗi lần một thẻ được chọn (chạm thẻ) hoặc khi lật thẻ, đọc
//     đúng từ của thẻ đó — không đọc hàng loạt, không đọc khi cuộn.
//
// Trạng thái lưu ở SharedPreferences (khoá riêng, không đụng `MemoryItem`):
// người dùng đã bật thì lần mở app sau vẫn bật.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../features/tts/tts_service.dart';

/// Khoá SharedPreferences cho công tắc «tự đọc từ vựng».
const String kMemoryVocabAutoReadPrefKey = 'memory_vocab_auto_read';

/// Ngôn ngữ dùng để đọc từ vựng.
///
/// `MemoryItem` không có trường `language`, và vườn nhớ chứa từ của TÀI LIỆU
/// đang học (Anh/Trung/Nhật/Hàn/… tuỳ người dùng). Vì vậy luôn để `auto`:
/// `TtsService` tự khớp giọng theo `matchVoiceLanguage: true` — ghim `vi-VN`
/// sẽ đọc từ tiếng Nhật bằng giọng Việt, tệ hơn nhiều so với để engine chọn.
const String kMemoryVocabSpeakLanguage = 'auto';

/// Đọc (nói) một mục từ vựng bằng TTS.
///
/// Không ném lỗi ra UI: máy thiếu engine TTS chỉ im lặng — thẻ nhớ vẫn dùng
/// được, đây là tiện ích phụ.
Future<void> speakMemoryVocab(String word) async {
  final trimmed = word.trim();
  if (trimmed.isEmpty) return;
  try {
    await TtsService().speak(
      trimmed,
      language: kMemoryVocabSpeakLanguage,
      matchVoiceLanguage: true,
    );
  } catch (e) {
    debugPrint('Memory vocab audio: $e');
  }
}

/// Công tắc «tự đọc từ vựng» — một `ValueNotifier` dùng chung cho mọi thẻ
/// trong vườn nhớ + danh sách.
///
/// Vì sao không đặt trong `MemoryController`: controller quản lý DỮ LIỆU thẻ
/// (FSRS, stage, filter) và được tạo/huỷ theo tab; công tắc này phải sống
/// xuyên tab (bấm loa ở vườn → mở danh sách vẫn còn bật) và chỉ tốn một
/// SharedPreferences read lúc khởi động.
class MemoryVocabAudio {
  MemoryVocabAudio._()
      : _readPreference = _readSavedAutoRead,
        _writePreference = _writeSavedAutoRead,
        _stopPlayback = _stopTts,
        _speakWord = speakMemoryVocab;

  @visibleForTesting
  MemoryVocabAudio.test({
    required Future<bool> Function() readPreference,
    required Future<void> Function(bool) writePreference,
    required Future<void> Function() stopPlayback,
    required Future<void> Function(String) speakWord,
  })  : _readPreference = readPreference,
        _writePreference = writePreference,
        _stopPlayback = stopPlayback,
        _speakWord = speakWord;

  static final MemoryVocabAudio instance = MemoryVocabAudio._();

  final Future<bool> Function() _readPreference;
  final Future<void> Function(bool) _writePreference;
  final Future<void> Function() _stopPlayback;
  final Future<void> Function(String) _speakWord;

  static Future<bool> _readSavedAutoRead() async =>
      (await SharedPreferences.getInstance()).getBool(kMemoryVocabAutoReadPrefKey) ?? false;

  static Future<void> _writeSavedAutoRead(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kMemoryVocabAutoReadPrefKey, value);
  }

  static Future<void> _stopTts() => TtsService().stop();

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
    try {
      await _stopPlayback();
    } catch (_) {
      // An engine that has not initialized has nothing to stop.
    }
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

  /// ADR-0069 (D2) — hành động cục bộ trên từng thẻ/dòng: luôn phát ngay từ
  /// được chạm mà KHÔNG đảo ngược trạng thái [autoRead] của cả khu vườn.
  Future<void> speakOnce(String word) async {
    final trimmed = word.trim();
    if (trimmed.isEmpty) return;
    await _stopFuture;
    await _speakWord(trimmed);
  }
}

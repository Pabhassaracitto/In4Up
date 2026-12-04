// lib/features/tts/engines/offline_tts_engine.dart

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'tts_engine.dart';

/// Offline TTS sử dụng flutter_tts (Android/iOS built-in TTS)
///
/// Luôn sẵn sàng, không cần internet
/// Chất lượng tùy thuộc device (Samsung/Xiaomi/Google thường tốt)
///
/// Tiếng Việt:
///   - Samsung: có giọng Việt khá tốt
///   - Google TTS engine trên device: khá tự nhiên
///   - Xiaomi: phụ thuộc model
class OfflineTtsEngine extends TtsEngine {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  String? _lastText;
  String _lastLanguage = 'en-US';
  double _lastSpeed = 1.0;
  double _lastPitch = 1.0;
  String? _lastVoiceId;
  String? _lastVoiceLocale;
  bool _paused = false;
  int _playGeneration = 0;

  /// Callback mốc từ thời gian thực từ OS (`FlutterTts.setProgressHandler`) để
  /// khóa pha khẩu hình Sara đúng từng từ đang đọc (Tầng B — 0 ms trôi).
  void Function(String text, int startOffset, int endOffset, String word)?
      onWordBoundary;

  @override
  String get name => 'Offline TTS';

  @override
  String get id => 'offline_tts';

  @override
  int get maxCharsPerRequest => 4000;

  @override
  List<String> get supportedLanguages => [
        'vi-VN',
        'en-US',
        'en-GB',
        'ja-JP',
        'ko-KR',
        'zh-CN',
        'fr-FR',
        'de-DE',
        'es-ES',
      ];

  Future<void> _ensureInitialized() async {
    if (_initialized) return;

    try {
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
      _tts.setProgressHandler(
        (String text, int startOffset, int endOffset, String word) {
          onWordBoundary?.call(text, startOffset, endOffset, word);
        },
      );
      _initialized = true;
    } catch (e) {
      debugPrint('OfflineTTS init error: $e');
    }
  }

  @override
  Future<bool> isAvailable() async {
    try {
      await _ensureInitialized();
      final languages = await _tts.getLanguages;
      return languages != null && (languages as List).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<TtsResult> synthesize({
    required String text,
    required String language,
    double speed = 1.0,
    double pitch = 1.0,
    String? voiceId,
  }) async {
    // Offline TTS không trả về bytes, nó phát trực tiếp
    // Ta sẽ xử lý đặc biệt trong TtsService
    return TtsResult(
      isSuccess: true,
      engineName: name,
      source: TtsAudioSource.offline,
    );
  }

  /// Giọng [voiceId] của engine hệ thống có đọc được [language] không.
  ///
  /// PSRC-230 — `FlutterTts.setVoice` áp giọng cho MỌI câu sau đó: đặt giọng
  /// Việt rồi đọc câu tiếng Anh là nghe tiếng Việt đọc tiếng Anh. Chỉ áp giọng
  /// khi mã ngôn ngữ của giọng khớp câu; không khớp ⇒ bỏ qua, để `setLanguage`
  /// tự chọn giọng mặc định đúng ngôn ngữ.
  @visibleForTesting
  static bool voiceMatchesLanguage(String? voiceId, String language) {
    final voice = (voiceId ?? '').trim().toLowerCase().replaceAll('_', '-');
    if (voice.isEmpty) return false;
    final want = language.trim().toLowerCase().replaceAll('_', '-');
    if (want.isEmpty) return true;
    final wantShort = want.split('-').first;

    // (a) Tên giọng bắt đầu bằng mã ngôn ngữ: `vi-vn-x-vif-network`,
    //     `en-us-language`, `vi`.
    if (voice == wantShort || voice.startsWith('$wantShort-')) return true;

    // (b) Mã ngôn ngữ nằm GIỮA tên (giọng của hãng: `samsung-vi-vn-...`).
    final tokens = voice.split('-');
    for (var i = 0; i < tokens.length - 1; i++) {
      if (tokens[i] != wantShort) continue;
      final region = tokens[i + 1];
      if (region.length != 2 && region.length != 3) continue;
      if (want.contains('-') && !want.endsWith(region)) continue;
      return true;
    }
    return false;
  }

  /// Phát trực tiếp (không qua bytes)
  Future<void> speakDirect({
    required String text,
    required String language,
    double speed = 1.0,
    double pitch = 1.0,
    String? voiceId,
    String? voiceLocale,
  }) async {
    _lastVoiceLocale = voiceLocale;
    _lastText = text;
    _lastLanguage = language;
    _lastSpeed = speed;
    _lastPitch = pitch;
    _lastVoiceId = voiceId;
    _paused = false;
    final generation = ++_playGeneration;
    await _ensureInitialized();
    if (generation != _playGeneration) return;

    try {
      // Set language
      final result = await _tts.setLanguage(language);
      if (result == 0) {
        // Thử format khác
        final shortLang = language.split('-').first;
        if (await _tts.setLanguage(shortLang) == 0) throw StateError('Unsupported TTS locale: $language');
      }

      // Set speed (flutter_tts: 0.0 - 1.0, default 0.5)
      final rate = (speed / 2.0).clamp(0.1, 1.0);
      await _tts.setSpeechRate(rate);

      // Set pitch
      await _tts.setPitch(pitch.clamp(0.5, 2.0));

      // Set voice nếu có — và CHỈ khi giọng đó đúng ngôn ngữ của câu
      // (PSRC-230: giọng đã áp vẫn dính sang các câu sau).
      if (voiceId != null && voiceMatchesLanguage(voiceLocale ?? voiceId, language)) {
        await _tts.setVoice({'name': voiceId, 'locale': voiceLocale ?? language});
      }

      // Stop/restart may have been requested while plugin settings were applied.
      if (generation != _playGeneration) return;
      final resultCode = await _tts.speak(text);
      if (resultCode == 0 && generation == _playGeneration && !_paused) {
        throw StateError('System TTS did not play');
      }
    } catch (e) {
      debugPrint('OfflineTTS speak error: $e');
      rethrow;
    }
  }

  /// Dừng phát và xóa câu có thể dùng để khôi phục.
  Future<void> stop() async {
    _playGeneration++;
    _paused = false;
    _lastText = null;
    await _tts.stop();
  }

  /// Tạm dừng giọng máy (I4U18-PDF-OCR-TTS-001 F3).
  ///
  /// FlutterTts không cung cấp resume native nhất quán giữa nền tảng; giữ lại
  /// câu hiện tại để có thể phát lại từ đầu khi tiếp tục nếu cần.
  Future<void> pause() async {
    if (_lastText == null) return;
    _paused = true;
    try {
      await _tts.pause();
    } catch (e) {
      debugPrint('OfflineTTS pause không hỗ trợ ($e) — dừng hẳn thay thế');
      await _tts.stop();
    }
  }

  /// FlutterTts exposes pause but no portable resume operation. Restart the
  /// interrupted sentence; the caller keeps the current PDF cue active until
  /// this future completes, so playback never skips ahead while paused.
  Future<void> restartPausedSpeech() async {
    final text = _lastText;
    if (!_paused || text == null) return;
    final language = _lastLanguage;
    final speed = _lastSpeed;
    final pitch = _lastPitch;
    final voiceId = _lastVoiceId;
    final voiceLocale = _lastVoiceLocale;
    _paused = false;
    final generation = ++_playGeneration;
    await _tts.stop();
    if (generation != _playGeneration || _lastText == null) return;
    await speakDirect(
      text: text,
      language: language,
      speed: speed,
      pitch: pitch,
      voiceId: voiceId,
      voiceLocale: voiceLocale,
    );
  }

  @override
  Future<List<TtsVoice>> getAvailableVoices(String language) async {
    await _ensureInitialized();

    try {
      final voices = await _tts.getVoices;
      if (voices == null) return [];

      final langPrefix = language.split('-').first.toLowerCase();

      return (voices as List)
          .where((v) {
            final locale = (v['locale'] as String? ?? '').toLowerCase();
            return locale.startsWith(langPrefix);
          })
          .map((v) => TtsVoice(
                id: v['name'] as String? ?? 'unknown',
                name: v['name'] as String? ?? 'Default',
                language: v['locale'] as String? ?? language,
                gender: 'unknown',
                engine: name,
                isNeural: false,
              ))
          .toList();
    } catch (e) {
      debugPrint('getAvailableVoices error: $e');
      return [];
    }
  }

  void dispose() {
    _tts.stop();
  }
}

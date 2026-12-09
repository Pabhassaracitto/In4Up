// lib/features/mascot/mascot_voice_wiring.dart
//
// MASCOT-005 — Tầng nối IO cho vòng hội thoại âm thanh của Sara (PLAN-053
// §8, ADR-0041 D5): STT (`SttServiceFacade`) → não (`MascotController.send`)
// → TTS (`TtsService`) + duck/restore `PlayerProvider`.
//
// Loop thuần (`mascot_voice_loop.dart`) không import facades — file này là
// tầng app duy nhất đụng engine thật. Timer im lặng (2,2 s) + trần lượt
// (25 s) nằm ở đây, không nằm trong loop ⇒ test thuần không phụ thuộc Timer.
//
// Kiến trúc đối chiếu Cabin (`stts_cabin_service.dart`): một phiên mic một
// lúc — nếu flow khác đang nghe (`isLiveListening`) thì mascot KHÔNG cướp
// mic, trả `false` ⇒ pha unavailable với lý do rõ ràng.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in4up_stt/models/stt_result.dart';
import 'package:in4up_stt/stt_service_facade.dart';

import '../../providers/player_provider.dart';
import '../../core/language/app_ui_translations.dart';
import '../../core/language/speech_brand_lexicon.dart';
import '../tts/tts_service.dart';
import 'mascot_controller.dart';
import 'mascot_voice_loop.dart';

class MascotVoiceWiring {
  MascotVoiceWiring({
    required MascotController controller,
    required PlayerProvider player,
    this.language = 'vi-VN',
    this.silenceThreshold = const Duration(milliseconds: 2200),
    this.maxTurnDuration = const Duration(seconds: 25),
  }) {
    loop = MascotVoiceLoop(seams: MascotVoiceSeams(
      startListening: _startListening,
      stopListening: _stopListening,
      generateReply: _generateReply,
      speak: _speak,
      stopSpeaking: _stopSpeaking,
      // Huỷ lượt đang thinking (AI suy nghĩ lâu — người dùng bấm mic để
      // hỏi lại): facade epoch guard dừng stream an toàn.
      cancelGenerate: () async => _controller.stop(),
    ));
    _controller = controller;
    _player = player;
  }

  late final MascotVoiceLoop loop;

  /// Não Sara phiên này (expose để sheet attach/detach loop vào controller).
  MascotController get controller => _controller;

  final String language;
  final Duration silenceThreshold;
  final Duration maxTurnDuration;

  late final MascotController _controller;
  late final PlayerProvider _player;

  final SttServiceFacade _stt = SttServiceFacade();
  final TtsService _tts = TtsService();

  StreamSubscription<SttResult>? _sttSubscription;
  Timer? _silenceTimer;
  Timer? _maxTurnTimer;
  bool _duckedByVoice = false;
  int _speakGen = 0;

  // ── Seam: mở mic hội thoại liên tục ──
  Future<bool> _startListening() async {
    try {
      if (!await _stt.checkLiveMicPermission()) {
        return false;
      }
      // Một phiên mic một lúc: loop CHỈ gọi seam này khi mic của mình đã
      // dừng (finalize/stop luôn stopListening trước) — `isLiveListening`
      // còn true ở đây nghĩa là flow khác (Listen tab, QuickCapture…) đang
      // giữ mic ⇒ KHÔNG cướp.
      if (_stt.isLiveListening) {
        return false;
      }
      // Mẫu proven Cabin `_tryStartSystemEngine`: bắt đầu hỏng ⇒ stop sạch
      // rồi thử lại ĐÚNG MỘT lần (engine đôi khi bận dở từ lần đóng trước).
      var started = false;
      try {
        started = await _stt.startConversation(language: language);
      } catch (e) {
        debugPrint('🎙️ MASCOT-005: startConversation lỗi $e');
      }
      if (!started) {
        try {
          await _stt.stopListening();
        } catch (_) {}
        try {
          started = await _stt.startConversation(language: language);
        } catch (e) {
          debugPrint('🎙️ MASCOT-005: retry startConversation lỗi $e');
        }
      }
      if (!started) return false;
      await _sttSubscription?.cancel();
      _sttSubscription = _stt.liveResultStream.listen(
        (result) {
          // ADR-0100 D2: ASR đôi khi nghe `In4Up` thành `IN4UV` / `in 4 u`.
          final text = SpeechBrandLexicon.normalizeRecognizedBrand(
            result.fullText.trim(),
          );
          if (text.isEmpty) return;
          loop.onPartial(text);
          _scheduleTurnTimers();
        },
        onError: (Object e) {
          debugPrint('🎙️ MASCOT-005: STT stream error $e');
          // Stream lỗi giữa chừng — chốt những gì đã nghe được (nếu có).
          unawaited(loop.finalizeTurn());
        },
      );
      return true;
    } catch (e) {
      debugPrint('🎙️ MASCOT-005: startListening lỗi $e');
      return false;
    }
  }

  // ── Seam: đóng mic + huỷ stream ──
  Future<void> _stopListening() async {
    _cancelTurnTimers();
    await _sttSubscription?.cancel();
    _sttSubscription = null;
    try {
      await _stt.stopListening();
    } catch (e) {
      debugPrint('🎙️ MASCOT-005: stopListening lỗi $e');
    }
  }

  // ── Seam: gửi vào não Sara, trả lời nói để phát ──
  Future<String?> _generateReply(String userText) async {
    await _controller.send(SpeechBrandLexicon.normalizeRecognizedBrand(userText));
    // MASCOT-008: lượt FAQ offline — đọc đáp án từ index nội bộ (send đã
    // reset per-turn nên không stale).
    final help = _controller.lastHelpAnswer;
    if (help != null) {
      return help.answer.trim();
    }
    // Only a fixed, localized scope message may be voiced after an explicit
    // voice request. Never speak raw source data or parse it as an action.
    final dharma = _controller.dharmaReceipt;
    if (dharma != null) {
      return AppUITranslations.translate(dharma.messageSource, language);
    }
    final feedback = _controller.actionFeedbackSource;
    if (feedback != null) return AppUITranslations.translate(feedback, language);
    final say = _controller.lastParsedReply?.say.trim() ?? '';
    return say.isEmpty ? null : say;
  }

  // ── Seam: TTS + duck/restore playback học tập ──
  Future<void> _speak(String replyText) async {
    // ADR-0100 D5: `TtsService.speak()` trả về khi AudioPlayer MỚI BẮT ĐẦU phát.
    // Phải chờ `awaitLineFinished()` (hoặc `_stopSpeaking` cắt sớm) mới unduck,
    // và chỉ thế hệ nói mới nhất được trả nhạc nền (tránh lượt cũ bật nhạc đè
    // lên lượt mới). Nếu lượt trước đã duck thì chuyển quyền restore cho lượt này.
    final gen = ++_speakGen;
    final shouldRestore = _duckedByVoice || _player.isPlaying;
    if (_player.isPlaying) {
      await _player.pause(); // duck — không giọng đè lên bài học
    }
    _duckedByVoice = shouldRestore;
    try {
      await _tts.speak(replyText, language: language);
      await _tts.awaitLineFinished();
    } finally {
      if (gen == _speakGen) {
        await _restoreDuckedPlayback();
      }
    }
  }

  Future<void> _restoreDuckedPlayback() async {
    if (!_duckedByVoice) return;
    _duckedByVoice = false;
    try {
      await _player.play(); // restore — kể cả khi bị nói đè
    } catch (e) {
      debugPrint('🎙️ MASCOT-005: restore playback lỗi $e');
    }
  }

  // ── Seam: nói đè — dừng TTS ngay (epoch guard) ──
  Future<void> _stopSpeaking() async {
    ++_speakGen;
    await _tts.stop();
    await _restoreDuckedPlayback();
  }

  void _scheduleTurnTimers() {
    _cancelTurnTimers();
    _silenceTimer = Timer(silenceThreshold, () {
      unawaited(loop.finalizeTurn());
    });
    _maxTurnTimer = Timer(maxTurnDuration, () {
      unawaited(loop.finalizeTurn());
    });
  }

  void _cancelTurnTimers() {
    _silenceTimer?.cancel();
    _silenceTimer = null;
    _maxTurnTimer?.cancel();
    _maxTurnTimer = null;
  }

  /// Dọn sạch khi đóng sheet: dừng phiên + huỷ timers/stream, gỡ khỏi
  /// controller.
  Future<void> dispose() async {
    _cancelTurnTimers();
    await _sttSubscription?.cancel();
    _sttSubscription = null;
    if (loop.isSessionActive) {
      await loop.stopSession();
    }
    loop.dispose();
    _controller.detachVoiceLoop();
    ++_speakGen;
    await _restoreDuckedPlayback();
  }
}

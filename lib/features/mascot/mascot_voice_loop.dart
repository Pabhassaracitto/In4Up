// lib/features/mascot/mascot_voice_loop.dart
//
// MASCOT-005 — Máy trạng thái hội thoại âm thanh của Sara (PLAN-053 §8,
// ADR-0041 D5). THUẦN (chỉ foundation) — mọi IO đi qua [MascotVoiceSeams]:
// STT/TTS/Player được nối ở `mascot_voice_wiring.dart` (tầng app), test được
// bằng seam giả trong CI (sandbox không có Flutter SDK/đildevice).
//
// Máy trạng thái:
//   idle → (startSession) → listening → (finalizeTurn: ngừng nói ~2 s) →
//   thinking → speaking → (phát xong) → listening … (vòng hội thoại)
//   speaking → (interrupt = chạm mic NÓI ĐÈ) → stop TTS bằng epoch → listening
//   bất kỳ → (stopSession) → idle
//
// Chính sách âm thanh (PLAN-053 §8): không tự TTS khi audio học đang phát —
// seam `speak` ở tầng wiring duck (pause) trước, restore (play) sau, kể cả
// khi bị nói đè. Loop không biết Player — chỉ gọi seam.

import 'package:flutter/foundation.dart';

/// Pha của vòng hội thoại.
enum MascotVoicePhase {
  /// Chưa mở phiên (hoặc đã đóng).
  idle,

  /// Mic đang nghe — transcript live cập nhật theo [MascotVoiceLoop.onPartial].
  listening,

  /// Đã chốt lượt, đang chờ AI trả lời (facade chat).
  thinking,

  /// Đang phát TTS — chạm mic = nói đè (barge-in).
  speaking,

  /// Không mở được mic (quyền/bận bởi flow khác) — đọc [lastError].
  unavailable,
}

/// Các đường IO tầng app nối vào loop — toàn bộ await được, không ném ra
/// ngoài (loop tự bắt).
class MascotVoiceSeams {
  /// Mở mic hội thoại liên tục (dictation). `false` = thất bại (quyền/bận).
  final Future<bool> Function() startListening;

  /// Đóng mic + huỷ stream kết quả.
  final Future<void> Function() stopListening;

  /// Gửi câu hỏi người dùng vào não Sara, trả LỜI NÓI để phát (bỏ phần
  /// action). `null`/rỗng = không có lời để nói (vd chỉ mở chức năng).
  final Future<String?> Function(String userText) generateReply;

  /// Phát câu trả lời bằng TTS — future hoàn tất KHI PHÁT XONG (hoặc bị
  /// `stopSpeaking` dừng sớm). Tầng wiring tự duck/restore playback.
  final Future<void> Function(String replyText) speak;

  /// Nói đè: dừng TTS ngay (epoch guard) — `speak` đang chờ sẽ hoàn tất sớm.
  final Future<void> Function() stopSpeaking;

  /// (Tuỳ chọn) Huỷ lượt AI đang suy nghĩ — wiring nối vào
  /// `MascotController.stop()` (facade epoch guard). Null = seam cũ không
  /// hỗ trợ huỷ (test/lượt không cần).
  final Future<void> Function()? cancelGenerate;

  const MascotVoiceSeams({
    required this.startListening,
    required this.stopListening,
    required this.generateReply,
    required this.speak,
    required this.stopSpeaking,
    this.cancelGenerate,
  });
}

class MascotVoiceLoop extends ChangeNotifier {
  MascotVoiceLoop({required MascotVoiceSeams seams}) : _seams = seams;

  final MascotVoiceSeams _seams;

  MascotVoicePhase _phase = MascotVoicePhase.idle;
  MascotVoicePhase get phase => _phase;

  String _liveTranscript = '';
  String get liveTranscript => _liveTranscript;

  String? _lastError;
  String? get lastError => _lastError;

  bool _sessionActive = false;
  bool get isSessionActive => _sessionActive;

  /// Dãy số lượt — chống finalize/stop xen giữa (bấm Dừng trong lúc đang
  /// chờ AI ⇒ kết quả đến muộn phải bị bỏ).
  int _turnSeq = 0;

  /// Transcript đang nghe có đủ điều kiện chốt lượt không.
  bool get canFinalize =>
      _phase == MascotVoicePhase.listening &&
      _liveTranscript.trim().isNotEmpty;

  /// Mở phiên hội thoại. `true` = đang nghe; `false` = mic không mở được.
  Future<bool> startSession() async {
    if (_sessionActive && _phase != MascotVoicePhase.unavailable) {
      return true;
    }
    _lastError = null;
    var ok = false;
    try {
      ok = await _seams.startListening();
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      _phase = MascotVoicePhase.unavailable;
      _lastError = 'mic-unavailable';
      _sessionActive = false;
      notifyListeners();
      return false;
    }
    _sessionActive = true;
    _liveTranscript = '';
    _phase = MascotVoicePhase.listening;
    notifyListeners();
    return true;
  }

  /// Đóng phiên từ MỌI pha (dừng mic + TTS, không restore — wiring tự lo
  /// playback khi speak hoàn tất).
  Future<void> stopSession() async {
    _sessionActive = false;
    _turnSeq++; // kết quả đến muộn của lượt đang bay phải bị bỏ
    if (_phase == MascotVoicePhase.speaking) {
      try {
        await _seams.stopSpeaking();
      } catch (_) {}
    }
    try {
      await _seams.stopListening();
    } catch (_) {}
    _liveTranscript = '';
    _phase = MascotVoicePhase.idle;
    notifyListeners();
  }

  /// Transcript live từ STT — chỉ nhận khi đang listening.
  void onPartial(String text) {
    if (_phase != MascotVoicePhase.listening) return;
    final t = text.trim();
    if (t == _liveTranscript) return;
    _liveTranscript = t;
    notifyListeners();
  }

  /// Chốt lượt: thinking → (AI trả lời) → speaking → phát xong → listening.
  /// Không có lời để nói (chỉ mở chức năng) → về listening luôn, không TTS.
  Future<void> finalizeTurn() async {
    if (!canFinalize) return;
    final userText = _liveTranscript.trim();
    final seq = ++_turnSeq;
    _phase = MascotVoicePhase.thinking;
    _liveTranscript = '';
    notifyListeners();

    try {
      await _seams.stopListening();
    } catch (_) {}
    if (seq != _turnSeq || !_sessionActive) return;

    String? reply;
    try {
      reply = await _seams.generateReply(userText);
    } catch (_) {
      reply = null;
    }
    if (seq != _turnSeq || !_sessionActive) return;

    final say = (reply ?? '').trim();
    if (say.isEmpty) {
      // Chỉ mở chức năng / không có lời nói — tiếp tục nghe, không TTS.
      await _restartListening(seq);
      return;
    }

    _phase = MascotVoicePhase.speaking;
    notifyListeners();
    try {
      await _seams.speak(say);
    } catch (_) {}
    if (seq != _turnSeq || !_sessionActive) return;

    // Phát xong (hoặc bị nói đè) → nghe tiếp vòng sau.
    await _restartListening(seq);
  }

  /// HUỶ LỢT đang thinking (AI suy nghĩ lâu — người dùng muốn hỏi lại):
  /// dừng facade qua seam `cancelGenerate` + mở lại mic NGAY; kết quả đến
  /// muộn của lượt cũ bị `_turnSeq` chặn (không TTS, không đổi pha).
  Future<void> cancelTurn() async {
    if (_phase != MascotVoicePhase.thinking) return;
    _turnSeq++;
    final cancel = _seams.cancelGenerate;
    if (cancel != null) {
      try {
        await cancel();
      } catch (_) {}
    }
    var ok = false;
    try {
      ok = await _seams.startListening();
    } catch (_) {
      ok = false;
    }
    if (ok) {
      _phase = MascotVoicePhase.listening;
      _liveTranscript = '';
    } else {
      _phase = MascotVoicePhase.unavailable;
      _lastError = 'mic-unavailable';
      _sessionActive = false;
    }
    notifyListeners();
  }

  /// NÓI ĐÈ khi đang speaking: dừng TTS bằng epoch + mở lại mic NGAY (không
  /// đợi future `speak` cũ hoàn tất — tăng `_turnSeq` để continuation cũ của
  /// finalizeTurn bị bỏ khi future đó hoàn tất muộn).
  Future<void> interrupt() async {
    if (_phase != MascotVoicePhase.speaking) return;
    _turnSeq++;
    try {
      await _seams.stopSpeaking();
    } catch (_) {}
    var ok = false;
    try {
      ok = await _seams.startListening();
    } catch (_) {
      ok = false;
    }
    if (ok) {
      _phase = MascotVoicePhase.listening;
      _liveTranscript = '';
    } else {
      _phase = MascotVoicePhase.unavailable;
      _lastError = 'mic-unavailable';
      _sessionActive = false;
    }
    notifyListeners();
  }

  Future<void> _restartListening(int seq) async {
    if (seq != _turnSeq || !_sessionActive) return;
    var ok = false;
    try {
      ok = await _seams.startListening();
    } catch (_) {
      ok = false;
    }
    if (seq != _turnSeq || !_sessionActive) return;
    if (ok) {
      _phase = MascotVoicePhase.listening;
      _liveTranscript = '';
    } else {
      _phase = MascotVoicePhase.unavailable;
      _lastError = 'mic-unavailable';
      _sessionActive = false;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _sessionActive = false;
    super.dispose();
  }
}

// test/mascot/mascot_voice_loop_test.dart
//
// MASCOT-005 — test máy trạng thái thuần MascotVoiceLoop với seams giả.
// Không đụng STT/TTS thật: mọi seam là closure ghi nhận lời gọi. Độ phủ:
// mở phiên, partial, finalize (có/không lời/null reply), barge-in, stale
// async (_turnSeq), unavailable, stopSession từ mọi pha, ≥5 lượt liên tiếp.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/mascot_voice_loop.dart';

/// Seam giả: [MascotVoiceSeams] khai báo function-typed FINAL FIELDS nên
/// `implements` đòi hỏi GETTER (không phải method) — mỗi getter trả tear-off
/// của phương thức thật bên dưới, ghi nhận lời gọi vào [calls].
class _FakeSeams implements MascotVoiceSeams {
  final List<String> calls = <String>[];

  bool startListeningResult = true;
  Completer<String?>? replyGate;
  Completer<void>? speakGate;
  String? replyText = 'Sara trả lời giả.';

  /// MASCOT-005 nâng cấp: seam huỷ lượt thinking (đếm lời gọi).
  int cancelGenerateCalls = 0;

  @override
  Future<bool> Function() get startListening => _startListening;

  @override
  Future<void> Function() get stopListening => _stopListening;

  @override
  Future<String?> Function(String) get generateReply => _generateReply;

  @override
  Future<void> Function(String) get speak => _speak;

  @override
  Future<void> Function() get stopSpeaking => _stopSpeaking;

  @override
  Future<void> Function()? get cancelGenerate => _cancelGenerate;

  Future<void> _cancelGenerate() async {
    calls.add('cancelGenerate');
    cancelGenerateCalls++;
  }

  Future<bool> _startListening() async {
    calls.add('startListening');
    return startListeningResult;
  }

  Future<void> _stopListening() async {
    calls.add('stopListening');
  }

  Future<String?> _generateReply(String userText) async {
    calls.add('generateReply:$userText');
    if (replyGate != null) {
      return replyGate!.future;
    }
    return replyText;
  }

  Future<void> _speak(String replyText) async {
    calls.add('speak:$replyText');
    if (speakGate != null) {
      await speakGate!.future;
    }
  }

  Future<void> _stopSpeaking() async {
    calls.add('stopSpeaking');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MASCOT-005 MascotVoiceLoop', () {
    test('startSession → listening; đón partial khi đang nghe', () async {
      final seams = _FakeSeams();
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);

      await loop.startSession();
      expect(loop.phase, MascotVoicePhase.listening);
      expect(loop.isSessionActive, isTrue);
      expect(loop.liveTranscript, isEmpty);
      expect(seams.calls, ['startListening']);

      loop.onPartial('Xin chào Sara');
      expect(loop.liveTranscript, 'Xin chào Sara');
      expect(loop.phase, MascotVoicePhase.listening);

      loop.onPartial('Xin chào Sara, cho mình hỏi');
      expect(loop.liveTranscript, 'Xin chào Sara, cho mình hỏi');
    });

    test('partial khi KHÔNG nghe → bị bỏ qua (guard)', () async {
      final seams = _FakeSeams();
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);

      loop.onPartial('lạc trôi');
      expect(loop.liveTranscript, isEmpty);
      expect(loop.phase, MascotVoicePhase.idle);
      expect(seams.calls, isEmpty);
    });

    test('finalizeTurn → speaking khi có lời; xong quay lại listening',
        () async {
      final seams = _FakeSeams();
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);
      await loop.startSession();
      loop.onPartial('Giải thích kỹ thuật Pomodoro');

      final turn = loop.finalizeTurn();
      expect(loop.phase, MascotVoicePhase.thinking);
      await turn;
      expect(loop.phase, MascotVoicePhase.listening);
      expect(loop.liveTranscript, isEmpty);
      expect(
        seams.calls,
        [
          'startListening',
          'stopListening',
          'generateReply:Giải thích kỹ thuật Pomodoro',
          'speak:Sara trả lời giả.',
          'startListening', // _restartListening — mở lại mic cho lượt sau
        ],
      );
    });

    test('finalizeTurn khi không có gì nghe được → không làm gì, không TTS',
        () async {
      final seams = _FakeSeams();
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);
      await loop.startSession();

      await loop.finalizeTurn();
      expect(loop.phase, MascotVoicePhase.listening);
      expect(seams.calls, [
        'startListening',
      ], reason: 'canFinalize sai (transcript rỗng) — không chốt lượt');
    });

    test('canFinalize = đang nghe + transcript khác rỗng', () async {
      final seams = _FakeSeams();
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);
      expect(loop.canFinalize, isFalse, reason: 'chưa mở phiên');
      await loop.startSession();
      expect(loop.canFinalize, isFalse, reason: 'transcript rỗng');
      loop.onPartial('bắt đầu');
      expect(loop.canFinalize, isTrue);
      final turn = loop.finalizeTurn();
      expect(loop.canFinalize, isFalse, reason: 'đang thinking');
      await turn;
    });

    test('finalizeTurn ngoài listening → không làm gì', () async {
      final seams = _FakeSeams();
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);
      await loop.finalizeTurn();
      expect(loop.phase, MascotVoicePhase.idle);
      expect(seams.calls, isEmpty);
    });

    test('barge-in khi speaking → dừng TTS + back to listening', () async {
      final seams = _FakeSeams();
      final speakGate = Completer<void>();
      seams.speakGate = speakGate;
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);
      await loop.startSession();
      loop.onPartial('Câu hỏi bị nói đè');
      final turn = loop.finalizeTurn();
      expect(loop.phase, MascotVoicePhase.thinking);
      // Drain microtask: stopListening + generateReply (không gate) hoàn tất
      // trong microtask ⇒ loop vào speaking chờ gate TTS.
      await pumpEventQueue();
      expect(loop.phase, MascotVoicePhase.speaking);

      await loop.interrupt();
      expect(loop.phase, MascotVoicePhase.listening,
          reason: 'barge-in dừng TTS và mở lại mic ngay');
      expect(loop.lastError, isNull);

      // Chốt lượt cũ sau khi bị ngắt: seam speak được await an toàn, không
      // crash, không đổi pha phiên mới.
      speakGate.complete();
      await turn;
      expect(loop.phase, MascotVoicePhase.listening);
      expect(
        seams.calls,
        [
          'startListening',
          'stopListening',
          'generateReply:Câu hỏi bị nói đè',
          'speak:Sara trả lời giả.',
          'stopSpeaking',
          'startListening',
        ],
      );
    });

    test('barge-in khi KHÔNG speaking → no-op (guard)', () async {
      final seams = _FakeSeams();
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);
      await loop.startSession();
      await loop.interrupt();
      expect(loop.phase, MascotVoicePhase.listening);
      expect(seams.calls, ['startListening'],
          reason: 'không dừng TTS/mở lại mic khi không hề đang nói');
    });

    test('cancelTurn khi thinking → huỷ AI + mở lại mic, stale bị bỏ',
        () async {
      final seams = _FakeSeams();
      final gate = Completer<String?>();
      seams.replyGate = gate;
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);
      await loop.startSession();
      loop.onPartial('câu hỏi bị treo lâu');
      final turn = loop.finalizeTurn();
      expect(loop.phase, MascotVoicePhase.thinking);

      await loop.cancelTurn();
      expect(loop.phase, MascotVoicePhase.listening,
          reason: 'huỷ lượt xong mở lại mic NGAY để hỏi lại');
      expect(seams.cancelGenerateCalls, 1);
      expect(loop.liveTranscript, isEmpty);

      // Lượt cũ hoàn tất muộn (facade trả phần streaming dở) → bị _turnSeq
      // chặn: không TTS, không đổi pha.
      gate.complete('Trả lời của lượt bị huỷ');
      await turn;
      expect(loop.phase, MascotVoicePhase.listening);
      expect(seams.calls.any((c) => c.startsWith('speak:')), isFalse,
          reason: 'lượt đã bị huỷ không được phát TTS');

      // Lượt mới chạy bình thường sau khi huỷ.
      loop.onPartial('câu mới');
      await loop.finalizeTurn();
      expect(loop.phase, MascotVoicePhase.listening);
      expect(seams.calls.any((c) => c.startsWith('speak:')), isTrue);
    });

    test('cancelTurn ngoài thinking → no-op (guard)', () async {
      final seams = _FakeSeams();
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);
      await loop.cancelTurn(); // idle
      expect(loop.phase, MascotVoicePhase.idle);
      expect(seams.calls, isEmpty);
      await loop.startSession();
      await loop.cancelTurn(); // listening
      expect(loop.phase, MascotVoicePhase.listening);
      expect(seams.cancelGenerateCalls, 0);
      expect(seams.calls, ['startListening'],
          reason: 'listening không phải thinking — không đụng mic/AI');
    });

    test('reply trả về null → không TTS, mở lại mic', () async {
      final seams = _FakeSeams()..replyText = null;
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);
      await loop.startSession();
      loop.onPartial('ừ ừ');
      await loop.finalizeTurn();
      expect(loop.phase, MascotVoicePhase.listening);
      expect(seams.calls.any((c) => c.startsWith('speak:')), isFalse,
          reason: 'không có lời nói để phát — không gọi TTS');
    });

    test('kết quả lượt cũ tới muộn → bị bỏ (_turnSeq chống stale)', () async {
      final seams = _FakeSeams();
      final gate = Completer<String?>();
      seams.replyGate = gate;
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);
      await loop.startSession();
      loop.onPartial('lượt chậm');
      final staleTurn = loop.finalizeTurn();
      expect(loop.phase, MascotVoicePhase.thinking);

      await loop.stopSession();
      expect(loop.phase, MascotVoicePhase.idle);

      gate.complete('Trả lời đến quá muộn');
      await staleTurn;
      expect(loop.phase, MascotVoicePhase.idle,
          reason: 'phiên đã đóng — kết quả stale không đổi pha');
      expect(seams.calls.any((c) => c.startsWith('speak:')), isFalse,
          reason: 'không TTS khi phiên đã đóng');
    });

    test('startListening thất bại → unavailable với lý do', () async {
      final seams = _FakeSeams()..startListeningResult = false;
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);
      await loop.startSession();
      expect(loop.phase, MascotVoicePhase.unavailable);
      expect(loop.lastError, isNotNull);
      expect(loop.isSessionActive, isFalse);
    });

    test('nối nhiều lượt liên tiếp không treo (≥5 lượt)', () async {
      final seams = _FakeSeams();
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);
      await loop.startSession();
      for (var i = 1; i <= 5; i++) {
        loop.onPartial('Câu hỏi thứ $i');
        await loop.finalizeTurn();
        expect(loop.phase, MascotVoicePhase.listening, reason: 'lượt $i');
      }
      expect(seams.calls.where((c) => c.startsWith('speak:')).length, 5);
      expect(
          seams.calls.where((c) => c.startsWith('generateReply:')).length, 5);
    });

    test('stopSession từ mọi pha không văng exception', () async {
      final seams = _FakeSeams()..startListeningResult = false;
      final loop = MascotVoiceLoop(seams: seams);
      addTearDown(loop.dispose);
      await loop.stopSession(); // idle
      await loop.startSession(); // unavailable
      await loop.stopSession();
      expect(loop.phase, MascotVoicePhase.idle);
    });
  });
}

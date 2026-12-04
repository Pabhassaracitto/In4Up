// test/tts/vieneu_speed_stats_test.dart
//
// PSRC-VIENEU-SPEED — bộ đo tốc độ VieNeu (RTF) và bộ đọc header WAV.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tts/vieneu_render/vieneu_render_timeline.dart';
import 'package:in4up/features/tts/vieneu_speed_stats.dart';

Uint8List _wav({required int sampleRate, required int ms, int channels = 1}) {
  final data = silenceBytes(ms: ms, sampleRate: sampleRate, channels: channels);
  return Uint8List.fromList([
    ...buildWavHeader(sampleRate: sampleRate, channels: channels, dataBytes: data),
    ...Uint8List(data),
  ]);
}

void main() {
  group('wavDurationMs / parseWavPcm', () {
    test('WAV 48 kHz mono 1,5 s ⇒ 1500 ms', () {
      expect(wavDurationMs(_wav(sampleRate: 48000, ms: 1500)), 1500);
    });

    test('WAV 24 kHz stereo 2 s ⇒ 2000 ms', () {
      expect(wavDurationMs(_wav(sampleRate: 24000, ms: 2000, channels: 2)), 2000);
    });

    test('bỏ qua chunk LIST chen giữa fmt và data', () {
      final base = _wav(sampleRate: 16000, ms: 1000);
      // Chèn chunk "LIST" 5 byte (số lẻ ⇒ có 1 byte đệm) trước "data".
      final list = <int>[
        ...'LIST'.codeUnits, 5, 0, 0, 0, 1, 2, 3, 4, 5, 0, // + byte đệm
      ];
      final patched = Uint8List.fromList([
        ...base.sublist(0, 36),
        ...list,
        ...base.sublist(36),
      ]);
      final info = parseWavPcm(patched);
      expect(info, isNotNull);
      expect(info!.sampleRate, 16000);
      expect(info.dataOffset, 36 + list.length + 8);
      expect(wavDurationMs(patched), 1000);
    });

    test('không phải WAV / quá ngắn ⇒ 0', () {
      expect(wavDurationMs(Uint8List(10)), 0);
      expect(wavDurationMs(Uint8List.fromList(List.filled(64, 65))), 0);
    });

    test('data size 0 (encoder streaming) ⇒ lấy tới hết file', () {
      final wav = _wav(sampleRate: 8000, ms: 500);
      ByteData.sublistView(wav).setUint32(40, 0, Endian.little);
      expect(wavDurationMs(wav), 500);
    });
  });

  group('VieneuSpeedStats', () {
    test('chưa có số đo ⇒ unknown, không ước lượng', () {
      final stats = VieneuSpeedStats();
      expect(stats.rtf, isNull);
      expect(stats.verdict, VieneuSpeedVerdict.unknown);
      expect(stats.estimateSynthesis(500), isNull);
    });

    test('RTF gộp có trọng số theo thời lượng + phân loại', () {
      final stats = VieneuSpeedStats()
        ..record(chars: 100, synthMs: 2000, audioMs: 4000) // 0,5
        ..record(chars: 100, synthMs: 2000, audioMs: 4000); // 0,5
      expect(stats.rtf, closeTo(0.5, 1e-9));
      expect(stats.verdict, VieneuSpeedVerdict.realtime);

      stats.record(chars: 100, synthMs: 8000, audioMs: 4000); // 2,0
      // (2000+2000+8000)/(4000*3) = 1,0
      expect(stats.rtf, closeTo(1.0, 1e-9));
      expect(stats.verdict, VieneuSpeedVerdict.borderline);

      stats.record(chars: 100, synthMs: 12000, audioMs: 4000);
      expect(stats.verdict, VieneuSpeedVerdict.slow);
    });

    test('đoạn < 1 s âm thanh không làm lệch kết luận', () {
      final stats = VieneuSpeedStats()
        ..record(chars: 4, synthMs: 3000, audioMs: 400);
      expect(stats.samples, hasLength(1));
      expect(stats.rtf, isNull);
      expect(stats.verdict, VieneuSpeedVerdict.unknown);
    });

    test('âm thanh rỗng bị bỏ qua; giữ tối đa maxSamples lần gần nhất', () {
      final stats = VieneuSpeedStats(maxSamples: 3);
      stats.record(chars: 10, synthMs: 100, audioMs: 0);
      expect(stats.samples, isEmpty);
      for (var i = 1; i <= 5; i++) {
        stats.record(chars: i, synthMs: 1000 * i, audioMs: 2000);
      }
      expect(stats.samples.map((s) => s.chars), [3, 4, 5]);
    });

    test('ước lượng thời gian tạo = ký tự × ms-âm-thanh/ký tự × RTF', () {
      final stats = VieneuSpeedStats()
        ..record(chars: 100, synthMs: 6000, audioMs: 5000); // 50 ms/ký tự, RTF 1,2
      expect(stats.estimateSynthesis(1000), const Duration(milliseconds: 60000));
    });

    test('báo cho listener khi có số đo mới / reset', () {
      final stats = VieneuSpeedStats();
      var calls = 0;
      stats.addListener(() => calls++);
      stats.record(chars: 10, synthMs: 500, audioMs: 1500);
      stats.reset();
      stats.reset(); // đã rỗng ⇒ không báo nữa
      expect(calls, 2);
    });
  });
}

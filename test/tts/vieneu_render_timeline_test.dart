// test/tts/vieneu_render_timeline_test.dart
//
// PSRC-VIENEU-RENDER · ADR-0083 — phần thuần của "Tạo bản đọc": mốc thời
// gian câu, phụ đề SRT/LRC, header WAV, khoá job, tên file.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tts/vieneu_render/vieneu_render_timeline.dart';
import 'package:in4up/features/tts/vieneu_speed_stats.dart';
import 'package:in4up/screens/listen_mode/services/unified_audio_import_service.dart';

void main() {
  group('buildRenderCues', () {
    test('câu i bắt đầu sau câu i-1 + khoảng lặng', () {
      final cues = buildRenderCues(
        ['Xin chào.', '  Hôm nay\ntrời đẹp. ', 'Tạm biệt.'],
        [1000, 2500, 800],
        gapMs: 300,
      );
      expect(cues, const [
        RenderCue(startMs: 0, endMs: 1000, text: 'Xin chào.'),
        RenderCue(startMs: 1300, endMs: 3800, text: 'Hôm nay trời đẹp.'),
        RenderCue(startMs: 4100, endMs: 4900, text: 'Tạm biệt.'),
      ]);
    });

    test('đoạn rỗng vẫn chiếm thời gian nhưng không sinh cue', () {
      final cues = buildRenderCues(['A', '   ', 'B'], [100, 200, 100], gapMs: 0);
      expect(cues.map((c) => c.text), ['A', 'B']);
      expect(cues.last.startMs, 300);
    });

    test('lệch độ dài ⇒ ArgumentError', () {
      expect(() => buildRenderCues(['A'], [1, 2]), throwsArgumentError);
    });
  });

  group('phụ đề', () {
    test('timestamp SRT / LRC', () {
      expect(formatSrtTimestamp(0), '00:00:00,000');
      expect(formatSrtTimestamp(3723456), '01:02:03,456');
      expect(formatLrcTimestamp(61234), '[01:01.23]');
      // > 1 giờ: phút LRC vượt 59 (đúng chuẩn LRC mở rộng).
      expect(formatLrcTimestamp(3723456), '[62:03.45]');
    });

    test('SRT đánh số từ 1 và đọc lại được bằng bộ chuyển của tab Nghe', () {
      const cues = [
        RenderCue(startMs: 0, endMs: 1000, text: 'Câu một.'),
        RenderCue(startMs: 1300, endMs: 2500, text: 'Câu hai.'),
      ];
      final srt = buildSrt(cues);
      expect(srt, startsWith('1\n00:00:00,000 --> 00:00:01,000\nCâu một.\n\n2\n'));
      final lrc = UnifiedAudioImportService.convertSrtToLrc(srt);
      expect(lrc, '[00:00.00]Câu một.\n[00:01.30]Câu hai.\n');
    });

    test('LRC có thẻ tiêu đề (đã làm sạch) và một dòng mỗi câu', () {
      const cues = [RenderCue(startMs: 1500, endMs: 2000, text: 'Một.')];
      expect(buildLrc(cues, title: 'Bài [1]\nmới'), '[ti:Bài  1  mới]\n[00:01.50]Một.\n');
      expect(buildLrc(cues), '[00:01.50]Một.\n');
    });
  });

  group('WAV', () {
    test('header tự dựng đọc lại đúng', () {
      final header = buildWavHeader(sampleRate: 48000, channels: 1, dataBytes: 96000);
      final bytes = Uint8List.fromList([...header, ...List.filled(96000, 0)]);
      final info = parseWavPcm(bytes);
      expect(info, isNotNull);
      expect(info!.sampleRate, 48000);
      expect(info.channels, 1);
      expect(info.bitsPerSample, 16);
      expect(info.dataOffset, 44);
      expect(info.dataLength, 96000);
      expect(wavDurationMs(bytes), 1000);
    });

    test('khoảng lặng căn theo khung', () {
      expect(silenceBytes(ms: 300, sampleRate: 48000, channels: 1), 28800);
      expect(silenceBytes(ms: 300, sampleRate: 44100, channels: 2), 13230 * 4);
    });
  });

  group('khoá job & tên file', () {
    test('cùng đầu vào ⇒ cùng khoá; đổi giọng/tốc độ/văn bản ⇒ khác khoá', () {
      String key({String text = 'abc', String voice = 'v', double speed = 1.0}) =>
          renderJobKey(
            text: text,
            voiceId: voice,
            modelVariant: 'q8_0',
            speed: speed,
            pitch: 1.0,
            chunkChars: 200,
          );
      expect(key(), key());
      expect(key(), hasLength(32));
      expect(key(voice: 'w'), isNot(key()));
      expect(key(speed: 1.25), isNot(key()));
      expect(key(text: 'abd'), isNot(key()));
    });

    test('TTS-RENDER-REUSE-001: làm sạch hay nguyên văn ⇒ khác khoá job', () {
      String key({required bool cleaned}) => renderJobKey(
            text: 'abc',
            voiceId: 'v',
            modelVariant: 'q8_0',
            speed: 1.0,
            pitch: 1.0,
            chunkChars: 200,
            cleaned: cleaned,
          );
      expect(key(cleaned: true), isNot(key(cleaned: false)));
    });

    test('tên file bỏ ký tự cấm, giữ dấu tiếng Việt, có dự phòng', () {
      expect(sanitizeRenderTitle('Bài 1: "Kinh" / Phần <2>?'), 'Bài 1 Kinh Phần 2');
      expect(sanitizeRenderTitle('  ...  '), 'VieNeu');
      expect(sanitizeRenderTitle('Tiêu đề.'), 'Tiêu đề');
      expect(sanitizeRenderTitle('a' * 100).length, 60);
    });

    test('tiêu đề gợi ý = dòng đầu không rỗng, cắt ở ranh giới từ', () {
      expect(suggestRenderTitle('\n\n  Kinh Từ Bi  \nđoạn hai'), 'Kinh Từ Bi');
      final long = suggestRenderTitle(List.filled(20, 'chữ').join(' '));
      expect(long.endsWith('…'), isTrue);
      expect(long.length, lessThanOrEqualTo(49));
      expect(suggestRenderTitle('   '), 'VieNeu');
    });
  });
}

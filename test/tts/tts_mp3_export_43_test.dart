// test/tts/tts_mp3_export_43_test.dart
//
// TTS-MP3-EXPORT-001 (THƯ-43) — máy bắt cho việc xuất MP3 chủ động chọn:
//   * MP3 phải là âm thanh mã hoá THẬT (đầu file MP3 + đủ lớn), không phải
//     file WAV/M4A chỉ đổi đuôi hay file rỗng/cụt còn sót lại sau lỗi;
//   * runner giả: encoder vắng/hỏng → null + không để lại file dở dang;
//     "thành công giả" (ghi WAV vào đường dẫn .mp3) → bị từ chối;
//   * encode THẬT bằng FFmpeg của máy chạy test (khi có binary — CI
//     ubuntu-latest có ffmpeg; sandbox không có thì skip có ghi rõ lý do):
//     WAV sóng sin → MP3 → WAV, kiểm đầu file + thời lượng;
//   * hợp đồng nguồn: «Tạo bản đọc» (MP3/M4A/WAV + báo rơi định dạng),
//     `synthesizeToFile` (outputExtension + chuyển đổi thật + chống ghi đè),
//     Web Reader (hỏi định dạng trước khi lưu, truyền xuống controller);
//   * chuỗi mới có đủ 8 bản dịch trong priority pack.
//
// Chưa kiểm trên máy Android thật — xem thân PR (THƯ-43 §Nghiệm thu).

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/generated_priority_native_pack.dart';
import 'package:in4up/features/tts/audio_file_convert.dart';
import 'package:in4up/features/tts/vieneu_render/vieneu_render_timeline.dart';

String _code(String path) => File(path).readAsStringSync();

Uint8List _mp3ishBytes() => Uint8List.fromList([
      ...'ID3'.codeUnits,
      ...List<int>.filled(4096, 7),
    ]);

Uint8List _wavBytesFor(String path) => File(path).readAsBytesSync();

Uint8List _sineWav({int sampleRate = 16000, double seconds = 1}) {
  final frames = (sampleRate * seconds).round();
  final data = ByteData(frames * 2);
  for (var i = 0; i < frames; i++) {
    final s = (8000 * math.sin(2 * math.pi * 440 * i / sampleRate)).round();
    data.setInt16(i * 2, s, Endian.little);
  }
  final payload = data.buffer.asUint8List();
  return Uint8List.fromList([
    ...buildWavHeader(
        sampleRate: sampleRate, channels: 1, dataBytes: payload.length),
    ...payload,
  ]);
}

Future<bool> _hostHasFfmpeg() async {
  try {
    final r = await Process.run('ffmpeg', ['-version']);
    return r.exitCode == 0;
  } catch (_) {
    return false;
  }
}

void main() {
  group('THƯ-43 — kiểm đầu file (thuần)', () {
    test('MP3 thật: thẻ ID3 hoặc frame sync chuẩn', () {
      expect(hasMp3Header(_mp3ishBytes()), isTrue);
      // 0xFFFB = sync + MPEG1 + Layer III + no CRC.
      expect(hasMp3Header(Uint8List.fromList([0xFF, 0xFB, 0x90, 0x44])), isTrue);
      // 0xFFE9: version bits = 01 (reserved) → không phải MP3 hợp lệ.
      expect(hasMp3Header(Uint8List.fromList([0xFF, 0xE9, 0x90, 0x44])), isFalse);
    });

    test('WAV/M4A/rỗng bị từ chối làm MP3 (chống chỉ đổi đuôi)', () {
      final wav = _sineWav(seconds: 0.1);
      expect(hasWavHeader(wav), isTrue);
      expect(hasMp3Header(wav), isFalse);
      expect(hasMp3Header(Uint8List(0)), isFalse);
      expect(hasMp3Header(Uint8List.fromList([0xFF])), isFalse);
      final m4a = Uint8List.fromList(
          [0, 0, 0, 24, ...'ftyp'.codeUnits, ...List<int>.filled(64, 0)]);
      expect(hasM4aHeader(m4a), isTrue);
      expect(hasMp3Header(m4a), isFalse);
    });
  });

  group('THƯ-43 — looksLikeMp3File trên đĩa', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('mp3exp'));
    tearDown(() async => dir.delete(recursive: true));

    test('file MP3 đủ lớn → true; WAV đội lốt .mp3 → false; file cụt → false',
        () async {
      final good = File('${dir.path}/good.mp3')..writeAsBytesSync(_mp3ishBytes());
      expect(await looksLikeMp3File(good.path), isTrue);

      final fakeWav = File('${dir.path}/fake.wav')
        ..writeAsBytesSync(_sineWav(seconds: 1));
      final disguised = File('${dir.path}/disguised.mp3')
        ..writeAsBytesSync(_wavBytesFor(fakeWav.path));
      expect(await looksLikeMp3File(disguised.path), isFalse);

      final tiny = File('${dir.path}/tiny.mp3')
        ..writeAsBytesSync(Uint8List.fromList([0xFF, 0xFB, 0x90, 0x44]));
      expect(await looksLikeMp3File(tiny.path), isFalse);
    });
  });

  group('THƯ-43 — convertAudioToMp3 với runner giả', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('mp3conv'));
    tearDown(() async => dir.delete(recursive: true));

    test('encoder vắng/hỏng → null và không để lại file', () async {
      final out = '${dir.path}/out.mp3';
      final result = await convertAudioToMp3(
        inputPath: '${dir.path}/in.wav',
        outputPath: out,
        runner: (args, {token}) async => const FfmpegRunResult(
            success: false, cancelled: false, output: 'encoder not found'),
      );
      expect(result, isNull);
      expect(File(out).existsSync(), isFalse);
    });

    test('"thành công" nhưng ghi WAV vào .mp3 → bị từ chối, dọn file', () async {
      final out = '${dir.path}/out.mp3';
      final result = await convertAudioToMp3(
        inputPath: '${dir.path}/in.wav',
        outputPath: out,
        runner: (args, {token}) async {
          File(args.last).writeAsBytesSync(_sineWav(seconds: 1));
          return const FfmpegRunResult(
              success: true, cancelled: false, output: '');
        },
      );
      expect(result, isNull);
      expect(File(out).existsSync(), isFalse);
    });

    test('ghi MP3 thật → nhận kết quả', () async {
      final out = '${dir.path}/out.mp3';
      final result = await convertAudioToMp3(
        inputPath: '${dir.path}/in.wav',
        outputPath: out,
        runner: (args, {token}) async {
          File(args.last).writeAsBytesSync(_mp3ishBytes());
          return const FfmpegRunResult(
              success: true, cancelled: false, output: '');
        },
      );
      expect(result, out);
      expect(await looksLikeMp3File(out), isTrue);
    });
  });

  group('THƯ-43 — encode THẬT bằng FFmpeg trên host (skip khi vắng binary)',
      () {
    test('WAV sóng sin → MP3 (đầu file MP3 thật) → WAV (~1 giây)', () async {
      if (!await _hostHasFfmpeg()) {
        markTestSkipped('Máy chạy test không có binary ffmpeg — chưa kiểm '
            'encode thật; CI ubuntu-latest có ffmpeg sẽ chạy ca này.');
        return;
      }
      final dir = await Directory.systemTemp.createTemp('mp3real');
      addTearDown(() => dir.delete(recursive: true));
      final wav = File('${dir.path}/in.wav')..writeAsBytesSync(_sineWav());
      final mp3 = '${dir.path}/out.mp3';

      final encoded =
          await convertAudioToMp3(inputPath: wav.path, outputPath: mp3);
      expect(encoded, mp3);
      final mp3Bytes = File(mp3).readAsBytesSync();
      expect(hasMp3Header(mp3Bytes), isTrue);
      expect(hasWavHeader(mp3Bytes), isFalse);
      expect(mp3Bytes.length, greaterThan(1024));

      final back = '${dir.path}/back.wav';
      final decoded =
          await convertAudioToWav(inputPath: mp3, outputPath: back);
      expect(decoded, back);
      final backMs = wavDurationMs(File(back).readAsBytesSync());
      expect(backMs, inInclusiveRange(800, 1200));
    });
  });

  group('THƯ-43 — hợp đồng nguồn các lối xuất', () {
    test('«Tạo bản đọc»: chọn WAV chủ động + báo rơi định dạng + kiểm MP3 thật',
        () {
      final service = _code(
          'lib/features/tts/vieneu_render/vieneu_render_service.dart');
      expect(service, contains('enum VieneuRenderFormat { mp3, m4a, wav }'));
      expect(service, contains('fallbackNotice'));
      expect(service, contains('looksLikeMp3File(out)'));
      final screen =
          _code('lib/features/tts/vieneu_render/vieneu_render_screen.dart');
      expect(screen, contains("Key('vieneu-render-format-picker')"));
      expect(screen, contains('VieneuRenderFormat.wav'));
      expect(screen, contains('output.fallbackNotice'));
    });

    test('synthesizeToFile: chọn định dạng chủ động, chuyển đổi thật, '
        'không ghi đè', () {
      final tts = _code('lib/features/tts/tts_service.dart');
      expect(tts, contains('String? outputExtension'));
      expect(tts, contains('convertAudioToMp3('));
      expect(tts, contains('convertAudioToWav('));
      expect(tts, contains('_uniqueAudioPath'));
      // MP3 gốc của Edge chép nguyên khi đầu file đúng — không mã hoá lại.
      expect(tts, contains('hasMp3Header(audio)'));
    });

    test('Web Reader: hỏi MP3/WAV rồi truyền xuống controller', () {
      final controller =
          _code('lib/features/web_reader/web_reader_controller.dart');
      expect(controller, contains('outputExtension: outputExtension'));
      final screen = _code('lib/features/web_reader/web_reader_screen.dart');
      expect(screen, contains('_askAudioFormat'));
      expect(screen, contains("pop('mp3')"));
      expect(screen, contains("pop('wav')"));
      expect(screen, contains('outputExtension: format'));
    });
  });

  group('THƯ-43 — i18n đủ 8 locale cho chuỗi mới', () {
    test('5 chuỗi mới có en + 7 bản dịch ưu tiên', () {
      const keys = [
        'Đã chọn MP3 nhưng máy không mã hóa được MP3 nên đã lưu M4A.',
        'Không mã hóa được sang định dạng đã chọn nên đã lưu WAV (file lớn hơn).',
        'Chọn định dạng file âm thanh. MP3 nhỏ và mở được ở mọi nơi.',
        'MP3 (khuyến nghị)',
        'Đã lưu âm thanh bài đọc ({value0})',
      ];
      for (final key in keys) {
        final entry = generatedPriorityNativePack[key];
        expect(entry, isNotNull, reason: key);
        for (final locale
            in const ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja']) {
          expect((entry![locale] ?? '').trim(), isNotEmpty,
              reason: '$key [$locale]');
        }
      }
    });
  });
}

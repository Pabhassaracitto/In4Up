// test/tts/tts_mp3_export_43_test.dart
//
// TTS-MP3-EXPORT-001 (THƯ-43) vòng 2 — máy bắt theo 6 điểm HUB nghiệm thu:
//   1. Không ghi đè/xoá dữ liệu: đặt chỗ độc quyền (sentinel còn nguyên,
//      16 lượt đồng thời không va chạm, hết tên ⇒ ném lỗi), thư mục tạm
//      riêng từng job, chỉ xoá file job sở hữu.
//   2. Không âm thầm đổi định dạng: «Tạo bản đọc» chỉ nhận đúng định dạng
//      đã chọn; lỗi/thiếu encoder ⇒ failMessage phân biệt nguyên nhân.
//   3. Không cắt ngầm: hồi quy giới hạn lưu trực tiếp ở Web Reader (cắt ở
//      ranh giới an toàn, không cắt giữa surrogate; việc HỎI người dùng
//      trước khi lưu một phần được ghim bằng hợp đồng nguồn).
//   4. File thật: header chỉ là bước sơ bộ — fixture ID3 tự tạo và MP3 cắt
//      cụt phải bị giải mã thử của FFmpeg thật từ chối; encode/decode thật
//      WAV→MP3→WAV kiểm đầu file + thời lượng. Ở CI thiếu ffmpeg là FAIL
//      (không skip im lặng); máy dev thiếu thì skip có ghi rõ lý do.
//   5. Sidecar: LRC/SRT theo đúng tệp cuối, mốc cuối không vượt tổng thời
//      lượng (trôi lệch = 0 theo cấu trúc cues).
//   6. i18n đủ 8 locale cho chuỗi mới.
//
// Chưa kiểm trên máy Android thật — xem thân PR (THƯ-43 §Nghiệm thu).

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/generated_priority_native_pack.dart';
import 'package:in4up/features/tts/audio_file_convert.dart';
import 'package:in4up/features/tts/vieneu_render/vieneu_render_service.dart'
    show RenderRunLock, VieneuRenderService;
import 'package:in4up/features/tts/vieneu_render/vieneu_render_timeline.dart';
import 'package:in4up/features/tts/vieneu_speed_stats.dart' show wavDurationMs;
import 'package:in4up/features/web_reader/web_reader_controller.dart'
    show capArticleTextForDirectAudio, kWebReaderDirectAudioCharLimit;

String _code(String path) => File(path).readAsStringSync();

/// Fixture GIẢ có thẻ ID3 nhưng không có frame MP3 nghe được — chỉ dùng để
/// chứng minh bước kiểm header KHÔNG đủ và probe giải mã thật từ chối.
Uint8List _id3OnlyBytes() => Uint8List.fromList([
      ...'ID3'.codeUnits,
      4, 0, 0, 0, 0, 0, 0, // header ID3v2.4 tối thiểu
      ...List<int>.filled(4096, 0x07),
    ]);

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

/// Runner chạy `ffmpeg` THẬT của host qua [Process] — dùng cho nhóm
/// encode/giải mã thật trên CI. Không đi qua `FfmpegRunner` (plugin/locator
/// của app) vì môi trường `flutter test` headless không đảm bảo locator tìm
/// thấy binary hệ thống; nhưng lệnh chạy vẫn là ffmpeg thật với đúng tham số
/// mã hoá/giải mã của cổng chuyển đổi, nên kết quả vẫn chứng minh được MP3
/// mã hoá/giải mã được chứ không phải giả lập.
AudioConvertRunner _realProcessRunner() {
  return (args, {token}) async {
    final proc = await Process.start('ffmpeg', args);
    final chunks = <int>[];
    final stdoutDone = proc.stdout.listen(chunks.addAll).asFuture();
    final stderrDone = proc.stderr.listen(chunks.addAll).asFuture();
    token?.onCancel(() => proc.kill());
    final exitCode = await proc.exitCode;
    await Future.wait([stdoutDone, stderrDone]);
    final output = String.fromCharCodes(chunks);
    // Giữ tối đa ~40 dòng cuối — đủ cho parse mốc thời gian + log lỗi.
    final lines = output.split('\n');
    final tail = lines.length > 40 ? lines.sublist(lines.length - 40) : lines;
    return FfmpegRunResult(
      success: exitCode == 0,
      cancelled: token?.isCancelled ?? false,
      output: tail.join('\n'),
    );
  };
}

/// Runner giả biết phân biệt lệnh mã hoá và lệnh giải mã thử (`-f null`).
AudioConvertRunner _fakeRunner(
  Uint8List Function() produce, {
  String decodeTime = '00:00:01.00',
  bool decodeOk = true,
}) {
  return (args, {token}) async {
    if (args.contains('null')) {
      return FfmpegRunResult(
        success: decodeOk,
        cancelled: false,
        output: 'frame= 25 fps=0 time=$decodeTime bitrate=N/A',
      );
    }
    File(args.last).writeAsBytesSync(produce());
    return const FfmpegRunResult(success: true, cancelled: false, output: '');
  };
}

void main() {
  group('THƯ-43v2 — kiểm đầu file + phân tích output (thuần)', () {
    test('header: ID3/frame-sync đúng dạng; WAV/MP4/rỗng bị từ chối', () {
      expect(hasMp3Header(_id3OnlyBytes()), isTrue); // chỉ là mức sơ bộ
      expect(hasMp3Header(Uint8List.fromList([0xFF, 0xFB, 0x90, 0x44])), isTrue);
      expect(hasMp3Header(Uint8List.fromList([0xFF, 0xE9, 0x90, 0x44])), isFalse);
      final wav = _sineWav(seconds: 0.1);
      expect(hasWavHeader(wav), isTrue);
      expect(hasMp3Header(wav), isFalse);
      expect(hasMp3Header(Uint8List(0)), isFalse);
    });

    test('parseFfmpegLastTimeMs lấy mốc cuối; không có mốc → null', () {
      expect(
          parseFfmpegLastTimeMs(
              'time=00:00:00.50 x\nframe= 10 time=01:02:03.25'),
          3723250);
      expect(parseFfmpegLastTimeMs('no stats'), isNull);
    });

    test('durationWithinTolerance: đệm encoder qua, cắt cụt bị bắt', () {
      expect(durationWithinTolerance(1050, 1000), isTrue);
      // Vòng 5 (HUB): overshoot 90% không phải đệm encoder — phải bị bắt.
      expect(durationWithinTolerance(1900, 1000), isFalse);
      expect(durationWithinTolerance(250, 10000), isFalse); // cụt còn 2.5%
      expect(durationWithinTolerance(0, 60000), isFalse);
      // Thang ngắn 0,25–2s: đệm thật (priming + khung) qua, cụt còn 25%
      // bị bắt ở mọi mức — dung sai cũ max(2s, 5%) nuốt hết các ca cụt này.
      expect(durationWithinTolerance(400, 250), isTrue); // 250ms + ~150ms đệm
      expect(durationWithinTolerance(62, 250), isFalse); // cụt còn 25%
      expect(durationWithinTolerance(1100, 1000), isTrue);
      expect(durationWithinTolerance(250, 1000), isFalse); // cụt còn 25%
      expect(durationWithinTolerance(500, 2000), isFalse); // cụt còn 25%
      expect(durationWithinTolerance(2100, 2000), isTrue);
      expect(durationWithinTolerance(2500, 10000), isFalse); // cụt còn 25%
      expect(durationWithinTolerance(10100, 10000), isTrue);
    });

    test('wavDurationMsFromHeader đọc đúng WAV sóng sin 1 giây', () {
      final wav = _sineWav();
      expect(wavDurationMsFromHeader(wav, wav.length), 1000);
      expect(wavDurationMsFromHeader(Uint8List(10), 10), isNull);
    });
  });

  group('THƯ-43v2 — đặt chỗ độc quyền + phát hành an toàn', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('mp3res'));
    tearDown(() async => dir.delete(recursive: true));

    test('sentinel có sẵn không bị ghi đè — nhận tên (2)', () async {
      final sentinel = File('${dir.path}/bai.mp3')..writeAsStringSync('GIU NGUYEN');
      final reserved = await reserveUniqueAudioFile(sentinel.path);
      expect(reserved.path, '${dir.path}/bai (2).mp3');
      expect(sentinel.readAsStringSync(), 'GIU NGUYEN');
    });

    test('16 lượt đồng thời: 16 tên khác nhau, sentinel nguyên vẹn', () async {
      final sentinel = File('${dir.path}/bai.mp3')..writeAsStringSync('GIU NGUYEN');
      final results = await Future.wait([
        for (var i = 0; i < 16; i++)
          reserveUniqueAudioFile(sentinel.path),
      ]);
      expect(results.map((f) => f.path).toSet(), hasLength(16));
      expect(sentinel.readAsStringSync(), 'GIU NGUYEN');
    });

    test('hết tên (maxTries) ⇒ ném FileSystemException, không ghi đè', () async {
      File('${dir.path}/bai.mp3').writeAsStringSync('x');
      File('${dir.path}/bai (2).mp3').writeAsStringSync('x');
      File('${dir.path}/bai (3).mp3').writeAsStringSync('x');
      await expectLater(
        reserveUniqueAudioFile('${dir.path}/bai.mp3', maxTries: 3),
        throwsA(isA<FileSystemException>()),
      );
      expect(File('${dir.path}/bai.mp3').readAsStringSync(), 'x');
    });

    test('publish chép vào chỗ đã đặt; hỏng ⇒ dọn placeholder, không sót file',
        () async {
      final temp = File('${dir.path}/job-tmp/out.mp3')
        ..createSync(recursive: true)
        ..writeAsBytesSync(_id3OnlyBytes());
      final reserved = await reserveUniqueAudioFile('${dir.path}/bai.mp3');
      expect(
          await publishAudioToReserved(
              reserved: reserved, tempPath: temp.path),
          isTrue);
      expect(File(reserved.path).readAsBytesSync(), _id3OnlyBytes());

      final reserved2 = await reserveUniqueAudioFile('${dir.path}/bai.mp3');
      expect(
          await publishAudioToReserved(
              reserved: reserved2, tempPath: '${dir.path}/khong-ton-tai.mp3'),
          isFalse);
      expect(reserved2.existsSync(), isFalse);
    });
  });

  group('THƯ-43v2 — chuyển đổi với runner giả (biết lệnh giải mã thử)', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('mp3conv'));
    tearDown(() async => dir.delete(recursive: true));

    test('mã hoá hỏng → null, không sót file', () async {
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

    test('ghi WAV vào .mp3 → header từ chối', () async {
      final out = '${dir.path}/out.mp3';
      final result = await convertAudioToMp3(
        inputPath: '${dir.path}/in.wav',
        outputPath: out,
        runner: _fakeRunner(() => _sineWav()),
      );
      expect(result, isNull);
      expect(File(out).existsSync(), isFalse);
    });

    test('đầu ra qua header nhưng giải mã ra thời lượng cụt → từ chối', () async {
      final out = '${dir.path}/out.mp3';
      final result = await convertAudioToMp3(
        inputPath: '${dir.path}/in.wav',
        outputPath: out,
        expectedDurationMs: 10000,
        runner: _fakeRunner(_id3OnlyBytes, decodeTime: '00:00:00.25'),
      );
      expect(result, isNull);
      expect(File(out).existsSync(), isFalse);
    });

    test('giải mã thử thất bại → từ chối dù mã hoá báo thành công', () async {
      final out = '${dir.path}/out.mp3';
      final result = await convertAudioToMp3(
        inputPath: '${dir.path}/in.wav',
        outputPath: out,
        runner: _fakeRunner(_id3OnlyBytes, decodeOk: false),
      );
      expect(result, isNull);
    });
  });

  group('THƯ-43v2 — encode/giải mã THẬT bằng FFmpeg trên host', () {
    // Đòi ffmpeg thật của host: CI thiếu binary là FAIL (không skip im lặng
    // — runner ubuntu-latest mặc định không có ffmpeg, đã đo 2026-12-26;
    // workflow cần bước cài ffmpeg như đề xuất ở PR #400). Máy dev thiếu
    // thì skip có ghi rõ lý do. Trả false = đã skip, test nên return.
    Future<bool> skipUnlessHostFfmpeg() async {
      if (await _hostHasFfmpeg()) return false;
      if (Platform.environment['CI'] == 'true') {
        fail('CI thiếu binary ffmpeg — ca encode thật không được skip '
            'im lặng. Runner ubuntu-latest mặc định KHÔNG có ffmpeg '
            '(đã đo 2026-12-26) nên workflow cần bước cài ffmpeg trước '
            'bước VieNeu contract — đề xuất vá đã ghi ở PR #400.');
      }
      markTestSkipped('Máy dev không có ffmpeg — bỏ qua encode thật.');
      return true;
    }

    test('WAV→MP3→WAV thật; fixture ID3-giả và MP3 cụt bị từ chối', () async {
      if (await skipUnlessHostFfmpeg()) return;
      final dir = await Directory.systemTemp.createTemp('mp3real');
      addTearDown(() => dir.delete(recursive: true));
      // Fixture 10 giây (không phải 1 giây): file bị cắt còn ~1/4 ≈ 2,5s —
      // lệch khỏi kỳ vọng 10s tới ~7,5s, vượt xa dung sai tối thiểu 2s; ở
      // thang 1s thì phần cụt vẫn nằm trong dung sai và ca test vô nghĩa.
      final wav = File('${dir.path}/in.wav')
        ..writeAsBytesSync(_sineWav(seconds: 10));
      final mp3 = '${dir.path}/out.mp3';
      final runner = _realProcessRunner();

      final encoded = await convertAudioToMp3(
          inputPath: wav.path,
          outputPath: mp3,
          expectedDurationMs: 10000,
          runner: runner);
      expect(encoded, mp3);
      final mp3Bytes = File(mp3).readAsBytesSync();
      expect(hasMp3Header(mp3Bytes), isTrue);
      expect(hasWavHeader(mp3Bytes), isFalse);
      expect(
          await probeAudioFile(mp3, 'mp3',
              expectedDurationMs: 10000, runner: runner),
          isTrue);

      // Fixture giả: thẻ ID3, không frame → giải mã thật phải từ chối.
      final fake = File('${dir.path}/fake.mp3')..writeAsBytesSync(_id3OnlyBytes());
      expect(await probeAudioFile(fake.path, 'mp3', runner: runner), isFalse);

      // MP3 thật bị cắt cụt còn ~1/4 → đối chiếu thời lượng phải từ chối.
      final cut = File('${dir.path}/cut.mp3')
        ..writeAsBytesSync(
            mp3Bytes.sublist(0, (mp3Bytes.length * 0.25).floor()));
      expect(
          await probeAudioFile(cut.path, 'mp3',
              expectedDurationMs: 10000, runner: runner),
          isFalse);

      final back = '${dir.path}/back.wav';
      final decoded = await convertAudioToWav(
          inputPath: mp3,
          outputPath: back,
          expectedDurationMs: 10000,
          runner: runner);
      expect(decoded, back);
      expect(wavDurationMs(File(back).readAsBytesSync()),
          inInclusiveRange(8000, 12000));
    }, timeout: const Timeout(Duration(minutes: 2)));

    // THƯ-43 vòng 5 (HUB): dung sai phải đúng ở thang ngắn thật — encode/
    // giải mã trọn vẹn 0,25–2 giây đều qua; cắt cụt còn ~1/4 ở 1s/2s bị
    // probe từ chối. (Ca cụt 10s ở test trên + ca cụt thuần bằng runner giả
    // giữ nguyên độ bao phủ thang dài.) Ở 0,25s không khẳng định ca cụt:
    // đệm encoder so sánh được với chính thời lượng nên biên độ phân biệt
    // là cực tiểu — khẳng định ở thang đó là roundtrip trọn vẹn.
    test('encode/giải mã thật thang ngắn 0,25–2s: trọn vẹn qua, cụt bị bắt',
        () async {
      if (await skipUnlessHostFfmpeg()) return;
      final dir = await Directory.systemTemp.createTemp('mp3short');
      addTearDown(() => dir.delete(recursive: true));
      final runner = _realProcessRunner();
      for (final secs in [0.25, 0.5, 1.0, 2.0]) {
        final expectedMs = (secs * 1000).round();
        final tag = secs.toString().replaceAll('.', '_');
        final wav = File('${dir.path}/in_$tag.wav')
          ..writeAsBytesSync(_sineWav(seconds: secs));
        final mp3 = '${dir.path}/out_$tag.mp3';
        final encoded = await convertAudioToMp3(
            inputPath: wav.path,
            outputPath: mp3,
            expectedDurationMs: expectedMs,
            runner: runner);
        expect(encoded, mp3, reason: 'encode trọn vẹn ${secs}s phải qua');
        expect(
            await probeAudioFile(mp3, 'mp3',
                expectedDurationMs: expectedMs, runner: runner),
            isTrue,
            reason: 'probe file trọn vẹn ${secs}s');
        if (secs >= 1.0) {
          final bytes = File(mp3).readAsBytesSync();
          final cut = File('${dir.path}/cut_$tag.mp3')
            ..writeAsBytesSync(
                bytes.sublist(0, (bytes.length * 0.25).floor()));
          expect(
              await probeAudioFile(cut.path, 'mp3',
                  expectedDurationMs: expectedMs, runner: runner),
              isFalse,
              reason: 'MP3 ${secs}s bị cắt còn ~1/4 phải bị từ chối');
        }
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  });

  group('THƯ-43v3 — đặt chỗ bộ đầu ra «Tạo bản đọc» (audio + sidecar)', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('mp3set'));
    tearDown(() async => dir.delete(recursive: true));

    test('sentinel WAV/MP3/LRC/SRT có sẵn: nhận stem (2), không chạm file cũ',
        () async {
      for (final ext in ['mp3', 'wav', 'lrc', 'srt']) {
        File('${dir.path}/bai.$ext').writeAsStringSync('GIU NGUYEN $ext');
      }
      final r = await VieneuRenderService.reserveRenderOutputs(
          dir: dir, stem: 'bai', audioExt: 'mp3');
      expect(r.baseName, 'bai (2)');
      expect(r.audio.path, '${dir.path}/bai (2).mp3');
      expect(r.lrc.path, '${dir.path}/bai (2).lrc');
      expect(r.srt.path, '${dir.path}/bai (2).srt');
      for (final ext in ['mp3', 'wav', 'lrc', 'srt']) {
        expect(File('${dir.path}/bai.$ext').readAsStringSync(),
            'GIU NGUYEN $ext');
      }
    });

    test('va chạm một phần (chỉ .lrc lạc): không sót placeholder stem đầu',
        () async {
      File('${dir.path}/bai.lrc').writeAsStringSync('GIU NGUYEN');
      final r = await VieneuRenderService.reserveRenderOutputs(
          dir: dir, stem: 'bai', audioExt: 'wav');
      expect(r.baseName, 'bai (2)');
      expect(File('${dir.path}/bai.wav').existsSync(), isFalse);
      expect(File('${dir.path}/bai.srt').existsSync(), isFalse);
      expect(File('${dir.path}/bai.lrc').readAsStringSync(), 'GIU NGUYEN');
    });

    test('8 lượt đồng thời cùng stem: 8 bộ khác nhau, không bộ nào sót', () async {
      final results = await Future.wait([
        for (var i = 0; i < 8; i++)
          VieneuRenderService.reserveRenderOutputs(
              dir: dir, stem: 'bai', audioExt: 'mp3'),
      ]);
      expect(results.map((r) => r.baseName).toSet(), hasLength(8));
      for (final r in results) {
        expect(r.audio.existsSync(), isTrue);
        expect(r.lrc.existsSync(), isTrue);
        expect(r.srt.existsSync(), isTrue);
      }
    });

    test('hết stem (maxTries) ⇒ FileSystemException', () async {
      File('${dir.path}/bai.mp3').writeAsStringSync('x');
      File('${dir.path}/bai (2).mp3').writeAsStringSync('x');
      await expectLater(
        VieneuRenderService.reserveRenderOutputs(
            dir: dir, stem: 'bai', audioExt: 'mp3', maxTries: 2),
        throwsA(isA<FileSystemException>()),
      );
    });
  });

  group('THƯ-43v3 — mức probe tường minh (headerOnly ≠ decoded)', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('mp3lvl'));
    tearDown(() async => dir.delete(recursive: true));

    test('thiếu decoder (forceHeaderOnly): headerOnly, không nói là decoded',
        () async {
      final fake = File('${dir.path}/fake.mp3')
        ..writeAsBytesSync(_id3OnlyBytes());
      final level = await probeAudioFileDetailed(fake.path, 'mp3',
          forceHeaderOnly: true);
      expect(level, AudioProbeResult.headerOnly);
      expect(level, isNot(AudioProbeResult.decoded));
      // Vòng 5 (HUB): bản bool `probeAudioFile` nay siết theo decoded-only —
      // headerOnly không còn được nói thành "true" (đã decode).
      expect(
          await probeAudioFile(fake.path, 'mp3', forceHeaderOnly: true),
          isFalse);
    });

    test('có decoder giả trả thời lượng hợp lệ: decoded', () async {
      final fake = File('${dir.path}/fake.mp3')
        ..writeAsBytesSync(_id3OnlyBytes());
      final level = await probeAudioFileDetailed(
        fake.path,
        'mp3',
        runner: _fakeRunner(_id3OnlyBytes),
      );
      expect(level, AudioProbeResult.decoded);
    });

    test('file không tồn tại / sai đuôi: invalid', () async {
      expect(await probeAudioFileDetailed('${dir.path}/nope.mp3', 'mp3'),
          AudioProbeResult.invalid);
      final wavNamedMp3 = File('${dir.path}/x.mp3')
        ..writeAsBytesSync(_sineWav());
      expect(
          await probeAudioFileDetailed(wavNamedMp3.path, 'mp3',
              forceHeaderOnly: true),
          AudioProbeResult.invalid);
    });
  });

  group('THƯ-43v4 — vòng đời reserved trong guard: ném lỗi không sót file',
      () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('mp3guard'));
    tearDown(() async => dir.delete(recursive: true));

    Future<({String baseName, File audio, File lrc, File srt})>
        _reservedWithSentinels() async {
      for (final ext in ['mp3', 'lrc', 'srt']) {
        File('${dir.path}/bai.$ext').writeAsStringSync('GIU NGUYEN $ext');
      }
      return VieneuRenderService.reserveRenderOutputs(
          dir: dir, stem: 'bai', audioExt: 'mp3');
    }

    void _expectSentinelsIntact() {
      for (final ext in ['mp3', 'lrc', 'srt']) {
        expect(File('${dir.path}/bai.$ext').readAsStringSync(),
            'GIU NGUYEN $ext');
      }
    }

    test('ném ở assemble → thu hồi placeholder + workDir, sentinel nguyên',
        () async {
      final r = await _reservedWithSentinels();
      final work = Directory('${dir.path}/work-x')..createSync();
      await expectLater(
        runWithReservedOutputs<String>(
          reservedFiles: [r.audio, r.lrc, r.srt],
          workDir: work,
          body: () async {
            File('${work.path}/assembled.wav').writeAsBytesSync([1, 2, 3]);
            throw StateError('assemble failed');
          },
        ),
        throwsA(isA<StateError>()),
      );
      expect(r.audio.existsSync(), isFalse);
      expect(r.lrc.existsSync(), isFalse);
      expect(r.srt.existsSync(), isFalse);
      expect(work.existsSync(), isFalse);
      _expectSentinelsIntact();
    });

    test('ném ở encode (sau khi có file tạm) → thu hồi toàn bộ', () async {
      final r = await _reservedWithSentinels();
      final work = Directory('${dir.path}/work-x')..createSync();
      await expectLater(
        runWithReservedOutputs<String>(
          reservedFiles: [r.audio, r.lrc, r.srt],
          workDir: work,
          body: () async {
            File('${work.path}/encoded.mp3').writeAsBytesSync(_id3OnlyBytes());
            throw StateError('encode failed');
          },
        ),
        throwsA(isA<StateError>()),
      );
      expect(r.audio.existsSync(), isFalse);
      expect(work.existsSync(), isFalse);
      _expectSentinelsIntact();
    });

    test('huỷ giữa publish (sau khi chép audio) → thu hồi cả file đã chép',
        () async {
      final r = await _reservedWithSentinels();
      final work = Directory('${dir.path}/work-x')..createSync();
      await expectLater(
        runWithReservedOutputs<String>(
          reservedFiles: [r.audio, r.lrc, r.srt],
          workDir: work,
          body: () async {
            // Đã publish audio thật vào placeholder…
            await r.audio.writeAsBytes(_id3OnlyBytes(), flush: true);
            // …rồi huỷ đến giữa chừng trước publish sidecar.
            throw StateError('cancelled');
          },
        ),
        throwsA(isA<StateError>()),
      );
      expect(r.audio.existsSync(), isFalse);
      expect(r.lrc.existsSync(), isFalse);
      expect(r.srt.existsSync(), isFalse);
      _expectSentinelsIntact();
    });

    test('thành công → bộ file được giữ nguyên với nội dung đã chép', () async {
      final r = await _reservedWithSentinels();
      final work = Directory('${dir.path}/work-x')..createSync();
      final value = await runWithReservedOutputs<String>(
        reservedFiles: [r.audio, r.lrc, r.srt],
        workDir: work,
        body: () async {
          await r.audio.writeAsBytes(_id3OnlyBytes(), flush: true);
          await r.lrc.writeAsString('[00:00.00]Xin chào', flush: true);
          await r.srt.writeAsString('1\n00:00:00,000 --> 00:00:01,000\nXin chào',
              flush: true);
          return 'done';
        },
      );
      expect(value, 'done');
      expect(r.audio.readAsBytesSync(), _id3OnlyBytes());
      expect(r.lrc.readAsStringSync(), contains('Xin chào'));
      _expectSentinelsIntact();
    });

    // Tương tác thật giữa các mảnh đã nhập (THƯ-43 vòng 6, Hub yêu cầu test
    // hành vi thay vì chỉ kiểm nguồn): đặt chỗ bộ ba bằng
    // `reserveRenderOutputs` → phát hành bằng `publishAudioToReserved` →
    // bọc bởi `runWithReservedOutputs`. Thành công giữ trọn bộ; ném lỗi
    // SAU khi đã phát hành audio cũng thu hồi cả bộ, sentinel nguyên vẹn
    // và không sót placeholder nào khác ngoài file của người dùng.
    test('tương tác reserve→publish→guard: thành công giữ bộ, ném lỗi thu hồi',
        () async {
      for (final shouldThrow in [false, true]) {
        final sub = Directory('${dir.path}/case_$shouldThrow')..createSync();
        File('${sub.path}/bai.mp3').writeAsStringSync('GIU NGUYEN');
        final r = await VieneuRenderService.reserveRenderOutputs(
            dir: sub, stem: 'bai', audioExt: 'mp3');
        final work = Directory('${sub.path}/work')..createSync();
        final tempAudio = File('${work.path}/encoded.mp3')
          ..writeAsBytesSync(_id3OnlyBytes());
        Future<void> body() async {
          expect(await publishAudioToReserved(
              reserved: r.audio, tempPath: tempAudio.path), isTrue);
          if (shouldThrow) {
            throw StateError('mô phỏng lỗi sau khi phát hành audio');
          }
          await r.lrc.writeAsString('[00:00.00]Xin chào', flush: true);
          await r.srt.writeAsString(
              '1\n00:00:00,000 --> 00:00:01,000\nXin chào',
              flush: true);
        }

        if (shouldThrow) {
          await expectLater(runWithReservedOutputs<void>(
              reservedFiles: [r.audio, r.lrc, r.srt],
              workDir: work,
              body: body), throwsStateError);
          expect(r.audio.existsSync(), isFalse);
          expect(r.lrc.existsSync(), isFalse);
          expect(r.srt.existsSync(), isFalse);
          expect(work.existsSync(), isFalse);
        } else {
          await runWithReservedOutputs<void>(
              reservedFiles: [r.audio, r.lrc, r.srt],
              workDir: work,
              body: body);
          expect(r.audio.readAsBytesSync(), _id3OnlyBytes());
          expect(r.lrc.readAsStringSync(), contains('Xin chào'));
          expect(r.srt.readAsStringSync(), contains('Xin chào'));
        }
        // Sentinel của người dùng không bao giờ bị chạm ở cả hai nhánh.
        expect(File('${sub.path}/bai.mp3').readAsStringSync(), 'GIU NGUYEN');
      }
      print('::error title=THU43DIAG::interaction-done');
    });
  });

  group('THƯ-43v4 — RenderRunLock dùng chung mọi instance', () {
    tearDown(() => RenderRunLock.release());

    test('instance thứ hai bị loại trừ trong lúc instance đầu đang giữ khoá',
        () {
      // render() của MỌI instance đều giành cùng khoá tĩnh này (không khởi
      // tạo instance thật để tránh chạm engine/plugin trong unit test).
      expect(RenderRunLock.isHeld, isFalse);
      expect(RenderRunLock.tryAcquire(), isTrue);
      expect(RenderRunLock.isHeld, isTrue);
      // Lượt thứ hai không giành được khoá:
      expect(RenderRunLock.tryAcquire(), isFalse);
      RenderRunLock.release();
      expect(RenderRunLock.isHeld, isFalse);
      expect(RenderRunLock.tryAcquire(), isTrue);
    });
  });

  group('THƯ-43v2 — không cắt ngầm bài dài ở Web Reader', () {
    test('ngắn hơn giới hạn giữ nguyên; dài hơn cắt ở ranh giới câu ≤ giới hạn',
        () {
      expect(capArticleTextForDirectAudio('Ngắn.'), 'Ngắn.');
      final long = 'Câu tiếng Việt có dấu. ' * 1500; // > 20000 ký tự
      final capped = capArticleTextForDirectAudio(long);
      expect(capped.length, lessThanOrEqualTo(kWebReaderDirectAudioCharLimit));
      expect(capped.endsWith('.'), isTrue);
      expect(capped.length, greaterThan(10000)); // không cắt quá tay
    });

    test('biên cắt không nằm giữa cặp surrogate (emoji ngoài BMP)', () {
      final text = '${'a' * 19999}😀${'b' * 100}';
      final capped = capArticleTextForDirectAudio(text);
      expect(capped.length, 19999);
      expect(capped.codeUnitAt(capped.length - 1), 0x61); // 'a', không lẻ surrogate
    });

    test('màn hình hỏi xác nhận lưu một phần TRƯỚC khi tạo, không cắt thô',
        () {
      final screen = _code('lib/features/web_reader/web_reader_screen.dart');
      expect(screen, contains('_confirmPartialAudioSave'));
      expect(screen, contains('capArticleTextForDirectAudio(text)'));
      expect(screen, isNot(contains('substring(0, 20000)')));
      expect(screen, contains("uiText('Đã lưu một phần bài đọc ({value0})')"));
    });
  });

  group('THƯ-43v2 — hợp đồng nguồn: không rơi định dạng thầm', () {
    test('«Tạo bản đọc»: lỗi mã hoá dừng kèm failMessage, sidecar sau khi qua',
        () {
      final service =
          _code('lib/features/tts/vieneu_render/vieneu_render_service.dart');
      expect(service, contains('failMessage'));
      expect(service, contains('probeAudioFile(out, ext'));
      expect(service,
          isNot(contains('Đã chọn MP3 nhưng máy không mã hóa được MP3')));
      expect(service, contains('Không ghi được phụ đề cho bản đọc'));
      // Vòng 3+4: đặt chỗ độc quyền cả bộ trong guard có finally thu hồi,
      // bản ghép trong thư mục công việc riêng, kiểm huỷ giữa publish,
      // khoá tĩnh chung mọi instance, không còn _uniqueBaseName.
      expect(service, contains('reserveRenderOutputs('));
      expect(service, contains('runWithReservedOutputs<'));
      expect(service, contains('throwIfCancelled()'));
      expect(service, contains('RenderRunLock.tryAcquire()'));
      expect(service, contains("'assembled.wav'"));
      expect(service, isNot(contains('_uniqueBaseName')));
      // Lỗi phải được ném TRƯỚC khi ghi phụ đề (không sinh kết quả nửa vời).
      expect(service.indexOf('encoded.failMessage'),
          lessThan(service.indexOf("buildLrc(cues")));
      final screen =
          _code('lib/features/tts/vieneu_render/vieneu_render_screen.dart');
      expect(screen, contains("Key('vieneu-render-format-picker')"));
      expect(screen, contains('VieneuRenderFormat.wav'));
    });

    test('synthesizeToFile: thư mục tạm riêng + đặt chỗ độc quyền + probe', () {
      final tts = _code('lib/features/tts/tts_service.dart');
      expect(tts, contains('createTemp('));
      expect(tts, contains('reserveUniqueAudioFile('));
      // Vòng 5: passthrough dùng mức tường minh (decoded/headerOnly) thay
      // cho bool cũ nuốt cả headerOnly thành true.
      expect(tts, contains('probeAudioFileDetailed(srcPath, extension)'));
      expect(tts, isNot(contains('static String _uniqueAudioPath')));
      expect(tts, isNot(contains('.src.')));
    });

    test('sidecar theo tệp cuối: mốc LRC cuối không vượt tổng thời lượng', () {
      const chunks = ['Câu một.', 'Câu hai dài hơn.'];
      const durations = [1000, 500];
      final cues = buildRenderCues(chunks, durations);
      final totalMs = durations.fold<int>(0, (a, d) => a + d) +
          kVieneuRenderGapMs * (durations.length - 1);
      final lrc = buildLrc(cues, title: 'Kiểm tra');
      final lastTs = RegExp(r'\[(\d+):(\d+\.\d+)\]') // [mm:ss.xx] cuối
          .allMatches(lrc)
          .last;
      final lastMs = (int.parse(lastTs.group(1)!) * 60000) +
          (double.parse(lastTs.group(2)!) * 1000).round();
      expect(lastMs, lessThanOrEqualTo(totalMs));
      final srt = buildSrt(cues);
      expect(RegExp(r'\d+:\d+:\d+,\d+').allMatches(srt), hasLength(2 * 2));
    });
  });

  group('THƯ-43v2 — i18n đủ 8 locale cho chuỗi mới', () {
    test('13 chuỗi vòng 1+2 có en + 7 bản dịch ưu tiên', () {
      const keys = [
        'Đã chọn MP3 nhưng máy không mã hóa được MP3 nên đã lưu M4A.',
        'Không mã hóa được sang định dạng đã chọn nên đã lưu WAV (file lớn hơn).',
        'Chọn định dạng file âm thanh. MP3 nhỏ và mở được ở mọi nơi.',
        'MP3 (khuyến nghị)',
        'Đã lưu âm thanh bài đọc ({value0})',
        'Máy chưa có FFmpeg nên chưa xuất được MP3. Cài FFmpeg ở Công cụ media, hoặc chọn M4A/WAV rồi tạo lại.',
        'Máy chưa có FFmpeg nên chưa xuất được M4A. Cài FFmpeg ở Công cụ media, hoặc chọn WAV rồi tạo lại.',
        'Máy không mã hóa được MP3 (có thể thiếu bộ mã hóa MP3). Chọn M4A/WAV rồi tạo lại, hoặc kiểm tra ở Công cụ media.',
        'Máy không mã hóa được M4A. Chọn MP3/WAV rồi tạo lại, hoặc kiểm tra ở Công cụ media.',
        'Không ghi được phụ đề cho bản đọc — thử lại.',
        'Bài có {value0} ký tự — vượt giới hạn lưu trực tiếp {value1} ký tự. Chỉ phần đầu của bài sẽ được lưu thành âm thanh.',
        'Lưu phần đầu',
        'Đã lưu một phần bài đọc ({value0})',
        'Không ghi được file bản đọc — thử lại.',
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
  tearDownAll(() => print('::error title=THU43DIAG::file-complete'));
}

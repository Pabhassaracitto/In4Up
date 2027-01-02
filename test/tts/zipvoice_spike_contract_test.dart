// SHERPA-CLONE-001 WP1 (spike) — kiểm hợp đồng thuần của ZipVoice.
// Không FFI, không model, không mạng. Chạy được trên host VM.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/tts/sherpa_zipvoice_contract.dart';

/// Tạo WAV PCM tối thiểu để kiểm header. Không chứa âm thanh thật.
Uint8List _wav({
  int sampleRate = 24000,
  int channels = 1,
  int bits = 16,
  int format = 1,
  double seconds = 5.0,
  bool truncateData = false,
  bool omitData = false,
}) {
  final bytesPerFrame = channels * (bits ~/ 8);
  final dataSize = (seconds * sampleRate).round() * bytesPerFrame;
  final header = BytesBuilder();
  void str(String s) => header.add(s.codeUnits);
  void u32(int v) =>
      header.add(Uint8List(4)..buffer.asByteData().setUint32(0, v, Endian.little));
  void u16(int v) =>
      header.add(Uint8List(2)..buffer.asByteData().setUint16(0, v, Endian.little));

  str('RIFF');
  u32(0); // không kiểm kích thước RIFF tổng trong spike
  str('WAVE');
  str('fmt ');
  u32(16);
  u16(format);
  u16(channels);
  u32(sampleRate);
  u32(sampleRate * bytesPerFrame);
  u16(bytesPerFrame);
  u16(bits);
  if (!omitData) {
    str('data');
    u32(dataSize);
    final body = truncateData ? dataSize ~/ 2 : dataSize;
    header.add(Uint8List(body));
  }
  return header.toBytes();
}


/// WAV có chunk LIST lẻ byte (cần padding) nằm trước `data`.
Uint8List _wavWithListChunk({int sampleRate = 24000, double seconds = 5.0}) {
  final base = _wav(sampleRate: sampleRate, seconds: seconds);
  // base: RIFF(12) + fmt(24) + data(8 + n). Chèn LIST size=5 (+1 pad) trước data.
  final fmtEnd = 12 + 24;
  final list = BytesBuilder()
    ..add('LIST'.codeUnits)
    ..add(Uint8List(4)..buffer.asByteData().setUint32(0, 5, Endian.little))
    ..add([1, 2, 3, 4, 5, 0]); // 5 byte + 1 byte pad
  final out = BytesBuilder()
    ..add(base.sublist(0, fmtEnd))
    ..add(list.toBytes())
    ..add(base.sublist(fmtEnd));
  return out.toBytes();
}

void main() {
  group('cờ spike', () {
    test('mặc định TẮT, không có đường tới ZipVoice', () {
      expect(kSherpaZipVoiceSpikeEnabled, isFalse);
    });

    test('tiếng Việt KHÔNG nằm trong ngôn ngữ đã chứng minh', () {
      expect(kZipVoiceProvenLanguages, equals({'en', 'zh'}));
      final r = validateZipVoiceRequest(
        language: 'vi',
        referenceText: 'xin chào',
        text: 'xin chào bạn',
      );
      expect(r.problems, contains(ZipVoiceProblem.languageUnproven));
    });
  });

  group('bộ file model theo vai trò', () {
    test('nhận cả tên encoder.int8 và fm_decoder', () {
      final r = validateZipVoiceFiles([
        'encoder.int8.onnx',
        'fm_decoder.onnx',
        'vocos_24khz.onnx',
        'lexicon.txt',
        'tokens.txt',
        'test_wavs/leijun-1.wav',
      ]);
      expect(r.ok, isTrue, reason: r.detail);
    });

    test('thiếu vocoder báo đúng vai trò', () {
      final r = validateZipVoiceFiles([
        'encoder.int8.onnx',
        'decoder.int8.onnx',
        'lexicon.txt',
        'tokens.txt',
      ]);
      expect(r.problems, [ZipVoiceProblem.missingRole]);
      expect(r.detail, contains('thiếu:vocoder'));
    });

    test('hai file cùng vai trò bị từ chối', () {
      final r = validateZipVoiceFiles([
        'encoder.int8.onnx',
        'encoder.onnx',
        'decoder.onnx',
        'vocos_24khz.onnx',
        'lexicon.txt',
        'tokens.txt',
      ]);
      expect(r.problems, [ZipVoiceProblem.duplicateRole]);
    });

    test('file không thuộc vai trò nào bị bỏ qua, không gây lỗi', () {
      final r = validateZipVoiceFiles([
        'encoder.int8.onnx',
        'decoder.int8.onnx',
        'vocos_24khz.onnx',
        'lexicon.txt',
        'tokens.txt',
        'README.md',
        'espeak-ng-data/phontab',
      ]);
      expect(r.ok, isTrue, reason: r.detail);
    });
  });

  group('WAV mẫu', () {
    test('PCM16 mono 24 kHz 5 s đạt', () {
      final r = validateZipVoiceReferenceWav(_wav());
      expect(r.ok, isTrue, reason: r.detail);
    });

    test('sai tần số lấy mẫu bị từ chối', () {
      final r = validateZipVoiceReferenceWav(_wav(sampleRate: 16000));
      expect(r.problems, [ZipVoiceProblem.wavWrongSampleRate]);
    });

    test('stereo bị từ chối', () {
      final r = validateZipVoiceReferenceWav(_wav(channels: 2));
      expect(r.problems, [ZipVoiceProblem.wavNotMono]);
    });

    test('không phải PCM16 (float 32-bit) bị từ chối', () {
      final r = validateZipVoiceReferenceWav(_wav(format: 3, bits: 32));
      expect(r.problems, contains(ZipVoiceProblem.wavNotPcm16));
    });

    test('quá ngắn và quá dài đều bị từ chối', () {
      expect(
        validateZipVoiceReferenceWav(_wav(seconds: 2.0)).problems,
        [ZipVoiceProblem.wavTooShort],
      );
      expect(
        validateZipVoiceReferenceWav(_wav(seconds: 11.0)).problems,
        [ZipVoiceProblem.wavTooLong],
      );
    });

    test('dữ liệu bị cắt cụt được phát hiện', () {
      final (info, problem) =
          readZipVoiceWavHeader(_wav(truncateData: true));
      expect(info, isNull);
      expect(problem, ZipVoiceProblem.wavDataTruncated);
    });

    test('thiếu chunk data được phát hiện', () {
      final (info, problem) = readZipVoiceWavHeader(_wav(omitData: true));
      expect(info, isNull);
      expect(problem, ZipVoiceProblem.wavNoData);
    });

    test('không phải RIFF bị từ chối', () {
      final (info, problem) =
          readZipVoiceWavHeader(Uint8List.fromList([1, 2, 3, 4]));
      expect(info, isNull);
      expect(problem, ZipVoiceProblem.wavNotRiff);
    });
  });


  group('hành vi hồi quy — tương tác với giọng Piper đã có', () {
    // Thư mục giọng Piper thật trên máy: <voice>.onnx + tokens.txt + espeak-ng-data/.
    // Spike phải KHÔNG nhận nhầm chúng là bộ ZipVoice.
    test('bộ file Piper không được nhận là ZipVoice', () {
      final r = validateZipVoiceFiles([
        'vi_VN-vais1000-medium.onnx',
        'vi_VN-vais1000-medium.onnx.json',
        'tokens.txt',
        'espeak-ng-data/phontab',
        'espeak-ng-data/phonindex',
      ]);
      expect(r.ok, isFalse);
      expect(r.problems, everyElement(ZipVoiceProblem.missingRole));
      expect(r.problems.length, 4,
          reason: 'thiếu encoder, decoder, vocoder, lexicon');
    });

    test('tokens.txt dùng chung không đủ để coi là ZipVoice', () {
      final r = validateZipVoiceFiles(['tokens.txt']);
      expect(r.ok, isFalse);
    });

    test('cờ mặc định tắt: không có đường gọi ZipVoice từ app', () {
      // Cờ phải tắt khi không có --dart-define; mọi yêu cầu vẫn qua validator
      // nhưng không có hàm nào trong module này tự gọi native.
      expect(kSherpaZipVoiceSpikeEnabled, isFalse);
    });
  });

  group('WAV có chunk phụ', () {
    test('bỏ qua chunk LIST lẻ byte (padding) và vẫn đọc đúng', () {
      final (info, problem) =
          readZipVoiceWavHeader(_wavWithListChunk(seconds: 5.0));
      expect(problem, isNull);
      expect(info, isNotNull);
      expect(info!.sampleRate, 24000);
      expect(info.channels, 1);
      expect(info.seconds, closeTo(5.0, 0.01));
    });

    test('WAV có chunk phụ vẫn qua kiểm mẫu', () {
      final r = validateZipVoiceReferenceWav(_wavWithListChunk());
      expect(r.ok, isTrue, reason: r.detail);
    });

    test('fmt đứng sau data bị báo là thiếu fmt (giới hạn đã ghi)', () {
      final base = _wav(seconds: 1.0);
      // Đảo: đặt data trước fmt bằng cách ghép tay.
      final fmt = base.sublist(12, 12 + 24);
      final data = base.sublist(12 + 24);
      final swapped = BytesBuilder()
        ..add(base.sublist(0, 12))
        ..add(data)
        ..add(fmt);
      final (info, problem) = readZipVoiceWavHeader(swapped.toBytes());
      expect(info, isNull);
      expect(problem, ZipVoiceProblem.wavNoFormat);
    });
  });

  group('yêu cầu sinh (chặn rủi ro trước native)', () {
    test('EN hợp lệ với speed 1.0 đạt', () {
      final r = validateZipVoiceRequest(
        language: 'en-US',
        referenceText: 'This is a reference sentence.',
        text: 'This is the target sentence to speak aloud.',
      );
      expect(r.ok, isTrue, reason: r.detail);
    });

    test('ZH hợp lệ đạt', () {
      final r = validateZipVoiceRequest(
        language: 'zh',
        referenceText: '你好世界',
        text: '今天天气很好，我们去公园散步吧。',
      );
      expect(r.ok, isTrue, reason: r.detail);
    });

    test('speed khác 1.0 bị chặn (upstream #4051)', () {
      final r = validateZipVoiceRequest(
        language: 'en',
        referenceText: 'Reference text here.',
        text: 'Target text is longer than reference.',
        speed: 1.2,
      );
      expect(r.problems, [ZipVoiceProblem.speedNotAllowed]);
    });

    test('văn bản đích ngắn hơn transcript bị chặn (heuristic)', () {
      final r = validateZipVoiceRequest(
        language: 'en',
        referenceText: 'A much longer reference transcript sentence.',
        text: 'Hi.',
      );
      expect(r.problems, [ZipVoiceProblem.textShorterThanReference]);
    });

    test('transcript hoặc văn bản rỗng bị chặn', () {
      final r = validateZipVoiceRequest(
        language: 'en',
        referenceText: '   ',
        text: '',
      );
      expect(
        r.problems,
        containsAll([
          ZipVoiceProblem.referenceTextEmpty,
          ZipVoiceProblem.textEmpty,
        ]),
      );
    });

    test('numSteps ngoài khoảng bị chặn', () {
      final r = validateZipVoiceRequest(
        language: 'en',
        referenceText: 'Reference text.',
        text: 'Target text here.',
        numSteps: 0,
      );
      expect(r.problems, [ZipVoiceProblem.numStepsOutOfRange]);
    });
  });
}

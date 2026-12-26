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

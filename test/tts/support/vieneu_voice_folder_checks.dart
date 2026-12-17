// test/tts/support/vieneu_voice_folder_checks.dart — TTS-001-VOICE-FOLDER
//
// Kiểm thử tự động cho toàn bộ 3 nhóm sửa của TTS-001-VOICE-FOLDER:
//   1. Chuẩn hoá mẫu WAV thuần Dart:
//      - Giải mã PCM 16-bit / float32 / stereo → mono.
//      - Resample cửa sổ Hann-sinc về 48000 Hz (tốc độ codec tham chiếu).
//      - Cắt khoảng lặng đầu/cuối (-45 dBFS, cửa sổ 20 ms, đệm 100 ms) và không
//        để khoảng lặng chiếm chỗ tiếng nói.
//      - Ưu tiên đoạn nói liên tục dài nhất trong trần 8.0 s (không lấy theo thứ tự ABC).
//      - Peak normalize 1 lần trên toàn bộ buffer đã ghép về -3.0 dBFS (~0.707946).
//      - Phát hiện đa người nói (>= 2 file lệch F0 / phổ / năng lượng): ném
//        `multipleSpeakersDetected`, chỉ ghép khi người dùng đã chọn 1 cụm người nói.
//   2. Quét thư mục hàng loạt theo đúng mô hình **1 GIỌNG = 1 THƯ MỤC**:
//      - Mỗi thư mục con chứa `.wav` = 1 giọng riêng (tên giọng = tên thư mục con).
//      - `.wav` ở thư mục gốc = 1 giọng riêng (tên giọng = tên thư mục gốc).
//      - Báo đúng cảnh báo: mẫu ngắn < 2s, khác 48 kHz, đa người nói, bỏ qua file khác `.wav`.
//   3. Khoá cấu trúc UI & đa ngôn ngữ (8 locale trong `vieneuVoiceFolderUiLabels`):
//      - Hiện trực tiếp quy tắc `sanitizeVieneuVoiceId` khi gõ tên.
//      - Nghe thử từng mẫu bằng lazy `AudioPlayer` (không khởi tạo trong `initState`).
//      - Tách 2 nút Chọn nhiều file (1 giọng) và Chọn thư mục (nhiều giọng, có preview + tiến độ `i/N`).
//      - Giữ nguyên mẫu tạm khi tạo giọng thất bại.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/core/language/vieneu_voice_folder_ui_labels.dart';
import 'package:in4up_stt/tts/vieneu_sample_normalizer.dart';
import 'package:in4up_stt/tts/vieneu_tts_core.dart';
import 'package:path/path.dart' as p;

String _read(String path) => File(path).readAsStringSync();

String _codeOnly(String src) => src
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

final RegExp _viOnly = RegExp(
  r'[đĐơƠưƯ]|[ảạằắẳẵặầấẩẫậẻẽẹềếểễệỉĩịỏọồốổỗộờớởỡợủũụừứửữựỳỷỹỵ]',
);

/// Tạo sóng tuần hoàn giàu hài âm (giống dây thanh người) với F0 cho trước.
Float32List _synthVoicedSpeech({
  required int sampleRate,
  required double f0Hz,
  required double durationSec,
  double amplitude = 0.25,
  double leadSilenceSec = 0.0,
  double tailSilenceSec = 0.0,
}) {
  final lead = (leadSilenceSec * sampleRate).round();
  final body = (durationSec * sampleRate).round();
  final tail = (tailSilenceSec * sampleRate).round();
  final out = Float32List(lead + body + tail);
  for (var i = 0; i < body; i++) {
    final t = i / sampleRate;
    final fundamental = math.sin(2.0 * math.pi * f0Hz * t);
    final h2 = 0.45 * math.sin(2.0 * math.pi * 2.0 * f0Hz * t);
    final h3 = 0.22 * math.sin(2.0 * math.pi * 3.0 * f0Hz * t);
    out[lead + i] = ((fundamental + h2 + h3) / 1.67 * amplitude).toDouble();
  }
  return out;
}

/// Tạo WAV stereo 16-bit PCM để kiểm thử downmix 2 kênh → mono.
Uint8List _encodeStereoWav16(
  Float32List left,
  Float32List right,
  int sampleRate,
) {
  assert(left.length == right.length);
  final frames = left.length;
  final dataBytes = frames * 4;
  final out = ByteData(44 + dataBytes);
  const riff = <int>[0x52, 0x49, 0x46, 0x46];
  const wave = <int>[0x57, 0x41, 0x56, 0x45];
  const fmt = <int>[0x66, 0x6d, 0x74, 0x20];
  const data = <int>[0x64, 0x61, 0x74, 0x61];
  for (var i = 0; i < 4; i++) {
    out.setUint8(i, riff[i]);
    out.setUint8(8 + i, wave[i]);
    out.setUint8(12 + i, fmt[i]);
    out.setUint8(36 + i, data[i]);
  }
  out.setUint32(4, 36 + dataBytes, Endian.little);
  out.setUint32(16, 16, Endian.little);
  out.setUint16(20, 1, Endian.little); // PCM
  out.setUint16(22, 2, Endian.little); // 2 channels
  out.setUint32(24, sampleRate, Endian.little);
  out.setUint32(28, sampleRate * 4, Endian.little);
  out.setUint16(32, 4, Endian.little);
  out.setUint16(34, 16, Endian.little);
  out.setUint32(40, dataBytes, Endian.little);
  for (var i = 0; i < frames; i++) {
    final l = (left[i].clamp(-1.0, 1.0) * 32767.0).round();
    final r = (right[i].clamp(-1.0, 1.0) * 32767.0).round();
    out.setInt16(44 + i * 4, l, Endian.little);
    out.setInt16(44 + i * 4 + 2, r, Endian.little);
  }
  return out.buffer.asUint8List();
}

/// TTS-001-CLONE-ARTIFACT (2026-12-13) — khoá ĐÚNG các gốc gây "âm thanh kỳ lạ,
/// ngắt quãng" mà owner còn nghe thấy trên bản 1.40.1, cho CẢ mẫu tự thu lẫn
/// mẫu import sẵn.
///
/// Chuỗi tham chiếu thật trong audio.cpp `f7ac446` (đã đọc mã, không đoán):
///   `prompt_tts_voice_clone.cpp:89-91`  → `resample_mono_torchaudio_sinc_hann()`
///   `MossAudioTokenizerCodecRuntime::encode` → `moss_audio_tokenizer_nano_config()`
///   → 48000 Hz, 3840 mẫu/frame (80 ms), 16 codebook.
/// Nên native resample ĐÚNG chuẩn. Khuyết điểm ĐO ĐƯỢC của 1.40.1: đưa vào
/// tham chiếu một tín hiệu chỉ còn dải tới 8 kHz (ghi thẳng 16 kHz), nên phụ âm
/// xát/bật + hơi thở không có trong bộ mã.
///
/// ⚠️ Phần SUY LUẬN, chưa nghe thử: rằng "không có phụ âm trong tham chiếu" là
/// nguyên nhân chính của triệu chứng ngắt. Ngoài nó còn lỗi mối nối (xung biên
/// độ) và lỗi độ dài DSP, cùng khoảng trống giữa chunk khi PHÁT (chưa sửa).
void registerVieneuCloneArtifactChecks() {
  group('TTS-001-CLONE-ARTIFACT — khuyết điểm tham chiếu của giọng clone', () {
    test('A. tốc độ đích = 48000 Hz, và KHÔNG BAO GIỜ hạ mẫu tham chiếu xuống thấp hơn', () {
      // `moss_audio_tokenizer_nano_config()` = 48000 Hz / 3840 mẫu (80 ms) / 16 RVQ.
      expect(kVieneuTargetSampleRate, 48000);
      // Ghi âm phải giữ trọn dải tới 24 kHz ⇒ ghi đúng tốc độ đích.
      expect(kVieneuCaptureSampleRate, kVieneuTargetSampleRate,
          reason: 'Ghi 16 kHz thì mất dải trên 8 kHz — khuyết điểm đo được của 1.40.1');
      expect(kVieneuLegacyCaptureSampleRate, 16000);
      expect(kVieneuNormalizedReferenceFileName, contains('48k'));
      expect(isLegacyVieneuNormalizedReference('/x/reference_16k_mono.wav'), isTrue);
      expect(isLegacyVieneuNormalizedReference('/x/reference_48k_mono.wav'), isFalse);
    });

    test('B. mẫu 16 kHz vẫn dùng được nhưng được nâng dải bằng sinc, không phải cắt cụt', () {
      final legacy = _synthVoicedSpeech(
        sampleRate: 16000, f0Hz: 150.0, durationSec: 3.0, amplitude: 0.25);
      final analysis = analyzeVieneuSampleBytes(
        encodeWav16MonoFloat(legacy, 16000),
        path: '/tmp/legacy_16k.wav',
      );
      expect(analysis.isValidWav, isTrue);
      expect(analysis.needsResample, isTrue);
      expect(analysis.issues, contains(VieneuSampleIssue.willResampleTo16k));
      final prepared = prepareVieneuVoiceSamplesFromAnalyses(
        <VieneuSampleAnalysis>[analysis],
      );
      expect(prepared.sampleRate, 48000);
      final decoded = decodeVieneuWavBytes(prepared.wavBytes);
      expect(decoded, isNotNull);
      expect(decoded!.sampleRate, 48000);
      // Nâng tốc độ phải GIỮ thời lượng (không kéo dài/co ngắn).
      expect(decoded.durationSeconds, closeTo(3.0, 0.25));
    });

    test('C. nén khoảng lặng KHÔNG để lại bước nhảy biên độ (crossfade thật)', () {
      final rate = kVieneuTargetSampleRate;
      final first = _synthVoicedSpeech(
        sampleRate: rate, f0Hz: 130.0, durationSec: 0.8, amplitude: 0.3);
      final second = _synthVoicedSpeech(
        sampleRate: rate, f0Hz: 130.0, durationSec: 0.8, amplitude: 0.3);
      final gap = Float32List((rate * 0.6).round());
      final raw = Float32List.fromList(<double>[...first, ...gap, ...second]);
      final analysis = analyzeVieneuSampleBytes(
        encodeWav16MonoFloat(raw, rate),
        path: '/tmp/seam_test.wav',
      );
      expect(analysis.usable, isTrue);
      final trimmed = analysis.trimmed16kMono;
      expect(trimmed.length, lessThan(raw.length),
          reason: 'khoảng lặng 600 ms phải bị nén');

      var maxJump = 0.0;
      for (var i = 1; i < trimmed.length; i++) {
        final d = (trimmed[i] - trimmed[i - 1]).abs();
        if (d > maxJump) maxJump = d;
      }
      // Sóng 130 Hz @ 48 kHz có độ dốc tối đa ~0,005/mẫu; ngưỡng 0,06 rất rộng
      // nhưng vẫn bắt được kiểu "nối thẳng hai mép rời nhau" (~0,3).
      expect(maxJump, lessThan(0.06),
          reason: 'Mối nối phải crossfade, không được nhảy bậc (nguồn gốc tiếng "tách")');
    });

    test('D. speaker profile đo được F0 ở 48 kHz (khung 32 ms, không phải 512 mẫu)', () {
      final rate = kVieneuTargetSampleRate;
      final speech = _synthVoicedSpeech(
        sampleRate: rate, f0Hz: 120.0, durationSec: 2.0, amplitude: 0.3);
      final profile = computeVieneuSpeakerProfile(speech);
      expect(profile.medianPitchHz, closeTo(120.0, 8.0),
          reason: 'Ở 48 kHz, khung 512 mẫu chỉ 10,7 ms — không đủ một chu kỳ 120 Hz');
      expect(profile.voicedRatio, greaterThan(0.5));
    });

    test('E. UI ghi âm dùng kVieneuCaptureSampleRate, không hạ về tốc độ thấp', () {
      final src = _codeOnly(_read('lib/features/tts/widgets/voice_clone_section.dart'));
      // `RecordConfig` nhận tốc độ qua tham số `rate` của closure `startAt`;
      // bất biến thật là TỐC ĐỘ CHÍNH lấy từ hằng số, không phải số viết tay.
      expect(src.contains('const int primaryRate = kVieneuCaptureSampleRate;'), isTrue,
          reason: 'Ghi 16 kHz làm mất dải trên 8 kHz — phải lấy từ hằng số, không ghim số');
      expect(src.contains('await startAt(primaryRate);'), isTrue);
      // Không được ghi thẳng 16 kHz ở bất kỳ đâu.
      expect(RegExp(r'startAt\(\s*16000\s*\)').hasMatch(src), isFalse);
      expect(src.contains('kVieneuLegacyCaptureSampleRate'), isFalse,
          reason: 'Hằng số DI SẢN không bao giờ được dùng để ghi âm');
      // Không còn nhãn "16 kHz" cho người dùng thấy (comment giải thích lịch sử
      // thì được phép — nên chỉ soi chuỗi trong dấu nháy).
      final uiLiterals = RegExp(r"'[^'\n]*16 kHz[^'\n]*'").allMatches(src);
      expect(uiLiterals.isEmpty, isTrue,
          reason: 'Nhãn UI còn nói 16 kHz: ${uiLiterals.map((m) => m.group(0))}');
    });

    test('F. native resample tham chiếu bằng sinc (đừng "sửa" bằng cách tự cắt dải)', () {
      final pvc = _read('native/tts_vieneu/vieneu_tts.cpp');
      // Wrapper truyền voice_audio ở TỐC ĐỘ GỐC của file, để audio.cpp tự resample.
      expect(pvc.contains('audiocpp_request_set_voice_audio'), isTrue);
      expect(pvc.contains('reference.sample_rate'), isTrue);
      // Nếu ai đó thêm resample tay vào wrapper thì sẽ resample hai lần.
      expect(pvc.contains('resample_mono_torchaudio_sinc_hann'), isFalse);
    });

    test('E2. mọi chuỗi UI về mẫu tham chiếu đều KHỚP ĐÚNG key trong bảng dịch', () {
      // Bản 1.41.0 đổi key dịch sang "48 kHz" nhưng nếu quên đổi chuỗi tra ở UI
      // thì `uiText()` trả lại nguyên chuỗi đó — người dùng thấy tiếng Việt (hoặc
      // chữ "16 kHz") và test i18n vẫn xanh vì nó chỉ soi bảng dịch.
      // Test này bắt đúng cặp (chuỗi tra ở UI ↔ key trong bảng).
      final section =
          _codeOnly(_read('lib/features/tts/widgets/voice_clone_section.dart'));
      final translated = vieneuVoiceFolderUiLabels.keys.toList();
      final quoted = RegExp(r"'((?:[^'\\]|\\.)*)'")
          .allMatches(section)
          .map((m) => m.group(1)!)
          .toSet();
      final mustMatch = translated
          .where((key) => key.contains('48 kHz') || key.contains('mẫu lý tưởng'))
          .toList();
      expect(mustMatch, isNotEmpty);
      for (final key in mustMatch) {
        expect(quoted.contains(key), isTrue,
            reason: 'Chuỗi UI không còn khớp key dịch (sẽ rò tiếng Việt): $key');
      }
    });

    test('F2. MỌI đường tạo lại giọng đều vô hiệu hoá cache bằng BỘ SINH', () {
      // Test hành vi thật (ghi cache → bump → cache mất) nằm ở
      // `test/tts_cache_voice_invalidation_test.dart`. Ở đây chỉ khoá hai điều
      // mà test hành vi không bắt được: (a) CẢ HAI đường tạo giọng trong UI đều
      // gọi, (b) dùng bộ sinh chứ không phải "xoá tệp rồi thôi".
      final section =
          _codeOnly(_read('lib/features/tts/widgets/voice_clone_section.dart'));
      final bumpCalls = RegExp(r'bumpVoiceGeneration\(').allMatches(section).length;
      expect(bumpCalls, greaterThanOrEqualTo(2),
          reason: 'Phải có ở cả đường đơn lẻ và đường theo lô '
              '(tạo lại theo thư mục cũng cùng voiceId ⇒ cùng khoá cache)');
      expect(section.contains('bumpVoiceGeneration(candidate.voiceId)'), isTrue,
          reason: 'Thiếu ở đường tạo hàng loạt');
      expect(section.contains('bumpVoiceGeneration(voiceId)'), isTrue,
          reason: 'Thiếu ở đường tạo đơn lẻ');
    });

    test('H. phân tích giọng chạy ở tốc độ PHÂN TÍCH, không phải 48 kHz', () {
      // Nghiệm thu: "Phân tích F0 nặng hơn và đang chạy trên isolate gọi từ UI".
      // Bản đầu nâng khung phân tích lên 48 kHz ⇒ nặng ~9× (3× số khung × 3× số
      // lag). Đo bằng Python: 8 s ở 48 kHz mất 14,07 s; hạ xuống 16 kHz chỉ còn
      // 0,94 s — **cùng** 499 khung và **cùng** F0 (124,0 Hz).
      expect(kVieneuAnalysisSampleRate, 16000);
      expect(kVieneuAnalysisSampleRate, lessThan(kVieneuTargetSampleRate),
          reason: 'Đo F0 không cần 48 kHz; đo ở 48 kHz chỉ tốn CPU');
      final code = _codeOnly(
          _read('packages/in4up_stt/lib/tts/vieneu_sample_normalizer.dart'));
      expect(code.contains('kVieneuAnalysisSampleRate'), isTrue);
      // Khung/lag phải suy ra từ tốc độ PHÂN TÍCH.
      expect(code.contains('(kVieneuAnalysisSampleRate * 32) ~/ 1000'), isTrue);
      expect(code.contains('kVieneuAnalysisSampleRate ~/ 65'), isTrue);
    });

    test('I. F0 cho CÙNG kết quả khi vào bằng 48 kHz hay 16 kHz', () {
      // Bất biến quan trọng nhất của tối ưu ở H: hạ tốc độ KHÔNG đổi kết quả đo.
      final at48 = _synthVoicedSpeech(
        sampleRate: 48000, f0Hz: 133.0, durationSec: 2.0, amplitude: 0.3);
      final at16 = _synthVoicedSpeech(
        sampleRate: 16000, f0Hz: 133.0, durationSec: 2.0, amplitude: 0.3);
      final p48 = computeVieneuSpeakerProfile(at48, sampleRate: 48000);
      final p16 = computeVieneuSpeakerProfile(at16, sampleRate: 16000);
      expect(p48.medianPitchHz, closeTo(133.0, 6.0));
      expect(p16.medianPitchHz, closeTo(133.0, 6.0));
      expect(
        (p48.medianPitchHz - p16.medianPitchHz).abs(),
        lessThan(3.0),
        reason: 'Hai đường vào phải ra cùng F0 (sai khác < 3 Hz)',
      );
      expect((p48.voicedRatio - p16.voicedRatio).abs(), lessThan(0.15));
    });

    test('G. mọi độ dài DSP suy ra từ tốc độ đích (không ghim số mẫu)', () {
      final src = _read('packages/in4up_stt/lib/tts/vieneu_sample_normalizer.dart');
      final code = _codeOnly(src);
      // Các con số cũ chỉ đúng ở 16 kHz; ở 48 kHz chúng co lại 3 lần.
      for (final hardcoded in <String>[
        'const frameLen = 512;',
        'const hop = 256;',
        '= 160;',
        '= 320;',
      ]) {
        expect(code.contains(hardcoded), isFalse,
            reason: 'Ghim "$hardcoded" là ghim 16 kHz — sẽ sai ở 48 kHz');
      }
      expect(code.contains('msToVieneuSamples'), isTrue);
    });
  });
}

void registerVieneuVoiceFolderChecks() {
  group('TTS-001-VOICE-FOLDER — Error 1: WAV DSP & sample normalization', () {
    test('stereo 16 kHz WAV is downmixed to mono, upsampled to 48 kHz (codec rate), silence-trimmed, and peak-normalized to -3 dBFS', () {
      final left = _synthVoicedSpeech(
        sampleRate: 16000,
        f0Hz: 140.0,
        durationSec: 3.0,
        amplitude: 0.20,
        leadSilenceSec: 1.2,
        tailSilenceSec: 1.5,
      );
      final right = Float32List(left.length); // kênh phải im lặng => mono = 0.5 * left
      final wavBytes = _encodeStereoWav16(left, right, 16000);

      final analysis = analyzeVieneuSampleBytes(
        wavBytes,
        path: '/tmp/sample_16k_stereo.wav',
      );
      expect(analysis.isValidWav, isTrue);
      expect(analysis.originalSampleRate, 16000);
      expect(analysis.originalChannels, 2);
      expect(analysis.needsResample, isTrue);
      expect(analysis.issues, contains(VieneuSampleIssue.willResampleTo16k));
      expect(analysis.isTooShort, isFalse);
      // 3.0s tiếng nói + tối đa 0.1s đệm đầu + 0.1s đệm cuối = ~3.2s (đã cắt ~2.5s im lặng!).
      expect(analysis.trimmedDurationSeconds, closeTo(3.2, 0.15));

      final prepared = prepareVieneuVoiceSamplesFromAnalyses(<VieneuSampleAnalysis>[analysis]);
      // 48 kHz = đúng tốc độ codec tham chiếu của model (không phải 16 kHz).
      expect(prepared.sampleRate, kVieneuTargetSampleRate);
      expect(kVieneuTargetSampleRate, 48000);
      // -3.0 dBFS = 10^(-3/20) ≈ 0.707946
      expect(prepared.peakLinearAfterNorm, closeTo(0.707946, 0.005));

      final redecoded = decodeVieneuWavBytes(prepared.wavBytes);
      expect(redecoded, isNotNull);
      expect(redecoded!.sampleRate, 48000);
      expect(redecoded.channels, 1);
      expect(redecoded.bitsPerSample, 16);
    });

    test('prioritizes longer continuous speech over alphabetical filename order and caps at 8.0s', () {
      // `a_short.wav` đứng đầu bảng chữ cái nhưng chỉ có 1.2s nói (kèm 4s lặng).
      // `z_clean.wav` đứng cuối bảng chữ cái nhưng có 7.2s nói liên tục cùng người nói (135 Hz).
      final shortRaw = _synthVoicedSpeech(
        sampleRate: 16000,
        f0Hz: 135.0,
        durationSec: 1.2,
        amplitude: 0.18,
        leadSilenceSec: 2.0,
        tailSilenceSec: 2.0,
      );
      final longRaw = _synthVoicedSpeech(
        sampleRate: 16000,
        f0Hz: 138.0,
        durationSec: 7.2,
        amplitude: 0.22,
        leadSilenceSec: 0.5,
        tailSilenceSec: 0.5,
      );

      final aShort = analyzeVieneuSampleBytes(
        encodeWav16MonoFloat(shortRaw, 16000),
        path: '/tmp/a_short.wav',
      );
      final zClean = analyzeVieneuSampleBytes(
        encodeWav16MonoFloat(longRaw, 16000),
        path: '/tmp/z_clean.wav',
      );

      expect(aShort.isTooShort, isTrue);
      expect(aShort.issues, contains(VieneuSampleIssue.tooShort));

      final prepared = prepareVieneuVoiceSamplesFromAnalyses(
        <VieneuSampleAnalysis>[aShort, zClean],
      );
      expect(
        prepared.selectedFiles.first,
        'z_clean.wav',
        reason: 'Phải chọn đoạn nói liên tục dài hơn trước, không theo thứ tự ABC',
      );
      expect(prepared.usedDurationSeconds, lessThanOrEqualTo(kVieneuMaxReferenceSeconds));
      expect(prepared.usedDurationSeconds, greaterThan(7.3));
    });

    test('multi-speaker detection blocks automatic merging until 1 speaker cluster is chosen', () {
      final male = analyzeVieneuSampleBytes(
        encodeWav16MonoFloat(
          _synthVoicedSpeech(
            sampleRate: 16000,
            f0Hz: 110.0,
            durationSec: 3.5,
            amplitude: 0.25,
          ),
          16000,
        ),
        path: '/tmp/speaker_nam.wav',
      );
      final female = analyzeVieneuSampleBytes(
        encodeWav16MonoFloat(
          _synthVoicedSpeech(
            sampleRate: 16000,
            f0Hz: 225.0,
            durationSec: 3.5,
            amplitude: 0.25,
          ),
          16000,
        ),
        path: '/tmp/speaker_nu.wav',
      );

      final report = detectVieneuSpeakerClusters(<VieneuSampleAnalysis>[male, female]);
      expect(report.hasMultipleSpeakers, isTrue);
      expect(report.clusters.length, 2);

      expect(
        () => prepareVieneuVoiceSamplesFromAnalyses(<VieneuSampleAnalysis>[male, female]),
        throwsA(
          isA<VieneuSamplePrepException>().having(
            (e) => e.problem,
            'problem',
            VieneuSamplePrepProblem.multipleSpeakersDetected,
          ),
        ),
      );

      // Khi người dùng chọn cụm 0 (1 người nói), chuẩn hoá chạy thành công và chỉ lấy người đó.
      final chosen = prepareVieneuVoiceSamplesFromAnalyses(
        <VieneuSampleAnalysis>[male, female],
        allowedSamplePaths: report.clusters.first.samplePaths.toSet(),
      );
      expect(chosen.selectedFiles.length, 1);
    });

    test('rejects non-WAV extensions immediately and flags silent WAVs', () {
      final mp3 = analyzeVieneuSampleBytes(
        Uint8List.fromList(<int>[1, 2, 3, 4]),
        path: '/tmp/voice.mp3',
      );
      expect(mp3.isValidWav, isFalse);
      expect(mp3.issues, contains(VieneuSampleIssue.notWavExtension));

      final silentWav = analyzeVieneuSampleBytes(
        encodeWav16MonoFloat(Float32List(16000 * 3), 16000),
        path: '/tmp/silent.wav',
      );
      expect(silentWav.isValidWav, isTrue);
      expect(silentWav.usable, isFalse);
      expect(silentWav.issues, contains(VieneuSampleIssue.silentAudio));
    });
  });

  group('TTS-001-VOICE-FOLDER — Error 2: 1 VOICE = 1 FOLDER batch scanner', () {

    test('long normalized duplicate names get distinct bounded ids', () async {
      final temp = await Directory.systemTemp.createTemp('vieneu_name_collision_');
      try {
        final prefix = List.filled(64, 'x').join();
        for (final suffix in ['a', 'b']) {
          final dir = Directory(p.join(temp.path, '$prefix$suffix'));
          await dir.create();
          await File(p.join(dir.path, 'sample.wav')).writeAsBytes(
            encodeWav16MonoFloat(
              _synthVoicedSpeech(sampleRate: 16000, f0Hz: 130, durationSec: 1),
              16000,
            ),
          );
        }
        final voices = await scanVieneuVoiceSampleFolder(temp)
            .timeout(const Duration(seconds: 10));
        expect(voices.length, 2);
        expect(voices.map((v) => v.voiceId).toSet().length, 2);
        expect(voices.every((v) => v.voiceId.length <= 64), isTrue);
        expect(voices[1].voiceId, endsWith('_2'));
        expect(voices[0].wavPaths.single, isNot(voices[1].wavPaths.single));
      } finally {
        await temp.delete(recursive: true);
      }
    });

    test('scans each subfolder with WAV as 1 distinct voice and root WAVs as root voice', () async {
      final temp = await Directory.systemTemp.createTemp('vieneu_folder_batch_');
      try {
        // Root có 1 WAV + 1 file .txt bị bỏ qua => 1 giọng mang tên rootFolderName.
        await File(p.join(temp.path, 'root_take1.wav')).writeAsBytes(
          encodeWav16MonoFloat(
            _synthVoicedSpeech(sampleRate: 16000, f0Hz: 130.0, durationSec: 4.0),
            16000,
          ),
        );
        await File(p.join(temp.path, 'notes.txt')).writeAsString('ignore me');

        // Subfolder 1: 2 mẫu cùng người nói (48 kHz + 16 kHz) => 1 giọng "Cô_Mai"
        final sub1 = Directory(p.join(temp.path, 'Cô:Mai'));
        await sub1.create();
        await File(p.join(sub1.path, 's1.wav')).writeAsBytes(
          encodeWav16MonoFloat(
            _synthVoicedSpeech(sampleRate: 48000, f0Hz: 210.0, durationSec: 3.2),
            48000,
          ),
        );
        await File(p.join(sub1.path, 's2.wav')).writeAsBytes(
          encodeWav16MonoFloat(
            _synthVoicedSpeech(sampleRate: 16000, f0Hz: 214.0, durationSec: 3.0),
            16000,
          ),
        );

        // Subfolder 2: trộn 2 người nói khác nhau => cảnh báo multipleSpeakers, chưa cho tạo trước khi chọn.
        final sub2 = Directory(p.join(temp.path, 'MixedRoom'));
        await sub2.create();
        await File(p.join(sub2.path, 'a.wav')).writeAsBytes(
          encodeWav16MonoFloat(
            _synthVoicedSpeech(sampleRate: 16000, f0Hz: 105.0, durationSec: 3.0),
            16000,
          ),
        );
        await File(p.join(sub2.path, 'b.wav')).writeAsBytes(
          encodeWav16MonoFloat(
            _synthVoicedSpeech(sampleRate: 16000, f0Hz: 235.0, durationSec: 3.0),
            16000,
          ),
        );

        final found = await scanVieneuVoiceSampleFolder(
          temp,
          rootFolderName: 'Giọng Gốc',
        );
        expect(found.length, 3);
        expect(
          found.map((c) => c.voiceId).toList(),
          <String>['Giọng Gốc', 'Cô_Mai', 'MixedRoom'],
        );

        final rootVoice = found[0];
        expect(rootVoice.canCreate, isTrue);
        expect(rootVoice.warnings, contains(VieneuFolderVoiceWarning.ignoredNonWavFiles));

        final coMai = found[1];
        expect(coMai.sampleCount, 2);
        expect(coMai.canCreate, isTrue);
        expect(coMai.warnings, contains(VieneuFolderVoiceWarning.willResampleTo16k));
        expect(coMai.warnings, contains(VieneuFolderVoiceWarning.sanitizedName));

        final mixed = found[2];
        expect(mixed.hasMultipleSpeakers, isTrue);
        expect(mixed.canCreate, isFalse,
            reason: 'Có nhiều người nói thì bắt buộc chọn 1 người nói trước khi tạo');
        final resolvedMixed = mixed.copyWithCluster(0);
        expect(resolvedMixed.canCreate, isTrue);

        // Ghi chuẩn hoá ra thư mục đích: chỉ còn đúng 1 file WAV 48 kHz chuẩn hoá.
        final outSamplesDir = Directory(p.join(temp.path, '_out_samples'));
        final prepared = await prepareAndWriteVieneuVoiceSamples(
          samplePaths: coMai.wavPaths,
          targetSamplesDir: outSamplesDir,
        );
        expect(prepared.sampleRate, kVieneuTargetSampleRate);
        final writtenFiles = await outSamplesDir.list().toList();
        expect(writtenFiles.length, 1);
        expect(
          p.basename(writtenFiles.single.path),
          kVieneuNormalizedReferenceFileName,
        );
      } finally {
        await temp.delete(recursive: true);
      }
    });
  });

  group('TTS-001-VOICE-FOLDER — Error 3 & Rule #5: UI contracts + 8 locales', () {
    test('voice_clone_section wires live sanitize preview, sample player, split pickers, and sequential batch creation', () {
      final clone = _codeOnly(
        _read('lib/features/tts/widgets/voice_clone_section.dart'),
      );
      // Không khởi tạo TtsService() hay AudioPlayer() trong initState / field.
      expect(clone.contains('final AudioPlayer '), isFalse);
      expect(clone.contains('AudioPlayer? _samplePreviewPlayer;'), isTrue);
      expect(clone.contains('prepareAndWriteVieneuVoiceSamples('), isTrue);
      expect(clone.contains('scanVieneuVoiceSampleFolder('), isTrue);
      expect(clone.contains('_showFolderBatchPreviewSheet('), isTrue);
      expect(clone.contains('_runBatchVoiceCreation('), isTrue);
      expect(clone.contains('_buildVoiceNameHelper('), isTrue);
      expect(clone.contains('_buildInlineSampleWarnings('), isTrue);
      expect(clone.contains('_togglePlaySample('), isTrue);
      expect(clone.contains('SafModelFolderService.pickAndStage('), isTrue);
      // Phải bọc bottom sheet bằng SafeArea(top: false, ...) theo Luật Vàng #4.
      expect(clone.contains('SafeArea(\n              top: false,'), isTrue);
    });

    test('all new UI strings in vieneuVoiceFolderUiLabels have 8 non-empty locales without Vietnamese leak', () {
      const locales = <String>[
        'en',
        'hi',
        'zh',
        'zh_TW',
        'si',
        'my',
        'th',
        'ja',
      ];
      expect(vieneuVoiceFolderUiLabels, isNotEmpty);
      for (final entry in vieneuVoiceFolderUiLabels.entries) {
        for (final locale in locales) {
          final translated = entry.value[locale];
          expect(
            translated,
            isNotNull,
            reason: 'Thiếu locale [$locale] cho key: ${entry.key}',
          );
          expect(
            translated!.trim(),
            isNotEmpty,
            reason: 'Bản dịch rỗng [$locale] cho key: ${entry.key}',
          );
          expect(
            _viOnly.hasMatch(translated),
            isFalse,
            reason: 'Rò tiếng Việt ở [$locale]: ${entry.key} -> $translated',
          );
        }
        // Kiểm tra AppUITranslations.translate giải đúng cả ở T3 locale (ví dụ 'bn' -> English).
        //
        // ⚠️ SỬA 2026-12-10 (CI run #350): bản cũ thay `{value0}` -> 'Demo' RỒI mới
        // tra. Nhưng `priorityUiOverrides` được tra theo ĐÚNG key nguồn, mà key nguồn
        // chứa `{value0}` (11 key như vậy). Sau khi thay, chuỗi không còn là key ⇒
        // translate() trả lại nguyên chuỗi tiếng Việt ⇒ test đỏ, trong khi bản dịch
        // 'en' hoàn toàn đúng. Đây là test hỏng, không phải bản dịch hỏng.
        //
        // Cách đúng: tra bằng KEY GỐC (đúng đường đi thật của app — app tra key gốc
        // rồi mới nội suy giá trị), và chỉ thay placeholder trên KẾT QUẢ trả về.
        final bnText = AppUITranslations.translate(entry.key, 'bn')
            .replaceAll('{value0}', 'Demo')
            .replaceAll('{value1}', '3')
            .replaceAll('{value2}', '5.4');
        expect(
          _viOnly.hasMatch(bnText),
          isFalse,
          reason: 'Fallback T3 (bn) còn tiếng Việt cho: ${entry.key} -> $bnText',
        );
      }
    });
  });
}

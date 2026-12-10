// packages/in4up_stt/lib/tts/vieneu_sample_normalizer.dart
//
// TTS-001-VOICE-FOLDER — Chuẩn hoá mẫu WAV và quét thư mục tạo giọng hàng loạt
// cho VieNeu-TTS v3 Turbo (thuần Dart, không plugin, không isolate).
//
// Tại sao cần chuẩn hoá trước khi gọi `vieneu_tts_clone_voice`:
//   1. Ở `VieNeu-TTS v3 Turbo` (`audio.cpp` v0.9.4 / f7ac446), `has_speaker_encoder = false`
//      — giọng clone không có `speaker.emb.txt` nên nhận diện giọng nói và nhịp điệu
//      phụ thuộc 100% vào `ref_codes.txt` (mã hoá bởi `MossAudioTokenizer` 48 kHz,
//      16 codebooks, 3840 mẫu/frame = 80 ms/frame, trần cứng `kMaxReferenceSeconds = 8.0 s`
//      = 100 frame).
//   2. Bản cũ copy nguyên file WAV vào `<voiceId>/samples/` theo thứ tự bảng chữ cái:
//      - Khoảng lặng đầu/cuối (tiếng bấm nút ghi âm, tiếng thở/phòng) chiếm mất trần 8 giây.
//      - File khác sample rate với file đầu tiên bị native bỏ qua im lặng.
//      - Biên độ quá nhỏ hoặc lệch nhau giữa các mẫu làm lệch phân bố mã RVQ.
//      - Thư mục trộn nhiều người nói bị ghép chung thành một giọng méo.
//
// Thông số chuẩn hoá cố định:
//   - Đầu ra chuẩn: WAV PCM 16-bit little-endian, mono (1 kênh), 16000 Hz.
//   - Cắt khoảng lặng đầu/cuối mỗi file: ngưỡng RMS -45 dBFS, cửa sổ 20 ms
//     (320 mẫu @ 16 kHz), giữ đệm 100 ms (1600 mẫu) ở mỗi đầu.
//   - Xếp hạng & ghép tối đa 8.0 s (`kVieneuMaxReferenceSeconds`, 128000 mẫu @ 16 kHz):
//     ưu tiên đoạn có tiếng nói liên tục dài nhất, không để khoảng lặng chiếm chỗ.
//   - Chuẩn hoá biên độ đỉnh (peak normalize) một lần trên toàn bộ buffer đã ghép
//     về -3.0 dBFS (`0.70794578`).
//   - Phát hiện đa người nói (>= 2 file có tiếng nói): so sánh cao độ cơ bản F0
//     (autocorrelation trên khung hữu thanh 65..400 Hz) + tỷ lệ vượt ngưỡng không
//     (ZCR / độ sáng phổ) + mức năng lượng nói trung bình; tách cụm khi độ lệch vượt ngưỡng.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'vieneu_tts_core.dart' show encodeWav16MonoFloat;
import 'vieneu_tts_paths.dart';

/// Tần số lấy mẫu chuẩn đầu vào cho luồng tạo giọng (khớp cấu hình ghi âm app).
const int kVieneuTargetSampleRate = 16000;

/// Số kênh chuẩn (mono).
const int kVieneuTargetChannels = 1;

/// Độ sâu bit chuẩn (PCM 16-bit signed LE).
const int kVieneuTargetBitsPerSample = 16;

/// Trần cứng thời lượng mẫu tham chiếu của VieNeu / audio.cpp (`8.0` giây).
const double kVieneuMaxReferenceSeconds = 8.0;

/// Thời lượng tiếng nói tối thiểu khuyến nghị trước khi cảnh báo mẫu quá ngắn (`2.0` giây).
const double kVieneuMinRecommendedSeconds = 2.0;

/// Thời lượng thu âm thô tối đa mỗi lần bấm thu (đủ để cắt khoảng lặng còn 6–10s sạch).
const int kVieneuMaxRawRecordSeconds = 15;

/// Ngưỡng RMS cắt khoảng lặng đầu/cuối (`-45.0` dBFS ≈ `0.0056234`).
const double kVieneuSilenceThresholdDbfs = -45.0;

/// Cửa sổ đo RMS cắt khoảng lặng (`20` ms = 320 mẫu @ 16 kHz).
const int kVieneuSilenceWindowMs = 20;

/// Đệm giữ lại ở đầu và cuối mỗi đoạn nói sau khi cắt khoảng lặng (`100` ms = 1600 mẫu @ 16 kHz).
const int kVieneuSilencePadMs = 100;

/// Mức đỉnh mục tiêu khi chuẩn hoá toàn bộ buffer tham chiếu (`-3.0` dBFS ≈ `0.707946`).
const double kVieneuPeakNormalizeDbfs = -3.0;

/// Tên file WAV tham chiếu duy nhất đã chuẩn hoá ghi vào `<voiceId>/samples/`.
const String kVieneuNormalizedReferenceFileName = 'reference_16k_mono.wav';

final double _kSilenceLinearRms =
    math.pow(10.0, kVieneuSilenceThresholdDbfs / 20.0).toDouble();
final double _kTargetPeakLinear =
    math.pow(10.0, kVieneuPeakNormalizeDbfs / 20.0).toDouble();

/// Lý do một file mẫu không hợp lệ hoặc cần lưu ý trên UI.
enum VieneuSampleIssue {
  /// Đuôi file không phải `.wav` — từ chối ngay khi chọn.
  notWavExtension,

  /// File rỗng, hỏng header RIFF/WAVE, hoặc codec nén không hỗ trợ.
  corruptOrUnsupportedWav,

  /// Không có tín hiệu tiếng nói (toàn im lặng dưới -45 dBFS).
  silentAudio,

  /// Thời lượng tiếng nói sau cắt khoảng lặng < 2.0 giây (cảnh báo mẫu quá ngắn).
  tooShort,

  /// Tần số lấy mẫu gốc khác 16 kHz (chấp nhận và báo sẽ tự chuyển về 16 kHz).
  willResampleTo16k,
}

/// Thông tin giải mã thô từ một file WAV.
class DecodedVieneuWav {
  const DecodedVieneuWav({
    required this.monoSamples,
    required this.sampleRate,
    required this.channels,
    required this.bitsPerSample,
    required this.isFloat,
  });

  /// Mẫu mono chuẩn hoá trong khoảng [-1.0, 1.0] ở [sampleRate] gốc.
  final Float32List monoSamples;
  final int sampleRate;
  final int channels;
  final int bitsPerSample;
  final bool isFloat;

  double get durationSeconds =>
      sampleRate > 0 ? monoSamples.length / sampleRate : 0.0;
}

/// Đặc trưng âm học gọn nhẹ của một người nói trên mẫu đã về 16 kHz.
class VieneuSpeakerProfile {
  const VieneuSpeakerProfile({
    required this.medianPitchHz,
    required this.voicedRatio,
    required this.meanZcr,
    required this.speechRmsDbfs,
  });

  /// Cao độ cơ bản trung vị (Hz) trên các khung hữu thanh (0 nếu không bắt được F0).
  final double medianPitchHz;

  /// Tỷ lệ khung hữu thanh trong vùng có tiếng nói [0..1].
  final double voicedRatio;

  /// Tỷ lệ đổi dấu trung bình trên khung nói [0..1] (đại diện độ sáng/trầm phổ).
  final double meanZcr;

  /// Năng lượng nói trung bình (dBFS) trước chuẩn hoá đỉnh.
  final double speechRmsDbfs;

  /// Độ lệch tương đối giữa hai mẫu; > 1.0 nghĩa là khả năng cao khác người nói.
  double divergenceFrom(VieneuSpeakerProfile other) {
    var score = 0.0;
    final bothVoiced = medianPitchHz >= 65.0 &&
        other.medianPitchHz >= 65.0 &&
        voicedRatio >= 0.15 &&
        other.voicedRatio >= 0.15;
    if (bothVoiced) {
      // Lệch >= 5.5 bán cung (~37% tần số F0, ví dụ nam 120 Hz vs nữ 210 Hz,
      // hoặc hai người nói có tầm giọng tách biệt) => vượt ngưỡng 1.0.
      final semitones =
          (12.0 * (math.log(medianPitchHz / other.medianPitchHz) / math.ln2))
              .abs();
      score = math.max(score, semitones / 5.5);
    }
    final zcrDiff = (meanZcr - other.meanZcr).abs();
    final energyDiffDb = (speechRmsDbfs - other.speechRmsDbfs).abs();
    // Kết hợp lệch phổ (ZCR) + lệch mức năng lượng thu âm lớn (> 14 dB)
    // hoặc chênh lệch ZCR rất mạnh (> 0.12).
    if (!bothVoiced) {
      score = math.max(score, zcrDiff / 0.11);
    } else {
      score = math.max(score, (zcrDiff / 0.16) * 0.7 + (energyDiffDb / 22.0) * 0.4);
    }
    if (energyDiffDb >= 16.0 && zcrDiff >= 0.06) {
      score = math.max(score, (energyDiffDb / 16.0) * 0.65 + (zcrDiff / 0.08) * 0.45);
    }
    return score;
  }
}

/// Phân tích chi tiết một file WAV mẫu sau khi chuyển về 16 kHz mono và cắt lặng.
class VieneuSampleAnalysis {
  const VieneuSampleAnalysis({
    required this.path,
    required this.fileName,
    required this.byteLength,
    required this.isValidWav,
    this.originalSampleRate = 0,
    this.originalChannels = 0,
    this.originalBitsPerSample = 0,
    this.rawDurationSeconds = 0.0,
    this.trimmedDurationSeconds = 0.0,
    this.continuousSpeechSeconds = 0.0,
    this.activeSpeechSeconds = 0.0,
    required this.trimmed16kMono,
    this.speakerProfile,
    this.issues = const <VieneuSampleIssue>[],
    this.errorDetail,
  });

  final String path;
  final String fileName;
  final int byteLength;
  final bool isValidWav;
  final int originalSampleRate;
  final int originalChannels;
  final int originalBitsPerSample;
  final double rawDurationSeconds;
  final double trimmedDurationSeconds;

  /// Độ dài chuỗi tiếng nói liên tục dài nhất trong mẫu (giây) — dùng để ưu tiên.
  final double continuousSpeechSeconds;

  /// Tổng thời lượng các cửa sổ có tiếng nói thực sự (không tính khoảng nghỉ giữa câu).
  final double activeSpeechSeconds;

  /// Dữ liệu 16 kHz mono sau cắt khoảng lặng đầu/cuối (chưa peak-normalize).
  final Float32List trimmed16kMono;

  final VieneuSpeakerProfile? speakerProfile;
  final List<VieneuSampleIssue> issues;
  final String? errorDetail;

  bool get usable => isValidWav && trimmed16kMono.isNotEmpty;
  bool get needsResample =>
      usable && originalSampleRate != kVieneuTargetSampleRate;
  bool get isTooShort =>
      usable && activeSpeechSeconds < kVieneuMinRecommendedSeconds;
}

/// Một cụm mẫu được nhận diện là cùng một người nói.
class VieneuSpeakerCluster {
  const VieneuSpeakerCluster({
    required this.clusterIndex,
    required this.samplePaths,
    required this.sampleNames,
    required this.usableSeconds,
    required this.medianPitchHz,
  });

  final int clusterIndex;
  final List<String> samplePaths;
  final List<String> sampleNames;
  final double usableSeconds;
  final double medianPitchHz;
}

/// Kết quả kiểm tra đa người nói trên tập mẫu của một giọng.
class VieneuMultiSpeakerReport {
  const VieneuMultiSpeakerReport({
    required this.clusters,
    required this.maxDivergence,
  });

  final List<VieneuSpeakerCluster> clusters;
  final double maxDivergence;

  bool get hasMultipleSpeakers => clusters.length > 1;
}

/// Kết quả chuẩn hoá & ghép mẫu cho MỘT giọng trước khi đưa xuống native.
class PreparedVieneuVoiceSamples {
  const PreparedVieneuVoiceSamples({
    required this.wavBytes,
    required this.sampleRate,
    required this.totalSamples,
    required this.usedDurationSeconds,
    required this.activeSpeechSeconds,
    required this.peakLinearBeforeNorm,
    required this.peakLinearAfterNorm,
    required this.selectedFiles,
    required this.analyses,
    required this.speakerReport,
  });

  /// File WAV hoàn chỉnh (16 kHz, mono, PCM 16-bit LE) để ghi vào `samples/`.
  final Uint8List wavBytes;
  final int sampleRate;
  final int totalSamples;
  final double usedDurationSeconds;
  final double activeSpeechSeconds;
  final double peakLinearBeforeNorm;
  final double peakLinearAfterNorm;

  /// Danh sách tên file đã thực sự đóng góp vào 8 giây tham chiếu (theo thứ tự ưu tiên).
  final List<String> selectedFiles;

  /// Kết quả phân tích từng file đầu vào.
  final List<VieneuSampleAnalysis> analyses;

  /// Báo cáo phân cụm người nói.
  final VieneuMultiSpeakerReport speakerReport;

  bool get isTooShort => activeSpeechSeconds < kVieneuMinRecommendedSeconds;
  bool get anyResampled => analyses.any((a) => a.needsResample);
}

/// Lỗi có cấu trúc khi không thể chuẩn hoá mẫu giọng.
enum VieneuSamplePrepProblem {
  noValidWav,
  allSilent,
  multipleSpeakersDetected,
}

class VieneuSamplePrepException implements Exception {
  const VieneuSamplePrepException(
    this.problem, {
    this.speakerReport,
    this.detail,
  });

  final VieneuSamplePrepProblem problem;
  final VieneuMultiSpeakerReport? speakerReport;
  final String? detail;

  @override
  String toString() =>
      'VieneuSamplePrepException(${problem.name}${detail == null ? '' : ': $detail'})';
}

// ═══════════════════════════════════════════════════════════════════════════
// GIẢI MÃ WAV & DSP THUẦN DART
// ═══════════════════════════════════════════════════════════════════════════

/// Giải mã bytes WAV (PCM 8/16/24/32-bit hoặc IEEE float 32/64-bit, N kênh)
/// sang mono float32 [-1.0, 1.0]. Trả `null` nếu không phải WAV hợp lệ.
DecodedVieneuWav? decodeVieneuWavBytes(Uint8List bytes) {
  if (bytes.length < 44) return null;
  final bd = ByteData.sublistView(bytes);
  if (_fourCc(bytes, 0) != 'RIFF' || _fourCc(bytes, 8) != 'WAVE') {
    return null;
  }

  int format = 0;
  int channels = 0;
  int sampleRate = 0;
  int bitsPerSample = 0;
  int dataOffset = -1;
  int dataLength = 0;
  var haveFmt = false;

  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final chunkId = _fourCc(bytes, offset);
    final chunkSize = bd.getUint32(offset + 4, Endian.little);
    final payloadStart = offset + 8;
    if (chunkId == 'fmt ') {
      if (chunkSize < 16 || payloadStart + 16 > bytes.length) return null;
      format = bd.getUint16(payloadStart, Endian.little);
      channels = bd.getUint16(payloadStart + 2, Endian.little);
      sampleRate = bd.getUint32(payloadStart + 4, Endian.little);
      bitsPerSample = bd.getUint16(payloadStart + 14, Endian.little);
      // WAVE_FORMAT_EXTENSIBLE (0xFFFE): subformat nằm ở byte 24..25 của fmt.
      if (format == 0xFFFE &&
          chunkSize >= 26 &&
          payloadStart + 26 <= bytes.length) {
        format = bd.getUint16(payloadStart + 24, Endian.little);
      }
      haveFmt = true;
    } else if (chunkId == 'data') {
      dataOffset = payloadStart;
      final available = bytes.length - payloadStart;
      dataLength = chunkSize <= available ? chunkSize : available;
      break;
    }
    final padded = chunkSize + (chunkSize.isOdd ? 1 : 0);
    if (padded < 0 || payloadStart + padded > bytes.length) {
      if (chunkId != 'data') break;
    }
    offset = payloadStart + padded;
  }

  if (!haveFmt ||
      dataOffset < 0 ||
      dataLength <= 0 ||
      channels <= 0 ||
      sampleRate <= 0 ||
      bitsPerSample <= 0) {
    return null;
  }

  final isPcm = format == 1;
  final isFloat = format == 3;
  if (!isPcm && !isFloat) return null;
  final bytesPerSample = bitsPerSample ~/ 8;
  if (isPcm &&
      bytesPerSample != 1 &&
      bytesPerSample != 2 &&
      bytesPerSample != 3 &&
      bytesPerSample != 4) {
    return null;
  }
  if (isFloat && bytesPerSample != 4 && bytesPerSample != 8) {
    return null;
  }

  final frameBytes = bytesPerSample * channels;
  final totalFrames = dataLength ~/ frameBytes;
  if (totalFrames <= 0) return null;

  final out = Float32List(totalFrames);
  final invChannels = 1.0 / channels;

  for (var frame = 0; frame < totalFrames; frame++) {
    var sum = 0.0;
    final frameBase = dataOffset + frame * frameBytes;
    for (var ch = 0; ch < channels; ch++) {
      final pos = frameBase + ch * bytesPerSample;
      double v;
      if (isFloat) {
        v = bytesPerSample == 4
            ? bd.getFloat32(pos, Endian.little)
            : bd.getFloat64(pos, Endian.little);
        if (!v.isFinite) v = 0.0;
      } else if (bytesPerSample == 1) {
        v = (bytes[pos] - 128) / 128.0;
      } else if (bytesPerSample == 2) {
        v = bd.getInt16(pos, Endian.little) / 32768.0;
      } else if (bytesPerSample == 3) {
        var i24 = bytes[pos] | (bytes[pos + 1] << 8) | (bytes[pos + 2] << 16);
        if ((i24 & 0x800000) != 0) i24 |= ~0xFFFFFF;
        v = i24 / 8388608.0;
      } else {
        v = bd.getInt32(pos, Endian.little) / 2147483648.0;
      }
      sum += v;
    }
    out[frame] = (sum * invChannels).clamp(-1.0, 1.0).toDouble();
  }

  return DecodedVieneuWav(
    monoSamples: out,
    sampleRate: sampleRate,
    channels: channels,
    bitsPerSample: bitsPerSample,
    isFloat: isFloat,
  );
}

String _fourCc(Uint8List bytes, int offset) =>
    String.fromCharCodes(bytes.sublist(offset, offset + 4));

/// Đổi tần số lấy mẫu mono bằng bộ lọc sinc cửa sổ Hann chống răng cưa
/// (windowed-sinc anti-aliasing, cùng nguyên lý với `resampling.cpp` của audio.cpp).
Float32List resampleMonoWindowedSinc(
  Float32List input, {
  required int fromRate,
  required int toRate,
  int halfTaps = 16,
}) {
  if (input.isEmpty || fromRate <= 0 || toRate <= 0) return Float32List(0);
  if (fromRate == toRate) return Float32List.fromList(input);

  final ratio = toRate / fromRate;
  final outLength = math.max(1, (input.length * ratio).round());
  final out = Float32List(outLength);

  // Khi hạ tần số (vd 48 kHz -> 16 kHz), hạ tần số cắt `cutoff` theo `ratio`
  // và mở rộng bề rộng bộ lọc `filterScale = 1 / cutoff` để khử aliasing.
  final cutoff = math.min(1.0, ratio);
  final filterScale = 1.0 / cutoff;
  final support = (halfTaps * filterScale).ceil();
  final inLen = input.length;

  for (var i = 0; i < outLength; i++) {
    final srcCenter = (i + 0.5) / ratio - 0.5;
    final left = (srcCenter - support).floor();
    final right = (srcCenter + support).ceil();
    var acc = 0.0;
    var weightSum = 0.0;

    for (var j = left; j <= right; j++) {
      final delta = (srcCenter - j) * cutoff;
      final absDelta = delta.abs();
      if (absDelta >= halfTaps) continue;

      final double sinc;
      if (absDelta < 1e-7) {
        sinc = 1.0;
      } else {
        final piX = math.pi * delta;
        sinc = math.sin(piX) / piX;
      }
      // Cửa sổ Hann trên miền [-halfTaps, +halfTaps].
      final window = 0.5 * (1.0 + math.cos(math.pi * delta / halfTaps));
      final w = sinc * window;
      final clampedIdx = j < 0 ? 0 : (j >= inLen ? inLen - 1 : j);
      acc += input[clampedIdx] * w;
      weightSum += w;
    }

    final sample = weightSum.abs() > 1e-9 ? acc / weightSum : 0.0;
    out[i] = sample.clamp(-1.0, 1.0).toDouble();
  }
  return out;
}

class _SpeechTrimResult {
  const _SpeechTrimResult({
    required this.trimmed,
    required this.longestContinuousSamples,
    required this.activeSpeechSamples,
  });

  final Float32List trimmed;
  final int longestContinuousSamples;
  final int activeSpeechSamples;
}

/// Cắt khoảng lặng đầu/cuối theo cửa sổ RMS 20 ms ngưỡng -45 dBFS, giữ đệm 100 ms,
/// đồng thời nén các khoảng nghỉ nội bộ dài (> 260 ms) xuống còn 160 ms để
/// khoảng lặng giữa câu KHÔNG chiếm chỗ của tiếng nói trong trần 8 giây.
_SpeechTrimResult _trimAndCompactSilence16k(Float32List samples) {
  if (samples.isEmpty) {
    return _SpeechTrimResult(
      trimmed: Float32List(0),
      longestContinuousSamples: 0,
      activeSpeechSamples: 0,
    );
  }

  const windowSamples =
      (kVieneuTargetSampleRate * kVieneuSilenceWindowMs) ~/ 1000; // 320
  const padSamples =
      (kVieneuTargetSampleRate * kVieneuSilencePadMs) ~/ 1000; // 1600
  // Cho phép khoảng nghỉ tự nhiên tối đa 8 cửa sổ (160 ms) khi nối chuỗi liên tục.
  const maxNaturalPauseWindows = 8;

  final numWindows = (samples.length + windowSamples - 1) ~/ windowSamples;
  final active = List<bool>.filled(numWindows, false);

  for (var w = 0; w < numWindows; w++) {
    final start = w * windowSamples;
    final end = math.min(samples.length, start + windowSamples);
    var sumSq = 0.0;
    for (var i = start; i < end; i++) {
      final s = samples[i];
      sumSq += s * s;
    }
    final rms = math.sqrt(sumSq / (end - start));
    active[w] = rms >= _kSilenceLinearRms;
  }

  var firstActive = -1;
  var lastActive = -1;
  var activeCount = 0;
  for (var w = 0; w < numWindows; w++) {
    if (active[w]) {
      if (firstActive < 0) firstActive = w;
      lastActive = w;
      activeCount++;
    }
  }

  if (firstActive < 0) {
    return _SpeechTrimResult(
      trimmed: Float32List(0),
      longestContinuousSamples: 0,
      activeSpeechSamples: 0,
    );
  }

  // Tính chuỗi nói liên tục dài nhất (cho phép nghỉ ngắn <= 160 ms giữa các từ).
  var longestRunWindows = 0;
  var currentRunWindows = 0;
  var silentGap = 0;
  for (var w = firstActive; w <= lastActive; w++) {
    if (active[w]) {
      currentRunWindows += silentGap + 1;
      silentGap = 0;
      if (currentRunWindows > longestRunWindows) {
        longestRunWindows = currentRunWindows;
      }
    } else {
      silentGap++;
      if (silentGap > maxNaturalPauseWindows) {
        currentRunWindows = 0;
        silentGap = 0;
      }
    }
  }

  // Cắt đầu/cuối với đệm 100 ms (1600 mẫu) mỗi bên.
  final rawStart = math.max(0, firstActive * windowSamples - padSamples);
  final rawEnd =
      math.min(samples.length, (lastActive + 1) * windowSamples + padSamples);

  // Nén các khoảng im lặng giữa câu dài hơn 12 cửa sổ (240 ms) xuống còn 8 cửa sổ
  // (160 ms) để giữ nhịp thở tự nhiên nhưng không lãng phí ngân sách 8.0 s.
  final keptChunks = <int>[];
  const maxInternalSilentWindows = 8; // 160 ms
  final startWin = rawStart ~/ windowSamples;
  final endWin = (rawEnd + windowSamples - 1) ~/ windowSamples;

  var consecutiveSilent = 0;
  for (var w = startWin; w < endWin && w < numWindows; w++) {
    final isEdgePad = w < firstActive || w > lastActive;
    if (active[w] || isEdgePad) {
      consecutiveSilent = 0;
      keptChunks.add(w);
    } else {
      consecutiveSilent++;
      if (consecutiveSilent <= maxInternalSilentWindows) {
        keptChunks.add(w);
      }
    }
  }

  // Ghép mượt các cửa sổ đã giữ lại.
  final outSamples = <double>[];
  for (var idx = 0; idx < keptChunks.length; idx++) {
    final w = keptChunks[idx];
    final segStart = math.max(rawStart, w * windowSamples);
    final segEnd = math.min(rawEnd, (w + 1) * windowSamples);
    for (var i = segStart; i < segEnd; i++) {
      outSamples.add(samples[i]);
    }
  }

  return _SpeechTrimResult(
    trimmed: Float32List.fromList(outSamples),
    longestContinuousSamples:
        math.min(outSamples.length, longestRunWindows * windowSamples),
    activeSpeechSamples: activeCount * windowSamples,
  );
}

/// Trích đặc trưng người nói (F0 trung vị + tỷ lệ hữu thanh + ZCR + năng lượng dBFS)
/// trên mẫu 16 kHz mono đã cắt khoảng lặng.
VieneuSpeakerProfile computeVieneuSpeakerProfile(Float32List samples16k) {
  if (samples16k.isEmpty) {
    return const VieneuSpeakerProfile(
      medianPitchHz: 0,
      voicedRatio: 0,
      meanZcr: 0,
      speechRmsDbfs: -96.0,
    );
  }

  // Khung 32 ms (512 mẫu @ 16 kHz), bước nhảy 16 ms (256 mẫu).
  const frameLen = 512;
  const hop = 256;
  // Dải F0 giọng người: 65 Hz (lag 246) .. 400 Hz (lag 40).
  const minLag = kVieneuTargetSampleRate ~/ 400; // 40
  const maxLag = kVieneuTargetSampleRate ~/ 65; // 246

  final pitches = <double>[];
  var speechFrames = 0;
  var zcrAccum = 0.0;
  var energySumSq = 0.0;
  var energySamples = 0;

  if (samples16k.length < frameLen) {
    for (var i = 0; i < samples16k.length; i++) {
      energySumSq += samples16k[i] * samples16k[i];
    }
    final rms = math.sqrt(energySumSq / samples16k.length);
    final dbfs = rms > 1e-9 ? 20.0 * (math.log(rms) / math.ln10) : -96.0;
    return VieneuSpeakerProfile(
      medianPitchHz: 0,
      voicedRatio: 0,
      meanZcr: 0,
      speechRmsDbfs: dbfs,
    );
  }

  for (var start = 0; start + frameLen <= samples16k.length; start += hop) {
    var mean = 0.0;
    for (var i = 0; i < frameLen; i++) {
      mean += samples16k[start + i];
    }
    mean /= frameLen;

    var r0 = 0.0;
    var zeroCrossings = 0;
    var prev = samples16k[start] - mean;
    for (var i = 0; i < frameLen; i++) {
      final v = samples16k[start + i] - mean;
      r0 += v * v;
      if (i > 0 && ((v >= 0 && prev < 0) || (v < 0 && prev >= 0))) {
        zeroCrossings++;
      }
      prev = v;
    }
    final rms = math.sqrt(r0 / frameLen);
    if (rms < _kSilenceLinearRms * 1.35) continue;

    speechFrames++;
    zcrAccum += zeroCrossings / (frameLen - 1);
    energySumSq += r0;
    energySamples += frameLen;

    // Autocorrelation chuẩn hoá để tìm chu kỳ cơ bản F0.
    //
    // ⚠️ BẪY QUÃNG TÁM (octave error) — ĐO ĐƯỢC 2026-12-10: cách cũ chọn lag có
    // `corr` CAO NHẤT trong toàn dải, nên với giọng cao (F0 = 225 Hz, chu kỳ 71
    // mẫu) nó chọn nhầm lag 142 = 2×71 (một chu kỳ đôi cũng tương quan gần bằng
    // một chu kỳ đơn). Kết quả: F0 đọc ra 112.7 Hz — đúng một quãng tám dưới.
    // Hậu quả thật: phát hiện "nhiều người nói" KHÔNG bật khi một nam (110 Hz) và
    // một nữ (225 Hz) cùng thư mục, vì cả hai bị đọc thành ~110 Hz ⇒ hệ thống gộp
    // hai người khác nhau vào một giọng. Đó đúng là lỗi mà TTS-001 phải chặn.
    //
    // Luật sửa: quét cả dải trước, rồi lấy lag NHỎ NHẤT có `corr` đạt 95% mức cao
    // nhất. Chu kỳ thật luôn là bội số nhỏ nhất; lag lớn hơn chỉ là bội số của nó.
    final corrByLag = <int, double>{};
    for (var lag = minLag; lag <= maxLag; lag += 2) {
      var sum = 0.0;
      var e1 = 0.0;
      var e2 = 0.0;
      final limit = frameLen - lag;
      for (var i = 0; i < limit; i++) {
        final a = samples16k[start + i] - mean;
        final b = samples16k[start + i + lag] - mean;
        sum += a * b;
        e1 += a * a;
        e2 += b * b;
      }
      final denom = math.sqrt(e1 * e2);
      corrByLag[lag] = denom > 1e-9 ? sum / denom : 0.0;
    }

    var bestLag = 0;
    var bestCorr = 0.0;
    if (corrByLag.isNotEmpty) {
      final maxCorr = corrByLag.values.reduce(math.max);
      final nguong = maxCorr * 0.95;
      for (final entry in corrByLag.entries) {
        if (entry.value >= nguong) {
          bestLag = entry.key; // entries đi từ lag nhỏ đến lớn ⇒ lần đầu là nhỏ nhất
          bestCorr = entry.value;
          break;
        }
      }
      bestCorr = corrByLag[bestLag] ?? 0.0;
    }

    // Tinh chỉnh từng mẫu quanh bestLag.
    if (bestLag > minLag && bestLag < maxLag) {
      for (final candidate in <int>[bestLag - 1, bestLag + 1]) {
        var sum = 0.0;
        var e1 = 0.0;
        var e2 = 0.0;
        final limit = frameLen - candidate;
        for (var i = 0; i < limit; i++) {
          final a = samples16k[start + i] - mean;
          final b = samples16k[start + i + candidate] - mean;
          sum += a * b;
          e1 += a * a;
          e2 += b * b;
        }
        final denom = math.sqrt(e1 * e2);
        final corr = denom > 1e-9 ? sum / denom : 0.0;
        if (corr > bestCorr) {
          bestCorr = corr;
          bestLag = candidate;
        }
      }
    }

    if (bestCorr >= 0.45 && bestLag >= minLag) {
      pitches.add(kVieneuTargetSampleRate / bestLag);
    }
  }

  pitches.sort();
  final medianPitch = pitches.isEmpty
      ? 0.0
      : (pitches.length.isOdd
          ? pitches[pitches.length ~/ 2]
          : 0.5 *
              (pitches[pitches.length ~/ 2 - 1] +
                  pitches[pitches.length ~/ 2]));
  final voicedRatio = speechFrames > 0 ? pitches.length / speechFrames : 0.0;
  final meanZcr = speechFrames > 0 ? zcrAccum / speechFrames : 0.0;
  final speechRms =
      energySamples > 0 ? math.sqrt(energySumSq / energySamples) : 0.0;
  final dbfs =
      speechRms > 1e-9 ? 20.0 * (math.log(speechRms) / math.ln10) : -96.0;

  return VieneuSpeakerProfile(
    medianPitchHz: medianPitch,
    voicedRatio: voicedRatio,
    meanZcr: meanZcr,
    speechRmsDbfs: dbfs,
  );
}

/// Phân tích một file mẫu trên đĩa (hoặc từ bytes đã đọc).
Future<VieneuSampleAnalysis> analyzeVieneuSampleFile(String filePath) async {
  final fileName = p.basename(filePath);
  if (!isVieneuVoiceSampleFile(filePath)) {
    return VieneuSampleAnalysis(
      path: filePath,
      fileName: fileName,
      byteLength: 0,
      isValidWav: false,
      trimmed16kMono: Float32List(0),
      issues: const <VieneuSampleIssue>[VieneuSampleIssue.notWavExtension],
    );
  }

  final file = File(filePath);
  if (!await file.exists()) {
    return VieneuSampleAnalysis(
      path: filePath,
      fileName: fileName,
      byteLength: 0,
      isValidWav: false,
      trimmed16kMono: Float32List(0),
      issues: const <VieneuSampleIssue>[
        VieneuSampleIssue.corruptOrUnsupportedWav,
      ],
      errorDetail: 'File does not exist',
    );
  }

  final Uint8List bytes;
  try {
    bytes = await file.readAsBytes();
  } catch (e) {
    return VieneuSampleAnalysis(
      path: filePath,
      fileName: fileName,
      byteLength: 0,
      isValidWav: false,
      trimmed16kMono: Float32List(0),
      issues: const <VieneuSampleIssue>[
        VieneuSampleIssue.corruptOrUnsupportedWav,
      ],
      errorDetail: e.toString(),
    );
  }

  return analyzeVieneuSampleBytes(
    bytes,
    path: filePath,
    fileName: fileName,
  );
}

/// Phân tích trực tiếp từ bộ nhớ (dùng cho cả file thật và unit test nhanh).
VieneuSampleAnalysis analyzeVieneuSampleBytes(
  Uint8List bytes, {
  required String path,
  String? fileName,
}) {
  final name = fileName ?? p.basename(path);
  if (!isVieneuVoiceSampleFile(path)) {
    return VieneuSampleAnalysis(
      path: path,
      fileName: name,
      byteLength: bytes.length,
      isValidWav: false,
      trimmed16kMono: Float32List(0),
      issues: const <VieneuSampleIssue>[VieneuSampleIssue.notWavExtension],
    );
  }

  final decoded = decodeVieneuWavBytes(bytes);
  if (decoded == null) {
    return VieneuSampleAnalysis(
      path: path,
      fileName: name,
      byteLength: bytes.length,
      isValidWav: false,
      trimmed16kMono: Float32List(0),
      issues: const <VieneuSampleIssue>[
        VieneuSampleIssue.corruptOrUnsupportedWav,
      ],
    );
  }

  final resampled = decoded.sampleRate == kVieneuTargetSampleRate
      ? decoded.monoSamples
      : resampleMonoWindowedSinc(
          decoded.monoSamples,
          fromRate: decoded.sampleRate,
          toRate: kVieneuTargetSampleRate,
        );

  final trimResult = _trimAndCompactSilence16k(resampled);
  final issues = <VieneuSampleIssue>[];
  if (decoded.sampleRate != kVieneuTargetSampleRate) {
    issues.add(VieneuSampleIssue.willResampleTo16k);
  }

  if (trimResult.trimmed.isEmpty || trimResult.activeSpeechSamples == 0) {
    issues.add(VieneuSampleIssue.silentAudio);
    return VieneuSampleAnalysis(
      path: path,
      fileName: name,
      byteLength: bytes.length,
      isValidWav: true,
      originalSampleRate: decoded.sampleRate,
      originalChannels: decoded.channels,
      originalBitsPerSample: decoded.bitsPerSample,
      rawDurationSeconds: decoded.durationSeconds,
      trimmedDurationSeconds: 0.0,
      continuousSpeechSeconds: 0.0,
      activeSpeechSeconds: 0.0,
      trimmed16kMono: Float32List(0),
      issues: issues,
    );
  }

  final activeSec = trimResult.activeSpeechSamples / kVieneuTargetSampleRate;
  final trimmedSec = trimResult.trimmed.length / kVieneuTargetSampleRate;
  final continuousSec =
      trimResult.longestContinuousSamples / kVieneuTargetSampleRate;

  if (activeSec < kVieneuMinRecommendedSeconds) {
    issues.add(VieneuSampleIssue.tooShort);
  }

  final profile = computeVieneuSpeakerProfile(trimResult.trimmed);

  return VieneuSampleAnalysis(
    path: path,
    fileName: name,
    byteLength: bytes.length,
    isValidWav: true,
    originalSampleRate: decoded.sampleRate,
    originalChannels: decoded.channels,
    originalBitsPerSample: decoded.bitsPerSample,
    rawDurationSeconds: decoded.durationSeconds,
    trimmedDurationSeconds: trimmedSec,
    continuousSpeechSeconds: continuousSec,
    activeSpeechSeconds: activeSec,
    trimmed16kMono: trimResult.trimmed,
    speakerProfile: profile,
    issues: issues,
  );
}

/// Phân cụm người nói trên danh sách mẫu đã phân tích.
///
/// Chỉ tách cụm khi có `>= 2` mẫu hữu dụng và độ lệch âm học vượt ngưỡng `1.0`.
VieneuMultiSpeakerReport detectVieneuSpeakerClusters(
  List<VieneuSampleAnalysis> analyses,
) {
  final usable = analyses
      .where((a) => a.usable && a.speakerProfile != null)
      .toList(growable: false);
  if (usable.length < 2) {
    final totalSec = usable.fold<double>(
      0.0,
      (sum, a) => sum + a.trimmedDurationSeconds,
    );
    return VieneuMultiSpeakerReport(
      clusters: usable.isEmpty
          ? const <VieneuSpeakerCluster>[]
          : <VieneuSpeakerCluster>[
              VieneuSpeakerCluster(
                clusterIndex: 0,
                samplePaths: usable.map((a) => a.path).toList(growable: false),
                sampleNames:
                    usable.map((a) => a.fileName).toList(growable: false),
                usableSeconds: math.min(kVieneuMaxReferenceSeconds, totalSec),
                medianPitchHz: usable.first.speakerProfile!.medianPitchHz,
              ),
            ],
      maxDivergence: 0.0,
    );
  }

  var maxDiv = 0.0;
  final groups = <List<VieneuSampleAnalysis>>[];

  for (final sample in usable) {
    var bestGroup = -1;
    var bestDist = double.infinity;
    for (var g = 0; g < groups.length; g++) {
      // So với đại diện dài nhất của cụm để tránh mẫu quá ngắn làm nhiễu tâm cụm.
      final anchor = groups[g].first;
      final d = sample.speakerProfile!.divergenceFrom(anchor.speakerProfile!);
      if (d > maxDiv) maxDiv = d;
      if (d <= 1.0 && d < bestDist) {
        bestDist = d;
        bestGroup = g;
      }
    }
    if (bestGroup >= 0) {
      groups[bestGroup].add(sample);
      groups[bestGroup].sort(
        (a, b) => b.activeSpeechSeconds.compareTo(a.activeSpeechSeconds),
      );
    } else {
      groups.add(<VieneuSampleAnalysis>[sample]);
    }
  }

  // Sắp xếp cụm ưu tiên tổng thời lượng nói hữu dụng dài hơn lên đầu.
  groups.sort((a, b) {
    final sumA =
        a.fold<double>(0.0, (s, item) => s + item.activeSpeechSeconds);
    final sumB =
        b.fold<double>(0.0, (s, item) => s + item.activeSpeechSeconds);
    return sumB.compareTo(sumA);
  });

  final clusters = <VieneuSpeakerCluster>[];
  for (var i = 0; i < groups.length; i++) {
    final members = groups[i];
    final usableSec = math.min(
      kVieneuMaxReferenceSeconds,
      members.fold<double>(0.0, (s, m) => s + m.trimmedDurationSeconds),
    );
    final voicedPitches = members
        .map((m) => m.speakerProfile!.medianPitchHz)
        .where((hz) => hz >= 65.0)
        .toList()
      ..sort();
    final pitch = voicedPitches.isEmpty
        ? 0.0
        : voicedPitches[voicedPitches.length ~/ 2];
    clusters.add(
      VieneuSpeakerCluster(
        clusterIndex: i,
        samplePaths: members.map((m) => m.path).toList(growable: false),
        sampleNames: members.map((m) => m.fileName).toList(growable: false),
        usableSeconds: usableSec,
        medianPitchHz: pitch,
      ),
    );
  }

  return VieneuMultiSpeakerReport(
    clusters: clusters,
    maxDivergence: maxDiv,
  );
}

/// Chuẩn hoá biên độ đỉnh (peak normalize) MỘT LẦN trên toàn bộ buffer đã ghép
/// về `-3.0 dBFS` (`0.707946`).
Float32List peakNormalizeCombined(
  Float32List samples, {
  double targetPeakLinear = 0.7079457843841379,
}) {
  if (samples.isEmpty) return samples;
  var peak = 0.0;
  for (var i = 0; i < samples.length; i++) {
    final a = samples[i].abs();
    if (a > peak) peak = a;
  }
  if (peak < 1e-7) return Float32List.fromList(samples);
  final gain = targetPeakLinear / peak;
  final out = Float32List(samples.length);
  for (var i = 0; i < samples.length; i++) {
    out[i] = (samples[i] * gain).clamp(-1.0, 1.0).toDouble();
  }
  return out;
}

/// Chọn đoạn `capSamples` tốt nhất bên trong một mẫu đơn lẻ dài hơn 8.0 giây:
/// trượt cửa sổ 8.0 s tìm vùng có tổng năng lượng tiếng nói cao nhất thay vì cắt mù 8s đầu.
Float32List _selectBestSpeechWindow(Float32List samples, int capSamples) {
  if (samples.length <= capSamples) return samples;
  const step = 1600; // bước nhảy 100 ms @ 16 kHz
  var bestStart = 0;
  var bestEnergy = -1.0;

  // Tiền tính tổng bình phương theo khối 100 ms để trượt O(N).
  final numBlocks = samples.length ~/ step;
  final winBlocks = capSamples ~/ step;
  if (numBlocks <= winBlocks || winBlocks <= 0) {
    return Float32List.sublistView(samples, 0, capSamples);
  }

  final blockEnergy = Float64List(numBlocks);
  for (var b = 0; b < numBlocks; b++) {
    var e = 0.0;
    final base = b * step;
    for (var i = 0; i < step; i++) {
      final s = samples[base + i];
      e += s * s;
    }
    blockEnergy[b] = e;
  }

  var rolling = 0.0;
  for (var b = 0; b < winBlocks; b++) {
    rolling += blockEnergy[b];
  }
  bestEnergy = rolling;

  for (var b = 1; b + winBlocks <= numBlocks; b++) {
    rolling += blockEnergy[b + winBlocks - 1] - blockEnergy[b - 1];
    if (rolling > bestEnergy) {
      bestEnergy = rolling;
      bestStart = b * step;
    }
  }

  return Float32List.fromList(
    samples.sublist(bestStart, bestStart + capSamples),
  );
}

/// Chuẩn hoá hoàn chỉnh danh sách phân tích mẫu thành 1 WAV duy nhất
/// (16 kHz, mono, PCM 16-bit LE, <= 8.0 s, peak -3 dBFS).
///
/// - Nếu phát hiện `>= 2` người nói khác nhau và [allowedSamplePaths] == `null`,
///   ném [VieneuSamplePrepException] (`multipleSpeakersDetected`) để UI yêu cầu
///   chọn đúng 1 người nói — tuyệt đối không trộn 2 giọng vào cùng `ref_codes.txt`.
/// - Ưu tiên mẫu có chuỗi tiếng nói liên tục dài nhất (`continuousSpeechSeconds`),
///   sau đó tới tổng tiếng nói hữu dụng (`activeSpeechSeconds`), rồi mới tới tên file
///   để đảm bảo tính tất định (deterministic).
PreparedVieneuVoiceSamples prepareVieneuVoiceSamplesFromAnalyses(
  List<VieneuSampleAnalysis> analyses, {
  Set<String>? allowedSamplePaths,
}) {
  final filtered = allowedSamplePaths == null
      ? analyses
      : analyses
          .where((a) => allowedSamplePaths.contains(a.path))
          .toList(growable: false);

  final validWav = filtered.where((a) => a.isValidWav).toList(growable: false);
  if (validWav.isEmpty) {
    throw const VieneuSamplePrepException(VieneuSamplePrepProblem.noValidWav);
  }

  final usable = validWav.where((a) => a.usable).toList(growable: true);
  if (usable.isEmpty) {
    throw const VieneuSamplePrepException(VieneuSamplePrepProblem.allSilent);
  }

  final speakerReport = detectVieneuSpeakerClusters(usable);
  if (allowedSamplePaths == null && speakerReport.hasMultipleSpeakers) {
    throw VieneuSamplePrepException(
      VieneuSamplePrepProblem.multipleSpeakersDetected,
      speakerReport: speakerReport,
    );
  }

  // Xếp hạng ưu tiên đoạn nói liên tục dài nhất thay vì thứ tự bảng chữ cái.
  usable.sort((a, b) {
    final byCont =
        b.continuousSpeechSeconds.compareTo(a.continuousSpeechSeconds);
    if (byCont != 0) return byCont;
    final byActive = b.activeSpeechSeconds.compareTo(a.activeSpeechSeconds);
    if (byActive != 0) return byActive;
    return a.fileName.compareTo(b.fileName);
  });

  final capSamples =
      (kVieneuMaxReferenceSeconds * kVieneuTargetSampleRate).round(); // 128000
  // Đệm 80 ms im lặng rất nhẹ giữa hai file ghép nối để tránh click biên.
  const interFileGapSamples = (kVieneuTargetSampleRate * 80) ~/ 1000; // 1280
  const fadeSamples = 160; // 10 ms fade-in/out chống nổ bụp (click)

  final combined = <double>[];
  final selectedFiles = <String>[];
  var activeSpeechAccum = 0.0;

  for (final item in usable) {
    if (combined.length >= capSamples) break;
    var room = capSamples - combined.length;
    if (combined.isNotEmpty) {
      if (room <= interFileGapSamples + fadeSamples * 2) break;
      for (var g = 0; g < interFileGapSamples; g++) {
        combined.add(0.0);
      }
      room = capSamples - combined.length;
    }

    final segment = item.trimmed16kMono.length > room
        ? _selectBestSpeechWindow(item.trimmed16kMono, room)
        : Float32List.fromList(item.trimmed16kMono);
    if (segment.isEmpty) continue;

    // Áp fade-in / fade-out 10 ms ở hai mép đoạn cắt để không tạo xung vuông.
    final fadeLen = math.min(fadeSamples, segment.length ~/ 4);
    for (var i = 0; i < fadeLen; i++) {
      final w = i / fadeLen;
      segment[i] *= w;
      segment[segment.length - 1 - i] *= w;
    }

    combined.addAll(segment);
    selectedFiles.add(item.fileName);
    final ratio = segment.length / item.trimmed16kMono.length;
    activeSpeechAccum += item.activeSpeechSeconds * ratio;
  }

  final rawCombined = Float32List.fromList(combined);
  var peakBefore = 0.0;
  for (var i = 0; i < rawCombined.length; i++) {
    final a = rawCombined[i].abs();
    if (a > peakBefore) peakBefore = a;
  }

  final normalized = peakNormalizeCombined(
    rawCombined,
    targetPeakLinear: _kTargetPeakLinear,
  );
  var peakAfter = 0.0;
  for (var i = 0; i < normalized.length; i++) {
    final a = normalized[i].abs();
    if (a > peakAfter) peakAfter = a;
  }

  final wavBytes = encodeWav16MonoFloat(normalized, kVieneuTargetSampleRate);
  return PreparedVieneuVoiceSamples(
    wavBytes: wavBytes,
    sampleRate: kVieneuTargetSampleRate,
    totalSamples: normalized.length,
    usedDurationSeconds: normalized.length / kVieneuTargetSampleRate,
    activeSpeechSeconds: math.min(
      normalized.length / kVieneuTargetSampleRate,
      activeSpeechAccum,
    ),
    peakLinearBeforeNorm: peakBefore,
    peakLinearAfterNorm: peakAfter,
    selectedFiles: selectedFiles,
    analyses: filtered,
    speakerReport: speakerReport,
  );
}

/// Phân tích từ đĩa và ghi duy nhất file WAV tham chiếu đã chuẩn hoá vào [targetSamplesDir],
/// dọn các WAV cũ/thô trong [targetSamplesDir] để cả `vieneu_tts_clone_voice` lẫn
/// `vieneu_tts_synthesize` đều đọc đúng cùng một mẫu 16 kHz mono -3 dBFS.
Future<PreparedVieneuVoiceSamples> prepareAndWriteVieneuVoiceSamples({
  required List<String> samplePaths,
  required Directory targetSamplesDir,
  Set<String>? allowedSamplePaths,
}) async {
  final analyses = <VieneuSampleAnalysis>[];
  for (final path in samplePaths) {
    analyses.add(await analyzeVieneuSampleFile(path));
  }
  final prepared = prepareVieneuVoiceSamplesFromAnalyses(
    analyses,
    allowedSamplePaths: allowedSamplePaths,
  );

  await targetSamplesDir.create(recursive: true);
  // Xoá các WAV thô cũ trong thư mục đích của giọng này (không đụng `_temp_samples`)
  // để native không bao giờ ghép nhầm file cũ chưa chuẩn hoá.
  await for (final entity in targetSamplesDir.list(followLinks: false)) {
    if (entity is File && isVieneuVoiceSampleFile(entity.path)) {
      try {
        await entity.delete();
      } catch (_) {}
    }
  }

  final outPath =
      p.join(targetSamplesDir.path, kVieneuNormalizedReferenceFileName);
  final partFile = File('$outPath.part');
  await partFile.writeAsBytes(prepared.wavBytes, flush: true);
  await partFile.rename(outPath);
  return prepared;
}

// ═══════════════════════════════════════════════════════════════════════════
// QUÉT THƯ MỤC TẠO GIỌNG HÀNG LOẠT (1 GIỌNG = 1 THƯ MỤC — LỖI 2)
// ═══════════════════════════════════════════════════════════════════════════

/// Cảnh báo trên từng dòng xem trước khi quét thư mục tạo nhiều giọng.
enum VieneuFolderVoiceWarning {
  /// Thời lượng nói dùng được < 2.0 giây.
  tooShort,

  /// Phát hiện >= 2 người nói khác nhau trong cùng thư mục con.
  multipleSpeakers,

  /// Toàn bộ file WAV trong thư mục đều im lặng hoặc hỏng (không thể tạo giọng).
  noUsableAudio,

  /// Có ít nhất 1 file không phải 16 kHz — sẽ được tự chuyển về 16 kHz.
  willResampleTo16k,

  /// Có file không phải `.wav` bị bỏ qua trong thư mục.
  ignoredNonWavFiles,

  /// Tên thư mục chứa ký tự đặc biệt đã được chuẩn hoá bằng `sanitizeVieneuVoiceId`.
  sanitizedName,
}

/// Một dòng ứng viên giọng khi người dùng bấm «Chọn thư mục» (1 thư mục = 1 giọng).
class VieneuFolderVoiceCandidate {
  const VieneuFolderVoiceCandidate({
    required this.rawFolderName,
    required this.voiceId,
    required this.folderPath,
    required this.wavPaths,
    required this.ignoredNonWavCount,
    required this.analyses,
    required this.speakerReport,
    required this.usableSeconds,
    required this.activeSpeechSeconds,
    required this.warnings,
    this.selectedClusterIndex,
  });

  /// Tên thư mục gốc chưa qua chuẩn hoá.
  final String rawFolderName;

  /// Tên giọng sau `sanitizeVieneuVoiceId` (sẽ tạo thư mục `cloned_voices/<voiceId>`).
  final String voiceId;

  final String folderPath;
  final List<String> wavPaths;
  final int ignoredNonWavCount;
  final List<VieneuSampleAnalysis> analyses;
  final VieneuMultiSpeakerReport speakerReport;
  final double usableSeconds;
  final double activeSpeechSeconds;
  final List<VieneuFolderVoiceWarning> warnings;

  /// Cụm người nói được chọn khi `speakerReport.hasMultipleSpeakers` (`null` = chưa chọn).
  final int? selectedClusterIndex;

  int get sampleCount => wavPaths.length;

  bool get hasMultipleSpeakers => speakerReport.hasMultipleSpeakers;

  /// Có thể tạo giọng ngay không (phải có âm thanh dùng được, và nếu có nhiều
  /// người nói thì người dùng phải chọn 1 cụm người nói cụ thể).
  bool get canCreate =>
      voiceId.isNotEmpty &&
      analyses.any((a) => a.usable) &&
      (!hasMultipleSpeakers || selectedClusterIndex != null);

  /// Danh sách file WAV sẽ dùng (lọc theo cụm người nói đã chọn nếu có).
  Set<String>? get allowedSamplePaths {
    if (!hasMultipleSpeakers || selectedClusterIndex == null) return null;
    if (selectedClusterIndex! < 0 ||
        selectedClusterIndex! >= speakerReport.clusters.length) {
      return null;
    }
    return speakerReport.clusters[selectedClusterIndex!].samplePaths.toSet();
  }

  VieneuFolderVoiceCandidate copyWithCluster(int? clusterIndex) {
    final double nextUsable;
    if (clusterIndex != null &&
        clusterIndex >= 0 &&
        clusterIndex < speakerReport.clusters.length) {
      nextUsable = speakerReport.clusters[clusterIndex].usableSeconds;
    } else {
      nextUsable = usableSeconds;
    }
    return VieneuFolderVoiceCandidate(
      rawFolderName: rawFolderName,
      voiceId: voiceId,
      folderPath: folderPath,
      wavPaths: wavPaths,
      ignoredNonWavCount: ignoredNonWavCount,
      analyses: analyses,
      speakerReport: speakerReport,
      usableSeconds: nextUsable,
      activeSpeechSeconds: activeSpeechSeconds,
      warnings: warnings,
      selectedClusterIndex: clusterIndex,
    );
  }
}

/// Quét thư mục theo đúng mô hình **1 GIỌNG = 1 THƯ MỤC**:
///   - File `.wav` nằm trực tiếp ở thư mục gốc ⇒ 1 giọng (tên = [rootFolderName] hoặc tên thư mục gốc).
///   - Mỗi thư mục con có chứa `.wav` ⇒ 1 giọng riêng (tên = tên thư mục con).
///   - Duyệt đệ quy tối đa [maxDepth] cấp (bỏ qua thư mục ẩn `.`, `_`, `samples` con của clone cũ).
Future<List<VieneuFolderVoiceCandidate>> scanVieneuVoiceSampleFolder(
  Directory rootDir, {
  String? rootFolderName,
  int maxDepth = 4,
}) async {
  if (!await rootDir.exists()) return const <VieneuFolderVoiceCandidate>[];

  final candidates = <VieneuFolderVoiceCandidate>[];
  final usedIds = <String>{};

  String allocateUniqueVoiceId(String rawName) {
    var base = sanitizeVieneuVoiceId(rawName);
    if (base.isEmpty) base = 'voice';
    if (usedIds.add(base)) return base;
    var suffix = 2;
    while (true) {
      final next = sanitizeVieneuVoiceId('${base}_$suffix');
      if (usedIds.add(next)) return next;
      suffix++;
    }
  }

  Future<void> visit(Directory dir, int depth, {required bool isRoot}) async {
    if (depth > maxDepth) return;
    final directWavs = <File>[];
    var ignoredNonWav = 0;
    final subDirs = <Directory>[];

    await for (final entity in dir.list(followLinks: false)) {
      final name = p.basename(entity.path);
      if (name.startsWith('.')) continue;
      if (entity is File) {
        if (isVieneuVoiceSampleFile(entity.path)) {
          directWavs.add(entity);
        } else {
          ignoredNonWav++;
        }
      } else if (entity is Directory) {
        if (name.startsWith('_')) continue;
        subDirs.add(entity);
      }
    }

    directWavs.sort((a, b) => p.basename(a.path).compareTo(p.basename(b.path)));
    subDirs.sort((a, b) => p.basename(a.path).compareTo(p.basename(b.path)));

    if (directWavs.isNotEmpty) {
      final rawName = isRoot &&
              rootFolderName != null &&
              rootFolderName.trim().isNotEmpty
          ? rootFolderName.trim()
          : p.basename(dir.path);
      final voiceId = allocateUniqueVoiceId(rawName);
      final analyses = <VieneuSampleAnalysis>[];
      for (final wav in directWavs) {
        analyses.add(await analyzeVieneuSampleFile(wav.path));
      }
      final usable = analyses.where((a) => a.usable).toList(growable: false);
      final speakerReport = detectVieneuSpeakerClusters(usable);
      final totalTrimmed = usable.fold<double>(
        0.0,
        (sum, a) => sum + a.trimmedDurationSeconds,
      );
      final totalActive = usable.fold<double>(
        0.0,
        (sum, a) => sum + a.activeSpeechSeconds,
      );
      final usableSeconds =
          math.min(kVieneuMaxReferenceSeconds, totalTrimmed);

      final warnings = <VieneuFolderVoiceWarning>[];
      if (usable.isEmpty) {
        warnings.add(VieneuFolderVoiceWarning.noUsableAudio);
      } else {
        if (speakerReport.hasMultipleSpeakers) {
          warnings.add(VieneuFolderVoiceWarning.multipleSpeakers);
        }
        if (totalActive < kVieneuMinRecommendedSeconds) {
          warnings.add(VieneuFolderVoiceWarning.tooShort);
        }
        if (usable.any((a) => a.needsResample)) {
          warnings.add(VieneuFolderVoiceWarning.willResampleTo16k);
        }
      }
      if (ignoredNonWav > 0) {
        warnings.add(VieneuFolderVoiceWarning.ignoredNonWavFiles);
      }
      if (voiceId != rawName.trim()) {
        warnings.add(VieneuFolderVoiceWarning.sanitizedName);
      }

      candidates.add(
        VieneuFolderVoiceCandidate(
          rawFolderName: rawName,
          voiceId: voiceId,
          folderPath: dir.path,
          wavPaths: directWavs.map((f) => f.path).toList(growable: false),
          ignoredNonWavCount: ignoredNonWav,
          analyses: analyses,
          speakerReport: speakerReport,
          usableSeconds: usableSeconds,
          activeSpeechSeconds:
              math.min(kVieneuMaxReferenceSeconds, totalActive),
          warnings: warnings,
        ),
      );
    }

    for (final sub in subDirs) {
      await visit(sub, depth + 1, isRoot: false);
    }
  }

  await visit(rootDir, 0, isRoot: true);
  return candidates;
}

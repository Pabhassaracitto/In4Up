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
//   - Đầu ra chuẩn: WAV PCM 16-bit little-endian, mono (1 kênh), **48000 Hz**
//     —— ĐÚNG tốc độ bộ mã hoá tham chiếu của model (xem khối ⚠️ ngay dưới).
//   - Cắt khoảng lặng đầu/cuối mỗi file: ngưỡng RMS -45 dBFS, cửa sổ 20 ms
//     (960 mẫu @ 48 kHz), giữ đệm 100 ms (4800 mẫu) ở mỗi đầu.
//   - Xếp hạng & ghép tối đa 8.0 s (`kVieneuMaxReferenceSeconds`, 384000 mẫu @ 48 kHz):
//     ưu tiên đoạn có tiếng nói liên tục dài nhất, không để khoảng lặng chiếm chỗ.
//   - Chuẩn hoá biên độ đỉnh (peak normalize) một lần trên toàn bộ buffer đã ghép
//     về -3.0 dBFS (`0.70794578`).
//
// ⚠️ VÌ SAO **48000 Hz** CHỨ KHÔNG PHẢI 16000 Hz — sửa 2026-12-13 (lỗi "giọng
// clone còn ngắt quãng / kỳ lạ" owner báo trên bản 1.40.1, cả với mẫu tự thu lẫn
// mẫu có sẵn):
//
// Bản 1.40.1 hạ MỌI mẫu tham chiếu xuống 16 kHz trước khi đưa cho `audio.cpp`.
// Nhưng đường đi thật của tham chiếu trong audio.cpp ghim `f7ac446` (v0.9.4) là:
//
//   `prompt_tts_voice_clone.cpp` → `MossAudioTokenizerCodecRuntime::encode()`
//   → codec `moss_audio_tokenizer_nano_config()` (session.cpp:503)
//   → `sampling_rate = 48000`, `samples_per_frame = 3840` (80 ms),
//     `quantizer.num_quantizers = 16` (16 codebook RVQ).
//
// (`tokenizer_speech_encoder.cpp:45` khai 24 kHz, nhưng lớp `Qwen3SpeechTokenizerEncoderRuntime`
// đó KHÔNG được v3 Turbo dùng — session chỉ gọi `moss_speech_decoder_->encode()`;
// `assets.cpp:82-83` cũng khai `input/output_sample_rate = 48000`.)
//
// ⚠️ Hệ quả của 16 kHz — ĐỌC KỸ, ĐÂY LÀ CHỖ DỄ KẾT LUẬN SAI NHẤT:
//
// `audio.cpp` KHÔNG nội suy tuyến tính: `prompt_tts_voice_clone.cpp:89-91` gọi
// `resample_mono_torchaudio_sinc_hann()` (sinc cửa sổ Hann). Nên bản 1.40.1
// KHÔNG sinh ra "nội suy rác" — nó sinh ra đúng một tín hiệu **bị mất toàn bộ
// dải trên 8 kHz**. (Đây là điều ĐO ĐƯỢC, không phải suy đoán.)
//
// Với giọng nói, dải 8–20 kHz là: tiếng xát /s/ /x/ /ph/, tiếng bật /t/ /k/,
// hơi thở, độ "mở" của nguyên âm. Codec RVQ nano (16 codebook, 80 ms/frame) mã
// hoá phổ đầy đủ tới 24 kHz; đưa vào tín hiệu đã bị cắt cụt ở 8 kHz thì các
// frame mã hoá ra một người nói "thiếu phụ âm" và thiếu cả năng lượng ở dải cao.
// Khi tổng hợp lại, model tái tạo dải cao từ ngữ cảnh nên phần lớn nghe được.
//
// ⚠️ Mức độ chắc chắn: đây là **giả thuyết có cơ sở đọc mã**, KHÔNG phải kết luận
// đã chứng minh. Đo được chắc chắn: mẫu 16 kHz mất dải trên 8 kHz. Chưa chứng
// minh: tỉ lệ đóng góp của việc mất dải đó vào triệu chứng "ngắt" so với hai lỗi
// DSP bên dưới, và việc nghe lại có hết ngắt hay không — phải nghe trên máy thật
// mới biết. Vì vậy bản sửa này làm CẢ BA việc (giữ dải, sửa mối nối, sửa độ dài
// DSP) thay vì đặt cược vào một giả thuyết.
//
// Cho nên việc sửa là: **giữ dải thật** bằng cách thu và nhận mẫu ở tốc độ cao
// (44,1 kHz là mức micro điện thoại nào cũng có) rồi chỉ resample MỘT lần, đúng
// chuẩn (44,1 → 48 kHz, tỉ lệ 160:147), trước khi đưa cho native.
//
// Hai lỗi DSP khác trong cùng đường này cũng đã sửa (chúng cũng gây ngắt):
//   * Cửa sổ 20 ms bị bỏ khi nén khoảng lặng ⇒ nối thẳng hai mép rời nhau ⇒ một
//     bước nhảy biên độ (xung). Codec mã hoá xung đó thành tiếng "tách". Nay
//     nối bằng equal-power crossfade (`kVieneuSeamCrossfadeMs`) và chỉ cắt phần
//     GIỮA của khoảng lặng, luôn chừa đầu/đuôi.
//   * Mọi độ dài DSP từng ghim theo 16 kHz (`160`/`320`/`1280`/`1600`). Ở 48 kHz
//     chúng co lại 3 lần (fade còn 3 ms ⇒ vẫn "tách"; khung F0 còn 10,7 ms ⇒
//     không đủ một chu kỳ). Nay 100% suy ra từ `kVieneuTargetSampleRate` qua
//     `msToVieneuSamples()`.
//
// Về giọng clone cũ (tạo trên 1.40.x từ mẫu 16 kHz): mã hoá lại từ chính bản
// 16 kHz LÀ GẦN NHƯ KHÔNG ÍCH, vì native vốn đã resample 16→48 kHz bằng sinc
// trước khi mã hoá — hai lượt đó nhận gần như cùng một đầu vào, nên bộ mã sinh
// ra gần như trùng (chưa đo từng bit, và không nên dựa vào việc chúng TRÙNG
// TUYỆT ĐỐI). Muốn giọng tốt hơn thì phải **tạo lại giọng từ mẫu còn dải cao**
// (thu 48 kHz, hoặc import file gốc 44,1/48 kHz). Cache TTS của giọng đó được vô
// hiệu hoá khi tạo lại nên không phát lại bản hỏng.
//   - Phát hiện đa người nói (>= 2 file có tiếng nói): so sánh cao độ cơ bản F0
//     (autocorrelation trên khung hữu thanh 65..400 Hz) + tỷ lệ vượt ngưỡng không
//     (ZCR / độ sáng phổ) + mức năng lượng nói trung bình; tách cụm khi độ lệch vượt ngưỡng.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'vieneu_tts_core.dart' show encodeWav16MonoFloat;
import 'vieneu_tts_paths.dart';

/// Tần số lấy mẫu chuẩn cho MẪU THAM CHIẾU (giọng clone).
///
/// **48000 Hz** = đúng `sampling_rate` của bộ mã hoá tham chiếu mà v3 Turbo
/// dùng: `moss_audio_tokenizer_nano_config()` (audio.cpp `f7ac446`,
/// `session.cpp:503` gọi `moss_speech_decoder_->encode()`), 3840 mẫu/frame = 80 ms.
///
/// Đưa đúng tốc độ này xuống native thì codec RVQ KHÔNG phải nội suy thêm, nên
/// frame 80 ms không bị lệch. Bản 1.40.1 dùng 16 kHz nên **dải trên 8 kHz đã
/// mất thật** trước khi codec nhìn thấy (native resample sinc bằng
/// `resample_mono_torchaudio_sinc_hann`, đúng chuẩn — không phải "nội suy rác").
/// Hệ quả đo được: phụ âm xát/bật và hơi thở không có trong tham chiếu. Ảnh
/// hưởng của việc đó tới việc nghe "ngắt" là GIẢ THUYẾT có cơ sở, chưa nghe
/// thử. Xem khối ⚠️ ở đầu file (sửa 2026-12-13).
const int kVieneuTargetSampleRate = 48000;

/// Tốc độ **ghi âm trực tiếp** trong app (micro điện thoại): 48 kHz.
///
/// Chọn đúng bằng [kVieneuTargetSampleRate] để **không phải resample lần nào**:
/// thiết bị ghi được 48 kHz (gần như mọi micro điện thoại đều hỗ trợ) thì file
/// vào codec nguyên bản. `AudioEncoder.wav` (record) không mã hoá nén nên dung
/// lượng thô 15 s chỉ ~2,9 MB — chấp nhận được và file tạm bị xoá ngay sau khi
/// tạo giọng.
///
/// ⚠️ KHÔNG hạ xuống 16 kHz: đó là lỗi của 1.40.1. Codec tham chiếu
/// (`moss_audio_tokenizer_nano_config`) chạy ở 48 kHz; native có resample sinc
/// đúng chuẩn, nhưng từ 16 kHz lên thì dải 8–24 kHz **đã mất thật**, không phục
/// hồi được — phụ âm xát/bật và hơi thở biến mất, và đó là chỗ nghe "ngắt".
///
/// Mẫu import từ ngoài (44,1 / 32 / 22,05 kHz…) vẫn dùng được: resample cửa sổ
/// Hann-sinc một lần về [kVieneuTargetSampleRate], giữ nguyên dải tới Nyquist
/// của nguồn.
const int kVieneuCaptureSampleRate = 48000;

/// Tốc độ ghi âm của app **trước 1.41** — chỉ dùng để nhận diện mẫu cũ khi
/// hiển thị cảnh báo (mẫu 16 kHz vẫn hợp lệ, chỉ thiếu dải cao).
const int kVieneuLegacyCaptureSampleRate = 16000;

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

/// Cửa sổ đo RMS cắt khoảng lặng (`20` ms = 960 mẫu @ 48 kHz).
const int kVieneuSilenceWindowMs = 20;

/// Bán kính dò điểm cắt "êm" khi mẫu dài hơn ngân sách 8 s (`80` ms).
///
/// Cắt đúng biên cửa sổ có thể rơi vào giữa nguyên âm ⇒ model học luôn một tiếng
/// tắc ở cuối tham chiếu. Dò ±80 ms quanh đó để cắt vào chỗ im lặng gần nhất.
const int kVieneuCutSearchMs = 80;

/// Khoảng nghỉ GIỮA CÂU tối đa còn giữ lại sau khi nén (`200` ms).
const int kVieneuMaxKeptPauseMs = 200;

/// Khoảng nghỉ tối thiểu luôn giữ lại để không cắt sát chữ (`80` ms).
const int kVieneuMinKeptPauseMs = 80;

/// Độ dài crossfade khi nối hai dải âm thanh sau khi nén khoảng lặng (`12` ms).
///
/// Nối thẳng hai cửa sổ rời nhau tạo một bước nhảy biên độ — một xung không có
/// trong tín hiệu thật. Crossfade loại bỏ xung đó. (Việc codec biến xung ấy
/// thành tiếng "tách" là suy luận hợp lý, chưa nghe thử để xác nhận.) Xem
/// `_trimAndCompactSilence16k`.
const int kVieneuSeamCrossfadeMs = 12;

/// Đệm giữ lại ở đầu và cuối mỗi đoạn nói sau khi cắt khoảng lặng (`100` ms = 4800 mẫu @ 48 kHz).
const int kVieneuSilencePadMs = 100;

/// Mức đỉnh mục tiêu khi chuẩn hoá toàn bộ buffer tham chiếu (`-3.0` dBFS ≈ `0.707946`).
const double kVieneuPeakNormalizeDbfs = -3.0;

/// Tên file WAV tham chiếu duy nhất đã chuẩn hoá ghi vào `<voiceId>/samples/`.
const String kVieneuNormalizedReferenceFileName = 'reference_48k_mono.wav';

/// Tên file mà bản **1.40.x và trước** ghi vào `<voiceId>/samples/` (16 kHz).
///
/// Giữ lại để nhận diện thư mục giọng cũ và báo đúng "sẽ được chuẩn hoá lại"
/// thay vì im lặng.
const String kVieneuLegacyNormalizedReferenceFileName = 'reference_16k_mono.wav';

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

  /// Tần số lấy mẫu gốc khác 48 kHz (chấp nhận; báo là sẽ tự chuyển về 48 kHz).
  ///
  /// Giữ nguyên TÊN enum (`willResampleTo16k`) vì UI/test đang dùng tên này;
  /// nghĩa thật nay là "sẽ được resample về tốc độ đích của codec tham chiếu".
  willResampleTo16k,
}

/// Đổi mili-giây sang số mẫu ở tốc độ đích [kVieneuTargetSampleRate].
///
/// Mọi độ dài DSP trong file này đi qua đây — không viết số mẫu cứng theo một
/// tốc độ cụ thể. Bản 1.40.1 viết cứng (`160` mẫu = 10 ms @ 16 kHz); khi đổi
/// tốc độ đích, các hằng đó âm thầm co lại và sinh tiếng "tách" ở mối nối.
int msToVieneuSamples(int ms) => (kVieneuTargetSampleRate * ms) ~/ 1000;

/// File mẫu này có phải bản chuẩn hoá **cũ (16 kHz)** do app < 1.41 ghi không?
bool isLegacyVieneuNormalizedReference(String path) =>
    p.basename(path).toLowerCase() == kVieneuLegacyNormalizedReferenceFileName;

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

/// Đặc trưng âm học gọn nhẹ của một người nói trên mẫu đã về tốc độ đích.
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
      (kVieneuTargetSampleRate * kVieneuSilenceWindowMs) ~/ 1000; // 960
  const padSamples =
      (kVieneuTargetSampleRate * kVieneuSilencePadMs) ~/ 1000; // 4800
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

  // Cắt đầu/cuối với đệm 100 ms (4800 mẫu @ 48 kHz) mỗi bên.
  final rawStart = math.max(0, firstActive * windowSamples - padSamples);
  final rawEnd =
      math.min(samples.length, (lastActive + 1) * windowSamples + padSamples);

  // Nén khoảng im lặng GIỮA CÂU dài hơn [kVieneuMaxKeptPauseMs] xuống còn đúng
  // ngần ấy, để giữ nhịp thở tự nhiên nhưng không lãng phí ngân sách 8,0 s.
  //
  // ⚠️ 2026-12-13 — chỗ này trước đây CẮT CỨNG THEO BIÊN CỬA SỔ 20 ms, nên nó
  // có thể cắt vào ĐÚNG lúc phụ âm đang bật hơi hoặc đuôi vần đang tắt: một phần
  // tiếng nói bị bỏ đi giữa từ. Nay khoảng im chỉ được lấy từ những cửa sổ mà
  // CẢ cửa sổ đều dưới ngưỡng, và luôn chừa lại [kVieneuMinKeptPauseMs] — không
  // bao giờ cắt sát chữ.
  const maxKeptPauseWindows = kVieneuMaxKeptPauseMs ~/ kVieneuSilenceWindowMs;
  const minKeptPauseWindows = kVieneuMinKeptPauseMs ~/ kVieneuSilenceWindowMs;
  final keptChunks = <int>[];
  final startWin = math.max(0, rawStart ~/ windowSamples);
  final endWin = math.min(numWindows, (rawEnd + windowSamples - 1) ~/ windowSamples);

  // Gom từng cụm cửa sổ "im" liên tiếp, rồi quyết định giữ bao nhiêu cửa sổ.
  var w = startWin;
  while (w < endWin) {
    final isEdgePad = w < firstActive || w > lastActive;
    if (active[w] || isEdgePad) {
      keptChunks.add(w);
      w++;
      continue;
    }
    // Một cụm im lặng nội bộ: [w, runEnd)
    var runEnd = w;
    while (runEnd < endWin &&
        runEnd <= lastActive &&
        !active[runEnd] &&
        runEnd >= firstActive) {
      runEnd++;
    }
    final runLength = runEnd - w;
    // Giữ đầu cụm (để không cắt sát chữ đứng trước) và đuôi cụm (để không cắt
    // sát chữ đứng sau); chỉ bỏ phần GIỮA của cụm.
    final keep = runLength <= maxKeptPauseWindows
        ? runLength
        : math.max(minKeptPauseWindows, maxKeptPauseWindows);
    final keepHead = keep ~/ 2;
    final keepTail = keep - keepHead;
    for (var i = 0; i < keepHead; i++) {
      keptChunks.add(w + i);
    }
    for (var i = keepTail; i > 0; i--) {
      keptChunks.add(runEnd - i);
    }
    w = runEnd;
  }

  // Ghép các cửa sổ đã giữ lại — CÓ CHUYỂN TIẾP MỀM.
  //
  // ⚠️ 2026-12-13 — MỘT NGUỒN GỐC ĐÃ XÁC ĐỊNH ĐƯỢC LÀ LỖI (không phải suy đoán).
  // Bản 1.40.1 nối THẲNG các cửa sổ: khi một khoảng im lặng bị bỏ bớt, mẫu cuối
  // của cửa sổ trước được đặt ngay cạnh mẫu đầu của cửa sổ sau. Hai mẫu đó không
  // liên tục về pha/biên độ ⇒ một xung nhọn (bước nhảy) trong waveform. Đó là
  // KHUYẾT ĐIỂM ĐO ĐƯỢC của mã, và test `CLONE-ARTIFACT.C` chặn nó tái phát.
  //
  // Phần SUY LUẬN (chưa nghe thử để xác nhận): codec RVQ có thể mã hoá xung đó
  // thành sự kiện âm học lạ ⇒ nghe thành tiếng "tách". Dù suy luận đúng hay
  // không, một xung giả trong tham chiếu là sai về DSP nên vẫn phải sửa.
  //
  // Nay: gom các cửa sổ liên tiếp thành DẢI, rồi nối hai dải bằng crossfade
  // equal-power [kVieneuSeamCrossfadeMs] — không còn bước nhảy nào.
  final seams = <(int, int)>[]; // dải [start, end) theo mẫu
  for (var idx = 0; idx < keptChunks.length; idx++) {
    final w = keptChunks[idx];
    final segStart = math.max(rawStart, w * windowSamples);
    final segEnd = math.min(rawEnd, (w + 1) * windowSamples);
    if (segEnd <= segStart) continue;
    if (seams.isNotEmpty && seams.last.$2 == segStart) {
      seams[seams.length - 1] = (seams.last.$1, segEnd);
    } else {
      seams.add((segStart, segEnd));
    }
  }

  final outSamples = <double>[];
  if (seams.isNotEmpty) {
    final fade = msToVieneuSamples(kVieneuSeamCrossfadeMs);
    // Bắt đầu bằng đúng dải đầu tiên (không fade-in: đệm 100 ms đã có im lặng).
    for (var i = seams.first.$1; i < seams.first.$2; i++) {
      outSamples.add(samples[i]);
    }
    for (var k = 1; k < seams.length; k++) {
      final nextStart = seams[k].$1;
      final nextEnd = seams[k].$2;
      // Độ dài crossfade thực tế: không vượt quá 1/4 dải trước, 1/2 dải sau.
      final overlap = math.min(
        fade,
        math.min(outSamples.length ~/ 4, (nextEnd - nextStart) ~/ 2),
      );
      if (overlap <= 0) {
        for (var i = nextStart; i < nextEnd; i++) {
          outSamples.add(samples[i]);
        }
        continue;
      }
      // equal-power crossfade: cos/sin để tổng năng lượng không đổi ở giữa.
      for (var i = 0; i < overlap; i++) {
        final t = (i + 1) / (overlap + 1);
        final wOut = math.cos(t * math.pi / 2);
        final wIn = math.sin(t * math.pi / 2);
        final tailIndex = outSamples.length - overlap + i;
        outSamples[tailIndex] =
            outSamples[tailIndex] * wOut + samples[nextStart + i] * wIn;
      }
      for (var i = nextStart + overlap; i < nextEnd; i++) {
        outSamples.add(samples[i]);
      }
    }
  }

  return _SpeechTrimResult(
    trimmed: Float32List.fromList(outSamples),
    longestContinuousSamples:
        math.min(outSamples.length, longestRunWindows * windowSamples),
    activeSpeechSamples: activeCount * windowSamples,
  );
}

/// Tốc độ dùng để PHÂN TÍCH giọng (không phải tốc độ của mẫu tham chiếu).
///
/// Vì sao có hằng số này: giá trị F0/ZCR không phụ thuộc tốc độ lấy mẫu, nên phân
/// tích trên 16 kHz cho **cùng kết quả** với 48 kHz nhưng ít hơn 3× số mẫu và 3×
/// số lag — tức nhanh hơn khoảng **9×**. Bản đầu của bản sửa này nâng khung phân
/// tích lên 48 kHz (đúng theo nghĩa "tốc độ đích") nhưng vô tình làm phép phân
/// tích nặng gấp 9 lần, và nó chạy đồng bộ trên isolate gọi từ UI sau mỗi lần
/// `readAsBytes` ⇒ nguy cơ khựng khi quét thư mục nhiều file.
///
/// Không đổi kết quả: cùng cửa sổ 32 ms, cùng bước 16 ms, cùng dải F0 65–400 Hz.
const int kVieneuAnalysisSampleRate = 16000;

/// Trích đặc trưng người nói (F0 trung vị + tỷ lệ hữu thanh + ZCR + năng lượng dBFS)
/// trên mẫu mono đã cắt khoảng lặng.
///
/// `samples` có thể ở BẤT KỲ tốc độ nào; hàm tự hạ xuống
/// [kVieneuAnalysisSampleRate] trước khi đo (xem lý do ở hằng số đó).
VieneuSpeakerProfile computeVieneuSpeakerProfile(
  Float32List samples, {
  int sampleRate = kVieneuTargetSampleRate,
}) {
  if (samples.isEmpty) {
    return const VieneuSpeakerProfile(
      medianPitchHz: 0,
      voicedRatio: 0,
      meanZcr: 0,
      speechRmsDbfs: -96.0,
    );
  }

  // Hạ xuống tốc độ phân tích — KHÔNG ảnh hưởng kết quả đo, chỉ giảm chi phí.
  final analysed = sampleRate == kVieneuAnalysisSampleRate
      ? samples
      : resampleMonoWindowedSinc(
          samples,
          fromRate: sampleRate,
          toRate: kVieneuAnalysisSampleRate,
        );
  if (analysed.isEmpty) {
    return const VieneuSpeakerProfile(
      medianPitchHz: 0,
      voicedRatio: 0,
      meanZcr: 0,
      speechRmsDbfs: -96.0,
    );
  }

  // Khung 32 ms, bước nhảy 16 ms — tính theo tốc độ PHÂN TÍCH, không ghim số mẫu.
  final frameLen = (kVieneuAnalysisSampleRate * 32) ~/ 1000; // 512
  final hop = (kVieneuAnalysisSampleRate * 16) ~/ 1000; // 256
  // Dải F0 giọng người: 400 Hz (lag nhỏ) .. 65 Hz (lag lớn). Ở 16 kHz là 40..246.
  const minLag = kVieneuAnalysisSampleRate ~/ 400; // 40
  const maxLag = kVieneuAnalysisSampleRate ~/ 65; // 246

  final pitches = <double>[];
  var speechFrames = 0;
  var zcrAccum = 0.0;
  var energySumSq = 0.0;
  var energySamples = 0;

  if (analysed.length < frameLen) {
    for (var i = 0; i < analysed.length; i++) {
      energySumSq += analysed[i] * analysed[i];
    }
    final rms = math.sqrt(energySumSq / analysed.length);
    final dbfs = rms > 1e-9 ? 20.0 * (math.log(rms) / math.ln10) : -96.0;
    return VieneuSpeakerProfile(
      medianPitchHz: 0,
      voicedRatio: 0,
      meanZcr: 0,
      speechRmsDbfs: dbfs,
    );
  }

  for (var start = 0; start + frameLen <= analysed.length; start += hop) {
    // Năng lượng bằng một lượt cộng dồn tăng dần (không cần trung bình trước:
    // phương sai = E[x²] − E[x]², tính sau một lượt là đủ và rẻ hơn).
    var sum = 0.0;
    var sumSq = 0.0;
    for (var i = 0; i < frameLen; i++) {
      final v = analysed[start + i];
      sum += v;
      sumSq += v * v;
    }
    final mean = sum / frameLen;
    final r0 = math.max(0.0, sumSq - frameLen * mean * mean);
    final rms = math.sqrt(r0 / frameLen);
    if (rms < _kSilenceLinearRms * 1.35) continue;

    // ZCR ở miền trung bình-trừ (chỉ cần dấu, không cần trừ thật).
    var zeroCrossings = 0;
    var prev = analysed[start] - mean;
    for (var i = 1; i < frameLen; i++) {
      final v = analysed[start + i] - mean;
      if ((v >= 0 && prev < 0) || (v < 0 && prev >= 0)) zeroCrossings++;
      prev = v;
    }

    speechFrames++;
    zcrAccum += zeroCrossings / (frameLen - 1);
    energySumSq += r0;
    energySamples += frameLen;

    // Autocorrelation chuẩn hoá để tìm chu kỳ cơ bản F0.
    //
    // ⚠️ BẪY QUÃNG TÁM — đo 2026-12-10: chọn lag có `corr` CAO NHẤT trong toàn dải
    // làm giọng cao (F0 = 225 Hz) bị đọc thành 112,7 Hz (một chu kỳ đôi cũng tương
    // quan gần bằng một chu kỳ đơn). Hệ quả: phát hiện "nhiều người nói" KHÔNG bật
    // khi một nam (110 Hz) và một nữ (225 Hz) cùng thư mục.
    //
    // Luật: lấy lag NHỎ NHẤT có `corr` đạt 95% mức cao nhất (chu kỳ thật là bội số
    // nhỏ nhất; lag lớn hơn chỉ là bội số của nó).
    var maxCorr = -1.0;
    final corrByLag = Float64List((maxLag - minLag) ~/ 2 + 1);
    var slot = 0;
    for (var lag = minLag; lag <= maxLag; lag += 2) {
      var acc = 0.0;
      final limit = frameLen - lag;
      for (var i = 0; i < limit; i++) {
        acc += (analysed[start + i] - mean) * (analysed[start + i + lag] - mean);
      }
      // Chuẩn hoá bằng năng lượng khung đã có: hai cửa sổ dịch `lag` mẫu gần như
      // cùng năng lượng ⇒ dùng r0 làm mẫu số chung là đủ cho việc SO SÁNH tương
      // quan giữa các lag (đây là chỗ giảm 2/3 phép nhân của bản cũ).
      final corr = r0 > 1e-9 ? acc / r0 : 0.0;
      corrByLag[slot++] = corr;
      if (corr > maxCorr) maxCorr = corr;
    }

    var bestLag = 0;
    if (maxCorr > 0) {
      final threshold = maxCorr * 0.95;
      slot = 0;
      for (var lag = minLag; lag <= maxLag; lag += 2) {
        if (corrByLag[slot] >= threshold) {
          bestLag = lag;
          break;
        }
        slot++;
      }
    }

    // Tinh chỉnh từng mẫu quanh bestLag (dải 40..246 mẫu nên biên là rộng).
    if (bestLag > minLag && bestLag < maxLag) {
      var bestAcc = -1.0;
      var refined = bestLag;
      for (final candidate in <int>[bestLag - 1, bestLag + 1]) {
        var acc = 0.0;
        final limit = frameLen - candidate;
        for (var i = 0; i < limit; i++) {
          acc += (analysed[start + i] - mean) *
              (analysed[start + i + candidate] - mean);
        }
        if (acc > bestAcc) {
          bestAcc = acc;
          refined = candidate;
        }
      }
      bestLag = refined;
    }

    if (bestLag > 0) {
      final hz = kVieneuAnalysisSampleRate / bestLag;
      if (hz >= 65.0 && hz <= 400.0) pitches.add(hz);
    }
  }

  pitches.sort();
  final medianPitch = pitches.isEmpty
      ? 0.0
      : (pitches.length.isOdd
          ? pitches[pitches.length ~/ 2]
          : 0.5 *
              (pitches[pitches.length ~/ 2 - 1] + pitches[pitches.length ~/ 2]));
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

  final profile = computeVieneuSpeakerProfile(
    trimResult.trimmed,
    sampleRate: kVieneuTargetSampleRate,
  );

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
  final step = (kVieneuTargetSampleRate * 100) ~/ 1000; // 100 ms @ 48 kHz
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

  // ⚠️ 2026-12-13 — TINH CHỈNH BIÊN CẮT VỀ CHỖ IM LẶNG GẦN NHẤT.
  //
  // Bản 1.40.1 cắt đúng `bestStart + capSamples` — rơi vào bất kỳ đâu trong câu,
  // kể cả giữa một nguyên âm đang ngân. Đó là một vết cắt dọc, và vì là mẫu
  // CUỐI của tham chiếu, model học luôn "câu nói kết thúc bằng một tiếng tắc".
  // Nay: quanh vị trí cắt, dò ±[kVieneuCutSearchMs] và chọn điểm có năng lượng
  // THẤP NHẤT (tức đang ở khoảng lặng ngắn giữa hai từ) để cắt.
  final search = math.min(msToVieneuSamples(kVieneuCutSearchMs), bestStart);
  var cut = bestStart + capSamples;
  if (search > 0) {
    const probe = 240; // 5 ms @ 48 kHz: đủ để đo năng lượng cục bộ
    var lowest = double.infinity;
    var lowestAt = cut;
    for (var offset = -search; offset <= search; offset += probe) {
      final at = bestStart + capSamples + offset;
      if (at <= bestStart + probe || at >= samples.length) continue;
      var energy = 0.0;
      for (var i = at - probe; i < at; i++) {
        energy += samples[i] * samples[i];
      }
      if (energy < lowest) {
        lowest = energy;
        lowestAt = at;
      }
    }
    cut = lowestAt;
  }

  final end = math.min(samples.length, math.max(bestStart + 1, cut));
  return Float32List.fromList(samples.sublist(bestStart, end));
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
      (kVieneuMaxReferenceSeconds * kVieneuTargetSampleRate).round(); // 384000 @ 48 kHz
  // ⚠️ 2026-12-13 — CÁC CON SỐ NÀY TỪNG VIẾT CỨNG THEO 16 kHz, nay tính theo GIÂY.
  //
  // Vì sao quan trọng: `fadeSamples = 160` khi xưa là 10 ms @ 16 kHz; nếu đổi
  // tốc độ đích lên 48 kHz mà giữ nguyên 160 thì fade chỉ còn **3,3 ms** — quá
  // ngắn để triệt tiếng "bụp" ở mối nối. Nay mọi độ dài đều suy ra từ
  // [kVieneuTargetSampleRate] nên không bao giờ lệch tốc độ nữa.
  //
  // Đệm giữa hai FILE khác nhau: 60 ms im lặng thật (không phải 80 ms) — đủ để
  // tai tách hai lần nói nhưng không tạo cảm giác "ngắt quãng" khi model học
  // nhịp điệu từ tham chiếu. Tham chiếu càng liền mạch thì giọng đọc ra càng
  // liền mạch (đây chính là lỗi owner báo: "âm thanh kỳ lạ ngắt quãng").
  final interFileGapSamples = msToVieneuSamples(60);
  // Fade 12 ms hai đầu mỗi đoạn ghép: đủ dài để không nghe "bụp"/"tách", đủ ngắn
  // để không làm mất phụ âm đầu (bật hơi) và đuôi vần.
  final fadeSamples = msToVieneuSamples(12);
  // Fade dài hơn ở ĐÚNG chỗ cắt giữa từ (khi file dài hơn ngân sách 8 s): cắt
  // giữa nguyên âm mà fade ngắn thì nghe thành một tiếng "tách".
  final cutFadeSamples = msToVieneuSamples(30);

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

    final wholeFile = item.trimmed16kMono.length <= room;
    final segment = wholeFile
        ? Float32List.fromList(item.trimmed16kMono)
        : _selectBestSpeechWindow(item.trimmed16kMono, room);
    if (segment.isEmpty) continue;

    // Fade-in ở mép trái (chống "bụp" khi bắt đầu) và fade-out ở mép phải.
    // Mép phải dùng fade DÀI hơn khi đây là chỗ cắt giữa file — vì phía sau nó
    // là im lặng/đoạn khác, không còn là dòng chảy tự nhiên của câu.
    final inLen = math.min(fadeSamples, segment.length ~/ 4);
    final outLen =
        math.min(wholeFile ? fadeSamples : cutFadeSamples, segment.length ~/ 3);
    for (var i = 0; i < inLen; i++) {
      segment[i] *= i / inLen;
    }
    for (var i = 0; i < outLen; i++) {
      // cosin mềm (raised-cosine) — tuyến tính để lại một góc gãy vẫn nghe "tách"
      final w = 0.5 * (1.0 + math.cos(math.pi * i / outLen));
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
      // Chừa chỗ cho hậu tố TRƯỚC khi ghép: sanitize cắt ở 64 ký tự,
      // nếu không thì tên dài 64 ký tự bị cắt mất hậu tố mãi mãi.
      final tail = '_$suffix';
      final limit = 64 - tail.length;
      if (limit <= 0) throw StateError('Too many duplicate voice names');
      var stem = base.length > limit ? base.substring(0, limit) : base;
      // Không cắt đôi UTF-16 surrogate pair.
      if (stem.isNotEmpty) {
        final last = stem.codeUnitAt(stem.length - 1);
        if (last >= 0xD800 && last <= 0xDBFF) {
          stem = stem.substring(0, stem.length - 1);
        }
      }
      final next = '$stem$tail';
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

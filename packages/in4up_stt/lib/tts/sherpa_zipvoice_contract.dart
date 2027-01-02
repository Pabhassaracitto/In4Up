// packages/in4up_stt/lib/tts/sherpa_zipvoice_contract.dart
//
// SHERPA-CLONE-001 WP1 (spike) — HỢP ĐỒNG THUẦN cho ZipVoice zero-shot TTS.
//
// File này KHÔNG gọi FFI, KHÔNG nạp model, KHÔNG chạm đường TTS hiện có
// (Piper / VieNeu). Nó chỉ là các hàm thuần để:
//   1. kiểm bộ file model theo VAI TRÒ (không hardcode một tên duy nhất);
//   2. kiểm file WAV mẫu (RIFF/PCM, mono, 24 kHz, 16-bit, 3–10 s);
//   3. chặn các yêu cầu sinh rủi ro TRƯỚC khi gọi native.
//
// Cờ `kSherpaZipVoiceSpikeEnabled` mặc định TẮT. Khi tắt, không có đường nào
// tới ZipVoice. Không bật cho người dùng ở WP1.
//
// Ràng buộc đến từ WP0 + GO CÓ ĐIỀU KIỆN của HUB (PR #401):
//   - Chỉ tiếng Anh và tiếng Trung đã có bằng chứng. KHÔNG có tiếng Việt.
//   - Giữ sherpa_onnx 1.13.8. Bản 1.13.8 không có kiểm tra
//     `num_frames <= prompt_feat_len` của upstream #4051 (sửa ở 2.0.0), nên
//     phải chặn ở đây: speed cố định 1.0, và văn bản đích không được ngắn hơn
//     transcript mẫu. Đây là HEURISTIC fail-closed, KHÔNG phải chứng minh đã
//     vá lỗi native. Cần kiểm native với văn bản ngắn trước khi mở chức năng.
//   - Mẫu 24 kHz mono PCM16 3–10 s là khuyến nghị của PoC cộng đồng và tài liệu
//     upstream, không phải yêu cầu API đã kiểm chứng riêng. Ghi chú này được
//     giữ trong báo cáo WP1.

import 'dart:typed_data';

/// Cờ spike. Mặc định TẮT. Chỉ bật bằng --dart-define khi chạy thử nghiệm.
const bool kSherpaZipVoiceSpikeEnabled =
    bool.fromEnvironment('IN4UP_ZIPVOICE_SPIKE', defaultValue: false);

/// Ngôn ngữ có bằng chứng hỗ trợ từ upstream (README k2-fsa/ZipVoice, model
/// zh-en-emilia). Tiếng Việt cố ý KHÔNG có trong danh sách này.
const Set<String> kZipVoiceProvenLanguages = <String>{'en', 'zh'};

/// Tốc độ bắt buộc của spike (chặn đường gây tràn heap upstream #4051).
const double kZipVoiceFixedSpeed = 1.0;

const int kZipVoiceMinNumSteps = 1;
const int kZipVoiceMaxNumSteps = 8;
const int kZipVoiceDefaultNumSteps = 4;

const int kZipVoiceReferenceSampleRate = 24000;
const double kZipVoiceReferenceMinSeconds = 3.0;
const double kZipVoiceReferenceMaxSeconds = 10.0;

/// Vai trò file trong bộ model ZipVoice.
enum ZipVoiceRole { encoder, decoder, vocoder, lexicon, tokens }

/// Mã lỗi đọc được. Mỗi mã tương ứng một điều kiện có thể kiểm bằng test.
enum ZipVoiceProblem {
  missingRole,
  duplicateRole,
  languageUnproven,
  wavNotRiff,
  wavNoFormat,
  wavNoData,
  wavDataTruncated,
  wavNotPcm16,
  wavNotMono,
  wavWrongSampleRate,
  wavTooShort,
  wavTooLong,
  referenceTextEmpty,
  textEmpty,
  speedNotAllowed,
  numStepsOutOfRange,
  textShorterThanReference,
}

class ZipVoiceCheck {
  const ZipVoiceCheck(this.problems, {this.detail = ''});

  final List<ZipVoiceProblem> problems;

  /// Thông tin phụ đọc được (tên vai trò, số đo). Không chứa dữ liệu người dùng.
  final String detail;

  bool get ok => problems.isEmpty;
}

/// Ánh xạ tên file → vai trò. Trả về map vai trò → tên file đã chọn, kèm lỗi
/// nếu thiếu hoặc trùng vai trò. Nhận diện theo vai trò, không theo một tên cứng.
ZipVoiceCheck validateZipVoiceFiles(Iterable<String> fileNames) {
  final matches = <ZipVoiceRole, List<String>>{
    for (final r in ZipVoiceRole.values) r: <String>[],
  };
  for (final raw in fileNames) {
    final name = raw.split('/').last.toLowerCase();
    final role = _roleOf(name);
    if (role != null) matches[role]!.add(name);
  }
  final problems = <ZipVoiceProblem>[];
  final details = <String>[];
  for (final role in ZipVoiceRole.values) {
    final found = matches[role]!;
    if (found.isEmpty) {
      problems.add(ZipVoiceProblem.missingRole);
      details.add('thiếu:${role.name}');
    } else if (found.length > 1) {
      problems.add(ZipVoiceProblem.duplicateRole);
      details.add('trùng:${role.name}=${found.join("|")}');
    }
  }
  return ZipVoiceCheck(problems, detail: details.join(' '));
}

ZipVoiceRole? _roleOf(String name) {
  if (name == 'tokens.txt') return ZipVoiceRole.tokens;
  if (name == 'lexicon.txt') return ZipVoiceRole.lexicon;
  if (!name.endsWith('.onnx')) return null;
  if (name.startsWith('vocos')) return ZipVoiceRole.vocoder;
  if (name.startsWith('fm_decoder') || name.startsWith('decoder')) {
    return ZipVoiceRole.decoder;
  }
  if (name.startsWith('encoder')) return ZipVoiceRole.encoder;
  return null;
}

/// Thông tin WAV đã đọc header.
class ZipVoiceWavInfo {
  const ZipVoiceWavInfo({
    required this.sampleRate,
    required this.channels,
    required this.bitsPerSample,
    required this.audioFormat,
    required this.dataBytes,
  });

  final int sampleRate;
  final int channels;
  final int bitsPerSample;
  final int audioFormat;
  final int dataBytes;

  double get seconds {
    final bytesPerFrame = channels * (bitsPerSample ~/ 8);
    if (bytesPerFrame <= 0 || sampleRate <= 0) return 0;
    return dataBytes / (bytesPerFrame * sampleRate);
  }
}

/// Đọc header RIFF/WAVE. Trả về (info, problem). Có đúng một trong hai khác null.
(ZipVoiceWavInfo?, ZipVoiceProblem?) readZipVoiceWavHeader(Uint8List bytes) {
  if (bytes.length < 12 || _fourCc(bytes, 0) != 'RIFF' ||
      _fourCc(bytes, 8) != 'WAVE') {
    return (null, ZipVoiceProblem.wavNotRiff);
  }
  final bd = ByteData.sublistView(bytes);
  int? fmtAt;
  int? dataAt;
  int? dataSize;
  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final id = _fourCc(bytes, offset);
    final size = bd.getUint32(offset + 4, Endian.little);
    final body = offset + 8;
    if (id == 'fmt ') {
      fmtAt = body;
    } else if (id == 'data') {
      dataAt = body;
      dataSize = size;
      break; // fmt phải đứng trước data trong WAV chuẩn cho spike này
    }
    final next = body + size + (size.isOdd ? 1 : 0);
    if (next <= offset) break;
    offset = next;
  }
  if (fmtAt == null || fmtAt + 16 > bytes.length) {
    return (null, ZipVoiceProblem.wavNoFormat);
  }
  if (dataAt == null || dataSize == null) {
    return (null, ZipVoiceProblem.wavNoData);
  }
  if (dataAt + dataSize > bytes.length) {
    return (null, ZipVoiceProblem.wavDataTruncated);
  }
  return (
    ZipVoiceWavInfo(
      audioFormat: bd.getUint16(fmtAt, Endian.little),
      channels: bd.getUint16(fmtAt + 2, Endian.little),
      sampleRate: bd.getUint32(fmtAt + 4, Endian.little),
      bitsPerSample: bd.getUint16(fmtAt + 14, Endian.little),
      dataBytes: dataSize,
    ),
    null,
  );
}

/// Kiểm WAV mẫu theo khuyến nghị spike: PCM16 mono 24 kHz, 3–10 s.
ZipVoiceCheck validateZipVoiceReferenceWav(Uint8List bytes) {
  final (info, problem) = readZipVoiceWavHeader(bytes);
  if (info == null) {
    return ZipVoiceCheck([problem ?? ZipVoiceProblem.wavNotRiff]);
  }
  final problems = <ZipVoiceProblem>[];
  if (info.audioFormat != 1 || info.bitsPerSample != 16) {
    problems.add(ZipVoiceProblem.wavNotPcm16);
  }
  if (info.channels != 1) problems.add(ZipVoiceProblem.wavNotMono);
  if (info.sampleRate != kZipVoiceReferenceSampleRate) {
    problems.add(ZipVoiceProblem.wavWrongSampleRate);
  }
  final sec = info.seconds;
  if (sec < kZipVoiceReferenceMinSeconds) {
    problems.add(ZipVoiceProblem.wavTooShort);
  } else if (sec > kZipVoiceReferenceMaxSeconds) {
    problems.add(ZipVoiceProblem.wavTooLong);
  }
  return ZipVoiceCheck(
    problems,
    detail: 'sr=${info.sampleRate} ch=${info.channels} '
        'bits=${info.bitsPerSample} sec=${sec.toStringAsFixed(2)}',
  );
}

/// Kiểm một yêu cầu sinh trước khi gọi native.
///
/// [referenceText] là transcript của mẫu, [text] là văn bản đích.
/// Ràng buộc "văn bản đích không ngắn hơn transcript" là HEURISTIC cho lỗi
/// upstream #4051, không phải chứng minh đã vá. Chỉ được mở sau khi kiểm native.
ZipVoiceCheck validateZipVoiceRequest({
  required String language,
  required String referenceText,
  required String text,
  double speed = kZipVoiceFixedSpeed,
  int numSteps = kZipVoiceDefaultNumSteps,
}) {
  final problems = <ZipVoiceProblem>[];
  // Chấp nhận biến thể vùng (en-US, zh-Hans) nhưng chỉ theo ngôn ngữ gốc.
  final base = language.split(RegExp('[-_]')).first.toLowerCase();
  if (!kZipVoiceProvenLanguages.contains(base)) {
    problems.add(ZipVoiceProblem.languageUnproven);
  }
  final ref = referenceText.trim();
  final target = text.trim();
  if (ref.isEmpty) problems.add(ZipVoiceProblem.referenceTextEmpty);
  if (target.isEmpty) problems.add(ZipVoiceProblem.textEmpty);
  if (speed != kZipVoiceFixedSpeed) {
    problems.add(ZipVoiceProblem.speedNotAllowed);
  }
  if (numSteps < kZipVoiceMinNumSteps || numSteps > kZipVoiceMaxNumSteps) {
    problems.add(ZipVoiceProblem.numStepsOutOfRange);
  }
  if (ref.isNotEmpty &&
      target.isNotEmpty &&
      target.runes.length < ref.runes.length) {
    problems.add(ZipVoiceProblem.textShorterThanReference);
  }
  return ZipVoiceCheck(
    problems,
    detail: 'lang=$language steps=$numSteps',
  );
}

String _fourCc(Uint8List bytes, int at) {
  if (at + 4 > bytes.length) return '';
  return String.fromCharCodes(bytes.sublist(at, at + 4));
}

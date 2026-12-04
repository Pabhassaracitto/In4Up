// lib/features/tts/vieneu_speed_stats.dart
//
// PSRC-VIENEU-SPEED — đo tốc độ tổng hợp THẬT của VieNeu-TTS trên máy người
// dùng.
//
// Vì sao: VieNeu v3 Turbo sinh âm thanh tự hồi quy trên CPU — có máy tạo kịp
// tốc độ phát, có máy không. Không có số đo thì mọi tối ưu chỉ là đoán. Hệ số
// thời gian thực (RTF) = thời gian tổng hợp / thời lượng âm thanh tạo ra:
//   * RTF < 0,9  ⇒ đọc trực tiếp trơn tru (đoạn kế xong trước khi đoạn này hết);
//   * 0,9..1,1   ⇒ sát ngưỡng, có thể hở tiếng ngắn giữa các câu;
//   * RTF > 1,1  ⇒ chắc chắn hở tiếng — nên dùng "Tạo bản đọc" (render trước).
//
// File THUẦN (chỉ `foundation`) để test được trên host VM.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

/// Thời lượng (ms) của một file WAV PCM. Trả 0 nếu không đọc được header.
///
/// Duyệt chunk RIFF thay vì giả định header 44 byte — `fmt ` có thể dài hơn
/// 16 byte và có thể có chunk `LIST` chen giữa.
int wavDurationMs(Uint8List wav) {
  final info = parseWavPcm(wav);
  if (info == null) return 0;
  final bytesPerSecond = info.sampleRate * info.channels * (info.bitsPerSample ~/ 8);
  if (bytesPerSecond <= 0) return 0;
  return (info.dataLength * 1000) ~/ bytesPerSecond;
}

/// Thông tin PCM của một file WAV (vị trí + độ dài khối `data`).
@immutable
class WavPcmInfo {
  const WavPcmInfo({
    required this.sampleRate,
    required this.channels,
    required this.bitsPerSample,
    required this.dataOffset,
    required this.dataLength,
  });

  final int sampleRate;
  final int channels;
  final int bitsPerSample;
  final int dataOffset;
  final int dataLength;

  int get bytesPerMs => sampleRate * channels * (bitsPerSample ~/ 8) ~/ 1000;
}

/// Đọc header WAV PCM (RIFF/WAVE). `null` nếu không phải WAV PCM hợp lệ.
WavPcmInfo? parseWavPcm(Uint8List wav) {
  if (wav.length < 44) return null;
  String tag(int at) => String.fromCharCodes(wav.sublist(at, at + 4));
  if (tag(0) != 'RIFF' || tag(8) != 'WAVE') return null;
  final view = ByteData.sublistView(wav);
  var pos = 12;
  int? sampleRate;
  int? channels;
  int? bits;
  while (pos + 8 <= wav.length) {
    final id = tag(pos);
    final size = view.getUint32(pos + 4, Endian.little);
    final body = pos + 8;
    if (id == 'fmt ' && body + 16 <= wav.length) {
      final format = view.getUint16(body, Endian.little);
      // 1 = PCM; 0xFFFE = WAVE_FORMAT_EXTENSIBLE (vẫn là PCM nguyên).
      if (format != 1 && format != 0xFFFE) return null;
      channels = view.getUint16(body + 2, Endian.little);
      sampleRate = view.getUint32(body + 4, Endian.little);
      bits = view.getUint16(body + 14, Endian.little);
    } else if (id == 'data') {
      if (sampleRate == null || channels == null || bits == null) return null;
      // Encoder ghi "streaming" có thể để size = 0/0xFFFFFFFF ⇒ lấy tới hết file.
      final available = wav.length - body;
      final length = (size == 0 || size > available) ? available : size;
      return WavPcmInfo(
        sampleRate: sampleRate,
        channels: channels,
        bitsPerSample: bits,
        dataOffset: body,
        dataLength: length,
      );
    }
    pos = body + size + (size.isOdd ? 1 : 0); // chunk RIFF căn chẵn
  }
  return null;
}

/// Một lần tổng hợp đã đo.
@immutable
class VieneuSpeedSample {
  const VieneuSpeedSample({
    required this.chars,
    required this.synthMs,
    required this.audioMs,
  });

  final int chars;
  final int synthMs;
  final int audioMs;

  double get rtf => audioMs <= 0 ? double.infinity : synthMs / audioMs;
}

/// Kết luận rút ra từ số đo.
enum VieneuSpeedVerdict {
  /// Chưa đủ số đo (chưa đọc lần nào bằng VieNeu trong phiên này).
  unknown,

  /// Tạo nhanh hơn phát — đọc trực tiếp trơn tru.
  realtime,

  /// Sát ngưỡng — có thể hở tiếng ngắn giữa các câu.
  borderline,

  /// Tạo chậm hơn phát — đọc trực tiếp sẽ hở tiếng; nên render trước.
  slow,
}

/// Bộ đo tốc độ VieNeu cho phiên chạy hiện tại (giữ [maxSamples] lần gần nhất).
class VieneuSpeedStats extends ChangeNotifier {
  VieneuSpeedStats({this.maxSamples = 20});

  static final VieneuSpeedStats instance = VieneuSpeedStats();

  /// Ngưỡng RTF: dưới [realtimeBelow] là trơn tru, trên [slowAbove] là chậm.
  static const double realtimeBelow = 0.9;
  static const double slowAbove = 1.1;

  /// Đoạn quá ngắn (< 1 s âm thanh) bị chi phí cố định chi phối ⇒ bỏ qua
  /// khi kết luận, để một chữ "Vâng." không làm lệch số đo.
  static const int minAudioMsForVerdict = 1000;

  final int maxSamples;
  final List<VieneuSpeedSample> _samples = <VieneuSpeedSample>[];

  List<VieneuSpeedSample> get samples => List.unmodifiable(_samples);

  /// Ghi một lần tổng hợp. Bỏ qua số đo vô nghĩa (âm thanh rỗng).
  void record({required int chars, required int synthMs, required int audioMs}) {
    if (audioMs <= 0 || synthMs < 0) return;
    _samples.add(
      VieneuSpeedSample(chars: chars, synthMs: synthMs, audioMs: audioMs),
    );
    while (_samples.length > maxSamples) {
      _samples.removeAt(0);
    }
    notifyListeners();
  }

  void reset() {
    if (_samples.isEmpty) return;
    _samples.clear();
    notifyListeners();
  }

  Iterable<VieneuSpeedSample> get _meaningful =>
      _samples.where((s) => s.audioMs >= minAudioMsForVerdict);

  /// RTF gộp có trọng số theo thời lượng (tổng tạo / tổng âm thanh) trên các
  /// số đo có nghĩa. `null` khi chưa có.
  double? get rtf {
    final usable = _meaningful.toList();
    if (usable.isEmpty) return null;
    final synth = usable.fold<int>(0, (a, s) => a + s.synthMs);
    final audio = usable.fold<int>(0, (a, s) => a + s.audioMs);
    if (audio <= 0) return null;
    return synth / audio;
  }

  VieneuSpeedVerdict get verdict {
    final value = rtf;
    if (value == null) return VieneuSpeedVerdict.unknown;
    if (value < realtimeBelow) return VieneuSpeedVerdict.realtime;
    if (value <= slowAbove) return VieneuSpeedVerdict.borderline;
    return VieneuSpeedVerdict.slow;
  }

  /// Ước lượng thời gian tổng hợp cho [chars] ký tự văn bản, dựa trên tốc độ
  /// nói (ms âm thanh / ký tự) và RTF đã đo. `null` khi chưa có số đo.
  Duration? estimateSynthesis(int chars) {
    final usable = _meaningful.toList();
    final value = rtf;
    if (usable.isEmpty || value == null || chars <= 0) return null;
    final totalChars = usable.fold<int>(0, (a, s) => a + s.chars);
    final totalAudio = usable.fold<int>(0, (a, s) => a + s.audioMs);
    if (totalChars <= 0) return null;
    final audioMsPerChar = totalAudio / totalChars;
    final ms = chars * audioMsPerChar * value;
    return Duration(milliseconds: math.max(0, ms.round()));
  }
}

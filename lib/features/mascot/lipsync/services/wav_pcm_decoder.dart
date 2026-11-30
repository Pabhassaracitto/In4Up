// lib/features/mascot/lipsync/services/wav_pcm_decoder.dart
//
// LS-P0-5 — Giải mã nhanh RIFF/WAV (PCM 16-bit LE hoặc IEEE Float 32-bit LE)
// sang mẫu mono chuẩn hóa [-1..1] để `TieredTimingEngine.buildPcmAnchored`
// (Tầng A1) neo khẩu hình vào bao năng lượng thật của Piper / VieNeu / WAV cache.
//
// Nếu file là MP3 / định dạng nén hoặc header hỏng → trả `null` an toàn (không
// ném lỗi) để coordinator tự lùi xuống Tầng C (`clause_illustrative`) mà không
// chặn âm thanh TTS. Pure Dart (`dart:typed_data` + `dart:io`), không FFI.

import 'dart:io';
import 'dart:typed_data';

class DecodedWavPcm {
  final List<double> samples;
  final int sampleRate;
  final int durationMs;

  const DecodedWavPcm({
    required this.samples,
    required this.sampleRate,
    required this.durationMs,
  });
}

/// Đọc và giải mã bytes WAV sang mono [-1..1]. Trả `null` nếu không phải WAV PCM/Float.
DecodedWavPcm? decodeWavPcmBytes(Uint8List bytes) {
  if (bytes.length < 44) return null;
  // 'RIFF' .... 'WAVE'
  if (bytes[0] != 0x52 ||
      bytes[1] != 0x49 ||
      bytes[2] != 0x46 ||
      bytes[3] != 0x46 ||
      bytes[8] != 0x57 ||
      bytes[9] != 0x41 ||
      bytes[10] != 0x56 ||
      bytes[11] != 0x45) {
    return null;
  }

  final bd = ByteData.sublistView(bytes);
  int? audioFormat;
  int? numChannels;
  int? sampleRate;
  int? bitsPerSample;
  int? dataOffset;
  int? dataSize;

  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final c0 = bytes[offset];
    final c1 = bytes[offset + 1];
    final c2 = bytes[offset + 2];
    final c3 = bytes[offset + 3];
    final chunkSize = bd.getUint32(offset + 4, Endian.little);
    final payload = offset + 8;
    if (payload > bytes.length) break;

    // 'fmt '
    if (c0 == 0x66 && c1 == 0x6D && c2 == 0x74 && c3 == 0x20) {
      if (chunkSize >= 16 && payload + 16 <= bytes.length) {
        audioFormat = bd.getUint16(payload, Endian.little);
        numChannels = bd.getUint16(payload + 2, Endian.little);
        sampleRate = bd.getUint32(payload + 4, Endian.little);
        bitsPerSample = bd.getUint16(payload + 14, Endian.little);
      }
    } else if (c0 == 0x64 && c1 == 0x61 && c2 == 0x74 && c3 == 0x61) {
      // 'data'
      dataOffset = payload;
      final available = bytes.length - payload;
      dataSize = chunkSize <= available ? chunkSize : available;
      break;
    }

    final padded = chunkSize.isOdd ? chunkSize + 1 : chunkSize;
    final next = payload + padded;
    if (next <= offset) break;
    offset = next;
  }

  if (audioFormat == null ||
      numChannels == null ||
      numChannels <= 0 ||
      sampleRate == null ||
      sampleRate <= 0 ||
      bitsPerSample == null ||
      dataOffset == null ||
      dataSize == null ||
      dataSize <= 0) {
    return null;
  }

  // Format 1 = PCM int, Format 3 = IEEE float.
  if (audioFormat == 1 && bitsPerSample == 16) {
    final bytesPerFrame = 2 * numChannels;
    final frameCount = dataSize ~/ bytesPerFrame;
    if (frameCount <= 0) return null;
    final out = List<double>.filled(frameCount, 0.0);
    for (var i = 0; i < frameCount; i++) {
      final base = dataOffset + i * bytesPerFrame;
      var sum = 0.0;
      for (var ch = 0; ch < numChannels; ch++) {
        sum += bd.getInt16(base + ch * 2, Endian.little) / 32768.0;
      }
      out[i] = (sum / numChannels).clamp(-1.0, 1.0);
    }
    final durationMs = (frameCount * 1000) ~/ sampleRate;
    return DecodedWavPcm(
      samples: out,
      sampleRate: sampleRate,
      durationMs: durationMs > 0 ? durationMs : 1,
    );
  }

  if (audioFormat == 3 && bitsPerSample == 32) {
    final bytesPerFrame = 4 * numChannels;
    final frameCount = dataSize ~/ bytesPerFrame;
    if (frameCount <= 0) return null;
    final out = List<double>.filled(frameCount, 0.0);
    for (var i = 0; i < frameCount; i++) {
      final base = dataOffset + i * bytesPerFrame;
      var sum = 0.0;
      for (var ch = 0; ch < numChannels; ch++) {
        final v = bd.getFloat32(base + ch * 4, Endian.little);
        if (v.isFinite) sum += v;
      }
      out[i] = (sum / numChannels).clamp(-1.0, 1.0);
    }
    final durationMs = (frameCount * 1000) ~/ sampleRate;
    return DecodedWavPcm(
      samples: out,
      sampleRate: sampleRate,
      durationMs: durationMs > 0 ? durationMs : 1,
    );
  }

  return null;
}

/// Đọc file WAV trên đĩa (giới hạn 16 MB để tránh giữ RAM vô ích).
Future<DecodedWavPcm?> decodeWavPcmFile(
  String filePath, {
  int maxBytes = 16 * 1024 * 1024,
}) async {
  try {
    final file = File(filePath);
    if (!await file.exists()) return null;
    final len = await file.length();
    if (len < 44 || len > maxBytes) return null;
    final bytes = await file.readAsBytes();
    return decodeWavPcmBytes(bytes);
  } catch (_) {
    return null;
  }
}

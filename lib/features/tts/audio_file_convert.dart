// lib/features/tts/audio_file_convert.dart
//
// TTS-MP3-EXPORT-001 (THƯ-43) — cổng chuyển đổi định dạng âm thanh dùng
// CHUNG cho «Tạo bản đọc» và «Lưu bài đọc thành âm thanh» (Web Reader qua
// `TtsService.synthesizeToFile`).
//
// Vì sao có file này (không viết riêng ở từng nơi):
//   * Trước đây mỗi lối đi một đường: «Tạo bản đọc» tự mã hoá MP3/M4A còn
//     `synthesizeToFile` chỉ ghi nguyên byte của engine (VieNeu/Piper → WAV,
//     Edge → MP3) — người dùng không chọn được MP3 khi engine gốc là WAV.
//   * File này gom đúng MỘT chỗ: tham số codec (`libmp3lame` cho MP3 — cùng
//     bộ mã hoá tính năng Media đang dùng qua `FfmpegRunner`) và phép kiểm
//     "đây có thật là MP3 không" trước khi báo thành công. Kiểm này là thứ
//     bắt lỗi "chỉ đổi đuôi": file WAV đặt tên `.mp3` hoặc file rỗng/cắt cụt
//     đều bị từ chối, không được tính là xuất MP3 thành công (THƯ-43 §3–4).
//
// Không thêm dependency/native binary mới: chạy qua `FfmpegRunner` sẵn có
// (mobile: FFmpegKit đóng gói sẵn; desktop: binary hệ thống/app tự cài).
// Máy không có FFmpeg hoặc bản build thiếu `libmp3lame` thì hàm trả null —
// lớp gọi quyết định báo gì cho người dùng, KHÔNG tự đổi sang định dạng khác
// rồi báo là MP3.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:in4up_stt/utils/src/ffmpeg_runner.dart';

export 'package:in4up_stt/utils/src/ffmpeg_runner.dart'
    show FfmpegCancelToken, FfmpegRunResult;

/// Runner chạy FFmpeg — tiêm vào được để test bằng runner giả (không cần máy).
typedef AudioConvertRunner = Future<FfmpegRunResult> Function(
  List<String> args, {
  FfmpegCancelToken? token,
});

Future<FfmpegRunResult> _defaultRunner(
  List<String> args, {
  FfmpegCancelToken? token,
}) =>
    FfmpegRunner.run(args, token: token);

/// Codec MP3 cho giọng nói: LAME VBR `-q:a 4` (~165 kbps). Cùng bậc với
/// preset giọng nói của Media Tools (`-q:a 3`); giữ nguyên mức đã dùng ở
/// «Tạo bản đọc» từ trước tới nay để không đổi chất lượng ngầm.
const List<String> kMp3VoiceCodecArgs = <String>[
  '-c:a',
  'libmp3lame',
  '-q:a',
  '4',
];

/// Có phải đầu file MP3 thật không (thuần, để test).
///
/// Chấp nhận: thẻ ID3v2 (`ID3`) ở đầu, hoặc frame MPEG Audio đồng bộ ngay từ
/// byte đầu (11 bit sync = 1, version không reserved, layer không reserved).
/// File WAV/MP4/rỗng/trưng cầu đều trả false.
bool hasMp3Header(Uint8List bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0x49 && // I
      bytes[1] == 0x44 && // D
      bytes[2] == 0x33) {
    // '3'
    return true;
  }
  if (bytes.length < 2) return false;
  final b0 = bytes[0];
  final b1 = bytes[1];
  if (b0 != 0xFF || (b1 & 0xE0) != 0xE0) return false; // 11-bit frame sync
  final version = (b1 >> 3) & 0x03; // 01 = reserved
  final layer = (b1 >> 1) & 0x03; // 00 = reserved
  return version != 1 && layer != 0;
}

/// Có phải đầu file WAV (RIFF/WAVE) không (thuần, để test).
bool hasWavHeader(Uint8List bytes) =>
    bytes.length >= 12 &&
    bytes[0] == 0x52 && // R
    bytes[1] == 0x49 && // I
    bytes[2] == 0x46 && // F
    bytes[3] == 0x46 && // F
    bytes[8] == 0x57 && // W
    bytes[9] == 0x41 && // A
    bytes[10] == 0x56 && // V
    bytes[11] == 0x45; // E

/// Có phải đầu file MP4/M4A (box `ftyp`) không (thuần, để test).
bool hasM4aHeader(Uint8List bytes) =>
    bytes.length >= 8 &&
    bytes[4] == 0x66 && // f
    bytes[5] == 0x74 && // t
    bytes[6] == 0x79 && // y
    bytes[7] == 0x70; // p

/// Đọc tối đa [maxBytes] đầu file và kiểm theo [headerCheck]; file phải có
/// dung lượng tối thiểu [minBytes] (chặn file rỗng/cụt vài trăm byte mà
/// FFmpeg có thể để lại khi lỗi giữa chừng).
Future<bool> _looksLikeAudioFile(
  String path,
  bool Function(Uint8List) headerCheck, {
  int minBytes = 1024,
  int maxBytes = 4096,
}) async {
  try {
    final file = File(path);
    if (!await file.exists()) return false;
    if (await file.length() < minBytes) return false;
    final raf = await file.open();
    try {
      final head = await raf.read(maxBytes);
      return headerCheck(head);
    } finally {
      await raf.close();
    }
  } catch (_) {
    return false;
  }
}

/// File tại [path] có phải MP3 mã hoá thật (đầu file đúng + đủ lớn) không?
Future<bool> looksLikeMp3File(String path) =>
    _looksLikeAudioFile(path, hasMp3Header);

/// File tại [path] có phải WAV đúng định dạng không?
Future<bool> looksLikeWavFile(String path) =>
    _looksLikeAudioFile(path, hasWavHeader);

/// File tại [path] có phải M4A (MP4 container) không?
Future<bool> looksLikeM4aFile(String path) =>
    _looksLikeAudioFile(path, hasM4aHeader);

/// Ước lượng dung lượng MP3 (byte) cho [durationMs] ở [kbps] — để báo trước
/// cho người dùng khi có điều kiện (THƯ-43 §3). Chỉ là ước lượng VBR.
int estimateMp3Bytes(int durationMs, {int kbps = 165}) =>
    (durationMs * kbps * 1000 / 8 / 1000).round();

/// Mã hoá [inputPath] thành MP3 tại [outputPath] bằng `libmp3lame`.
///
/// Trả về [outputPath] chỉ khi FFmpeg báo thành công VÀ file đầu ra qua
/// `looksLikeMp3File` (đầu file MP3 thật + độ lớn hợp lý). Mọi trường hợp
/// còn lại (không có FFmpeg, thiếu encoder, lỗi, huỷ, file hỏng) đều trả
/// null và dọn file dở dang — lớp gọi KHÔNG được suy ra "MP3 xong" từ đuôi.
Future<String?> convertAudioToMp3({
  required String inputPath,
  required String outputPath,
  FfmpegCancelToken? token,
  AudioConvertRunner? runner,
}) async {
  final run = runner ?? _defaultRunner;
  try {
    final result = await run(
      [
        '-y',
        '-hide_banner',
        '-i',
        inputPath,
        '-vn',
        ...kMp3VoiceCodecArgs,
        outputPath,
      ],
      token: token,
    );
    if (result.success && await looksLikeMp3File(outputPath)) {
      return outputPath;
    }
    debugPrint(
        '⚠️ Xuất MP3 thất bại: ${result.cancelled ? 'đã huỷ' : result.output}');
  } catch (e) {
    debugPrint('⚠️ Xuất MP3 thất bại: $e');
  }
  try {
    await File(outputPath).delete();
  } catch (_) {}
  return null;
}

/// Chuyển [inputPath] (MP3/M4A/…) thành WAV PCM 16-bit tại [outputPath].
/// Đối xứng với [convertAudioToMp3] cho trường hợp người dùng chủ động chọn
/// WAV khi engine gốc chỉ xuất MP3 (Edge).
Future<String?> convertAudioToWav({
  required String inputPath,
  required String outputPath,
  FfmpegCancelToken? token,
  AudioConvertRunner? runner,
}) async {
  final run = runner ?? _defaultRunner;
  try {
    final result = await run(
      [
        '-y',
        '-hide_banner',
        '-i',
        inputPath,
        '-vn',
        '-c:a',
        'pcm_s16le',
        outputPath,
      ],
      token: token,
    );
    if (result.success && await looksLikeWavFile(outputPath)) {
      return outputPath;
    }
    debugPrint(
        '⚠️ Xuất WAV thất bại: ${result.cancelled ? 'đã huỷ' : result.output}');
  } catch (e) {
    debugPrint('⚠️ Xuất WAV thất bại: $e');
  }
  try {
    await File(outputPath).delete();
  } catch (_) {}
  return null;
}

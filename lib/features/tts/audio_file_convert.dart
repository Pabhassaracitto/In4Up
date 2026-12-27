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
//     bộ mã hoá tính năng Media đang dùng qua `FfmpegRunner`), phép kiểm
//     file đầu ra, và quy ước đặt chỗ/không-ghi-đè khi xuất file.
//
// Nghiêm thu vòng 2 của HUB (điểm 1+4) siết lại hai chuyện:
//   * KHÔNG ghi đè/xoá dữ liệu người dùng: mọi file tạm nằm trong thư mục
//     job RIÊNG của từng lượt (`createTemp`, chỉ xoá đúng thư mục đó); file
//     đích được ĐẶT CHỖ độc quyền trước (`reserveUniqueAudioFile` — tạo
//     placeholder bằng `exclusive: true`, hết tên thì ném lỗi chứ không
//     lẳng lặng ghi đè), rồi mới chép kết quả đã kiểm vào chỗ đã đặt.
//   * Kiểm header chỉ là bước SƠ BỘ (bắt lỗi đổi đuôi/rỗng), KHÔNG phải
//     chứng nhận MP3 nghe được: `probeAudioFile` còn chạy FFmpeg GIẢI MÃ
//     thử (muxer `null`) và đối chiếu thời lượng đọc được — file chỉ có thẻ
//     ID3, file cụt, file decode không ra tiếng đều bị từ chối khi máy có
//     FFmpeg. Máy không có FFmpeg thì chỉ còn kiểm header (ghi rõ ở từng
//     hàm), và lớp gọi không được mô tả mức kiểm đó là "đã chứng minh".
//
// Không thêm dependency/native binary mới: chạy qua `FfmpegRunner` sẵn có
// (mobile: FFmpegKit đóng gói sẵn; desktop: binary hệ thống/app tự cài).
// Máy không có FFmpeg hoặc bản build thiếu `libmp3lame` thì hàm chuyển đổi
// trả null — lớp gọi quyết định báo gì, KHÔNG tự đổi sang định dạng khác
// rồi báo là MP3.

import 'dart:io';
import 'dart:math' as math;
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

// ── Kiểm đầu file (SƠ BỘ — bắt đổi đuôi/rỗng, không chứng minh decode) ─────

/// Có phải đầu file MP3 đúng dạng không (thuần, để test).
///
/// Chấp nhận: thẻ ID3v2 (`ID3`) ở đầu, hoặc frame MPEG Audio đồng bộ ngay từ
/// byte đầu (11 bit sync = 1, version không reserved, layer không reserved).
/// File WAV/MP4/rỗng đều trả false. LƯU Ý: thẻ ID3 tự tạo vài trăm byte giả
/// cũng qua được hàm này — muốn khẳng định "nghe được" phải qua
/// `probeAudioFile` (giải mã thử).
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

/// Thời lượng WAV (ms) suy từ header + dung lượng file (thuần, để test).
/// Trả null khi header không đủ dữ kiện (byteRate/dataSize = 0).
int? wavDurationMsFromHeader(Uint8List head, int fileSize) {
  if (head.length < 44 || !hasWavHeader(head)) return null;
  final bd = ByteData.sublistView(head);
  final byteRate = bd.getUint32(28, Endian.little);
  final dataSize = bd.getUint32(40, Endian.little);
  if (byteRate <= 0 || dataSize <= 0) return null;
  // File cụt (dataSize khai lớn hơn thực có): dùng phần thực có.
  final actualData = math.min(dataSize, math.max(0, fileSize - 44));
  return (actualData * 1000) ~/ byteRate;
}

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

/// Kiểm SƠ BỘ: đầu file đúng dạng MP3 + đủ lớn. KHÔNG chứng minh decode được
/// (xem `probeAudioFile`).
Future<bool> looksLikeMp3File(String path) =>
    _looksLikeAudioFile(path, hasMp3Header);

/// Kiểm SƠ BỘ: đầu file đúng dạng WAV + đủ lớn.
Future<bool> looksLikeWavFile(String path) =>
    _looksLikeAudioFile(path, hasWavHeader);

/// Kiểm SƠ BỘ: đầu file đúng dạng M4A + đủ lớn.
Future<bool> looksLikeM4aFile(String path) =>
    _looksLikeAudioFile(path, hasM4aHeader);

// ── Giải mã thử (mạnh hơn header: bắt file giả/cụt không phát được) ────────

/// Mốc `time=HH:MM:SS.xx` CUỐI CÙNG trong output FFmpeg → ms (thuần, để test).
/// FFmpeg in dòng thống kê tiến trình; dòng cuối là tổng đã giải mã.
int? parseFfmpegLastTimeMs(String output) {
  final re = RegExp(r'time=(\d+):(\d+):(\d+(?:\.\d+)?)');
  final matches = re.allMatches(output).toList(growable: false);
  if (matches.isEmpty) return null;
  final m = matches.last;
  final h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2)!);
  final sec = double.parse(m.group(3)!);
  return (h * 3600000 + min * 60000 + (sec * 1000).round());
}

/// Thời lượng [actualMs] có khớp [expectedMs] trong dung sai không (thuần).
///
/// THƯ-43 vòng 5 (HUB nghiệm thu): dung sai tuyệt đối lớn (trước đây tối
/// thiểu 2 giây) nuốt mất cắt cụt ở audio ngắn — câu 1 giây chỉ còn 250ms
/// vẫn được chấp nhận. Dung sai giờ gồm hai lớp, lấy từ sai số thực của
/// encoder/decoder chứ không tuỳ ý:
///   * Cắt cụt đáng kể: [actualMs] dưới 60% kỳ vọng ⇒ từ chối ở MỌI thang
///     thời lượng. Đệm khởi đầu của MP3 (priming ~1105 mẫu + đệm khung
///     1152 mẫu) chỉ LÀM DÀI thêm; giải mã hợp lệ không bao giờ ngắn hơn
///     kỳ vọng đáng kể.
///   * Sai số đệm: dung sai = max(350ms, 5% kỳ vọng). 350ms phủ priming +
///     tối đa ~2 khung ở mẫu 8kHz (≈280ms trường hợp xấu nhất; ở 16kHz
///     ≈140ms, ở 44,1kHz ≈50ms) — đủ rộng cho file hợp lệ, đủ hẹp để bắt
///     cụt ở thang 0,25–2 giây.
bool durationWithinTolerance(int actualMs, int expectedMs) {
  if (expectedMs <= 0) return actualMs > 0;
  if (actualMs < (expectedMs * 0.6).round()) return false;
  final tolerance = math.max(350, (expectedMs * 0.05).round());
  return (actualMs - expectedMs).abs() <= tolerance;
}

/// Giải mã thử file bằng FFmpeg (muxer `null`, không ghi ra đĩa) và đọc
/// thời lượng đã giải mã từ output. Null khi chạy lỗi/không đọc được mốc.
Future<int?> probeDecodeDurationMs(
  String path, {
  AudioConvertRunner? runner,
  FfmpegCancelToken? token,
}) async {
  try {
    if (runner == null) {
      // Đường thật: callback tiến trình của FfmpegRunner (kit: Statistics;
      // desktop: `-progress pipe:2`) — mốc cuối = thời lượng đã giải mã,
      // không phụ thuộc chữ `time=` có nằm trong log tail hay không.
      int? elapsedMs;
      final result = await FfmpegRunner.run(
        ['-hide_banner', '-nostdin', '-i', path, '-vn', '-f', 'null', '-'],
        token: token,
        onElapsed: (ms) => elapsedMs = ms,
      );
      if (!result.success) return null;
      if (elapsedMs != null && elapsedMs! > 0) return elapsedMs;
      return parseFfmpegLastTimeMs(result.output);
    }
    // Runner tiêm vào (test): không có callback tiến trình — parse output.
    final result = await runner(
      ['-hide_banner', '-nostdin', '-i', path, '-vn', '-f', 'null', '-'],
      token: token,
    );
    if (!result.success) return null;
    return parseFfmpegLastTimeMs(result.output);
  } catch (_) {
    return null;
  }
}

/// Mức xác minh của một file đầu ra (THƯ-43 vòng 3 — Hub yêu cầu nói rõ
/// mức kiểm, không để "chỉ header" bị hiểu nhầm là đã chứng minh phát được):
///   * [decoded]: đã giải mã thử bằng FFmpeg (MP3/M4A) hoặc đã đọc trực tiếp
///     được PCM + thời lượng khớp (WAV) — tương đương mạnh nhất máy làm được.
///   * [headerOnly]: thiết bị KHÔNG có FFmpeg nên chỉ kiểm được đầu file +
///     độ lớn. Mức này CHƯA chứng minh file phát được — lớp gọi muốn chặt
///     thì tự quyết định dựa trên mức này (và log lại).
///   * [invalid]: hỏng/thiếu/không khớp thời lượng kỳ vọng.
enum AudioProbeResult { decoded, headerOnly, invalid }

/// Kiểm file đầu ra và trả MỨC xác minh (xem [AudioProbeResult]).
///
/// [forceHeaderOnly] chỉ dùng cho test mô phỏng máy thiếu decoder: ép bỏ
/// qua bước giải mã thử để pin hành vi "thiếu FFmpeg ⇒ headerOnly".
Future<AudioProbeResult> probeAudioFileDetailed(
  String path,
  String ext, {
  int? expectedDurationMs,
  AudioConvertRunner? runner,
  bool forceHeaderOnly = false,
}) async {
  final okHeader = await _looksLikeAudioFile(
    path,
    ext == 'mp3'
        ? hasMp3Header
        : ext == 'm4a'
            ? hasM4aHeader
            : hasWavHeader,
  );
  if (!okHeader) return AudioProbeResult.invalid;
  if (ext == 'wav') {
    // PCM đọc trực tiếp được: header + thời lượng suy từ header là toàn bộ
    // phép kiểm cần thiết (không cần FFmpeg, không qua muxer trung gian).
    try {
      final file = File(path);
      final raf = await file.open();
      Uint8List head;
      try {
        head = await raf.read(64);
      } finally {
        await raf.close();
      }
      final ms = wavDurationMsFromHeader(head, await file.length());
      if (ms == null || ms <= 0) return AudioProbeResult.invalid;
      final ok = expectedDurationMs == null ||
          durationWithinTolerance(ms, expectedDurationMs);
      return ok ? AudioProbeResult.decoded : AudioProbeResult.invalid;
    } catch (_) {
      return AudioProbeResult.invalid;
    }
  }
  // mp3/m4a: chỉ giải mã thử mới nói được "phát được".
  final canProbe =
      !forceHeaderOnly && (runner != null || await FfmpegRunner.isAvailable());
  if (!canProbe) {
    debugPrint('ℹ️ Probe: thiếu FFmpeg nên chỉ kiểm header (chưa xác minh '
        'giải mã) cho file này — mức headerOnly, không phải decoded.');
    return AudioProbeResult.headerOnly;
  }
  final ms = await probeDecodeDurationMs(path, runner: runner);
  if (ms == null || ms <= 0) return AudioProbeResult.invalid;
  final ok = expectedDurationMs == null ||
      durationWithinTolerance(ms, expectedDurationMs);
  return ok ? AudioProbeResult.decoded : AudioProbeResult.invalid;
}

/// Kiểm file đầu ra ở mức MẠNH NHẤT (bọc [probeAudioFileDetailed]): chỉ
/// `true` khi [AudioProbeResult.decoded] — tức đã giải mã thử thành công
/// (hoặc WAV đã đọc trực tiếp được PCM + thời lượng khớp).
///
/// THƯ-43 vòng 5 (HUB nghiệm thu): bản bool trước đây trả `true` cả ở mức
/// [AudioProbeResult.headerOnly], khiến nơi gọi dễ nhầm "kiểm header" với
/// "đã chứng minh phát được". Đường gọi nào CHỈ CẦN mức header (máy thiếu
/// decoder) phải dùng bản detailed, tự quyết định và ghi log đúng mức —
/// không đi qua hàm này.
Future<bool> probeAudioFile(
  String path,
  String ext, {
  int? expectedDurationMs,
  AudioConvertRunner? runner,
  bool forceHeaderOnly = false,
}) async =>
    await probeAudioFileDetailed(
          path,
          ext,
          expectedDurationMs: expectedDurationMs,
          runner: runner,
          forceHeaderOnly: forceHeaderOnly,
        ) ==
        AudioProbeResult.decoded;

// ── Đặt chỗ đích độc quyền (không ghi đè, không âm thầm dùng lại tên) ──────

/// Đặt chỗ một đường dẫn chưa có người dùng tới cho file xuất: thử
/// [desiredPath], rồi chèn " (2)", " (3)"… — mỗi ứng viên được TẠO ĐỘC QUYỀN
/// (`exclusive: true`, placeholder rỗng) nên hai lượt chạy đồng thời không
/// bao giờ chọn trùng một tên, và file người dùng đã có không bao giờ bị
/// chạm. Hết [maxTries] tên thì ném [FileSystemException] — lớp gọi phải báo
/// lỗi rõ ràng, không ghi đè.
Future<File> reserveUniqueAudioFile(
  String desiredPath, {
  int maxTries = 1000,
}) async {
  final dot = desiredPath.lastIndexOf('.');
  final slash = math.max(desiredPath.lastIndexOf('/'),
      desiredPath.lastIndexOf(Platform.pathSeparator));
  final hasExt = dot > slash + 1;
  final stem = hasExt ? desiredPath.substring(0, dot) : desiredPath;
  final ext = hasExt ? desiredPath.substring(dot) : '';
  for (var n = 1; n <= maxTries; n++) {
    final candidate = n == 1 ? desiredPath : '$stem ($n)$ext';
    try {
      return await File(candidate).create(exclusive: true);
    } on FileSystemException {
      continue; // đã có người giữ tên này — thử tên kế tiếp
    }
  }
  throw FileSystemException(
      'Không đặt được tên file trống (đã thử $maxTries tên)', desiredPath);
}

/// Chép file tạm [tempPath] (do chính job này tạo trong thư mục job) vào
/// placeholder [reserved] đã đặt chỗ độc quyền. Thất bại ⇒ xoá placeholder
/// (file job sở hữu) và trả false — không để lại file rỗng/hỏng làm kết quả.
Future<bool> publishAudioToReserved({
  required File reserved,
  required String tempPath,
}) async {
  try {
    await File(tempPath).copy(reserved.path);
    return true;
  } catch (e) {
    debugPrint('⚠️ Không ghi được file xuất: $e');
    try {
      await reserved.delete();
    } catch (_) {}
    return false;
  }
}

/// Xoá im lặng (best-effort) các file trong [files] — chỉ dùng cho file do
/// chính lượt hiện tại sở hữu (placeholder đã đặt chỗ / thư mục công việc).
Future<void> discardFilesQuietly(Iterable<File> files) async {
  for (final f in files) {
    try {
      await f.delete();
    } catch (_) {}
  }
}

/// Bọc vòng đời của bộ file đã đặt chỗ [reservedFiles] (THƯ-43 vòng 4):
/// chạy [body]; nếu [body] hoàn thành bình thường thì coi như ĐÃ PHÁT HÀNH
/// (giữ nguyên các file). Mọi ném lỗi — assemble/encode/publish hỏng, huỷ
/// giữa chừng — đều thu hồi: xoá đúng các file đã đặt chỗ và [workDir] (nếu
/// có), rồi ném tiếp nguyên lỗi. Nhờ vậy không còn đường ném lỗi nào sót
/// lại placeholder rỗng trong thư mục người dùng.
Future<T> runWithReservedOutputs<T>({
  required List<File> reservedFiles,
  Directory? workDir,
  required Future<T> Function() body,
}) async {
  var published = false;
  try {
    final result = await body();
    published = true;
    return result;
  } finally {
    if (!published) {
      await discardFilesQuietly(reservedFiles);
      if (workDir != null) {
        try {
          await workDir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }
}

// ── Chuyển đổi ─────────────────────────────────────────────────────────────

/// Ước lượng dung lượng MP3 (byte) cho [durationMs] ở [kbps] — để báo trước
/// cho người dùng khi có điều kiện (THƯ-43 §3). Chỉ là ước lượng VBR.
int estimateMp3Bytes(int durationMs, {int kbps = 165}) =>
    (durationMs * kbps / 8).round();

/// Mã hoá [inputPath] thành MP3 tại [outputPath] bằng `libmp3lame`, rồi GIẢI
/// MÃ THỬ đầu ra (và đối chiếu [expectedDurationMs] khi có).
///
/// Trả về [outputPath] chỉ khi mọi bước qua. Còn lại trả null và dọn file đầu
/// ra (file tạm do job sở hữu) — lớp gọi KHÔNG được suy ra "MP3 xong" từ
/// đuôi file. [outputPath] phải nằm trong thư mục job riêng của lớp gọi.
Future<String?> convertAudioToMp3({
  required String inputPath,
  required String outputPath,
  int? expectedDurationMs,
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
    if (result.success &&
        await looksLikeMp3File(outputPath) &&
        await probeAudioFile(
          outputPath,
          'mp3',
          expectedDurationMs: expectedDurationMs,
          runner: runner,
        )) {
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

/// Chuyển [inputPath] (MP3/M4A/…) thành WAV PCM 16-bit tại [outputPath],
/// đối xứng với [convertAudioToMp3] cho trường hợp người dùng chủ động chọn
/// WAV khi engine gốc chỉ xuất MP3 (Edge). Đầu ra được kiểm header + thời
/// lượng suy từ header (khớp [expectedDurationMs] khi có).
Future<String?> convertAudioToWav({
  required String inputPath,
  required String outputPath,
  int? expectedDurationMs,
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
    if (result.success &&
        await probeAudioFile(
          outputPath,
          'wav',
          expectedDurationMs: expectedDurationMs,
          runner: runner,
        )) {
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

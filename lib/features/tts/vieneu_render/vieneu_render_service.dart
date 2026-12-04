// lib/features/tts/vieneu_render/vieneu_render_service.dart
//
// PSRC-VIENEU-RENDER — "Tạo bản đọc": tổng hợp TRƯỚC cả văn bản bằng
// VieNeu-TTS thành một file nghe (MP3, dự phòng M4A/WAV) kèm phụ đề theo câu
// (`.lrc` cho tab Nghe, `.srt` để xuất).
//
// Vì sao: VieNeu sinh âm thanh tự hồi quy trên CPU; trên nhiều máy tạo chậm
// hơn tốc độ phát ⇒ đọc trực tiếp bị ngắt giữa các câu (xem
// PSRC-VIENEU-SPEED / VieneuSpeedStats). Render trước biến điểm yếu đó thành
// "chờ một lần, nghe trơn nhiều lần" — đúng chỗ mạnh của VieNeu (giọng đẹp,
// giọng clone).
//
// Thiết kế:
//   * Chia đoạn bằng CÙNG `chunkTextForTts(…, kVieneuTtsChunkChars)` với đọc
//     trực tiếp ⇒ đoạn nào đã nghe (còn trong TtsCache) được dùng lại.
//   * Mỗi đoạn ghi thành `chunk_NNNN.wav` trong thư mục job theo
//     [renderJobKey] ⇒ bị gián đoạn (thoát app, huỷ) thì bấm lại sẽ chạy TIẾP.
//   * Ghép bằng ghi tuần tự ra đĩa (không giữ cả bài trong RAM), chèn
//     [kVieneuRenderGapMs] lặng giữa các câu, ghi mốc thời gian ⇒ phụ đề khớp.
//   * Mã hoá bằng FFmpegKit có sẵn trong app (libmp3lame — cùng bộ mã hoá
//     tính năng Media đang dùng); MP3 hỏng thì thử AAC/M4A; không có FFmpeg
//     (desktop chưa cài) thì giữ WAV.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:in4up_stt/utils/src/ffmpeg_runner.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../screens/listen_mode/models/recent_audio.dart';
import '../../../screens/listen_mode/services/recent_audio_service.dart';
import '../cache/tts_cache.dart';
import '../engines/vieneu_tts_engine.dart';
import '../tts_service.dart';
import '../tts_text_chunker.dart';
import '../vieneu_speed_stats.dart';
import 'vieneu_render_timeline.dart';

/// Định dạng file đầu ra.
enum VieneuRenderFormat { mp3, m4a }

/// Giai đoạn của một lần tạo bản đọc.
enum VieneuRenderPhase { preparing, synthesizing, assembling, encoding, done }

@immutable
class VieneuRenderProgress {
  const VieneuRenderProgress({
    required this.phase,
    required this.done,
    required this.total,
    required this.elapsed,
    this.remaining,
    this.reusedChunks = 0,
  });

  final VieneuRenderPhase phase;
  final int done;
  final int total;
  final Duration elapsed;

  /// Ước lượng thời gian còn lại (null khi chưa đủ dữ liệu).
  final Duration? remaining;

  /// Số đoạn lấy lại từ lần chạy trước / cache (không phải tổng hợp lại).
  final int reusedChunks;

  double get fraction => total <= 0 ? 0 : (done / total).clamp(0.0, 1.0);
}

@immutable
class VieneuRenderOutput {
  const VieneuRenderOutput({
    required this.audioPath,
    required this.lrcPath,
    required this.srtPath,
    required this.title,
    required this.durationMs,
    required this.chunkCount,
    required this.format,
  });

  final String audioPath;
  final String lrcPath;
  final String srtPath;
  final String title;
  final int durationMs;
  final int chunkCount;

  /// Phần mở rộng thực tế ('mp3' / 'm4a' / 'wav').
  final String format;
}

/// Lỗi có [message] là CHUỖI NGUỒN tiếng Việt (UI dịch qua `uiText`) và
/// [detail] kỹ thuật nguyên văn (không dịch).
class VieneuRenderException implements Exception {
  const VieneuRenderException(this.message, {this.detail});

  final String message;
  final String? detail;

  @override
  String toString() => detail == null ? message : '$message ($detail)';
}

class VieneuRenderService {
  VieneuRenderService({
    VieneuTtsEngine? engine,
    TtsService? ttsService,
    TtsCache? cache,
    Future<Directory> Function()? documentsDir,
  })  : _engine = engine ?? VieneuTtsEngine.instance,
        _tts = ttsService ?? TtsService(),
        _cache = cache ?? TtsCache(),
        _documentsDir = documentsDir ?? getApplicationDocumentsDirectory;

  static final VieneuRenderService instance = VieneuRenderService();

  /// Thư mục (trong Documents) chứa các bản đọc đã tạo.
  static const String outputDirName = 'vieneu_renders';

  final VieneuTtsEngine _engine;
  final TtsService _tts;
  final TtsCache _cache;
  final Future<Directory> Function() _documentsDir;

  bool _running = false;
  bool get isRunning => _running;

  /// Tạo bản đọc từ [text]. Ném [VieneuRenderException] khi không thể.
  ///
  /// [cancel] huỷ được giữa chừng (kể cả lúc FFmpeg đang mã hoá); các đoạn
  /// đã tạo được giữ lại để lần sau chạy tiếp.
  Future<VieneuRenderOutput> render({
    required String text,
    required String title,
    VieneuRenderFormat format = VieneuRenderFormat.mp3,
    void Function(VieneuRenderProgress progress)? onProgress,
    FfmpegCancelToken? cancel,
  }) async {
    if (_running) {
      throw const VieneuRenderException('Đang tạo một bản đọc khác — chờ xong rồi thử lại.');
    }
    final source = text.trim();
    if (source.isEmpty) {
      throw const VieneuRenderException('Chưa có văn bản để tạo bản đọc.');
    }
    _running = true;
    final watch = Stopwatch()..start();
    void report(
      VieneuRenderPhase phase,
      int done,
      int total, {
      Duration? remaining,
      int reused = 0,
    }) {
      onProgress?.call(VieneuRenderProgress(
        phase: phase,
        done: done,
        total: total,
        elapsed: watch.elapsed,
        remaining: remaining,
        reusedChunks: reused,
      ));
    }

    try {
      report(VieneuRenderPhase.preparing, 0, 0);
      // Engine native dùng chung với đọc trực tiếp ⇒ dừng đọc trước.
      await _tts.stop();
      final variant = await _tts.getSelectedVieneuModelVariant();
      final persistedVoice = await _tts.getSelectedVieneuVoiceId();
      final voiceId = await _engine.resolveVoiceId(persistedVoice);
      await _engine.init(modelVariant: variant, voiceId: voiceId);
      if (!_engine.isInitialized) {
        throw VieneuRenderException(
          'VieNeu-TTS chưa sẵn sàng — kiểm tra model, từ điển và giọng trong Cài đặt.',
          detail: _engine.lastInitError ?? _engine.blockingReason,
        );
      }

      final speed = _tts.speed;
      final pitch = _tts.pitch;
      final chunks = chunkTextForTts(source, kVieneuTtsChunkChars);
      if (chunks.isEmpty) {
        throw const VieneuRenderException('Chưa có văn bản để tạo bản đọc.');
      }
      final docs = await _documentsDir();
      final outputDir = Directory(p.join(docs.path, outputDirName));
      final jobDir = Directory(p.join(
        outputDir.path,
        'jobs',
        renderJobKey(
          text: source,
          voiceId: voiceId,
          modelVariant: variant.name,
          speed: speed,
          pitch: pitch,
          chunkChars: kVieneuTtsChunkChars,
        ),
      ));
      await jobDir.create(recursive: true);

      // ── 1. Tổng hợp từng đoạn (bỏ qua đoạn đã có) ─────────────────────
      final chunkPaths = <String>[];
      var reused = 0;
      var synthesizedChars = 0;
      final synthWatch = Stopwatch();
      for (var i = 0; i < chunks.length; i++) {
        if (cancel?.isCancelled ?? false) {
          throw const VieneuRenderException('Đã huỷ — các đoạn đã tạo được giữ lại để lần sau làm tiếp.');
        }
        final chunk = chunks[i];
        final path = p.join(jobDir.path, 'chunk_${i.toString().padLeft(4, '0')}.wav');
        chunkPaths.add(path);
        final file = File(path);
        if (await _isUsableWav(file)) {
          reused++;
        } else {
          final Uint8List bytes;
          final fromCache = await _readCachedWav(
            text: chunk,
            voiceId: voiceId,
            modelVariant: variant.name,
            speed: speed,
            pitch: pitch,
          );
          if (fromCache != null) {
            bytes = fromCache;
            reused++;
          } else {
            synthWatch.start();
            final result = await _engine.synthesize(
              text: chunk,
              language: 'vi-VN',
              speed: speed,
              pitch: pitch,
              voiceId: voiceId,
            );
            synthWatch.stop();
            final audio = result.audioData;
            if (!result.isSuccess || audio == null || parseWavPcm(audio) == null) {
              throw VieneuRenderException(
                'VieNeu-TTS không tạo được một đoạn — thử lại hoặc kiểm tra giọng.',
                detail: result.error,
              );
            }
            bytes = audio;
            synthesizedChars += chunk.length;
          }
          // Ghi .part rồi đổi tên ⇒ đoạn dở dang không bao giờ bị coi là xong.
          final part = File('$path.part');
          await part.writeAsBytes(bytes, flush: true);
          await part.rename(path);
        }

        // Còn lại: ưu tiên tốc độ THỰC của lần chạy này; chưa có thì dùng
        // số đo của phiên (VieneuSpeedStats).
        Duration? remaining;
        final left = chunks.skip(i + 1).fold<int>(0, (a, c) => a + c.length);
        if (synthesizedChars > 0) {
          final msPerChar = synthWatch.elapsedMilliseconds / synthesizedChars;
          remaining = Duration(milliseconds: (left * msPerChar).round());
        } else {
          remaining = VieneuSpeedStats.instance.estimateSynthesis(left);
        }
        report(VieneuRenderPhase.synthesizing, i + 1, chunks.length,
            remaining: remaining, reused: reused);
      }

      // ── 2. Ghép thành một WAV + mốc thời gian ─────────────────────────
      report(VieneuRenderPhase.assembling, chunks.length, chunks.length, reused: reused);
      await outputDir.create(recursive: true);
      final baseName = await _uniqueBaseName(outputDir, sanitizeRenderTitle(title));
      final wavPath = p.join(outputDir.path, '$baseName.wav');
      final durations = await assembleRenderWav(chunkPaths, wavPath);
      final cues = buildRenderCues(chunks, durations);
      final totalMs = durations.fold<int>(0, (a, d) => a + d) +
          kVieneuRenderGapMs * (durations.length - 1);

      // ── 3. Mã hoá ──────────────────────────────────────────────────────
      report(VieneuRenderPhase.encoding, chunks.length, chunks.length, reused: reused);
      final encoded = await _encode(wavPath, outputDir.path, baseName, format, cancel);
      if (cancel?.isCancelled ?? false) {
        throw const VieneuRenderException('Đã huỷ — các đoạn đã tạo được giữ lại để lần sau làm tiếp.');
      }
      if (encoded != wavPath) {
        try {
          await File(wavPath).delete();
        } catch (_) {}
      }

      // ── 4. Phụ đề cạnh file nghe (tab Nghe tự nhận `.lrc` cùng tên) ────
      final audioBase = p.join(outputDir.path, p.basenameWithoutExtension(encoded));
      final lrcPath = '$audioBase.lrc';
      final srtPath = '$audioBase.srt';
      await File(lrcPath).writeAsString(buildLrc(cues, title: title), flush: true);
      await File(srtPath).writeAsString(buildSrt(cues), flush: true);

      // Xong ⇒ dọn thư mục job (đoạn đã nằm trong file nghe).
      try {
        await jobDir.delete(recursive: true);
      } catch (_) {}

      report(VieneuRenderPhase.done, chunks.length, chunks.length, reused: reused);
      return VieneuRenderOutput(
        audioPath: encoded,
        lrcPath: lrcPath,
        srtPath: srtPath,
        title: title.trim().isEmpty ? baseName : title.trim(),
        durationMs: totalMs,
        chunkCount: chunks.length,
        format: p.extension(encoded).replaceFirst('.', ''),
      );
    } finally {
      _running = false;
    }
  }

  /// Đưa bản đọc vào danh sách gần đây của tab Nghe. File nằm sẵn trong
  /// Documents (bền vững) và `.lrc` cùng tên là sidecar mà trình phát tự
  /// nạp ⇒ không cần sao chép (giống CabinListenBridge).
  Future<void> addToListenLibrary(VieneuRenderOutput output) async {
    await RecentAudioService().addOrUpdate(
      RecentAudio.fromLocalFile(
        path: output.audioPath,
        title: output.title,
        totalDuration: Duration(milliseconds: output.durationMs),
      ),
      preservePositionIfZero: true,
    );
  }

  /// Đoạn đã nghe trực tiếp trước đó (còn trong TtsCache, cùng danh tính)?
  /// Đọc trực tiếp cache theo `lang` của dòng (thường 'vi-VN', có khi 'vi')
  /// ⇒ thử cả hai.
  Future<Uint8List?> _readCachedWav({
    required String text,
    required String voiceId,
    required String modelVariant,
    required double speed,
    required double pitch,
  }) async {
    for (final language in const ['vi-VN', 'vi']) {
      try {
        final cached = await _cache.get(
          text: text,
          language: language,
          engineId: _engine.id,
          voiceId: voiceId,
          speed: speed,
          pitch: pitch,
          modelVariant: modelVariant,
        );
        if (cached == null) continue;
        final bytes = await File(cached).readAsBytes();
        if (parseWavPcm(bytes) != null) return bytes;
      } catch (_) {
        // Cache hỏng/bị dọn giữa chừng ⇒ tổng hợp lại.
      }
    }
    return null;
  }

  static Future<bool> _isUsableWav(File file) async {
    try {
      if (!await file.exists() || await file.length() <= 44) return false;
      final raf = await file.open();
      try {
        final head = await raf.read(64);
        return head.length >= 12 &&
            String.fromCharCodes(head.sublist(0, 4)) == 'RIFF' &&
            String.fromCharCodes(head.sublist(8, 12)) == 'WAVE';
      } finally {
        await raf.close();
      }
    } catch (_) {
      return false;
    }
  }

  static Future<String> _uniqueBaseName(Directory dir, String base) async {
    var candidate = base;
    var n = 2;
    bool taken(String name) => const ['mp3', 'm4a', 'wav']
        .any((ext) => File(p.join(dir.path, '$name.$ext')).existsSync());
    while (taken(candidate)) {
      candidate = '$base ($n)';
      n++;
    }
    return candidate;
  }

  /// Ghép các WAV đoạn thành [outPath] (ghi tuần tự, không giữ cả bài trong
  /// RAM), chèn [kVieneuRenderGapMs] lặng giữa hai đoạn; trả thời lượng (ms)
  /// từng đoạn. Mọi đoạn phải cùng sample rate / số kênh / độ sâu bit.
  @visibleForTesting
  static Future<List<int>> assembleRenderWav(List<String> chunkPaths, String outPath) async {
    final out = await File(outPath).open(mode: FileMode.write);
    final durations = <int>[];
    int? sampleRate;
    int? channels;
    int? bits;
    var dataBytes = 0;
    try {
      await out.writeFrom(Uint8List(44)); // header điền sau
      for (var i = 0; i < chunkPaths.length; i++) {
        final bytes = await File(chunkPaths[i]).readAsBytes();
        final info = parseWavPcm(bytes);
        if (info == null) {
          throw VieneuRenderException(
            'Một đoạn âm thanh bị hỏng — bấm Tạo lại để tạo lại đoạn đó.',
            detail: p.basename(chunkPaths[i]),
          );
        }
        if (sampleRate == null) {
          sampleRate = info.sampleRate;
          channels = info.channels;
          bits = info.bitsPerSample;
        } else if (info.sampleRate != sampleRate ||
            info.channels != channels ||
            info.bitsPerSample != bits) {
          // Đoạn lệch định dạng (vd. đổi model giữa chừng) ⇒ xoá để tạo lại.
          try {
            await File(chunkPaths[i]).delete();
          } catch (_) {}
          throw VieneuRenderException(
            'Một đoạn âm thanh bị hỏng — bấm Tạo lại để tạo lại đoạn đó.',
            detail: '${p.basename(chunkPaths[i])}: ${info.sampleRate} Hz/'
                '${info.channels} ch ≠ $sampleRate Hz/$channels ch',
          );
        }
        await out.writeFrom(bytes, info.dataOffset, info.dataOffset + info.dataLength);
        dataBytes += info.dataLength;
        final bytesPerSecond = info.sampleRate * info.channels * (info.bitsPerSample ~/ 8);
        durations.add(bytesPerSecond <= 0 ? 0 : (info.dataLength * 1000) ~/ bytesPerSecond);
        if (i < chunkPaths.length - 1) {
          final gap = silenceBytes(
            ms: kVieneuRenderGapMs,
            sampleRate: info.sampleRate,
            channels: info.channels,
            bitsPerSample: info.bitsPerSample,
          );
          await out.writeFrom(Uint8List(gap));
          dataBytes += gap;
        }
      }
      await out.setPosition(0);
      await out.writeFrom(buildWavHeader(
        sampleRate: sampleRate ?? 48000,
        channels: channels ?? 1,
        bitsPerSample: bits ?? 16,
        dataBytes: dataBytes,
      ));
    } finally {
      await out.close();
    }
    return durations;
  }

  /// Mã hoá [wavPath]; trả đường dẫn file đầu ra (có thể chính là WAV khi
  /// máy không có FFmpeg hoặc mọi bộ mã hoá đều hỏng).
  static Future<String> _encode(
    String wavPath,
    String dir,
    String baseName,
    VieneuRenderFormat format,
    FfmpegCancelToken? cancel,
  ) async {
    if (!await FfmpegRunner.isAvailable()) {
      debugPrint('ℹ️ VieNeu render: không có FFmpeg — giữ WAV');
      return wavPath;
    }
    final attempts = <(String, List<String>)>[
      if (format == VieneuRenderFormat.mp3)
        ('mp3', ['-c:a', 'libmp3lame', '-q:a', '4']),
      ('m4a', ['-c:a', 'aac', '-b:a', '96k']),
    ];
    for (final (ext, codec) in attempts) {
      if (cancel?.isCancelled ?? false) return wavPath;
      final out = p.join(dir, '$baseName.$ext');
      final result = await FfmpegRunner.run(
        ['-y', '-hide_banner', '-i', wavPath, '-vn', ...codec, out],
        token: cancel,
      );
      if (result.success && await File(out).exists() && await File(out).length() > 0) {
        return out;
      }
      debugPrint('⚠️ VieNeu render: mã hoá $ext thất bại: ${result.output}');
      try {
        await File(out).delete();
      } catch (_) {}
      if (result.cancelled) return wavPath;
    }
    return wavPath;
  }
}

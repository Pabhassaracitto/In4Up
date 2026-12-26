// lib/features/tts/vieneu_render/vieneu_render_service.dart
//
// PSRC-VIENEU-RENDER — "Tạo bản đọc": tổng hợp TRƯỚC cả văn bản thành một
// file nghe (MP3, dự phòng M4A/WAV) kèm phụ đề theo câu (`.lrc` cho tab Nghe,
// `.srt` để xuất).
//
// PSRC-RENDER-ANY (ADR-0091): KHÔNG còn chỉ VieNeu. Engine chọn qua
// [RenderVoiceChoice]: VieNeu (chỉ tiếng Việt, giọng clone) hoặc Piper (mọi
// ngôn ngữ có giọng đã cài — app quốc tế). Tên file/lớp `vieneu_render*` giữ
// lại vì kênh Android `in4up/vieneu_render`, thư mục `Documents/vieneu_renders`
// (bản đọc cũ của người dùng) và test hợp đồng đều ghim theo tên này.
//
// Vì sao: VieNeu sinh âm thanh tự hồi quy trên CPU; trên nhiều máy tạo chậm
// hơn tốc độ phát ⇒ đọc trực tiếp bị ngắt giữa các câu (xem
// PSRC-VIENEU-SPEED / VieneuSpeedStats). Render trước biến điểm yếu đó thành
// "chờ một lần, nghe trơn nhiều lần" — đúng chỗ mạnh của VieNeu (giọng đẹp,
// giọng clone).
//
// Thiết kế:
//   * Chia đoạn THEO DÒNG, mỗi dòng làm sạch rồi cắt bằng CÙNG
//     `chunkTextForTts(…, chunkChars)` — đúng như tab Đọc đọc trực tiếp (mỗi
//     dòng một lần `speak`) ⇒ đoạn đã nghe (còn trong TtsCache) trùng chữ,
//     trùng khoá và được dùng lại (TTS-RENDER-REUSE-001). Bản cũ nối cả bài
//     rồi cắt 200 ký tự xuyên dòng ⇒ gần như không bao giờ trúng cache.
//   * Đoạn vừa tạo được ghi NGƯỢC vào TtsCache (trong hạn mức
//     [kRenderCacheWriteBackFraction]) ⇒ quay lại tab Đọc thì phát ngay.
//   * Engine trên máy tạo ở 1,0×, tốc độ do trình phát áp (TTS-SPEED-001) ⇒
//     đổi tốc độ không làm mất đoạn đã có; file bản đọc luôn ở 1,0× (tab
//     Nghe có tốc độ riêng).
//   * Mỗi đoạn ghi thành `chunk_NNNN.wav` trong thư mục job theo
//     [renderJobKey] ⇒ bị gián đoạn (thoát app, huỷ) thì bấm lại sẽ chạy TIẾP.
//   * Ghép bằng ghi tuần tự ra đĩa (không giữ cả bài trong RAM), chèn
//     [kVieneuRenderGapMs] lặng giữa các câu, ghi mốc thời gian ⇒ phụ đề khớp.
//   * Mã hoá bằng FFmpegKit có sẵn trong app (libmp3lame — cùng bộ mã hoá
//     tính năng Media đang dùng). THƯ-43 vòng 2 (TTS-MP3-EXPORT-001, Hub
//     nghiệm thu): người dùng CHỦ ĐỘNG chọn MP3/M4A/WAV và CHỈ nhận đúng
//     định dạng đó — mã hoá hỏng/thiếu encoder thì DỪNG, giữ nguyên bản WAV
//     đã ghép + thư mục job để người dùng chọn định dạng khác/cài FFmpeg
//     rồi tạo lại, không tự xuất M4A/WAV thay thế. Đầu ra phải qua probe
//     giải mã thử + đối chiếu thời lượng (`audio_file_convert.dart`).

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:in4up_stt/tts/vieneu_tts_core.dart' show VieneuModelVariant;
import 'package:in4up_stt/utils/src/ffmpeg_runner.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../screens/listen_mode/models/recent_audio.dart';
import '../../../screens/listen_mode/services/recent_audio_service.dart';
import '../audio_file_convert.dart';
import '../cache/tts_cache.dart';
import '../engines/piper_tts_engine.dart';
import '../engines/tts_engine.dart';
import '../engines/vieneu_tts_engine.dart';
import '../tts_service.dart';
import '../tts_speech_text.dart';
import '../tts_text_chunker.dart';
import '../vieneu_speed_stats.dart';
import 'vieneu_render_timeline.dart';

/// Định dạng file đầu ra — người dùng chọn chủ động (THƯ-43). `wav` không
/// cần FFmpeg: giữ nguyên bản WAV đã ghép.
enum VieneuRenderFormat { mp3, m4a, wav }

/// Phần tối đa của TtsCache mà MỘT lần tạo bản đọc được ghi ngược vào.
///
/// Bài ngắn (bài học, một chương) vào trọn cache ⇒ tab Đọc phát ngay; sách
/// dài thì không đẩy hết các bài khác đang học ra khỏi cache (bản đầy đủ đã
/// nằm trong file nghe).
const double kRenderCacheWriteBackFraction = 0.25;

/// Đoạn của [text] cho «Tạo bản đọc» — THEO DÒNG, cùng cách làm sạch và cắt
/// với đọc trực tiếp (xem [speechChunksByLine]).
List<String> renderChunksFor(String text, int chunkChars, {bool clean = true}) =>
    speechChunksByLine(text, chunkChars, chunkTextForTts, clean: clean);

/// Bao nhiêu đoạn của một bản đọc ĐÃ có sẵn (job dở dang hoặc TtsCache).
@immutable
class RenderReuse {
  const RenderReuse({
    required this.ready,
    required this.total,
    required this.remainingChars,
  });

  final int ready;
  final int total;

  /// Số ký tự còn phải tổng hợp — để ước lượng thời gian theo PHẦN CÒN LẠI.
  final int remainingChars;
}

/// Engine dùng để tạo bản đọc (PSRC-RENDER-ANY).
enum RenderEngine {
  /// VieNeu-TTS — chỉ tiếng Việt, giọng đẹp/giọng clone, tạo chậm trên CPU.
  vieneu,

  /// Piper (sherpa-onnx) — offline, mọi ngôn ngữ có giọng đã cài, tạo nhanh.
  piper,
}

/// Engine + ngôn ngữ + giọng cho một lần tạo bản đọc.
@immutable
class RenderVoiceChoice {
  const RenderVoiceChoice.vieneu()
      : engine = RenderEngine.vieneu,
        language = 'vi-VN',
        voiceId = null;

  /// [language] là ttsLocale (vd. `en-US`); [voiceId] = tên giọng Piper,
  /// `null` ⇒ giọng đã lưu/khớp nhất cho ngôn ngữ đó.
  const RenderVoiceChoice.piper({required this.language, this.voiceId})
      : engine = RenderEngine.piper;

  final RenderEngine engine;
  final String language;
  final String? voiceId;

  /// Độ dài đoạn — CÙNG giá trị với đọc trực tiếp của engine đó để đoạn đã
  /// nghe (còn trong TtsCache) được dùng lại.
  int get chunkChars =>
      engine == RenderEngine.piper ? kPiperTtsChunkChars : kVieneuTtsChunkChars;
}

/// Engine đã khởi động xong cho một lần tạo: danh tính cache + hàm tổng hợp.
class _RenderSetup {
  const _RenderSetup({
    required this.engineId,
    required this.voiceId,
    required this.modelVariant,
    required this.cacheLanguages,
    required this.synthesize,
    required this.failMessage,
    required this.chunkChars,
  });

  final String engineId;
  final String voiceId;

  /// Biến thể model (VieNeu) — Piper không có, dùng '' trong khoá job.
  final String? modelVariant;
  final List<String> cacheLanguages;
  final Future<TtsResult> Function(String chunk) synthesize;
  final String failMessage;
  final int chunkChars;
}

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
    this.requestedFormat = '',
    this.fallbackNotice,
    this.audioBytes = 0,
  });

  final String audioPath;
  final String lrcPath;
  final String srtPath;
  final String title;
  final int durationMs;
  final int chunkCount;

  /// Phần mở rộng thực tế ('mp3' / 'm4a' / 'wav').
  final String format;

  /// Định dạng người dùng ĐÃ CHỌN ('mp3' / 'm4a' / 'wav') — để đối chiếu với
  /// [format] thực tế. Trống khi không xác định (đường gọi cũ).
  final String requestedFormat;

  /// Từ vòng 2 của THƯ-43: luôn `null` trên đường thành công — không còn
  /// rơi định dạng thầm (mã hoá hỏng/thiếu encoder thì ném lỗi, giữ bản WAV
  /// ghép để người dùng chọn tiếp). Giữ trường để màn hình cũ không vỡ.
  final String? fallbackNotice;

  /// Dung lượng file nghe thực tế (byte) — 0 khi chưa xác định.
  final int audioBytes;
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

/// Khoá chạy chung cho MỌI instance của [VieneuRenderService] trong tiến
/// trình (THƯ-43 vòng 4).
///
/// Thư mục job được đặt tên theo `renderJobKey` (nội dung + giọng + biến
/// thể) để chạy tiếp được khi gián đoạn — hai lượt CÙNG key dùng chung thư
/// mục đó. Khoá tĩnh này loại trừ việc hai instance/lượt song song cùng xử
/// lý một jobDir một lúc (ghi đoạn, ghép, mã hoá). Phần file trung gian do
/// đó cũng nằm ở thư mục công việc riêng của từng lượt trong jobDir (xem
/// `runWithReservedOutputs` + `workDir` trong `render`).
/// Giới hạn còn lại: khoá chỉ có hiệu lực trong một tiến trình — hai tiến
/// trình app riêng biệt (chỉ xảy ra khi người dùng tự mở hai bản app)
/// vẫn có thể cùng chạm một jobDir; ghi đoạn dùng `.part` → rename nguyên tử
/// theo từng đoạn nên hư hại tối đa là phải tạo lại đoạn đó.
class RenderRunLock {
  RenderRunLock._();

  static bool _held = false;

  /// Đã có lượt tạo bản đọc nào đang chạy (bất kể instance) không?
  static bool get isHeld => _held;

  /// Giành khoá. False = đang bận (lớp gọi báo người dùng chờ).
  static bool tryAcquire() {
    if (_held) return false;
    _held = true;
    return true;
  }

  static void release() {
    _held = false;
  }
}

class VieneuRenderService {
  VieneuRenderService({
    VieneuTtsEngine? engine,
    PiperTtsEngine? piper,
    TtsService? ttsService,
    TtsCache? cache,
    Future<Directory> Function()? documentsDir,
  })  : _engine = engine ?? VieneuTtsEngine.instance,
        _piper = piper ?? PiperTtsEngine.instance,
        _tts = ttsService ?? TtsService(),
        _cache = cache ?? TtsCache(),
        _documentsDir = documentsDir ?? getApplicationDocumentsDirectory;

  static final VieneuRenderService instance = VieneuRenderService();

  /// Thư mục (trong Documents) chứa các bản đọc đã tạo.
  static const String outputDirName = 'vieneu_renders';

  final VieneuTtsEngine _engine;
  final PiperTtsEngine _piper;
  final TtsService _tts;
  final TtsCache _cache;
  final Future<Directory> Function() _documentsDir;

  /// Còn lượt tạo bản đọc nào đang chạy không (khoá chung mọi instance) —
  /// xem [RenderRunLock].
  bool get isRunning => RenderRunLock.isHeld;

  /// Tạo bản đọc từ [text]. Ném [VieneuRenderException] khi không thể.
  ///
  /// [cancel] huỷ được giữa chừng (kể cả lúc FFmpeg đang mã hoá); các đoạn
  /// đã tạo được giữ lại để lần sau chạy tiếp.
  Future<VieneuRenderOutput> render({
    required String text,
    required String title,
    VieneuRenderFormat format = VieneuRenderFormat.mp3,
    RenderVoiceChoice voice = const RenderVoiceChoice.vieneu(),
    void Function(VieneuRenderProgress progress)? onProgress,
    FfmpegCancelToken? cancel,
  }) async {
    final source = text.trim();
    if (source.isEmpty) {
      throw const VieneuRenderException('Chưa có văn bản để tạo bản đọc.');
    }
    // Khoá chung mọi instance (không phải cờ của riêng instance này):
    // hai lượt song song cùng jobDir theo-key sẽ không xảy ra trong tiến trình.
    if (!RenderRunLock.tryAcquire()) {
      throw const VieneuRenderException('Đang tạo một bản đọc khác — chờ xong rồi thử lại.');
    }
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
      await _tts.settingsReady;
      final clean = _tts.cleanSpeechText;
      final setup = voice.engine == RenderEngine.piper
          ? await _preparePiper(voice)
          : await _prepareVieneu();

      final chunks = renderChunksFor(source, setup.chunkChars, clean: clean);
      if (chunks.isEmpty) {
        throw const VieneuRenderException('Chưa có văn bản để tạo bản đọc.');
      }
      final docs = await _documentsDir();
      final outputDir = Directory(p.join(docs.path, outputDirName));
      final jobDir = _jobDir(outputDir, source, setup, clean: clean);
      await jobDir.create(recursive: true);

      // ── 1. Tổng hợp từng đoạn (bỏ qua đoạn đã có) ─────────────────────
      final chunkPaths = <String>[];
      var reused = 0;
      var synthesizedChars = 0;
      var writtenBackBytes = 0;
      final writeBackBudget = (TtsCache.maxCacheSizeMB *
              1024 *
              1024 *
              kRenderCacheWriteBackFraction)
          .round();
      final synthWatch = Stopwatch();
      for (var i = 0; i < chunks.length; i++) {
        if (cancel?.isCancelled ?? false) {
          throw const VieneuRenderException('Đã huỷ — các đoạn đã tạo được giữ lại để lần sau làm tiếp.');
        }
        final chunk = chunks[i];
        final path = p.join(jobDir.path, _chunkFileName(i));
        chunkPaths.add(path);
        final file = File(path);
        if (await _isUsableWav(file)) {
          reused++;
        } else {
          final Uint8List bytes;
          final fromCache = await _readCachedWav(text: chunk, setup: setup);
          if (fromCache != null) {
            bytes = fromCache;
            reused++;
          } else {
            // RACE-NGHIỆM-THU: chụp bộ sinh TRƯỚC khi tổng hợp. Đây là đường
            // ghi cache VieNeu thứ hai (tạo bản đọc) — nếu truyền thiếu capture
            // thì audio sinh từ tham chiếu cũ sẽ bị đóng dấu bộ sinh mới lúc
            // `put` đọc bộ sinh hiện hành.
            final capture =
                await _cache.captureVoiceGeneration(setup.voiceId);
            synthWatch.start();
            final result = await setup.synthesize(chunk);
            synthWatch.stop();
            final audio = result.audioData;
            if (!result.isSuccess || audio == null || parseWavPcm(audio) == null) {
              throw VieneuRenderException(setup.failMessage, detail: result.error);
            }
            bytes = audio;
            synthesizedChars += chunk.length;
            // Ghi NGƯỢC vào cache (trong hạn mức) ⇒ tab Đọc phát ngay đoạn
            // này, không tạo lại. Lỗi ghi cache không được làm hỏng bản đọc.
            if (writtenBackBytes + audio.length <= writeBackBudget) {
              try {
                await _cache.put(
                  text: chunk,
                  language: setup.cacheLanguages.first,
                  engineId: setup.engineId,
                  audioData: audio,
                  voiceId: setup.voiceId,
                  modelVariant: setup.modelVariant,
                  speed: kLocalTtsCacheSpeed,
                  pitch: kLocalTtsCachePitch,
                  capture: capture,
                );
                writtenBackBytes += audio.length;
              } catch (e) {
                debugPrint('⚠️ Tạo bản đọc: không ghi được cache: $e');
              }
            }
          }
          // Ghi .part rồi đổi tên ⇒ đoạn dở dang không bao giờ bị coi là xong.
          final part = File('$path.part');
          await part.writeAsBytes(bytes, flush: true);
          await part.rename(path);
        }

        // Còn lại: ưu tiên tốc độ THỰC của lần chạy này; chưa có thì dùng
        // số đo của phiên (VieneuSpeedStats — chỉ có cho VieNeu).
        Duration? remaining;
        final left = chunks.skip(i + 1).fold<int>(0, (a, c) => a + c.length);
        if (synthesizedChars > 0) {
          final msPerChar = synthWatch.elapsedMilliseconds / synthesizedChars;
          remaining = Duration(milliseconds: (left * msPerChar).round());
        } else if (voice.engine == RenderEngine.vieneu) {
          remaining = VieneuSpeedStats.instance.estimateSynthesis(left);
        }
        report(VieneuRenderPhase.synthesizing, i + 1, chunks.length,
            remaining: remaining, reused: reused);
      }

      // ── 2. Đặt chỗ bộ đầu ra + thư mục công việc riêng của lượt ───────
      // THƯ-43 vòng 3+4: đặt chỗ ĐỘC QUYỀN cả bộ audio+.lrc+.srt trước khi
      // ghi gì ra thư mục đích; file trung gian nằm trong thư mục công việc
      // RIÊNG của lượt này bên trong jobDir dùng chung-theo-key (khoá tĩnh
      // RenderRunLock loại trừ lượt song song trong tiến trình). Toàn bộ
      // vòng đời bộ đã đặt chỗ nằm trong `runWithReservedOutputs`: ném lỗi
      // ở bất kỳ bước nào (ghép/mã hoá/phát hành, huỷ giữa publish) đều thu
      // hồi placeholder + thư mục công việc qua finally của guard — không
      // còn đường sót file rỗng trong thư mục người dùng.
      report(VieneuRenderPhase.assembling, chunks.length, chunks.length, reused: reused);
      await outputDir.create(recursive: true);
      final ({String baseName, File audio, File lrc, File srt}) reserved;
      try {
        reserved = await reserveRenderOutputs(
          dir: outputDir,
          stem: sanitizeRenderTitle(title),
          audioExt: format.name,
        );
      } on FileSystemException {
        throw const VieneuRenderException(
            'Không ghi được file bản đọc — thử lại.');
      }
      final baseName = reserved.baseName;
      final workDir = Directory(p.join(
          jobDir.path,
          'work-${DateTime.now().microsecondsSinceEpoch}-${identityHashCode(this)}'));
      await workDir.create(recursive: true);

      void throwIfCancelled() {
        if (cancel?.isCancelled ?? false) {
          throw const VieneuRenderException('Đã huỷ — các đoạn đã tạo được giữ lại để lần sau làm tiếp.');
        }
      }

      final published = await runWithReservedOutputs<
          ({String audioPath, String lrcPath, String srtPath, int totalMs})>(
        reservedFiles: [reserved.audio, reserved.lrc, reserved.srt],
        workDir: workDir,
        body: () async {
          final wavPath = p.join(workDir.path, 'assembled.wav');
          final durations = await assembleRenderWav(chunkPaths, wavPath);
          final cues = buildRenderCues(chunks, durations);
          final totalMs = durations.fold<int>(0, (a, d) => a + d) +
              kVieneuRenderGapMs * (durations.length - 1);
          throwIfCancelled();

          // Mã hoá ĐÚNG định dạng đã chọn (THƯ-43 vòng 2): không có đường
          // rơi định dạng. File mã hoá nằm trong thư mục công việc của lượt.
          report(VieneuRenderPhase.encoding, chunks.length, chunks.length, reused: reused);
          final encoded = await _encode(
              wavPath, workDir.path, 'encoded', format, cancel, totalMs);
          if (encoded.cancelled) {
            throw const VieneuRenderException('Đã huỷ — các đoạn đã tạo được giữ lại để lần sau làm tiếp.');
          }
          if (encoded.failMessage != null) {
            throw VieneuRenderException(encoded.failMessage!,
                detail: reserved.audio.path);
          }
          throwIfCancelled();
          final encodedTemp = encoded.path!;

          // Phát hành vào chỗ đã đặt chỗ (tab Nghe tự nhận `.lrc` cùng tên
          // cạnh file nghe); kiểm huỷ giữa từng bước publish.
          if (!await publishAudioToReserved(
              reserved: reserved.audio, tempPath: encodedTemp)) {
            throw const VieneuRenderException(
                'Không ghi được file bản đọc — thử lại.');
          }
          throwIfCancelled();
          try {
            final lrcTemp = File(p.join(workDir.path, 'sidecar.lrc'));
            final srtTemp = File(p.join(workDir.path, 'sidecar.srt'));
            await lrcTemp.writeAsString(buildLrc(cues, title: title), flush: true);
            await srtTemp.writeAsString(buildSrt(cues), flush: true);
            final lrcOk = await publishAudioToReserved(
                reserved: reserved.lrc, tempPath: lrcTemp.path);
            throwIfCancelled();
            final srtOk = lrcOk &&
                await publishAudioToReserved(
                    reserved: reserved.srt, tempPath: srtTemp.path);
            if (!lrcOk || !srtOk) {
              throw StateError('publish sidecar failed');
            }
          } catch (e) {
            if (e is VieneuRenderException) rethrow;
            throw VieneuRenderException('Không ghi được phụ đề cho bản đọc — thử lại.',
                detail: e.toString());
          }
          throwIfCancelled();
          return (
            audioPath: reserved.audio.path,
            lrcPath: reserved.lrc.path,
            srtPath: reserved.srt.path,
            totalMs: totalMs,
          );
        },
      );

      // Xong hẳn ⇒ dọn thư mục job (đoạn + thư mục công việc đã nằm trong
      // bộ đầu ra đã phát hành).
      try {
        await jobDir.delete(recursive: true);
      } catch (_) {}

      report(VieneuRenderPhase.done, chunks.length, chunks.length, reused: reused);
      var audioBytes = 0;
      try {
        audioBytes = await File(published.audioPath).length();
      } catch (_) {}
      return VieneuRenderOutput(
        audioPath: published.audioPath,
        lrcPath: published.lrcPath,
        srtPath: published.srtPath,
        title: title.trim().isEmpty ? baseName : title.trim(),
        durationMs: published.totalMs,
        chunkCount: chunks.length,
        format: p.extension(published.audioPath).replaceFirst('.', ''),
        requestedFormat: format.name,
        audioBytes: audioBytes,
      );
    } finally {
      RenderRunLock.release();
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

  /// Giọng + biến thể VieNeu của bản đọc — chỉ đọc prefs/đĩa, KHÔNG nạp
  /// model (dùng được cả khi chỉ kiểm tra đoạn có sẵn).
  Future<({String voiceId, VieneuModelVariant variant})>
      _vieneuIdentity() async {
    final variant = await _tts.getSelectedVieneuModelVariant();
    final persistedVoice = await _tts.getSelectedVieneuVoiceId();
    final voiceId = await _engine.resolveVoiceId(persistedVoice);
    return (voiceId: voiceId, variant: variant);
  }

  /// [lookupOnly]: chỉ cần danh tính (kiểm tra đoạn có sẵn) — không nạp model.
  Future<_RenderSetup> _prepareVieneu({bool lookupOnly = false}) async {
    final identity = await _vieneuIdentity();
    final variant = identity.variant;
    final voiceId = identity.voiceId;
    if (!lookupOnly) await _engine.init(modelVariant: variant, voiceId: voiceId);
    if (!lookupOnly && !_engine.isInitialized) {
      throw VieneuRenderException(
        'VieNeu-TTS chưa sẵn sàng — kiểm tra model, từ điển và giọng trong Cài đặt.',
        detail: _engine.lastInitError ?? _engine.blockingReason,
      );
    }
    return _RenderSetup(
      engineId: _engine.id,
      voiceId: voiceId,
      modelVariant: variant.name,
      // Đọc trực tiếp cache theo `lang` của dòng (thường 'vi-VN', có khi 'vi').
      cacheLanguages: const ['vi-VN', 'vi'],
      chunkChars: kVieneuTtsChunkChars,
      failMessage:
          'VieNeu-TTS không tạo được một đoạn — thử lại hoặc kiểm tra giọng.',
      synthesize: (chunk) => _engine.synthesize(
        text: chunk,
        language: 'vi-VN',
        speed: kLocalTtsCacheSpeed,
        pitch: kLocalTtsCachePitch,
        voiceId: voiceId,
      ),
    );
  }

  /// [lookupOnly]: chỉ cần danh tính (kiểm tra đoạn có sẵn).
  Future<_RenderSetup> _preparePiper(
    RenderVoiceChoice voice, {
    bool lookupOnly = false,
  }) async {
    if (!lookupOnly && !await _piper.isAvailable()) {
      throw const VieneuRenderException(
        'Piper chưa sẵn sàng — tải một giọng Piper trong Cài đặt › Giọng đọc.',
      );
    }
    final language = voice.language;
    final voiceId =
        await _piper.resolveVoiceName(language, voiceId: voice.voiceId);
    if (voiceId == null) {
      throw VieneuRenderException(
        'Chưa có giọng Piper cho ngôn ngữ này — tải giọng trong Cài đặt › Giọng đọc.',
        detail: language,
      );
    }
    final short = language.split('-').first;
    return _RenderSetup(
      engineId: _piper.id,
      voiceId: voiceId,
      modelVariant: null,
      cacheLanguages: <String>{language, short}.toList(growable: false),
      chunkChars: kPiperTtsChunkChars,
      failMessage:
          'Piper không tạo được một đoạn — thử lại hoặc chọn giọng khác.',
      synthesize: (chunk) => _piper.synthesize(
        text: chunk,
        language: language,
        speed: kLocalTtsCacheSpeed,
        pitch: kLocalTtsCachePitch,
        voiceId: voiceId,
      ),
    );
  }

  static String _chunkFileName(int index) =>
      'chunk_${index.toString().padLeft(4, '0')}.wav';

  /// Thư mục job theo [renderJobKey] — chung cho lúc tạo và lúc kiểm tra.
  Directory _jobDir(
    Directory outputDir,
    String source,
    _RenderSetup setup, {
    required bool clean,
  }) =>
      Directory(p.join(
        outputDir.path,
        'jobs',
        renderJobKey(
          text: source,
          // Piper: tiền tố engine để giọng trùng tên không đụng job VieNeu.
          voiceId: setup.engineId == _piper.id
              ? '${setup.engineId}:${setup.voiceId}'
              : setup.voiceId,
          modelVariant: setup.modelVariant ?? '',
          speed: kLocalTtsCacheSpeed,
          pitch: kLocalTtsCachePitch,
          chunkChars: setup.chunkChars,
          cleaned: clean,
        ),
      ));

  /// TTS-RENDER-REUSE-001 — bao nhiêu đoạn của [text] ĐÃ có sẵn: job dở
  /// dang (bấm lại sẽ chạy tiếp) hoặc TtsCache (đã nghe trực tiếp ở tab Đọc).
  ///
  /// Màn hình dùng để báo trước "chỉ cần tạo N đoạn" và ước lượng thời gian
  /// theo PHẦN CÒN LẠI. Chỉ đọc đĩa, không nạp model; `null` khi chưa xác
  /// định được giọng (vd. chưa có giọng Piper cho ngôn ngữ đó).
  Future<RenderReuse?> inspectReuse({
    required String text,
    RenderVoiceChoice voice = const RenderVoiceChoice.vieneu(),
  }) async {
    final source = text.trim();
    if (source.isEmpty) return null;
    try {
      await _tts.settingsReady;
      final clean = _tts.cleanSpeechText;
      final setup = voice.engine == RenderEngine.piper
          ? await _preparePiper(voice, lookupOnly: true)
          : await _prepareVieneu(lookupOnly: true);
      final chunks = renderChunksFor(source, setup.chunkChars, clean: clean);
      final docs = await _documentsDir();
      final jobDir = _jobDir(
        Directory(p.join(docs.path, outputDirName)),
        source,
        setup,
        clean: clean,
      );
      var ready = 0;
      var remainingChars = 0;
      for (var i = 0; i < chunks.length; i++) {
        final inJob =
            await _isUsableWav(File(p.join(jobDir.path, _chunkFileName(i))));
        if (inJob || await _hasCachedChunk(chunks[i], setup)) {
          ready++;
        } else {
          remainingChars += chunks[i].length;
        }
      }
      return RenderReuse(
        ready: ready,
        total: chunks.length,
        remainingChars: remainingChars,
      );
    } catch (e) {
      debugPrint('ℹ️ Tạo bản đọc: chưa kiểm được đoạn có sẵn: $e');
      return null;
    }
  }

  Future<bool> _hasCachedChunk(String text, _RenderSetup setup) async {
    for (final language in setup.cacheLanguages) {
      final cached = await _cache.get(
        text: text,
        language: language,
        engineId: setup.engineId,
        voiceId: setup.voiceId,
        speed: kLocalTtsCacheSpeed,
        pitch: kLocalTtsCachePitch,
        modelVariant: setup.modelVariant,
      );
      if (cached != null) return true;
    }
    return false;
  }

  /// Đoạn đã nghe trực tiếp trước đó (còn trong TtsCache, cùng danh tính)?
  Future<Uint8List?> _readCachedWav({
    required String text,
    required _RenderSetup setup,
  }) async {
    for (final language in setup.cacheLanguages) {
      try {
        final cached = await _cache.get(
          text: text,
          language: language,
          engineId: setup.engineId,
          voiceId: setup.voiceId,
          speed: kLocalTtsCacheSpeed,
          pitch: kLocalTtsCachePitch,
          modelVariant: setup.modelVariant,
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

  /// Đặt chỗ ĐỘC QUYỀN toàn bộ đầu ra của một bản đọc (audio + `.lrc` +
  /// `.srt` cùng stem) trong [dir] (THƯ-43 vòng 3).
  ///
  /// Thay cách cũ "kiểm tên trống rồi ghi thẳng": ứng viên stem được thử
  /// bằng cách TẠO ĐỘC QUYỀN cả ba placeholder (`exclusive: true`); va chạm
  /// ở bất kỳ file nào ⇒ dọn đúng các placeholder lượt này vừa tạo rồi thử
  /// stem kế tiếp (`<stem> (2)`, `(3)`…). File người dùng đã có (kể cả chỉ
  /// một sidecar `.lrc` lạc) không bao giờ bị ghi đè hay xoá. Hết [maxTries]
  /// stem ⇒ ném [FileSystemException].
  @visibleForTesting
  static Future<({String baseName, File audio, File lrc, File srt})>
      reserveRenderOutputs({
    required Directory dir,
    required String stem,
    required String audioExt,
    int maxTries = 1000,
  }) async {
    for (var n = 1; n <= maxTries; n++) {
      final base = n == 1 ? stem : '$stem ($n)';
      final created = <File>[];
      try {
        final audio = await File(p.join(dir.path, '$base.$audioExt'))
            .create(exclusive: true);
        created.add(audio);
        final lrc =
            await File(p.join(dir.path, '$base.lrc')).create(exclusive: true);
        created.add(lrc);
        final srt =
            await File(p.join(dir.path, '$base.srt')).create(exclusive: true);
        created.add(srt);
        return (baseName: base, audio: audio, lrc: lrc, srt: srt);
      } on FileSystemException {
        for (final f in created) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
    }
    throw FileSystemException(
        'Không đặt được bộ tên file trống (đã thử $maxTries tên)', dir.path);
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

  /// Mã hoá [wavPath] ĐÚNG định dạng người dùng chọn (THƯ-43 vòng 2).
  ///
  /// Không còn rơi định dạng: thiếu FFmpeg hay encoder hỏng đều trả
  /// `failMessage` phân biệt nguyên nhân (chuỗi nguồn — UI dịch qua
  /// `uiText`) để lớp gọi dừng tại đó, giữ bản WAV ghép cho người dùng
  /// chọn tiếp. Đầu ra được nhận chỉ khi qua `probeAudioFile` (giải mã thử
  /// + đối chiếu [expectedDurationMs]) — file đổi đuôi/file cụt/file decode
  /// không ra thời lượng đều bị từ chối và xoá (file do job sở hữu).
  static Future<({String? path, bool cancelled, String? failMessage})> _encode(
    String wavPath,
    String dir,
    String baseName,
    VieneuRenderFormat format,
    FfmpegCancelToken? cancel,
    int expectedDurationMs,
  ) async {
    if (format == VieneuRenderFormat.wav) {
      return (path: wavPath, cancelled: false, failMessage: null);
    }
    if (!await FfmpegRunner.isAvailable()) {
      debugPrint('ℹ️ Render: không có FFmpeg — dừng, giữ WAV ghép');
      return (
        path: null,
        cancelled: false,
        failMessage: format == VieneuRenderFormat.mp3
            ? 'Máy chưa có FFmpeg nên chưa xuất được MP3. Cài FFmpeg ở Công cụ media, hoặc chọn M4A/WAV rồi tạo lại.'
            : 'Máy chưa có FFmpeg nên chưa xuất được M4A. Cài FFmpeg ở Công cụ media, hoặc chọn WAV rồi tạo lại.',
      );
    }
    final (ext, codec) = format == VieneuRenderFormat.mp3
        ? ('mp3', ['-c:a', 'libmp3lame', '-q:a', '4'])
        : ('m4a', ['-c:a', 'aac', '-b:a', '96k']);
    if (cancel?.isCancelled ?? false) {
      return (path: null, cancelled: true, failMessage: null);
    }
    final out = p.join(dir, '$baseName.$ext');
    final result = await FfmpegRunner.run(
      ['-y', '-hide_banner', '-i', wavPath, '-vn', ...codec, out],
      token: cancel,
    );
    if (result.cancelled || (cancel?.isCancelled ?? false)) {
      try {
        await File(out).delete();
      } catch (_) {}
      return (path: null, cancelled: true, failMessage: null);
    }
    final usable = result.success &&
        await probeAudioFile(out, ext,
            expectedDurationMs: expectedDurationMs);
    if (usable) {
      return (path: out, cancelled: false, failMessage: null);
    }
    debugPrint('⚠️ Render: mã hoá $ext thất bại: ${result.output}');
    try {
      await File(out).delete();
    } catch (_) {}
    return (
      path: null,
      cancelled: false,
      failMessage: format == VieneuRenderFormat.mp3
          ? 'Máy không mã hóa được MP3 (có thể thiếu bộ mã hóa MP3). Chọn M4A/WAV rồi tạo lại, hoặc kiểm tra ở Công cụ media.'
          : 'Máy không mã hóa được M4A. Chọn MP3/WAV rồi tạo lại, hoặc kiểm tra ở Công cụ media.',
    );
  }
}

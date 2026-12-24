// lib/providers/player/player_stt_mixin.dart

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:in4up_stt/in4up_stt.dart';
import 'package:in4up_stt/utils/audio_converter.dart';
import '../../features/vad/pipeline/vad_pipeline_integration.dart';
import '../../screens/listen_mode/services/transcript_route_policy.dart';
import '../../screens/understand_mode/understand_mode.dart' hide LrcLine;
import '../../services/offline_model_gate.dart';
import '../../services/source_artifact_store.dart';

mixin PlayerSttMixin on ChangeNotifier {
  // Dependencies required from PlayerProvider
  String? get currentSongPath;
  UnderstandProvider? get understandProvider;
  Future<void> pause();
  Duration get playbackDuration;

  final SttServiceFacade _sttService = SttServiceFacade();
  SttServiceFacade get sttService => _sttService;

  SttTranscribeOutput? _lastTranscribeOutput;
  SttTranscribeOutput? get lastTranscribeOutput => _lastTranscribeOutput;

  // The in-memory STT fallback is valid only for the audio that produced it.
  // Without this binding, opening audio B could reuse audio A's last .lrc.
  String? _lastSttAudioPath;
  int _sttSourceGeneration = 0;
  bool _sttDisposed = false;

  bool _lrcJustGenerated = false;
  bool get lrcJustGenerated => _lrcJustGenerated;

  void consumeLrcJustGenerated() {
    if (_lrcJustGenerated) {
      _lrcJustGenerated = false;
    }
  }

  /// Invalidates every transient STT/LRC signal when the audio source changes.
  /// Late callbacks are additionally guarded by [_isCurrentAudio] before they
  /// are allowed to publish lyrics.
  void resetLrcStateForAudioChange() {
    _sttSourceGeneration++;
    _lrcJustGenerated = false;
    _shouldOpenAiPanel = false;
    _lastSttError = null;
    _lastSttScriptWarning = null;
    _isGeneratingLrc = false;
    _lastTranscribeOutput = null;
    _lastSttOutput = null;
    _lastSttAudioPath = null;
    _lastGeneratedLrcPath = null;
    try {
      _sttService.cancelTranscription();
    } catch (_) {}
    // PSRC-205: file dài đi qua VAD pipeline — pipeline tự lặp qua từng đoạn
    // và mỗi lượt lại gọi `transcribeFile` (hàm này reset cờ hủy của facade),
    // nên chỉ hủy facade là KHÔNG dừng được job. Phải hủy cả pipeline.
    try {
      _vadIntegration.cancel();
    } catch (_) {}
  }

  Future<void> initializeStt() async {
    try {
      await _sttService.initialize();
      debugPrint('✅ PlayerProvider: STT initialized');
    } catch (e) {
      debugPrint('⚠️ PlayerProvider: STT init failed (non-fatal): $e');
    }
  }

  Stream<SttProgress> get sttProgressStream => _sttService.progressStream;
  SttProgress get sttProgress => _sttService.currentProgress;

  bool _isCurrentAudio(String expectedPath, [int? generation]) {
    return !_sttDisposed &&
        currentSongPath == expectedPath &&
        (generation == null || generation == _sttSourceGeneration);
  }

  bool _isLastSttFor(String requestedPath) =>
      _lastSttAudioPath == requestedPath;

  Future<CachedLrcHit?> peekCachedLrc({String? path}) async {
    final audioPath = path ?? currentSongPath;
    if (audioPath == null || audioPath.isEmpty) return null;
    try {
      final hit = await SourceArtifactStore.instance.findLrc(
        audioPath,
        durationMs: playbackDuration.inMilliseconds,
      );
      if (hit != null) return hit;
      final outputFromStt = _lastSttOutput;
      if (_isLastSttFor(audioPath) && outputFromStt?.lrcFilePath != null) {
        final lrcFile = File(outputFromStt!.lrcFilePath!);
        if (await lrcFile.exists()) {
          return CachedLrcHit(
            lrcPath: outputFromStt.lrcFilePath!,
            audioPath: audioPath,
          );
        }
      }
    } catch (e) {
      debugPrint('⚠️ peekCachedLrc error: $e');
    }
    return null;
  }

  Future<String?> findCachedLrcPath(String normalizedPath) async {
    final hit = await peekCachedLrc(path: normalizedPath);
    return hit?.lrcPath;
  }

  Future<List<LrcLine>> parseLrcFile(String lrcPath) async {
    try {
      final file = File(lrcPath);
      if (!await file.exists()) return [];

      final content = await file.readAsString();
      // Dùng SttLrcConverter để tách đúng: bỏ inline `<mm:ss.cs>` khỏi text
      // hiển thị và lưu vào words cho karaoke (tránh lộ timestamps ra chữ).
      final lines = SttLrcConverter().parseLrcContent(content);
      debugPrint('📄 Parsed ${lines.length} LRC lines from $lrcPath');
      return lines;
    } catch (e) {
      debugPrint('⚠️ _parseLrcFile error: $e');
      return [];
    }
  }

  // Handover SECTION 2 — VAD Pipeline integration
  // File 1h từ 20p -> 8-10p nhờ loại bỏ silence + chunk tối ưu
  final VadPipelineIntegration _vadIntegration = VadPipelineIntegration();

  /// Tạo LRC dùng VAD pipeline tối ưu (khuyên dùng cho file dài >60s)
  /// Pipeline: File Audio -> VAD -> Chunk Extractor -> Whisper Isolate -> Offset Corrector -> UI Stream
  /// [language]: mã ngôn ngữ Whisper ('auto' = tự nhận diện đa ngữ;
  /// 'vi', 'en', 'zh', 'ja', 'ko', 'pi'...). Mặc định 'auto' — đa ngữ.
  Future<SttTranscribeOutput?> generateLrcWithVadPipeline({
    WhisperModelLevel? level,
    String language = 'auto',
    SttSegmentGrouping grouping = SttSegmentGrouping.sentence,
    bool skipSilence = true,
  }) async {
    final path = currentSongPath;
    final generation = _sttSourceGeneration;
    if (path == null) {
      _lastSttError = 'Chưa có file audio đang phát';
      notifyListeners();
      return null;
    }

    _isGeneratingLrc = true;
    _lastSttError = null;
    _lastSttScriptWarning = null;

    try {
      await pause();
      debugPrint('[VAD Pipeline] Paused player, delay 1s for BufferPool release');
      await Future.delayed(const Duration(milliseconds: 1000));
    } catch (_) {}

    if (!_isCurrentAudio(path, generation)) return null;
    understandProvider?.clear();
    notifyListeners();

    try {
      // ★ FIX (STT-LATIN-001): AUTO trước đây CỨNG về tiny. tiny không đủ
      // sức viết Devanagari/Hán/Hangul → Hindi ra chữ Latin. Với AUTO giờ
      // chọn model tốt nhất ĐANG CÓ theo script của ngôn ngữ (xem
      // SttModelManager.getBestModelLevelForLanguage). Chọn chip tay thì giữ
      // nguyên model đó (honorModelLevel) — engine không tự hạ về tiny nữa.
      final modelLevel = level ??
          _sttService.bestWhisperLevel(language: language) ??
          WhisperModelLevel.tiny;

      final output = await _vadIntegration.transcribeWithVad(
        audioPath: path,
        modelLevel: modelLevel,
        honorModelLevel: level != null,
        language: language,
        skipSilence: skipSilence,
        onProgress: (prog) {
          debugPrint(
            '[VAD Pipeline] ${prog.status.name} ${prog.progress.toStringAsFixed(2)} '
            '${prog.message} chunk ${prog.currentChunkIndex}/${prog.totalChunks}',
          );
          // Có thể emit progress ra UI qua _sttService hoặc notifyListeners
        },
        onPartialResult: (partial) async {
          if (!_isCurrentAudio(path, generation) ||
              partial.segments.isEmpty ||
              understandProvider == null) {
            return;
          }
          final lrcLines = partial.segments
              .map((s) => LrcLine(
                    timestamp: Duration(milliseconds: s.startMs),
                    text: s.text,
                    words: s.words
                        .where((word) => word.word.trim().isNotEmpty)
                        .map((word) => LrcWord(
                              word: word.word.trim(),
                              start: word.startDuration,
                            ))
                        .toList(),
                  ))
              .where((l) => l.text.trim().isNotEmpty)
              .toList();
          if (lrcLines.isNotEmpty) {
            // Partial đang chạy: chưa phải lời hoàn chỉnh — không được
            // suy ra hết bài từ số mốc (LISTEN-AB-CONTEXT-001).
            understandProvider!.loadLrcLines(lrcLines, complete: false);
          }
        },
      );

      if (!_isCurrentAudio(path, generation)) {
        debugPrint('⏭️ Discard VAD result from previous audio: $path');
        return null;
      }

      _lastSttOutput = output;
      _lastSttAudioPath = path;
      // PSRC-205: pipeline VAD giờ LUÔN kèm lý do khi thất bại ⇒ hiện đúng
      // nguyên nhân thay vì "Lỗi không xác định".
      _lastSttError = output.success
          ? null
          : (output.errorMessage ??
              'Không tạo được lời cho tệp này. Hãy thử lại hoặc chọn model khác.');
      if (output.success) {
        _trackScriptWarning(language: language, result: output.result);
      } else {
        _lastSttScriptWarning = null;
      }

      if (output.success && understandProvider != null) {
        final lrcLines = output.result.segments
            .map((s) => LrcLine(
                  timestamp: Duration(milliseconds: s.startMs),
                  text: s.text,
                  words: s.words
                      .where((word) => word.word.trim().isNotEmpty)
                      .map((word) => LrcWord(
                            word: word.word.trim(),
                            start: word.startDuration,
                          ))
                      .toList(),
                ))
            .where((l) => l.text.trim().isNotEmpty)
            .toList();
        if (lrcLines.isNotEmpty) {
          understandProvider!.loadLrcLines(lrcLines);
          debugPrint('✅ VAD Pipeline loaded ${lrcLines.length} LRC lines');
        }
        _lrcJustGenerated = true;
        // PSRC-205: pipeline VAD trả kết quả nhưng KHÔNG tự ghi tệp LRC (dù
        // đường ngắn vẫn ghi). Hệ quả: file dài "tạo lời xong" mà không có
        // lời lưu lại — mở lại phải chạy lại vài chục phút, và hộp thoại
        // "Đã có lời thoại" không bao giờ xuất hiện. Ghi LRC cùng chuẩn với
        // đường ngắn (SttLrcConverter + SourceArtifactStore).
        final vadLrcPath = await _saveVadLrc(path, output);
        if (vadLrcPath != null) {
          _lastGeneratedLrcPath = vadLrcPath;
          // Diarization is an offline overlay: persist it beside the LRC so
          // reopening the audio does not require running STT again.
          final annotations = await const HeuristicDiarizationService()
              .diarize(output.result);
          await SpeakerSidecar.save(
            lrcPath: vadLrcPath,
            audioFingerprint: output.result.audioFingerprint,
            annotations: annotations,
          );
          await _rememberGeneratedLrc(path, vadLrcPath);
        }
      }

      return output;
    } catch (e) {
      if (_isCurrentAudio(path, generation)) _lastSttError = e.toString();
      debugPrint('❌ VAD Pipeline error: $e');
      return null;
    } finally {
      if (generation == _sttSourceGeneration && !_sttDisposed) {
        _isGeneratingLrc = false;
        notifyListeners();
      }
    }
  }

  /// [language]: mã ngôn ngữ Whisper — 'auto' (mặc định) = Whisper tự
  /// nhận diện ngôn ngữ (đa ngữ: vi/en/zh/ja/ko/pi...); hoặc gán cụ thể
  /// ('vi', 'en'...) khi muốn ép ngôn ngữ. Trước đây hardcode 'en' —
  /// file tiếng Việt bị transcribe sai ngôn ngữ.
  /// AUDIT-1.21.0 #7 — preflight model sherpa TRƯỚC khi `transcribeFile`
  /// xuống `OfflineRecognizer`. `isAsrProfileInstalled` chỉ cần file >1KB nên
  /// bản import dở vẫn "sẵn sàng" ⇒ SIGSEGV C++ không catch được ở Dart.
  Future<OfflineModelVerdict> _sherpaLrcPreflight(String language) async {
    final manager = SherpaModelManager();
    try {
      await manager.ensureFresh();
    } catch (_) {}
    var lang = language.trim();
    if (lang.isEmpty || lang.toLowerCase() == 'auto') {
      lang = manager.defaultCabinSourceLanguageSync();
    }
    // `getAsrModelPaths` đã lo fallback sang model đa ngữ (Parakeet) và
    // tự đọc `isStreaming` từ metadata ONNX — không tự nhận diện lại ở đây.
    final paths = manager.getAsrModelPaths(lang);
    var filesPlausible = false;
    if (paths != null) {
      try {
        filesPlausible = asrFilesPlausible(
          encoderBytes: File(paths.encoder).lengthSync(),
          decoderBytes: File(paths.decoder).lengthSync(),
          joinerBytes: File(paths.joiner).lengthSync(),
          tokensBytes: File(paths.tokens).lengthSync(),
        );
      } catch (_) {
        filesPlausible = false;
      }
    }
    return assessOfflineModel(
      installed: paths != null,
      filesPlausible: filesPlausible,
      isStreaming: paths?.isStreaming ?? false,
      needsOffline: true,
    );
  }

  /// [preferSherpa]: dùng model sherpa OFFLINE (Parakeet đa ngữ / Zipformer VI)
  /// thay cho Whisper — PARAKEET-002. Trước đây tab Nghe chỉ biết Whisper nên
  /// import Parakeet xong không có cách nào dùng để tạo lời thoại.
  Future<SttTranscribeOutput?> generateLrcForCurrentAudio({
    WhisperModelLevel? level,
    SttSegmentGrouping grouping = SttSegmentGrouping.sentence,
    bool forceRegenerate = false,
    String language = 'auto',
    bool preferSherpa = false,
  }) async {
    final path = currentSongPath;
    final generation = _sttSourceGeneration;
    if (path == null) {
      _lastSttError = 'Chưa có file audio đang phát';
      notifyListeners();
      return null;
    }

    // ★ REOPEN FIX: đã có LRC lưu sẵn (SourceArtifactStore) → nạp lại,
    //   KHÔNG chạy Whisper lần nữa (mất thời gian + phí). Chỉ re-transcribe
    //   khi forceRegenerate: true (user bấm "Tạo lại" ở hộp thoại hỏi).
    if (!forceRegenerate) {
      final hit = await peekCachedLrc(path: path);
      if (!_isCurrentAudio(path, generation)) return null;
      if (hit != null) {
        await applyCachedLrc(hit: hit);
        return null;
      }
    }

    // AUDIT-1.21.0 #7: CHẶN sớm, trước cả `pause()` + delay 1s + tạo
    // `SttServiceFacade`. Khi model chưa nạp/chưa nguyên vẹn, đường cũ vẫn
    // gọi `OfflineRecognizer` ⇒ văng app ở tầng C++ (PR #128 chỉ chặn được
    // MissingPluginException ở notification, không chặn được SIGSEGV này).
    if (preferSherpa) {
      final verdict = await _sherpaLrcPreflight(language);
      if (!_isCurrentAudio(path, generation)) return null;
      if (!verdict.canUse) {
        final message = switch (verdict.issue) {
          OfflineModelIssue.incompleteFiles => 'Chưa có engine nhận diện giọng '
              'nói sẵn sàng. Import model Sherpa trong Quản lý Model AI, '
              'hoặc kiểm tra dịch vụ nhận diện giọng nói của hệ thống.',
          OfflineModelIssue.streamingOnly => 'Model không khớp profile đã '
              'chọn: model streaming chỉ dùng cho EN, model offline chỉ dùng '
              'cho VI.',
          _ => 'Chưa có model nhận diện offline — hãy tải hoặc import '
              'Parakeet / Zipformer VI trong Quản lý Model AI.',
        };
        _lastSttError = message;
        _isGeneratingLrc = false;
        notifyListeners();
        debugPrint('⛔ [SttMixin] sherpa LRC blocked: '
            '${verdict.issue.name} — ${verdict.technicalMessage}');
        return SttTranscribeOutput.failure(message);
      }
    }

    // Handover tối ưu: file DÀI dùng VAD pipeline để giảm 20p -> 8-10p
    // (chỉ cho Whisper: VAD pipeline tự chọn model Whisper — chế độ sherpa đi
    // thẳng đường sherpa bên dưới).
    //
    // PSRC-205: trước đây điều kiện là DUNG LƯỢNG (`size > 5 MB`). Dung lượng
    // phụ thuộc bitrate nên cùng một độ dài mà .m4a/.opus (bitrate thấp) rơi
    // vào đường chunk thường còn .mp3/.wav (bitrate cao) rơi vào VAD ⇒ "một
    // số file m4a cũng đôi khi lỗi, nhưng không phải tất cả". Nay quyết định
    // theo ĐỘ DÀI (probe); chỉ khi không probe được mới phỏng đoán theo dung
    // lượng, và lý do được ghi log.
    try {
      final file = File(path);
      if (!preferSherpa && await file.exists()) {
        final size = await file.length();
        if (!_isCurrentAudio(path, generation)) return null;
        final durationMs = await AudioConverter.probeDurationMs(path);
        if (!_isCurrentAudio(path, generation)) return null;
        final decision = decideTranscriptRoute(
          durationMs: durationMs,
          fileSizeBytes: size,
          preferSherpa: preferSherpa,
        );
        debugPrint('[SttMixin] route=${decision.route.name} '
            'reason=${decision.reason} durationMs=${decision.durationMs} '
            'size=$size');
        if (decision.route == TranscriptRoute.vadLong) {
          return await generateLrcWithVadPipeline(
            level: level,
            language: language,
            grouping: grouping,
            skipSilence: true,
          );
        }
      }
    } catch (_) {}

    if (!_isCurrentAudio(path, generation)) return null;
    _isGeneratingLrc = true;
    _lastSttError = null;
    _lastSttScriptWarning = null;

    // FIX OOM v3: dung player truoc khi transcribe de giai phong ExoPlayer (BufferPoolAccessor) + FFmpeg native RAM
    // v7: them delay 1s sau pause de ExoPlayer giai phong buffer pool truoc khi Whisper chiem RAM
    try {
      await pause();
      debugPrint('[SttMixin] Paused player before transcription to free RAM, delay 1s for BufferPool release');
      await Future.delayed(const Duration(milliseconds: 1000));
    } catch (_) {}

    if (!_isCurrentAudio(path, generation)) return null;
    // ★ Xoá lời thoại bài cũ khi bắt đầu tạo cho audio mới — tránh giữ
    //   chữ bài cũ chạy lệch với âm thanh mới ("râu ông nọ cắm cằm bà kia").
    understandProvider?.clear();
    notifyListeners();

    try {
      final stt = SttServiceFacade();

      // ★ Stream kết quả từng phần: hiện dần lyrics mỗi khi xong 1 chunk,
      //   thay vì đợi hết cả file mới hiện.
      final partialSub = stt.partialResultStream.listen((partial) {
        if (!_isCurrentAudio(path, generation) ||
            partial.segments.isEmpty ||
            understandProvider == null) {
          return;
        }
        // Chuyển partial → LrcLine để UnderstandProvider hiện dần
        final lrcLines = partial.segments
            .map((s) => LrcLine(
                  timestamp: Duration(milliseconds: s.startMs),
                  text: s.text,
                  words: s.words
                      .where((word) => word.word.trim().isNotEmpty)
                      .map((word) => LrcWord(
                            word: word.word.trim(),
                            start: word.startDuration,
                          ))
                      .toList(),
                ))
            .where((l) => l.text.trim().isNotEmpty)
            .toList();
        if (lrcLines.isNotEmpty) {
          // Partial đang chạy: khai báo chưa hoàn chỉnh để lớp lặp A–B
          // không tuyên bố câu cuối từ dữ liệu chưa kết thúc.
          understandProvider!.loadLrcLines(lrcLines, complete: false);
        }
      });

      try {
        final SttTranscribeOutput output;
        if (preferSherpa) {
          // Ngôn ngữ cụ thể cho sherpa: 'auto' → ngôn ngữ đã cài model
          // (ưu tiên VI). Không có profile offline ⇒ engine báo lỗi rõ ràng.
          var sherpaLanguage = language;
          if (sherpaLanguage.trim().isEmpty ||
              sherpaLanguage.trim().toLowerCase() == 'auto') {
            final manager = SherpaModelManager();
            try {
              await manager.ensureFresh();
            } catch (_) {}
            sherpaLanguage = manager.defaultCabinSourceLanguageSync();
          }
          output = await stt.transcribeFile(
            path,
            config: SttConfig.deepLearning.copyWith(
              preferredEngine: SttEngineType.sherpa,
              language: sherpaLanguage,
              generateLrc: true,
              grouping: grouping,
            ),
            generateLrc: true,
          );
        } else if (level == null) {
          output = await stt.transcribeAuto(
            path,
            language: language,
            generateLrc: true,
            grouping: grouping,
          );
        } else {
          output = await stt.transcribeFile(
            path,
            config: SttConfig.deepLearning.copyWith(
              preferredEngine: SttEngineType.whisper,
              whisperModel: level,
              // chip model trong UI = lựa chọn TAY → engine phải giữ model đó.
              honorWhisperModel: true,
              language: language,
              generateLrc: true,
              grouping: grouping,
            ),
            generateLrc: true,
          );
        }

        if (!_isCurrentAudio(path, generation)) {
          debugPrint('⏭️ Discard STT result from previous audio: $path');
          return null;
        }

        _lastSttOutput = output;
        _lastSttAudioPath = path;
        _lastSttError = output.success ? null : output.errorMessage;
        if (output.success) {
          _trackScriptWarning(language: language, result: output.result);
        } else {
          _lastSttScriptWarning = null;
        }

        if (output.lrcFilePath != null) {
          _lastGeneratedLrcPath = output.lrcFilePath;
        }

        if (output.success &&
            output.lrcFilePath != null &&
            understandProvider != null) {
          final lrcLines = await parseLrcFile(output.lrcFilePath!);
          if (!_isCurrentAudio(path, generation)) {
            debugPrint('⏭️ Discard parsed STT LRC from previous audio: $path');
            return null;
          }
          if (lrcLines.isNotEmpty) {
            understandProvider!.loadLrcLines(lrcLines);
            debugPrint(
              '✅ Auto-loaded ${lrcLines.length} LRC lines after generate',
            );
          }
          _lrcJustGenerated = true;
          await _rememberGeneratedLrc(path, output.lrcFilePath);
        }

        return output;
      } finally {
        partialSub.cancel();
      }
    } catch (e) {
      if (_isCurrentAudio(path, generation)) _lastSttError = e.toString();
      return null;
    } finally {
      if (generation == _sttSourceGeneration && !_sttDisposed) {
        _isGeneratingLrc = false;
        notifyListeners();
      }
    }
  }

  /// Dừng tạo LRC đang chạy (chunk transcribe). Đặt lại trạng thái để
  /// người dùng không bị "kẹt" ở màn hình đang xử lý.
  Future<void> cancelLrcGeneration() async {
    debugPrint('⏹️ cancelLrcGeneration() — hủy transcribe');
    try {
      _sttService.cancelTranscription();
    } catch (e) {
      debugPrint('⚠️ cancelLrcGeneration error: $e');
    }
    // PSRC-205 (audit 1.29.0-Beta): "Bấm Hủy không dừng được quá trình".
    // File dài (>5 phút) chạy qua VAD pipeline: pipeline lặp qua từng đoạn,
    // và MỖI lượt `transcribeFile` gọi `resetForNewTranscription()` — tức là
    // xóa cờ hủy vừa đặt trên facade. Không ai báo pipeline ⇒ job chạy tiếp
    // hết file. Vì vậy phải hủy ở CẢ HAI nơi.
    try {
      _vadIntegration.cancel();
    } catch (e) {
      debugPrint('⚠️ cancelLrcGeneration (VAD) error: $e');
    }
    // Reset trạng thái đang xử lý — để nút khả dụng lại ngay.
    _isGeneratingLrc = false;
    notifyListeners();
  }

  Future<String> transcribeForShadowing(String audioPath) async {
    try {
      final output = await _sttService.transcribeQuick(audioPath);
      return output.success ? output.result.fullText : '';
    } catch (_) {
      return '';
    }
  }

  SttModelInfo getSttModelInfo(WhisperModelLevel level) =>
      _sttService.getModelInfo(level);

  Future<void> autoLoadCachedLrc(String normalizedPath) async {
    final generation = _sttSourceGeneration;
    try {
      final cachedLrcPath = await findCachedLrcPath(normalizedPath);
      if (!_isCurrentAudio(normalizedPath, generation)) {
        debugPrint('⏭️ Ignore stale LRC lookup for: $normalizedPath');
        return;
      }

      if (cachedLrcPath != null) {
        final lrcLines = await parseLrcFile(cachedLrcPath);
        // The user may switch audio while the cache file is being parsed.
        if (!_isCurrentAudio(normalizedPath, generation)) {
          debugPrint('⏭️ Ignore stale parsed LRC for: $normalizedPath');
          return;
        }
        if (lrcLines.isNotEmpty && understandProvider != null) {
          understandProvider!.loadLrcLines(lrcLines);
          _lastGeneratedLrcPath = cachedLrcPath;
          debugPrint(
            '✅ Auto-loaded cached LRC (${lrcLines.length} lines): $cachedLrcPath',
          );
          notifyListeners();
        }
      } else {
        // PSRC-157: importing/loading a song must NOT auto-open the "Tạo lời"
        // AI sheet. Cached lyrics are still loaded silently when they exist;
        // transcription is an explicit user action via the toolbar button.
        debugPrint(
          'ℹ️ No cached LRC found for: $normalizedPath — lyrics sheet stays closed (PSRC-157)',
        );
      }
    } catch (e) {
      debugPrint('⚠️ _autoLoadCachedLrc error: $e');
    }
  }

  /// Nạp LRC đã lưu vào UI (không STT). Dùng khi user chọn "Dùng bản đã lưu"
  /// hoặc khi nút Tạo lời phát hiện cache sẵn (reopen fix).
  Future<void> applyCachedLrc({required CachedLrcHit hit}) async {
    final audioPath = currentSongPath;
    if (audioPath == null || hit.audioPath != audioPath) return;
    final generation = _sttSourceGeneration;

    try {
      final lrcLines = await parseLrcFile(hit.lrcPath);
      if (!_isCurrentAudio(audioPath, generation)) {
        debugPrint('⏭️ Ignore cached LRC selected for previous audio: $audioPath');
        return;
      }
      if (lrcLines.isNotEmpty && understandProvider != null) {
        understandProvider!.clear();
        understandProvider!.loadLrcLines(lrcLines);
        _lastGeneratedLrcPath = hit.lrcPath;
        _lrcJustGenerated = true;
        debugPrint(
          '✅ Applied cached LRC (${lrcLines.length} lines): ${hit.lrcPath}',
        );
        notifyListeners();
      } else {
        debugPrint('⚠️ Cached LRC rỗng, bỏ qua: ${hit.lrcPath}');
      }
    } catch (e) {
      debugPrint('⚠️ applyCachedLrc error: $e');
    }
  }

  /// Ghi nhớ LRC vừa tạo vào SourceArtifactStore (fingerprint size|duration|tên)
  /// để mở lại file sau này tìm thấy mà không cần tạo lời lại.
  /// PSRC-205 — ghi LRC cho kết quả của pipeline VAD.
  ///
  /// `SttServiceFacade` ghi LRC ở `documents/.in4up_lrc` (xem
  /// `_resolveLrcDirectory`); pipeline VAD không đi qua đường đó nên phải
  /// ghi cùng thư mục để `peekCachedLrc` (SourceArtifactStore) tìm lại được.
  /// Lỗi ghi KHÔNG làm hỏng job: lời đã hiện trên màn hình, chỉ là lần sau
  /// phải chạy lại.
  Future<String?> _saveVadLrc(
    String audioPath,
    SttTranscribeOutput output,
  ) async {
    if (output.lrcFilePath != null && output.lrcFilePath!.isNotEmpty) {
      return output.lrcFilePath;
    }
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = p.join(docs.path, '.in4up_lrc');
      final saved = await SttLrcConverter().saveLrcFile(
        output.result,
        audioPath,
        outputDirectory: dir,
      );
      debugPrint('[SttMixin] VAD LRC saved: $saved');
      return saved;
    } catch (e) {
      debugPrint('⚠️ _saveVadLrc error: $e');
      return null;
    }
  }

  Future<void> _rememberGeneratedLrc(String audioPath, String? lrcPath) async {
    if (lrcPath == null || lrcPath.isEmpty) return;
    try {
      int lineCount = 0;
      final lrcFile = File(lrcPath);
      if (await lrcFile.exists()) {
        lineCount = (await lrcFile.readAsString())
            .split('\n')
            .where((l) => l.trim().startsWith('['))
            .length;
      }
      await SourceArtifactStore.instance.rememberLrc(
        audioPath: audioPath,
        lrcPath: lrcPath,
        lineCount: lineCount,
        durationMs: playbackDuration.inMilliseconds,
      );
      debugPrint('[SourceArtifact] remembered LRC for $audioPath → $lrcPath');
    } catch (e) {
      debugPrint('⚠️ _rememberGeneratedLrc error: $e');
    }
  }

  // PSRC-157: kept as a read-only false signal for callers compiled against
  // older builds. Nothing raises it anymore — the lyrics sheet is opened only
  // when the user taps "Tạo lời".
  bool _shouldOpenAiPanel = false;
  bool get shouldOpenAiPanel => _shouldOpenAiPanel;

  void consumeShouldOpenAiPanel() {
    if (_shouldOpenAiPanel) {
      _shouldOpenAiPanel = false;
    }
  }

  void disposeStt() {
    _sttDisposed = true;
    _sttSourceGeneration++;
    _sttService.dispose();
  }

  SttTranscribeOutput? _lastSttOutput;
  SttTranscribeOutput? get lastSttOutput => _lastSttOutput;
  set lastSttOutput(SttTranscribeOutput? value) {
    _lastSttOutput = value;
    _lastSttAudioPath = value == null ? null : currentSongPath;
  }

  String? _lastSttError;
  String? get lastSttError => _lastSttError;

  /// Mã ngôn ngữ Whisper mà kết quả tạo lời KHÔNG ra đúng bảng chữ cái
  /// (vd chọn Hindi nhưng toàn bộ lời là chữ Latin). null = bình thường.
  /// UI dùng để gợi ý "chọn model BASE/SMALL rồi tạo lại" — dữ liệu thô,
  /// không chứa chuỗi hiển thị (rule #5: chrome locale-hóa ở tầng UI).
  String? _lastSttScriptWarning;
  String? get lastSttScriptWarning => _lastSttScriptWarning;

  /// Phát hiện "Latin-hóa": ngôn ngữ yêu cầu script ngoài Latin nhưng văn bản
  /// trả về chỉ có chữ Latin → model quá nhỏ / audio không đúng ngôn ngữ.
  void _trackScriptWarning({
    required String language,
    required SttResult result,
  }) {
    _lastSttScriptWarning = null;
    if (result.segments.isEmpty) return;
    if (!WhisperLanguage.latinizedFor(
      language: language,
      text: result.fullText,
    )) {
      return;
    }
    final code = WhisperLanguage.code(language);
    _lastSttScriptWarning = code;
    debugPrint(
      '⚠️ [STT] Lời ra chữ Latin trong khi ngôn ngữ = "$code" '
      '(script mong đợi: ${WhisperLanguage.scriptFor(code)}). '
      'Gợi ý: chọn model base/small rồi tạo lại.',
    );
  }

  bool _isGeneratingLrc = false;
  bool get isGeneratingLrc => _isGeneratingLrc;

  String get lastTranscriptText => _lastSttOutput?.result.fullText ?? '';

  String? _lastGeneratedLrcPath;
  String? get lastGeneratedLrcPath => _lastGeneratedLrcPath;

  void clearSttError() {
    if (_lastSttError != null || _lastSttScriptWarning != null) {
      _lastSttError = null;
      _lastSttScriptWarning = null;
      notifyListeners();
    }
  }
}

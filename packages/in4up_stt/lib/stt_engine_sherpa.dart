// packages/in4up_stt/lib/stt_engine_sherpa.dart
//
// SherpaSttEngine — Tích hợp Sherpa-ONNX (next-gen Kaldi / Zipformer)
// theo interface SttEngine (Strategy Pattern).
//
// WP4 (SHERPA-WP4-01 / PLAN-023):
// - VI profile (asr-vi-30M-int8): Simulated streaming via OfflineRecognizer + Silero VAD.
// - EN profile (asr-en-20M-streaming-int8): True live streaming via OnlineRecognizer.
// - File transcription: OfflineRecognizer.
// - Nhận luồng PCM 16kHz mono (16-bit little endian) trực tiếp từ App / AudioRecorder.
// - KHÔNG phụ thuộc trực tiếp vào package `record` trong `in4up_stt` (giữ package độc lập).

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'asr_model_routing.dart';
import 'asr/online_stream_flush.dart';
import 'models/content_id.dart';
import 'models/stt_config.dart';
import 'models/stt_result.dart';
import 'sherpa_bindings.dart';
import 'sherpa_model_manager.dart';
import 'stt_engine.dart';
import 'vad/sherpa_vad_core.dart';
import 'vad/live_pre_roll.dart';
import 'vad/finalize_segment.dart';
import 'vad/coalescing_async_action.dart';
import 'vad/buffered_pcm_stream.dart';
import 'vad/pcm16_chunk_decoder.dart';

/// Tham số model cần cung cấp khi gọi [transcribeFile] / [startListening] / [startLive].
class SherpaModelPaths {
  final String encoder;
  final String decoder;
  final String joiner;
  final String tokens;
  final int numThreads;
  final bool isStreaming;

  /// Họ model — quyết định `modelType` truyền cho sherpa-onnx.
  ///
  /// PARAKEET-001: Parakeet TDT là transducer NeMo, sherpa-onnx phải nhận
  /// `modelType: 'nemo_transducer'`; Zipformer để trống (tự nhận).
  final SherpaAsrFamily family;

  const SherpaModelPaths({
    required this.encoder,
    required this.decoder,
    required this.joiner,
    required this.tokens,
    this.numThreads = 2,
    this.isStreaming = false,
    this.family = SherpaAsrFamily.zipformer,
  });

  /// Bản sao có cùng đường dẫn nhưng gắn đúng họ model.
  SherpaModelPaths withFamily(SherpaAsrFamily newFamily) => SherpaModelPaths(
        encoder: encoder,
        decoder: decoder,
        joiner: joiner,
        tokens: tokens,
        numThreads: numThreads,
        isStreaming: isStreaming,
        family: newFamily,
      );

  /// Identity of an online recognizer configuration. Switching any model
  /// component or thread setting requires a fresh native recognizer.
  (String, String, String, String, int) get onlineIdentity =>
      (encoder, decoder, joiner, tokens, numThreads);

  /// `modelType` cho `OfflineModelConfig` (rỗng = sherpa tự nhận diện).
  String get offlineModelType =>
      family == SherpaAsrFamily.parakeet ? 'nemo_transducer' : '';

  /// Tạo từ Map (truyền trong options['sherpaModels'] hoặc options).
  static SherpaModelPaths? fromOptions(Map<String, dynamic>? options) {
    if (options == null) return null;
    final map = options['sherpaModels'] is Map<String, dynamic>
        ? options['sherpaModels'] as Map<String, dynamic>
        : options;

    final encoder = map['encoder'] as String?;
    final decoder = map['decoder'] as String?;
    final joiner = map['joiner'] as String?;
    final tokens = map['tokens'] as String?;
    if (encoder == null || decoder == null || joiner == null || tokens == null) {
      return null;
    }
    final familyName = map['family'] as String?;
    return SherpaModelPaths(
      encoder: encoder,
      decoder: decoder,
      joiner: joiner,
      tokens: tokens,
      numThreads: (map['numThreads'] as int?) ?? 2,
      isStreaming: (map['isStreaming'] as bool?) ?? false,
      family: familyName == SherpaAsrFamily.parakeet.name
          ? SherpaAsrFamily.parakeet
          : SherpaAsrFamily.zipformer,
    );
  }
}

/// Helper chuyển đổi PCM 16-bit little-endian thành Float32List [-1.0, 1.0].
Float32List pcm16ToFloat32(List<int> bytes) {
  final uint8List = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  final sampleCount = uint8List.length ~/ 2;
  if (sampleCount == 0) return Float32List(0);
  final byteData = ByteData.sublistView(uint8List);
  final floats = Float32List(sampleCount);
  for (var i = 0; i < sampleCount; i++) {
    final int16 = byteData.getInt16(i * 2, Endian.little);
    floats[i] = int16 / 32768.0;
  }
  return floats;
}

class SherpaSttEngine implements SttEngine {
  sherpa.OfflineRecognizer? _offline;

  /// Encoder + họ model đang nạp trong [_offline] — dùng để biết khi user đổi
  /// model (VI ↔ Parakeet) mà KHÔNG cần khởi động lại app: recognizer cũ phải
  /// được free rồi tạo lại, nếu không Parakeet sẽ decode bằng model Zipformer.
  String? _offlineModelKey;
  sherpa.OnlineRecognizer? _online;
  (String, String, String, String, int)? _onlineModelIdentity;
  sherpa.OnlineStream? _onlineStream;
  sherpa.VoiceActivityDetector? _vad;

  final _liveController = StreamController<SttResult>.broadcast();
  StreamSubscription? _pcmSubscription;
  late final _stopAction = CoalescingAsyncAction(_stopCurrentSession);

  bool _isListening = false;
  String _currentLanguage = 'en';
  String? _lastError;
  String _lastEnPartialText = '';

  // Dùng cho VI simulated streaming
  final List<double> _viSpeechSamples = [];
  final LivePreRoll _partialPreRoll = LivePreRoll();
  final Pcm16ChunkDecoder _pcmDecoder = Pcm16ChunkDecoder();
  final List<double> _vadRemainderSamples = [];
  int _lastViPartialSamplesCount = 0;

  SherpaSttEngine();

  @override
  String get engineName => 'sherpa';

  @override
  SttEngineCapabilities get capabilities => const SttEngineCapabilities(
        supportsFileTranscription: true,
        supportsLiveMic: true,
        supportsWordTimestamps: true,
        supportsOffline: true,
        supportsChunking: true,
      );

  bool get isListening => _isListening;
  String? get lastError => _lastError;

  @override
  Future<void> initialize() async {
    ensureSherpaBindings();
  }

  /// Giải phóng recognizer STREAMING (OnlineRecognizer + stream + state).
  ///
  /// Bắt buộc khi chuyển sang model offline: `acceptPcmSamples()` ưu tiên
  /// `_online` nếu nó còn sống, nên không dọn thì Parakeet/VI sẽ decode bằng
  /// model streaming cũ (sai ngôn ngữ) và ngốn thêm RAM.
  void _releaseOnline() {
    try {
      _onlineStream?.free();
    } catch (e) {
      debugPrint('⚠️ Free OnlineStream lỗi: $e');
    }
    _onlineStream = null;
    try {
      _online?.free();
    } catch (e) {
      debugPrint('⚠️ Free OnlineRecognizer lỗi: $e');
    }
    _online = null;
    _onlineModelIdentity = null;
    _lastEnPartialText = '';
  }

  /// Giải phóng recognizer OFFLINE (OfflineRecognizer — model lớn, Parakeet
  /// ~670MB) trước khi nạp model streaming/khác.
  void _releaseOffline() {
    final offline = _offline;
    if (offline == null) return;
    try {
      offline.free();
    } catch (e) {
      debugPrint('⚠️ Free OfflineRecognizer lỗi: $e');
    }
    _offline = null;
    _offlineModelKey = null;
    _viSpeechSamples.clear();
    _vadRemainderSamples.clear();
    _partialPreRoll.clear();
    _lastViPartialSamplesCount = 0;
    try {
      _vad?.reset();
    } catch (_) {}
  }

  /// Khởi tạo offline recognizer từ model paths.
  ///
  /// ★ HARD GUARD (SHERPA-STREAM-001): model ZIPFORMER STREAMING không thể
  /// nạp qua OfflineRecognizer — ONNX Runtime (native C++) sẽ ABORT
  /// (SIGABRT: "Got invalid dimensions for input: x. Got: 51 Expected: 39")
  /// vì encoder streaming chỉ nhận chunk cố định (39 frames). Dart try/catch
  /// KHÔNG BẮT ĐƯỢC crash native → phải chặn Ở ĐÂY, trước khi tạo recognizer,
  /// và trả lỗi rõ để UI hiển thị thay vì app chết.
  Future<void> _initOffline(SherpaModelPaths paths) async {
    final modelKey = '${paths.family.name}|${paths.encoder}';
    if (_offline != null && _offlineModelKey == modelKey) return;
    if (_offline != null) {
      // Đổi model (vd VI Zipformer → Parakeet): phải free recognizer cũ, nếu
      // không tiến trình vẫn decode bằng model trước đó (native giữ encoder
      // trong RAM) và kết quả ra sai ngôn ngữ.
      debugPrint('♻️ SherpaSttEngine: đổi model offline '
          '($_offlineModelKey → $modelKey) — free recognizer cũ');
      try {
        _offline!.free();
      } catch (e) {
        debugPrint('⚠️ Free OfflineRecognizer cũ lỗi: $e');
      }
      _offline = null;
      _offlineModelKey = null;
    }
    // Re-check kép: trust flag `isStreaming` + dò lại từ tên/metadata
    // (options truyền tay có thể thiếu flag — default false = nguy hiểm).
    final isStreaming =
        paths.isStreaming || SherpaModelManager.isStreamingEncoderOnnx(paths.encoder);
    if (isStreaming) {
      _lastError =
          'Model Zipformer này là bản STREAMING (live) — không dùng được với '
          'OfflineRecognizer (app sẽ crash). Model streaming dùng cho LIVE STT; '
          'để nhận diện file/đoạn audio hãy dùng model OFFLINE '
          '(tên không có chữ "streaming", vd asr-vi-30M-int8).';
      debugPrint('⛔ SherpaSttEngine: CHẶN OfflineRecognizer cho model streaming: '
          '${paths.encoder}');
      return;
    }
    ensureSherpaBindings();
    final config = sherpa.OfflineRecognizerConfig(
      model: sherpa.OfflineModelConfig(
        transducer: sherpa.OfflineTransducerModelConfig(
          encoder: paths.encoder,
          decoder: paths.decoder,
          joiner: paths.joiner,
        ),
        tokens: paths.tokens,
        numThreads: paths.numThreads,
        // PARAKEET-001: `nemo_transducer` cho Parakeet TDT; Zipformer để rỗng
        // (sherpa-onnx tự nhận từ metadata ONNX như trước).
        modelType: paths.offlineModelType,
      ),
    );
    _offline = sherpa.OfflineRecognizer(config);
    _offlineModelKey = modelKey;
  }

  /// Khởi tạo online (streaming) recognizer từ model paths.
  Future<void> _initOnline(SherpaModelPaths paths) async {
    final identity = paths.onlineIdentity;
    if (_online != null && _onlineModelIdentity == identity) return;
    _releaseOnline();
    ensureSherpaBindings();
    final config = sherpa.OnlineRecognizerConfig(
      model: sherpa.OnlineModelConfig(
        transducer: sherpa.OnlineTransducerModelConfig(
          encoder: paths.encoder,
          decoder: paths.decoder,
          joiner: paths.joiner,
        ),
        tokens: paths.tokens,
        numThreads: paths.numThreads,
      ),
    );
    _online = sherpa.OnlineRecognizer(config);
    _onlineModelIdentity = identity;
  }

  /// Khởi tạo Silero VAD detector.
  Future<void> _initVad(String vadPath) async {
    if (_vad != null) return;
    ensureSherpaBindings();
    final config = sherpa.VadModelConfig(
      sileroVad: sherpa.SileroVadModelConfig(
        model: vadPath,
        threshold: 0.5,
        minSilenceDuration: 0.6,
        minSpeechDuration: 0.25,
        maxSpeechDuration: 15.0,
        windowSize: SherpaVadCore.windowSize,
      ),
      sampleRate: SherpaVadCore.sampleRate,
      numThreads: 2,
      debug: kDebugMode,
    );
    _vad = sherpa.VoiceActivityDetector(
      config: config,
      bufferSizeInSeconds: 24,
    );
  }

  @override
  Future<SttResult> transcribeFile(
    String audioPath, {
    Map<String, dynamic>? options,
  }) async {
    var models = SherpaModelPaths.fromOptions(options);
    final lang = (options?['language'] as String?) ?? 'en';
    final manager = SherpaModelManager();

    if (models == null) {
      // Model có thể vừa được import ⇒ quét lại state trước khi kết luận thiếu.
      await manager.ensureFresh();
      models = manager.getAsrModelPaths(lang);
    }

    if (models == null) {
      final profile = AsrModelRouter.profileForIdOrLanguage(lang);
      return SttFileResult.failure(
        profile == null
            ? 'App chưa có model STT cho ngôn ngữ này (chỉ có Tiếng Việt '
                'offline, English streaming và Parakeet 25 ngôn ngữ châu Âu) '
                '— hãy chọn ngôn ngữ khác trong Quản lý Model AI.'
            : 'Chưa cài model ${profile.name}. Mở Quản lý Model AI '
                'để tải/import model (encoder/decoder/joiner + tokens.txt).',
      ).result;
    }

    // ★ Model streaming (live) KHÔNG dùng cho transcribe file —
    // OfflineRecognizer + model streaming = SIGABRT (SHERPA-STREAM-001).
    // Báo lỗi RÕ, không crash.
    if (models.isStreaming ||
        SherpaModelManager.detectEncoderKind(models.encoder) ==
            SherpaAsrEncoderKind.streaming) {
      return SttFileResult.failure(
        'Model Zipformer đang chọn là bản STREAMING (live) — không dùng '
        'được cho nhận diện file/đoạn audio/LRC (app sẽ crash). Hãy tải model '
        'OFFLINE trong Quản lý Model AI (vd: Tiếng Việt asr-vi-30M-int8).',
      ).result;
    }

    await _initOffline(models);
    if (_offline == null) {
      return SttFileResult.failure('Sherpa offline recognizer init thất bại.')
          .result;
    }

    // Đọc WAV (sherpa hỗ trợ đọc file wav 16kHz trực tiếp).
    final wave = sherpa.readWave(audioPath);
    if (wave == null || wave.samples.isEmpty) {
      return SttFileResult.failure('Không đọc được WAV: $audioPath').result;
    }

    final stream = _offline!.createStream();
    try {
      stream.acceptWaveform(samples: wave.samples, sampleRate: wave.sampleRate);
      _offline!.decode(stream);
      final result = _offline!.getResult(stream);

      final text = (result.text ?? '').trim();
      final fingerprint =
          (options?['audioFingerprint'] as String?) ?? _hashPath(audioPath);

      final segments = _buildSegments(
        text: text,
        timestamps: result.timestamps,
        tokens: result.tokens,
        audioFingerprint: fingerprint,
      );

      return SttResult(
        fullText: text,
        segments: segments,
        engineUsed: SttEngineType.sherpa,
        language: lang,
        processingTime: Duration.zero,
        audioFingerprint: fingerprint,
        hasWordTimestamps: segments.any((s) => s.words.isNotEmpty),
        isFinal: true,
      );
    } finally {
      stream.free();
    }
  }

  /// Bắt đầu phiên live STT nhận trực tiếp luồng PCM bytes (16-bit 16kHz mono).
  Future<bool> startLive({
    required String language,
    required Stream<List<int>> pcmStream,
    SherpaModelPaths? modelPaths,
    String? vadModelPath,
  }) async {
    // Capture immediately: model/VAD initialization may take several seconds.
    final bufferedPcm = BufferedPcmStream(pcmStream);
    var attached = false;
    try {
    await stopListening();
    _currentLanguage = language;
    _lastError = null;

    final manager = SherpaModelManager();
    // Model có thể vừa được import/tải ⇒ bảo đảm state không cũ (CABIN-ASR-002:
    // vào Cabin trực tiếp trước đây chưa từng `initialize()` → báo thiếu model sai).
    if (modelPaths == null) await manager.ensureFresh();
    var paths = modelPaths ?? manager.getAsrModelPaths(language);
    if (paths == null) {
      final profile = AsrModelRouter.profileForIdOrLanguage(language);
      _lastError = profile == null
          ? 'App chưa có model Zipformer offline cho ngôn ngữ này '
              '($language). Hãy chọn Tiếng Việt/English hoặc dùng engine Hệ thống.'
          : 'Chưa có model Zipformer cho ${profile.language.toUpperCase()} '
              '(${profile.id}). Hãy mở Quản lý Model AI để tải/import model.';
      debugPrint('⚠️ SherpaSttEngine: $_lastError');
      return false;
    }

    // Nội dung encoder là nguồn sự thật cho route Online/Offline (tên folder
    // có thể sai nếu user import nhầm — xem SHERPA-STREAM-001).
    final encoderKind = SherpaModelManager.detectEncoderKind(paths.encoder);
    final useOnlineStreaming = encoderKind == SherpaAsrEncoderKind.streaming ||
        (encoderKind == SherpaAsrEncoderKind.unknown && paths.isStreaming);

    if (useOnlineStreaming) {
      // True live streaming token-by-token via OnlineRecognizer
      // PARAKEET-002: đổi từ model offline (Parakeet ~670MB) sang streaming thì
      // PHẢI free offline trước — nếu không cả 2 recognizer cùng nằm trong RAM.
      _releaseOffline();
      try {
        await _initOnline(paths);
        if (_online == null) {
          throw Exception('Không tạo được OnlineRecognizer');
        }
        _onlineStream?.free();
        _onlineStream = _online!.createStream();
        _lastEnPartialText = '';
      } catch (e) {
        _lastError = 'Khởi tạo Sherpa streaming STT thất bại: $e';
        debugPrint('❌ SherpaSttEngine Online init error: $e');
        return false;
      }
    } else {
      // ★ Guard sớm (SHERPA-STREAM-001): model streaming lọt vào nhánh
      // offline (flag sai / options thiếu flag) → chặn trước khi tạo
      // OfflineRecognizer (nguyên nhân SIGABRT "Expected: 39").
      if (encoderKind == SherpaAsrEncoderKind.streaming) {
        _lastError =
            'Model Zipformer cho $language là bản STREAMING — không dùng '
            'được cho offline STT (app sẽ crash). Hãy dùng model OFFLINE '
            '(vd asr-vi-30M-int8) hoặc chạy live bằng model streaming.';
        debugPrint('⛔ SherpaSttEngine startLive: chặn offline path cho model streaming: '
            '${paths.encoder}');
        return false;
      }
      // Non-streaming / Simulated streaming via OfflineRecognizer + Silero VAD
      final vadPath =
          vadModelPath ?? manager.vadInfo.localPath ?? await _resolveDefaultVadPath();

      if (vadPath == null || !File(vadPath).existsSync()) {
        _lastError =
            'Chưa có model Silero VAD (cần cho nhận diện offline). Mở Quản lý Model AI để tải VAD.';
        debugPrint('⚠️ SherpaSttEngine: $_lastError');
        return false;
      }

      // ★ PARAKEET-002: nhánh offline phải DỌN nhánh online. Bản cũ chỉ free
      // `_onlineStream` bên trong nhánh streaming, nên sau khi dùng EN
      // streaming (Zipformer 20M) mà chuyển sang model offline (Parakeet/VI),
      // `acceptPcmSamples()` vẫn thấy `_online != null && _onlineStream != null`
      // ⇒ decode bằng model EN cũ: chọn tiếng Đức mà ra chữ tiếng Anh.
      _releaseOnline();
      try {
        await _initOffline(paths);
        if (_offline == null) {
          throw Exception('Không tạo được OfflineRecognizer');
        }
        await _initVad(vadPath);
        _viSpeechSamples.clear();
        _vadRemainderSamples.clear();
        _partialPreRoll.clear();
        _lastViPartialSamplesCount = 0;
        // sherpa-onnx 1.13.8 clear() empties only the output queue; reset()
        // also clears Silero state and samples retained from the prior session.
        _vad?.reset();
      } catch (e) {
        _lastError = 'Khởi tạo Sherpa offline STT thất bại: $e';
        debugPrint('❌ SherpaSttEngine Offline init error: $e');
        return false;
      }
    }

    _isListening = true;

    // Lắng nghe luồng PCM
    _pcmSubscription = bufferedPcm.stream.listen(
      (bytes) {
        if (!_isListening) return;
        acceptPcmBytes(bytes);
      },
      onError: (e) {
        debugPrint('❌ SherpaSttEngine PCM stream error: $e');
        _lastError = '$e';
        stopListening();
      },
      onDone: () {
        debugPrint('ℹ️ SherpaSttEngine PCM stream done');
        stopListening();
      },
      cancelOnError: true,
    );

    attached = true;
    debugPrint('🎙️ SherpaSttEngine started live listening ($language, isStreaming=${paths.isStreaming})');
    return true;
    } finally {
      if (!attached) await bufferedPcm.dispose();
    }
  }

  /// Nạp các byte PCM 16-bit mono 16kHz vào engine.
  void acceptPcmBytes(List<int> bytes) {
    if (!_isListening) return;
    final floats = _pcmDecoder.convert(bytes);
    if (floats.isEmpty) return;
    acceptPcmSamples(floats);
  }

  /// Nạp các mẫu Float32List [-1.0, 1.0] vào engine.
  void acceptPcmSamples(Float32List samples) {
    if (!_isListening) return;

    if (_online != null && _onlineStream != null) {
      _processOnlineSamples(samples);
    } else if (_offline != null && _vad != null) {
      _processOfflineVadSamples(samples);
    }
  }

  void _processOfflineVadSamples(Float32List samples) {
    final vad = _vad;
    final offline = _offline;
    if (vad == null || offline == null) return;

    // Gom mẫu theo frame 512 mẫu (32ms @ 16kHz) cho Silero VAD
    _vadRemainderSamples.addAll(samples);

    while (_vadRemainderSamples.length >= SherpaVadCore.windowSize) {
      final frameList = _vadRemainderSamples.sublist(0, SherpaVadCore.windowSize);
      _vadRemainderSamples.removeRange(0, SherpaVadCore.windowSize);
      final frame = Float32List.fromList(frameList);

      vad.acceptWaveform(frame);

      final isDetected = vad.isDetected();
      if (isDetected) {
        if (_viSpeechSamples.isEmpty) {
          _viSpeechSamples.addAll(_partialPreRoll.take());
        }
        _viSpeechSamples.addAll(frame);

        // Nhận diện từng phần định kỳ khi buffer speech tăng thêm >= 0.5s (8000 mẫu)
        if (_viSpeechSamples.length - _lastViPartialSamplesCount >= 8000) {
          _lastViPartialSamplesCount = _viSpeechSamples.length;
          _runOfflinePartialDecode(offline);
        }
      } else if (_viSpeechSamples.isEmpty) {
        _partialPreRoll.add(frame);
      }

      // Xử lý các segment câu đã hoàn tất từ VAD
      while (!vad.isEmpty()) {
        final seg = vad.front();
        vad.pop();
        _runOfflineSegmentDecode(offline, seg.samples);
      }
    }
  }

  void _runOfflinePartialDecode(sherpa.OfflineRecognizer offline) {
    if (_viSpeechSamples.length < 4800) return; // < 0.3s -> bỏ qua
    try {
      final stream = offline.createStream();
      try {
        final samples = Float32List.fromList(_viSpeechSamples);
        stream.acceptWaveform(samples: samples, sampleRate: SherpaVadCore.sampleRate);
        offline.decode(stream);
        final res = offline.getResult(stream);
        final text = (res.text ?? '').trim();
        if (text.isNotEmpty) {
          _liveController.add(SttResult(
            fullText: text,
            segments: const [],
            engineUsed: SttEngineType.sherpa,
            language: _currentLanguage,
            processingTime: Duration.zero,
            audioFingerprint: '',
            isFinal: false,
          ));
        }
      } finally {
        stream.free();
      }
    } catch (e) {
      debugPrint('⚠️ Sherpa offline partial decode error: $e');
    }
  }

  void _runOfflineSegmentDecode(sherpa.OfflineRecognizer offline, Float32List segSamples) {
    try {
      finalizeVadSegment(
        sampleCount: segSamples.length,
        clearPartial: () {
          _viSpeechSamples.clear();
          _lastViPartialSamplesCount = 0;
        },
        decode: () {
          final stream = offline.createStream();
          try {
            stream.acceptWaveform(
              samples: segSamples,
              sampleRate: SherpaVadCore.sampleRate,
            );
            offline.decode(stream);
            final res = offline.getResult(stream);
            final text = (res.text ?? '').trim();
            if (text.isNotEmpty) {
              final segments = _buildSegments(
                text: text,
                timestamps: res.timestamps,
                tokens: res.tokens,
                audioFingerprint: '',
              );
              _liveController.add(SttResult(
                fullText: text,
                segments: segments,
                engineUsed: SttEngineType.sherpa,
                language: _currentLanguage,
                processingTime: Duration.zero,
                audioFingerprint: '',
                hasWordTimestamps: segments.any((s) => s.words.isNotEmpty),
                isFinal: true,
              ));
            }
          } finally {
            stream.free();
          }
        },
      );
    } catch (e) {
      _lastError = 'Sherpa offline segment decode error: $e';
      debugPrint('⚠️ $_lastError');
    }
  }

  void _processOnlineSamples(Float32List samples) {
    final online = _online;
    final stream = _onlineStream;
    if (online == null || stream == null) return;

    try {
      stream.acceptWaveform(samples: samples, sampleRate: 16000);
      while (online.isReady(stream)) {
        online.decode(stream);
      }

      final res = online.getResult(stream);
      final currentText = (res.text ?? '').trim();

      if (currentText.isNotEmpty && currentText != _lastEnPartialText) {
        _lastEnPartialText = currentText;
        _liveController.add(SttResult(
          fullText: currentText,
          segments: const [],
          engineUsed: SttEngineType.sherpa,
          language: _currentLanguage,
          processingTime: Duration.zero,
          audioFingerprint: '',
          isFinal: false,
        ));
      }

      if (online.isEndpoint(stream)) {
        final finalRes = online.getResult(stream);
        final finalText = (finalRes.text ?? '').trim();
        if (finalText.isNotEmpty) {
          final segments = _buildSegments(
            text: finalText,
            timestamps: finalRes.timestamps,
            tokens: finalRes.tokens,
            audioFingerprint: '',
          );
          _liveController.add(SttResult(
            fullText: finalText,
            segments: segments,
            engineUsed: SttEngineType.sherpa,
            language: _currentLanguage,
            processingTime: Duration.zero,
            audioFingerprint: '',
            hasWordTimestamps: segments.any((s) => s.words.isNotEmpty),
            isFinal: true,
          ));
        }
        online.reset(stream);
        _lastEnPartialText = '';
      }
    } catch (e) {
      debugPrint('⚠️ Sherpa streaming decode error: $e');
    }
  }

  @override
  Stream<SttResult> get liveResultStream => _liveController.stream;

  @override
  Future<bool> startListening({
    String language = 'en-US',
    Map<String, dynamic>? options,
  }) async {
    final pcmStream = options?['pcmStream'] as Stream<List<int>>?;
    if (pcmStream != null) {
      return startLive(
        language: language,
        pcmStream: pcmStream,
        modelPaths: SherpaModelPaths.fromOptions(options),
      );
    }
    // Nếu không truyền pcmStream, chỉ khởi tạo recognizer
    final models = SherpaModelPaths.fromOptions(options) ??
        SherpaModelManager().getAsrModelPaths(language);
    if (models == null) return false;
    if (models.isStreaming) {
      _releaseOffline();
      await _initOnline(models);
      return _online != null;
    } else {
      _releaseOnline();
      await _initOffline(models);
      return _offline != null;
    }
  }

  @override
  Future<void> stopListening() => _stopAction.run();

  Future<void> _stopCurrentSession() async {
    await _pcmSubscription?.cancel();
    _pcmSubscription = null;
    _pcmDecoder.reset();

    if (_isListening) {
      if (_offline != null && _vad != null) {
        if (_vad != null) {
          _vad!.flush();
          while (!_vad!.isEmpty()) {
            final seg = _vad!.front();
            _vad!.pop();
            _runOfflineSegmentDecode(_offline!, seg.samples);
          }
        }
        if (_viSpeechSamples.length >= 4800) {
          _runOfflineSegmentDecode(_offline!, Float32List.fromList(_viSpeechSamples));
        }
        _viSpeechSamples.clear();
        _vadRemainderSamples.clear();
        _partialPreRoll.clear();
        _lastViPartialSamplesCount = 0;
        _vad?.reset();
      } else if (_online != null && _onlineStream != null) {
        final online = _online!;
        final stream = _onlineStream!;
        try {
          // sherpa-onnx buffers trailing context. inputFinished + decode must
          // precede getResult or the final part of the utterance is dropped.
          final res = finishOnlineStream(
            inputFinished: stream.inputFinished,
            isReady: () => online.isReady(stream),
            decode: () => online.decode(stream),
            getResult: () => online.getResult(stream),
          );
          final finalText = (res.text ?? '').trim();
          if (finalText.isNotEmpty) {
            final segments = _buildSegments(
              text: finalText,
              timestamps: res.timestamps,
              tokens: res.tokens,
              audioFingerprint: '',
            );
            _liveController.add(SttResult(
              fullText: finalText,
              segments: segments,
              engineUsed: SttEngineType.sherpa,
              language: _currentLanguage,
              processingTime: Duration.zero,
              audioFingerprint: '',
              hasWordTimestamps: segments.any((s) => s.words.isNotEmpty),
              isFinal: true,
            ));
          }
        } catch (e) {
          _lastError = 'Sherpa streaming finalization failed: $e';
          debugPrint('⚠️ $_lastError');
        } finally {
          try {
            stream.free();
          } catch (e) {
            debugPrint('⚠️ Free OnlineStream lỗi: $e');
          }
          _onlineStream = null;
          _lastEnPartialText = '';
        }
      }
    }

    _isListening = false;
  }

  @override
  Future<void> dispose() async {
    await stopListening();
    _releaseOnline();

    try {
      _offline?.free();
    } catch (_) {}
    _offline = null;
    _offlineModelKey = null;

    try {
      _vad?.free();
    } catch (_) {}
    _vad = null;

    if (!_liveController.isClosed) await _liveController.close();
  }

  List<SttSegment> _buildSegments({
    required String text,
    required List<dynamic> timestamps,
    required List<dynamic> tokens,
    required String audioFingerprint,
  }) {
    final words = <SttWord>[];
    final n = timestamps.length < tokens.length
        ? timestamps.length
        : tokens.length;
    for (var i = 0; i < n; i++) {
      final token = tokens[i].toString();
      final ts = timestamps[i];
      final startSec = ts is num ? ts.toDouble() : 0.0;
      words.add(SttWord(
        word: token,
        startSeconds: startSec,
        endSeconds: startSec + 0.3,
        confidence: 1.0,
      ));
    }
    if (words.isEmpty && text.isNotEmpty) {
      return [
        SttSegment(
          id: 0,
          uid: ContentId.segmentUid(
            audioFingerprint: audioFingerprint,
            startMs: 0,
            text: text,
          ),
          startSeconds: 0,
          endSeconds: 0,
          text: text,
          words: const [],
          avgConfidence: 1.0,
        ),
      ];
    }

    final segments = <SttSegment>[];
    var current = <SttWord>[];
    for (var i = 0; i < words.length; i++) {
      current.add(words[i]);
      final gap = i < words.length - 1
          ? words[i + 1].startSeconds - words[i].endSeconds
          : 1.0;
      if (gap > 0.7 || i == words.length - 1) {
        final startMs = (current.first.startSeconds * 1000).round();
        final segText = current.map((w) => w.word).join(' ').trim();
        if (segText.isNotEmpty) {
          segments.add(SttSegment(
            id: segments.length,
            uid: ContentId.segmentUid(
              audioFingerprint: audioFingerprint,
              startMs: startMs,
              text: segText,
            ),
            startSeconds: current.first.startSeconds,
            endSeconds: current.last.endSeconds,
            text: segText,
            words: List.from(current),
            avgConfidence: 1.0,
          ));
        }
        current = [];
      }
    }
    return segments;
  }

  Future<String?> _resolveDefaultVadPath() async {
    final vadInfo = SherpaModelManager().vadInfo;
    if (vadInfo.isReady && vadInfo.localPath != null) {
      return vadInfo.localPath;
    }
    return null;
  }

  String _hashPath(String path) =>
      'fp_${path.hashCode.abs().toRadixString(16)}';
}

// lib/features/mascot/lipsync/services/tts_lip_sync_coordinator.dart
//
// LS-P0-5 / PLAN-065 — Bộ điều phối khẩu hình Sara cho mọi luồng TTS:
//   * Chọn mapper theo ngôn ngữ (`vi*` → `ViSyllablePhonemeMapper`, còn lại
//     → `TextPhonemeMapper` EN).
//   * Chọn tầng thời gian chuẩn xác nhất:
//       - WAV PCM trên đĩa (Piper / VieNeu / cache WAV) + `positionStream`
//         → Tầng A1 (`pcm_anchored`) + nội suy con 33 ms (~30 FPS) + bù trễ
//         thị giác `+42 ms` (`LipSyncClock.kNaturalVisualLeadMs`).
//       - File nén (MP3 Edge/Google/OpenAI) hoặc URL stream + `positionStream`
//         → `buildNaturalProsody` (ngắt hơi dấu câu tự nhiên, time-warp khớp
//         từng mili-giây theo `mediaDurationMs` hoặc `durationStream`) + nội suy
//         33 ms khóa pha `positionStream` (chấm dứt hoàn toàn lỗi nhảy cóc 200 ms).
//       - `System TTS` (`flutter_tts`) → `buildNaturalProsody` (~76 ms/âm vị) +
//         khóa mốc từ thời gian thực Tầng B qua `onRealtimeWordBoundary` từ
//         `FlutterTts.setProgressHandler` (0 ms trôi tích lũy suốt đoạn dài).
//   * Đồng bộ epoch với `TtsService`: stop / barge-in gọi `onStopped()` đồng bộ
//     → trả rig về `sil` tức thì (0 ms ≤ 60 ms DoD).

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../domain/articulatory_rig.dart';
import '../domain/sara_expressive_rig.dart';
import '../domain/viseme_event.dart';
import 'lip_sync_clock.dart';
import 'phoneme_viseme.dart';
import 'text_phoneme_mapper.dart';
import 'tiered_timing_engine.dart';
import 'tts_lip_sync_capability.dart';
import 'vi_syllable_phoneme_mapper.dart';
import 'wav_pcm_decoder.dart';

class TtsLipSyncCoordinator extends ChangeNotifier {
  TtsLipSyncCoordinator();

  static final TtsLipSyncCoordinator instance = TtsLipSyncCoordinator();

  static const VisemeEvent _kSilEvent = VisemeEvent(
    startMs: 0,
    endMs: 1,
    viseme: VisemeId.sil,
  );

  LipSyncClock? _clock;
  StreamSubscription<Duration?>? _durationSub;
  VisemeTimeline? _timeline;
  List<PhonemeViseme> _phonemes = const [];
  List<ProsodicWordAnchor> _wordAnchors = const [];
  VisemeEvent _currentEvent = _kSilEvent;
  String _currentSpokenText = '';
  String _currentWord = '';
  bool _isActive = false;
  bool _isPaused = false;
  int _sessionGen = 0;
  int _activeEpoch = -1;
  Float32List? _acousticEnvelope20ms;
  final Stopwatch _offlineWallStopwatch = Stopwatch();

  VisemeTimeline? get timeline => _timeline;
  List<PhonemeViseme> get phonemes => _phonemes;
  List<ProsodicWordAnchor> get wordAnchors => _wordAnchors;
  VisemeEvent get currentEvent {
    if (_isActive && !_isPaused && _clock != null && _clock!.isRunning) {
      return _clock!.currentEvent ?? _currentEvent;
    }
    return _currentEvent;
  }

  ArticulatoryRig7 get targetRig {
    if (_isActive &&
        !_isPaused &&
        _clock != null &&
        _clock!.isRunning &&
        _timeline != null) {
      return coarticulateTimelineRig(
        timeline: _timeline!,
        queryMs: _clock!.effectiveQueryPositionMs,
        acousticEnergy: _sampleAcousticEnergy(_clock!.effectivePositionMs),
      );
    }
    return rigForViseme(currentEvent.viseme);
  }
  String get currentSpokenText => _currentSpokenText;
  String get currentWord => _currentWord;
  int get currentPositionMs => _clock?.positionMs ?? 0;
  bool get isActive => _isActive;
  bool get isPaused => _isPaused;

  /// Bắt đầu khẩu hình cho một đoạn phát qua `AudioPlayer` (file hoặc URL).
  Future<void> startMediaUtterance({
    required String text,
    required String language,
    required int epoch,
    required bool Function() isEpochValid,
    required Stream<Duration> positionStream,
    Stream<Duration?>? durationStream,
    String? filePath,
    int? mediaDurationMs,
    double speed = 1.0,
    String? sidecarJson,
    String? audioId,
  }) async {
    final gen = ++_sessionGen;
    await _durationSub?.cancel();
    _durationSub = null;
    try {
      if (text.trim().isEmpty || !isEpochValid() || gen != _sessionGen) return;

      DecodedWavPcm? wav;
      if (filePath != null &&
          filePath.isNotEmpty &&
          filePath.toLowerCase().endsWith('.wav')) {
        wav = await decodeWavPcmFile(filePath);
        if (!isEpochValid() || gen != _sessionGen) return;
      }

      final resolvedAudioId = audioId ?? filePath ?? 'tts-epoch-$epoch';
      final hasSidecar = sidecarJson != null && sidecarJson.isNotEmpty;

      VisemeTimeline timeline;
      List<PhonemeViseme> mapped;
      List<ProsodicWordAnchor> anchors = const [];

      if (hasSidecar || wav != null) {
        mapped = _mapPhonemes(text, language);
        if (mapped.isEmpty) return;
        final capability = TtsLipSyncCapability(
          hasSidecar: hasSidecar,
          hasPcm: wav != null,
          audioId: resolvedAudioId,
          speed: speed,
        );
        timeline = TieredTimingEngine.build(
          locale: language,
          phonemes: mapped,
          capability: capability,
          sidecarJson: sidecarJson,
          pcmSamples: wav?.samples,
          sampleRate: wav?.sampleRate,
          estimatedDurationMs: wav?.durationMs ?? mediaDurationMs,
        );
      } else {
        // File nén MP3 (Edge TTS, Google, OpenAI) hoặc URL stream:
        // dựng timeline ngữ điệu tự nhiên có nghỉ hơi dấu câu + co giãn đúng
        // theo độ dài thực của file âm thanh.
        final prosodic = TieredTimingEngine.buildNaturalProsody(
          text: text,
          locale: language,
          mapWord: (w) => _mapPhonemes(w, language),
          audioId: resolvedAudioId,
          targetDurationMs: mediaDurationMs,
          speed: 1.0, // positionStream của just_audio chạy theo thời gian nội dung
          includeMediaPadding: true,
        );
        if (prosodic.phonemes.isEmpty) return;
        timeline = prosodic.timeline;
        mapped = prosodic.phonemes;
        anchors = prosodic.wordAnchors;
      }

      _acousticEnvelope20ms =
          wav != null ? _extractAcousticEnvelope20ms(wav) : null;
      _offlineWallStopwatch
        ..stop()
        ..reset();
      _currentSpokenText = text.trim();
      _activateClock(
        timeline: timeline,
        mapped: mapped,
        anchors: anchors,
        epoch: epoch,
        visualLeadMs: LipSyncClock.kNaturalVisualLeadMs,
        playbackSpeed: speed,
        configure: (clock) {
          clock.attachPositionStream(
            positionStream,
            expectedEpoch: epoch,
            isEpochStillValid: isEpochValid,
            enableSubFrameInterpolation: true,
          );
          clock.start();
        },
      );

      // Nếu lúc bắt đầu phát chưa giải mã xong độ dài thực của MP3/URL, lắng
      // nghe `durationStream` để co giãn lại timeline khớp khít ngay khi có!
      if (wav == null &&
          !hasSidecar &&
          (mediaDurationMs == null || mediaDurationMs <= 50) &&
          durationStream != null) {
        _durationSub = durationStream.listen((d) {
          if (gen != _sessionGen || !isEpochValid() || d == null) return;
          final actualMs = d.inMilliseconds;
          if (actualMs <= 50) return;
          _durationSub?.cancel();
          _durationSub = null;
          final updated = TieredTimingEngine.buildNaturalProsody(
            text: text,
            locale: language,
            mapWord: (w) => _mapPhonemes(w, language),
            audioId: resolvedAudioId,
            targetDurationMs: actualMs,
            speed: 1.0,
            includeMediaPadding: true,
          );
          if (updated.phonemes.isNotEmpty) {
            _timeline = updated.timeline;
            _wordAnchors = updated.wordAnchors;
            _clock?.updateTimeline(updated.timeline);
            _syncFromClock();
          }
        });
      }
    } catch (e) {
      debugPrint('🍃 LS-P0-5: lỗi dựng timeline media ($e)');
    }
  }

  /// Bắt đầu khẩu hình cho `OfflineTtsEngine` (`flutter_tts` — Tầng B/C).
  void startTimerUtterance({
    required String text,
    required String language,
    required int epoch,
    required bool Function() isEpochValid,
    double speed = 1.0,
  }) {
    ++_sessionGen;
    _durationSub?.cancel();
    _durationSub = null;
    try {
      final prosodic = TieredTimingEngine.buildNaturalProsody(
        text: text,
        locale: language,
        mapWord: (w) => _mapPhonemes(w, language),
        audioId: 'tts-offline-$epoch',
        speed: speed,
        includeMediaPadding: false,
      );
      if (prosodic.phonemes.isEmpty || !isEpochValid()) return;

      _acousticEnvelope20ms = null;
      _offlineWallStopwatch
        ..reset()
        ..start();
      _currentSpokenText = text.trim();
      _activateClock(
        timeline: prosodic.timeline,
        mapped: prosodic.phonemes,
        anchors: prosodic.wordAnchors,
        epoch: epoch,
        visualLeadMs: 0,
        playbackSpeed: 1.0, // duration đã chia theo `speed` ở buildNaturalProsody
        configure: (clock) {
          clock.startTimerClock(
            interval: const Duration(milliseconds: 16),
            isEpochStillValid: isEpochValid,
          );
        },
      );
    } catch (e) {
      debugPrint('🍃 LS-P0-5: lỗi dựng timeline timer ($e)');
    }
  }

  /// Khóa pha khẩu hình vào đúng từ mà OS TTS (`FlutterTts.setProgressHandler`)
  /// vừa bắt đầu phát âm ngoài đời thực (Tầng B thời gian thực — 0 ms trôi).
  void onRealtimeWordBoundary({
    int? epoch,
    required int startOffset,
    required int endOffset,
    required String word,
  }) {
    if (!_isActive || _isPaused) return;
    if (epoch != null && _activeEpoch != epoch) return;
    final clock = _clock;
    if (clock == null || _wordAnchors.isEmpty) return;

    ProsodicWordAnchor? best;
    var bestDist = 1 << 30;
    for (final anchor in _wordAnchors) {
      final dist = (anchor.charStart - startOffset).abs();
      if (dist < bestDist) {
        bestDist = dist;
        best = anchor;
        if (dist == 0) break;
      }
    }
    if (best == null) return;
    // Chỉ chấp nhận nếu mốc ký tự hợp lý (tránh chuỗi khác nhau).
    if (bestDist > 24 &&
        best.word.toLowerCase() != word.trim().toLowerCase()) {
      return;
    }
    _currentWord = best.word;
    // Tự hiệu chỉnh tốc độ đồng hồ theo tốc độ đọc thực tế của giọng OS
    // (Windows SAPI5 / Android / iOS) để các âm vị giữa hai từ không trôi lệch!
    final wallMs = _offlineWallStopwatch.elapsedMilliseconds;
    if (wallMs >= 160 && best.timelineStartMs >= 100) {
      final measuredRatio = (best.timelineStartMs / wallMs).clamp(0.55, 1.85);
      clock.playbackSpeed = 0.62 * clock.playbackSpeed + 0.38 * measuredRatio;
    }
    clock.jumpToPositionMs(best.timelineStartMs);
  }

  /// Dựng danh sách âm vị tĩnh cho `PhonemeScrubber` (không phát clock).
  List<PhonemeViseme> previewPhonemes(String text, {String language = 'en'}) =>
      _mapPhonemes(text, language);

  void onPaused() {
    if (!_isActive || _isPaused) return;
    _isPaused = true;
    _offlineWallStopwatch.stop();
    _clock?.pause();
    _currentEvent = _kSilEvent;
    notifyListeners();
  }

  void onResumed() {
    if (!_isActive || !_isPaused) return;
    _isPaused = false;
    _offlineWallStopwatch.start();
    _clock?.resume();
    _syncFromClock();
    notifyListeners();
  }

  /// Dừng đồng bộ ngay lập tức (stop / barge-in / hết câu).
  void onStopped() {
    ++_sessionGen;
    _durationSub?.cancel();
    _durationSub = null;
    _acousticEnvelope20ms = null;
    _offlineWallStopwatch
      ..stop()
      ..reset();
    final old = _clock;
    _clock = null;
    old?.dispose();
    if (!_isActive && _currentEvent.viseme == VisemeId.sil) return;
    _isActive = false;
    _isPaused = false;
    _currentWord = '';
    _currentEvent = _kSilEvent;
    notifyListeners();
  }

  List<PhonemeViseme> _mapPhonemes(String text, String language) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const [];
    final normalized = language.trim().toLowerCase();
    if (normalized.startsWith('vi')) {
      return ViSyllablePhonemeMapper.mapText(trimmed);
    }
    return TextPhonemeMapper.mapText(trimmed);
  }

  void _activateClock({
    required VisemeTimeline timeline,
    required List<PhonemeViseme> mapped,
    required List<ProsodicWordAnchor> anchors,
    required int epoch,
    required int visualLeadMs,
    required double playbackSpeed,
    required void Function(LipSyncClock clock) configure,
  }) {
    _clock?.dispose();
    _timeline = timeline;
    _phonemes = List.unmodifiable(mapped);
    _wordAnchors = List.unmodifiable(anchors);
    _activeEpoch = epoch;
    _isActive = true;
    _isPaused = false;
    _currentWord = anchors.isNotEmpty ? anchors.first.word : '';
    _currentEvent =
        timeline.events.isNotEmpty ? timeline.events.first : _kSilEvent;

    late final LipSyncClock clock;
    clock = LipSyncClock(
      timeline: timeline,
      epoch: epoch,
      visualLeadMs: visualLeadMs,
      playbackSpeed: playbackSpeed,
      onChanged: () {
        if (!identical(_clock, clock)) return;
        _syncFromClock();
      },
    );
    _clock = clock;
    configure(clock);
    notifyListeners();
  }

  void _syncFromClock() {
    final clock = _clock;
    if (clock == null) return;
    if (!clock.isRunning && !_isPaused) {
      _isActive = false;
      _currentWord = '';
      _currentEvent = _kSilEvent;
      notifyListeners();
      return;
    }
    final pos = clock.positionMs;
    if (_wordAnchors.isNotEmpty) {
      for (final a in _wordAnchors) {
        if (pos >= a.timelineStartMs && pos < a.timelineEndMs) {
          _currentWord = a.word;
          break;
        }
      }
    }
    final next = clock.currentEvent ?? _kSilEvent;
    if (_currentEvent == next) return;
    _currentEvent = next;
    notifyListeners();
  }

  @visibleForTesting
  void debugInjectTimeline(
    VisemeTimeline timeline, {
    List<PhonemeViseme> phonemes = const [],
  }) {
    _durationSub?.cancel();
    _durationSub = null;
    _acousticEnvelope20ms = null;
    _clock?.dispose();
    _clock = null;
    _timeline = timeline;
    _phonemes = List.unmodifiable(phonemes);
    _wordAnchors = const [];
    _isActive = true;
    _isPaused = false;
    _currentEvent =
        timeline.events.isNotEmpty ? timeline.events.first : _kSilEvent;
    notifyListeners();
  }

  /// Trích xuất đường bao năng lượng RMS mỗi 20 ms (chuẩn hóa 0..1 theo đỉnh
  /// phân vị cao của câu nói) từ file PCM `.wav` (VieNeu / Piper).
  static Float32List? _extractAcousticEnvelope20ms(DecodedWavPcm wav) {
    final samples = wav.samples;
    if (samples.isEmpty || wav.sampleRate <= 0) return null;
    final winSamples = math.max(1, (wav.sampleRate * 20) ~/ 1000);
    final frameCount = (samples.length + winSamples - 1) ~/ winSamples;
    if (frameCount <= 0) return null;

    final rawRms = Float32List(frameCount);
    final sorted = <double>[];
    for (var f = 0; f < frameCount; f++) {
      final start = f * winSamples;
      final end = math.min(samples.length, start + winSamples);
      var sumSq = 0.0;
      for (var i = start; i < end; i++) {
        final v = samples[i];
        sumSq += v * v;
      }
      final rms = math.sqrt(sumSq / math.max(1, end - start));
      rawRms[f] = rms;
      if (rms > 0.004) sorted.add(rms);
    }

    final refPeak = sorted.isEmpty
        ? 0.12
        : (() {
            sorted.sort();
            return math.max(0.02, sorted[(sorted.length * 92) ~/ 100]);
          })();

    final out = Float32List(frameCount);
    for (var f = 0; f < frameCount; f++) {
      // Nén động nhẹ căn bậc hai để âm nhỏ vẫn có chuyển động môi tinh tế.
      final norm = (rawRms[f] / refPeak).clamp(0.0, 1.25);
      out[f] = math.sqrt(norm / 1.25).clamp(0.0, 1.0);
    }
    return out;
  }

  double? _sampleAcousticEnergy(int positionMs) {
    final env = _acousticEnvelope20ms;
    if (env == null || env.isEmpty || positionMs < 0) return null;
    final exactIdx = positionMs / 20.0;
    final i0 = exactIdx.floor().clamp(0, env.length - 1);
    final i1 = (i0 + 1).clamp(0, env.length - 1);
    final frac = (exactIdx - i0).clamp(0.0, 1.0);
    return env[i0] + (env[i1] - env[i0]) * frac;
  }

  @override
  void dispose() {
    _durationSub?.cancel();
    _durationSub = null;
    _clock?.dispose();
    _clock = null;
    super.dispose();
  }
}

// lib/features/mascot/lipsync/services/tts_lip_sync_coordinator.dart
//
// LS-P0-5 — Bộ điều phối khẩu hình Sara cho mọi luồng TTS (PLAN-062 D2/D8):
//   * Chọn mapper theo ngôn ngữ (`vi*` → `ViSyllablePhonemeMapper`, còn lại
//     → `TextPhonemeMapper` EN).
//   * Chọn tầng thời gian tốt nhất qua `TieredTimingEngine`:
//       - Có WAV PCM trên đĩa (Piper / VieNeu / cache WAV) + `positionStream`
//         → Tầng A1 (`pcm_anchored`).
//       - File nén (MP3 Edge/Google/OpenAI) hoặc URL stream + `positionStream`
//         → Tầng C chạy theo `positionStream` thật của `AudioPlayer` (clock thật,
//         không trôi theo Timer giả định).
//       - `System TTS` (`flutter_tts`, không PCM/stream) → Tầng C + Timer 33 ms.
//   * Đồng bộ epoch với `TtsService`: stop / barge-in gọi `onStopped()` đồng bộ
//     → trả rig về `sil` tức thì (0 ms ≤ 60 ms DoD).
//   * Tách hẳn khỏi đường âm thanh: lỗi mapper/decoder không bao giờ ném ra
//     `TtsService`, tắt hình không chạm vào `AudioPlayer`/`OfflineTtsEngine`.

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/articulatory_rig.dart';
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
  VisemeTimeline? _timeline;
  List<PhonemeViseme> _phonemes = const [];
  VisemeEvent _currentEvent = _kSilEvent;
  bool _isActive = false;
  bool _isPaused = false;
  int _sessionGen = 0;

  VisemeTimeline? get timeline => _timeline;
  List<PhonemeViseme> get phonemes => _phonemes;
  VisemeEvent get currentEvent => _currentEvent;
  ArticulatoryRig7 get targetRig => rigForViseme(_currentEvent.viseme);
  bool get isActive => _isActive;
  bool get isPaused => _isPaused;

  /// Bắt đầu khẩu hình cho một đoạn phát qua `AudioPlayer` (file hoặc URL).
  Future<void> startMediaUtterance({
    required String text,
    required String language,
    required int epoch,
    required bool Function() isEpochValid,
    required Stream<Duration> positionStream,
    String? filePath,
    int? mediaDurationMs,
    double speed = 1.0,
    String? sidecarJson,
    String? audioId,
  }) async {
    final gen = ++_sessionGen;
    try {
      final mapped = _mapPhonemes(text, language);
      if (mapped.isEmpty || !isEpochValid() || gen != _sessionGen) return;

      DecodedWavPcm? wav;
      if (filePath != null && filePath.isNotEmpty) {
        wav = await decodeWavPcmFile(filePath);
        if (!isEpochValid() || gen != _sessionGen) return;
      }

      final resolvedAudioId = audioId ?? filePath ?? 'tts-epoch-$epoch';
      final capability = TtsLipSyncCapability(
        hasSidecar: sidecarJson != null && sidecarJson.isNotEmpty,
        hasPcm: wav != null,
        audioId: resolvedAudioId,
        speed: speed,
      );

      final timeline = TieredTimingEngine.build(
        locale: language,
        phonemes: mapped,
        capability: capability,
        sidecarJson: sidecarJson,
        pcmSamples: wav?.samples,
        sampleRate: wav?.sampleRate,
        estimatedDurationMs: wav?.durationMs ?? mediaDurationMs,
      );

      _activateClock(
        timeline: timeline,
        mapped: mapped,
        epoch: epoch,
        configure: (clock) {
          clock.attachPositionStream(
            positionStream,
            expectedEpoch: epoch,
            isEpochStillValid: isEpochValid,
          );
          clock.start();
        },
      );
    } catch (e) {
      debugPrint('🍃 LS-P0-5: lỗi dựng timeline media ($e)');
    }
  }

  /// Bắt đầu khẩu hình cho `OfflineTtsEngine` (`flutter_tts` — Tầng C + Timer).
  void startTimerUtterance({
    required String text,
    required String language,
    required int epoch,
    required bool Function() isEpochValid,
    double speed = 1.0,
  }) {
    ++_sessionGen;
    try {
      final mapped = _mapPhonemes(text, language);
      if (mapped.isEmpty || !isEpochValid()) return;

      final msPerPhoneme = (TieredTimingEngine.kClauseMsPerPhoneme /
              speed.clamp(0.4, 2.5))
          .round()
          .clamp(55, 280);
      final timeline = TieredTimingEngine.buildClauseIllustrative(
        locale: language,
        phonemes: mapped,
        durationMs: mapped.length * msPerPhoneme,
        audioId: 'tts-offline-$epoch',
      );

      _activateClock(
        timeline: timeline,
        mapped: mapped,
        epoch: epoch,
        configure: (clock) {
          clock.startTimerClock(isEpochStillValid: isEpochValid);
        },
      );
    } catch (e) {
      debugPrint('🍃 LS-P0-5: lỗi dựng timeline timer ($e)');
    }
  }

  /// Dựng danh sách âm vị tĩnh cho `PhonemeScrubber` (không phát clock).
  List<PhonemeViseme> previewPhonemes(String text, {String language = 'en'}) =>
      _mapPhonemes(text, language);

  void onPaused() {
    if (!_isActive || _isPaused) return;
    _isPaused = true;
    _clock?.pause();
    _currentEvent = _kSilEvent;
    notifyListeners();
  }

  void onResumed() {
    if (!_isActive || !_isPaused) return;
    _isPaused = false;
    _clock?.resume();
    _syncFromClock();
    notifyListeners();
  }

  /// Dừng đồng bộ ngay lập tức (stop / barge-in / hết câu).
  void onStopped() {
    ++_sessionGen;
    final old = _clock;
    _clock = null;
    old?.dispose();
    if (!_isActive && _currentEvent.viseme == VisemeId.sil) return;
    _isActive = false;
    _isPaused = false;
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
    required int epoch,
    required void Function(LipSyncClock clock) configure,
  }) {
    _clock?.dispose();
    _timeline = timeline;
    _phonemes = List.unmodifiable(mapped);
    _isActive = true;
    _isPaused = false;
    _currentEvent =
        timeline.events.isNotEmpty ? timeline.events.first : _kSilEvent;

    late final LipSyncClock clock;
    clock = LipSyncClock(
      timeline: timeline,
      epoch: epoch,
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
      _currentEvent = _kSilEvent;
      notifyListeners();
      return;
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
    _clock?.dispose();
    _clock = null;
    _timeline = timeline;
    _phonemes = List.unmodifiable(phonemes);
    _isActive = true;
    _isPaused = false;
    _currentEvent =
        timeline.events.isNotEmpty ? timeline.events.first : _kSilEvent;
    notifyListeners();
  }

  @override
  void dispose() {
    _clock?.dispose();
    _clock = null;
    super.dispose();
  }
}

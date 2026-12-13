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

import '../../../../core/language/speech_brand_lexicon.dart';
import '../domain/articulatory_rig.dart';
import '../domain/sara_expressive_rig.dart';
import '../domain/sagittal_oral_geometry.dart';
import '../domain/viseme_event.dart';
import 'bilingual_lip_sync_mapper.dart';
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
  int? _currentWordIndex;
  int? _currentPhonemeIndex;
  ProsodicStress _currentStress = ProsodicStress.none;
  String _currentTokenLocale = '';
  ArticulatoryRig7? _pausedRig;
  SagittalOralGeometry? _geometryBeforeReanchor;
  int _geometryReanchorMs = 0;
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
    if (_isActive && _isPaused && _pausedRig != null) return _pausedRig!;
    if (!_isActive) return ArticulatoryRig7.sil;
    return rigForEvent(currentEvent);
  }

  SagittalOralGeometry get targetGeometry {
    final clock = _clock;
    final tl = _timeline;
    if (_isActive && clock != null && tl != null) {
      final query = clock.effectiveQueryPositionMs;
      final target = SagittalOralGeometry.atTimeline(tl, query);
      final from = _geometryBeforeReanchor;
      if (from == null) return target;
      // OS word callbacks must correct media time immediately, but anatomy
      // must not teleport when that correction skips across phoneme targets.
      // Media-time age also freezes this transition exactly during pause.
      final t = ((query - _geometryReanchorMs) / 80).clamp(0.0, 1.0);
      return from.lerpTo(target, t * t * (3 - 2 * t));
    }
    return SagittalOralGeometry.sample(ArticulatoryRig7.sil);
  }

  String get currentSpokenText => _currentSpokenText;
  String get currentWord => _currentWord;

  /// Chỉ số từ trong [wordAnchors] (null khi đang ở khoảng nghỉ mệnh đề).
  int? get currentWordIndex => _currentWordIndex;

  /// Chỉ số âm vị thật trong [phonemes] — KHÔNG đoán bằng `indexWhere(viseme)`
  /// (ADR-0100 D1/D5: `indexWhere` luôn trúng âm đầu tiên cùng viseme cả câu).
  int? get currentPhonemeIndex {
    if (!_isActive) return null;
    final clock = _clock;
    final tl = _timeline;
    if (clock != null && clock.isRunning && tl != null) {
      final q = clock.effectiveQueryPositionMs;
      final ev = tl.eventAt(q);
      if (ev == null || ev.viseme == VisemeId.sil) return null;
      final idx = ev.phonemeIndex ?? tl.eventIndexAt(q);
      if (idx >= 0 && idx < _phonemes.length) return idx;
      return null;
    }
    return _currentPhonemeIndex;
  }

  /// Trọng âm hiệu dụng tại thởi điểm hiện tại (event → meta → từ).
  ProsodicStress get currentStress {
    if (!_isActive) return ProsodicStress.none;
    final ev = currentEvent;
    if (ev.viseme == VisemeId.sil) return ProsodicStress.none;
    final own = ev.effectiveStress;
    if (own != ProsodicStress.none) return own;
    final w = currentWordIndex;
    if (w != null && w >= 0 && w < _wordAnchors.length) {
      return _wordAnchors[w].stress;
    }
    return _currentStress;
  }

  /// Mức nhấn 0..1 cho chân mày / gật đầu biểu cảm (ADR-0100 D6).
  double get currentStressLevel => switch (currentStress) {
        ProsodicStress.primary => 1.0,
        ProsodicStress.secondary => 0.55,
        ProsodicStress.unstressed || ProsodicStress.none => 0.0,
      };

  /// Locale của token hiện tại (`vi-VN` / `en-US`), rỗng khi nghỉ hoặc dừng.
  String get currentTokenLocale {
    if (!_isActive) return '';
    final w = currentWordIndex;
    if (w != null && w >= 0 && w < _wordAnchors.length) {
      final loc = _wordAnchors[w].tokenLocale;
      if (loc.isNotEmpty) return loc;
    }
    return _currentTokenLocale;
  }

  /// IPA sạch của âm vị đang phát (null khi `sil` / không biết).
  String? get currentIpa {
    if (!_isActive || currentEvent.viseme == VisemeId.sil) return null;
    final raw = currentEvent.meta?.ipa;
    if (raw == null || raw.isEmpty) return null;
    return raw.replaceAll(RegExp(r'[ˈˌ]'), '');
  }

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
      final bilingual = _mapBilingual(text, language);
      final speechCopy = _expandBrandForUtterance(
        text,
        language,
        bilingual.locale,
      );

      if (hasSidecar || wav != null) {
        mapped = hasSidecar ? _mapPhonemes(text, language) : bilingual.phonemes;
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
          speed:
              1.0, // positionStream của just_audio chạy theo thời gian nội dung
          includeMediaPadding: true,
          bilingual: bilingual,
          speechText: speechCopy,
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
            subFrameInterval: const Duration(milliseconds: 24),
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
            bilingual: bilingual,
            speechText: speechCopy,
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
      final bilingual = _mapBilingual(text, language);
      final prosodic = TieredTimingEngine.buildNaturalProsody(
        text: text,
        locale: language,
        mapWord: (w) => _mapPhonemes(w, language),
        audioId: 'tts-offline-$epoch',
        speed: speed,
        includeMediaPadding: false,
        bilingual: bilingual,
        speechText: SpeechBrandLexicon.expandForSpeech(
          text,
          vietnamese: bilingual.locale == 'vi-VN',
        ),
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
        playbackSpeed:
            1.0, // duration đã chia theo `speed` ở buildNaturalProsody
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
    if (bestDist > 24 && best.word.toLowerCase() != word.trim().toLowerCase()) {
      return;
    }
    final bestIdx = _wordAnchors.indexOf(best);
    _currentWord = best.word;
    _currentWordIndex = bestIdx >= 0 ? bestIdx : null;
    _currentTokenLocale = best.tokenLocale;
    // Tự hiệu chỉnh tốc độ đồng hồ theo tốc độ đọc thực tế của giọng OS
    // (Windows SAPI5 / Android / iOS) để các âm vị giữa hai từ không trôi lệch!
    final wallMs = _offlineWallStopwatch.elapsedMilliseconds;
    if (wallMs >= 160 && best.timelineStartMs >= 100) {
      final measuredRatio = (best.timelineStartMs / wallMs).clamp(0.55, 1.85);
      clock.playbackSpeed = 0.62 * clock.playbackSpeed + 0.38 * measuredRatio;
    }
    if ((clock.effectiveQueryPositionMs - best.timelineStartMs).abs() > 48) {
      _geometryBeforeReanchor = targetGeometry;
      _geometryReanchorMs = best.timelineStartMs + clock.visualLeadMs;
    }
    clock.jumpToPositionMs(best.timelineStartMs);
  }

  /// Dựng danh sách âm vị tĩnh cho `PhonemeScrubber` (không phát clock) qua
  /// cùng router song ngữ + brand `In4Up` với luồng phát thật (ADR-0100 D2).
  List<PhonemeViseme> previewPhonemes(String text, {String language = 'en'}) =>
      _mapBilingual(text, language).phonemes;

  void onPaused() {
    if (!_isActive || _isPaused) return;
    // ADR-0100 D5: đóng băng tư thế cơ mặt đang có thay vì cắt cụt về `sil`.
    _pausedRig = targetRig;
    _isPaused = true;
    _offlineWallStopwatch.stop();
    _clock?.pause();
    _syncFromClock();
    notifyListeners();
  }

  void onResumed() {
    if (!_isActive || !_isPaused) return;
    _isPaused = false;
    _pausedRig = null;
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
    _pausedRig = null;
    _geometryBeforeReanchor = null;
    _currentWord = '';
    _currentWordIndex = null;
    _currentPhonemeIndex = null;
    _currentStress = ProsodicStress.none;
    _currentTokenLocale = '';
    _currentEvent = _kSilEvent;
    notifyListeners();
  }

  static String _expandBrandForUtterance(
    String text,
    String hintLocale,
    String detectedLocale,
  ) {
    final hint = hintLocale.trim();
    final effective =
        (hint.isEmpty || hint.toLowerCase() == 'auto') ? detectedLocale : hint;
    return SpeechBrandLexicon.expandForLocale(text, locale: effective);
  }

  BilingualMappingResult _mapBilingual(String text, String language) {
    final dominant =
        BilingualLipSyncMapper.detectDominantLocale(text, hintLocale: language);
    final speech = _expandBrandForUtterance(text, language, dominant);
    return BilingualLipSyncMapper.mapText(
      text,
      hintLocale: language,
      speechText: speech,
    );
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
    _geometryBeforeReanchor = null;
    _timeline = timeline;
    _phonemes = List.unmodifiable(mapped);
    _wordAnchors = List.unmodifiable(anchors);
    _activeEpoch = epoch;
    _isActive = true;
    _isPaused = false;
    _pausedRig = null;
    _currentWord = anchors.isNotEmpty ? anchors.first.word : '';
    _currentWordIndex = anchors.isNotEmpty ? 0 : null;
    _currentPhonemeIndex = null;
    _currentStress =
        anchors.isNotEmpty ? anchors.first.stress : ProsodicStress.none;
    _currentTokenLocale = anchors.isNotEmpty ? anchors.first.tokenLocale : '';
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
      final wasActive = _isActive;
      _isActive = false;
      _pausedRig = null;
      _currentWord = '';
      _currentWordIndex = null;
      _currentPhonemeIndex = null;
      _currentStress = ProsodicStress.none;
      _currentTokenLocale = '';
      _currentEvent = _kSilEvent;
      if (wasActive) notifyListeners();
      return;
    }
    if (_isPaused) {
      notifyListeners();
      return;
    }

    final queryMs = clock.effectiveQueryPositionMs;
    final tl = _timeline;
    final next = clock.currentEvent ?? (tl?.eventAt(queryMs)) ?? _kSilEvent;

    String nextWord = '';
    int? nextWordIndex;
    String nextTokenLocale = '';
    ProsodicStress fallbackStress = ProsodicStress.none;
    if (next.viseme != VisemeId.sil) {
      final wIdx = next.wordIndex;
      if (wIdx != null && wIdx >= 0 && wIdx < _wordAnchors.length) {
        final a = _wordAnchors[wIdx];
        nextWord = a.word;
        nextWordIndex = wIdx;
        nextTokenLocale = a.tokenLocale;
        fallbackStress = a.stress;
      } else if (_wordAnchors.isNotEmpty) {
        // Tìm nhị phân neo từ (đã sắp theo timelineStartMs sau coarticulation).
        var lo = 0;
        var hi = _wordAnchors.length - 1;
        while (lo <= hi) {
          final mid = (lo + hi) >> 1;
          final a = _wordAnchors[mid];
          if (queryMs < a.timelineStartMs) {
            hi = mid - 1;
          } else if (queryMs >= a.timelineEndMs) {
            lo = mid + 1;
          } else {
            nextWord = a.word;
            nextWordIndex = mid;
            nextTokenLocale = a.tokenLocale;
            fallbackStress = a.stress;
            break;
          }
        }
      }
    }
    // Trong khoảng `sil` mệnh đề / đổi ngôn ngữ: xóa nhãn từ & âm vị đang active
    // để Live Stage / X-Ray không khóa nhãn cũ khi miệng đã nghỉ lấy hơi.

    final nextPhIdx = next.viseme == VisemeId.sil
        ? null
        : (next.phonemeIndex ?? (tl != null ? tl.eventIndexAt(queryMs) : -1));
    final nextStress = next.effectiveStress != ProsodicStress.none
        ? next.effectiveStress
        : fallbackStress;

    final changed = _currentEvent != next ||
        _currentWord != nextWord ||
        _currentPhonemeIndex != nextPhIdx ||
        _currentStress != nextStress ||
        _currentTokenLocale != nextTokenLocale;
    _currentEvent = next;
    _currentWord = nextWord;
    _currentWordIndex = nextWordIndex;
    _currentPhonemeIndex =
        (nextPhIdx != null && nextPhIdx >= 0 && nextPhIdx < _phonemes.length)
            ? nextPhIdx
            : null;
    _currentStress = nextStress;
    _currentTokenLocale = nextTokenLocale;
    // Khi clock sub-frame 16–24 ms chạy, thông báo theo nhịp clock để UI không
    // đứng hình suốt thờii gian một viseme dài; khi không đổi gì vẫn rẻ vì các
    // stage lọc frame trùng trước khi setState.
    if (changed || clock.isRunning) {
      notifyListeners();
    }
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
    _pausedRig = null;
    _geometryBeforeReanchor = null;
    _currentWord = '';
    _currentWordIndex = null;
    _currentPhonemeIndex = null;
    _currentStress = ProsodicStress.none;
    _currentTokenLocale = '';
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

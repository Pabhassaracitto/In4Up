// lib/features/mascot/lipsync/services/tiered_timing_engine.dart
//
// LS-P0-3 — Engine timing phân tầng (PLAN-062 D2, V6 §5.1).
// Sinh `VisemeTimeline` từ âm vị (LS-P0-2) theo tầng cao nhất khả thi:
//   S sidecar_verified  — đọc .viseme.json, kiểm audioId/speed/duration.
//   A pcm_anchored (A1) — tách khoảng lặng bằng RMS + phân bổ trọng số.
//                         (A2 ZCR/Viterbi chỉ bật qua cổng LS-P0-6.)
//   B word_boundary     — neo mốc từ, nội suy âm vị trong từ.
//   C clause_illustrative — ước lượng theo mệnh đề (luôn chạy được).
// Mọi tầng đều qua `Coarticulator` (giữ PP/FF/TH ≥60 ms) trước khi trả về.
// File THUẦN Dart (dart:convert + dart:math) — test được bằng FakeAsync.

import 'dart:convert';
import 'dart:math' as math;

import '../domain/coarticulator.dart';
import '../domain/viseme_event.dart';
import 'phoneme_viseme.dart';
import 'tts_lip_sync_capability.dart';

/// Mốc từ cho Tầng B (word boundary).
class WordTiming {
  final String word;
  final int startMs;
  final int endMs;

  const WordTiming({
    required this.word,
    required this.startMs,
    required this.endMs,
  });
}

/// Mốc neo từ gắn với vị trí ký tự trong văn bản gốc để khóa pha thời gian thực
/// khi `FlutterTts.setProgressHandler(text, start, end, word)` bắn sự kiện.
class ProsodicWordAnchor {
  final String word;
  final int charStart;
  final int charEnd;
  final int timelineStartMs;
  final int timelineEndMs;

  const ProsodicWordAnchor({
    required this.word,
    required this.charStart,
    required this.charEnd,
    required this.timelineStartMs,
    required this.timelineEndMs,
  });
}

/// Kết quả dựng timeline ngữ điệu tự nhiên (kèm bảng neo từ & chuỗi âm vị phẳng).
class ProsodicTimelineResult {
  final VisemeTimeline timeline;
  final List<PhonemeViseme> phonemes;
  final List<ProsodicWordAnchor> wordAnchors;

  const ProsodicTimelineResult({
    required this.timeline,
    required this.phonemes,
    required this.wordAnchors,
  });
}

/// Engine timing phân tầng.
class TieredTimingEngine {
  TieredTimingEngine._();

  /// Trọng số thời lượng theo viseme (vocalic dài hơn, tắc ngắn hơn).
  /// Giá trị `[H]` — tinh chỉnh qua cổng đo LS-P0-6.
  static const Map<VisemeId, double> kDurationWeights = {
    VisemeId.aa: 1.0,
    VisemeId.e: 1.0,
    VisemeId.ih: 1.0,
    VisemeId.oh: 1.0,
    VisemeId.ou: 1.0,
    VisemeId.ch: 0.8,
    VisemeId.ss: 0.8,
    VisemeId.ff: 0.8,
    VisemeId.th: 0.8,
    VisemeId.nn: 0.7,
    VisemeId.rr: 0.7,
    VisemeId.pp: 0.5,
    VisemeId.dd: 0.5,
    VisemeId.kk: 0.5,
    VisemeId.sil: 0.0,
  };

  /// Thời lượng ước lượng mỗi âm vị ở Tầng C (ms, tốc độ 1.0).
  static const int kClauseMsPerPhoneme = 130;

  /// Nhịp âm vị hội thoại tự nhiên ngoài đời thực (~13 âm vị/giây ở 1.0×).
  static const int kNaturalSpeechMsPerPhoneme = 76;

  /// Ngưỡng khoảng lặng tối thiểu để thành `sil` ở Tầng A (ms).
  static const int kMinPauseMs = 150;

  /// Cửa sổ RMS ở Tầng A (ms).
  static const int kRmsWindowMs = 10;

  // ── Chọn tầng ──────────────────────────────────────────────────────────

  /// Sinh timeline theo tầng cao nhất khả thi trong [capability].
  ///
  /// [sidecarJson] bắt buộc khi `capability.hasSidecar`.
  /// [pcmSamples] + [sampleRate] bắt buộc khi `capability.hasPcm`.
  /// [wordTimings] + [wordPhonemes] bắt buộc khi `capability.hasWordBoundaries`.
  /// [estimatedDurationMs] bắt buộc cho Tầng C (ước lượng từ text).
  static VisemeTimeline build({
    required String locale,
    required List<PhonemeViseme> phonemes,
    required TtsLipSyncCapability capability,
    String? sidecarJson,
    List<double>? pcmSamples,
    int? sampleRate,
    List<WordTiming>? wordTimings,
    List<List<PhonemeViseme>>? wordPhonemes,
    int? estimatedDurationMs,
  }) {
    switch (capability.bestTier) {
      case LipSyncTier.sidecarVerified:
        final sidecar = loadSidecar(
          json: sidecarJson ?? '',
          expectedAudioId: capability.audioId,
          expectedSpeed: capability.speed,
        );
        if (sidecar != null) return sidecar;
        // Sidecar lệch/hỏng → rơi xuống tầng tiếp theo (không chặn giọng đọc).
        return build(
          locale: locale,
          phonemes: phonemes,
          capability: TtsLipSyncCapability(
            hasPcm: capability.hasPcm,
            hasWordBoundaries: capability.hasWordBoundaries,
            audioId: capability.audioId,
            speed: capability.speed,
          ),
          pcmSamples: pcmSamples,
          sampleRate: sampleRate,
          wordTimings: wordTimings,
          wordPhonemes: wordPhonemes,
          estimatedDurationMs: estimatedDurationMs,
        );
      case LipSyncTier.pcmAnchored:
        return buildPcmAnchored(
          locale: locale,
          phonemes: phonemes,
          samples: pcmSamples ?? const [],
          sampleRate: sampleRate ?? 16000,
          audioId: capability.audioId,
        );
      case LipSyncTier.wordBoundary:
        return buildWordBoundary(
          locale: locale,
          wordTimings: wordTimings ?? const [],
          wordPhonemes: wordPhonemes ?? const [],
          audioId: capability.audioId,
        );
      case LipSyncTier.clauseIllustrative:
        return buildClauseIllustrative(
          locale: locale,
          phonemes: phonemes,
          durationMs: estimatedDurationMs ??
              (phonemes.length * kClauseMsPerPhoneme),
          audioId: capability.audioId,
        );
    }
  }

  // ── Tầng S: sidecar ────────────────────────────────────────────────────

  /// Đọc sidecar `.viseme.json`. Trả null nếu lệch audioId/speed/duration
  /// hoặc JSON hỏng (caller rơi xuống tầng tiếp theo).
  static VisemeTimeline? loadSidecar({
    required String json,
    required String expectedAudioId,
    required double expectedSpeed,
    int? actualDurationMs,
  }) {
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map<String, dynamic>) return null;
      final timeline = VisemeTimeline.fromJson(decoded);
      if (timeline.audioId != expectedAudioId) return null;
      // Speed là trường mở rộng (không bắt buộc trong schema v1).
      final speed = (decoded['speed'] as num?)?.toDouble();
      if (speed != null && (speed - expectedSpeed).abs() > 0.01) {
        return null;
      }
      if (actualDurationMs != null &&
          (timeline.durationMs - actualDurationMs).abs() > 100) {
        return null;
      }
      return timeline;
    } catch (_) {
      return null;
    }
  }

  // ── Tầng A1: PCM anchored ──────────────────────────────────────────────

  /// Căn chỉnh trên PCM: tách khoảng lặng (RMS) + phân bổ trọng số.
  ///
  /// [samples] là PCM chuẩn hóa (khoảng [-1, 1]), [sampleRate] Hz.
  static VisemeTimeline buildPcmAnchored({
    required String locale,
    required List<PhonemeViseme> phonemes,
    required List<double> samples,
    required int sampleRate,
    required String audioId,
  }) {
    final durationMs =
        sampleRate > 0 ? (samples.length * 1000 / sampleRate).round() : 0;
    if (samples.isEmpty || phonemes.isEmpty || durationMs <= 0) {
      return VisemeTimeline(
        locale: locale,
        audioId: audioId,
        durationMs: durationMs,
        provenance: LipSyncProvenance.pcmAnchored,
        events: durationMs > 0
            ? [VisemeEvent(startMs: 0, endMs: durationMs, viseme: VisemeId.sil)]
            : const [],
      );
    }

    // 1) RMS theo cửa sổ 10 ms + ngưỡng thích nghi theo đỉnh.
    final window = math.max(1, (sampleRate * kRmsWindowMs / 1000).round());
    final numWindows = (samples.length + window - 1) ~/ window;
    var peak = 0.0;
    final rms = List<double>.filled(numWindows, 0.0);
    for (var w = 0; w < numWindows; w++) {
      var sumSq = 0.0;
      var count = 0;
      final start = w * window;
      final end = math.min(start + window, samples.length);
      for (var i = start; i < end; i++) {
        sumSq += samples[i] * samples[i];
        count++;
      }
      final r = count > 0 ? math.sqrt(sumSq / count) : 0.0;
      rms[w] = r;
      if (r > peak) peak = r;
    }
    final threshold = math.max(0.01, peak * 0.05);

    // 2) Đánh dấu cửa sổ tiếng/khoảng lặng, gộp khoảng lặng < kMinPauseMs.
    final isSpeech = rms.map((r) => r >= threshold).toList();
    final minPauseWindows =
        math.max(1, (kMinPauseMs / kRmsWindowMs).round());
    var run = 0;
    for (var w = 0; w < numWindows; w++) {
      if (!isSpeech[w]) {
        run++;
      } else {
        if (run > 0 && run < minPauseWindows) {
          for (var k = w - run; k < w; k++) {
            isSpeech[k] = true;
          }
        }
        run = 0;
      }
    }

    // 3) Các đoạn tiếng [startMs, endMs) + khoảng lặng giữa chúng.
    final speechSegments = <(int, int)>[];
    var segStart = -1;
    for (var w = 0; w < numWindows; w++) {
      final ms = w * kRmsWindowMs;
      if (isSpeech[w] && segStart < 0) segStart = ms;
      if ((!isSpeech[w] || w == numWindows - 1) && segStart >= 0) {
        final segEnd = isSpeech[w] ? ms + kRmsWindowMs : ms;
        speechSegments.add((segStart, segEnd));
        segStart = -1;
      }
    }
    if (speechSegments.isEmpty) {
      return VisemeTimeline(
        locale: locale,
        audioId: audioId,
        durationMs: durationMs,
        provenance: LipSyncProvenance.pcmAnchored,
        events: [VisemeEvent(startMs: 0, endMs: durationMs, viseme: VisemeId.sil)],
      );
    }

    // 4) Phân bổ âm vị theo trọng số trên tổng thời lượng tiếng.
    final totalSpeechMs =
        speechSegments.fold<int>(0, (sum, s) => sum + (s.$2 - s.$1));
    final totalWeight = phonemes.fold<double>(
      0.0,
      (sum, p) => sum + (kDurationWeights[p.viseme] ?? 1.0),
    );
    final unit = totalWeight > 0 ? totalSpeechMs / totalWeight : 0.0;

    final events = <VisemeEvent>[];
    var phonemeIndex = 0;

    void addSil(int start, int end) {
      if (end > start) {
        events.add(VisemeEvent(startMs: start, endMs: end, viseme: VisemeId.sil));
      }
    }

    var prevEnd = 0;
    for (final seg in speechSegments) {
      addSil(prevEnd, seg.$1);
      var segCursor = 0;
      final segLen = seg.$2 - seg.$1;
      var lastEventIndex = -1;
      while (segCursor < segLen && phonemeIndex < phonemes.length) {
        final p = phonemes[phonemeIndex];
        final weight = kDurationWeights[p.viseme] ?? 1.0;
        var len = (weight * unit).round();
        if (len < 1) len = 1;
        final remaining = segLen - segCursor;
        if (len > remaining) len = remaining;
        events.add(VisemeEvent(
          startMs: seg.$1 + segCursor,
          endMs: seg.$1 + segCursor + len,
          viseme: p.viseme,
          meta: p.meta,
        ));
        lastEventIndex = events.length - 1;
        segCursor += len;
        phonemeIndex++;
      }
      // Âm vị hết sớm: kéo dài event cuối của đoạn tới hết đoạn (nguyên âm ngân).
      if (segCursor < segLen && lastEventIndex >= 0) {
        final last = events[lastEventIndex];
        events[lastEventIndex] = VisemeEvent(
          startMs: last.startMs,
          endMs: seg.$2,
          viseme: last.viseme,
          weight: last.weight,
          meta: last.meta,
        );
      }
      prevEnd = seg.$2;
    }
    addSil(prevEnd, durationMs);

    // Âm vị còn thừa (PCM quá ngắn so với số âm vị): bỏ qua — không tạo event
    // ngoài [0, durationMs] (giữ bất biến timeline).

    final smoothed = Coarticulator.apply(events);
    return VisemeTimeline(
      locale: locale,
      audioId: audioId,
      durationMs: durationMs,
      provenance: LipSyncProvenance.pcmAnchored,
      events: smoothed,
    );
  }

  // ── Tầng A2 (ứng viên qua cổng đo LS-P0-6): ZCR + RMS Viterbi DP ──────

  /// Căn chỉnh DP đơn điệu (Viterbi log-cost) giữa chuỗi âm vị và đặc trưng
  /// khung 10 ms (RMS năng lượng + Zero-Crossing Rate):
  ///   * Nguyên âm (`aa/e/ih/oh/ou`): ưu tiên RMS cao, ZCR thấp.
  ///   * Xát (`ss/ch/ff/th`): ưu tiên ZCR cao, RMS trung bình.
  ///   * Mũi/lỏng (`nn/rr`): ưu tiên RMS trung bình, ZCR thấp–trung.
  ///   * Tắc (`pp/dd/kk`): ưu tiên thung lũng RMS thấp (closure) hoặc sườn bật.
  ///
  /// CHÚ Ý (PLAN-062 D2 / Rủi ro #3): Mặc định production vẫn khóa ở A1
  /// (`buildPcmAnchored`). `buildPcmAnchoredA2` được đo đối chứng trực tiếp
  /// với A1 trong `test/mascot/lipsync/lipsync_eval_test.dart` trên bộ Golden
  /// 40 câu EN/VI trước khi quyết định mở cờ.
  static VisemeTimeline buildPcmAnchoredA2({
    required String locale,
    required List<PhonemeViseme> phonemes,
    required List<double> samples,
    required int sampleRate,
    required String audioId,
  }) {
    final durationMs =
        sampleRate > 0 ? (samples.length * 1000 / sampleRate).round() : 0;
    if (samples.isEmpty || phonemes.isEmpty || durationMs <= 0) {
      return buildPcmAnchored(
        locale: locale,
        phonemes: phonemes,
        samples: samples,
        sampleRate: sampleRate,
        audioId: audioId,
      );
    }

    final window = math.max(1, (sampleRate * kRmsWindowMs / 1000).round());
    final numWindows = (samples.length + window - 1) ~/ window;
    var peakRms = 0.0;
    final rms = List<double>.filled(numWindows, 0.0);
    final zcr = List<double>.filled(numWindows, 0.0);

    for (var w = 0; w < numWindows; w++) {
      final start = w * window;
      final end = math.min(start + window, samples.length);
      final count = end - start;
      if (count <= 0) continue;
      var sumSq = 0.0;
      var crossings = 0;
      for (var i = start; i < end; i++) {
        final s = samples[i];
        sumSq += s * s;
        if (i > start &&
            ((samples[i - 1] >= 0 && s < 0) ||
                (samples[i - 1] < 0 && s >= 0))) {
          crossings++;
        }
      }
      final r = math.sqrt(sumSq / count);
      rms[w] = r;
      if (r > peakRms) peakRms = r;
      zcr[w] = count > 1 ? crossings / (count - 1) : 0.0;
    }

    final silenceThreshold = math.max(0.01, peakRms * 0.05);
    final isSpeech = rms.map((r) => r >= silenceThreshold).toList();
    final minPauseWindows =
        math.max(1, (kMinPauseMs / kRmsWindowMs).round());
    var run = 0;
    for (var w = 0; w < numWindows; w++) {
      if (!isSpeech[w]) {
        run++;
      } else {
        if (run > 0 && run < minPauseWindows) {
          for (var k = w - run; k < w; k++) {
            isSpeech[k] = true;
          }
        }
        run = 0;
      }
    }

    final speechSegments = <(int, int)>[];
    var segStart = -1;
    for (var w = 0; w < numWindows; w++) {
      if (isSpeech[w] && segStart < 0) segStart = w;
      if ((!isSpeech[w] || w == numWindows - 1) && segStart >= 0) {
        final segEnd = isSpeech[w] ? w + 1 : w;
        speechSegments.add((segStart, segEnd));
        segStart = -1;
      }
    }
    if (speechSegments.isEmpty) {
      return buildPcmAnchored(
        locale: locale,
        phonemes: phonemes,
        samples: samples,
        sampleRate: sampleRate,
        audioId: audioId,
      );
    }

    // Gộp các khung có tiếng thành dãy khung liên tục rồi căn chỉnh Viterbi
    // đơn điệu với danh sách âm vị; sau đó chiếu ngược về trục thời gian thật
    // (giữ nguyên các khoảng `sil` ≥ kMinPauseMs).
    final speechFrames = <int>[];
    for (final seg in speechSegments) {
      for (var w = seg.$1; w < seg.$2; w++) {
        speechFrames.add(w);
      }
    }
    final T = speechFrames.length;
    final N = phonemes.length;
    if (T < N) {
      return buildPcmAnchored(
        locale: locale,
        phonemes: phonemes,
        samples: samples,
        sampleRate: sampleRate,
        audioId: audioId,
      );
    }

    double frameCost(VisemeId v, int frameIdx) {
      final w = speechFrames[frameIdx];
      final normRms = peakRms > 0 ? (rms[w] / peakRms).clamp(0.0, 1.0) : 0.0;
      final normZcr = (zcr[w] / 0.5).clamp(0.0, 1.0);
      switch (v) {
        case VisemeId.aa:
        case VisemeId.e:
        case VisemeId.ih:
        case VisemeId.oh:
        case VisemeId.ou:
          return (1.0 - normRms) * 1.2 + normZcr * 0.7;
        case VisemeId.ss:
        case VisemeId.ch:
        case VisemeId.ff:
        case VisemeId.th:
          return (1.0 - normZcr) * 1.3 + (normRms - 0.35).abs() * 0.5;
        case VisemeId.nn:
        case VisemeId.rr:
          return (normRms - 0.55).abs() * 0.9 + normZcr * 0.6;
        case VisemeId.pp:
        case VisemeId.dd:
        case VisemeId.kk:
          return normRms * 1.1 + normZcr * 0.3;
        case VisemeId.sil:
          return normRms * 1.5;
      }
    }

    const inf = 1e12;
    final dp = List.generate(N, (_) => List<double>.filled(T, inf));
    final back = List.generate(N, (_) => List<int>.filled(T, 0));

    dp[0][0] = frameCost(phonemes[0].viseme, 0);
    for (var t = 1; t < T - (N - 1); t++) {
      dp[0][t] = dp[0][t - 1] + frameCost(phonemes[0].viseme, t);
      back[0][t] = 0;
    }

    for (var i = 1; i < N; i++) {
      final minT = i;
      final maxT = T - (N - 1 - i);
      for (var t = minT; t < maxT; t++) {
        final stay = dp[i][t - 1];
        final step = dp[i - 1][t - 1];
        final c = frameCost(phonemes[i].viseme, t);
        if (step <= stay) {
          dp[i][t] = step + c;
          back[i][t] = i - 1;
        } else {
          dp[i][t] = stay + c;
          back[i][t] = i;
        }
      }
    }

    final stateAtFrame = List<int>.filled(T, 0);
    var curState = N - 1;
    for (var t = T - 1; t >= 0; t--) {
      stateAtFrame[t] = curState;
      curState = back[curState][t];
    }

    // Chuyển gán khung thành VisemeEvent tôn trọng ranh giới đoạn lặng.
    final events = <VisemeEvent>[];
    void addSil(int sMs, int eMs) {
      if (eMs > sMs) {
        events.add(VisemeEvent(startMs: sMs, endMs: eMs, viseme: VisemeId.sil));
      }
    }

    var prevEndMs = 0;
    var globalFrameIdx = 0;
    for (final seg in speechSegments) {
      final segStartMs = seg.$1 * kRmsWindowMs;
      final segEndMs = math.min(durationMs, seg.$2 * kRmsWindowMs);
      addSil(prevEndMs, segStartMs);

      final segFrames = seg.$2 - seg.$1;
      var runStart = 0;
      for (var local = 0; local < segFrames; local++) {
        final st = stateAtFrame[globalFrameIdx + local];
        final isRunEnd = local == segFrames - 1 ||
            stateAtFrame[globalFrameIdx + local + 1] != st;
        if (isRunEnd) {
          final evStart = segStartMs + runStart * kRmsWindowMs;
          final evEnd = local == segFrames - 1
              ? segEndMs
              : math.min(segEndMs, segStartMs + (local + 1) * kRmsWindowMs);
          if (evEnd > evStart) {
            final p = phonemes[st];
            events.add(VisemeEvent(
              startMs: evStart,
              endMs: evEnd,
              viseme: p.viseme,
              meta: p.meta,
            ));
          }
          runStart = local + 1;
        }
      }
      globalFrameIdx += segFrames;
      prevEndMs = segEndMs;
    }
    addSil(prevEndMs, durationMs);

    final smoothed = Coarticulator.apply(events);
    return VisemeTimeline(
      locale: locale,
      audioId: audioId,
      durationMs: durationMs,
      provenance: LipSyncProvenance.pcmAnchored,
      events: smoothed,
    );
  }

  // ── Tầng B: word boundary ──────────────────────────────────────────────

  /// Neo mốc từ: âm vị trong từ phân bổ theo trọng số trong [startMs, endMs).
  static VisemeTimeline buildWordBoundary({
    required String locale,
    required List<WordTiming> wordTimings,
    required List<List<PhonemeViseme>> wordPhonemes,
    required String audioId,
  }) {
    final events = <VisemeEvent>[];
    var prevEnd = 0;
    final count = math.min(wordTimings.length, wordPhonemes.length);
    for (var w = 0; w < count; w++) {
      final timing = wordTimings[w];
      if (timing.startMs > prevEnd) {
        events.add(VisemeEvent(
          startMs: prevEnd,
          endMs: timing.startMs,
          viseme: VisemeId.sil,
        ));
      }
      final phonemes = wordPhonemes[w];
      final span = timing.endMs - timing.startMs;
      final totalWeight = phonemes.fold<double>(
        0.0,
        (sum, p) => sum + (kDurationWeights[p.viseme] ?? 1.0),
      );
      var cursor = timing.startMs;
      for (var i = 0; i < phonemes.length; i++) {
        final p = phonemes[i];
        final isLast = i == phonemes.length - 1;
        final weight = kDurationWeights[p.viseme] ?? 1.0;
        final len = isLast
            ? timing.endMs - cursor
            : math.max(1, (span * weight / (totalWeight > 0 ? totalWeight : 1)).round());
        events.add(VisemeEvent(
          startMs: cursor,
          endMs: cursor + len,
          viseme: p.viseme,
          meta: p.meta,
        ));
        cursor += len;
      }
      prevEnd = timing.endMs;
    }
    final durationMs = prevEnd;
    final smoothed = Coarticulator.apply(events);
    return VisemeTimeline(
      locale: locale,
      audioId: audioId,
      durationMs: durationMs,
      provenance: LipSyncProvenance.wordBoundary,
      events: smoothed,
    );
  }

  // ── Tầng C: clause illustrative ────────────────────────────────────────

  /// Ước lượng theo mệnh đề: phân bổ âm vị theo trọng số trên [durationMs].
  /// Nhãn minh bạch do renderer hiển thị ("Khẩu hình minh họa theo nhịp đọc").
  static VisemeTimeline buildClauseIllustrative({
    required String locale,
    required List<PhonemeViseme> phonemes,
    required int durationMs,
    required String audioId,
  }) {
    if (phonemes.isEmpty || durationMs <= 0) {
      return VisemeTimeline(
        locale: locale,
        audioId: audioId,
        durationMs: durationMs,
        provenance: LipSyncProvenance.clauseIllustrative,
        events: durationMs > 0
            ? [VisemeEvent(startMs: 0, endMs: durationMs, viseme: VisemeId.sil)]
            : const [],
      );
    }
    final totalWeight = phonemes.fold<double>(
      0.0,
      (sum, p) => sum + (kDurationWeights[p.viseme] ?? 1.0),
    );
    final events = <VisemeEvent>[];
    var cursor = 0;
    for (var i = 0; i < phonemes.length; i++) {
      final p = phonemes[i];
      final isLast = i == phonemes.length - 1;
      final weight = kDurationWeights[p.viseme] ?? 1.0;
      final len = isLast
          ? durationMs - cursor
          : math.max(1, (durationMs * weight / (totalWeight > 0 ? totalWeight : 1)).round());
      events.add(VisemeEvent(
        startMs: cursor,
        endMs: cursor + len,
        viseme: p.viseme,
        meta: p.meta,
      ));
      cursor += len;
    }
    final smoothed = Coarticulator.apply(events);
    return VisemeTimeline(
      locale: locale,
      audioId: audioId,
      durationMs: durationMs,
      provenance: LipSyncProvenance.clauseIllustrative,
      events: smoothed,
    );
  }

  // ── Ngữ điệu hội thoại tự nhiên (Edge MP3 / URL stream / System TTS) ──

  static final RegExp _kWordTokenPattern =
      RegExp(r"[\p{L}\p{N}']+|[.,!?;:—–\n]+", unicode: true);

  /// Dựng timeline ngữ điệu tự nhiên như người nói thật:
  ///   * Chèn khoảng khép miệng lấy hơi (`VisemeId.sil`) tại dấu `,`, `;`, `.`,
  ///     `!`, `?`, xuống dòng và đệm đầu/cuối file neural MP3.
  ///   * Phân bổ độ mở/thời lượng theo sinh cơ học âm tiết (nguyên âm mở dài,
  ///     phụ âm tắc ngắn sắc nét, Coarticulator bảo toàn ≥60 ms cho PP/FF/TH).
  ///   * Khi biết [targetDurationMs] từ `AudioPlayer`, co giãn (time-warp) chính
  ///     xác toàn bộ timeline khớp tới từng mili-giây của file âm thanh thật.
  ///   * Xuất kèm [ProsodicWordAnchor] để `FlutterTts.setProgressHandler` nhảy
  ///     pha tức thì vào từng từ đang phát (0 ms trôi tích lũy).
  static ProsodicTimelineResult buildNaturalProsody({
    required String text,
    required String locale,
    required List<PhonemeViseme> Function(String word) mapWord,
    required String audioId,
    int? targetDurationMs,
    double speed = 1.0,
    bool includeMediaPadding = false,
  }) {
    final speedFactor = 1.0; // timebase của timeline là thời gian nội dung gốc
    final rawSegments = <({
      VisemeId viseme,
      double rawMs,
      ArticulatoryMeta? meta,
      int? wordIdx,
    })>[];
    final allPhonemes = <PhonemeViseme>[];
    final wordMeta = <({String word, int charStart, int charEnd})>[];

    if (includeMediaPadding) {
      rawSegments.add((
        viseme: VisemeId.sil,
        rawMs: 36.0,
        meta: null,
        wordIdx: null,
      ));
    }

    for (final match in _kWordTokenPattern.allMatches(text)) {
      final token = match.group(0) ?? '';
      if (token.isEmpty) continue;

      final firstCode = token.codeUnitAt(0);
      final isPunct = token.contains('.') ||
          token.contains('!') ||
          token.contains('?') ||
          token.contains('\n') ||
          token.contains(',') ||
          token.contains(';') ||
          token.contains(':') ||
          token.contains('—') ||
          token.contains('–') ||
          firstCode == 0x0A;

      if (isPunct && !RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(token)) {
        final double pauseMs;
        if (token.contains('.') ||
            token.contains('!') ||
            token.contains('?') ||
            token.contains('\n')) {
          pauseMs = 235.0;
        } else if (token.contains(';') ||
            token.contains(':') ||
            token.contains('—') ||
            token.contains('–')) {
          pauseMs = 180.0;
        } else {
          pauseMs = 135.0;
        }
        rawSegments.add((
          viseme: VisemeId.sil,
          rawMs: pauseMs * speedFactor,
          meta: null,
          wordIdx: null,
        ));
        continue;
      }

      final mapped = mapWord(token);
      if (mapped.isEmpty) continue;

      final wIdx = wordMeta.length;
      wordMeta.add((
        word: token,
        charStart: match.start,
        charEnd: match.end,
      ));

      for (var i = 0; i < mapped.length; i++) {
        final pv = mapped[i];
        allPhonemes.add(pv);
        final baseMs = switch (pv.viseme) {
          VisemeId.aa ||
          VisemeId.e ||
          VisemeId.ih ||
          VisemeId.oh ||
          VisemeId.ou =>
            84.0,
          VisemeId.ch || VisemeId.ss || VisemeId.ff || VisemeId.th => 68.0,
          VisemeId.nn || VisemeId.rr => 62.0,
          VisemeId.pp || VisemeId.dd || VisemeId.kk => 56.0,
          VisemeId.sil => 110.0,
        };
        // Âm cuối câu/từ ngân nhẹ tự nhiên (phrase-final lengthening).
        final lengthen = (i == mapped.length - 1) ? 1.12 : 1.0;
        rawSegments.add((
          viseme: pv.viseme,
          rawMs: baseMs * lengthen * speedFactor,
          meta: pv.meta,
          wordIdx: wIdx,
        ));
      }
    }

    if (includeMediaPadding && rawSegments.isNotEmpty) {
      rawSegments.add((
        viseme: VisemeId.sil,
        rawMs: 52.0,
        meta: null,
        wordIdx: null,
      ));
    }

    if (rawSegments.isEmpty || allPhonemes.isEmpty) {
      final fallbackDur = math.max(0, targetDurationMs ?? 0);
      return ProsodicTimelineResult(
        timeline: VisemeTimeline(
          locale: locale,
          audioId: audioId,
          durationMs: fallbackDur,
          provenance: LipSyncProvenance.clauseIllustrative,
          events: fallbackDur > 0
              ? [
                  VisemeEvent(
                    startMs: 0,
                    endMs: fallbackDur,
                    viseme: VisemeId.sil,
                  ),
                ]
              : const [],
        ),
        phonemes: const [],
        wordAnchors: const [],
      );
    }

    final rawTotalMs =
        rawSegments.fold<double>(0.0, (sum, seg) => sum + seg.rawMs);
    // Nếu không có targetDurationMs (ví dụ Offline TTS chạy bằng Timer theo
    // thời gian thực), dùng thời lượng tự nhiên chia cho tốc độ đọc `speed`.
    final effectiveSpeed = speed.clamp(0.35, 2.8);
    final desiredTotalMs = (targetDurationMs != null && targetDurationMs > 40)
        ? targetDurationMs
        : math.max(80, (rawTotalMs / effectiveSpeed).round());

    final scale = rawTotalMs > 0 ? desiredTotalMs / rawTotalMs : 1.0;

    final events = <VisemeEvent>[];
    final wordStartMs = List<int?>.filled(wordMeta.length, null);
    final wordEndMs = List<int?>.filled(wordMeta.length, null);

    var cursor = 0;
    for (var i = 0; i < rawSegments.length; i++) {
      final seg = rawSegments[i];
      final isLast = i == rawSegments.length - 1;
      final len = isLast
          ? math.max(1, desiredTotalMs - cursor)
          : math.max(1, (seg.rawMs * scale).round());
      final end = math.min(desiredTotalMs, cursor + len);
      if (end > cursor) {
        events.add(VisemeEvent(
          startMs: cursor,
          endMs: end,
          viseme: seg.viseme,
          meta: seg.meta,
        ));
        final wIdx = seg.wordIdx;
        if (wIdx != null) {
          wordStartMs[wIdx] ??= cursor;
          wordEndMs[wIdx] = end;
        }
        cursor = end;
      }
    }

    if (cursor < desiredTotalMs && events.isNotEmpty) {
      final last = events.removeLast();
      events.add(VisemeEvent(
        startMs: last.startMs,
        endMs: desiredTotalMs,
        viseme: last.viseme,
        weight: last.weight,
        meta: last.meta,
      ));
    }

    final anchors = <ProsodicWordAnchor>[];
    for (var w = 0; w < wordMeta.length; w++) {
      final s = wordStartMs[w];
      final e = wordEndMs[w];
      if (s != null && e != null && e > s) {
        anchors.add(ProsodicWordAnchor(
          word: wordMeta[w].word,
          charStart: wordMeta[w].charStart,
          charEnd: wordMeta[w].charEnd,
          timelineStartMs: s,
          timelineEndMs: e,
        ));
      }
    }

    final smoothed = Coarticulator.apply(events);
    return ProsodicTimelineResult(
      timeline: VisemeTimeline(
        locale: locale,
        audioId: audioId,
        durationMs: desiredTotalMs,
        provenance: LipSyncProvenance.clauseIllustrative,
        events: smoothed,
      ),
      phonemes: List.unmodifiable(allPhonemes),
      wordAnchors: List.unmodifiable(anchors),
    );
  }
}

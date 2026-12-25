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
import 'bilingual_lip_sync_mapper.dart';
import 'phoneme_viseme.dart';
import 'phoneme_viseme_table.dart';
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

  /// Trọng âm mức từ (ADR-0100 D5; mặc định `none` giữ tương thích caller cũ).
  final ProsodicStress stress;

  /// Ngôn ngữ của riêng token này (`en-US` / `vi-VN`) trong câu hỗn hợp.
  final String tokenLocale;

  /// Từ này có ranh giới đổi ngôn ngữ ngay trước nó không.
  final bool languageSwitchBefore;

  const ProsodicWordAnchor({
    required this.word,
    required this.charStart,
    required this.charEnd,
    required this.timelineStartMs,
    required this.timelineEndMs,
    this.stress = ProsodicStress.none,
    this.tokenLocale = '',
    this.languageSwitchBefore = false,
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
          phonemeIndex: phonemeIndex,
        ));
        lastEventIndex = events.length - 1;
        segCursor += len;
        phonemeIndex++;
      }
      // Âm vị hết sớm: kéo dài event cuối của đoạn tới hết đoạn (nguyên âm ngân).
      if (segCursor < segLen && lastEventIndex >= 0) {
        final last = events[lastEventIndex];
        events[lastEventIndex] = last.copyWith(endMs: seg.$2);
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
              phonemeIndex: st,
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
          phonemeIndex: i,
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
        phonemeIndex: i,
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

  /// Nghỉ dấu phẩy (ms, timebase nội dung 1.0×) — ADR-0100 D5.
  static const int kCommaPauseMs = 150;

  /// Nghỉ chấm phẩy / hai chấm / gạch ngang (ms).
  static const int kSemicolonPauseMs = 190;

  /// Nghỉ cuối câu `. ! ? …` (ms).
  static const int kSentencePauseMs = 250;

  /// Nghỉ tối thiểu khi xuống dòng (ms).
  static const int kNewlinePauseMs = 220;

  /// Ranh giới chuyển ngôn ngữ EN↔VI không có dấu câu (ms; ≥ sàn pause 80 ms).
  static const int kLanguageSwitchPauseMs = 85;

  /// Nghỉ cộng thêm khi chuyển ngôn ngữ ngay tại dấu câu sẵn có (ms).
  static const int kLanguageSwitchBonusOnPunctMs = 70;

  static bool _isVowelPv(PhonemeViseme pv) =>
      pv.viseme == VisemeId.aa ||
      pv.viseme == VisemeId.e ||
      pv.viseme == VisemeId.ih ||
      pv.viseme == VisemeId.oh ||
      pv.viseme == VisemeId.ou ||
      (pv.viseme == VisemeId.rr && (pv.ipa == 'ɝ' || pv.ipa == 'ɚ'));

  static double _phoneBaseMs(
    PhonemeViseme pv,
    ProsodicStress wordStress, {
    required bool isWordFinal,
    required bool isClauseFinal,
  }) {
    final meta = pv.meta;
    final ipa = stripStress(meta?.ipa ?? '');
    final isGlide = (meta?.glide ?? false) || ipa == 'w' || ipa == 'j';
    double ms;
    if (isGlide) {
      ms = 44.0;
    } else if (_isVowelPv(pv)) {
      final isShort = meta?.vowelLength == VowelLength.short ||
          ipa == 'ə' ||
          ipa == 'ɪ' ||
          ipa == 'ʊ' ||
          ipa == 'ɚ' ||
          ipa == 'ɐ';
      ms = isShort ? 72.0 : 86.0;
      final stress = meta != null && meta.stress != ProsodicStress.none
          ? meta.stress
          : wordStress;
      ms *= switch (stress) {
        ProsodicStress.primary => 1.10,
        ProsodicStress.secondary => 1.05,
        ProsodicStress.unstressed => 0.86,
        ProsodicStress.none => 1.0,
      };
    } else {
      ms = switch (pv.viseme) {
        VisemeId.ch || VisemeId.ss || VisemeId.ff || VisemeId.th => 68.0,
        VisemeId.nn || VisemeId.rr => 62.0,
        VisemeId.pp => 58.0,
        VisemeId.dd || VisemeId.kk => 56.0,
        _ => 60.0,
      };
      if (meta?.aspirated ?? false) ms += 8.0;
    }
    // Phrase-final & word-final lengthening tự nhiên.
    if (isClauseFinal) {
      ms *= 1.16;
    } else if (isWordFinal) {
      ms *= 1.08;
    }
    return ms;
  }

  /// Dựng timeline ngữ điệu tự nhiên hai lớp (ADR-0100 D2 + D5):
  ///   * Định tuyến TỪNG TOKEN EN/VI qua [BilingualLipSyncMapper] (giữ nhãn gốc
  ///     `In4Up`, `worklist`, `tạo`; không có `sil` giữa từ; tách diphthong/glide).
  ///   * Trọng âm hư từ / thực từ / từ nhấn (`not`, `In4Up`, CMU `ˈ/ˌ`) điều
  ///     khiển thờii lượng hạt nhân; nghỉ `,` 150 ms, `; : — –` 190 ms,
  ///     `. ! ? …` 250 ms, xuống dòng ≥220 ms, chuyển EN↔VI +85 ms (+70 ms nếu
  ///     đã có dấu câu).
  ///   * Khi có [targetDurationMs] từ `AudioPlayer`, co giãn tách lớp: khoảng
  ///     nghỉ dấu câu giữ hệ số trong `[0.85..1.30]` để không bị phình/chết khi
  ///     ước lượng thô lệch xa file thật; phần tiếng hấp thụ phần dư để tổng
  ///     khớp CHÍNH XÁC từng mili-giây.
  ///   * Gắn `phonemeIndex` / `wordIndex` / `stress` lên từng event, chạy
  ///     [Coarticulator.apply] rồi MỚI chốt [ProsodicWordAnchor] từ biên sau
  ///     coarticulation (không còn lệch neo từ khi PP/FF mượn ms lân cận).
  static ProsodicTimelineResult buildNaturalProsody({
    required String text,
    required String locale,
    required List<PhonemeViseme> Function(String word) mapWord,
    required String audioId,
    int? targetDurationMs,
    double speed = 1.0,
    bool includeMediaPadding = false,
    BilingualMappingResult? bilingual,
    String? speechText,
    bool useBilingualRouter = true,
  }) {
    final mapping = bilingual ??
        (useBilingualRouter
            ? BilingualLipSyncMapper.mapText(
                text,
                hintLocale: locale,
                speechText: speechText,
              )
            : null);

    final rawSegments = <({
      VisemeId viseme,
      double rawMs,
      ArticulatoryMeta? meta,
      int? phonemeIdx,
      int? wordIdx,
      ProsodicStress stress,
      bool isPause,
    })>[];
    final allPhonemes = <PhonemeViseme>[];
    final wordMeta = <({
      String word,
      int charStart,
      int charEnd,
      ProsodicStress stress,
      String tokenLocale,
      bool languageSwitchBefore,
    })>[];

    void addPause(double ms) {
      if (ms <= 0) return;
      final last = rawSegments.isNotEmpty ? rawSegments.last : null;
      if (last != null && last.viseme == VisemeId.sil && last.wordIdx == null) {
        rawSegments[rawSegments.length - 1] = (
          viseme: VisemeId.sil,
          rawMs: last.rawMs + ms,
          meta: null,
          phonemeIdx: null,
          wordIdx: null,
          stress: ProsodicStress.none,
          isPause: true,
        );
      } else {
        rawSegments.add((
          viseme: VisemeId.sil,
          rawMs: ms,
          meta: null,
          phonemeIdx: null,
          wordIdx: null,
          stress: ProsodicStress.none,
          isPause: true,
        ));
      }
    }

    if (includeMediaPadding) addPause(36.0);

    void emitWord({
      required String surface,
      required int charStart,
      required int charEnd,
      required List<PhonemeViseme> pvs,
      required ProsodicStress wordStress,
      required String tokenLocale,
      required bool switchBefore,
      required int punctPauseMs,
      required bool isLastWord,
    }) {
      final clean = pvs.where((p) => p.viseme != VisemeId.sil).toList();
      if (clean.isEmpty) return;

      if (switchBefore && wordMeta.isNotEmpty) {
        final last = rawSegments.isNotEmpty ? rawSegments.last : null;
        if (last != null && last.viseme == VisemeId.sil) {
          // Đã có dấu câu: cộng thêm ~70 ms nhưng trần 300 ms.
          final boosted = math.min(300.0, last.rawMs + kLanguageSwitchBonusOnPunctMs);
          rawSegments[rawSegments.length - 1] = (
            viseme: VisemeId.sil,
            rawMs: boosted,
            meta: null,
            phonemeIdx: null,
            wordIdx: null,
            stress: ProsodicStress.none,
            isPause: true,
          );
        } else {
          addPause(kLanguageSwitchPauseMs.toDouble());
        }
      }

      final wIdx = wordMeta.length;
      wordMeta.add((
        word: surface,
        charStart: charStart,
        charEnd: charEnd,
        stress: wordStress,
        tokenLocale: tokenLocale,
        languageSwitchBefore: switchBefore,
      ));

      for (var i = 0; i < clean.length; i++) {
        final pv = clean[i];
        final pIdx = allPhonemes.length;
        allPhonemes.add(pv);
        final isFinalPhone = i == clean.length - 1;
        final isClauseFinal =
            isFinalPhone && (punctPauseMs > 0 || isLastWord);
        final ms = _phoneBaseMs(
          pv,
          wordStress,
          isWordFinal: isFinalPhone,
          isClauseFinal: isClauseFinal,
        );
        final effStress = (pv.meta?.stress ?? ProsodicStress.none) !=
                ProsodicStress.none
            ? pv.meta!.stress
            : (_isVowelPv(pv) ? wordStress : ProsodicStress.none);

        // Gộp hai âm liên tiếp CÙNG từ rơi vào cùng viseme + cùng IPA để không
        // tạo cú giật vô hình trong một dáng miệng không đổi.
        if (rawSegments.isNotEmpty) {
          final prev = rawSegments.last;
          if (prev.wordIdx == wIdx &&
              prev.viseme == pv.viseme &&
              (prev.meta?.ipa ?? '') == (pv.meta?.ipa ?? '') &&
              (prev.meta?.glide ?? false) == (pv.meta?.glide ?? false)) {
            rawSegments[rawSegments.length - 1] = (
              viseme: prev.viseme,
              rawMs: prev.rawMs + ms,
              meta: prev.meta,
              phonemeIdx: prev.phonemeIdx,
              wordIdx: wIdx,
              stress: prev.stress,
              isPause: false,
            );
            continue;
          }
        }
        rawSegments.add((
          viseme: pv.viseme,
          rawMs: ms,
          meta: pv.meta,
          phonemeIdx: pIdx,
          wordIdx: wIdx,
          stress: effStress,
          isPause: false,
        ));
      }
      if (punctPauseMs > 0) addPause(punctPauseMs.toDouble());
    }

    if (mapping != null) {
      for (var i = 0; i < mapping.words.length; i++) {
        final w = mapping.words[i];
        final pvs = w.phonemes.isNotEmpty
            ? w.phonemes
            : mapWord(w.displayWord);
        emitWord(
          surface: w.displayWord,
          charStart: w.charStart >= 0 ? w.charStart : text.indexOf(w.displayWord),
          charEnd: w.charEnd >= 0
              ? w.charEnd
              : text.indexOf(w.displayWord) + w.displayWord.length,
          pvs: pvs,
          wordStress: w.stress,
          tokenLocale: w.locale,
          switchBefore: w.languageSwitchBefore,
          punctPauseMs: w.punctuationPauseMs,
          isLastWord: i == mapping.words.length - 1,
        );
      }
    } else {
      // Chế độ tương thích khi caller tự tắt router (script ngoài EN/VI).
      final tokens =
          RegExp(r"\s+|[\p{L}\p{N}'’]+|[.,!?…;:—–]+|\S", unicode: true)
              .allMatches(text)
              .toList();
      var pendingNewline = false;
      for (var m = 0; m < tokens.length; m++) {
        final tok = tokens[m].group(0) ?? '';
        if (tok.trim().isEmpty) {
          if (tok.contains('\n')) pendingNewline = true;
          continue;
        }
        if (!RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(tok)) {
          var pause = 0;
          if (tok.contains(RegExp(r'[.!?…]'))) {
            pause = kSentencePauseMs;
          } else if (tok.contains(RegExp(r'[;:—–]'))) {
            pause = kSemicolonPauseMs;
          } else if (tok.contains(',')) {
            pause = kCommaPauseMs;
          }
          if (pendingNewline && pause < kNewlinePauseMs) {
            pause = kNewlinePauseMs;
          }
          addPause(pause.toDouble());
          pendingNewline = false;
          continue;
        }
        final punctPause = pendingNewline ? kNewlinePauseMs : 0;
        emitWord(
          surface: tok,
          charStart: tokens[m].start,
          charEnd: tokens[m].end,
          pvs: mapWord(tok),
          wordStress: ProsodicStress.none,
          tokenLocale: locale,
          switchBefore: false,
          punctPauseMs: punctPause,
          isLastWord: m == tokens.length - 1,
        );
        pendingNewline = false;
      }
    }

    if (includeMediaPadding && rawSegments.isNotEmpty) addPause(52.0);

    if (rawSegments.isEmpty || allPhonemes.isEmpty) {
      final fallbackDur = math.max(0, targetDurationMs ?? 0);
      return ProsodicTimelineResult(
        timeline: VisemeTimeline(
          locale: mapping?.locale ?? locale,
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
    final effectiveSpeed = speed.clamp(0.35, 2.8);
    final hasTarget = targetDurationMs != null && targetDurationMs > 40;
    final desiredTotalMs = hasTarget
        ? targetDurationMs
        : math.max(80, (rawTotalMs / effectiveSpeed).round());
    final baseScale = rawTotalMs > 0 ? desiredTotalMs / rawTotalMs : 1.0;

    var pauseScale = baseScale;
    var speechScale = baseScale;
    if (hasTarget && (baseScale > 1.30 || baseScale < 0.85)) {
      final candidatePauseScale = baseScale.clamp(0.85, 1.30);
      final rawPauseMs = rawSegments.fold<double>(
        0.0,
        (sum, seg) => sum + (seg.isPause ? seg.rawMs : 0.0),
      );
      final rawSpeechMs = rawTotalMs - rawPauseMs;
      final speechBudget = desiredTotalMs - rawPauseMs * candidatePauseScale;
      if (rawSpeechMs > 0 && speechBudget >= rawSpeechMs * 0.30) {
        pauseScale = candidatePauseScale;
        speechScale = speechBudget / rawSpeechMs;
      }
    }

    final preSmooth = <VisemeEvent>[];
    var cursor = 0;
    var exactCursor = 0.0;
    for (var i = 0; i < rawSegments.length; i++) {
      final seg = rawSegments[i];
      final isLast = i == rawSegments.length - 1;
      exactCursor += seg.rawMs * (seg.isPause ? pauseScale : speechScale);
      final end = isLast
          ? desiredTotalMs
          : exactCursor.round().clamp(cursor, desiredTotalMs);
      if (end > cursor) {
        preSmooth.add(VisemeEvent(
          startMs: cursor,
          endMs: end,
          viseme: seg.viseme,
          meta: seg.meta,
          phonemeIndex: seg.phonemeIdx,
          wordIndex: seg.wordIdx,
          stress: seg.stress,
        ));
        cursor = end;
      }
    }

    final smoothed = Coarticulator.apply(preSmooth);
    final wordStartMs = List<int?>.filled(wordMeta.length, null);
    final wordEndMs = List<int?>.filled(wordMeta.length, null);
    for (final ev in smoothed) {
      final w = ev.wordIndex;
      if (w == null || w < 0 || w >= wordMeta.length) continue;
      final s = wordStartMs[w];
      if (s == null || ev.startMs < s) wordStartMs[w] = ev.startMs;
      final e = wordEndMs[w];
      if (e == null || ev.endMs > e) wordEndMs[w] = ev.endMs;
    }

    final anchors = <ProsodicWordAnchor>[];
    for (var w = 0; w < wordMeta.length; w++) {
      final s = wordStartMs[w];
      final e = wordEndMs[w];
      if (s != null && e != null && e > s) {
        final meta = wordMeta[w];
        anchors.add(ProsodicWordAnchor(
          word: meta.word,
          charStart: meta.charStart < 0 ? 0 : meta.charStart,
          charEnd: meta.charEnd < 0 ? 0 : meta.charEnd,
          timelineStartMs: s,
          timelineEndMs: e,
          stress: meta.stress,
          tokenLocale: meta.tokenLocale,
          languageSwitchBefore: meta.languageSwitchBefore,
        ));
      }
    }

    return ProsodicTimelineResult(
      timeline: VisemeTimeline(
        locale: mapping?.locale ?? locale,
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

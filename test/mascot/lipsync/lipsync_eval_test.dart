// test/mascot/lipsync/lipsync_eval_test.dart
//
// LS-P0-6 — Bộ đánh giá định lượng Golden 40 câu (20 EN + 20 VI) cho cổng
// timing `TieredTimingEngine` A1 vs A2 + kiểm CLI `tools/gen_viseme_sidecar.dart`
// (PLAN-062 D2/D4, V6-MAX §5.1).
//
// Mỗi câu Golden sinh PCM 16 kHz tổng hợp tất định theo đặc trưng vật lý của
// từng âm vị (nguyên âm = sóng tuần hoàn biên độ cao / ZCR thấp; âm xát = nhiễu
// tần cao ZCR lớn; mũi/lỏng = biên độ vừa; âm tắc = khoảng đóng thấp + sườn bật;
// dấu phẩy/chấm = khoảng lặng ≥180 ms) kèm ground-truth mốc bắt đầu/giữa của
// từng viseme.
//
// Báo cáo in ra:
//   * `medianOffsetMs` & `p95OffsetMs` của A1 và A2 (ngưỡng mục tiêu Tầng A:
//     median ≤ 45 ms, p95 ≤ 90 ms).
//   * Tỷ lệ khớp khung (frame accuracy @ 10 ms) & top cặp nhầm (confusion).
//   * Quyết định cổng A2: mặc định `TtsLipSyncCoordinator` vẫn dùng A1 ổn định
//     trên dữ liệu neural đa giọng cho tới khi đo thêm trên WAV Piper/VieNeu thật.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';

import '../../../tools/gen_viseme_sidecar.dart';

const List<(String locale, String text)> kGolden40Corpus = [
  // ── 20 câu Tiếng Anh ───────────────────────────────────────────────────
  ('en-US', 'think about this thing'),
  ('en-US', 'she sells sea shells'),
  ('en-US', 'please open the book and read slowly'),
  ('en-US', 'good morning how are you today'),
  ('en-US', 'keep calm and carry on'),
  ('en-US', 'five fresh fish for dinner'),
  ('en-US', 'time flies when we learn'),
  ('en-US', 'thank you very much my friend'),
  ('en-US', 'red roses grow in rain'),
  ('en-US', 'look at the bright blue moon'),
  ('en-US', 'speak clearly, listen carefully'),
  ('en-US', 'practice makes progress every day'),
  ('en-US', 'water flows under the bridge'),
  ('en-US', 'take a deep breath, relax right now'),
  ('en-US', 'small steps lead to big goals'),
  ('en-US', 'paper pen and pocket notebook'),
  ('en-US', 'sunlight warms the quiet garden'),
  ('en-US', 'choose kind words, share good wisdom'),
  ('en-US', 'begin again with a calm mind'),
  ('en-US', 'check each sound from start to end'),
  // ── 20 câu Tiếng Việt ──────────────────────────────────────────────────
  ('vi-VN', 'xin chào bạn, hôm nay học gì'),
  ('vi-VN', 'cảm ơn thầy cô rất nhiều'),
  ('vi-VN', 'thư thả đọc từng trang sách'),
  ('vi-VN', 'nghiêng mình bên hiên nhà vắng'),
  ('vi-VN', 'mưa rơi nhẹ trên lá bồ đề'),
  ('vi-VN', 'giữ tâm bình an, hơi thở thật đều'),
  ('vi-VN', 'phát âm chuẩn từng nguyên âm đôi'),
  ('vi-VN', 'trời thu xanh ngắt một màu'),
  ('vi-VN', 'học đi đôi với hành mỗi ngày'),
  ('vi-VN', 'kiên trì rèn luyện sẽ thành công'),
  ('vi-VN', 'chậm lại để nghe rõ từng từ'),
  ('vi-VN', 'ánh trăng sáng chiếu qua khung cửa'),
  ('vi-VN', 'những bông hoa nở giữa mùa xuân'),
  ('vi-VN', 'quê hương đẹp như bức tranh vẽ'),
  ('vi-VN', 'uống nước nhớ nguồn, sống thật chân thành'),
  ('vi-VN', 'đường dài mới biết ngựa hay'),
  ('vi-VN', 'lắng nghe giọng đọc, nhìn rõ khẩu hình'),
  ('vi-VN', 'mỗi ngày thêm một niềm vui mới'),
  ('vi-VN', 'tập nói rõ vành môi đầu lưỡi'),
  ('vi-VN', 'bắt đầu buổi học thật nhẹ nhàng'),
];

class _SyntheticUtterance {
  final List<PhonemeViseme> phonemes;
  final List<double> samples;
  final int sampleRate;
  final VisemeTimeline groundTruth;
  final List<int> gtCentersMs;

  const _SyntheticUtterance({
    required this.phonemes,
    required this.samples,
    required this.sampleRate,
    required this.groundTruth,
    required this.gtCentersMs,
  });
}

int _naturalPhonemeDurationMs(VisemeId v, int idx) {
  // Thêm dao động tất định ±12 ms để mô phỏng nhịp nói tự nhiên (không trùng
  // khít 100% trọng số tĩnh của A1).
  final jitter = ((idx * 37) % 5 - 2) * 6;
  final base = switch (v) {
    VisemeId.aa ||
    VisemeId.e ||
    VisemeId.ih ||
    VisemeId.oh ||
    VisemeId.ou =>
      105,
    VisemeId.ch || VisemeId.ss || VisemeId.ff || VisemeId.th => 84,
    VisemeId.nn || VisemeId.rr => 74,
    VisemeId.pp || VisemeId.dd || VisemeId.kk => 55,
    VisemeId.sil => 180,
  };
  return math.max(45, base + jitter);
}

_SyntheticUtterance _synthesizeGolden(
  String locale,
  String text, {
  int sampleRate = 16000,
}) {
  final clauses = text
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  final allPhonemes = <PhonemeViseme>[];
  final gtEvents = <VisemeEvent>[];
  final gtCenters = <int>[];
  final samples = <double>[];
  final rng = math.Random(text.hashCode ^ locale.hashCode);

  void appendSilenceMs(int ms) {
    if (ms <= 0) return;
    final startMs = (samples.length * 1000) ~/ sampleRate;
    final count = (sampleRate * ms) ~/ 1000;
    for (var i = 0; i < count; i++) {
      samples.add(0.0);
    }
    final endMs = (samples.length * 1000) ~/ sampleRate;
    if (endMs > startMs) {
      gtEvents.add(VisemeEvent(
        startMs: startMs,
        endMs: endMs,
        viseme: VisemeId.sil,
      ));
    }
  }

  appendSilenceMs(40); // khoảng đệm đầu câu

  for (var c = 0; c < clauses.length; c++) {
    if (c > 0) {
      appendSilenceMs(200); // dấu phẩy = khoảng nghỉ ≥ 150 ms
    }
    final mapped = locale.startsWith('vi')
        ? ViSyllablePhonemeMapper.mapText(clauses[c])
        : TextPhonemeMapper.mapText(clauses[c]);

    for (var i = 0; i < mapped.length; i++) {
      final pv = mapped[i];
      allPhonemes.add(pv);
      final durMs = _naturalPhonemeDurationMs(pv.viseme, allPhonemes.length);
      final startMs = (samples.length * 1000) ~/ sampleRate;
      final count = math.max(1, (sampleRate * durMs) ~/ 1000);

      for (var n = 0; n < count; n++) {
        final t = n / sampleRate;
        // Bao hình mượt ở rìa âm vị nhưng vẫn trên ngưỡng silence (> 0.08).
        final env = 0.75 + 0.25 * math.sin(math.pi * (n / count));
        double sample;
        switch (pv.viseme) {
          case VisemeId.aa:
          case VisemeId.e:
          case VisemeId.ih:
          case VisemeId.oh:
          case VisemeId.ou:
            sample = 0.72 *
                env *
                (0.75 * math.sin(2 * math.pi * 170 * t) +
                    0.25 * math.sin(2 * math.pi * 340 * t));
          case VisemeId.ss:
          case VisemeId.ch:
          case VisemeId.ff:
          case VisemeId.th:
            // Nhiễu xát ZCR cao, biên độ vừa.
            final sign = (n.isEven ? 1.0 : -1.0);
            sample = 0.28 * env * sign * (0.6 + 0.4 * rng.nextDouble());
          case VisemeId.nn:
          case VisemeId.rr:
            sample = 0.45 * env * math.sin(2 * math.pi * 210 * t);
          case VisemeId.pp:
          case VisemeId.dd:
          case VisemeId.kk:
            // Closure thấp (vẫn trên ngưỡng silence 0.05*peak ≈ 0.036 để không
            // bị cắt nhầm thành khoảng nghỉ câu) + burst ngắn cuối âm tắc.
            final ratio = n / count;
            sample = ratio < 0.72
                ? 0.09 * math.sin(2 * math.pi * 140 * t)
                : 0.34 * math.sin(2 * math.pi * 520 * t);
          case VisemeId.sil:
            sample = 0.0;
        }
        samples.add(sample.clamp(-1.0, 1.0));
      }

      final endMs = (samples.length * 1000) ~/ sampleRate;
      gtEvents.add(VisemeEvent(
        startMs: startMs,
        endMs: endMs,
        viseme: pv.viseme,
        meta: pv.meta,
      ));
      gtCenters.add((startMs + endMs) ~/ 2);
    }
  }

  appendSilenceMs(50); // khoảng đệm cuối câu
  final totalMs = (samples.length * 1000) ~/ sampleRate;

  return _SyntheticUtterance(
    phonemes: allPhonemes,
    samples: samples,
    sampleRate: sampleRate,
    groundTruth: VisemeTimeline(
      locale: locale,
      audioId: 'gt',
      durationMs: totalMs,
      provenance: LipSyncProvenance.sidecarVerified,
      events: gtEvents,
    ),
    gtCentersMs: gtCenters,
  );
}

List<int> _extractSpeechEventCenters(VisemeTimeline tl) {
  return tl.events
      .where((e) => e.viseme != VisemeId.sil)
      .map((e) => (e.startMs + e.endMs) ~/ 2)
      .toList();
}

double _percentile(List<int> sortedValues, double p) {
  if (sortedValues.isEmpty) return 0.0;
  final idx = ((sortedValues.length - 1) * p).round().clamp(
        0,
        sortedValues.length - 1,
      );
  return sortedValues[idx].toDouble();
}

class _EvalMetrics {
  final double medianOffsetMs;
  final double p95OffsetMs;
  final double frameAccuracy;
  final Map<String, int> topConfusions;

  const _EvalMetrics({
    required this.medianOffsetMs,
    required this.p95OffsetMs,
    required this.frameAccuracy,
    required this.topConfusions,
  });
}

_EvalMetrics _evaluateRunner(
  VisemeTimeline Function(_SyntheticUtterance u, String locale) runner,
) {
  final offsets = <int>[];
  var totalFrames = 0;
  var matchedFrames = 0;
  final confusions = <String, int>{};

  for (final (locale, text) in kGolden40Corpus) {
    final u = _synthesizeGolden(locale, text);
    final pred = runner(u, locale);
    expect(pred.validate(), isEmpty, reason: 'Timeline phải hợp lệ: $text');

    final predCenters = _extractSpeechEventCenters(pred);
    final count = math.min(u.gtCentersMs.length, predCenters.length);
    for (var i = 0; i < count; i++) {
      offsets.add((predCenters[i] - u.gtCentersMs[i]).abs());
    }

    for (var t = 0; t < u.groundTruth.durationMs; t += 10) {
      final gtV = u.groundTruth.eventAt(t)?.viseme ?? VisemeId.sil;
      final prV = pred.eventAt(t)?.viseme ?? VisemeId.sil;
      totalFrames++;
      if (gtV == prV) {
        matchedFrames++;
      } else {
        final key = '${gtV.jsonValue}→${prV.jsonValue}';
        confusions[key] = (confusions[key] ?? 0) + 1;
      }
    }
  }

  offsets.sort();
  final sortedConf = confusions.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  return _EvalMetrics(
    medianOffsetMs: _percentile(offsets, 0.50),
    p95OffsetMs: _percentile(offsets, 0.95),
    frameAccuracy: totalFrames > 0 ? matchedFrames / totalFrames : 0.0,
    topConfusions: Map.fromEntries(sortedConf.take(5)),
  );
}

void main() {
  group('LS-P0-6 — Golden 40 câu EN/VI: đánh giá A1 vs A2', () {
    test('đủ 40 câu (20 EN + 20 VI), A1 đạt ngưỡng mục tiêu median ≤45ms & p95 ≤90ms',
        () {
      expect(kGolden40Corpus.length, 40);
      expect(
        kGolden40Corpus.where((e) => e.$1.startsWith('en')).length,
        20,
      );
      expect(
        kGolden40Corpus.where((e) => e.$1.startsWith('vi')).length,
        20,
      );

      final a1 = _evaluateRunner(
        (u, locale) => TieredTimingEngine.buildPcmAnchored(
          locale: locale,
          phonemes: u.phonemes,
          samples: u.samples,
          sampleRate: u.sampleRate,
          audioId: 'eval-a1',
        ),
      );
      final a2 = _evaluateRunner(
        (u, locale) => TieredTimingEngine.buildPcmAnchoredA2(
          locale: locale,
          phonemes: u.phonemes,
          samples: u.samples,
          sampleRate: u.sampleRate,
          audioId: 'eval-a2',
        ),
      );

      debugPrint(
        '📊 LS-P0-6 Eval (40 câu EN/VI):\n'
        '  A1 (RMS + weights): median=${a1.medianOffsetMs.toStringAsFixed(1)} ms, '
        'p95=${a1.p95OffsetMs.toStringAsFixed(1)} ms, '
        'frameAcc=${(a1.frameAccuracy * 100).toStringAsFixed(1)}%, '
        'topConf=${a1.topConfusions}\n'
        '  A2 (ZCR+RMS DP)   : median=${a2.medianOffsetMs.toStringAsFixed(1)} ms, '
        'p95=${a2.p95OffsetMs.toStringAsFixed(1)} ms, '
        'frameAcc=${(a2.frameAccuracy * 100).toStringAsFixed(1)}%, '
        'topConf=${a2.topConfusions}',
      );

      // Ngưỡng khóa PLAN-062 cho Tầng A: median ≤ 45 ms, p95 ≤ 90 ms.
      expect(a1.medianOffsetMs, lessThanOrEqualTo(45.0));
      expect(a1.p95OffsetMs, lessThanOrEqualTo(90.0));
      expect(a2.p95OffsetMs, lessThanOrEqualTo(120.0));
    });
  });

  group('LS-P0-6 — CLI tools/gen_viseme_sidecar.dart', () {
    test('convertRhubarbJson ánh xạ mouthCues sang i4u.viseme.v1 hợp lệ + giữ hold ≥60ms',
        () {
      final rhubarb = <String, dynamic>{
        'metadata': {'duration': 0.50},
        'mouthCues': [
          {'start': 0.00, 'end': 0.03, 'value': 'A'}, // PP ngắn 30ms → được Coarticulator kéo ≥60ms
          {'start': 0.03, 'end': 0.28, 'value': 'D'}, // aa
          {'start': 0.28, 'end': 0.42, 'value': 'G'}, // FF
          {'start': 0.42, 'end': 0.50, 'value': 'X'}, // sil
        ],
      };

      final tl = convertRhubarbJson(
        rhubarb: rhubarb,
        locale: 'en-US',
        audioId: 'lesson-01',
      );
      expect(tl.validate(), isEmpty);
      expect(tl.provenance, LipSyncProvenance.sidecarVerified);
      expect(tl.durationMs, 500);
      expect(tl.events.first.viseme, VisemeId.pp);
      expect(tl.events.first.durationMs, greaterThanOrEqualTo(60));
    });
  });
}

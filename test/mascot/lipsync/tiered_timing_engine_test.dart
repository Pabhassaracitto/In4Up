// test/mascot/lipsync/tiered_timing_engine_test.dart
//
// LS-P0-3 — Test engine timing phân tầng (PLAN-062 D2).
// DoD: pause/resume/stop + barge-in ≤60 ms (ở lip_sync_clock_test),
// lệch audioId/speed tự bỏ sidecar (ở đây).

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';

PhonemeViseme pv(VisemeId v) => PhonemeViseme(viseme: v, source: v.jsonValue);

void main() {
  group('Tầng S: sidecar', () {
    test('sidecar khớp audioId/speed → dùng nguyên', () {
      final sidecar = VisemeTimeline(
        locale: 'en-US',
        audioId: 'a1',
        durationMs: 200,
        provenance: LipSyncProvenance.sidecarVerified,
        events: const [
          VisemeEvent(startMs: 0, endMs: 200, viseme: VisemeId.aa),
        ],
      );
      final json = jsonEncode({...sidecar.toJson(), 'speed': 1.0});
      final loaded = TieredTimingEngine.loadSidecar(
        json: json,
        expectedAudioId: 'a1',
        expectedSpeed: 1.0,
      );
      expect(loaded, isNotNull);
      expect(loaded!.events.single.viseme, VisemeId.aa);
    });

    test('lệch audioId / speed / duration → bỏ (null)', () {
      final sidecar = VisemeTimeline(
        locale: 'en-US',
        audioId: 'a1',
        durationMs: 200,
        provenance: LipSyncProvenance.sidecarVerified,
        events: const [
          VisemeEvent(startMs: 0, endMs: 200, viseme: VisemeId.aa),
        ],
      );
      final json = jsonEncode({...sidecar.toJson(), 'speed': 1.0});
      expect(
        TieredTimingEngine.loadSidecar(
            json: json, expectedAudioId: 'khac', expectedSpeed: 1.0),
        isNull,
      );
      expect(
        TieredTimingEngine.loadSidecar(
            json: json, expectedAudioId: 'a1', expectedSpeed: 1.5),
        isNull,
      );
      expect(
        TieredTimingEngine.loadSidecar(
          json: json,
          expectedAudioId: 'a1',
          expectedSpeed: 1.0,
          actualDurationMs: 500,
        ),
        isNull,
      );
      expect(
        TieredTimingEngine.loadSidecar(
            json: 'không phải json', expectedAudioId: 'a1', expectedSpeed: 1.0),
        isNull,
      );
    });
  });

  group('Tầng A1: PCM anchored', () {
    test('tách khoảng lặng + phân bổ âm vị, timeline hợp lệ', () {
      // 1 s @16 kHz: tiếng 0–400 ms, lặng 400–600 ms, tiếng 600–1000 ms.
      final samples = List<double>.filled(16000, 0.0);
      for (var i = 0; i < 6400; i++) {
        samples[i] = 0.5;
      }
      for (var i = 9600; i < 16000; i++) {
        samples[i] = 0.5;
      }
      final timeline = TieredTimingEngine.buildPcmAnchored(
        locale: 'en-US',
        phonemes: [pv(VisemeId.aa), pv(VisemeId.pp), pv(VisemeId.aa)],
        samples: samples,
        sampleRate: 16000,
        audioId: 'pcm-1',
      );
      expect(timeline.provenance, LipSyncProvenance.pcmAnchored);
      expect(timeline.durationMs, 1000);
      expect(timeline.isValid, isTrue);
      // Có khoảng lặng bao phủ 400–600 ms.
      final sil = timeline.events
          .where((e) => e.viseme == VisemeId.sil && e.endMs > e.startMs)
          .toList();
      expect(
        sil.any((e) => e.startMs <= 400 && e.endMs >= 600),
        isTrue,
        reason: 'events: ${timeline.events}',
      );
      // Có PP (mím môi) trong phần tiếng.
      expect(
        timeline.events.any((e) => e.viseme == VisemeId.pp),
        isTrue,
      );
    });

    test('PCM rỗng → sil toàn đoạn, vẫn hợp lệ', () {
      final timeline = TieredTimingEngine.buildPcmAnchored(
        locale: 'en-US',
        phonemes: [pv(VisemeId.aa)],
        samples: const [],
        sampleRate: 16000,
        audioId: 'pcm-empty',
      );
      expect(timeline.isValid, isTrue);
      expect(timeline.events, isEmpty);
    });
  });

  group('Tầng B: word boundary', () {
    test('âm vị nằm trong mốc từ, lặng giữa từ', () {
      final timeline = TieredTimingEngine.buildWordBoundary(
        locale: 'en-US',
        wordTimings: const [
          WordTiming(word: 'hi', startMs: 100, endMs: 300),
          WordTiming(word: 'there', startMs: 400, endMs: 700),
        ],
        wordPhonemes: [
          [pv(VisemeId.e), pv(VisemeId.ih)],
          [pv(VisemeId.th), pv(VisemeId.e), pv(VisemeId.rr)],
        ],
        audioId: 'wb-1',
      );
      expect(timeline.provenance, LipSyncProvenance.wordBoundary);
      expect(timeline.isValid, isTrue);
      expect(timeline.durationMs, 700);
      // Lặng 300–400 giữa hai từ.
      expect(timeline.eventAt(350)?.viseme, VisemeId.sil);
      // Từ đầu chứa E rồi ih.
      expect(timeline.eventAt(100)?.viseme, VisemeId.e);
      expect(timeline.eventAt(299)?.viseme, VisemeId.ih);
    });
  });

  group('Tầng C: clause illustrative', () {
    test('phủ [0, duration], hợp lệ', () {
      final timeline = TieredTimingEngine.buildClauseIllustrative(
        locale: 'vi-VN',
        phonemes: [pv(VisemeId.pp), pv(VisemeId.aa), pv(VisemeId.nn)],
        durationMs: 390,
        audioId: 'c-1',
      );
      expect(timeline.provenance, LipSyncProvenance.clauseIllustrative);
      expect(timeline.isValid, isTrue);
      expect(timeline.eventAt(0)?.viseme, VisemeId.pp);
      expect(timeline.eventAt(389), isNotNull);
    });
  });

  group('build() chọn tầng cao nhất', () {
    test('không capability → Tầng C', () {
      final timeline = TieredTimingEngine.build(
        locale: 'en-US',
        phonemes: [pv(VisemeId.aa)],
        capability: const TtsLipSyncCapability(audioId: 'x'),
      );
      expect(timeline.provenance, LipSyncProvenance.clauseIllustrative);
    });

    test('có PCM → Tầng A', () {
      final timeline = TieredTimingEngine.build(
        locale: 'en-US',
        phonemes: [pv(VisemeId.aa)],
        capability: const TtsLipSyncCapability(audioId: 'x', hasPcm: true),
        pcmSamples: List<double>.filled(16000, 0.5),
        sampleRate: 16000,
      );
      expect(timeline.provenance, LipSyncProvenance.pcmAnchored);
    });

    test('sidecar hỏng → rơi xuống Tầng C (không chặn)', () {
      final timeline = TieredTimingEngine.build(
        locale: 'en-US',
        phonemes: [pv(VisemeId.aa)],
        capability: const TtsLipSyncCapability(audioId: 'x', hasSidecar: true),
        sidecarJson: 'hỏng',
      );
      expect(timeline.provenance, LipSyncProvenance.clauseIllustrative);
    });
  });
}

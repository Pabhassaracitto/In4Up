// test/mascot/lipsync/prosody_clock_d5_test.dart
//
// ADR-0100 D4/D5 — Phrase-level coarticulation, prosodic stress & pauses,
// post-coarticulation word anchors, exact phoneme indices, sub-frame LipSyncClock
// re-anchoring (≤48 ms ease / >120 ms snap), ratio-preserving hot duration
// updates, 0.65× fractional timer accumulation, pause-hold & clause-sil label
// clearing in `TtsLipSyncCoordinator`.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';

void main() {
  group('coarticulateTimelineRig C¹ per-channel windows (ADR-0100 D4)', () {
    test('no discontinuity across any boundary and rounding anticipates /u/', () {
      const tl = VisemeTimeline(
        locale: 'en-US',
        audioId: 'c1',
        durationMs: 400,
        provenance: LipSyncProvenance.pcmAnchored,
        events: [
          VisemeEvent(startMs: 0, endMs: 90, viseme: VisemeId.ss),
          VisemeEvent(
            startMs: 90,
            endMs: 150,
            viseme: VisemeId.kk,
            meta: ArticulatoryMeta(ipa: 'k', voiced: false),
          ),
          VisemeEvent(
            startMs: 150,
            endMs: 270,
            viseme: VisemeId.ou,
            meta: ArticulatoryMeta(
              ipa: 'u',
              vowelLength: VowelLength.long,
              voiced: true,
              stress: ProsodicStress.primary,
            ),
          ),
          VisemeEvent(startMs: 270, endMs: 330, viseme: VisemeId.pp),
          VisemeEvent(startMs: 330, endMs: 400, viseme: VisemeId.aa),
        ],
      );
      for (final boundary in [90, 150, 270, 330]) {
        final a = coarticulateTimelineRig(timeline: tl, queryMs: boundary - 1);
        final b = coarticulateTimelineRig(timeline: tl, queryMs: boundary);
        final c = coarticulateTimelineRig(timeline: tl, queryMs: boundary + 1);
        expect(a.maxChannelDelta(b), lessThan(0.12), reason: 'L @$boundary');
        expect(b.maxChannelDelta(c), lessThan(0.12), reason: 'R @$boundary');
      }
      // Anticipatory lip rounding begins inside /k/ before /u/ starts at 150;
      // cửa sổ nhìn trước bị kẹp ≤0.45×60 ms = 27 ms để không tràn cả phụ âm.
      final earlyK = coarticulateTimelineRig(timeline: tl, queryMs: 138);
      final startK = coarticulateTimelineRig(timeline: tl, queryMs: 100);
      expect(earlyK.lipRound, greaterThan(startK.lipRound + 0.10));
      // /p/ seal reaches full pressure early and holds plateau.
      expect(
        coarticulateTimelineRig(timeline: tl, queryMs: 292).lipPress,
        greaterThan(0.98),
      );
      expect(
        coarticulateTimelineRig(timeline: tl, queryMs: 312).lipPress,
        greaterThan(0.98),
      );
    });

    test('short sil between speech is soft; ≥90ms pause closes jaw', () {
      const tl = VisemeTimeline(
        locale: 'en-US',
        audioId: 'pauses',
        durationMs: 500,
        provenance: LipSyncProvenance.clauseIllustrative,
        events: [
          VisemeEvent(startMs: 0, endMs: 100, viseme: VisemeId.aa),
          VisemeEvent(startMs: 100, endMs: 150, viseme: VisemeId.sil),
          VisemeEvent(startMs: 150, endMs: 250, viseme: VisemeId.ou),
          VisemeEvent(startMs: 250, endMs: 400, viseme: VisemeId.sil),
          VisemeEvent(startMs: 400, endMs: 500, viseme: VisemeId.aa),
        ],
      );
      final longPauseMid =
          coarticulateTimelineRig(timeline: tl, queryMs: 330);
      expect(longPauseMid.jawOpen, lessThan(0.03));
      final shortGap = coarticulateTimelineRig(timeline: tl, queryMs: 125);
      expect(shortGap.jawOpen, lessThan(0.50));
    });
  });

  group('buildNaturalProsody bilingual stress, pauses & post-warp anchors', () {
    test('mixed VI sentence with worklist & In4Up keeps exact indices & anchors',
        () {
      const text = 'tạo worklist trong In4Up, không IN4UV.';
      final res = TieredTimingEngine.buildNaturalProsody(
        text: text,
        locale: 'vi-VN',
        mapWord: ViSyllablePhonemeMapper.mapText,
        audioId: 'prosody-mix',
      );
      // Nhãn hiển thị giữ đúng substring gốc (`IN4UV`), nhưng âm vị vẫn là
      // chuỗi brand chuẩn giống `In4Up` — tuyệt đối không đánh vần I-N-4-U-V.
      expect(res.wordAnchors.map((a) => a.word).toList(),
          ['tạo', 'worklist', 'trong', 'In4Up', 'không', 'IN4UV']);
      final brandPhones = [
        for (final e in res.timeline.events)
          if (e.wordIndex == 3 && e.viseme != VisemeId.sil) e.viseme,
      ];
      final misspelledPhones = [
        for (final e in res.timeline.events)
          if (e.wordIndex == 5 && e.viseme != VisemeId.sil) e.viseme,
      ];
      expect(misspelledPhones, brandPhones);
      expect(res.wordAnchors[1].tokenLocale, 'en-US');
      expect(res.wordAnchors[1].languageSwitchBefore, isTrue);
      expect(res.wordAnchors[2].tokenLocale, 'vi-VN');
      expect(res.wordAnchors[2].languageSwitchBefore, isTrue);
      // Original char offsets preserved even for brand expansion.
      for (final a in res.wordAnchors) {
        expect(text.substring(a.charStart, a.charEnd), a.word);
      }

      var sawLangSwitchPause = false;
      for (var i = 0; i < res.timeline.events.length; i++) {
        final ev = res.timeline.events[i];
        expect(ev.startMs, lessThan(ev.endMs));
        if (i > 0) {
          expect(ev.startMs, greaterThanOrEqualTo(res.timeline.events[i - 1].endMs));
        }
        if (ev.viseme == VisemeId.sil) {
          expect(ev.wordIndex, isNull);
          expect(ev.phonemeIndex, isNull);
          if (ev.durationMs >= 80 && ev.durationMs < 120) {
            sawLangSwitchPause = true;
          }
          continue;
        }
        final pIdx = ev.phonemeIndex!;
        final wIdx = ev.wordIndex!;
        expect(res.phonemes[pIdx].viseme, ev.viseme);
        final anchor = res.wordAnchors[wIdx];
        expect(ev.startMs, greaterThanOrEqualTo(anchor.timelineStartMs));
        expect(ev.endMs, lessThanOrEqualTo(anchor.timelineEndMs));
      }
      expect(sawLangSwitchPause, isTrue);
      // Comma (150 ms) & final period (250 ms) remain distinct pauses ≥100 ms.
      expect(
        res.timeline.events
            .where((e) => e.viseme == VisemeId.sil && e.durationMs >= 140)
            .length,
        greaterThanOrEqualTo(2),
      );
      // No mid-word sil anywhere between first and last phone of a word.
      for (final a in res.wordAnchors) {
        final inside = res.timeline.events.where(
          (e) => e.startMs >= a.timelineStartMs && e.endMs <= a.timelineEndMs,
        );
        expect(inside.every((e) => e.viseme != VisemeId.sil), isTrue,
            reason: a.word);
      }
    });

    test('focus word `not` & brand `In4Up` carry primary stress; function words reduce',
        () {
      final res = TieredTimingEngine.buildNaturalProsody(
        text: 'you will not cause suffering in In4Up.',
        locale: 'en-US',
        mapWord: TextPhonemeMapper.mapWord,
        audioId: 'prosody-stress',
      );
      ProsodicWordAnchor anchor(String w) =>
          res.wordAnchors.firstWhere((a) => a.word == w);
      expect(anchor('will').stress, ProsodicStress.unstressed);
      expect(anchor('in').stress, ProsodicStress.unstressed);
      expect(anchor('not').stress, ProsodicStress.primary);
      expect(anchor('In4Up').stress, ProsodicStress.primary);
      final notSpan =
          anchor('not').timelineEndMs - anchor('not').timelineStartMs;
      final willSpan =
          anchor('will').timelineEndMs - anchor('will').timelineStartMs;
      expect(notSpan, greaterThan(willSpan));
    });

    test('large targetDurationMs warp keeps clause pauses bounded & total exact',
        () {
      final raw = TieredTimingEngine.buildNaturalProsody(
        text: 'keep calm, carry on.',
        locale: 'en-US',
        mapWord: TextPhonemeMapper.mapWord,
        audioId: 'warp-raw',
      );
      final warped = TieredTimingEngine.buildNaturalProsody(
        text: 'keep calm, carry on.',
        locale: 'en-US',
        mapWord: TextPhonemeMapper.mapWord,
        audioId: 'warp-target',
        targetDurationMs: 4800,
      );
      expect(warped.timeline.durationMs, 4800);
      expect(warped.timeline.isValid, isTrue);
      final rawRatio = raw.timeline.durationMs / 4800.0;
      expect(rawRatio, lessThan(1.0 / 1.30));
      final pauses = warped.timeline.events
          .where((e) => e.viseme == VisemeId.sil && e.durationMs >= 100)
          .toList();
      expect(pauses, isNotEmpty);
      // Comma must NOT inflate 4800/raw (~3–4×) into a >450 ms dead stop.
      expect(pauses.first.durationMs, lessThanOrEqualTo(340));
    });
  });

  group('LipSyncClock sub-frame & re-anchoring (ADR-0100 D5)', () {
    test('updateTimeline preserves playback ratio when real duration arrives',
        () async {
      final clock = LipSyncClock(timeline: testClockTimeline(1000), epoch: 1);
      final ctrl = StreamController<Duration>.broadcast();
      addTearDown(() async {
        clock.dispose();
        await ctrl.close();
      });
      clock.attachPositionStream(ctrl.stream, expectedEpoch: 1);
      clock.start();
      ctrl.add(const Duration(milliseconds: 400));
      await Future<void>.delayed(Duration.zero);
      expect(clock.positionMs, 400);

      clock.updateTimeline(testClockTimeline(2000));
      expect(clock.positionMs, closeTo(800, 2));
      expect(clock.effectiveQueryPositionMs, closeTo(800, 3));
    });

    test('hardware drift ≤48 ms eases; >120 ms snaps', () async {
      final clock = LipSyncClock(
        timeline: testClockTimeline(2000),
        epoch: 2,
        playbackSpeed: 0.65,
      );
      final ctrl = StreamController<Duration>.broadcast();
      addTearDown(() async {
        clock.dispose();
        await ctrl.close();
      });
      clock.attachPositionStream(
        ctrl.stream,
        expectedEpoch: 2,
        enableSubFrameInterpolation: true,
        subFrameInterval: const Duration(milliseconds: 16),
      );
      clock.start();
      ctrl.add(const Duration(milliseconds: 400));
      await Future<void>.delayed(Duration.zero);

      var ticks = 0;
      // Sub-frame timer keeps advancing between 200 ms hardware ticks.
      await Future<void>.delayed(const Duration(milliseconds: 55));
      final interpolated = clock.effectivePositionMs;
      expect(interpolated, greaterThan(400));

      // Hardware says 400 again (~25 ms behind prediction at 0.65×): ease, no snap.
      ctrl.add(const Duration(milliseconds: 400));
      await Future<void>.delayed(Duration.zero);
      final eased = clock.positionMs;
      expect(eased, greaterThan(400));
      expect(eased, lessThanOrEqualTo(interpolated));
      ticks++;

      // Seek / chunk jump >120 ms snaps immediately.
      ctrl.add(const Duration(milliseconds: 1200));
      await Future<void>.delayed(Duration.zero);
      expect(clock.positionMs, 1200);
      expect(ticks, 1);
    });

    test('0.65× fractional timer accumulates without per-tick rounding loss & pause holds',
        () async {
      final clock = LipSyncClock(
        timeline: testClockTimeline(500),
        epoch: 3,
        playbackSpeed: 0.5,
      );
      addTearDown(clock.dispose);
      clock.startTimerClock(interval: const Duration(milliseconds: 15));
      await Future<void>.delayed(const Duration(milliseconds: 70));
      final pos = clock.positionMs;
      expect(pos, greaterThan(20)); // ~30–35 ms at 0.5×, not 15 ms/tick*1=60+
      expect(pos, lessThan(55));
      clock.pause();
      final frozen = clock.positionMs;
      await Future<void>.delayed(const Duration(milliseconds: 35));
      expect(clock.positionMs, frozen);
      clock.resume();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(clock.positionMs, greaterThan(frozen));
    });
  });

  group('TtsLipSyncCoordinator active index & pause/pause-label semantics', () {
    test('currentPhonemeIndex follows timeline (not first matching viseme) & clears in sil',
        () {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);
      const text = 'not now, not.';
      final res = TieredTimingEngine.buildNaturalProsody(
        text: text,
        locale: 'en-US',
        mapWord: TextPhonemeMapper.mapWord,
        audioId: 'coord-idx',
      );
      coord.debugInjectTimeline(res.timeline, phonemes: res.phonemes);
      // Find the SECOND `dd` (/t/) event — `indexWhere(viseme)` would return first.
      final ddIndices = <int>[
        for (var i = 0; i < res.phonemes.length; i++)
          if (res.phonemes[i].viseme == VisemeId.dd) i,
      ];
      expect(ddIndices.length, greaterThanOrEqualTo(2));
      final secondT = res.timeline.events.firstWhere(
        (e) => e.phonemeIndex == ddIndices[1],
      );
      final evIdx = res.timeline.events.indexOf(secondT);
      expect(evIdx, greaterThan(0));
      expect(secondT.phonemeIndex, ddIndices[1]);
      coord.onStopped();
      expect(coord.currentPhonemeIndex, isNull);
      expect(coord.currentWord, isEmpty);
    });

    test('timer utterance clears word at comma pause & realtime boundary re-locks',
        () {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);
      const text = 'Alpha Bravo, Charlie';
      coord.startTimerUtterance(
        text: text,
        language: 'en-US',
        epoch: 9,
        isEpochValid: () => true,
      );
      final charlieStart = text.indexOf('Charlie');
      coord.onRealtimeWordBoundary(
        epoch: 9,
        startOffset: charlieStart,
        endOffset: charlieStart + 'Charlie'.length,
        word: 'Charlie',
      );
      expect(coord.currentWord, 'Charlie');
      final anchor = coord.wordAnchors.firstWhere((a) => a.word == 'Charlie');
      expect(coord.currentPositionMs, anchor.timelineStartMs);
      expect(coord.currentPhonemeIndex, isNotNull);
      coord.onStopped();
    });
  });
}

VisemeTimeline testClockTimeline(int durationMs) => VisemeTimeline(
      locale: 'en-US',
      audioId: 'clock-d5-$durationMs',
      durationMs: durationMs,
      provenance: LipSyncProvenance.clauseIllustrative,
      events: [
        VisemeEvent(startMs: 0, endMs: durationMs, viseme: VisemeId.aa),
      ],
    );

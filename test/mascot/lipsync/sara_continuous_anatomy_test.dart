import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/domain/articulatory_rig.dart';
import 'package:in4up/features/mascot/lipsync/domain/sagittal_oral_geometry.dart';
import 'package:in4up/features/mascot/lipsync/domain/sara_expressive_rig.dart';
import 'package:in4up/features/mascot/lipsync/domain/viseme_event.dart';
import 'package:in4up/features/mascot/lipsync/services/phoneme_viseme.dart';
import 'package:in4up/features/mascot/lipsync/services/tts_lip_sync_coordinator.dart';
import 'package:in4up/features/mascot/lipsync/widgets/sara_articulatory_motion.dart';
import 'package:in4up/features/mascot/lipsync/widgets/sara_portrait_mesh.dart';
import 'package:in4up/features/mascot/mascot_skin_preference.dart';

VisemeTimeline _timeline(List<VisemeId> ids, {int step = 180}) =>
    VisemeTimeline(
      locale: 'en',
      audioId: 'test',
      provenance: LipSyncProvenance.clauseIllustrative,
      durationMs: ids.length * step,
      events: [
        for (var i = 0; i < ids.length; i++)
          VisemeEvent(startMs: i * step, endMs: (i + 1) * step, viseme: ids[i])
      ],
    );

double _distance(SagittalPoint a, SagittalPoint b) =>
    (a.x - b.x).abs() + (a.y - b.y).abs();

void main() {
  test('front mesh crosses the former /f/ bite threshold without a jump', () {
    for (final skin in MascotSkin.calibratedValues) {
      SaraPortraitMeshGeometry mesh(double bite) =>
          SaraPortraitMeshGeometry.build(
            skin: skin,
            canvasSize: const Size(288, 288),
            imageWidth: 512,
            imageHeight: 512,
            rig: ArticulatoryRig7.sil.copyWith(lipBite: bite),
            pose: SaraExpressivePose.rest,
          );
      final a = mesh(0.2499);
      final b = mesh(0.2501);
      for (var i = 0; i < a.positions.length; i++) {
        expect((a.positions[i] - b.positions[i]).distance, lessThan(0.01),
            reason: '${skin.name} vertex $i');
      }
      a.vertices.dispose();
      b.vertices.dispose();
    }
  });

  testWidgets('OS word reanchor keeps anatomy continuous and pause freezes it',
      (tester) async {
    final coord = TtsLipSyncCoordinator();
    coord.startTimerUtterance(
        text: 'Alpha Bravo Charlie',
        language: 'en-US',
        epoch: 9,
        isEpochValid: () => true);
    final before = coord.targetGeometry;
    coord.onRealtimeWordBoundary(
        epoch: 9, startOffset: 12, endOffset: 19, word: 'Charlie');
    expect(coord.targetGeometry.tongueDorsum, before.tongueDorsum);
    coord.onPaused();
    final frozen = coord.targetGeometry.tongueDorsum;
    await tester.pump(const Duration(milliseconds: 200));
    expect(coord.targetGeometry.tongueDorsum, frozen);
    coord.onResumed();
    await tester.pump(const Duration(milliseconds: 96));
    expect(coord.targetGeometry.isValid, isTrue);
    final expected = SagittalOralGeometry.atTimeline(
        coord.timeline!, coord.currentPositionMs);
    expect(coord.targetGeometry.tongueDorsum, expected.tongueDorsum);
    coord.onStopped();
    coord.dispose();
  });

  test('all pose pairs retain valid anatomy throughout interpolation', () {
    for (final a in VisemeId.values) {
      final ga = SagittalOralGeometry.sample(rigForViseme(a), viseme: a);
      for (final b in VisemeId.values) {
        final gb = SagittalOralGeometry.sample(rigForViseme(b), viseme: b);
        expect(ga.lerpTo(gb, 0), same(ga));
        expect(ga.lerpTo(gb, 1), same(gb));
        for (var i = 1; i < 20; i++) {
          final g = ga.lerpTo(gb, i / 20);
          expect(g.isValid, isTrue, reason: '$a → $b @ $i/20');
          expect(g.contactKind, SagittalContactKind.none);
          expect(g.upperIncisor.corners, ga.upperIncisor.corners);
          expect(_distance(g.tongueDorsum.first, ga.tongueDorsum.first),
              lessThan(0.02));
        }
      }
    }
  });

  test('rapid AA OU SS IH and labials have no one-frame anatomy jumps', () {
    for (final step in [90, 180, 277]) {
      final tl = _timeline([
        VisemeId.aa,
        VisemeId.ou,
        VisemeId.ss,
        VisemeId.ih,
        VisemeId.pp,
        VisemeId.aa,
        VisemeId.ff,
        VisemeId.kk
      ], step: step);
      var prev = SagittalOralGeometry.atTimeline(tl, 0);
      for (var ms = 1; ms < tl.durationMs; ms++) {
        final g = SagittalOralGeometry.atTimeline(tl, ms);
        expect(g.isValid, isTrue, reason: 'step=$step ms=$ms');
        for (var j = 0; j < g.tongueDorsum.length; j++) {
          expect(_distance(g.tongueDorsum[j], prev.tongueDorsum[j]),
              lessThan(0.015));
        }
        prev = g;
      }
    }
  });

  test('timeline retains complete labial/alveolar/velar contact plateaus', () {
    final tl = _timeline(
        [VisemeId.aa, VisemeId.pp, VisemeId.dd, VisemeId.kk, VisemeId.ff]);
    expect(SagittalOralGeometry.atTimeline(tl, 270).contactKind,
        SagittalContactKind.bilabial);
    expect(SagittalOralGeometry.atTimeline(tl, 450).contactKind,
        SagittalContactKind.alveolar);
    expect(SagittalOralGeometry.atTimeline(tl, 630).contactKind,
        SagittalContactKind.velar);
    expect(SagittalOralGeometry.atTimeline(tl, 810).contactKind,
        SagittalContactKind.labiodental);
    expect(coarticulateTimelineRig(timeline: tl, queryMs: 270).lipPress,
        greaterThan(0.9));
  });

  test('anatomy velocity matches across the event boundary', () {
    final tl = _timeline([VisemeId.aa, VisemeId.dd]);
    final a = SagittalOralGeometry.atTimeline(tl, 179).tongueDorsum.last;
    final b = SagittalOralGeometry.atTimeline(tl, 180).tongueDorsum.last;
    final c = SagittalOralGeometry.atTimeline(tl, 181).tongueDorsum.last;
    expect((b.y - a.y) - (c.y - b.y), closeTo(0, 0.0001));
  });

  test('speech blinks have no held closure or adjacent double blink', () {
    var run = 0;
    var maxRun = 0;
    var starts = <int>[];
    for (var ms = 0; ms < 15000; ms++) {
      final p = SaraExpressivePose.sample(
          mood: SaraCompanionMood.speaking,
          rig: rigForViseme(VisemeId.aa),
          elapsedMs: ms);
      if (p.blinkAmount > 0) {
        if (run == 0) starts.add(ms);
        run++;
        if (run > maxRun) maxRun = run;
      } else {
        run = 0;
      }
    }
    expect(maxRun, lessThanOrEqualTo(170));
    expect(starts.length, greaterThan(2));
    for (var i = 1; i < starts.length; i++) {
      expect(starts[i] - starts[i - 1], greaterThan(3500));
    }
  });

  for (final frameMs in [8, 16]) {
    testWidgets(
        'manual retarget is continuous and settles at ${frameMs}ms vsync',
        (tester) async {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);
      var id = VisemeId.aa;
      late StateSetter update;
      late ArticulatoryRig7 display;
      late SagittalOralGeometry anatomy;
      await tester.pumpWidget(
          MaterialApp(home: StatefulBuilder(builder: (context, setState) {
        update = setState;
        return SaraArticulatoryMotion(
            coordinator: coord,
            rig: rigForViseme(id),
            viseme: id,
            live: false,
            builder: (_, rig, g, pose) {
              display = rig;
              anatomy = g;
              return const SizedBox(width: 100, height: 100);
            });
      })));
      await tester.pumpAndSettle();
      final old = anatomy.tongueDorsum.last;
      final oldJaw = display.jawOpen;
      update(() => id = VisemeId.dd);
      await tester.pump();
      expect(anatomy.tongueDorsum.last, old);
      await tester.pump(Duration(milliseconds: frameMs));
      expect(display.jawOpen, lessThanOrEqualTo(oldJaw));
      expect(_distance(anatomy.tongueDorsum.last, old), lessThan(0.02));
      final beforeRetarget = anatomy.tongueDorsum.last;
      update(() => id = VisemeId.ou);
      await tester.pump();
      expect(anatomy.tongueDorsum.last, beforeRetarget);
      await tester.pumpAndSettle();
      expect(display, rigForViseme(VisemeId.ou));
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'offline preview animates anatomy and stops/disposes without a ticker',
      (tester) async {
    final coord = TtsLipSyncCoordinator();
    addTearDown(coord.dispose);
    var preview = true;
    late StateSetter update;
    late SagittalOralGeometry anatomy;
    await tester
        .pumpWidget(MaterialApp(home: StatefulBuilder(builder: (_, setState) {
      update = setState;
      return SaraArticulatoryMotion(
          coordinator: coord,
          rig: ArticulatoryRig7.sil,
          viseme: VisemeId.sil,
          live: false,
          preview: preview,
          previewSpeed: 0.65,
          previewPhonemes: const [
            PhonemeViseme(viseme: VisemeId.aa, source: 'a'),
            PhonemeViseme(viseme: VisemeId.dd, source: 't')
          ],
          builder: (_, rig, g, pose) {
            anatomy = g;
            return const SizedBox();
          });
    })));
    await tester.pump(const Duration(milliseconds: 50));
    final before = anatomy.tongueDorsum.last;
    await tester.pump(const Duration(milliseconds: 220));
    expect(anatomy.tongueDorsum.last, isNot(before));
    update(() => preview = false);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}

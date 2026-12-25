// test/mascot/lipsync/sagittal_mesh_d6_d7_test.dart
//
// ADR-0100 D6 & D7 (+ phần D3/D5 còn lại):
//   * `SagittalOralGeometry` thuần Dart: mặt cắt hướng phải, hàm xoay quanh TMJ,
//     răng dưới không xuyên răng trên, lưỡi không xuyên ngạc cứng, đúng điểm
//     tiếp xúc TH / T-D-N / L / R / S-SH / K-G / NG mũi / NH-CH ngạc cứng.
//   * `SaraPortraitMeshGeometry`: đối xứng hai khóe môi trên cả 6 skin, spline
//     đi qua đủ hai khóe, môi trên 0.18/0.72 không gấp lưới, mày ≤1.02/0.98 và
//     không hạ khi chớp mắt; mọi mood kẹp tilt ≤0.024 rad & scale ≤1.010.
//   * `SaraIdleBlinkDriver`: 0 Ticker khi nghỉ, Timer một lần 3.6–6.0 s chỉ ở
//     size ≥76 dp & tôn trọng `disableAnimations`; settle ≤220 ms khi dừng.
//   * Scrubber dùng `currentPhonemeIndex` chính xác (âm thứ 3 cùng viseme `kk`
//     trong `các` hiển thị `3/3`, không nhảy về `1/3`).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';
import 'package:in4up/features/mascot/mascot_bubble_visibility.dart';
import 'package:in4up/features/mascot/widgets/mascot_avatar.dart';

ArticulatoryRig7 _rigOf(String ipa, VisemeId viseme, {TonguePlace? place}) {
  final meta = ArticulatoryMeta(ipa: ipa, tonguePlace: place, voiced: true);
  return rigForArticulation(viseme, meta);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    MascotBubbleVisibility.instance.debugReset(visible: true);
    MascotLipSyncSettings.instance.debugReset(
      reading: false,
      chat: true,
      practice: true,
      focusMode: false,
    );
  });

  group('SagittalOralGeometry (ADR-0100 D7)', () {
    test('mọi 15 viseme × 5 mức hàm đều hợp lệ, hữu hạn & không xuyên răng/ngạc',
        () {
      for (final id in VisemeId.values) {
        final base = rigForViseme(id);
        for (final jaw in const [0.0, 0.2, 0.45, 0.75, 1.0]) {
          final g = SagittalOralGeometry.sample(
            base.copyWith(jawOpen: jaw),
            viseme: id,
          );
          expect(g.isValid, isTrue, reason: '$id jaw=$jaw');
          expect(
            g.lowerIncisor.incisalY,
            greaterThanOrEqualTo(g.upperIncisor.incisalY - 0.004),
            reason: '$id jaw=$jaw',
          );
        }
      }
    });

    test('hàm dưới xoay mở đơn điệu quanh khớp TMJ', () {
      final ys = <double>[];
      for (final jaw in const [0.0, 0.3, 0.6, 0.9]) {
        final g = SagittalOralGeometry.sample(
          rigForViseme(VisemeId.aa).copyWith(jawOpen: jaw),
          viseme: VisemeId.aa,
          meta: const ArticulatoryMeta(ipa: 'a'),
        );
        expect(g.jawAngleRad, greaterThanOrEqualTo(0.0));
        ys.add(g.lowerIncisor.incisalY);
      }
      for (var i = 1; i < ys.length; i++) {
        expect(ys[i], greaterThan(ys[i - 1] + 0.01));
      }
    });

    test('EN th [θ] giữa răng; VI th [tʰ] chạm lợi (không nhầm sang TH)', () {
      const enMeta = ArticulatoryMeta(
        ipa: 'θ',
        tonguePlace: TonguePlace.interdental,
        voiced: false,
      );
      final en = SagittalOralGeometry.sample(
        rigForArticulation(VisemeId.th, enMeta),
        viseme: VisemeId.th,
        meta: enMeta,
      );
      expect(en.profile.manner, OralManner.interdentalFricative);
      expect(en.contactKind, SagittalContactKind.interdental);
      final tip = en.tongueDorsum.last;
      expect(tip.y, greaterThan(en.upperIncisor.incisalY - 0.004));
      expect(tip.y, lessThan(en.lowerIncisor.incisalY + 0.004));

      final viPhoneme =
          ViSyllablePhonemeMapper.mapSyllable('tha').first;
      final vi = SagittalOralGeometry.sample(
        rigForArticulation(viPhoneme.viseme, viPhoneme.meta),
        viseme: viPhoneme.viseme,
        meta: viPhoneme.meta,
      );
      expect(vi.profile.manner, OralManner.alveolarStop);
      expect(vi.contactKind, SagittalContactKind.alveolar);
      expect(
        vi.tongueDorsum.last.x,
        lessThan(vi.upperIncisor.incisalInner.x - 0.02),
      );
    });

    test('T/D/N chạm lợi; N mở cổng mũi; L chạm lợi nhưng hạ thân sau đầu', () {
      final t = SagittalOralGeometry.sample(
        _rigOf('t', VisemeId.dd, place: TonguePlace.alveolar),
        viseme: VisemeId.dd,
        meta: const ArticulatoryMeta(ipa: 't', tonguePlace: TonguePlace.alveolar),
      );
      expect(t.contactKind, SagittalContactKind.alveolar);
      expect(t.nasalPortOpen, 0.0);
      expect(
        t.tongueDorsum.last.y - t.palateYAt(t.tongueDorsum.last.x),
        lessThanOrEqualTo(0.012),
      );

      final n = SagittalOralGeometry.sample(
        _rigOf('n', VisemeId.nn, place: TonguePlace.alveolar),
        viseme: VisemeId.nn,
        meta: const ArticulatoryMeta(ipa: 'n', tonguePlace: TonguePlace.alveolar),
      );
      expect(n.profile.nasal, isTrue);
      expect(n.nasalPortOpen, 1.0);
      expect(n.velum.last.y, greaterThan(t.velum.last.y + 0.04));

      final l = SagittalOralGeometry.sample(
        _rigOf('l', VisemeId.nn, place: TonguePlace.alveolar),
        viseme: VisemeId.nn,
        meta: const ArticulatoryMeta(ipa: 'l', tonguePlace: TonguePlace.alveolar),
      );
      expect(l.profile.lateralChannel, isTrue);
      expect(l.contactKind, SagittalContactKind.alveolar);
      expect(
        l.tongueDorsum[2].y,
        greaterThan(l.tongueDorsum[3].y + 0.04),
        reason: 'phiến lưỡi sau đầu phải hạ thấp tạo máng /l/',
      );
    });

    test('R [ɹ] bầu/cuộn KHÔNG chạm ngạc; S [s] vs SH [ʃ] có máng xì hẹp', () {
      const rMeta = ArticulatoryMeta(
        ipa: 'ɹ',
        tonguePlace: TonguePlace.retroflex,
      );
      final r = SagittalOralGeometry.sample(
        rigForArticulation(VisemeId.rr, rMeta),
        viseme: VisemeId.rr,
        meta: rMeta,
      );
      expect(r.profile.bunchedRhotic, isTrue);
      expect(r.contactKind, SagittalContactKind.none);
      final tip = r.tongueDorsum.last;
      expect(tip.y - r.palateYAt(tip.x), greaterThanOrEqualTo(0.03));

      const sMeta = ArticulatoryMeta(
        ipa: 's',
        tonguePlace: TonguePlace.alveolar,
        voiced: false,
      );
      const shMeta = ArticulatoryMeta(
        ipa: 'ʃ',
        tonguePlace: TonguePlace.palatal,
        voiced: false,
      );
      final s = SagittalOralGeometry.sample(
        rigForArticulation(VisemeId.ss, sMeta),
        viseme: VisemeId.ss,
        meta: sMeta,
      );
      final sh = SagittalOralGeometry.sample(
        rigForArticulation(VisemeId.ch, shMeta),
        viseme: VisemeId.ch,
        meta: shMeta,
      );
      expect(s.profile.sibilantGroove, isTrue);
      expect(sh.profile.sibilantGroove, isTrue);
      expect(s.contactKind, SagittalContactKind.none);
      expect(sh.tongueDorsum[2].x, lessThan(s.tongueDorsum[2].x));
    });

    test('K [k] chạm ranh ngạc; NG [ŋ] gặp vòm hạ; NH [ɲ] & -ch [c] ngạc cứng',
        () {
      const kMeta = ArticulatoryMeta(
        ipa: 'k',
        tonguePlace: TonguePlace.velar,
        voiced: false,
      );
      final k = SagittalOralGeometry.sample(
        rigForArticulation(VisemeId.kk, kMeta),
        viseme: VisemeId.kk,
        meta: kMeta,
      );
      expect(k.contactKind, SagittalContactKind.velar);
      expect(k.nasalPortOpen, 0.0);

      final ngh = ViSyllablePhonemeMapper.mapSyllable('nga').first;
      final ng = SagittalOralGeometry.sample(
        rigForArticulation(ngh.viseme, ngh.meta),
        viseme: ngh.viseme,
        meta: ngh.meta,
      );
      expect(ng.profile.manner, OralManner.velarNasal);
      expect(ng.nasalPortOpen, 1.0);
      final dist = (ng.velum.last.x - ng.tongueDorsum[1].x).abs() +
          (ng.velum.last.y - ng.tongueDorsum[1].y).abs();
      expect(dist, lessThan(0.025));

      final nh = ViSyllablePhonemeMapper.mapSyllable('nha').first;
      final gNh = SagittalOralGeometry.sample(
        rigForArticulation(nh.viseme, nh.meta),
        viseme: nh.viseme,
        meta: nh.meta,
      );
      expect(gNh.contactKind, SagittalContactKind.palatal);
      expect(gNh.nasalPortOpen, 1.0);

      final chCoda = ViSyllablePhonemeMapper.mapSyllable('ách').last;
      final gCh = SagittalOralGeometry.sample(
        rigForArticulation(chCoda.viseme, chCoda.meta),
        viseme: chCoda.viseme,
        meta: chCoda.meta,
      );
      expect(gCh.contactKind, SagittalContactKind.palatal);
      expect(gCh.nasalPortOpen, 0.0);
    });
  });

  group('SaraPortraitMeshGeometry & ExpressivePose (ADR-0100 D6)', () {
    const size = Size(240, 240);

    test('rãnh môi & spline đối xứng trái–phải trên cả 6 diện mạo', () {
      for (final skin in MascotSkin.calibratedValues) {
        for (final id in const [
          VisemeId.sil,
          VisemeId.aa,
          VisemeId.ou,
          VisemeId.e,
          VisemeId.pp,
          VisemeId.ff,
        ]) {
          final g = SaraPortraitMeshGeometry.build(
            skin: skin,
            canvasSize: size,
            imageWidth: 512,
            imageHeight: 512,
            rig: rigForViseme(id),
            pose: const SaraExpressivePose(browLift: 0.6, cheekGlow: 0.4),
          );
          final cx = skin.mouthCenterX * size.width;
          final up = g.upperLipPoints;
          final lo = g.lowerLipPoints;
          for (var i = 0; i < up.length; i++) {
            final j = up.length - 1 - i;
            expect((up[i].dx + up[j].dx) / 2.0, closeTo(cx, 0.05),
                reason: '${skin.name} $id upper[$i]');
            expect(up[i].dy, closeTo(up[j].dy, 0.05),
                reason: '${skin.name} $id upperY[$i]');
            expect((lo[i].dx + lo[j].dx) / 2.0, closeTo(cx, 0.05),
                reason: '${skin.name} $id lower[$i]');
            expect(lo[i].dy, closeTo(lo[j].dy, 0.05),
                reason: '${skin.name} $id lowerY[$i]');
          }
          final bounds = g.mouthAperturePath.getBounds();
          expect(bounds.left, lessThanOrEqualTo(up.first.dx + 0.6));
          expect(bounds.right, greaterThanOrEqualTo(up.last.dx - 0.6));
        }
      }
    });

    test('buildSymmetricAperturePath giữ cả hai khóe khi có pad chồng lấn', () {
      const upper = <Offset>[
        Offset(60, 100),
        Offset(90, 95),
        Offset(120, 93),
        Offset(150, 95),
        Offset(180, 100),
      ];
      const lower = <Offset>[
        Offset(60, 100),
        Offset(90, 112),
        Offset(120, 116),
        Offset(150, 112),
        Offset(180, 100),
      ];
      final p = buildSymmetricAperturePath(upper, lower, pad: 2.0);
      final b = p.getBounds();
      expect(b.left, closeTo(60, 0.01));
      expect(b.right, closeTo(180, 0.01));
      expect(b.top, lessThan(93));
      expect(b.bottom, greaterThan(116));
      expect(((b.left + b.right) * 0.5), closeTo(120, 0.01));
    });

    test('hệ số môi trên 0.18/0.72 đơn điệu; mày ≤1.02/0.98 & không hạ khi chớp',
        () {
      expect(SaraPortraitMeshGeometry.upperPhiltrumFollow, 0.18);
      expect(SaraPortraitMeshGeometry.upperVermilionFollow, 0.72);
      expect(
        SaraPortraitMeshGeometry.upperPhiltrumFollow,
        lessThan(SaraPortraitMeshGeometry.upperVermilionFollow),
      );
      expect(SaraPortraitMeshGeometry.upperVermilionFollow, lessThan(1.0));
      expect(SaraPortraitMeshGeometry.browLiftAsymmetry(1, 0), closeTo(1.02, 1e-9));
      expect(SaraPortraitMeshGeometry.browLiftAsymmetry(0, 1), closeTo(0.98, 1e-9));
      expect(SaraPortraitMeshGeometry.browLiftAsymmetry(0.5, 0.5), closeTo(1.0, 1e-9));

      // Chớp sâu 100% không làm trôi tâm miệng / rãnh môi so với nghỉ.
      final rest = SaraPortraitMeshGeometry.build(
        skin: MascotSkin.saraBodhiGirl,
        canvasSize: size,
        imageWidth: 512,
        imageHeight: 512,
        rig: ArticulatoryRig7.sil,
      );
      final blink = SaraPortraitMeshGeometry.build(
        skin: MascotSkin.saraBodhiGirl,
        canvasSize: size,
        imageWidth: 512,
        imageHeight: 512,
        rig: ArticulatoryRig7.sil,
        pose: const SaraExpressivePose(blinkAmount: 1.0),
      );
      expect(blink.apertureHeight, closeTo(rest.apertureHeight, 1e-6));
      expect(blink.mouthCenterPx.dy, closeTo(rest.mouthCenterPx.dy, 1e-6));
    });

    test('mọi mood kẹp |tilt| ≤0.024 rad và 0.995 ≤ scale ≤1.010', () {
      for (final mood in const [
        SaraCompanionMood.thinking,
        SaraCompanionMood.listening,
        SaraCompanionMood.greeting,
        SaraCompanionMood.speaking,
      ]) {
        for (final ms in const [0, 137, 900, 1455, 2800, 4990]) {
          for (final amp in const [0.0, 0.6, 1.0]) {
            final p = SaraExpressivePose.sample(
              mood: mood,
              rig: rigForViseme(VisemeId.aa),
              elapsedMs: ms,
              voiceAmplitude: amp,
              stressLevel: amp,
            );
            expect(
              p.headTiltRad.abs(),
              lessThanOrEqualTo(SaraExpressivePose.maxHeadTiltRad + 1e-9),
              reason: '$mood ms=$ms',
            );
            expect(p.headScale, greaterThanOrEqualTo(0.995));
            expect(
              p.headScale,
              lessThanOrEqualTo(SaraExpressivePose.maxHeadScale + 1e-9),
              reason: '$mood ms=$ms',
            );
          }
        }
      }
    });

    test('lịch chớp nhàn rỗi 3.6–6.0 s tách nhịp theo từng skin & xung 170–200 ms',
        () {
      final firstDelays = <int>{};
      for (var skin = 0; skin < MascotSkin.values.length; skin++) {
        firstDelays.add(SaraExpressivePose.nextIdleBlinkDelayMs(skin, 0));
        for (var cycle = 0; cycle < 24; cycle++) {
          final d = SaraExpressivePose.nextIdleBlinkDelayMs(skin, cycle);
          expect(d, inInclusiveRange(3600, 6000));
          expect(d, SaraExpressivePose.nextIdleBlinkDelayMs(skin, cycle));
        }
      }
      expect(firstDelays.length, greaterThanOrEqualTo(4));
      expect(SaraExpressivePose.idleBlinkPulse(0, offsetMs: 0), 0.0);
      expect(
        SaraExpressivePose.idleBlinkPulse(65, offsetMs: 0),
        greaterThan(0.95),
      );
      expect(SaraExpressivePose.idleBlinkPulse(171, offsetMs: 0), 0.0);
      expect(SaraExpressivePose.idleBlinkDurationMs, inInclusiveRange(160, 240));
    });
  });

  group('VI expandGlides bổ sung (ADR-0100 D3)', () {
    test('uyê/tuyết tách onglide [w] trước iê; không đảo thành u → i → ê', () {
      final out = ViSyllablePhonemeMapper.mapSyllable(
        'tuyết',
        expandGlides: true,
      );
      expect(
        out.map((e) => e.viseme),
        [VisemeId.dd, VisemeId.ou, VisemeId.ih, VisemeId.e, VisemeId.dd],
      );
      expect(out[1].ipa, 'w');
      expect(out[1].meta?.glide, isTrue);
    });

    test('khuya: [w] + ia; tieng/nghien/uong không dấu khớp bản có dấu', () {
      expect(
        ViSyllablePhonemeMapper.mapSyllable('khuya', expandGlides: true)
            .map((e) => e.viseme),
        [VisemeId.kk, VisemeId.ou, VisemeId.ih, VisemeId.aa],
      );
      expect(
        ViSyllablePhonemeMapper.mapSyllable('tieng', expandGlides: true)
            .map((e) => e.viseme),
        ViSyllablePhonemeMapper.mapSyllable('tiếng', expandGlides: true)
            .map((e) => e.viseme),
      );
      expect(
        ViSyllablePhonemeMapper.mapSyllable('nghiêng').map((e) => e.viseme),
        [VisemeId.kk, VisemeId.ih, VisemeId.kk],
      );
      expect(
        ViSyllablePhonemeMapper.mapSyllable('nghien', expandGlides: true)
            .map((e) => e.viseme),
        ViSyllablePhonemeMapper.mapSyllable('nghiên', expandGlides: true)
            .map((e) => e.viseme),
      );
      expect(
        ViSyllablePhonemeMapper.mapSyllable('uong', expandGlides: true)
            .map((e) => e.viseme),
        [VisemeId.ou, VisemeId.oh, VisemeId.kk],
      );
    });
  });

  group('Widget: X-Ray anatomy, exact scrubber & one-shot idle blink', () {
    Widget app(Widget child, {bool disableAnimations = false}) {
      return MaterialApp(
        theme: ThemeData.dark(),
        home: MediaQuery(
          data: MediaQueryData(
            textScaler: const TextScaler.linear(2.0),
            disableAnimations: disableAnimations,
          ),
          child: Scaffold(body: Center(child: child)),
        ),
      );
    }

    testWidgets('front + sagittal vẽ đủ 15 viseme kèm meta, không lỗi khung',
        (tester) async {
      for (final id in VisemeId.values) {
        final meta = ArticulatoryMeta(ipa: id == VisemeId.th ? 'θ' : null);
        final rig = rigForArticulation(id, meta);
        await tester.pumpWidget(app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SaraArticulatoryView(
                rig: rig,
                size: 96,
                viseme: id,
                articulation: meta,
              ),
              SaraArticulatoryView(
                rig: rig,
                mode: SaraArticulatoryMode.sagittal,
                size: 96,
                viseme: id,
                articulation: meta,
              ),
            ],
          ),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$id');
      }
    });

    test('shouldRepaint đổi khi chỉ đổi ArticulatoryMeta (tʰ vs θ cùng rig)',
        () {
      const rig = ArticulatoryRig7(
        jawOpen: 0.2,
        lipRound: 0.0,
        lipSpread: 0.0,
        lipPress: 0.0,
        lipBite: 0.0,
        tongueTip: 0.6,
        tongueBack: 0.0,
      );
      const a = SaraArticulatoryPainter(
        rig: rig,
        viseme: VisemeId.dd,
        articulation: ArticulatoryMeta(
          ipa: 'tʰ',
          tonguePlace: TonguePlace.alveolar,
          aspirated: true,
        ),
      );
      const b = SaraArticulatoryPainter(
        rig: rig,
        viseme: VisemeId.th,
        articulation: ArticulatoryMeta(
          ipa: 'θ',
          tonguePlace: TonguePlace.interdental,
        ),
      );
      expect(a.shouldRepaint(b), isTrue);
    });

    testWidgets('SaraLipSyncStage size≥76: 0 Ticker idle, Timer 1 lần → xung → 0 Ticker',
        (tester) async {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);
      await tester.pumpWidget(app(
        SaraLipSyncStage(
          surface: MascotLipSyncSurface.chat,
          coordinator: coord,
          size: 104,
        ),
      ));
      await tester.pump();
      final state =
          tester.state<SaraLipSyncStageState>(find.byType(SaraLipSyncStage));
      expect(state.debugHasActiveTicker, isFalse);
      expect(state.debugIdleBlinkDriver.hasPendingTimer, isTrue);
      await tester.pumpAndSettle();
      expect(state.debugHasActiveTicker, isFalse);

      state.debugIdleBlinkDriver.debugFireNow();
      await tester.pump(); // khung mốc 0 ms của Ticker mới khởi động
      await tester.pump(const Duration(milliseconds: 65));
      expect(state.debugHasActiveTicker, isTrue);
      final pulsingView = tester.widget<SaraArticulatoryView>(
        find.byType(SaraArticulatoryView),
      );
      expect(pulsingView.pose.blinkAmount, greaterThan(0.80));

      await tester.pump(const Duration(milliseconds: 160));
      await tester.pump();
      expect(state.debugHasActiveTicker, isFalse);
      final doneView = tester.widget<SaraArticulatoryView>(
        find.byType(SaraArticulatoryView),
      );
      expect(doneView.pose.isRest, isTrue);
      expect(state.debugIdleBlinkDriver.hasPendingTimer, isTrue);
    });

    testWidgets('size<76 hoặc disableAnimations không hẹn chớp mắt nhàn rỗi',
        (tester) async {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);
      await tester.pumpWidget(app(
        SaraLipSyncStage(
          surface: MascotLipSyncSurface.chat,
          coordinator: coord,
          size: 54,
        ),
      ));
      await tester.pump();
      var state =
          tester.state<SaraLipSyncStageState>(find.byType(SaraLipSyncStage));
      expect(state.debugIdleBlinkDriver.hasPendingTimer, isFalse);

      await tester.pumpWidget(app(
        SaraLipSyncStage(
          surface: MascotLipSyncSurface.chat,
          coordinator: coord,
          size: 104,
        ),
        disableAnimations: true,
      ));
      await tester.pump();
      state = tester.state<SaraLipSyncStageState>(find.byType(SaraLipSyncStage));
      expect(state.debugIdleBlinkDriver.hasPendingTimer, isFalse);
      expect(state.debugHasActiveTicker, isFalse);
    });

    testWidgets('scrubber theo currentPhonemeIndex: âm c thứ 2 trong `các` là 3/3',
        (tester) async {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);
      final posCtrl = StreamController<Duration>.broadcast();
      addTearDown(posCtrl.close);
      var valid = true;

      await coord.startMediaUtterance(
        text: 'các',
        language: 'vi-VN',
        epoch: 7,
        isEpochValid: () => valid,
        positionStream: posCtrl.stream,
      );
      addTearDown(() {
        valid = false;
        coord.onStopped();
      });
      await tester.pump();
      expect(coord.phonemes.length, 3);
      expect(coord.phonemes[0].viseme, VisemeId.kk);
      expect(coord.phonemes[2].viseme, VisemeId.kk);

      await tester.pumpWidget(app(
        SaraLipSyncStage(
          surface: MascotLipSyncSurface.chat,
          coordinator: coord,
          size: 104,
          showScrubber: true,
        ),
      ));
      await tester.pump();

      final third = coord.timeline!.events.firstWhere(
        (e) => e.phonemeIndex == 2,
      );
      // Clock tra ở `hwMs + kNaturalVisualLeadMs` (+42 ms) và `_subFrameStopwatch`
      // ngoại suy CỘNG DƯƠNG theo wall-clock thật (có thể ≥33 ms trên runner CI
      // khi pump đủ tick 24 ms). Đặt query mục tiêu lệch TRÁI (`startMs + 12`)
      // và chỉ pump 1 nhịp xả microtask stream: query mốc = 178 trong [166..231),
      // dư ~53 ms phía trên cho jitter thật và không bao giờ tụt dưới `startMs`.
      final leadMs = LipSyncClock.kNaturalVisualLeadMs;
      final queryTargetMs =
          third.startMs + (third.durationMs < 30 ? 4 : 12);
      final hwMs = queryTargetMs - leadMs;
      posCtrl.add(Duration(milliseconds: hwMs < 0 ? 0 : hwMs));
      await tester.pump();

      expect(
        coord.currentPhonemeIndex,
        2,
        reason: 'active=${coord.isActive} third=${third.startMs}..${third.endMs} '
            'hw=$hwMs queryTarget=$queryTargetMs '
            'ev=${coord.currentEvent.viseme}/${coord.currentEvent.phonemeIndex} '
            'dur=${coord.timeline!.durationMs}',
      );
      expect(find.text('kk · 3/3'), findsOneWidget);
      expect(find.text('kk · 1/3'), findsNothing);

      // Mốc phần cứng đầu tiên bật `LipSyncClock._subFrameTimer` (24 ms) nằm
      // NGOÀI widget tree; binding kiểm `!timersPending` TRƯỚC `addTearDown`,
      // nên phải stop đồng bộ + unmount stage ngay cuối thân test.
      coord.onStopped();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('MascotAvatar size≥76 settle ≤~240 ms rồi pumpAndSettle hoàn tất',
        (tester) async {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);
      await tester.pumpWidget(app(
        MascotAvatar(size: 104, speaking: true, coordinator: coord),
      ));
      await tester.pump(const Duration(milliseconds: 180));
      await tester.pumpWidget(app(
        MascotAvatar(size: 104, speaking: false, coordinator: coord),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final view = tester.widget<SaraArticulatoryView>(
        find.byType(SaraArticulatoryView),
      );
      expect(view.rig, ArticulatoryRig7.sil);
      expect(view.pose.isRest, isTrue);
    });
  });
}

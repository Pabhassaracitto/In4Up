// test/mascot/lipsync/sara_portrait_mesh_test.dart
//
// ADR-0093 — Kiểm thử đơn vị & widget cho:
//   1. Bộ mốc giải phẫu chân dung 512×512 của cả 5 `MascotSkin`.
//   2. Lưới tách rãnh miệng 2.5D kiểu Live2D (`SaraPortraitMeshGeometry`):
//      - Trạng thái nghỉ (`sil`): khe môi khít tuyệt đối `0.0 px`, bề rộng đúng
//        tỷ lệ miệng thật của từng nhân vật.
//      - Nguyên âm mở (`aa`), chu môi (`ou`), bè môi (`e`), mím môi (`pp`).
//   3. Bộ đồng cấu âm mượt liên tục `C^1` (`coarticulateTimelineRig`), cổng năng
//      lượng âm học `.wav` RMS 20 ms và lò xo độc lập tần số quét
//      (`smoothArticulatoryRigDt`).
//   4. Kết xuất widget `SaraArticulatoryView` + `SaraArticulatoryPainter` với
//      ảnh GPU thật (`ui.Image` + `ui.Vertices`) qua cả 4 diện mạo và 15 viseme,
//      đảm bảo `Image.asset` tự tắt `Opacity(0.0)` khi lưới GPU hoạt động để
//      không bị bóng ma cằm tĩnh phía sau mà vẫn giữ nguyên cây widget.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';
import 'package:in4up/features/mascot/mascot_skin_preference.dart';

ui.Image _createTestPortraitImage({int size = 64}) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
    Paint()..color = const Color(0xFFE8B49A),
  );
  final picture = recorder.endRecording();
  final img = picture.toImageSync(size, size);
  picture.dispose();
  return img;
}

Uint8List _makePcm16Wav({
  int sampleRate = 16000,
  required List<int> samples,
}) {
  final dataBytes = samples.length * 2;
  final total = 44 + dataBytes;
  final bd = ByteData(total);
  void writeAscii(int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      bd.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  writeAscii(0, 'RIFF');
  bd.setUint32(4, total - 8, Endian.little);
  writeAscii(8, 'WAVE');
  writeAscii(12, 'fmt ');
  bd.setUint32(16, 16, Endian.little);
  bd.setUint16(20, 1, Endian.little);
  bd.setUint16(22, 1, Endian.little);
  bd.setUint32(24, sampleRate, Endian.little);
  bd.setUint32(28, sampleRate * 2, Endian.little);
  bd.setUint16(32, 2, Endian.little);
  bd.setUint16(34, 16, Endian.little);
  writeAscii(36, 'data');
  bd.setUint32(40, dataBytes, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    bd.setInt16(44 + i * 2, samples[i].clamp(-32768, 32767), Endian.little);
  }
  return bd.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    MascotPortraitImageCache.instance.debugClearForTest();
  });

  test('experimental preview rigs generate finite mesh for every viseme', () {
    final previews = MascotSkin.values.where((skin) => skin.hasExperimentalRig);
    expect(previews.length, 13);
    for (final skin in previews) {
      for (final viseme in VisemeId.values) {
        final mesh = SaraPortraitMeshGeometry.build(
          skin: skin,
          canvasSize: const Size(240, 240),
          imageWidth: 512,
          imageHeight: 512,
          rig: rigForViseme(viseme),
        );
        expect(mesh.positions.every((point) => point.dx.isFinite && point.dy.isFinite), isTrue,
            reason: '${skin.name} $viseme');
        mesh.vertices.dispose();
      }
    }
  });

  group('MascotSkin — chuẩn giải phẫu khuôn mặt 512×512 (ADR-0093)', () {
    test(
        'cả 5 diện mạo có mốc miệng – mũi – cằm nhất quán và đúng thứ tự sinh học',
        () {
      for (final skin in MascotSkin.calibratedValues) {
        expect(skin.mouthLeftX, greaterThan(0.35), reason: skin.name);
        expect(skin.mouthRightX, lessThan(0.65), reason: skin.name);
        expect(skin.realMouthWidthRatio, inInclusiveRange(0.10, 0.25),
            reason: skin.name);
        expect(skin.mouthCenterX, closeTo(0.50, 0.02), reason: skin.name);
        expect(skin.noseLockY, lessThan(skin.mouthCenterY), reason: skin.name);
        expect(skin.mouthCenterY, lessThan(skin.chinBottomY),
            reason: skin.name);
        expect(skin.chinBottomY, lessThan(skin.jawBottomLockY),
            reason: skin.name);
        expect(skin.jawBottomLockY, lessThanOrEqualTo(1.0), reason: skin.name);
      }

      // Human/fish busts and the restored, larger lotus head have different UVs.
      expect(MascotSkin.originLotusBoy.mouthCenterY, inInclusiveRange(.69, .72));
      for (final skin in [MascotSkin.saraBodhiGirl,
          MascotSkin.mittaBodhiBoy, MascotSkin.in4upSignature]) {
        expect(skin.mouthCenterY, inInclusiveRange(.57, .61));
      }
      expect(MascotSkin.legacyLotusJade.mouthCenterY, closeTo(.6795, .0001));
      expect(MascotSkin.legacyLotusWater.mouthCenterY, closeTo(.6289, .0001));
    });
  });

  group('SaraPortraitMeshGeometry — lưới tách rãnh miệng 2.5D kiểu Live2D', () {
    const canvasSize = Size(288, 288);

    test(
        'trạng thái nghỉ (sil) khép khít 0.0 px và đúng bề rộng miệng thật cho cả 4 skin',
        () {
      for (final skin in MascotSkin.calibratedValues) {
        final mesh = SaraPortraitMeshGeometry.build(
          skin: skin,
          canvasSize: canvasSize,
          imageWidth: 512,
          imageHeight: 512,
          rig: ArticulatoryRig7.sil,
          pose: SaraExpressivePose.rest,
        );

        expect(mesh.apertureHeight, closeTo(0.0, 1e-5), reason: skin.name);
        expect(
          mesh.mouthWidthPx,
          closeTo(canvasSize.width * skin.realMouthWidthRatio, 0.05),
          reason: skin.name,
        );
        expect(mesh.upperLipPoints.length, equals(mesh.lowerLipPoints.length));
        for (var i = 0; i < mesh.upperLipPoints.length; i++) {
          expect(
            (mesh.upperLipPoints[i] - mesh.lowerLipPoints[i]).distance,
            lessThan(1e-4),
            reason: '${skin.name} điểm rãnh $i phải khít tuyệt đối khi sil',
          );
        }
      }
    });

    test(
        'nguyên âm mở (aa), chu môi (ou), bè môi (e) và mím môi (pp) biến dạng chuẩn sinh học',
        () {
      for (final skin in MascotSkin.calibratedValues) {
        final rest = SaraPortraitMeshGeometry.build(
          skin: skin,
          canvasSize: canvasSize,
          imageWidth: 512,
          imageHeight: 512,
          rig: ArticulatoryRig7.sil,
        );
        final openAa = SaraPortraitMeshGeometry.build(
          skin: skin,
          canvasSize: canvasSize,
          imageWidth: 512,
          imageHeight: 512,
          rig: rigForViseme(VisemeId.aa),
        );
        final roundOu = SaraPortraitMeshGeometry.build(
          skin: skin,
          canvasSize: canvasSize,
          imageWidth: 512,
          imageHeight: 512,
          rig: rigForViseme(VisemeId.ou),
        );
        final spreadE = SaraPortraitMeshGeometry.build(
          skin: skin,
          canvasSize: canvasSize,
          imageWidth: 512,
          imageHeight: 512,
          rig: rigForViseme(VisemeId.e),
        );
        final pressPp = SaraPortraitMeshGeometry.build(
          skin: skin,
          canvasSize: canvasSize,
          imageWidth: 512,
          imageHeight: 512,
          rig: rigForViseme(VisemeId.pp),
        );

        // 1. Nguyên âm 'aa' mở khoang miệng đúng tỷ lệ miệng thật, môi dưới & cằm hạ nhiều hơn môi trên nhấc.
        expect(
          openAa.apertureHeight,
          greaterThan(rest.mouthWidthPx * 0.28),
          reason: '${skin.name} aa phải mở tương xứng bề rộng miệng thật',
        );
        final mid = rest.upperLipPoints.length ~/ 2;
        final upperLift =
            rest.upperLipPoints[mid].dy - openAa.upperLipPoints[mid].dy;
        final lowerDrop =
            openAa.lowerLipPoints[mid].dy - rest.lowerLipPoints[mid].dy;
        expect(upperLift, greaterThan(0.0), reason: skin.name);
        expect(lowerDrop, greaterThan(upperLift * 2.5),
            reason: '${skin.name} hàm dưới phải gánh phần lớn độ mở sinh học');

        // 2. Chu môi 'ou' co hẹp bề rộng miệng thật để tạo dáng mỏ tròn 3D.
        expect(
          roundOu.mouthWidthPx,
          lessThan(rest.mouthWidthPx * 0.82),
          reason: '${skin.name} ou phải chu tròn môi',
        );

        // 3. Bè môi 'e' kéo giãn khóe miệng rộng hơn trạng thái nghỉ.
        expect(
          spreadE.mouthWidthPx,
          greaterThan(rest.mouthWidthPx * 1.05),
          reason: '${skin.name} e phải căng rộng khóe miệng',
        );

        // 4. Phụ âm đôi môi 'pp' (/p, b, m/) mím khít khe môi.
        expect(pressPp.apertureHeight, closeTo(0.0, 0.05), reason: skin.name);

        // 5. Chu tròn 'ou' & bè khóe 'e/ih' TUYỆT ĐỐI không làm co bóp mái tóc,
        //    vành má ngoài (c <= 3, c >= 17) hay kéo méo tròng mắt (r <= 6).
        final spreadIh = SaraPortraitMeshGeometry.build(
          skin: skin,
          canvasSize: canvasSize,
          imageWidth: 512,
          imageHeight: 512,
          rig: rigForViseme(VisemeId.ih),
        );
        // Kiểm chứng cả điểm góc rãnh môi không kéo méo mắt: toàn bộ rãnh môi
        // vẫn nằm dưới hốc mắt an toàn.
        expect(
          roundOu.upperLipPoints.first.dy,
          greaterThan(canvasSize.height *
              (skin.eyeCenterY + skin.eyeHeightRatio * 0.50)),
          reason: '${skin.name} ou không được xâm phạm tròng mắt',
        );
        expect(
          spreadIh.mouthWidthPx,
          greaterThan(rest.mouthWidthPx * 1.12),
          reason: '${skin.name} ih phải bè khóe sang ngang rõ rệt',
        );
        expect(
          spreadIh.mouthWidthPx,
          lessThan(rest.mouthWidthPx * 1.24),
          reason: '${skin.name} ih căng khóe tự nhiên không méo má',
        );

        // Âm răng–môi 'ff' (/f, v/) mở khe hẹp vừa đủ để rìa răng cửa trên chạm nhẹ
        // môi dưới mà không hở răng quá nhiều hay hếch môi trên.
        final biteFf = SaraPortraitMeshGeometry.build(
          skin: skin,
          canvasSize: canvasSize,
          imageWidth: 512,
          imageHeight: 512,
          rig: rigForViseme(VisemeId.ff),
        );
        expect(
          biteFf.apertureHeight,
          greaterThan(rest.mouthWidthPx * 0.04),
          reason:
              '${skin.name} ff phải mở khe hẹp cho rìa răng trên chạm môi dưới',
        );
        expect(
          biteFf.apertureHeight,
          lessThan(rest.mouthWidthPx * 0.14),
          reason: '${skin.name} ff giữ độ mở tự nhiên không hở răng quá mức',
        );

        // 6. Hàng r = 0..6 (tóc mái, trán, lông mày, mắt, sống mũi) giữ CỨNG 100%
        //    không nhúc nhích dù nhướng mày, chớp mắt hay mở hàm / chu tròn / bè khóe.
        final expressiveAa = SaraPortraitMeshGeometry.build(
          skin: skin,
          canvasSize: canvasSize,
          imageWidth: 512,
          imageHeight: 512,
          rig: rigForViseme(VisemeId.aa),
          pose: const SaraExpressivePose(
            blinkAmount: 1.0,
            browLift: 1.0,
            cheekGlow: 1.0,
          ),
        );
        // 7 hàng đầu (r = 0..6), mỗi hàng 21 cột = 147 đỉnh đầu tiên đứng yên tuyệt đối.
        for (var vIdx = 0; vIdx < 7 * 21; vIdx++) {
          expect(
            (expressiveAa.positions[vIdx] - rest.positions[vIdx]).distance,
            lessThan(1e-6),
            reason:
                '${skin.name} đỉnh vùng đầu/mái/mày #$vIdx phải cố định tuyệt đối',
          );
        }
      }
    });
  });

  group('coarticulateTimelineRig & smoothArticulatoryRigDt (ADR-0093)', () {
    test(
        'nội suy Hermite C^1 liền mạch qua ranh giới âm vị, giữ nguyên đỉnh nguyên âm & phụ âm mím',
        () {
      const timeline = VisemeTimeline(
        locale: 'vi',
        audioId: 'coart-test',
        durationMs: 360,
        provenance: LipSyncProvenance.pcmAnchored,
        events: [
          VisemeEvent(startMs: 0, endMs: 120, viseme: VisemeId.aa),
          VisemeEvent(startMs: 120, endMs: 220, viseme: VisemeId.pp),
          VisemeEvent(startMs: 220, endMs: 360, viseme: VisemeId.ou),
        ],
      );

      // Giữa nguyên âm 'aa' đạt độ mở hàm đầy đặn.
      final midAa = coarticulateTimelineRig(timeline: timeline, queryMs: 60);
      expect(midAa.jawOpen, greaterThan(0.80));

      // Qua ranh giới t = 120 ms (aa → pp), đường cong liên tục không nhảy giật cục.
      final beforeBoundary =
          coarticulateTimelineRig(timeline: timeline, queryMs: 119);
      final afterBoundary =
          coarticulateTimelineRig(timeline: timeline, queryMs: 121);
      expect(
        (beforeBoundary.jawOpen - afterBoundary.jawOpen).abs(),
        lessThan(0.08),
      );

      // Tâm phụ âm 'pp' giữ độ mím môi sắc nét.
      final midPp = coarticulateTimelineRig(timeline: timeline, queryMs: 170);
      expect(midPp.lipPress, closeTo(rigForViseme(VisemeId.pp).lipPress, 0.02));
      expect(midPp.jawOpen, closeTo(rigForViseme(VisemeId.pp).jawOpen, 0.02));

      // Tâm nguyên âm 'ou' đạt độ chu môi tròn đầy.
      final midOu = coarticulateTimelineRig(timeline: timeline, queryMs: 290);
      expect(midOu.lipRound, greaterThan(0.85));
    });

    test(
        'cổng năng lượng âm học .wav tự khép hàm ở quãng lặng và nhấn mở khi giọng vang',
        () {
      const timeline = VisemeTimeline(
        locale: 'en-US',
        audioId: 'energy-test',
        durationMs: 200,
        provenance: LipSyncProvenance.pcmAnchored,
        events: [
          VisemeEvent(startMs: 0, endMs: 200, viseme: VisemeId.aa),
        ],
      );

      final silentWindow = coarticulateTimelineRig(
        timeline: timeline,
        queryMs: 100,
        acousticEnergy: 0.0,
      );
      final stressedWindow = coarticulateTimelineRig(
        timeline: timeline,
        queryMs: 100,
        acousticEnergy: 0.95,
      );
      expect(silentWindow.jawOpen, lessThan(0.16));
      expect(stressedWindow.jawOpen, greaterThan(0.85));
    });

    test(
        'smoothArticulatoryRigDt bất biến tốc độ giữa 60 FPS (16 ms) và 120 FPS (2 × 8 ms)',
        () {
      final target = rigForViseme(VisemeId.aa);
      final oneStep16 =
          smoothArticulatoryRigDt(ArticulatoryRig7.sil, target, 0.016);
      final halfStep8 =
          smoothArticulatoryRigDt(ArticulatoryRig7.sil, target, 0.008);
      final twoSteps8 = smoothArticulatoryRigDt(halfStep8, target, 0.008);

      expect(twoSteps8.jawOpen, closeTo(oneStep16.jawOpen, 0.005));
      expect(twoSteps8.lipSpread, closeTo(oneStep16.lipSpread, 0.005));
    });

    test(
        'TtsLipSyncCoordinator trích xuất phong bì RMS 20 ms từ file .wav thật',
        () async {
      final tmpDir = Directory.systemTemp.createTempSync('sara_wav_env_');
      addTearDown(() {
        if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
      });

      // 120 ms vang mạnh (1920 mẫu) + 120 ms im lặng tuyệt đối (1920 mẫu).
      final samples = <int>[
        ...List<int>.filled(1920, 22000),
        ...List<int>.filled(1920, 0),
      ];
      final wavFile = File('${tmpDir.path}/utterance.wav')
        ..writeAsBytesSync(_makePcm16Wav(sampleRate: 16000, samples: samples));

      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);
      final posCtrl = StreamController<Duration>.broadcast();
      addTearDown(posCtrl.close);

      await coord.startMediaUtterance(
        text: 'ba ma',
        language: 'vi',
        epoch: 1,
        isEpochValid: () => true,
        positionStream: posCtrl.stream,
        filePath: wavFile.path,
        mediaDurationMs: 240,
      );

      posCtrl.add(const Duration(milliseconds: 210));
      await Future<void>.delayed(Duration.zero);
      // Vùng lặng cuối file WAV được cổng âm học ghìm độ mở miệng sát 0.
      expect(coord.targetRig.jawOpen, lessThan(0.18));
    });
  });

  group(
      'SaraArticulatoryView — GPU Mesh + ẩn bóng cằm tĩnh + tương thích cây widget',
      () {
    testWidgets(
        'vẽ không lỗi qua cả 4 diện mạo và 15 viseme với ui.Image thật; ẩn Image tĩnh khi lưới GPU đang nói',
        (tester) async {
      final img = _createTestPortraitImage();
      addTearDown(img.dispose);

      for (final skin in MascotSkin.values.where((skin) => !skin.isStaticPreview)) {
        MascotPortraitImageCache.instance.debugSetImageForTest(skin, img);

        // 1. Khi nghỉ (sil + rest): Image tĩnh giữ Opacity = 1.0.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SaraArticulatoryView(
                rig: ArticulatoryRig7.sil,
                skinOverride: skin,
                size: 168,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byKey(ValueKey<String>(skin.id)), findsOneWidget);
        expect(find.byType(Image),
            findsNWidgets(skin.tailAssetPath == null ? 1 : 2));
        final restOpacity = tester.widget<Opacity>(
          find.byKey(const ValueKey<String>('sara-static-portrait-opacity')),
        );
        expect(restOpacity.opacity, 1.0, reason: '${skin.name} rest opacity');

        // 2. Khi nói qua toàn bộ 15 VisemeId: lưới GPU vẽ mướt, Opacity ảnh tĩnh = 0.0
        //    (không có bóng cằm đôi phía sau nhưng find.byType(Image) vẫn đạt).
        for (final viseme in VisemeId.values) {
          if (viseme == VisemeId.sil) continue;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SaraArticulatoryView(
                  rig: rigForViseme(viseme),
                  skinOverride: skin,
                  size: 168,
                  pose: SaraExpressivePose.sample(
                    mood: SaraCompanionMood.speaking,
                    rig: rigForViseme(viseme),
                    elapsedMs: 640,
                    voiceAmplitude: 0.7,
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull,
              reason: 'Lỗi vẽ ở ${skin.name} / ${viseme.name}');
          expect(find.byKey(ValueKey<String>(skin.id)), findsOneWidget);
          expect(find.byType(Image),
              findsNWidgets(skin.tailAssetPath == null ? 1 : 2));
          if (skin.tailAssetPath != null) {
            final tail = find.byKey(ValueKey('tail-${skin.id}'));
            expect(tail, findsOneWidget);
            expect(
                find.ancestor(
                    of: tail,
                    matching: find.byKey(
                      const ValueKey<String>('sara-static-portrait-opacity'),
                    )),
                findsNothing);
          }
          final speakOpacity = tester.widget<Opacity>(
            find.byKey(const ValueKey<String>('sara-static-portrait-opacity')),
          );
          expect(speakOpacity.opacity, 0.0,
              reason: '${skin.name} / ${viseme.name} phải ẩn ảnh nền tĩnh');
        }
      }
    });
  });
}

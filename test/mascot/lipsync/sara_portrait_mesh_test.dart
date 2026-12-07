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
//      ảnh GPU thật (`ui.Image` + `ui.Vertices`) qua cả 5 diện mạo và 15 viseme,
//      đảm bảo `Image.asset` tự tắt `Opacity(0.0)` khi lưới GPU hoạt động để
//      không bị bóng ma cằm tĩnh phía sau mà vẫn giữ nguyên cây widget.

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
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

  group('MascotSkin — chuẩn giải phẫu khuôn mặt 512×512 (ADR-0093)', () {
    test('cả 5 diện mạo có mốc miệng – mũi – cằm nhất quán và đúng thứ tự sinh học',
        () {
      for (final skin in MascotSkin.values) {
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

      // Sara & Kalyana có miệng rộng tự nhiên hơn Sunny Bodhi Sprout.
      expect(
        MascotSkin.saraBodhiGirl.realMouthWidthRatio,
        greaterThan(MascotSkin.sunnyBodhiSprout.realMouthWidthRatio * 1.5),
      );
      expect(
        MascotSkin.kalyanaLotusKid.realMouthWidthRatio,
        greaterThan(MascotSkin.sunnyBodhiSprout.realMouthWidthRatio * 1.6),
      );
    });
  });

  group('SaraPortraitMeshGeometry — lưới tách rãnh miệng 2.5D kiểu Live2D', () {
    const canvasSize = Size(288, 288);

    test('dịch khóe giảm mượt ngoài miệng, không kéo mép ảnh', () {
      for (final skin in MascotSkin.values) {
        final left = skin.mouthLeftX;
        final right = skin.mouthRightX;
        double weight(double u) =>
            SaraPortraitMeshGeometry.cornerDisplacementWeight(u, left, right);
        expect(weight((left + right) / 2), closeTo(0, 1e-10));
        for (final corner in [left, right]) {
          expect(weight(corner), closeTo(1, 1e-10), reason: skin.name);
        }
        for (final u in [left - 0.030, right + 0.030]) {
          expect(weight(u), inExclusiveRange(0, 1), reason: skin.name);
        }
        for (final u in [0.0, left - 0.072, right + 0.072, 1.0]) {
          expect(weight(u), closeTo(0, 1e-10), reason: skin.name);
        }

        final rest = SaraPortraitMeshGeometry.build(
          skin: skin, canvasSize: canvasSize, imageWidth: 512,
          imageHeight: 512, rig: ArticulatoryRig7.sil,
        );
        final open = SaraPortraitMeshGeometry.build(
          skin: skin, canvasSize: canvasSize, imageWidth: 512,
          imageHeight: 512, rig: rigForViseme(VisemeId.aa),
        );
        for (final i in [0, open.upperLipPoints.length - 1]) {
          expect(open.upperLipPoints[i].dy,
              greaterThan(rest.upperLipPoints[i].dy), reason: skin.name);
          expect((open.upperLipPoints[i] - open.lowerLipPoints[i]).distance,
              lessThan(1e-4), reason: skin.name);
        }
      }
    });

    test('mesh chỉ giữ dịch chuyển gốc ở mép ảnh và viền tới hai khóe', () {
      for (final skin in MascotSkin.values) {
        late Float32List restPositions;
        late Float32List openPositions;
        final rest = SaraPortraitMeshGeometry.build(
          skin: skin,
          canvasSize: canvasSize,
          imageWidth: 512,
          imageHeight: 512,
          rig: ArticulatoryRig7.sil,
          debugOnPositionsBuilt: (positions) => restPositions = positions,
        );
        final open = SaraPortraitMeshGeometry.build(
          skin: skin,
          canvasSize: canvasSize,
          imageWidth: 512,
          imageHeight: 512,
          rig: rigForViseme(VisemeId.aa),
          debugOnPositionsBuilt: (positions) => openPositions = positions,
        );
        const stride = SaraPortraitMeshGeometry.kCols + 1;
        for (final row in [7, 8, 9, 10]) {
          for (final col in [0, SaraPortraitMeshGeometry.kCols]) {
            final y = (row * stride + col) * 2 + 1;
            // Ngoài miệng dyCorner = 0, nhưng cornerRelaxNorm cũ vẫn có
            // một đuôi Gaussian rất nhỏ; kiểm tra đúng đuôi đó thay vì giả
            // định mép ảnh đứng tuyệt đối giữa hai viseme.
            final u = col == 0 ? 0.0 : 1.0;
            final width = skin.realMouthWidthRatio;
            final seam = skin.mouthCenterY - skin.mouthCornerLiftY;
            final v = restPositions[y] / canvasSize.height;
            final distU = (u - skin.mouthCenterX) / (width * 0.94);
            final distV = (v - seam) / (width * 0.72);
            final perioral = math.exp(
              -(distU * distU * 0.82 + distV * distV * 1.12),
            );
            final rig = rigForViseme(VisemeId.aa);
            final relax = skin.mouthCornerLiftY *
                (0.65 * rig.lipRound +
                        0.38 * rig.jawOpen -
                        0.22 * rig.lipSpread)
                    .clamp(0.0, 0.85);
            final expected = restPositions[y] +
                relax * perioral * canvasSize.height;
            expect(openPositions[y], closeTo(expected, 0.0001),
                reason: '${skin.name}: mép ảnh hàng $row cột $col');
          }
        }
        final bounds = open.mouthAperturePath.getBounds();
        expect(bounds.left, closeTo(open.upperLipPoints.first.dx, 0.001),
            reason: '${skin.name}: viền phải chạm khóe trái');
        expect(bounds.right, closeTo(open.upperLipPoints.last.dx, 0.001),
            reason: '${skin.name}: viền phải chạm khóe phải');
        expect(open.mouthAperturePath.contains(open.mouthCenterPx), isTrue,
            reason: '${skin.name}: tâm nằm trong khoang miệng mở');
        expect(rest.apertureHeight, closeTo(0, 1e-5), reason: skin.name);
      }
    });

    test('trạng thái nghỉ (sil) khép khít 0.0 px và đúng bề rộng miệng thật cho cả 5 skin',
        () {
      for (final skin in MascotSkin.values) {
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

    test('nguyên âm mở (aa), chu môi (ou), bè môi (e) và mím môi (pp) biến dạng chuẩn sinh học',
        () {
      for (final skin in MascotSkin.values) {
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
        final upperLift = rest.upperLipPoints[mid].dy - openAa.upperLipPoints[mid].dy;
        final lowerDrop = openAa.lowerLipPoints[mid].dy - rest.lowerLipPoints[mid].dy;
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
      }
    });
  });

  group('coarticulateTimelineRig & smoothArticulatoryRigDt (ADR-0093)', () {
    test('nội suy Hermite C^1 liền mạch qua ranh giới âm vị, giữ nguyên đỉnh nguyên âm & phụ âm mím',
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

    test('cổng năng lượng âm học .wav tự khép hàm ở quãng lặng và nhấn mở khi giọng vang',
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

    test('smoothArticulatoryRigDt bất biến tốc độ giữa 60 FPS (16 ms) và 120 FPS (2 × 8 ms)',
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

    test('TtsLipSyncCoordinator trích xuất phong bì RMS 20 ms từ file .wav thật',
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

  group('SaraArticulatoryView — GPU Mesh + ẩn bóng cằm tĩnh + tương thích cây widget',
      () {
    testWidgets(
        'vẽ không lỗi qua cả 5 diện mạo và 15 viseme với ui.Image thật; ẩn Image tĩnh khi lưới GPU đang nói',
        (tester) async {
      final img = _createTestPortraitImage();
      addTearDown(img.dispose);

      for (final skin in MascotSkin.values) {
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
        expect(find.byType(Image), findsOneWidget);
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
          expect(find.byType(Image), findsOneWidget);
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

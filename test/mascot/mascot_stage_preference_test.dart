// test/mascot/mascot_stage_preference_test.dart
//
// Kiểm thử đơn vị `MascotStagePreference` (PLAN-065 / ADR-0080):
// lưu bền chế độ khung Streamer Cam, góc neo 4 hướng, tự bung khi nói và
// chế độ nhìn xuyên qua Hive `settings`.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/features/mascot/mascot_stage_preference.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('mascot_stage_pref_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  setUp(() {
    MascotStagePreference.instance.debugReset();
  });

  group('MascotStagePreference', () {
    test('mặc định: bong bóng nhỏ góc dưới-phải, tự bung khi nói bật', () {
      final pref = MascotStagePreference.instance;
      expect(pref.mode, MascotCamMode.orb);
      expect(pref.corner, MascotCamCorner.bottomRight);
      expect(pref.autoExpandWhenSpeaking, isTrue);
      expect(pref.ghostPeek, isFalse);
      expect(pref.isStreamerExpanded, isFalse);
    });

    test('lưu bền & khôi phục mode, corner, autoExpand và ghostPeek qua Hive',
        () async {
      final box = await Hive.openBox<dynamic>('settings');
      try {
        final pref = MascotStagePreference.instance;
        await pref.setMode(MascotCamMode.streamerL);
        await pref.setCorner(MascotCamCorner.topLeft);
        await pref.setAutoExpandWhenSpeaking(false);
        await pref.setGhostPeek(true);

        expect(pref.isStreamerExpanded, isTrue);
        expect(pref.corner.isLeft, isTrue);
        expect(pref.corner.isTop, isTrue);

        // Giả lập khởi động lại app: xóa RAM rồi load() lại từ Hive.
        pref.debugReset();
        expect(pref.mode, MascotCamMode.orb);

        pref.load();
        expect(pref.mode, MascotCamMode.streamerL);
        expect(pref.corner, MascotCamCorner.topLeft);
        expect(pref.autoExpandWhenSpeaking, isFalse);
        expect(pref.ghostPeek, isTrue);
      } finally {
        await box.close();
      }
    });

    test(
      'cycleMode xoay vòng orb → streamerM → streamerL → streamerXL → orb & phóng desktop >= 960pt',
      () async {
        final box = await Hive.openBox<dynamic>('settings');
        try {
          final pref = MascotStagePreference.instance;
          expect(pref.mode, MascotCamMode.orb);

          await pref.cycleMode();
          expect(pref.mode, MascotCamMode.streamerM);

          await pref.cycleMode();
          expect(pref.mode, MascotCamMode.streamerL);

          await pref.cycleMode();
          expect(pref.mode, MascotCamMode.streamerXL);
          expect(MascotCamMode.streamerXL.frameWidthForViewport(1280), 288.0);
          expect(MascotCamMode.streamerXL.frameWidthForViewport(400), 248.0);

          await pref.cycleMode();
          expect(pref.mode, MascotCamMode.orb);
        } finally {
          await box.close();
        }
      },
    );

    test('khi box đóng load() rơi an toàn về mặc định mà không ném lỗi', () {
      final pref = MascotStagePreference.instance;
      pref.debugReset(
        mode: MascotCamMode.streamerM,
        corner: MascotCamCorner.topRight,
        autoExpandWhenSpeaking: false,
        ghostPeek: true,
      );
      pref.load();
      expect(pref.mode, MascotCamMode.orb);
      expect(pref.corner, MascotCamCorner.bottomRight);
      expect(pref.autoExpandWhenSpeaking, isTrue);
      expect(pref.ghostPeek, isFalse);
    });
  });
}

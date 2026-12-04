// test/mascot/lipsync/sara_expressive_rig_test.dart
//
// Kiểm thử đơn vị bộ khung biểu cảm & cử chỉ đồng hành 100% ngoại tuyến kiểu
// Grok (`SaraExpressivePose` + `smoothArticulatoryRig` — PLAN-065 / ADR-0080).

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';

void main() {
  group('SaraExpressivePose.sample', () {
    test('idle tĩnh trả về SaraExpressivePose.rest (0 chuyển động nền)', () {
      final pose = SaraExpressivePose.sample(
        mood: SaraCompanionMood.idle,
        rig: ArticulatoryRig7.sil,
        elapsedMs: 4200,
      );
      expect(pose, same(SaraExpressivePose.rest));
      expect(pose.isRest, isTrue);
      expect(pose.blinkAmount, 0.0);
      expect(pose.handGesture, SaraHandGesture.none);
    });

    test('khi đang nói tạo nghiêng đầu 2.5D, má ửng và cử chỉ tay biểu cảm',
        () {
      final openVowelRig = rigForViseme(VisemeId.aa);
      final pose = SaraExpressivePose.sample(
        mood: SaraCompanionMood.speaking,
        rig: openVowelRig,
        elapsedMs: 1350,
        voiceAmplitude: 0.75,
      );
      expect(pose.isRest, isFalse);
      expect(pose.headScale, greaterThan(1.0));
      expect(pose.cheekGlow, greaterThan(0.15));
      expect(pose.handGesture, isNot(SaraHandGesture.none));
      expect(pose.auraIntensity, inInclusiveRange(0.2, 1.0));
      expect(pose.blinkAmount, inInclusiveRange(0.0, 1.0));
    });

    test('chu kỳ chớp mắt tự nhiên đi từ mở (0) → nhắm (~1) → mở lại (0)', () {
      var maxBlink = 0.0;
      var minBlink = 1.0;
      for (var ms = 0; ms <= 4000; ms += 25) {
        final p = SaraExpressivePose.sample(
          mood: SaraCompanionMood.speaking,
          rig: rigForViseme(VisemeId.e),
          elapsedMs: ms,
        );
        if (p.blinkAmount > maxBlink) maxBlink = p.blinkAmount;
        if (p.blinkAmount < minBlink) minBlink = p.blinkAmount;
      }
      expect(minBlink, 0.0);
      expect(maxBlink, greaterThan(0.85));
    });

    test('listening tạo cử chỉ lắng nghe và nghiêng tai chăm chú', () {
      final pose = SaraExpressivePose.sample(
        mood: SaraCompanionMood.listening,
        rig: ArticulatoryRig7.sil,
        elapsedMs: 800,
        voiceAmplitude: 0.6,
      );
      expect(pose.handGesture, SaraHandGesture.earListen);
      expect(pose.browLift, greaterThan(0.15));
      expect(pose.headScale, greaterThan(1.0));
    });
  });

  group('smoothArticulatoryRig (đồng cấu âm sinh học)', () {
    test('phụ âm bật môi PP khép môi tức khắc sắc nét và hội tụ mượt', () {
      final wideOpen = rigForViseme(VisemeId.aa);
      final bilabial = rigForViseme(VisemeId.pp);

      final step1 = smoothArticulatoryRig(wideOpen, bilabial);
      // Ngay ở bước đầu tiên, lipPress tăng vọt > 80% để giữ độ nét phụ âm PP.
      expect(step1.lipPress, greaterThan(bilabial.lipPress * 0.78));

      var cur = wideOpen;
      for (var i = 0; i < 12; i++) {
        cur = smoothArticulatoryRig(cur, bilabial);
      }
      expect((cur.jawOpen - bilabial.jawOpen).abs(), lessThan(0.01));
      expect((cur.lipPress - bilabial.lipPress).abs(), lessThan(0.01));
    });
  });
}

// lib/features/mascot/lipsync/domain/sara_expressive_rig.dart
//
// PLAN-065 / ADR-0080 — Hệ cử chỉ & biểu cảm đồng hành 2.5D kiểu Grok Companion
// cho linh vật Sara (100% offline, 0 KB video, 100% thuần toán học Dart).
//
// Triết lý thiết kế:
//   * Không tải video nặng — toàn bộ chuyển động đầu (nghiêng, gật nhịp âm tiết),
//     chớp mắt tự nhiên, nhướng mày ngữ điệu, má ửng ấm, và đôi bàn tay đồng
//     hành 2.5D đều được dẫn xuất trực tiếp từ năng lượng 7 kênh khẩu hình
//     `ArticulatoryRig7` + trạng thái hội thoại `SaraCompanionMood`.
//   * Khi `mood == idle` và `elapsedMs == 0`: trả về `SaraExpressivePose.rest`
//     (0 biến đổi, 0 Ticker chạy ngầm — tuyệt đối không chặn `pumpAndSettle`
//     và 0% hao pin khi đứng yên).

import 'dart:math' as math;

import 'articulatory_rig.dart';

/// Trạng thái cảm xúc / hành vi của linh vật đồng hành Sara.
enum SaraCompanionMood {
  /// Nghỉ tĩnh tại (0 Ticker).
  idle,

  /// Đang nói chuyện trực tiếp (khớp 7 kênh khẩu hình + gật nhịp âm tiết + tay diễn đạt).
  speaking,

  /// Đang lắng nghe người dùng qua mic (nghiêng đầu chăm chú + tay hướng lắng nghe).
  listening,

  /// Đang suy nghĩ / tạo câu trả lời AI (nghiêng đầu suy tư + tay chống cằm + hạt sáng).
  thinking,

  /// Chào hỏi / vừa phóng to khung Streamer Cam (vẫy tay thân thiện).
  greeting,
}

/// Kiểu cử chỉ đôi bàn tay 2.5D của linh vật.
enum SaraHandGesture {
  none,
  conversationalBeat,
  openExplain,
  chinThink,
  earListen,
  waveGreeting,
}

/// Tư thế biểu cảm 2.5D tức thời tại một khung hình.
class SaraExpressivePose {
  /// Độ nghiêng đầu (radian, ~ -0.10..+0.10).
  final double headTiltRad;

  /// Độ nhún/gật đầu theo trục dọc chuẩn hóa (-0.03..+0.035).
  final double headNodDy;

  /// Độ phóng nhẹ khi rướn người nhấn giọng / lắng nghe (0.985..1.04).
  final double headScale;

  /// Độ khép mí mắt khi chớp tự nhiên (0 = mở tròn, 1 = nhắm khít).
  final double blinkAmount;

  /// Độ nâng chân mày biểu cảm (-0.2..+1.0).
  final double browLift;

  /// Độ ửng hồng ấm áp trên đôi má (0.0..1.0).
  final double cheekGlow;

  /// Cử chỉ bàn tay đồng hành hiện hành.
  final SaraHandGesture handGesture;

  /// Tọa độ chuẩn hóa (x: 0..1, y: 0..1) và góc xoay bàn tay trái.
  final double leftHandX;
  final double leftHandY;
  final double leftHandRot;

  /// Tọa độ chuẩn hóa (x: 0..1, y: 0..1) và góc xoay bàn tay phải.
  final double rightHandX;
  final double rightHandY;
  final double rightHandRot;

  /// Cường độ hào quang / hạt sáng xung quanh (0.0..1.0).
  final double auraIntensity;

  const SaraExpressivePose({
    this.headTiltRad = 0.0,
    this.headNodDy = 0.0,
    this.headScale = 1.0,
    this.blinkAmount = 0.0,
    this.browLift = 0.0,
    this.cheekGlow = 0.0,
    this.handGesture = SaraHandGesture.none,
    this.leftHandX = 0.18,
    this.leftHandY = 0.84,
    this.leftHandRot = 0.0,
    this.rightHandX = 0.82,
    this.rightHandY = 0.84,
    this.rightHandRot = 0.0,
    this.auraIntensity = 0.0,
  });

  /// Tư thế nghỉ hoàn toàn (dùng khi idle để giữ nguyên chân dung gốc).
  static const SaraExpressivePose rest = SaraExpressivePose();

  bool get isRest =>
      headTiltRad == 0.0 &&
      headNodDy == 0.0 &&
      headScale == 1.0 &&
      blinkAmount == 0.0 &&
      browLift == 0.0 &&
      cheekGlow == 0.0 &&
      handGesture == SaraHandGesture.none &&
      auraIntensity == 0.0;

  /// Tính tư thế biểu cảm tất định tại thời điểm [elapsedMs].
  static SaraExpressivePose sample({
    required SaraCompanionMood mood,
    required ArticulatoryRig7 rig,
    required int elapsedMs,
    double voiceAmplitude = 0.0,
  }) {
    if (mood == SaraCompanionMood.idle) {
      return rest;
    }

    final t = elapsedMs / 1000.0;
    final blink = _computeNaturalBlink(elapsedMs);

    switch (mood) {
      case SaraCompanionMood.idle:
        return rest;

      case SaraCompanionMood.thinking:
        // Tư thế suy tư kiểu Grok: ngay cả khi elapsedMs == 0 (0 Ticker tĩnh)
        // vẫn có dáng nghiêng đầu nhẹ + tay chống cằm + hào quang tuệ giác.
        final floatWave = elapsedMs == 0 ? 0.0 : math.sin(t * 2.1) * 0.008;
        return SaraExpressivePose(
          headTiltRad: -0.072 + (elapsedMs == 0 ? 0.0 : math.sin(t * 1.4) * 0.018),
          headNodDy: -0.008 + floatWave,
          headScale: 1.0,
          blinkAmount: elapsedMs == 0 ? 0.0 : blink,
          browLift: 0.35,
          cheekGlow: 0.18,
          handGesture: SaraHandGesture.chinThink,
          leftHandX: 0.22,
          leftHandY: 0.86,
          leftHandRot: -0.18,
          rightHandX: 0.62,
          rightHandY: 0.79 + floatWave * 0.5,
          rightHandRot: -0.32,
          auraIntensity: 0.72,
        );

      case SaraCompanionMood.listening:
        final amp = voiceAmplitude.clamp(0.0, 1.0);
        final sway = math.sin(t * 2.2) * 0.022;
        final nod = math.sin(t * 3.8) * (0.006 + 0.012 * amp);
        return SaraExpressivePose(
          headTiltRad: 0.078 + sway,
          headNodDy: nod,
          headScale: 1.012 + 0.014 * amp,
          blinkAmount: blink,
          browLift: 0.42 + 0.25 * amp,
          cheekGlow: 0.28 + 0.22 * amp,
          handGesture: SaraHandGesture.earListen,
          leftHandX: 0.17,
          leftHandY: 0.64 - 0.02 * amp,
          leftHandRot: 0.38,
          rightHandX: 0.82,
          rightHandY: 0.83,
          rightHandRot: -0.15,
          auraIntensity: 0.48 + 0.45 * amp,
        );

      case SaraCompanionMood.greeting:
        // Cử chỉ vẫy tay chào vui tươi (420 ms spring).
        final wave = math.sin(t * 16.0);
        return SaraExpressivePose(
          headTiltRad: 0.065 * math.sin(t * 7.5),
          headNodDy: -0.014 * math.sin(t * math.pi * 2.2).abs(),
          headScale: 1.022,
          blinkAmount: blink,
          browLift: 0.55,
          cheekGlow: 0.52,
          handGesture: SaraHandGesture.waveGreeting,
          leftHandX: 0.18,
          leftHandY: 0.82,
          leftHandRot: -0.20,
          rightHandX: 0.83 + 0.03 * wave,
          rightHandY: 0.60 - 0.02 * wave.abs(),
          rightHandRot: 0.42 + 0.36 * wave,
          auraIntensity: 0.65,
        );

      case SaraCompanionMood.speaking:
        // Khớp cơ sinh học đầu – mày – má – bàn tay trực tiếp với 7 kênh khẩu hình:
        final speechEnergy = (rig.jawOpen * (1.0 - 0.75 * rig.lipPress) +
                0.28 * rig.lipSpread +
                0.22 * rig.lipRound)
            .clamp(0.0, 1.0);
        // Sóng điều hòa đa tần không lặp cứng (Lissajous tự nhiên như người nói):
        final organicTilt =
            0.042 * math.sin(t * 1.85) + 0.024 * math.cos(t * 3.15);
        // Khi mở hàm mạnh ở nguyên âm nhấn, đầu gật nhẹ xuống rồi nâng lên:
        final syllableNod =
            0.016 * speechEnergy - 0.006 + 0.006 * math.sin(t * 4.2);
        final scale = 1.0 + 0.018 * speechEnergy + 0.005 * math.sin(t * 2.6);
        final brow =
            (0.22 + 0.58 * rig.jawOpen + 0.20 * rig.lipSpread).clamp(0.0, 1.0);
        final openGesture = rig.jawOpen > 0.46 || rig.lipSpread > 0.45;
        final beatL = math.sin(t * 5.2) * 0.022 * (0.4 + speechEnergy);
        final beatR = math.cos(t * 4.7) * 0.024 * (0.4 + speechEnergy);

        return SaraExpressivePose(
          headTiltRad: organicTilt,
          headNodDy: syllableNod,
          headScale: scale,
          blinkAmount: blink,
          browLift: brow,
          cheekGlow: (0.25 + 0.45 * speechEnergy).clamp(0.0, 1.0),
          handGesture: openGesture
              ? SaraHandGesture.openExplain
              : SaraHandGesture.conversationalBeat,
          leftHandX: 0.16 - 0.025 * speechEnergy,
          leftHandY: 0.79 - 0.055 * speechEnergy + beatL,
          leftHandRot: -0.26 - 0.22 * speechEnergy,
          rightHandX: 0.84 + 0.025 * speechEnergy,
          rightHandY: 0.77 - 0.065 * speechEnergy + beatR,
          rightHandRot: 0.28 + 0.25 * speechEnergy,
          auraIntensity: (0.30 + 0.55 * speechEnergy).clamp(0.0, 1.0),
        );
    }
  }

  /// Đường cong chớp mắt sinh học người thật (nhắm nhanh ~65 ms, mở mượt ~105 ms,
  /// chu kỳ ~3.6 s kèm chớp đôi tự nhiên mỗi chu kỳ thứ 3).
  static double _computeNaturalBlink(int elapsedMs) {
    if (elapsedMs <= 0) return 0.0;
    const cycleMs = 3600;
    final cycleIdx = elapsedMs ~/ cycleMs;
    final phaseMs = elapsedMs % cycleMs;

    // Đợt chớp chính tại mốc 1.450 ms trong chu kỳ.
    final primary = _singleBlinkPulse(phaseMs - 1450);
    if (primary > 0.0) return primary;

    // Cứ mỗi chu kỳ thứ 3 có thêm một nhịp chớp đôi sinh động sau 260 ms.
    if (cycleIdx % 3 == 1) {
      return _singleBlinkPulse(phaseMs - 1710);
    }
    return 0.0;
  }

  static double _singleBlinkPulse(int dtMs) {
    const closeMs = 65;
    const openMs = 105;
    if (dtMs < 0 || dtMs > closeMs + openMs) return 0.0;
    if (dtMs <= closeMs) {
      final u = dtMs / closeMs;
      return u * u * (3.0 - 2.0 * u);
    }
    final u = 1.0 - (dtMs - closeMs) / openMs;
    return (u * u).clamp(0.0, 1.0);
  }
}

/// Nội suy cơ mặt bất đối xứng:
///   * Phụ âm mím môi (`PP`: /p, b, m/) & răng chạm môi (`FF`: /f, v/) khép
///     nhanh sắc nét (`alpha = 0.80`) để không bao giờ bị làm nhòe.
///   * Mở hàm nguyên âm (`jawOpen` tăng) nhạy và rõ (`alpha = 0.62`).
///   * Thu hồi về nghỉ êm tự nhiên (`alpha = 0.48`).
ArticulatoryRig7 smoothArticulatoryRig(
  ArticulatoryRig7 current,
  ArticulatoryRig7 target,
) {
  double step(double cur, double dst, double upAlpha, double downAlpha) {
    final a = dst > cur ? upAlpha : downAlpha;
    return (cur + (dst - cur) * a).clamp(0.0, 1.0);
  }

  return ArticulatoryRig7(
    jawOpen: step(current.jawOpen, target.jawOpen, 0.64, 0.48),
    lipRound: step(current.lipRound, target.lipRound, 0.60, 0.48),
    lipSpread: step(current.lipSpread, target.lipSpread, 0.60, 0.48),
    lipPress: step(current.lipPress, target.lipPress, 0.82, 0.56),
    lipBite: step(current.lipBite, target.lipBite, 0.80, 0.54),
    tongueTip: step(current.tongueTip, target.tongueTip, 0.68, 0.50),
    tongueBack: step(current.tongueBack, target.tongueBack, 0.62, 0.48),
  );
}

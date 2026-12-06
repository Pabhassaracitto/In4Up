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
import 'viseme_event.dart';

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
) =>
    smoothArticulatoryRigDt(current, target, 0.033);

/// Nội suy lò xo tắt dần tới hạn độc lập tần số quét (60–120 Hz VSync):
///   * Phụ âm mím môi (`PP`: /p, b, m/) & răng chạm môi (`FF`: /f, v/) khép
///     nhanh sắc nét (`rate = 34/s`) để bắt trọn nhịp chạm môi.
///   * Mở hàm nguyên âm (`rate = 24/s`) & thu hồi cơ mặt (`rate = 19/s`) mượt
///     mà không giật bậc thang trên màn hình tần số quét cao.
ArticulatoryRig7 smoothArticulatoryRigDt(
  ArticulatoryRig7 current,
  ArticulatoryRig7 target,
  double dtSeconds,
) {
  final dt = dtSeconds.clamp(0.004, 0.060);

  double stepRate(double cur, double dst, double upRate, double downRate) {
    final rate = dst > cur ? upRate : downRate;
    final alpha = (1.0 - math.exp(-rate * dt)).clamp(0.0, 1.0);
    return (cur + (dst - cur) * alpha).clamp(0.0, 1.0);
  }

  return ArticulatoryRig7(
    jawOpen: stepRate(current.jawOpen, target.jawOpen, 25.0, 19.5),
    lipRound: stepRate(current.lipRound, target.lipRound, 23.0, 19.0),
    lipSpread: stepRate(current.lipSpread, target.lipSpread, 23.0, 19.0),
    lipPress: stepRate(current.lipPress, target.lipPress, 52.0, 25.0),
    lipBite: stepRate(current.lipBite, target.lipBite, 38.0, 24.0),
    tongueTip: stepRate(current.tongueTip, target.tongueTip, 28.0, 21.0),
    tongueBack: stepRate(current.tongueBack, target.tongueBack, 24.0, 19.5),
  );
}

bool _isVowelViseme(VisemeId v) =>
    v == VisemeId.aa ||
    v == VisemeId.e ||
    v == VisemeId.ih ||
    v == VisemeId.oh ||
    v == VisemeId.ou;

ArticulatoryRig7 _lerpRig(ArticulatoryRig7 a, ArticulatoryRig7 b, double t) {
  final u = t.clamp(0.0, 1.0);
  return ArticulatoryRig7(
    jawOpen: a.jawOpen + (b.jawOpen - a.jawOpen) * u,
    lipRound: a.lipRound + (b.lipRound - a.lipRound) * u,
    lipSpread: a.lipSpread + (b.lipSpread - a.lipSpread) * u,
    lipPress: a.lipPress + (b.lipPress - a.lipPress) * u,
    lipBite: a.lipBite + (b.lipBite - a.lipBite) * u,
    tongueTip: a.tongueTip + (b.tongueTip - a.tongueTip) * u,
    tongueBack: a.tongueBack + (b.tongueBack - a.tongueBack) * u,
  );
}

/// Nội suy đồng cấu âm liên tục C¹ (Dominance Coarticulation) dọc theo
/// [timeline] tại thời điểm [queryMs] kèm điều biến biên độ âm thanh thực
/// [acousticEnergy] (0.0..1.0 từ PCM `.wav` nếu có):
///   * Loại bỏ hoàn toàn hiện tượng «đứng hình rồi giật cục» giữa hai âm vị.
///   * Giữ 100% độ chính xác chuẩn ở vùng nhân trung tâm `[0.34..0.66]` của mỗi
///     âm vị (đặc biệt âm mím môi `PP` và răng–môi `FF` luôn khép dứt khoát).
///   * Tạo nhịp thở tự nhiên trên nguyên âm ngân dài và tự khép môi khi sóng
///     âm thực sự rơi vào khoảng lặng lấy hơi.
ArticulatoryRig7 coarticulateTimelineRig({
  required VisemeTimeline timeline,
  required int queryMs,
  double? acousticEnergy,
}) {
  final events = timeline.events;
  if (events.isEmpty || queryMs < 0 || queryMs >= timeline.durationMs) {
    return ArticulatoryRig7.sil;
  }

  // Tìm nhị phân event chứa queryMs.
  var lo = 0;
  var hi = events.length - 1;
  var found = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    final ev = events[mid];
    if (queryMs < ev.startMs) {
      hi = mid - 1;
    } else if (queryMs >= ev.endMs) {
      lo = mid + 1;
    } else {
      found = mid;
      break;
    }
  }
  if (found < 0) return ArticulatoryRig7.sil;

  final currEv = events[found];
  final currRig = rigForViseme(currEv.viseme);
  final dur = math.max(1, currEv.endMs - currEv.startMs);
  final localT = ((queryMs - currEv.startMs) / dur).clamp(0.0, 1.0);

  final prevRig =
      found > 0 ? rigForViseme(events[found - 1].viseme) : ArticulatoryRig7.sil;
  final nextRig = found + 1 < events.length
      ? rigForViseme(events[found + 1].viseme)
      : ArticulatoryRig7.sil;

  // Âm mím môi /p, b, m/ và răng chạm môi /f, v/ có vùng đóng dứt khoát rộng hơn.
  final isLabialStop =
      currEv.viseme == VisemeId.pp || currEv.viseme == VisemeId.ff;
  final ramp = isLabialStop ? 0.22 : 0.34;

  ArticulatoryRig7 blended;
  if (localT < ramp) {
    final u = (localT / ramp).clamp(0.0, 1.0);
    final s = u * u * (3.0 - 2.0 * u);
    final boundaryMid = _lerpRig(prevRig, currRig, 0.5);
    blended = _lerpRig(boundaryMid, currRig, s);
  } else if (localT > 1.0 - ramp) {
    final u = ((localT - (1.0 - ramp)) / ramp).clamp(0.0, 1.0);
    final s = u * u * (3.0 - 2.0 * u);
    final boundaryMid = _lerpRig(currRig, nextRig, 0.5);
    blended = _lerpRig(currRig, boundaryMid, s);
  } else {
    blended = currRig;
  }

  var jaw = blended.jawOpen * currEv.weight.clamp(0.35, 1.0);

  // Nguyên âm ngân dài có đường cong vòm âm tiết tự nhiên (không đơ cứng một chỗ).
  if (_isVowelViseme(currEv.viseme) && dur >= 85) {
    final syllableArc = 0.86 + 0.18 * math.sin(math.pi * localT);
    jaw = (jaw * syllableArc).clamp(0.0, 1.0);
  }

  // Đồng bộ biên độ sóng âm thực tế từ PCM WAV (VieNeu / Piper):
  if (acousticEnergy != null && !isLabialStop) {
    final e = acousticEnergy.clamp(0.0, 1.0);
    if (e < 0.035) {
      // Khoảng lặng thật trong sóng âm -> khép miệng tự nhiên!
      jaw *= (e / 0.035);
    } else {
      jaw = (jaw * (0.72 + 0.42 * e)).clamp(0.0, 1.0);
    }
  }

  if (jaw == blended.jawOpen) return blended;
  return ArticulatoryRig7(
    jawOpen: jaw.clamp(0.0, 1.0),
    lipRound: blended.lipRound,
    lipSpread: blended.lipSpread,
    lipPress: blended.lipPress,
    lipBite: blended.lipBite,
    tongueTip: blended.tongueTip,
    tongueBack: blended.tongueBack,
  );
}

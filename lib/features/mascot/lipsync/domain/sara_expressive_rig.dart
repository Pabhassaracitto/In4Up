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

  /// Bản sao thay một vài kênh (vd phủ xung chớp mắt nhàn rỗi một lần lên `rest`).
  SaraExpressivePose copyWith({
    double? headTiltRad,
    double? headNodDy,
    double? headScale,
    double? blinkAmount,
    double? browLift,
    double? cheekGlow,
    SaraHandGesture? handGesture,
    double? leftHandX,
    double? leftHandY,
    double? leftHandRot,
    double? rightHandX,
    double? rightHandY,
    double? rightHandRot,
    double? auraIntensity,
  }) {
    return SaraExpressivePose(
      headTiltRad: headTiltRad ?? this.headTiltRad,
      headNodDy: headNodDy ?? this.headNodDy,
      headScale: headScale ?? this.headScale,
      blinkAmount: blinkAmount ?? this.blinkAmount,
      browLift: browLift ?? this.browLift,
      cheekGlow: cheekGlow ?? this.cheekGlow,
      handGesture: handGesture ?? this.handGesture,
      leftHandX: leftHandX ?? this.leftHandX,
      leftHandY: leftHandY ?? this.leftHandY,
      leftHandRot: leftHandRot ?? this.leftHandRot,
      rightHandX: rightHandX ?? this.rightHandX,
      rightHandY: rightHandY ?? this.rightHandY,
      rightHandRot: rightHandRot ?? this.rightHandRot,
      auraIntensity: auraIntensity ?? this.auraIntensity,
    );
  }

  /// Giới hạn an toàn cho mọi mốc 6 diện mạo (ADR-0100 D6): nghiêng ≤0.024 rad
  /// và phóng ≤1.010 để tai nghe / mí mắt / lá Bồ Đề không trượt khỏi khung.
  SaraExpressivePose clampedHeadMotion() {
    final tilt = headTiltRad.clamp(-maxHeadTiltRad, maxHeadTiltRad).toDouble();
    final scale = headScale.clamp(0.995, maxHeadScale).toDouble();
    if (tilt == headTiltRad && scale == headScale) return this;
    return copyWith(headTiltRad: tilt, headScale: scale);
  }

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
  static const double maxHeadTiltRad = 0.024;
  static const double maxHeadScale = 1.010;

  static SaraExpressivePose sample({
    required SaraCompanionMood mood,
    required ArticulatoryRig7 rig,
    required int elapsedMs,
    double voiceAmplitude = 0.0,
    double stressLevel = 0.0,
  }) {
    if (mood == SaraCompanionMood.idle) return rest;
    return _sampleUnclamped(
      mood: mood,
      rig: rig,
      elapsedMs: elapsedMs,
      voiceAmplitude: voiceAmplitude,
      stressLevel: stressLevel,
    ).clampedHeadMotion();
  }

  static SaraExpressivePose _sampleUnclamped({
    required SaraCompanionMood mood,
    required ArticulatoryRig7 rig,
    required int elapsedMs,
    required double voiceAmplitude,
    required double stressLevel,
  }) {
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
          headTiltRad: -0.018 + (elapsedMs == 0 ? 0.0 : math.sin(t * 1.4) * 0.004),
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
        final sway = math.sin(t * 2.2) * 0.005;
        final nod = math.sin(t * 3.8) * (0.006 + 0.012 * amp);
        return SaraExpressivePose(
          headTiltRad: 0.017 + sway,
          headNodDy: nod,
          headScale: 1.003 + 0.007 * amp,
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
          headTiltRad: 0.020 * math.sin(t * 7.5),
          headNodDy: -0.014 * math.sin(t * math.pi * 2.2).abs(),
          headScale: 1.010,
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
        // ADR-0100 D6: chuyển động đầu rất nhỏ để không kéo lệch tai nghe /
        // mốc mắt–má của cả 6 skin (tilt ≤0.024 rad, scale ≤1.010).
        final organicTilt =
            (0.013 * math.sin(t * 1.85) + 0.007 * math.cos(t * 3.15))
                .clamp(-0.022, 0.022);
        final syllableNod =
            (0.008 * speechEnergy - 0.003 + 0.003 * math.sin(t * 4.2))
                .clamp(-0.010, 0.011);
        final scale = (1.0 + 0.007 * speechEnergy + 0.002 * math.sin(t * 2.6))
            .clamp(0.995, 1.010);
        // Chân mày thân thiện theo NHẤN NGỮ ĐIỆU, không bị /a/ mở hàm kéo vọt
        // thành dáng ngạc nhiên/nheo mày (Audit A/B).
        final stress = stressLevel.clamp(0.0, 1.0);
        final brow = (0.20 +
                0.10 * rig.lipSpread +
                0.08 * speechEnergy +
                0.26 * stress)
            .clamp(0.0, 0.72);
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

  /// Xung chớp mắt tĩnh tại [elapsedMs] cho timer chớp nhàn rỗi một lần theo
  /// từng skin (ADR-0100 D6): [offsetMs] là thởi điểm bắt đầu chớp sau khi bật.
  /// Không dùng chu kỳ vĩnh viễn — widget tự hẹn lại sau 3.6–6.0 s khi size ≥76dp.
  static double idleBlinkPulse(int elapsedMs, {int offsetMs = 1450}) {
    if (elapsedMs <= 0) return 0.0;
    return _singleBlinkPulse(elapsedMs - offsetMs);
  }

  /// Tổng thởi lượng một xung chớp mắt nhàn rỗi (65 ms nhắm + 105 ms mở + 30 ms đệm).
  static const int idleBlinkDurationMs = 200;

  /// Khoảng nghỉ tới lần chớp mắt nhàn rỗi kế tiếp trong [3600..6000] ms,
  /// tất định theo `(skinKey, cycle)` để 6 diện mạo không chớp đồng bộ rô-bốt.
  /// Thuần hàm: widget dùng `Timer` MỘT LẦN rồi hẹn lại — 0 Ticker khi nghỉ.
  static int nextIdleBlinkDelayMs(int skinKey, int cycle) {
    var h = (skinKey + 1) * 0x9E3779B1;
    h ^= (cycle + 1) * 0x85EBCA77;
    h = (h ^ (h >> 15)) * 0xC2B2AE3D;
    h = h ^ (h >> 13);
    final positive = h & 0x7FFFFFFF;
    return 3600 + (positive % 2401);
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

double _smoothStep01(double u) {
  final x = u.clamp(0.0, 1.0);
  return x * x * (3.0 - 2.0 * x);
}

enum _RigChannel { jaw, round, spread, press, bite, tip, back }

double _channelValue(ArticulatoryRig7 r, _RigChannel c) => switch (c) {
      _RigChannel.jaw => r.jawOpen,
      _RigChannel.round => r.lipRound,
      _RigChannel.spread => r.lipSpread,
      _RigChannel.press => r.lipPress,
      _RigChannel.bite => r.lipBite,
      _RigChannel.tip => r.tongueTip,
      _RigChannel.back => r.tongueBack,
    };

/// Cửa sổ `(preMs, postMs)` quanh ranh giới `left → right` cho kênh [c]
/// (ADR-0100 D4 — tốc độ cơ bất đối xứng theo hướng & nơi tạo âm).
(double, double) _boundaryWindowMs(
  _RigChannel c,
  VisemeEvent? left,
  ArticulatoryRig7 leftRig,
  VisemeEvent? right,
  ArticulatoryRig7 rightRig,
) {
  final lv = _channelValue(leftRig, c);
  final rv = _channelValue(rightRig, c);
  if ((rv - lv).abs() < 0.01) return (0.0, 0.0);
  final rising = rv > lv;
  final rightId = right?.viseme ?? VisemeId.sil;
  final leftId = left?.viseme ?? VisemeId.sil;
  final rightDur = right?.durationMs ?? 0;
  final leftDur = left?.durationMs ?? 0;

  switch (c) {
    case _RigChannel.press:
      // Môi khép trước & giữ suốt thởi gian tắc /p,b,m/; nhả sau sườn bật.
      return rising ? (24.0, 10.0) : (12.0, 34.0);
    case _RigChannel.bite:
      return rising ? (26.0, 12.0) : (14.0, 32.0);
    case _RigChannel.jaw:
      if (rightId == VisemeId.pp) return (26.0, 14.0);
      if (leftId == VisemeId.pp) return (16.0, 68.0);
      if (rightId == VisemeId.sil) {
        return rightDur >= 90 ? (55.0, 24.0) : (22.0, 16.0);
      }
      if (leftId == VisemeId.sil) {
        return leftDur >= 90 ? (18.0, 68.0) : (14.0, 42.0);
      }
      return rising ? (32.0, 36.0) : (38.0, 34.0);
    case _RigChannel.round:
      // Tiên liệu chu môi bắt đầu sớm trong phụ âm liền trước (~60 ms).
      return rising ? (60.0, 22.0) : (25.0, 58.0);
    case _RigChannel.spread:
      return rising ? (42.0, 24.0) : (26.0, 48.0);
    case _RigChannel.tip:
    case _RigChannel.back:
      return rising ? (34.0, 24.0) : (22.0, 40.0);
  }
}

/// Giá trị C¹ tại thởi điểm `tMs` bên trong event [idx] cho kênh [c].
///
/// Mỗi ranh giới `i-1 → i` có MỘT điểm nối chung `B_i` nằm trên cung smoothstep
/// `[start_i - pre, start_i + post]`; hai phía dùng đúng `B_i` và đạo hàm bằng 0
/// tại mọi điểm nối/plateau ⇒ liên tục C¹ tuyệt đối kể cả khi `pre ≠ post`.
double _channelAt({
  required List<VisemeEvent> events,
  required List<ArticulatoryRig7> rigs,
  required int idx,
  required int queryMs,
  required _RigChannel c,
}) {
  final ev = events[idx];
  final curr = _channelValue(rigs[idx], c);
  final tMs = (queryMs - ev.startMs).toDouble();
  final dur = math.max(1, ev.durationMs).toDouble();

  double leftVal = curr;
  double leftPre = 0.0;
  double leftPost = 0.0;
  double leftBoundaryT = double.negativeInfinity;
  if (idx > 0 && ev.startMs == events[idx - 1].endMs) {
    final prevEv = events[idx - 1];
    final prevDur = math.max(1, prevEv.durationMs).toDouble();
    var (pre, post) = _boundaryWindowMs(
      c,
      prevEv,
      rigs[idx - 1],
      ev,
      rigs[idx],
    );
    pre = math.min(pre, prevDur * 0.45);
    post = math.min(post, dur * 0.45);
    leftPre = pre;
    leftPost = post;
    final prevVal = _channelValue(rigs[idx - 1], c);
    leftVal = pre + post > 0.5
        ? prevVal + (curr - prevVal) * _smoothStep01(pre / (pre + post))
        : prevVal;
    leftBoundaryT = ev.startMs.toDouble();
  }

  double rightVal = curr;
  double rightPre = 0.0;
  double rightPost = 0.0;
  double rightBoundaryT = double.infinity;
  if (idx + 1 < events.length && ev.endMs == events[idx + 1].startMs) {
    final nextEv = events[idx + 1];
    final nextDur = math.max(1, nextEv.durationMs).toDouble();
    var (pre, post) = _boundaryWindowMs(
      c,
      ev,
      rigs[idx],
      nextEv,
      rigs[idx + 1],
    );
    pre = math.min(pre, dur * 0.45);
    post = math.min(post, nextDur * 0.45);
    rightPre = pre;
    rightPost = post;
    final nextVal = _channelValue(rigs[idx + 1], c);
    rightVal = pre + post > 0.5
        ? curr + (nextVal - curr) * _smoothStep01(pre / (pre + post))
        : nextVal;
    rightBoundaryT = ev.endMs.toDouble();
  }

  final absMs = queryMs.toDouble();
  if (leftPre + leftPost > 0.5 &&
      absMs >= leftBoundaryT - leftPre &&
      absMs <= leftBoundaryT + leftPost) {
    if (absMs <= leftBoundaryT) {
      if (leftPre <= 0.5) return leftVal;
      final u = (absMs - (leftBoundaryT - leftPre)) / leftPre;
      final prevVal = _channelValue(rigs[idx - 1], c);
      return prevVal + (leftVal - prevVal) * _smoothStep01(u);
    }
    if (leftPost <= 0.5) return curr;
    final u = (absMs - leftBoundaryT) / leftPost;
    return leftVal + (curr - leftVal) * _smoothStep01(u);
  }

  if (rightPre + rightPost > 0.5 &&
      absMs >= rightBoundaryT - rightPre &&
      absMs <= rightBoundaryT + rightPost) {
    if (absMs <= rightBoundaryT) {
      if (rightPre <= 0.5) return rightVal;
      final u = (absMs - (rightBoundaryT - rightPre)) / rightPre;
      return curr + (rightVal - curr) * _smoothStep01(u);
    }
    if (rightPost <= 0.5) return rightVal;
    final u = (absMs - rightBoundaryT) / rightPost;
    final nextVal = _channelValue(rigs[idx + 1], c);
    return rightVal + (nextVal - rightVal) * _smoothStep01(u);
  }

  // `tMs` thuộc vùng plateau của event hiện tại.
  if (tMs < -1 || tMs > dur + 1) return curr;
  return curr;
}

/// Nội suy đồng cấu âm liên tục C¹ (Dominance Coarticulation bất đối xứng theo
/// từng kênh cơ — ADR-0100 D4) dọc theo [timeline] tại [queryMs] kèm cổng năng
/// lượng âm học thực [acousticEnergy] (0.0..1.0 từ PCM `.wav` nếu có):
///   * `PP` khép môi trong ~24 ms trước biên + 10 ms sau biên và giữ nguyên vùng
///     tắc; `FF` giữ tiếp xúc răng–môi; hàm nhả sau tắc môi ~68 ms.
///   * Chu môi tiên liệu ~60 ms trước nguyên âm tròn / coda việt hóa môi; giữ
///     lượng tròn tối thiểu khi phụ âm ngắn kẹp giữa hai âm tròn môi.
///   * `sil` ngắn (<90 ms) chỉ thư giãn yếu; nghỉ mệnh đề (≥90 ms) khép hàm êm
///     ~55 ms thay vì cắt cụt. Mọi kênh từ `rigForEvent` (đã tinh chỉnh theo IPA,
///     độ dài nguyên âm, trọng âm và `weight`).
ArticulatoryRig7 coarticulateTimelineRig({
  required VisemeTimeline timeline,
  required int queryMs,
  double? acousticEnergy,
}) {
  final events = timeline.events;
  if (events.isEmpty || queryMs < 0 || queryMs >= timeline.durationMs) {
    return ArticulatoryRig7.sil;
  }
  final found = timeline.eventIndexAt(queryMs);
  if (found < 0) return ArticulatoryRig7.sil;

  // Chỉ cần rig của lân cận trực tiếp + lân cận kế cho quy tắc giữ tròn môi.
  final lo = math.max(0, found - 2);
  final hi = math.min(events.length, found + 3);
  final subEvents = events.sublist(lo, hi);
  final rigs = <ArticulatoryRig7>[
    for (final ev in subEvents) rigForEvent(ev),
  ];
  final localIdx = found - lo;
  final currEv = subEvents[localIdx];

  // Giữ chu môi xuyên qua phụ âm ngắn giữa hai âm tròn môi (vd /uko/, /uŋ͡m/).
  if (localIdx > 0 &&
      localIdx + 1 < rigs.length &&
      currEv.viseme != VisemeId.sil &&
      currEv.durationMs <= 90) {
    final lRound = rigs[localIdx - 1].lipRound;
    final rRound = rigs[localIdx + 1].lipRound;
    if (lRound > 0.55 && rRound > 0.55 && rigs[localIdx].lipRound < 0.30) {
      final carry = 0.45 * math.min(lRound, rRound);
      rigs[localIdx] = rigs[localIdx].copyWith(lipRound: carry);
    }
  }

  // `sil` rất ngắn giữa hai âm tiếng không hạ hết độ tròn/căng môi.
  if (currEv.viseme == VisemeId.sil &&
      currEv.durationMs < 90 &&
      localIdx > 0 &&
      localIdx + 1 < rigs.length &&
      subEvents[localIdx - 1].viseme != VisemeId.sil &&
      subEvents[localIdx + 1].viseme != VisemeId.sil) {
    final prev = rigs[localIdx - 1];
    final next = rigs[localIdx + 1];
    rigs[localIdx] = rigs[localIdx].copyWith(
      jawOpen: 0.04 * math.max(prev.jawOpen, next.jawOpen),
      lipRound: 0.55 * math.min(prev.lipRound, next.lipRound),
      lipSpread: 0.50 * math.min(prev.lipSpread, next.lipSpread),
    );
  }

  double eval(_RigChannel c) => _channelAt(
        events: subEvents,
        rigs: rigs,
        idx: localIdx,
        queryMs: queryMs,
        c: c,
      ).clamp(0.0, 1.0);

  var jaw = eval(_RigChannel.jaw);
  final round = eval(_RigChannel.round);
  final spread = eval(_RigChannel.spread);
  final press = eval(_RigChannel.press);
  final bite = eval(_RigChannel.bite);
  final tip = eval(_RigChannel.tip);
  final back = eval(_RigChannel.back);

  // Vòm âm tiết chỉ sống trong vùng plateau (triệt tiêu mượt ở biên để giữ C¹).
  final dur = math.max(1, currEv.durationMs);
  final localT = ((queryMs - currEv.startMs) / dur).clamp(0.0, 1.0);
  if (_isVowelViseme(currEv.viseme) &&
      !(currEv.meta?.glide ?? false) &&
      dur >= 85) {
    final tIn = (queryMs - currEv.startMs).toDouble();
    final tOut = (currEv.endMs - queryMs).toDouble();
    final env = _smoothStep01(tIn / 36.0) * _smoothStep01(tOut / 36.0);
    final arc = 1.0 + 0.10 * math.sin(math.pi * localT) * env;
    jaw = (jaw * arc).clamp(0.0, 1.0);
  }

  final isLabialStop =
      currEv.viseme == VisemeId.pp || currEv.viseme == VisemeId.ff;
  if (acousticEnergy != null && !isLabialStop) {
    final e = acousticEnergy.clamp(0.0, 1.0);
    if (e < 0.035) {
      jaw *= (e / 0.035);
    } else {
      jaw = (jaw * (0.72 + 0.42 * e)).clamp(0.0, 1.0);
    }
  }

  return ArticulatoryRig7(
    jawOpen: jaw,
    lipRound: round,
    lipSpread: spread,
    lipPress: press,
    lipBite: bite,
    tongueTip: tip,
    tongueBack: back,
  );
}

/// Hai rig coi như trùng nhau khi mọi kênh chênh < [eps] (dùng dừng settle Ticker).
bool isArticulatoryRigClose(
  ArticulatoryRig7 a,
  ArticulatoryRig7 b, {
  double eps = 0.015,
}) =>
    (a.jawOpen - b.jawOpen).abs() < eps &&
    (a.lipRound - b.lipRound).abs() < eps &&
    (a.lipSpread - b.lipSpread).abs() < eps &&
    (a.lipPress - b.lipPress).abs() < eps &&
    (a.lipBite - b.lipBite).abs() < eps &&
    (a.tongueTip - b.tongueTip).abs() < eps &&
    (a.tongueBack - b.tongueBack).abs() < eps;

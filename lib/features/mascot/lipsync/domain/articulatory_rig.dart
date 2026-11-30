// lib/features/mascot/lipsync/domain/articulatory_rig.dart
//
// LS-P0-1 — Ma trận ánh xạ 15 Viseme → 7 kênh cơ học miệng–lưỡi (`ArticulatoryRig7`)
// theo V6-MAX §5.2 (PLAN-062 D1). File THUẦN Dart.
//
// 7 kênh (mỗi kênh 0.0..1.0):
//   J = jawOpen (mở hàm)        R = lipRound (tròn môi)
//   S = lipSpread (căng khoé)   P = lipPress (mím môi)
//   T = lipBite (răng cắn môi)  N = tongueTip (đầu lưỡi)
//   K = tongueBack (gốc lưỡi)
// `blink`/`brow` KHÔNG nằm ở đây — thuộc máy trạng thái cảm xúc của Sara.

import 'viseme_event.dart';

/// 7 kênh cơ học miệng–lưỡi tại một thời điểm.
class ArticulatoryRig7 {
  /// Mở hàm (J).
  final double jawOpen;

  /// Tròn môi (R).
  final double lipRound;

  /// Căng khoé môi (S).
  final double lipSpread;

  /// Mím môi (P).
  final double lipPress;

  /// Răng cắn môi (T).
  final double lipBite;

  /// Đầu lưỡi (N): 0 = hạ, 1 = chạm giữa răng.
  final double tongueTip;

  /// Gốc lưỡi (K): 0 = hạ, 1 = chạm ngạc mềm.
  final double tongueBack;

  const ArticulatoryRig7({
    required this.jawOpen,
    required this.lipRound,
    required this.lipSpread,
    required this.lipPress,
    required this.lipBite,
    required this.tongueTip,
    required this.tongueBack,
  });

  /// Nghỉ — mọi kênh về 0.
  static const ArticulatoryRig7 sil = ArticulatoryRig7(
    jawOpen: 0,
    lipRound: 0,
    lipSpread: 0,
    lipPress: 0,
    lipBite: 0,
    tongueTip: 0,
    tongueBack: 0,
  );

  /// Nội suy tuyến tính tới [other] với hệ số [t] trong `[0.0, 1.0]`.
  ArticulatoryRig7 lerpTo(ArticulatoryRig7 other, double t) {
    double lerp(double a, double b) => a + (b - a) * t;
    return ArticulatoryRig7(
      jawOpen: lerp(jawOpen, other.jawOpen),
      lipRound: lerp(lipRound, other.lipRound),
      lipSpread: lerp(lipSpread, other.lipSpread),
      lipPress: lerp(lipPress, other.lipPress),
      lipBite: lerp(lipBite, other.lipBite),
      tongueTip: lerp(tongueTip, other.tongueTip),
      tongueBack: lerp(tongueBack, other.tongueBack),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ArticulatoryRig7 &&
      other.jawOpen == jawOpen &&
      other.lipRound == lipRound &&
      other.lipSpread == lipSpread &&
      other.lipPress == lipPress &&
      other.lipBite == lipBite &&
      other.tongueTip == tongueTip &&
      other.tongueBack == tongueBack;

  @override
  int get hashCode => Object.hash(
        jawOpen,
        lipRound,
        lipSpread,
        lipPress,
        lipBite,
        tongueTip,
        tongueBack,
      );
}

/// Bảng ánh xạ khóa theo V6 §5.2 (không tự ý đổi số — muốn đổi phải qua ADR).
const Map<VisemeId, ArticulatoryRig7> kVisemeRigTable = {
  VisemeId.sil: ArticulatoryRig7(
    jawOpen: 0.00, lipRound: 0.00, lipSpread: 0.00, lipPress: 0.00,
    lipBite: 0.00, tongueTip: 0.00, tongueBack: 0.00,
  ),
  VisemeId.pp: ArticulatoryRig7(
    jawOpen: 0.05, lipRound: 0.00, lipSpread: 0.00, lipPress: 1.00,
    lipBite: 0.00, tongueTip: 0.00, tongueBack: 0.00,
  ),
  VisemeId.ff: ArticulatoryRig7(
    jawOpen: 0.12, lipRound: 0.00, lipSpread: 0.15, lipPress: 0.00,
    lipBite: 1.00, tongueTip: 0.00, tongueBack: 0.00,
  ),
  VisemeId.th: ArticulatoryRig7(
    jawOpen: 0.22, lipRound: 0.00, lipSpread: 0.10, lipPress: 0.00,
    lipBite: 0.00, tongueTip: 1.00, tongueBack: 0.00,
  ),
  VisemeId.dd: ArticulatoryRig7(
    jawOpen: 0.20, lipRound: 0.00, lipSpread: 0.15, lipPress: 0.00,
    lipBite: 0.00, tongueTip: 0.55, tongueBack: 0.00,
  ),
  VisemeId.kk: ArticulatoryRig7(
    jawOpen: 0.28, lipRound: 0.00, lipSpread: 0.00, lipPress: 0.00,
    lipBite: 0.00, tongueTip: 0.00, tongueBack: 1.00,
  ),
  VisemeId.ch: ArticulatoryRig7(
    jawOpen: 0.18, lipRound: 0.65, lipSpread: 0.00, lipPress: 0.00,
    lipBite: 0.00, tongueTip: 0.35, tongueBack: 0.40,
  ),
  VisemeId.ss: ArticulatoryRig7(
    jawOpen: 0.10, lipRound: 0.00, lipSpread: 0.60, lipPress: 0.00,
    lipBite: 0.00, tongueTip: 0.45, tongueBack: 0.00,
  ),
  VisemeId.nn: ArticulatoryRig7(
    jawOpen: 0.22, lipRound: 0.00, lipSpread: 0.10, lipPress: 0.00,
    lipBite: 0.00, tongueTip: 0.60, tongueBack: 0.00,
  ),
  VisemeId.rr: ArticulatoryRig7(
    jawOpen: 0.20, lipRound: 0.50, lipSpread: 0.00, lipPress: 0.00,
    lipBite: 0.00, tongueTip: 0.40, tongueBack: 0.35,
  ),
  VisemeId.aa: ArticulatoryRig7(
    jawOpen: 0.95, lipRound: 0.00, lipSpread: 0.10, lipPress: 0.00,
    lipBite: 0.00, tongueTip: 0.00, tongueBack: 0.00,
  ),
  VisemeId.e: ArticulatoryRig7(
    jawOpen: 0.55, lipRound: 0.00, lipSpread: 0.50, lipPress: 0.00,
    lipBite: 0.00, tongueTip: 0.15, tongueBack: 0.00,
  ),
  VisemeId.ih: ArticulatoryRig7(
    jawOpen: 0.25, lipRound: 0.00, lipSpread: 0.85, lipPress: 0.00,
    lipBite: 0.00, tongueTip: 0.20, tongueBack: 0.30,
  ),
  VisemeId.oh: ArticulatoryRig7(
    jawOpen: 0.65, lipRound: 0.80, lipSpread: 0.00, lipPress: 0.00,
    lipBite: 0.00, tongueTip: 0.00, tongueBack: 0.40,
  ),
  VisemeId.ou: ArticulatoryRig7(
    jawOpen: 0.25, lipRound: 1.00, lipSpread: 0.00, lipPress: 0.00,
    lipBite: 0.00, tongueTip: 0.00, tongueBack: 0.60,
  ),
};

/// Rig cho một viseme (luôn có — bảng khóa đủ 15).
ArticulatoryRig7 rigForViseme(VisemeId viseme) =>
    kVisemeRigTable[viseme] ?? ArticulatoryRig7.sil;

/// Rig tại [timeMs] theo timeline: rig rời rạc của event chứa mốc đó.
/// Nội suy mềm giữa hai event (coarticulation window) do renderer quyết định
/// bằng [ArticulatoryRig7.lerpTo] — hàm này không tự nội suy.
ArticulatoryRig7 rigAt(VisemeTimeline timeline, int timeMs) {
  final event = timeline.eventAt(timeMs);
  if (event == null) return ArticulatoryRig7.sil;
  return rigForViseme(event.viseme);
}

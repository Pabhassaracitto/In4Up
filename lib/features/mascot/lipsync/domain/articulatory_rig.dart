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

  /// Bản sao kẹp mọi kênh vào `[0.0, 1.0]`.
  ArticulatoryRig7 clamped() {
    double u(double v) => v.clamp(0.0, 1.0);
    return ArticulatoryRig7(
      jawOpen: u(jawOpen),
      lipRound: u(lipRound),
      lipSpread: u(lipSpread),
      lipPress: u(lipPress),
      lipBite: u(lipBite),
      tongueTip: u(tongueTip),
      tongueBack: u(tongueBack),
    );
  }

  ArticulatoryRig7 copyWith({
    double? jawOpen,
    double? lipRound,
    double? lipSpread,
    double? lipPress,
    double? lipBite,
    double? tongueTip,
    double? tongueBack,
  }) {
    return ArticulatoryRig7(
      jawOpen: jawOpen ?? this.jawOpen,
      lipRound: lipRound ?? this.lipRound,
      lipSpread: lipSpread ?? this.lipSpread,
      lipPress: lipPress ?? this.lipPress,
      lipBite: lipBite ?? this.lipBite,
      tongueTip: tongueTip ?? this.tongueTip,
      tongueBack: tongueBack ?? this.tongueBack,
    );
  }

  /// Khoảng cách tuyệt đối lớn nhất trên 7 kênh so với [other].
  double maxChannelDelta(ArticulatoryRig7 other) {
    double d(double a, double b) => (a - b).abs();
    var m = d(jawOpen, other.jawOpen);
    for (final v in [
      d(lipRound, other.lipRound),
      d(lipSpread, other.lipSpread),
      d(lipPress, other.lipPress),
      d(lipBite, other.lipBite),
      d(tongueTip, other.tongueTip),
      d(tongueBack, other.tongueBack),
    ]) {
      if (v > m) m = v;
    }
    return m;
  }

  @override
  String toString() =>
      'ArticulatoryRig7(J=${jawOpen.toStringAsFixed(2)}, '
      'R=${lipRound.toStringAsFixed(2)}, S=${lipSpread.toStringAsFixed(2)}, '
      'P=${lipPress.toStringAsFixed(2)}, T=${lipBite.toStringAsFixed(2)}, '
      'N=${tongueTip.toStringAsFixed(2)}, K=${tongueBack.toStringAsFixed(2)})';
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
  return rigForEvent(event);
}

final RegExp _kStressAndLengthMarks = RegExp(r'[ˈˌː]');

/// Tinh chỉnh rig nền [base] theo chính âm vị trong [meta] (ADR-0100 D4).
///
/// [kVisemeRigTable] giữ nguyên tuyệt đối (V6 §5.2). Hàm này tách các cặp bị 15
/// viseme gộp chung mà [ArticulatoryMeta] đã mang sẵn nhưng trước đây bị bỏ qua:
///   * `/æ/` (hàm mở rộng) vs `/ɛ/` vs `/e/` vs `/ə/` (schwa thư giãn) vs `/h/`;
///   * `/i/` vs `/ɪ/`, `/u/` vs `/ʊ/`, `/ɑ/` vs `/ʌ/`, `/ɔ/` vs `/o/`, `/ɝ/` vs `/ɚ/`;
///   * VI `ă/â` ngắn vs `a/ơ` dài, `ư [ɯ]` cao-sau KHÔNG tròn môi, `ê [e]` vs `e [ɛ]`,
///     `ô [o]` vs `o [ɔ]`, `nh/-nh [ɲ]` & `-ch [c]` ngạc cứng, `kh [x]` xát ngạc mềm,
///     `ch/tr [tɕ]` không chu môi như `/tʃ/` EN, coda `-ng/-c` việt hóa môi.
/// `meta == null` (hoặc meta rỗng) trả về đúng [base].
ArticulatoryRig7 refineRigForPhoneme(
  ArticulatoryRig7 base,
  ArticulatoryMeta? meta,
) {
  if (meta == null) return base;
  final rawIpa = meta.ipa?.trim() ?? '';
  final ipa = rawIpa.replaceAll(_kStressAndLengthMarks, '');
  if (ipa.isEmpty &&
      meta.vowelLength == null &&
      meta.tonguePlace == null &&
      !meta.labialized &&
      !meta.glide &&
      meta.stress == ProsodicStress.none) {
    return base;
  }

  double j = base.jawOpen;
  double r = base.lipRound;
  double s = base.lipSpread;
  final double p = base.lipPress;
  final double t = base.lipBite;
  double n = base.tongueTip;
  double k = base.tongueBack;
  var matchedIpa = true;

  switch (ipa) {
    // Nguyên âm trước (E / ih).
    case 'æ':
      j = 0.76;
      s = 0.40;
      r = 0.0;
      n = 0.06;
      k = 0.04;
    case 'ɛ':
      j = 0.56;
      s = 0.44;
      r = 0.0;
      n = 0.12;
      k = 0.04;
    case 'e':
      j = 0.42;
      s = 0.56;
      r = 0.0;
      n = 0.18;
      k = 0.08;
    case 'ə':
      j = 0.30;
      s = 0.12;
      r = 0.0;
      n = 0.05;
      k = 0.08;
    case 'ɜ':
      j = 0.46;
      s = 0.20;
      r = 0.0;
      n = 0.10;
      k = 0.18;
    case 'i':
      if (meta.glide || meta.vowelLength == VowelLength.short) {
        j = 0.24;
        s = 0.74;
        r = 0.0;
        n = 0.20;
        k = 0.16;
      } else {
        j = 0.18;
        s = 0.88;
        r = 0.0;
        n = 0.22;
        k = 0.18;
      }
    case 'ɪ':
      j = 0.30;
      s = 0.60;
      r = 0.0;
      n = 0.18;
      k = 0.14;

    // Nguyên âm giữa / thấp không tròn (aa / E).
    case 'ʌ':
      j = 0.54;
      s = 0.18;
      r = 0.0;
      n = 0.06;
      k = 0.16;
    case 'ɑ':
      j = 0.90;
      s = 0.06;
      r = 0.0;
      n = 0.0;
      k = 0.14;
    case 'ɒ':
      j = 0.78;
      s = 0.0;
      r = 0.35;
      n = 0.0;
      k = 0.25;
    case 'a':
      if (meta.vowelLength == VowelLength.short) {
        j = 0.68;
        s = 0.08;
        r = 0.0;
        n = 0.0;
        k = 0.12;
      } else {
        j = 0.90;
        s = 0.10;
        r = 0.0;
        n = 0.0;
        k = 0.08;
      }
    case 'ɤ':
    case 'ɤ̆':
      if (meta.vowelLength == VowelLength.short) {
        j = 0.40;
        s = 0.16;
        r = 0.0;
        n = 0.06;
        k = 0.36;
      } else {
        j = 0.52;
        s = 0.18;
        r = 0.0;
        n = 0.06;
        k = 0.32;
      }

    // Nguyên âm sau (oh / ou / ih VI ư).
    case 'u':
      if (meta.glide || meta.vowelLength == VowelLength.short) {
        j = 0.24;
        r = 0.88;
        s = 0.0;
        n = 0.0;
        k = 0.66;
      } else {
        j = 0.16;
        r = 1.0;
        s = 0.0;
        n = 0.0;
        k = 0.72;
      }
    case 'ʊ':
      j = 0.28;
      r = 0.72;
      s = 0.0;
      n = 0.0;
      k = 0.56;
    case 'o':
      j = 0.42;
      r = 0.86;
      s = 0.0;
      n = 0.0;
      k = 0.55;
    case 'ɔ':
      j = 0.66;
      r = 0.70;
      s = 0.0;
      n = 0.0;
      k = 0.42;
    case 'ɯ':
      // VI ư: cao-sau KHÔNG tròn môi (trước đây dùng ih S=.85 giống /i/).
      j = 0.26;
      r = 0.0;
      s = 0.22;
      n = 0.10;
      k = 0.58;
    case 'ɝ':
      j = 0.38;
      r = 0.26;
      s = 0.10;
      n = 0.32;
      k = 0.42;
    case 'ɚ':
      j = 0.30;
      r = 0.18;
      s = 0.10;
      n = 0.26;
      k = 0.36;

    // Hơi & âm lướt.
    case 'h':
      j = 0.24;
      r = 0.0;
      s = 0.08;
      n = 0.0;
      k = 0.04;
    case 'j':
      j = 0.16;
      r = 0.0;
      s = 0.74;
      n = 0.28;
      k = 0.24;
    case 'w':
      j = 0.14;
      r = 0.95;
      s = 0.0;
      n = 0.0;
      k = 0.55;

    // Phụ âm VI & phân biệt ngạc cứng / uốn lưỡi.
    case 'tɕ':
    case 'dʑ':
      j = 0.16;
      r = 0.12;
      s = 0.12;
      n = 0.52;
      k = 0.26;
    case 'ɲ':
      j = 0.18;
      r = 0.0;
      s = 0.10;
      n = 0.55;
      k = 0.45;
    case 'c':
      // VI -ch [c]: tắc ngạc cứng (giữ viseme kk theo V6 Q9).
      j = 0.18;
      r = 0.0;
      s = 0.08;
      n = 0.50;
      k = 0.55;
    case 'x':
      // VI kh [x]: xát ngạc mềm (không phải tắc bật hơi kʰ).
      j = 0.18;
      r = 0.0;
      s = 0.05;
      n = 0.0;
      k = 0.78;
    case 'ʂ':
      j = 0.12;
      r = 0.05;
      s = 0.42;
      n = 0.50;
      k = 0.12;
    case 'ʐ':
      j = 0.14;
      r = 0.15;
      s = 0.32;
      n = 0.48;
      k = 0.14;
    case 'ɗ':
      j = 0.20;
      r = 0.0;
      s = 0.12;
      n = 0.60;
      k = 0.0;
    default:
      matchedIpa = false;
  }

  if (!matchedIpa && meta.vowelLength == VowelLength.short) {
    j *= 0.84;
  }

  if (meta.tonguePlace == TonguePlace.palatal && !matchedIpa) {
    n = n > 0.50 ? n : 0.50;
    k = (k * 0.55 + 0.25).clamp(0.0, 0.60);
  }

  if (meta.aspirated && base.tongueTip > 0.4 && p == 0.0 && t == 0.0) {
    j = j > 0.22 ? j : 0.22;
  }

  if (meta.labialized) {
    r = r > 0.55 ? r : 0.55;
    s = s < 0.10 ? s : 0.10;
  }

  final vowelLike = p == 0.0 &&
      t == 0.0 &&
      (base.jawOpen >= 0.20 || ipa == 'i' || ipa == 'u' || ipa == 'ɯ');
  if (vowelLike) {
    if (meta.stress == ProsodicStress.primary) {
      j *= 1.06;
      r *= 1.04;
      s *= 1.03;
    } else if (meta.stress == ProsodicStress.unstressed) {
      j *= 0.90;
    }
  }

  return ArticulatoryRig7(
    jawOpen: j,
    lipRound: r,
    lipSpread: s,
    lipPress: p,
    lipBite: t,
    tongueTip: n,
    tongueBack: k,
  ).clamped();
}

/// Rig tinh chỉnh theo viseme + `meta` (ADR-0100 D4).
ArticulatoryRig7 rigForArticulation(VisemeId viseme, [ArticulatoryMeta? meta]) =>
    refineRigForPhoneme(rigForViseme(viseme), meta);

/// Rig tinh chỉnh cho một [VisemeEvent] (gồm `weight` nếu < 1).
ArticulatoryRig7 rigForEvent(VisemeEvent event) {
  final refined = rigForArticulation(event.viseme, event.meta);
  if (event.viseme == VisemeId.sil || event.weight >= 0.999) return refined;
  final w = event.weight.clamp(0.0, 1.0);
  return ArticulatoryRig7.sil.lerpTo(refined, w);
}

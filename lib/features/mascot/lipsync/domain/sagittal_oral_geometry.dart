// lib/features/mascot/lipsync/domain/sagittal_oral_geometry.dart
//
// ADR-0100 D6/D7 — Hình học mặt cắt dọc khoang miệng THUẦN DART (0 import
// Flutter / dart:ui) + hồ sơ phương thức cấu âm dùng chung cho Front & X-Ray:
//   * Trục chuẩn hóa [0..1]: mặt QUAY SANG PHẢI (+x = trước/môi/răng cửa,
//     -x = sau/thành họng; +y = xuống dưới).
//   * Hàm dưới xoay quanh điểm khớp thái dương–hàm (TMJ) thay vì tịnh tiến
//     đường thẳng như bản R0 cũ; răng cửa dưới không bao giờ đâm xuyên răng
//     cửa trên; lưỡi không xuyên ngạc cứng; âm mũi hạ vòm miệng mở cổng mũi–họng.
//   * Phân biệt TH giữa răng, T/D/N chạm lợi, L đầu lưỡi chạm lợi hạ thân,
//     R cuộn/bầu không chạm, S/Z rãnh hẹp, K/G chạm ranh ngạc cứng–mềm,
//     NG [ŋ] chạm ngạc mềm khi vòm hạ, NH [ɲ] / CH [tɕ] ngạc cứng.

import 'dart:math' as math;

import 'articulatory_rig.dart';
import 'viseme_event.dart';

/// Phương thức cấu âm suy ra từ `VisemeId` + `ArticulatoryMeta` (không cần sửa
/// `ArticulatoryMeta` nên mọi mapper / JSON cũ giữ nguyên tương thích `==`).
enum OralManner {
  silence,
  vowel,
  bilabialClosure,
  labiodentalFricative,
  interdentalFricative,
  alveolarStop,
  alveolarNasal,
  lateralApproximant,
  rhoticApproximant,
  sibilantFricative,
  affricate,
  palatalConsonant,
  velarStop,
  velarFricative,
  velarNasal,
  glide,
}

/// Điểm tiếp xúc cơ quan cấu âm trên mặt cắt dọc.
enum SagittalContactKind {
  none,
  bilabial,
  labiodental,
  interdental,
  alveolar,
  palatal,
  velar,
}

/// Hồ sơ cấu âm rút gọn phục vụ cả khoang miệng chính diện & mặt cắt dọc.
class OralMannerProfile {
  final OralManner manner;
  final TonguePlace? place;
  final bool nasal;
  final bool sibilantGroove;
  final bool lateralChannel;
  final bool bunchedRhotic;
  final String cleanIpa;

  const OralMannerProfile({
    required this.manner,
    this.place,
    this.nasal = false,
    this.sibilantGroove = false,
    this.lateralChannel = false,
    this.bunchedRhotic = false,
    this.cleanIpa = '',
  });

  static final RegExp _marks = RegExp(r'[ˈˌːʰ̃]');

  static String stripIpaMarks(String raw) => raw.replaceAll(_marks, '').trim();

  static OralMannerProfile resolve(
    VisemeId viseme,
    ArticulatoryMeta? meta,
    ArticulatoryRig7 rig,
  ) {
    final ipa = stripIpaMarks(meta?.ipa ?? '');
    final place = meta?.tonguePlace;
    const postalveolar = TonguePlace.palatal;

    switch (ipa) {
      case 'm':
        return const OralMannerProfile(
          manner: OralManner.bilabialClosure,
          nasal: true,
          cleanIpa: 'm',
        );
      case 'p':
      case 'b':
        return OralMannerProfile(
            manner: OralManner.bilabialClosure, cleanIpa: ipa);
      case 'f':
      case 'v':
        return OralMannerProfile(
          manner: OralManner.labiodentalFricative,
          cleanIpa: ipa,
        );
      case 'θ':
      case 'ð':
        return OralMannerProfile(
          manner: OralManner.interdentalFricative,
          place: TonguePlace.interdental,
          cleanIpa: ipa,
        );
      case 'n':
        return OralMannerProfile(
          manner: OralManner.alveolarNasal,
          place: place ?? TonguePlace.alveolar,
          nasal: true,
          cleanIpa: ipa,
        );
      case 't':
      case 'd':
      case 'ɗ':
        return OralMannerProfile(
          manner: OralManner.alveolarStop,
          place: place ?? TonguePlace.alveolar,
          cleanIpa: ipa,
        );
      case 'l':
        return const OralMannerProfile(
          manner: OralManner.lateralApproximant,
          place: TonguePlace.alveolar,
          lateralChannel: true,
          cleanIpa: 'l',
        );
      case 'ɹ':
      case 'r':
      case 'ɻ':
      case 'ɚ':
      case 'ɝ':
        return OralMannerProfile(
          manner: OralManner.rhoticApproximant,
          place: place ?? TonguePlace.retroflex,
          bunchedRhotic: true,
          cleanIpa: ipa,
        );
      case 'tʃ':
      case 'dʒ':
      case 'ʧ':
      case 'ʤ':
      case 'tɕ':
      case 'dʑ':
        return OralMannerProfile(
          manner: OralManner.affricate,
          place: place ?? postalveolar,
          sibilantGroove: true,
          cleanIpa: ipa,
        );
      case 's':
      case 'z':
      case 'ʃ':
      case 'ʒ':
      case 'ɕ':
      case 'ʑ':
        final isPost = ipa == 'ʃ' || ipa == 'ʒ' || ipa == 'ɕ' || ipa == 'ʑ';
        return OralMannerProfile(
          manner: OralManner.sibilantFricative,
          place: place ?? (isPost ? postalveolar : TonguePlace.alveolar),
          sibilantGroove: true,
          cleanIpa: ipa,
        );
      case 'ɲ':
        return const OralMannerProfile(
          manner: OralManner.palatalConsonant,
          place: TonguePlace.palatal,
          nasal: true,
          cleanIpa: 'ɲ',
        );
      case 'c':
      case 'ɟ':
      case 'j':
        return OralMannerProfile(
          manner: OralManner.palatalConsonant,
          place: place ?? TonguePlace.palatal,
          cleanIpa: ipa,
        );
      case 'ŋ':
        return const OralMannerProfile(
          manner: OralManner.velarNasal,
          place: TonguePlace.velar,
          nasal: true,
          cleanIpa: 'ŋ',
        );
      case 'k':
      case 'ɡ':
      case 'g':
        return OralMannerProfile(
          manner: OralManner.velarStop,
          place: place ?? TonguePlace.velar,
          cleanIpa: ipa,
        );
      case 'x':
      case 'ɣ':
        return OralMannerProfile(
          manner: OralManner.velarFricative,
          place: place ?? TonguePlace.velar,
          cleanIpa: ipa,
        );
      case 'w':
        return const OralMannerProfile(
          manner: OralManner.glide,
          cleanIpa: 'w',
        );
    }

    if (viseme == VisemeId.sil) {
      return const OralMannerProfile(manner: OralManner.silence);
    }
    if (ipa.isNotEmpty) {
      return OralMannerProfile(
        manner: ipa == 'w' || meta?.glide == true
            ? OralManner.glide
            : OralManner.vowel,
        place: place,
        cleanIpa: ipa,
      );
    }
    // Không có IPA: suy từ viseme + kênh cơ mặt.
    switch (viseme) {
      case VisemeId.pp:
        return const OralMannerProfile(manner: OralManner.bilabialClosure);
      case VisemeId.ff:
        return const OralMannerProfile(manner: OralManner.labiodentalFricative);
      case VisemeId.th:
        return const OralMannerProfile(
          manner: OralManner.interdentalFricative,
          place: TonguePlace.interdental,
        );
      case VisemeId.dd:
        return const OralMannerProfile(
          manner: OralManner.alveolarStop,
          place: TonguePlace.alveolar,
        );
      case VisemeId.nn:
        return OralMannerProfile(
          manner: place == TonguePlace.palatal
              ? OralManner.palatalConsonant
              : OralManner.alveolarStop,
          place: place ?? TonguePlace.alveolar,
        );
      case VisemeId.ss:
        return OralMannerProfile(
          manner: OralManner.sibilantFricative,
          place: place ?? TonguePlace.alveolar,
          sibilantGroove: true,
        );
      case VisemeId.ch:
        return const OralMannerProfile(
          manner: OralManner.affricate,
          place: TonguePlace.palatal,
          sibilantGroove: true,
        );
      case VisemeId.kk:
        return OralMannerProfile(
          manner: place == TonguePlace.palatal
              ? OralManner.palatalConsonant
              : OralManner.velarStop,
          place: place ?? TonguePlace.velar,
        );
      case VisemeId.rr:
        return rig.lipRound > 0.45
            ? const OralMannerProfile(
                manner: OralManner.rhoticApproximant,
                place: TonguePlace.retroflex,
                bunchedRhotic: true,
              )
            : const OralMannerProfile(
                manner: OralManner.alveolarStop,
                place: TonguePlace.alveolar,
              );
      case VisemeId.sil:
      case VisemeId.aa:
      case VisemeId.e:
      case VisemeId.ih:
      case VisemeId.oh:
      case VisemeId.ou:
        return OralMannerProfile(
          manner: OralManner.vowel,
          place: place,
        );
    }
  }
}

/// Điểm 2D chuẩn hóa [0..1] trên mặt cắt dọc (thuần Dart, không dùng `Offset`).
class SagittalPoint {
  final double x;
  final double y;

  const SagittalPoint(this.x, this.y);

  bool get isFinite => x.isFinite && y.isFinite;

  SagittalPoint clamped([double lo = 0.02, double hi = 0.98]) => SagittalPoint(
        x.clamp(lo, hi).toDouble(),
        y.clamp(lo, hi).toDouble(),
      );

  SagittalPoint lerpTo(SagittalPoint other, double t) => SagittalPoint(
        x + (other.x - x) * t,
        y + (other.y - y) * t,
      );

  @override
  bool operator ==(Object other) =>
      other is SagittalPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() =>
      'SagittalPoint(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)})';
}

/// Khối răng cửa (4 đỉnh: chân răng trong → chân răng ngoài → mép cắn ngoài →
/// mép cắn trong) trong mặt cắt dọc.
class SagittalTooth {
  final List<SagittalPoint> corners;

  const SagittalTooth(this.corners);

  SagittalPoint get incisalOuter => corners[2];
  SagittalPoint get incisalInner => corners[3];
  double get incisalY => (incisalOuter.y + incisalInner.y) * 0.5;
}

/// Kết quả hình học mặt cắt dọc bất biến theo kích thước canvas.
class SagittalOralGeometry {
  /// Khớp thái dương–hàm (TMJ) — tâm xoay của xương hàm dưới.
  static const SagittalPoint condyle = SagittalPoint(0.25, 0.35);

  final OralMannerProfile profile;
  final double jawAngleRad;

  /// Đường thành họng sau (trên → dưới).
  final List<SagittalPoint> pharynxWall;

  /// Ngạc cứng từ lợi sau răng cửa trên về ranh ngạc cứng–mềm (trước → sau).
  final List<SagittalPoint> hardPalate;

  /// Vòm miệng + lưỡi gà (từ ranh ngạc cứng–mềm tới đầu lưỡi gà).
  final List<SagittalPoint> velum;

  /// 0 = đóng cổng mũi–họng (âm miệng), 1 = hạ vòm mở mũi (m / n / ɲ / ŋ).
  final double nasalPortOpen;

  /// Đường bao sọ / mũi / môi trên (tĩnh theo trục hàm trên + môi biến đổi).
  final List<SagittalPoint> upperFaceProfile;
  final List<SagittalPoint> upperLip;
  final List<SagittalPoint> lowerLip;
  final List<SagittalPoint> mandible;

  final SagittalTooth upperIncisor;
  final SagittalTooth lowerIncisor;

  /// Đường lưng lưỡi (gốc → thân → phiến → đầu lưỡi).
  final List<SagittalPoint> tongueDorsum;

  /// Mặt dưới lưỡi khép kín với [tongueDorsum] (đầu lưỡi → đáy miệng → gốc).
  final List<SagittalPoint> tongueVentral;

  final SagittalContactKind contactKind;
  final SagittalPoint? contactPoint;

  const SagittalOralGeometry({
    required this.profile,
    required this.jawAngleRad,
    required this.pharynxWall,
    required this.hardPalate,
    required this.velum,
    required this.nasalPortOpen,
    required this.upperFaceProfile,
    required this.upperLip,
    required this.lowerLip,
    required this.mandible,
    required this.upperIncisor,
    required this.lowerIncisor,
    required this.tongueDorsum,
    required this.tongueVentral,
    required this.contactKind,
    this.contactPoint,
  });

  /// Blend the anatomy, not just the seven rig channels. All sampled poses use
  /// identical topology; categorical contact labels are deliberately suppressed
  /// in transit (a constriction is not a completed stop).
  SagittalOralGeometry lerpTo(SagittalOralGeometry other, double t) {
    t = t.clamp(0.0, 1.0);
    if (t == 0) return this;
    if (t == 1) return other;
    List<SagittalPoint> blend(List<SagittalPoint> a, List<SagittalPoint> b) =>
        List.generate(a.length, (i) => a[i].lerpTo(b[i], t));
    final palate = blend(hardPalate, other.hardPalate);
    final dorsum = blend(tongueDorsum, other.tongueDorsum).map((p) {
      // The roof is not convex: a straight path between two legal contacts
      // can cross it. Project intermediate landmarks back inside the cavity.
      return SagittalPoint(
          p.x, math.max(p.y, _interpReversedX(palate, p.x) + 0.003));
    }).toList();
    return SagittalOralGeometry(
      profile: t < 0.5 ? profile : other.profile,
      jawAngleRad: jawAngleRad + (other.jawAngleRad - jawAngleRad) * t,
      pharynxWall: blend(pharynxWall, other.pharynxWall),
      hardPalate: palate,
      velum: blend(velum, other.velum),
      nasalPortOpen: nasalPortOpen + (other.nasalPortOpen - nasalPortOpen) * t,
      upperFaceProfile: blend(upperFaceProfile, other.upperFaceProfile),
      upperLip: blend(upperLip, other.upperLip),
      lowerLip: blend(lowerLip, other.lowerLip),
      mandible: blend(mandible, other.mandible),
      upperIncisor: SagittalTooth(
          blend(upperIncisor.corners, other.upperIncisor.corners)),
      lowerIncisor: SagittalTooth(
          blend(lowerIncisor.corners, other.lowerIncisor.corners)),
      tongueDorsum: dorsum,
      tongueVentral: blend(tongueVentral, other.tongueVentral),
      contactKind: SagittalContactKind.none,
    );
  }

  /// Anticipatory anatomy on the media timeline. The symmetric window is capped
  /// to 40% of each neighbour, retaining a contact plateau even in rapid speech.
  /// At 0.65x the longer events naturally give more time to inspect the gesture.
  static SagittalOralGeometry atTimeline(VisemeTimeline timeline, int queryMs) {
    final events = timeline.events;
    final idx = timeline.eventIndexAt(queryMs);
    SagittalOralGeometry pose(VisemeEvent e) =>
        sample(rigForArticulation(e.viseme, e.meta),
            viseme: e.viseme, meta: e.meta);
    if (idx < 0 || idx >= events.length) return sample(ArticulatoryRig7.sil);
    final current = events[idx];
    for (final right in [idx, idx + 1]) {
      if (right <= 0 || right >= events.length) continue;
      final a = events[right - 1];
      final b = events[right];
      if (a.endMs != b.startMs) continue;
      final half = math.min(55.0, math.min(a.durationMs, b.durationMs) * 0.4);
      if (half <= 0 || (queryMs - b.startMs).abs() > half) continue;
      final u = ((queryMs - b.startMs + half) / (2 * half)).clamp(0.0, 1.0);
      return pose(a).lerpTo(pose(b), u * u * (3 - 2 * u));
    }
    return pose(current);
  }

  /// Vòng kín thân lưỡi để dựng `Path` (dorsum trước → sau rồi ventral ngược lại).
  List<SagittalPoint> get tongueLoop => <SagittalPoint>[
        ...tongueDorsum,
        ...tongueVentral,
      ];

  Iterable<SagittalPoint> get _allPoints sync* {
    yield* pharynxWall;
    yield* hardPalate;
    yield* velum;
    yield* upperFaceProfile;
    yield* upperLip;
    yield* lowerLip;
    yield* mandible;
    yield* upperIncisor.corners;
    yield* lowerIncisor.corners;
    yield* tongueDorsum;
    yield* tongueVentral;
    final cp = contactPoint;
    if (cp != null) yield cp;
  }

  /// Kiểm tra bất biến hình học: hữu hạn, nằm trong khung [0..1], răng dưới
  /// không cắn xuyên răng trên, lưng lưỡi không xuyên lên trên ngạc cứng.
  bool get isValid {
    for (final p in _allPoints) {
      if (!p.isFinite || p.x < 0.0 || p.x > 1.0 || p.y < 0.0 || p.y > 1.0) {
        return false;
      }
    }
    if (lowerIncisor.incisalY < upperIncisor.incisalY - 0.004) return false;
    for (final p in tongueDorsum) {
      if (p.x >= hardPalate.last.x + 0.01 && p.x <= hardPalate.first.x - 0.01) {
        final roof = palateYAt(p.x);
        if (p.y < roof - 0.006) return false;
      }
    }
    return true;
  }

  /// Nội suy tuyến tính độ cao vòm ngạc cứng + ranh ngạc mềm tại hoành độ [x].
  double palateYAt(double x) => _interpReversedX(hardPalate, x);

  static double _interpReversedX(List<SagittalPoint> pts, double x) {
    if (x >= pts.first.x) return pts.first.y;
    if (x <= pts.last.x) return pts.last.y;
    for (var i = 0; i < pts.length - 1; i++) {
      final a = pts[i];
      final b = pts[i + 1];
      if (x <= a.x && x >= b.x) {
        final t = (a.x - x) / (a.x - b.x);
        return a.y + (b.y - a.y) * t;
      }
    }
    return pts.last.y;
  }

  static SagittalPoint _rotateAroundCondyle(SagittalPoint p, double angle) {
    final dx = p.x - condyle.x;
    final dy = p.y - condyle.y;
    final c = math.cos(angle);
    final s = math.sin(angle);
    return SagittalPoint(
      condyle.x + dx * c - dy * s,
      condyle.y + dx * s + dy * c,
    );
  }

  static List<SagittalPoint> _rotateAll(
    List<SagittalPoint> pts,
    double angle,
  ) =>
      pts.map((p) => _rotateAroundCondyle(p, angle).clamped()).toList();

  static List<SagittalPoint> _clampAll(Iterable<SagittalPoint> pts) =>
      pts.map((p) => p.clamped()).toList();

  /// Dựng hình học mặt cắt dọc từ [rig] (+ [meta]/[viseme] nếu có).
  static SagittalOralGeometry sample(
    ArticulatoryRig7 rig, {
    VisemeId? viseme,
    ArticulatoryMeta? meta,
  }) {
    final resolvedViseme = viseme ?? _inferViseme(rig, meta);
    final prof = OralMannerProfile.resolve(resolvedViseme, meta, rig);

    var open = (rig.jawOpen * (1.0 - 0.90 * rig.lipPress)).clamp(0.0, 1.0);
    if (prof.manner == OralManner.interdentalFricative) {
      open = math.max(open, 0.24);
    } else if (prof.manner == OralManner.labiodentalFricative) {
      open = math.max(open, 0.14 * rig.lipBite);
    } else if (prof.manner == OralManner.sibilantFricative ||
        prof.manner == OralManner.affricate) {
      open = open.clamp(0.10, 0.42).toDouble();
    }
    final angle = open * 0.34;

    const pharynx = <SagittalPoint>[
      SagittalPoint(0.23, 0.27),
      SagittalPoint(0.21, 0.37),
      SagittalPoint(0.21, 0.50),
      SagittalPoint(0.24, 0.63),
      SagittalPoint(0.29, 0.75),
    ];
    const palate = <SagittalPoint>[
      SagittalPoint(0.785, 0.365), // lợi sau răng cửa trên
      SagittalPoint(0.742, 0.354), // gờ lợi (alveolar ridge)
      SagittalPoint(0.680, 0.330),
      SagittalPoint(0.600, 0.310),
      SagittalPoint(0.510, 0.306), // vòm ngạc cứng cao nhất
      SagittalPoint(0.440, 0.316),
      SagittalPoint(0.385, 0.330), // ranh ngạc cứng–mềm
    ];
    const junction = SagittalPoint(0.385, 0.330);
    final nasalOpen = prof.nasal ? 1.0 : 0.0;
    final velumTip = prof.nasal
        ? (prof.manner == OralManner.velarNasal
            ? const SagittalPoint(0.386, 0.362)
            : const SagittalPoint(0.350, 0.455))
        : const SagittalPoint(0.252, 0.378);
    final velum = <SagittalPoint>[
      junction,
      prof.nasal
          ? const SagittalPoint(0.365, 0.395)
          : const SagittalPoint(0.325, 0.352),
      velumTip,
    ];

    const upperTooth = SagittalTooth(<SagittalPoint>[
      SagittalPoint(0.768, 0.312),
      SagittalPoint(0.798, 0.362),
      SagittalPoint(0.801, 0.426),
      SagittalPoint(0.777, 0.426),
    ]);
    final lowerTooth = SagittalTooth(
      _rotateAll(const <SagittalPoint>[
        SagittalPoint(0.765, 0.512),
        SagittalPoint(0.796, 0.512),
        SagittalPoint(0.795, 0.454),
        SagittalPoint(0.772, 0.454),
      ], angle),
    );

    final round = rig.lipRound.clamp(0.0, 1.0);
    final spread = rig.lipSpread.clamp(0.0, 1.0);
    final press = rig.lipPress.clamp(0.0, 1.0);
    final bite = rig.lipBite.clamp(0.0, 1.0);
    final protrude = 0.020 * round - 0.010 * spread - 0.008 * press;
    final upperLift = open * (1.0 - press) * 0.016;
    final upperLip = _clampAll(<SagittalPoint>[
      const SagittalPoint(0.795, 0.400),
      SagittalPoint(0.842 + protrude * 0.7, 0.428 - upperLift * 0.5),
      SagittalPoint(0.856 + protrude, 0.452 - upperLift),
      SagittalPoint(0.826 + protrude * 0.5, 0.456 - upperLift),
    ]);

    final biteTuck = prof.manner == OralManner.labiodentalFricative
        ? math.max(bite, 0.65)
        : 0.0;
    final restLowerLip = <SagittalPoint>[
      SagittalPoint(0.790 - 0.012 * biteTuck, 0.490 - 0.020 * biteTuck),
      SagittalPoint(
          0.855 + protrude - 0.030 * biteTuck, 0.474 - 0.012 * biteTuck),
      SagittalPoint(
          0.858 + protrude - 0.028 * biteTuck, 0.496 - 0.018 * biteTuck),
      SagittalPoint(0.826 - 0.010 * biteTuck, 0.520 - 0.010 * biteTuck),
    ];
    final lowerLip = biteTuck > 0
        ? _clampAll(restLowerLip.map((p) {
            final r = _rotateAroundCondyle(p, angle * 0.35);
            return r.lerpTo(
              SagittalPoint(upperTooth.incisalOuter.x - 0.006,
                  upperTooth.incisalY + 0.010),
              0.28 * biteTuck,
            );
          }))
        : _rotateAll(restLowerLip, angle);

    final mandible = _rotateAll(const <SagittalPoint>[
      condyle,
      SagittalPoint(0.305, 0.470),
      SagittalPoint(0.320, 0.655), // góc hàm (gonion)
      SagittalPoint(0.540, 0.725),
      SagittalPoint(0.765, 0.765), // cằm
      SagittalPoint(0.802, 0.748),
      SagittalPoint(0.798, 0.600),
      SagittalPoint(0.786, 0.515),
      SagittalPoint(0.758, 0.520),
      SagittalPoint(0.710, 0.580),
    ], angle);

    // ── Thân lưỡi ────────────────────────────────────────────────────────
    var root = const SagittalPoint(0.335, 0.555);
    var dorsum = const SagittalPoint(0.440, 0.525);
    var blade = const SagittalPoint(0.585, 0.525);
    var tip = const SagittalPoint(0.735, 0.505);
    var subTip = const SagittalPoint(0.730, 0.552);
    var subMid = const SagittalPoint(0.565, 0.612);
    var baseLow = const SagittalPoint(0.355, 0.632);
    var contactKind = SagittalContactKind.none;
    SagittalPoint? contactPoint;

    double roof(double x) => _interpReversedX(palate, x);
    SagittalPoint belowRoof(SagittalPoint p, double clearance) =>
        SagittalPoint(p.x, math.max(p.y, roof(p.x) + clearance));

    switch (prof.manner) {
      case OralManner.alveolarStop:
      case OralManner.alveolarNasal:
        tip = belowRoof(const SagittalPoint(0.744, 0.360), 0.004);
        blade = belowRoof(const SagittalPoint(0.640, 0.380), 0.028);
        contactKind = SagittalContactKind.alveolar;
        contactPoint = tip;
        break;
      case OralManner.lateralApproximant:
        tip = belowRoof(const SagittalPoint(0.744, 0.360), 0.004);
        // Trục giữa sau đầu lưỡi hạ thấp tạo máng trung tâm cho /l/.
        blade = belowRoof(const SagittalPoint(0.630, 0.455), 0.080);
        contactKind = SagittalContactKind.alveolar;
        contactPoint = tip;
        break;
      case OralManner.interdentalFricative:
        final gapMid = (upperTooth.incisalY + lowerTooth.incisalY) * 0.5;
        tip = SagittalPoint(
          0.790 + 0.024 * rig.tongueTip.clamp(0.0, 1.0),
          gapMid.clamp(
              upperTooth.incisalY + 0.004,
              math.max(
                  upperTooth.incisalY + 0.005, lowerTooth.incisalY - 0.004)),
        );
        blade = belowRoof(const SagittalPoint(0.640, 0.430), 0.060);
        subTip = tip.lerpTo(const SagittalPoint(0.735, 0.535), 0.65);
        contactKind = SagittalContactKind.interdental;
        contactPoint = tip;
        break;
      case OralManner.sibilantFricative:
      case OralManner.affricate:
        final isPost = prof.place == TonguePlace.palatal;
        final cx = isPost ? 0.650 : 0.695;
        final gap = prof.manner == OralManner.affricate ? 0.010 : 0.018;
        tip = belowRoof(SagittalPoint(cx + 0.045, 0.360), gap);
        blade = belowRoof(SagittalPoint(cx, 0.345), gap);
        break;
      case OralManner.rhoticApproximant:
        // Đầu lưỡi cong lên hướng sau lợi NHƯNG không chạm ngạc; thân bầu lên.
        tip = belowRoof(const SagittalPoint(0.680, 0.405), 0.045);
        blade = belowRoof(const SagittalPoint(0.600, 0.420), 0.060);
        dorsum = belowRoof(const SagittalPoint(0.450, 0.440), 0.060);
        subTip = const SagittalPoint(0.700, 0.485);
        break;
      case OralManner.palatalConsonant:
        blade = belowRoof(const SagittalPoint(0.585, 0.316), 0.004);
        tip = belowRoof(const SagittalPoint(0.690, 0.355), 0.016);
        dorsum = belowRoof(const SagittalPoint(0.470, 0.370), 0.030);
        contactKind = SagittalContactKind.palatal;
        contactPoint = blade;
        break;
      case OralManner.velarStop:
      case OralManner.velarNasal:
        dorsum = prof.manner == OralManner.velarNasal
            ? const SagittalPoint(0.390, 0.360)
            : belowRoof(const SagittalPoint(0.402, 0.332), 0.003);
        blade = const SagittalPoint(0.565, 0.485);
        tip = const SagittalPoint(0.720, 0.520);
        contactKind = SagittalContactKind.velar;
        contactPoint = dorsum;
        break;
      case OralManner.velarFricative:
        dorsum = belowRoof(const SagittalPoint(0.410, 0.356), 0.022);
        blade = const SagittalPoint(0.565, 0.495);
        tip = const SagittalPoint(0.720, 0.525);
        break;
      case OralManner.vowel:
      case OralManner.glide:
        final ipa = prof.cleanIpa;
        final isHighFront =
            ipa == 'i' || ipa == 'ɪ' || ipa == 'y' || ipa == 'j';
        final isHighBack = ipa == 'u' ||
            ipa == 'ʊ' ||
            ipa == 'ɯ' ||
            ipa == 'w' ||
            (ipa.isEmpty && resolvedViseme == VisemeId.ou);
        final isLow = ipa == 'a' ||
            ipa == 'ɐ' ||
            ipa == 'ɑ' ||
            ipa == 'æ' ||
            ipa == 'ɒ' ||
            (ipa.isEmpty && resolvedViseme == VisemeId.aa);
        final isFrontMid = ipa == 'e' ||
            ipa == 'ɛ' ||
            (ipa.isEmpty && resolvedViseme == VisemeId.e);
        final isBackMid = ipa == 'o' || ipa == 'ɔ' || ipa == 'ɤ' || ipa == 'ʌ';
        if (isHighFront) {
          blade = belowRoof(const SagittalPoint(0.620, 0.340), 0.020);
          tip = belowRoof(const SagittalPoint(0.720, 0.410), 0.050);
          dorsum = belowRoof(const SagittalPoint(0.460, 0.405), 0.045);
        } else if (isHighBack) {
          dorsum = belowRoof(const SagittalPoint(0.435, 0.355), 0.025);
          blade = const SagittalPoint(0.575, 0.450);
          tip = const SagittalPoint(0.715, 0.520);
        } else if (isLow) {
          dorsum = const SagittalPoint(0.445, 0.555);
          blade = const SagittalPoint(0.590, 0.555);
          tip = const SagittalPoint(0.735, 0.540);
        } else if (isFrontMid) {
          blade = belowRoof(const SagittalPoint(0.615, 0.395), 0.045);
          tip = const SagittalPoint(0.725, 0.495);
          dorsum = belowRoof(const SagittalPoint(0.455, 0.455), 0.070);
        } else if (isBackMid) {
          dorsum = belowRoof(const SagittalPoint(0.440, 0.420), 0.055);
          blade = const SagittalPoint(0.580, 0.500);
          tip = const SagittalPoint(0.725, 0.525);
        } else {
          final tb = rig.tongueBack.clamp(0.0, 1.0);
          final tt = rig.tongueTip.clamp(0.0, 1.0);
          dorsum = belowRoof(
            SagittalPoint(0.445, 0.545 - 0.17 * tb),
            0.030,
          );
          tip = belowRoof(
            SagittalPoint(0.730, 0.535 - 0.10 * tt),
            0.045,
          );
        }
        // Độ mở hàm kéo phần trước–dưới lưỡi đi xuống (gốc lưỡi gần như giữ).
        final drop = open * 0.105;
        tip = SagittalPoint(tip.x - drop * 0.08, tip.y + drop * 0.85);
        blade = SagittalPoint(blade.x, blade.y + drop * 0.45);
        dorsum = SagittalPoint(dorsum.x, dorsum.y + drop * 0.20);
        break;
      case OralManner.bilabialClosure:
        contactKind = SagittalContactKind.bilabial;
        contactPoint = upperLip[2].lerpTo(lowerLip[1], 0.5);
        break;
      case OralManner.labiodentalFricative:
        contactKind = SagittalContactKind.labiodental;
        contactPoint = upperTooth.incisalOuter.lerpTo(lowerLip[2], 0.45);
        break;
      case OralManner.silence:
        break;
    }

    // Phần mặt dưới lưỡi đi theo hàm dưới nhiều hơn lưng lưỡi.
    final jawDrop = open * 0.115;
    subTip =
        SagittalPoint(subTip.x - jawDrop * 0.10, subTip.y + jawDrop * 0.95);
    subMid = SagittalPoint(subMid.x, subMid.y + jawDrop * 0.85);
    baseLow = SagittalPoint(baseLow.x, baseLow.y + jawDrop * 0.35);
    root = SagittalPoint(root.x, root.y + jawDrop * 0.12);

    final upperFace = _clampAll(<SagittalPoint>[
      const SagittalPoint(0.240, 0.250),
      const SagittalPoint(0.440, 0.165),
      const SagittalPoint(0.660, 0.180),
      const SagittalPoint(0.775, 0.245), // sống mũi
      const SagittalPoint(0.848, 0.335), // chóp mũi
      const SagittalPoint(0.800, 0.392), // chân mũi / nhân trung
      upperLip.first,
      ...upperLip.skip(1),
    ]);

    return SagittalOralGeometry(
      profile: prof,
      jawAngleRad: angle,
      pharynxWall: pharynx,
      hardPalate: palate,
      velum: _clampAll(velum),
      nasalPortOpen: nasalOpen,
      upperFaceProfile: upperFace,
      upperLip: upperLip,
      lowerLip: lowerLip,
      mandible: mandible,
      upperIncisor: upperTooth,
      lowerIncisor: lowerTooth,
      tongueDorsum: _clampAll(<SagittalPoint>[root, dorsum, blade, tip]),
      tongueVentral: _clampAll(<SagittalPoint>[subTip, subMid, baseLow]),
      contactKind: contactKind,
      contactPoint: contactPoint?.clamped(),
    );
  }

  static VisemeId _inferViseme(ArticulatoryRig7 r, ArticulatoryMeta? meta) {
    if (isSilentArticulatoryRigValue(r) && meta == null) return VisemeId.sil;
    if (r.lipPress > 0.45) return VisemeId.pp;
    if (r.lipBite > 0.35) return VisemeId.ff;
    if (meta?.tonguePlace == TonguePlace.interdental) return VisemeId.th;
    if (r.tongueTip > 0.65) return VisemeId.th;
    if (r.tongueBack > 0.55 && r.tongueTip < 0.35) return VisemeId.kk;
    if (r.tongueTip > 0.35) return VisemeId.dd;
    if (r.lipRound > 0.55) return r.jawOpen > 0.45 ? VisemeId.oh : VisemeId.ou;
    if (r.lipSpread > 0.40) return VisemeId.e;
    return r.jawOpen > 0.45 ? VisemeId.aa : VisemeId.ih;
  }

  static bool isSilentArticulatoryRigValue(ArticulatoryRig7 r) =>
      r.jawOpen < 0.025 &&
      r.lipRound < 0.04 &&
      r.lipSpread < 0.04 &&
      r.lipPress < 0.04 &&
      r.lipBite < 0.04 &&
      r.tongueTip < 0.04 &&
      r.tongueBack < 0.04;
}

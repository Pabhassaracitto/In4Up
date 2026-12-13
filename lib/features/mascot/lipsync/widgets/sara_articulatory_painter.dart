// lib/features/mascot/lipsync/widgets/sara_articulatory_painter.dart
//
// LS-P0-4 / PLAN-065 — Renderer R0-Vector + Chân dung 5 diện mạo linh vật +
// Khẩu hình 3D Pixar/Sứ 7 kênh + Cử chỉ đồng hành 2.5D kiểu Grok Companion:
//   * front (chính diện):
//       - Hiển thị chân dung Retina của 1 trong 5 diện mạo chính thức
//         (`MascotSkin`) trên nền tối liền mạch `skin.portraitBgColor`, kết hợp
//         biến đổi đầu 2.5D (nghiêng, gật nhịp âm tiết, rướn người), chớp mắt
//         sinh học tự nhiên, má ửng ấm, đôi bàn tay đồng hành 2.5D và khoang
//         miệng 3D (môi trên Cupid, đệm môi dưới bắt sáng, răng cửa, lưỡi 3D).
//       - Khi `rig` ở trạng thái nghỉ (`sil`) và `pose.isRest` → giữ nguyên
//         100% nụ cười gốc sắc nét trên chân dung WebP.
//   * sagittal (mặt cắt dọc): lưỡi chạm răng/lợi/ngạc mềm — dạy phát âm trực
//     quan (phân biệt TH lưỡi giữa răng vs DD lưỡi chạm lợi, kk gốc lưỡi nâng).
//
// Painter chỉ vẽ hình (không vẽ chữ — nhãn IPA/viseme do widget cha vẽ,
// tránh i18n trong painter). Kích thước khóa theo dp, không phình theo
// fontScale. 0 Ticker trong Painter — animation do Stage/Avatar lái khi nói.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../../../core/language/localized_material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../mascot_skin_preference.dart';
import '../../mascot_conversation_view.dart';
import '../domain/articulatory_rig.dart';
import '../domain/sagittal_oral_geometry.dart';
import '../domain/sagittal_tongue_contour.dart';
import '../domain/sara_expressive_rig.dart';
import '../domain/viseme_event.dart';
import 'sara_portrait_mesh.dart';
import 'sara_tail_motion.dart';

/// Góc nhìn của renderer R0.
enum SaraArticulatoryMode {
  /// Chính diện — chân dung linh vật + khẩu hình 3D + cử chỉ biểu cảm.
  front,

  /// Mặt cắt dọc khoang miệng — thấy vị trí đầu lưỡi / gốc lưỡi / răng.
  sagittal,
}

// Màu thương hiệu Sara — khớp mascot widgets.
const Color _kMidnight = Color(0xFF06121E);
const Color _kJade = Color(0xFF53D6BD);
const Color _kGold = Color(0xFFF4C95D);
const Color _kIvory = Color(0xFFF8F4EA);

// Màu chức năng khoang miệng & môi sứ / Pixar 3D.
const Color _kMouthDark = Color(0xFF280E12);
const Color _kPorcelainCavity = Color(0xFF172C3A);
const Color _kTongue = Color(0xFFE99597);
const Color _kTongueDeep = Color(0xFFC2646A);
const Color _kPorcelainTongue = Color(0xFFD08680);
const Color _kPorcelainTongueDeep = Color(0xFFA55E5A);

bool isSilentArticulatoryRig(ArticulatoryRig7 r) =>
    r.jawOpen < 0.025 &&
    r.lipRound < 0.04 &&
    r.lipSpread < 0.04 &&
    r.lipPress < 0.04 &&
    r.lipBite < 0.04 &&
    r.tongueTip < 0.04 &&
    r.tongueBack < 0.04;

final Float64List _kIdentityMatrix4 = Float64List.fromList(<double>[
  1,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  1,
]);

/// Painter khẩu hình & nét mặt biểu cảm của Sara theo [ArticulatoryRig7] + [SaraExpressivePose].
class SaraArticulatoryPainter extends CustomPainter {
  final ArticulatoryRig7 rig;
  final SaraArticulatoryMode mode;
  final MascotSkin skin;
  final bool overlayOnPortrait;
  final SaraExpressivePose pose;

  /// Viseme & metadata cấu âm chính xác của âm vị hiện hành (ADR-0100 D6/D7).
  /// `null` → suy ra từ 7 kênh [rig] nên mọi call site cũ tương thích 100%.
  final VisemeId? viseme;
  final ArticulatoryMeta? articulation;

  /// Continuous anatomy supplied by the animation/media driver.
  final SagittalOralGeometry? geometry;

  /// Ảnh `ui.Image` đã giải mã của chân dung 512×512 để biến dạng trực tiếp
  /// môi trên, môi dưới, má lúm và cằm 3D trên GPU kiểu Live2D.
  final ui.Image? portraitImage;

  const SaraArticulatoryPainter({
    required this.rig,
    this.mode = SaraArticulatoryMode.front,
    this.skin = MascotSkin.originLotusBoy,
    this.overlayOnPortrait = false,
    this.pose = SaraExpressivePose.rest,
    this.viseme,
    this.articulation,
    this.geometry,
    this.portraitImage,
  });

  /// Hình học mặt cắt dọc thuần (cũng cung cấp `OralMannerProfile` cho chính diện).
  SagittalOralGeometry resolveOralGeometry() =>
      geometry ??
      SagittalOralGeometry.sample(
        rig,
        viseme: viseme,
        meta: articulation,
      );

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    switch (mode) {
      case SaraArticulatoryMode.front:
        if (overlayOnPortrait) {
          final img = portraitImage;
          if (img != null && (!isSilentArticulatoryRig(rig) || !pose.isRest)) {
            _paintLive2DPortraitMesh(canvas, size, img);
          } else {
            _paintExpressiveEyesAndCheeks(canvas, size);
            _paintPortraitMouth(canvas, size);
          }
        } else {
          _paintVectorFront(canvas, size);
        }
      case SaraArticulatoryMode.sagittal:
        _paintSagittal(canvas, size);
    }
  }

  @override
  bool shouldRepaint(covariant SaraArticulatoryPainter oldDelegate) =>
      oldDelegate.geometry != geometry ||
      oldDelegate.rig != rig ||
      oldDelegate.mode != mode ||
      oldDelegate.skin != skin ||
      oldDelegate.overlayOnPortrait != overlayOnPortrait ||
      oldDelegate.pose != pose ||
      oldDelegate.viseme != viseme ||
      oldDelegate.articulation != articulation ||
      !identical(oldDelegate.portraitImage, portraitImage);

  // ── Live2D Split-Seam GPU Facial Mesh (dung hợp 100% chân dung 3D thật) ──

  void _paintLive2DPortraitMesh(Canvas canvas, Size size, ui.Image image) {
    final warm = skin.isWarmPalette;
    final tongueColor = warm ? _kTongue : _kPorcelainTongue;
    final tongueDeep = warm ? _kTongueDeep : _kPorcelainTongueDeep;
    final seamColor = warm ? const Color(0xFF7B3528) : const Color(0xFF2B4656);
    final rimHighlight =
        warm ? const Color(0xFFFFE2D8) : const Color(0xFFEAF7FF);

    // 1. Nền tối chuẩn đo từ góc ảnh để biên cằm hạ xuống không lộ viền.
    //    Với mẫu tách nền trong suốt (`hasTransparentCutout == true`), tuyệt đối
    //    không vẽ mảng nền đặc phía sau để giữ vùng quanh linh vật thoáng 100%.
    if (!skin.hasTransparentCutout) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = skin.portraitBgColor,
      );
    }

    final mesh = SaraPortraitMeshGeometry.build(
      skin: skin,
      canvasSize: size,
      imageWidth: image.width.toDouble(),
      imageHeight: image.height.toDouble(),
      rig: rig,
      pose: pose,
    );

    // 2. Lớp trong khoang miệng 3D (chỉ vẽ khi khe môi thực sự hé mở > 0.45 px,
    //    nằm DƯỚI lưới môi 3D thật của nhân vật nên hòa quyện tự nhiên 100%).
    if (mesh.apertureHeight > 0.45 && mesh.upperLipPoints.length >= 3) {
      final overlap = math.max(1.1, size.width * 0.008);
      final expandedHole = _buildExpandedAperturePath(
        mesh.upperLipPoints,
        mesh.lowerLipPoints,
        overlap,
      );
      final holeBounds = expandedHole.getBounds();

      canvas.save();
      canvas.clipPath(expandedHole);

      // 2a. Vòm họng 3D ấm áp (subsurface scattering tự nhiên, không đen gắt).
      final cavityTop =
          warm ? const Color(0xFF3A1618) : const Color(0xFF142634);
      final cavityBottom =
          warm ? const Color(0xFF562224) : const Color(0xFF243C4C);
      canvas.drawRect(
        holeBounds,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [cavityTop, cavityBottom],
          ).createShader(holeBounds),
      );

      final cx = mesh.mouthCenterPx.dx;
      final cy = mesh.mouthCenterPx.dy;
      final apH = mesh.apertureHeight;
      final apW = mesh.mouthWidthPx;

      // 2b. Lưỡi & khoang trong theo phương thức cấu âm (ADR-0100 D6).
      final prof = resolveOralGeometry().profile;
      _paintMannerInterior(
        canvas: canvas,
        profile: prof,
        cx: cx,
        cy: cy,
        apertureW: apW,
        apertureH: apH,
        topY: holeBounds.top,
        bottomY: holeBounds.bottom,
        tongueColor: tongueColor,
        tongueDeep: tongueDeep,
        cavityShade: cavityBottom,
        size: size,
      );

      // 2c & 2d. Hàm răng giải phẫu Pixar 3D:
      //   - Cung 6 răng cửa & răng nanh HÀM TRÊN gắn CỐ ĐỊNH 100% vào xương hàm
      //     trên (`skullCx`, `restMouthY`, `archW` không bao giờ nhấp nhô lên
      //     xuống hay co giãn bề ngang khi đổi giữa Chu tròn / Bè khóe / Mở hàm);
      //     chỉ lộ/khuất tự nhiên theo chuyển động vén–che của đôi môi 3D.
      //   - Răng cửa HÀM DƯỚI bám theo biên độ hạ xương hàm dưới (`jawDropPx`).
      _paintSkullAnchoredDentition(
        canvas: canvas,
        size: size,
        cavityTop: cavityTop,
        cavityBottom: cavityBottom,
        prof: prof,
      );

      canvas.restore();
    }

    // 3. Vẽ lưới tam giác chân dung 3D thật trên GPU (môi thật, má lúm & cằm thật co giãn!).
    final imageShader = ui.ImageShader(
      image,
      TileMode.clamp,
      TileMode.clamp,
      _kIdentityMatrix4,
      filterQuality: FilterQuality.medium,
    );
    canvas.drawVertices(
      mesh.vertices,
      BlendMode.srcOver,
      Paint()
        ..shader = imageShader
        ..isAntiAlias = true,
    );

    // 4. Viền bóng niêm mạc mềm, vành chu tròn 3D (/uː/), điểm chạm răng–môi (/f, v/)
    //    & rãnh mím môi (/p, b, m/) giúp khoang miệng và đôi môi 3D hòa làm một.
    if (mesh.apertureHeight > 0.45) {
      canvas.drawPath(
        mesh.mouthAperturePath,
        Paint()
          ..color = seamColor.withValues(
            alpha: 0.44 + 0.20 * rig.lipRound.clamp(0.0, 1.0),
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(
            0.9,
            size.width * (0.0065 + 0.0045 * rig.lipRound.clamp(0.0, 1.0)),
          )
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );

      final midIdx = mesh.lowerLipPoints.length ~/ 2;
      if (rig.lipRound > 0.35 &&
          midIdx >= 2 &&
          midIdx + 2 < mesh.lowerLipPoints.length) {
        // Vành đệm môi chu tròn ấm áp nhô nhẹ về phía trước ở /uː, o/ (không vẽ vệt trắng gắt).
        final rAmt = rig.lipRound.clamp(0.0, 1.0);
        final uL = mesh.upperLipPoints[midIdx - 2];
        final uM = mesh.upperLipPoints[midIdx];
        final uR = mesh.upperLipPoints[midIdx + 2];
        final lL = mesh.lowerLipPoints[midIdx - 2];
        final lM = mesh.lowerLipPoints[midIdx];
        final lR = mesh.lowerLipPoints[midIdx + 2];
        final dyPout = size.height * 0.0075;
        final upCushion = Path()
          ..moveTo(uL.dx, uL.dy - dyPout * 0.5)
          ..quadraticBezierTo(
              uM.dx, uM.dy - dyPout * 0.95, uR.dx, uR.dy - dyPout * 0.5);
        final loCushion = Path()
          ..moveTo(lL.dx, lL.dy + dyPout * 0.6)
          ..quadraticBezierTo(
              lM.dx, lM.dy + dyPout * 1.10, lR.dx, lR.dy + dyPout * 0.6);
        final warmVermilion = Color.lerp(seamColor, rimHighlight, 0.45)!;
        final poutPaint = Paint()
          ..color = warmVermilion.withValues(alpha: 0.28 * rAmt)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, size.width * 0.008)
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(upCushion, poutPaint);
        canvas.drawPath(loCushion, poutPaint);
      } else if (rig.lipBite > 0.35 &&
          midIdx >= 3 &&
          midIdx + 3 < mesh.lowerLipPoints.length) {
        // Bóng chạm răng cửa trên đặt nhẹ lên mép trong/giữa môi dưới ở /f, v/.
        final bAmt = rig.lipBite.clamp(0.0, 1.0);
        final pL = mesh.lowerLipPoints[midIdx - 3];
        final pM = mesh.lowerLipPoints[midIdx];
        final pR = mesh.lowerLipPoints[midIdx + 3];
        final contactLine = Path()
          ..moveTo(pL.dx, pL.dy + 0.5)
          ..quadraticBezierTo(pM.dx, pM.dy + 1.0, pR.dx, pR.dy + 0.5);
        canvas.drawPath(
          contactLine,
          Paint()
            ..color = seamColor.withValues(alpha: 0.52 * bAmt)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.0, size.width * 0.006)
            ..strokeCap = StrokeCap.round,
        );
      }

      // Ánh ẩm nhẹ tự nhiên trên lòng môi dưới thật khi đang mở lời.
      if (midIdx >= 2 && midIdx + 2 < mesh.lowerLipPoints.length) {
        final pL = mesh.lowerLipPoints[midIdx - 2];
        final pM = mesh.lowerLipPoints[midIdx];
        final pR = mesh.lowerLipPoints[midIdx + 2];
        final dyGloss = size.height * 0.010;
        final glossPath = Path()
          ..moveTo(pL.dx, pL.dy + dyGloss * 0.85)
          ..quadraticBezierTo(
              pM.dx, pM.dy + dyGloss * 1.15, pR.dx, pR.dy + dyGloss * 0.85);
        canvas.drawPath(
          glossPath,
          Paint()
            ..color = rimHighlight.withValues(alpha: 0.28)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(0.9, size.width * 0.006)
            ..strokeCap = StrokeCap.round,
        );
      }
    } else if (rig.lipPress > 0.15 && mesh.upperLipPoints.length >= 3) {
      // Mím kín đôi môi /p, b, m/: nhấn rõ đường ép đôi môi + ánh căng đệm môi dưới.
      final pAmt = rig.lipPress.clamp(0.0, 1.0);
      final pressPath = Path()
        ..moveTo(mesh.upperLipPoints.first.dx, mesh.upperLipPoints.first.dy);
      for (var i = 1; i < mesh.upperLipPoints.length; i++) {
        pressPath.lineTo(mesh.upperLipPoints[i].dx, mesh.upperLipPoints[i].dy);
      }
      canvas.drawPath(
        pressPath,
        Paint()
          ..color =
              seamColor.withValues(alpha: (0.28 + 0.34 * pAmt).clamp(0.0, 0.72))
          ..style = PaintingStyle.stroke
          ..strokeWidth =
              math.max(1.2, size.width * 0.0085 * (0.85 + 0.35 * pAmt))
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      final midIdx = mesh.lowerLipPoints.length ~/ 2;
      if (midIdx >= 2 && midIdx + 2 < mesh.lowerLipPoints.length) {
        final lL = mesh.lowerLipPoints[midIdx - 2];
        final lM = mesh.lowerLipPoints[midIdx];
        final lR = mesh.lowerLipPoints[midIdx + 2];
        final rollHighlight = Path()
          ..moveTo(lL.dx, lL.dy + size.height * 0.007)
          ..quadraticBezierTo(
            lM.dx,
            lM.dy + size.height * 0.010,
            lR.dx,
            lR.dy + size.height * 0.007,
          );
        canvas.drawPath(
          rollHighlight,
          Paint()
            ..color = rimHighlight.withValues(alpha: 0.26 * pAmt)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(0.9, size.width * 0.0055)
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // 5. Má ửng ấm & hoàn tất khép mí mắt mềm mại khi chớp sâu (> 0.15).
    _paintExpressiveEyesAndCheeks(canvas, size);
  }

  Path _buildExpandedAperturePath(
    List<Offset> upper,
    List<Offset> lower,
    double pad,
  ) =>
      buildSymmetricAperturePath(upper, lower, pad: pad);

  /// Khoang miệng chính diện phân biệt theo phương thức cấu âm: máng xì hẹp,
  /// /l/ chạm lợi hạ trục giữa, /ɹ/ bầu lùi sau, /k,g,ŋ/ bóng ngạc mềm, TH dẹt.
  void _paintMannerInterior({
    required Canvas canvas,
    required OralMannerProfile profile,
    required double cx,
    required double cy,
    required double apertureW,
    required double apertureH,
    required double topY,
    required double bottomY,
    required Color tongueColor,
    required Color tongueDeep,
    required Color cavityShade,
    required Size size,
  }) {
    if (geometry != null) {
      // Project the same tongue landmarks into the frontal cavity. No manner
      // switch: tip/blade/dorsum retain their trajectories at phoneme borders.
      final g = geometry!;
      final tip = g.tongueDorsum.last;
      final blade = g.tongueDorsum[2];
      final back = g.tongueDorsum[1];
      final lift = ((0.60 - math.min(tip.y, blade.y)) / 0.28).clamp(0.0, 1.0);
      final backLift = ((0.55 - back.y) / 0.24).clamp(0.0, 1.0);
      final protrusion = ((tip.x - 0.75) / 0.06).clamp(0.0, 1.0);
      final rect = Rect.fromCenter(
        center: Offset(
            cx, bottomY + apertureH * (0.22 - 0.62 * lift - 0.14 * backLift)),
        width: apertureW * (0.70 - 0.16 * protrusion),
        height: math.max(1.0, apertureH * (0.72 + 0.16 * protrusion)),
      );
      canvas.drawOval(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tongueColor, tongueDeep, cavityShade],
              stops: const [0, 0.65, 1],
            ).createShader(rect));
      return;
    }
    final apW = apertureW;
    final apH = apertureH;
    Shader tongueShader(Rect rect, {bool flip = false}) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: flip ? [tongueDeep, tongueColor] : [tongueColor, tongueDeep],
        ).createShader(rect);

    switch (profile.manner) {
      case OralManner.sibilantFricative:
      case OralManner.affricate:
        // Rãnh xì /s,z,ʃ,ʒ/ & pha xả /tʃ/: hai hàm răng gần khít, chỉ còn khe
        // ngang hẹp ở giữa; lưỡi nằm thấp phía sau không phồng thành bầu lớn.
        final floorRect = Rect.fromCenter(
          center: Offset(cx, bottomY + apH * 0.18),
          width: apW * 0.62,
          height: math.max(2.0, apH * 0.42),
        );
        canvas.drawOval(
          floorRect,
          Paint()..shader = tongueShader(floorRect, flip: true),
        );
        final grooveW =
            apW * (profile.place == TonguePlace.palatal ? 0.52 : 0.34);
        final grooveRect = Rect.fromCenter(
          center: Offset(cx, cy),
          width: grooveW,
          height: math.max(1.2, apH * 0.16),
        );
        canvas.drawOval(grooveRect, Paint()..color = cavityShade);
        return;
      case OralManner.interdentalFricative:
        // TH (/θ, ð/): đầu lưỡi chạm nhẹ mặt sau / rìa răng cửa trên tạo khe xát
        // hẹp (hé nhẹ sau mép răng, không thè lưỡi quá lộ).
        final tipRect = Rect.fromCenter(
          center: Offset(cx, topY + apH * 0.56),
          width: apW * 0.42,
          height: math.max(2.0, apH * 0.38),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(tipRect, Radius.circular(apH * 0.20)),
          Paint()..shader = tongueShader(tipRect),
        );
        return;
      case OralManner.lateralApproximant:
        // /l/: đầu lưỡi nâng chạm lợi, thân phía sau hạ trục giữa (hai bờ bên cao).
        final body = Rect.fromCenter(
          center: Offset(cx, cy + apH * 0.12),
          width: apW * 0.70,
          height: math.max(3.0, apH * 1.10),
        );
        canvas.save();
        canvas.drawOval(body, Paint()..shader = tongueShader(body));
        final sulcus = Path()
          ..moveTo(cx, topY + apH * 0.30)
          ..quadraticBezierTo(
            cx,
            cy + apH * 0.10,
            cx,
            bottomY - apH * 0.12,
          );
        canvas.drawPath(
          sulcus,
          Paint()
            ..color = tongueDeep.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(0.9, apW * 0.035)
            ..strokeCap = StrokeCap.round,
        );
        canvas.restore();
        return;
      case OralManner.rhoticApproximant:
        // /ɹ/: thân lưỡi bầu lùi sâu, hẹp hơn & không vươn đầu lên răng.
        final bunch = Rect.fromCenter(
          center: Offset(cx, bottomY - apH * 0.05),
          width: apW * 0.58,
          height: math.max(3.0, apH * 0.92),
        );
        canvas.drawOval(
            bunch, Paint()..shader = tongueShader(bunch, flip: true));
        canvas.drawLine(
          Offset(cx, cy + apH * 0.10),
          Offset(cx, bottomY - apH * 0.10),
          Paint()
            ..color = tongueDeep.withValues(alpha: 0.45)
            ..strokeWidth = math.max(0.9, apW * 0.03)
            ..strokeCap = StrokeCap.round,
        );
        return;
      case OralManner.velarStop:
      case OralManner.velarNasal:
      case OralManner.velarFricative:
        // Velar: bóng tối vòm sau che phần gốc lưỡi nâng; phần thân trước thấp.
        final veil = Rect.fromLTWH(cx - apW * 0.5, topY, apW, apH * 0.46);
        canvas.drawRect(
          veil,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                cavityShade.withValues(alpha: 0.72),
                cavityShade.withValues(alpha: 0.0),
              ],
            ).createShader(veil),
        );
        final lowDome = Rect.fromCenter(
          center:
              Offset(cx, bottomY + apH * 0.10 - rig.tongueBack * apH * 0.12),
          width: apW * 0.66,
          height: math.max(2.6, apH * 0.66),
        );
        canvas.drawOval(
            lowDome, Paint()..shader = tongueShader(lowDome, flip: true));
        return;
      case OralManner.alveolarStop:
      case OralManner.alveolarNasal:
      case OralManner.palatalConsonant:
        if (rig.tongueTip > 0.30 || profile.place == TonguePlace.palatal) {
          final tipRect = Rect.fromCenter(
            center: Offset(cx, cy + apH * 0.05),
            width: apW * 0.66,
            height: math.max(3.0, apH * 1.02),
          );
          canvas.drawOval(tipRect, Paint()..shader = tongueShader(tipRect));
          return;
        }
        break;
      case OralManner.bilabialClosure:
      case OralManner.labiodentalFricative:
      case OralManner.silence:
        if (apH < size.height * 0.016 && rig.tongueBack <= 0.38) return;
        break;
      case OralManner.vowel:
      case OralManner.glide:
        break;
    }

    if (rig.tongueTip > 0.65) {
      final tipRect = Rect.fromCenter(
        center: Offset(cx, topY + apH * 0.52),
        width: apW * 0.60,
        height: math.max(2.6, apH * 0.80),
      );
      canvas.drawOval(tipRect, Paint()..shader = tongueShader(tipRect));
    } else if (rig.tongueTip > 0.32) {
      final tipRect = Rect.fromCenter(
        center: Offset(cx, cy + apH * 0.06),
        width: apW * 0.66,
        height: math.max(3.0, apH * 1.05),
      );
      canvas.drawOval(tipRect, Paint()..shader = tongueShader(tipRect));
    } else if (apH > size.height * 0.016 || rig.tongueBack > 0.38) {
      final backLift = rig.tongueBack * apH * 0.28;
      final tongueRect = Rect.fromCenter(
        center: Offset(cx, bottomY - apH * 0.14 - backLift),
        width: apW * 0.74,
        height: math.max(3.0, apH * 0.96),
      );
      canvas.drawOval(
        tongueRect,
        Paint()..shader = tongueShader(tongueRect, flip: true),
      );
    }
  }

  /// Vẽ cung 6 răng hàm trên gắn CỐ ĐỊNH vào xương sọ (maxilla) kèm khía kẽ
  /// răng tinh tế + vành răng cửa dưới bám theo xương hàm dưới (mandible).
  void _paintSkullAnchoredDentition({
    required Canvas canvas,
    required Size size,
    required Color cavityTop,
    required Color cavityBottom,
    required OralMannerProfile prof,
  }) {
    final skullCx = size.width * skin.mouthCenterX;
    final restMouthY = size.height * skin.mouthCenterY;
    final mouthRestW = size.width * skin.realMouthWidthRatio;

    final rawOpen = (rig.jawOpen * (1.0 - rig.lipPress)).clamp(0.0, 1.0);
    final biteSlit = 0.18 * rig.lipBite;
    final effectiveOpen = math.max(rawOpen, biteSlit).clamp(0.0, 1.0);
    final apertureNorm = skin.realMouthWidthRatio * 0.48 * effectiveOpen;
    final jawDropPx = 0.78 * apertureNorm * size.height;
    final roundClamp = rig.lipRound.clamp(0.0, 1.0);
    final biteClamp = rig.lipBite.clamp(0.0, 1.0);

    double smooth01(double x) {
      final t = x.clamp(0.0, 1.0);
      return t * t * (3 - 2 * t);
    }

    final visibility = 1 - smooth01((roundClamp - 0.25) / 0.40);
    canvas.saveLayer(Offset.zero & size,
        Paint()..color = Colors.white.withValues(alpha: visibility));
    final lowVisibility = (1 - smooth01((biteClamp - 0.15) / 0.35)) *
        smooth01(math.max(effectiveOpen, rig.lipSpread) / 0.30);
    canvas.saveLayer(Offset.zero & size,
        Paint()..color = Colors.white.withValues(alpha: lowVisibility));
    {
      final lowW = mouthRestW * 0.60;
      final lowIncisalY = math.max(
        restMouthY + size.height * 0.0095,
        restMouthY + jawDropPx * 0.78,
      );
      final lowH = mouthRestW * 0.16;
      final lowPath = Path();
      const nLo = 18;
      for (var i = 0; i <= nLo; i++) {
        final t = (i / nLo) * 2.0 - 1.0;
        final px = skullCx + t * lowW * 0.5;
        final py = lowIncisalY - lowH * 0.12 * (t * t);
        if (i == 0) {
          lowPath.moveTo(px, py);
        } else {
          lowPath.lineTo(px, py);
        }
      }
      lowPath
        ..lineTo(skullCx + lowW * 0.5, lowIncisalY + lowH)
        ..lineTo(skullCx - lowW * 0.5, lowIncisalY + lowH)
        ..close();

      final lowBounds = Rect.fromLTWH(
        skullCx - lowW * 0.5,
        lowIncisalY - lowH * 0.15,
        lowW,
        lowH * 1.15,
      );
      final lowSide = Color.lerp(const Color(0xFFE8E0D4), cavityBottom, 0.32)!;
      canvas.drawPath(
        lowPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              lowSide,
              const Color(0xFFE8E0D4),
              const Color(0xFFE8E0D4),
              lowSide,
            ],
            stops: const [0.0, 0.25, 0.75, 1.0],
          ).createShader(lowBounds),
      );
      final loGroovePaint = Paint()
        ..color = const Color(0xFF9B8278).withValues(alpha: 0.25)
        ..strokeWidth = math.max(0.6, size.width * 0.0028);
      for (final uDiv in const [-0.50, -0.17, 0.17, 0.50]) {
        final gx = skullCx + uDiv * lowW * 0.5;
        final gy = lowIncisalY - lowH * 0.12 * (uDiv * uDiv);
        canvas.drawLine(
          Offset(gx, gy + 0.4),
          Offset(gx, gy + lowH * 0.60),
          loGroovePaint,
        );
      }
    }

    canvas.restore();

    // B. Cung 6 răng cửa & răng nanh hàm trên — CỐ ĐỊNH TUYỆT ĐỐI VÀO XƯƠNG SỌ!
    final archW = mouthRestW * 0.78;
    final incisalMidY = restMouthY + size.height * 0.0046;
    final crownH = mouthRestW * 0.26;
    final gumY = incisalMidY - crownH;

    double upperIncisalY(double tNorm) {
      final at = tNorm.abs();
      // Đường cong cười tự nhiên (consonant smile arc): 2 răng cửa giữa dài nhất,
      // răng cửa bên & răng nanh vuốt nhẹ lên theo cung hàm 3D.
      final arcLift = crownH * 0.20 * math.pow(at, 1.8).toDouble();
      final latStep = at > 0.43 ? crownH * 0.048 : 0.0;
      var notch = 0.0;
      for (final dv in const [0.0, 0.43, 0.78]) {
        final dist = dv > 0 ? (at - dv).abs() : tNorm.abs();
        if (dist < 0.055) {
          notch = math.max(notch, crownH * 0.042 * (1.0 - dist / 0.055));
        }
      }
      return incisalMidY - arcLift - latStep - notch;
    }

    final archPath = Path()..moveTo(skullCx - archW * 0.5, gumY);
    archPath.lineTo(skullCx + archW * 0.5, gumY);
    const nUp = 36;
    for (var s = nUp; s >= 0; s--) {
      final t = -1.0 + 2.0 * (s / nUp);
      archPath.lineTo(skullCx + t * archW * 0.5, upperIncisalY(t));
    }
    archPath.close();

    final archBounds = Rect.fromLTWH(
      skullCx - archW * 0.5,
      gumY,
      archW,
      crownH * 1.05,
    );
    final buccalShade = Color.lerp(_kIvory, cavityBottom, 0.30)!;
    canvas.drawPath(
      archPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [buccalShade, _kIvory, _kIvory, buccalShade],
          stops: const [0.0, 0.24, 0.76, 1.0],
        ).createShader(archBounds),
    );

    // Khía kẽ răng tinh tế (2 răng cửa giữa + 2 răng cửa bên + 2 răng nanh).
    canvas.save();
    canvas.clipPath(archPath);
    for (final dv in const [-0.78, -0.43, 0.0, 0.43, 0.78]) {
      final gx = skullCx + dv * archW * 0.5;
      final gyBot = upperIncisalY(dv);
      canvas.drawLine(
        Offset(gx, gumY),
        Offset(gx, gyBot),
        Paint()
          ..color =
              const Color(0xFFA2867A).withValues(alpha: dv == 0.0 ? 0.30 : 0.24)
          ..strokeWidth = math.max(0.65, size.width * 0.0030),
      );
    }

    // Bóng đổ tự nhiên của môi trên lên cổ răng; khi chu tròn môi (/u/, /o/),
    // vành môi nhô ra trước che khuất ánh sáng vào răng nên bóng đổ phủ sâu hơn.
    final shadowH = crownH *
        (0.38 + 0.82 * roundClamp - 0.14 * biteClamp).clamp(0.20, 1.25);
    final shadowRect =
        Rect.fromLTWH(skullCx - archW * 0.52, gumY, archW * 1.04, shadowH);
    canvas.drawRect(
      shadowRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            cavityTop.withValues(
              alpha: (0.22 + 0.72 * roundClamp - 0.10 * biteClamp)
                  .clamp(0.08, 0.95),
            ),
            cavityTop.withValues(alpha: (0.86 * roundClamp).clamp(0.0, 0.88)),
          ],
        ).createShader(shadowRect),
    );
    canvas.restore();
    canvas.restore();
  }

  // ── Chớp mắt tự nhiên & má ửng ấm trên chân dung 6 diện mạo ─────────────

  void _paintExpressiveEyesAndCheeks(Canvas canvas, Size size) {
    if (size.width < 32) return;

    // 1. Đôi má ửng hồng ấm áp khi nói / cười / chào.
    if (pose.cheekGlow > 0.04) {
      final blushY = size.height * (skin.mouthCenterY - 0.042);
      final blushOffsetX = size.width * 0.165;
      final blushR = size.width * 0.072;
      final blushColor = skin.isWarmPalette
          ? const Color(0xFFF28895)
          : const Color(0xFFF29B94);
      for (final sign in const [-1.0, 1.0]) {
        final center = Offset(size.width * 0.5 + sign * blushOffsetX, blushY);
        final rect = Rect.fromCircle(center: center, radius: blushR);
        canvas.drawCircle(
          center,
          blushR,
          Paint()
            ..shader = RadialGradient(
              colors: [
                blushColor.withValues(alpha: 0.24 * pose.cheekGlow),
                blushColor.withValues(alpha: 0.0),
              ],
            ).createShader(rect),
        );
      }
    }

    // 2. Mí mắt chớp khối cầu 3D đặc 100% (KHÔNG bán trong suốt, KHÔNG kéo hạ
    //    chân mày): mí trên khép xuống gặp mí dưới nhích nhẹ lên, kèm đường mi
    //    cong mềm đi theo bờ mí.
    if (pose.blinkAmount > 0.01) {
      final b = pose.blinkAmount.clamp(0.0, 1.0);
      final eyeW = size.width * skin.eyeWidthRatio;
      final eyeH = size.height * skin.eyeHeightRatio;
      final cy = size.height * skin.eyeCenterY;
      final seamY = cy + eyeH * 0.28;
      final topRim = cy - eyeH * 0.56;
      final botRim = cy + eyeH * 0.56;
      final upperEdgeMid = topRim + (seamY - topRim) * b;
      final lowerEdgeMid = botRim - (botRim - seamY) * (b * 0.90);
      final curveAmt = eyeH * (-0.20 * (1.0 - b) + 0.12 * b);
      final lashColor = skin.isWarmPalette
          ? const Color(0xFF281914)
          : const Color(0xFF1C343E);
      final creaseColor = Color.lerp(skin.eyelidColor, lashColor, 0.34)!;

      for (final eyeCxNorm in [skin.eyeLeftCx, skin.eyeRightCx]) {
        final ex = size.width * eyeCxNorm;
        final outerSign = eyeCxNorm < 0.5 ? -1.0 : 1.0;
        final socketRect = Rect.fromCenter(
          center: Offset(ex, cy),
          width: eyeW * 1.12,
          height: eyeH * 1.12,
        );
        final lidPaint = Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.0, -0.32),
            radius: 0.86,
            colors: [
              skin.skinBridgeTop,
              skin.eyelidColor,
              skin.skinBridgeBottom,
            ],
            stops: const [0.0, 0.68, 1.0],
          ).createShader(socketRect);

        canvas.save();
        canvas.clipPath(Path()..addOval(socketRect));

        // Bầu mí trên đặc 100% quét từ bờ trên xuống đường khép mí.
        final upperPath = Path()
          ..moveTo(ex - eyeW * 0.64, topRim - eyeH * 0.28)
          ..lineTo(ex + eyeW * 0.64, topRim - eyeH * 0.28);
        const kSteps = 18;
        final lashPts = <Offset>[];
        for (var k = kSteps; k >= 0; k--) {
          final t = k / kSteps;
          final px = ex + (t - 0.5) * eyeW * 1.18;
          final arch = math.sin(math.pi * t);
          final cornerY = topRim + (seamY - topRim) * b * 0.88;
          final py = cornerY * (1.0 - arch) + (upperEdgeMid + curveAmt) * arch;
          upperPath.lineTo(px, py);
          if ((px - ex).abs() <= eyeW * 0.52) {
            lashPts.add(Offset(px, py));
          }
        }
        upperPath.close();
        canvas.drawPath(upperPath, lidPaint);

        // Mí dưới nhích nhẹ lên tự nhiên khi khép mắt.
        if (b > 0.12) {
          final lowerPath = Path()
            ..moveTo(ex - eyeW * 0.64, botRim + eyeH * 0.28)
            ..lineTo(ex + eyeW * 0.64, botRim + eyeH * 0.28);
          for (var k = kSteps; k >= 0; k--) {
            final t = k / kSteps;
            final px = ex + (t - 0.5) * eyeW * 1.18;
            final arch = math.sin(math.pi * t);
            final py =
                botRim * (1.0 - arch) + (lowerEdgeMid + curveAmt * 0.65) * arch;
            lowerPath.lineTo(px, py);
          }
          lowerPath.close();
          canvas.drawPath(lowerPath, lidPaint);
        }

        // Nếp mí trên dịu nhẹ khi mắt gần khép.
        if (b > 0.45) {
          final creasePath = Path()
            ..moveTo(ex - eyeW * 0.42, cy - eyeH * 0.04)
            ..quadraticBezierTo(
              ex,
              cy - eyeH * 0.44,
              ex + eyeW * 0.42,
              cy - eyeH * 0.04,
            );
          canvas.drawPath(
            creasePath,
            Paint()
              ..color = creaseColor.withValues(alpha: 0.42 * b)
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(0.8, size.width * 0.0055)
              ..strokeCap = StrokeCap.round,
          );
        }

        canvas.restore();

        // Đường lông mi cong mượt chạy đúng theo bờ mí trên đang khép + mi rèm đuôi mắt.
        if (lashPts.length >= 2) {
          final lashStrokeW = math.max(1.2, eyeH * 0.075);
          final lashPath = Path()..moveTo(lashPts.first.dx, lashPts.first.dy);
          for (final p in lashPts.skip(1)) {
            lashPath.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(
            lashPath,
            Paint()
              ..color = lashColor.withValues(alpha: 0.92)
              ..style = PaintingStyle.stroke
              ..strokeWidth = lashStrokeW
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round,
          );

          // Đuôi mi vuốt ngang thanh thoát ở khóe ngoài (tự nhiên cho cả nam & nữ).
          if (b > 0.30) {
            final anchor = outerSign < 0 ? lashPts.last : lashPts.first;
            final wingLen = eyeW * 0.065;
            final wingPath = Path()
              ..moveTo(anchor.dx, anchor.dy)
              ..quadraticBezierTo(
                anchor.dx + outerSign * wingLen * 0.60,
                anchor.dy + eyeH * 0.020 * b,
                anchor.dx + outerSign * wingLen,
                anchor.dy - eyeH * 0.018,
              );
            canvas.drawPath(
              wingPath,
              Paint()
                ..color = lashColor.withValues(alpha: 0.82 * b)
                ..style = PaintingStyle.stroke
                ..strokeWidth = math.max(1.0, lashStrokeW * 0.78)
                ..strokeCap = StrokeCap.round,
            );
          }
        }
      }
    }
  }

  // ── Chính diện 3D trên chân dung (7 kênh ArticulatoryRig7) ──────────────

  void _paintPortraitMouth(Canvas canvas, Size size) {
    if (size.width < 22 || isSilentArticulatoryRig(rig)) {
      // Trạng thái nghỉ (sil): giữ nguyên nụ cười sứ/Pixar gốc sắc nét.
      return;
    }

    final cx = size.width * skin.mouthCenterX;
    final cy = size.height * skin.mouthCenterY;
    final warm = skin.isWarmPalette;
    final cavityColor = warm ? _kMouthDark : _kPorcelainCavity;
    final tongueColor = warm ? _kTongue : _kPorcelainTongue;
    final tongueDeep = warm ? _kTongueDeep : _kPorcelainTongueDeep;
    final upperLipColor =
        warm ? const Color(0xFFD67867) : const Color(0xFF5D7E90);
    final lowerLipColor =
        warm ? const Color(0xFFE78E7B) : const Color(0xFF7798AA);
    final seamColor = warm ? const Color(0xFF8A3424) : const Color(0xFF2D495A);
    final rimHighlight =
        warm ? const Color(0xFFFFDDD2) : const Color(0xFFEAF7FF);

    final effectiveOpen =
        (rig.jawOpen * (1.0 - 0.86 * rig.lipPress)).clamp(0.0, 1.0);

    // 1. Miếng vá da 3D hòa tan hoàn toàn rãnh cười tĩnh trên ảnh gốc.
    final patchW = size.width * (skin.patchWidthRatio * 1.14);
    final patchH = patchW * (0.36 + 0.24 * effectiveOpen);
    final patchCenter = Offset(cx, cy + size.height * 0.008 * effectiveOpen);
    final patchRect = Rect.fromCenter(
      center: patchCenter,
      width: patchW,
      height: patchH,
    );
    final patchPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Color.lerp(skin.skinBridgeTop, skin.skinBridgeBottom, 0.38)!
              .withValues(alpha: 0.97),
          Color.lerp(skin.skinBridgeTop, skin.skinBridgeBottom, 0.65)!
              .withValues(alpha: 0.82),
          skin.skinBridgeBottom.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.58, 1.0],
      ).createShader(patchRect);
    canvas.save();
    canvas.translate(patchCenter.dx, patchCenter.dy);
    canvas.scale(1.0, patchH / patchW);
    canvas.drawCircle(Offset.zero, patchW * 0.5, patchPaint);
    canvas.restore();

    // Tỷ lệ ngang/dọc giải phẫu người thật:
    //   * lipSpread (E, ih, SS) kéo rộng khóe miệng
    //   * lipRound (oh, ou, CH, RR) chu tròn môi rõ nét
    final spreadFactor = 1.0 + 0.18 * rig.lipSpread - 0.30 * rig.lipRound;
    final baseHalfW = skin.realMouthWidthRatio * 0.46;
    final rx = (size.width * baseHalfW * spreadFactor).clamp(
      size.width * baseHalfW * 0.55,
      size.width * baseHalfW * 1.22,
    );

    // 2A. Mím môi sắc nét (PP: /p, b, m/) — khép dứt khoát hai vành môi.
    if (effectiveOpen < 0.085 && rig.lipBite < 0.35) {
      final pressWidth = rx * (1.02 - 0.14 * rig.lipPress);
      // Đệm môi dưới ép nhẹ tạo khối 3D.
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, cy + size.height * 0.009),
          width: pressWidth * 1.45,
          height: size.height * 0.014,
        ),
        Paint()..color = lowerLipColor.withValues(alpha: 0.42),
      );
      final seamPaint = Paint()
        ..color = seamColor
        ..style = PaintingStyle.stroke
        ..strokeWidth =
            math.max(1.3, size.width * (0.012 + 0.005 * rig.lipPress))
        ..strokeCap = StrokeCap.round;
      final path = Path()
        ..moveTo(cx - pressWidth, cy)
        ..quadraticBezierTo(
          cx,
          cy + size.height * (rig.lipPress > 0.45 ? 0.001 : 0.008),
          cx + pressWidth,
          cy,
        );
      canvas.drawPath(path, seamPaint);
      // Phản quang đệm môi dưới khi mím /p, b, m/.
      canvas.drawLine(
        Offset(cx - pressWidth * 0.58, cy + size.height * 0.010),
        Offset(cx + pressWidth * 0.58, cy + size.height * 0.010),
        Paint()
          ..color = rimHighlight.withValues(alpha: 0.48)
          ..strokeWidth = math.max(0.9, size.width * 0.007)
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    // 2B. Răng cửa trên chạm đệm môi dưới (FF: /f, v/).
    if (rig.lipBite >= 0.35 && effectiveOpen < 0.24) {
      final biteRy = math.max(1.8, size.height * 0.017);
      final cavity = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, cy + biteRy * 0.12),
          width: rx * 1.92,
          height: biteRy * 2.0,
        ),
        Radius.circular(biteRy),
      );
      canvas.drawRRect(cavity, Paint()..color = cavityColor);
      canvas.save();
      canvas.clipRRect(cavity);
      // Hàng răng cửa trên trắng ngà đặt lên môi dưới.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            cx - rx * 0.76,
            cavity.top - biteRy * 0.10,
            rx * 1.52,
            biteRy * 1.28,
          ),
          Radius.circular(biteRy * 0.35),
        ),
        Paint()..color = _kIvory.withValues(alpha: 0.95),
      );
      canvas.restore();
      // Đệm môi dưới bị răng chạm nhẹ.
      final lowerArc = Path()
        ..moveTo(cx - rx * 0.88, cy + biteRy * 0.82)
        ..quadraticBezierTo(
          cx,
          cy + biteRy * 1.32,
          cx + rx * 0.88,
          cy + biteRy * 0.82,
        );
      canvas.drawPath(
        lowerArc,
        Paint()
          ..color = lowerLipColor.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, size.width * 0.011)
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    // 2C. Khoang miệng 3D mở tự nhiên (aa, E, ih, oh, ou, TH, DD, kk, CH, SS, nn, RR).
    // Biên độ dọc rõ nét như người thật (lên tới ~5.4% chiều cao khuôn mặt).
    final ry = math.max(
      1.6,
      size.height * (0.011 + 0.044 * effectiveOpen),
    );
    final mouthCenterY = cy + ry * 0.24;
    final mouthRect = Rect.fromCenter(
      center: Offset(cx, mouthCenterY),
      width: rx * 2.0,
      height: ry * 2.0,
    );

    // Bóng đổ mềm dưới môi dưới tạo cảm giác cằm hạ xuống thật theo jawOpen.
    if (effectiveOpen > 0.18) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, mouthRect.bottom + ry * 0.28),
          width: rx * 1.55,
          height: ry * 0.58,
        ),
        Paint()
          ..color = AppColors.glassDeep.withValues(alpha: 0.22 * effectiveOpen),
      );
    }

    // Đường bao khoang miệng hữu cơ (Cupid's bow nhẹ ở môi trên, tròn đầy ở môi dưới).
    final roundness = rig.lipRound.clamp(0.0, 1.0);
    final mouthPath = _buildOrganicMouthPath(mouthRect, roundness);

    // Vẽ vành đệm môi ngoài 3D trước khoang tối bên trong.
    canvas.drawPath(
      mouthPath,
      Paint()
        ..color = lowerLipColor.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.4, size.width * 0.014)
        ..strokeJoin = StrokeJoin.round,
    );

    // Vẽ khoang miệng sâu có gradient chiều sâu vòm họng.
    canvas.drawPath(
      mouthPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.glassDeep.withValues(alpha: 0.94),
            cavityColor,
          ],
        ).createShader(mouthRect),
    );

    canvas.save();
    canvas.clipPath(mouthPath);

    // Hàng răng cửa trên sắc nét.
    if (effectiveOpen > 0.10 || rig.lipSpread > 0.22 || rig.tongueTip > 0.30) {
      final teethH = ry * (0.36 + 0.18 * rig.lipBite);
      final teethW = rx * (1.56 - 0.32 * roundness);
      final teethRect = RRect.fromRectAndCorners(
        Rect.fromLTWH(
          cx - teethW * 0.5,
          mouthRect.top - ry * 0.04,
          teethW,
          teethH,
        ),
        bottomLeft: Radius.circular(ry * 0.24),
        bottomRight: Radius.circular(ry * 0.24),
      );
      canvas.drawRRect(
        teethRect,
        Paint()..color = _kIvory.withValues(alpha: 0.94),
      );
    }

    // Lưỡi & khoang trong theo phương thức cấu âm (dùng chung hồ sơ với GPU mesh).
    final fp = resolveOralGeometry().profile;
    if (geometry != null || !(fp.sibilantGroove && effectiveOpen < 0.30)) {
      _paintMannerInterior(
        canvas: canvas,
        profile: fp,
        cx: cx,
        cy: mouthRect.center.dy,
        apertureW: rx * 2.0,
        apertureH: ry * 2.0,
        topY: mouthRect.top,
        bottomY: mouthRect.bottom,
        tongueColor: tongueColor,
        tongueDeep: tongueDeep,
        cavityShade: cavityColor,
        size: size,
      );
    } else {
      // Máng xì hẹp: nâng răng trên + hở răng dưới tạo khe /s,z/ mảnh.
      final lowerSlit = RRect.fromRectAndCorners(
        Rect.fromLTWH(
          cx - rx * 0.62,
          mouthRect.bottom - ry * 0.34,
          rx * 1.24,
          ry * 0.38,
        ),
        topLeft: Radius.circular(ry * 0.18),
        topRight: Radius.circular(ry * 0.18),
      );
      canvas.drawRRect(
          lowerSlit, Paint()..color = _kIvory.withValues(alpha: 0.88));
      canvas.drawLine(
        Offset(cx - rx * 0.30, mouthRect.center.dy),
        Offset(cx + rx * 0.30, mouthRect.center.dy),
        Paint()
          ..color = cavityColor
          ..strokeWidth = math.max(1.0, ry * 0.16)
          ..strokeCap = StrokeCap.round,
      );
    }

    // Hé nhẹ răng dưới khi bè miệng phát âm /s, z, i, e/.
    if (rig.lipSpread > 0.42 && effectiveOpen < 0.42) {
      final lowTeethW = rx * 1.24;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(
            cx - lowTeethW * 0.5,
            mouthRect.bottom - ry * 0.26,
            lowTeethW,
            ry * 0.30,
          ),
          topLeft: Radius.circular(ry * 0.18),
          topRight: Radius.circular(ry * 0.18),
        ),
        Paint()..color = _kIvory.withValues(alpha: 0.78),
      );
    }

    canvas.restore();

    // Vành môi trên sẫm ấm (Cupid's bow) + vệt sáng bóng (specular) trên môi dưới.
    final upperLipArc = Path()
      ..moveTo(mouthRect.left, mouthRect.center.dy - ry * 0.12)
      ..quadraticBezierTo(
        cx,
        mouthRect.top - ry * 0.10,
        mouthRect.right,
        mouthRect.center.dy - ry * 0.12,
      );
    canvas.drawPath(
      upperLipArc,
      Paint()
        ..color = upperLipColor.withValues(alpha: 0.86)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.1, size.width * 0.009)
        ..strokeCap = StrokeCap.round,
    );

    final glossArc = Path()
      ..moveTo(cx - rx * 0.46, mouthRect.bottom - ry * 0.04)
      ..quadraticBezierTo(
        cx,
        mouthRect.bottom + ry * 0.14,
        cx + rx * 0.46,
        mouthRect.bottom - ry * 0.04,
      );
    canvas.drawPath(
      glossArc,
      Paint()
        ..color = rimHighlight.withValues(alpha: 0.52)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.9, size.width * 0.007)
        ..strokeCap = StrokeCap.round,
    );
  }

  Path _buildOrganicMouthPath(Rect rect, double roundness) {
    if (roundness > 0.55) {
      // Âm chu môi (oh, ou, CH, RR): elip tròn đều chúm chím.
      return Path()..addOval(rect.deflate(rect.width * 0.04 * roundness));
    }
    final cx = rect.center.dx;
    final cy = rect.center.dy;
    final left = rect.left;
    final right = rect.right;
    final top = rect.top;
    final bottom = rect.bottom;
    final cornerY = cy - rect.height * 0.08;

    return Path()
      ..moveTo(left, cornerY)
      ..cubicTo(
        left + rect.width * 0.22,
        top - rect.height * 0.04,
        right - rect.width * 0.22,
        top - rect.height * 0.04,
        right,
        cornerY,
      )
      ..cubicTo(
        right - rect.width * 0.12,
        bottom + rect.height * 0.08,
        left + rect.width * 0.12,
        bottom + rect.height * 0.08,
        left,
        cornerY,
      )
      ..close();
  }

  // ── Chính diện vector độc lập (fallback khi không phủ lên chân dung) ────

  void _paintVectorFront(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final radius = math.min(size.width, size.height) / 2 * 0.92;

    canvas.drawCircle(Offset(cx, cy), radius, Paint()..color = _kMidnight);
    canvas.drawCircle(
      Offset(cx, cy),
      radius,
      Paint()
        ..color = _kJade
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    final eyeY = cy - radius * 0.28;
    final eyeR = radius * 0.08;
    final eyePaint = Paint()..color = _kIvory;
    canvas.drawCircle(Offset(cx - radius * 0.35, eyeY), eyeR, eyePaint);
    canvas.drawCircle(Offset(cx + radius * 0.35, eyeY), eyeR, eyePaint);

    final mouthCx = cx;
    final mouthCy = cy + radius * 0.38;
    final baseWidth = radius * 0.95;
    final width =
        (baseWidth * (0.55 + 0.65 * rig.lipSpread - 0.35 * rig.lipRound))
            .clamp(radius * 0.2, radius * 1.25);
    final maxHeight = radius * 0.6;
    final height = maxHeight * rig.jawOpen * (1.0 - rig.lipPress);
    if (height < 1.5) {
      canvas.drawLine(
        Offset(mouthCx - width / 2, mouthCy),
        Offset(mouthCx + width / 2, mouthCy),
        Paint()
          ..color = _kGold
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    final lipRect = Rect.fromCenter(
      center: Offset(mouthCx, mouthCy),
      width: width,
      height: height + radius * 0.12,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(lipRect, Radius.circular(height / 2)),
      Paint()..color = _kGold,
    );
    final innerRect = Rect.fromCenter(
      center: Offset(mouthCx, mouthCy),
      width: width * 0.85,
      height: height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(innerRect, Radius.circular(height / 2)),
      Paint()..color = _kMouthDark,
    );
    final teethHeight = height * (0.35 + 0.35 * rig.lipBite);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          mouthCx - width * 0.35,
          mouthCy - height / 2,
          width * 0.7,
          teethHeight,
        ),
        const Radius.circular(2),
      ),
      Paint()..color = _kIvory,
    );
    if (rig.tongueTip > 0.15) {
      final tongueHeight = height * (0.25 + 0.55 * rig.tongueTip);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            mouthCx - width * 0.25,
            mouthCy + height / 2 - tongueHeight,
            width * 0.5,
            tongueHeight,
          ),
          const Radius.circular(4),
        ),
        Paint()..color = _kTongue,
      );
    }
  }

  // ── Mặt cắt dọc (dạy vị trí lưỡi – răng – ngạc mềm) ───────────────────

  void _paintSagittal(Canvas canvas, Size size) {
    final g = resolveOralGeometry();
    final w = size.width;
    final h = size.height;
    Offset px(SagittalPoint p) => Offset(p.x * w, p.y * h);
    List<Offset> pts(List<SagittalPoint> list) => list.map(px).toList();

    Path smoothOpen(List<Offset> p) {
      final path = Path();
      if (p.isEmpty) return path;
      path.moveTo(p.first.dx, p.first.dy);
      if (p.length == 2) {
        path.lineTo(p.last.dx, p.last.dy);
        return path;
      }
      for (var i = 0; i < p.length - 1; i++) {
        final p0 = i > 0 ? p[i - 1] : p[0];
        final p1 = p[i];
        final p2 = p[i + 1];
        final p3 = i + 2 < p.length ? p[i + 2] : p[p.length - 1];
        path.cubicTo(
          p1.dx + (p2.dx - p0.dx) / 6.0,
          p1.dy + (p2.dy - p0.dy) / 6.0,
          p2.dx - (p3.dx - p1.dx) / 6.0,
          p2.dy - (p3.dy - p1.dy) / 6.0,
          p2.dx,
          p2.dy,
        );
      }
      return path;
    }

    Path smoothClosed(List<Offset> p) {
      final path = Path();
      if (p.length < 3) return path;
      final n = p.length;
      path.moveTo(p[0].dx, p[0].dy);
      for (var i = 0; i < n; i++) {
        final p0 = p[(i - 1 + n) % n];
        final p1 = p[i];
        final p2 = p[(i + 1) % n];
        final p3 = p[(i + 2) % n];
        path.cubicTo(
          p1.dx + (p2.dx - p0.dx) / 6.0,
          p1.dy + (p2.dy - p0.dy) / 6.0,
          p2.dx - (p3.dx - p1.dx) / 6.0,
          p2.dy - (p3.dy - p1.dy) / 6.0,
          p2.dx,
          p2.dy,
        );
      }
      path.close();
      return path;
    }

    Path poly(List<SagittalPoint> list) {
      final o = pts(list);
      final path = Path()..moveTo(o.first.dx, o.first.dy);
      for (final q in o.skip(1)) {
        path.lineTo(q.dx, q.dy);
      }
      path.close();
      return path;
    }

    final warm = skin.isWarmPalette;
    final tissue = Color.lerp(skin.skinBridgeTop, skin.skinBridgeBottom, 0.45)!;
    const tongueColor = Color(0xFFF0A4A0);
    const tongueDeep = Color(0xFFB65E68);

    // 1. Khối môi trường mặt cắt: thành họng + nền vòm họng tối dịu.
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            const Color(0xFF15151E),
            const Color(0xFF211B24),
          ],
        ).createShader(bounds),
    );

    final pharynxBand = smoothOpen(pts(g.pharynxWall));
    canvas.drawPath(
      pharynxBand,
      Paint()
        ..color = tissue.withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.075
        ..strokeCap = StrokeCap.round,
    );

    // 2. Xương hàm dưới xoay quanh khớp TMJ + môi dưới gắn với hàm.
    canvas.drawPath(
      smoothClosed(pts(g.mandible)),
      Paint()..color = tissue.withValues(alpha: 0.30),
    );
    canvas.drawPath(
      smoothOpen(pts(g.mandible.sublist(0, math.min(6, g.mandible.length)))),
      Paint()
        ..color = _kIvory.withValues(alpha: 0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, w * 0.010),
    );
    // 3. Đường bao mặt hướng phải: trán – mũi – môi trên + ngạc cứng + vòm mềm.
    final faceLine = smoothOpen(pts(g.upperFaceProfile));
    canvas.drawPath(
      faceLine,
      Paint()
        ..color = tissue.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.4, w * 0.022)
        ..strokeCap = StrokeCap.round,
    );
    final palatePath = smoothOpen(pts(g.hardPalate));
    canvas.drawPath(
      palatePath,
      Paint()
        ..color = _kIvory.withValues(alpha: 0.90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.3, w * 0.018)
        ..strokeCap = StrokeCap.round,
    );
    final velumPath = smoothOpen(pts(g.velum));
    canvas.drawPath(
      velumPath,
      Paint()
        ..color = tongueDeep.withValues(alpha: 0.90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.6, w * 0.026)
        ..strokeCap = StrokeCap.round,
    );
    // 4. Cơ lưỡi giải phẫu mềm mại (gốc lưỡi nối mượt xuống vùng hầu & sàn miệng,
    //    lưng lưỡi uốn dẻo và đầu lưỡi bo tròn tự nhiên, không nhọn hình thoi).
    final dPts = g.tongueDorsum; // [root, dorsum, blade, tip]
    final vPts = g.tongueVentral; // [subTip, subMid, baseLow]
    final rootP = dPts[0];
    final dorsumP = dPts[1];
    final bladeP = dPts[2];
    final tipP = dPts[3];
    final subTipP = vPts[0];
    final subMidP = vPts[1];
    final baseLowP = vPts[2];

    final hyoidBase = SagittalPoint(
      (baseLowP.x * 0.62 + rootP.x * 0.38 - 0.018).clamp(0.24, 0.44),
      math.max(baseLowP.y + 0.048, rootP.y + 0.115).clamp(0.58, 0.76),
    );
    final pharynxRoot = SagittalPoint(
      (rootP.x - 0.014).clamp(0.24, 0.40),
      (rootP.y * 0.58 + hyoidBase.y * 0.42).clamp(0.46, 0.72),
    );
    // All contact adjustments belong to the sampled geometry, never here:
    // branching on a categorical manner at paint time reintroduced snapping.
    final dorsumDraw = dorsumP;
    final tipDraw = tipP;
    final postDorsum = rootP.lerpTo(dorsumDraw, 0.46);
    final preBlade = dorsumDraw.lerpTo(bladeP, 0.52);
    final outline = <SagittalPoint>[
      pharynxRoot,
      rootP,
      postDorsum,
      dorsumDraw,
      preBlade,
      bladeP,
      tipDraw,
      subTipP,
      subMidP,
      baseLowP,
      hyoidBase,
    ];
    final tongueLoop = Path()
      ..moveTo(px(outline.first).dx, px(outline.first).dy);
    for (final segment in roundedTongueContour(outline, tipIndex: 6)) {
      final c1 = px(segment.control1),
          c2 = px(segment.control2),
          end = px(segment.end);
      tongueLoop.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
    }
    tongueLoop.close();
    final tongueBounds = Rect.fromLTWH(w * 0.24, h * 0.28, w * 0.60, h * 0.48);
    canvas.drawPath(
      tongueLoop,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            tongueColor,
            Color(0xFFD98087),
            tongueDeep,
            Color(0xFF713C4E)
          ],
          stops: const [0.0, 0.35, 0.72, 1.0],
        ).createShader(tongueBounds),
    );
    // Thớ cơ quạt genioglossus & ánh ẩm lưng lưỡi giúp khối cơ lưỡi sống động.
    canvas.save();
    canvas.clipPath(tongueLoop);
    final fanOrigin = px(SagittalPoint(subMidP.x + 0.03, baseLowP.y + 0.02));
    for (final target in <SagittalPoint>[dorsumDraw, preBlade, bladeP]) {
      final tPx = px(target);
      final fiber = Path()
        ..moveTo(fanOrigin.dx, fanOrigin.dy)
        ..quadraticBezierTo(
          (fanOrigin.dx + tPx.dx) * 0.48,
          (fanOrigin.dy + tPx.dy) * 0.52,
          tPx.dx,
          tPx.dy + h * 0.018,
        );
      canvas.drawPath(
        fiber,
        Paint()
          ..color = tongueDeep.withValues(alpha: 0.24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.7, w * 0.005)
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawPath(
      smoothOpen(pts(<SagittalPoint>[postDorsum, dorsumDraw, bladeP, tipDraw])),
      Paint()
        ..color = _kIvory.withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.9, w * 0.007)
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // 5. Răng cửa trên (cố định hàm trên) & răng cửa dưới (xoay theo hàm dưới).
    final toothOutline = Paint()
      ..color = tissue.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.6, w * 0.006);
    final upperToothPath = poly(g.upperIncisor.corners);
    final lowerToothPath = poly(g.lowerIncisor.corners);
    final toothFill = Paint()..color = _kIvory;
    canvas.drawPath(upperToothPath, toothFill);
    canvas.drawPath(upperToothPath, toothOutline);
    canvas.drawPath(lowerToothPath, toothFill);
    canvas.drawPath(lowerToothPath, toothOutline);

    // 6. Môi trên / môi dưới + chấm sáng điểm tiếp xúc cấu âm.
    final lipPaint = Paint()
      ..color = (warm ? const Color(0xFFD67867) : const Color(0xFF5D7E90))
          .withValues(alpha: 0.85);
    canvas.drawPath(smoothClosed(pts(g.upperLip)), lipPaint);
    canvas.drawPath(smoothClosed(pts(g.lowerLip)), lipPaint);
  }
}

/// Painter đôi bàn tay đồng hành 2.5D & hào quang hạt sáng kiểu Grok Companion
/// (chỉ kích hoạt trên khung Streamer Cam / Live Stage khi `showCompanionGestures == true`).
class SaraCompanionGesturePainter extends CustomPainter {
  final SaraExpressivePose pose;
  final MascotSkin skin;

  const SaraCompanionGesturePainter({
    required this.pose,
    required this.skin,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || pose.handGesture == SaraHandGesture.none) return;

    final w = size.width;
    final h = size.height;

    // 1. Hào quang & hạt sáng tuệ giác (khi đang nghĩ, nghe hoặc nhấn giọng).
    if (pose.auraIntensity > 0.08) {
      final accent = skin.idleBorderColor;
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            _kJade.withValues(alpha: 0.16 * pose.auraIntensity),
            accent.withValues(alpha: 0.08 * pose.auraIntensity),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, w, h));
      canvas.drawCircle(Offset(w * 0.5, h * 0.52), w * 0.48, glowPaint);

      // Các hạt sáng nhỏ lơ lửng phía trên vầng trán khi đang suy nghĩ / chào.
      if (pose.handGesture == SaraHandGesture.chinThink ||
          pose.handGesture == SaraHandGesture.waveGreeting) {
        final dotPaint = Paint()
          ..color = _kGold.withValues(alpha: 0.78 * pose.auraIntensity);
        canvas.drawCircle(Offset(w * 0.20, h * 0.20), w * 0.018, dotPaint);
        canvas.drawCircle(Offset(w * 0.80, h * 0.18), w * 0.022, dotPaint);
        canvas.drawCircle(
          Offset(w * 0.86, h * 0.28),
          w * 0.013,
          Paint()..color = _kJade.withValues(alpha: 0.72 * pose.auraIntensity),
        );
      }
    }

    // 2. Đôi bàn tay chibi 2.5D nổi mềm mại kiểu Pixar / Eve / Astro Bot.
    _paintFloatingHand(
      canvas: canvas,
      center: Offset(w * pose.leftHandX, h * pose.leftHandY),
      radius: w * 0.072,
      rotation: pose.leftHandRot,
      isLeft: true,
    );
    _paintFloatingHand(
      canvas: canvas,
      center: Offset(w * pose.rightHandX, h * pose.rightHandY),
      radius: w * 0.074,
      rotation: pose.rightHandRot,
      isLeft: false,
    );
  }

  void _paintFloatingHand({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required double rotation,
    required bool isLeft,
  }) {
    final baseColor = skin.eyelidColor;
    final shadowColor =
        Color.lerp(skin.skinBridgeBottom, AppColors.glassDeep, 0.32)!;
    final highlight = Color.lerp(baseColor, Colors.white, 0.45)!;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);

    // Bóng đổ mềm tạo độ nổi 3D tách khỏi thân.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, radius * 0.26),
        width: radius * 2.05,
        height: radius * 1.65,
      ),
      Paint()..color = AppColors.glassDeep.withValues(alpha: 0.42),
    );

    final palmRect = Rect.fromCenter(
      center: Offset.zero,
      width: radius * 1.95,
      height: radius * 1.56,
    );

    // Ngón cái nhỏ nhắn hướng vào trong tạo dáng bàn tay biểu cảm rõ nét.
    final thumbSign = isLeft ? 1.0 : -1.0;
    final thumbRect = Rect.fromCenter(
      center: Offset(thumbSign * radius * 0.62, -radius * 0.32),
      width: radius * 0.72,
      height: radius * 0.62,
    );

    final handShader = RadialGradient(
      center: const Alignment(-0.28, -0.35),
      radius: 0.95,
      colors: [highlight, baseColor, shadowColor],
      stops: const [0.0, 0.58, 1.0],
    ).createShader(palmRect);

    canvas.drawOval(thumbRect, Paint()..shader = handShader);
    canvas.drawRRect(
      RRect.fromRectAndRadius(palmRect, Radius.circular(radius * 0.78)),
      Paint()..shader = handShader,
    );

    // Viền sáng mảnh ngọc/vàng quanh bàn tay đồng hành.
    canvas.drawRRect(
      RRect.fromRectAndRadius(palmRect, Radius.circular(radius * 0.78)),
      Paint()
        ..color = skin.idleBorderColor.withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.9, radius * 0.10),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SaraCompanionGesturePainter oldDelegate) =>
      oldDelegate.pose != pose || oldDelegate.skin != skin;
}

/// View khẩu hình & cử chỉ Sara (kích thước khóa theo dp, đồng bộ cả 5 diện mạo).
class SaraArticulatoryView extends StatelessWidget {
  final ArticulatoryRig7 rig;
  final SaraArticulatoryMode mode;

  /// Kích thước cạnh (dp). Mặc định 44 (slot neo nội tuyến khi đọc).
  final double size;

  /// Ghi đè diện mạo (dùng trong bảng chọn hiển thị song song 5 mẫu).
  final MascotSkin? skinOverride;

  /// Bật vành sáng ngọc Jade & dáng suy tư khi AI đang xử lý.
  final bool busy;

  /// Làm dịu độ sáng khi bong bóng nổi thu nhỏ (autohide).
  final bool dimmed;

  /// Hiện viền quanh chân dung.
  final bool showBorder;

  /// Cắt tròn (mặc định cho bong bóng/avatar) hay bo góc khung Streamer Cam.
  final bool circularClip;

  /// Bo góc khi `circularClip == false`.
  final BorderRadius borderRadius;

  /// Tư thế biểu cảm 2.5D kiểu Grok Companion.
  final SaraExpressivePose pose;

  /// Vẽ thêm đôi bàn tay 2.5D & hào quang biểu cảm (bật trên Streamer Cam / Stage).
  final bool showCompanionGestures;

  /// Viseme & metadata cấu âm hiện hành cho khoang miệng theo manner + X-Ray.
  final VisemeId? viseme;
  final ArticulatoryMeta? articulation;

  /// Continuous anatomy supplied by the animation/media driver.
  final SagittalOralGeometry? geometry;

  const SaraArticulatoryView({
    super.key,
    required this.rig,
    this.mode = SaraArticulatoryMode.front,
    this.size = 44.0,
    this.skinOverride,
    this.busy = false,
    this.dimmed = false,
    this.showBorder = true,
    this.circularClip = true,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.pose = SaraExpressivePose.rest,
    this.showCompanionGestures = false,
    this.viseme,
    this.articulation,
    this.geometry,
  });

  @override
  Widget build(BuildContext context) {
    if (skinOverride != null) {
      return _buildForSkin(context, skinOverride!);
    }
    return ListenableBuilder(
      listenable: MascotSkinPreference.instance,
      builder: (context, _) =>
          _buildForSkin(context, MascotSkinPreference.instance.skin),
    );
  }

  Widget _buildForSkin(BuildContext context, MascotSkin skin) {
    final speaking = !isSilentArticulatoryRig(rig);
    final effectivePose = (pose.isRest && busy && !speaking)
        ? SaraExpressivePose.sample(
            mood: SaraCompanionMood.thinking,
            rig: rig,
            elapsedMs: 0,
          )
        : pose;
    final activeGlow =
        busy || speaking || mode == SaraArticulatoryMode.sagittal;

    final Widget inner;
    if (mode == SaraArticulatoryMode.sagittal) {
      inner = Padding(
        padding: EdgeInsets.all(size * 0.10),
        child: CustomPaint(
          painter: SaraArticulatoryPainter(
            rig: rig,
            mode: SaraArticulatoryMode.sagittal,
            skin: skin.isStaticPreview ? MascotSkin.originLotusBoy : skin,
            pose: effectivePose,
            viseme: viseme,
            articulation: articulation,
            geometry: geometry,
          ),
        ),
      );
    } else if (skin.isStaticPreview) {
      // No mouth, eye or jaw overlay is safe until this image is calibrated.
      inner = Image.asset(
        skin.assetPath,
        key: ValueKey<String>(skin.id),
        fit: BoxFit.contain,
        gaplessPlayback: true,
      );
    } else {
      MascotPortraitImageCache.instance.ensureLoaded(skin, context);
      inner = ListenableBuilder(
        listenable: MascotPortraitImageCache.instance,
        builder: (context, _) {
          final portraitImg = MascotPortraitImageCache.instance.imageFor(skin);
          final useGpuMesh =
              portraitImg != null && (speaking || !effectivePose.isRest);

          Widget headStack = Stack(
            fit: StackFit.expand,
            children: [
              if (skin.tailAssetPath != null)
                SaraTailMotion(
                  key: ValueKey('tail-${skin.id}'),
                  assetPath: skin.tailAssetPath!,
                  enabled: !busy && !speaking && !dimmed && size >= 48,
                ),
              // Giữ widget Image trong cây để AnimatedSwitcher đổi diện mạo mượt
              // và tương thích kiểm thử widget; khi lưới GPU Live2D đang vẽ thì
              // đặt opacity = 0.0 để không vẽ đè bóng cằm tĩnh phía sau!
              Opacity(
                key: const ValueKey<String>('sara-static-portrait-opacity'),
                opacity: useGpuMesh ? 0.0 : 1.0,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Image.asset(
                    skin.portraitAssetPath,
                    key: ValueKey<String>(skin.id),
                    width: size,
                    height: size,
                    fit: skin.hasTransparentCutout
                        ? BoxFit.contain
                        : BoxFit.cover,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, __, ___) => DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            const Color(0xFF163148),
                            skin.portraitBgColor,
                          ],
                        ),
                      ),
                      child: Icon(
                        Icons.eco_outlined,
                        size: size * 0.50,
                        color: skin.idleBorderColor,
                      ),
                    ),
                  ),
                ),
              ),
              CustomPaint(
                painter: SaraArticulatoryPainter(
                  rig: rig,
                  mode: SaraArticulatoryMode.front,
                  skin: skin,
                  overlayOnPortrait: true,
                  pose: effectivePose,
                  viseme: viseme,
                  articulation: articulation,
                  geometry: geometry,
                  portraitImage: portraitImg,
                ),
              ),
            ],
          );

          if (!effectivePose.isRest) {
            headStack = Transform.translate(
              offset: Offset(0.0, effectivePose.headNodDy * size),
              child: Transform.rotate(
                angle: effectivePose.headTiltRad.clamp(-0.024, 0.024),
                child: Transform.scale(
                  scale: effectivePose.headScale.clamp(0.995, 1.010),
                  child: headStack,
                ),
              ),
            );
          }

          if (showCompanionGestures &&
              effectivePose.handGesture != SaraHandGesture.none) {
            return Stack(
              fit: StackFit.expand,
              children: [
                headStack,
                IgnorePointer(
                  child: CustomPaint(
                    painter: SaraCompanionGesturePainter(
                      pose: effectivePose,
                      skin: skin,
                    ),
                  ),
                ),
              ],
            );
          }
          return headStack;
        },
      );
    }

    // Hiển thị trực tiếp nhân vật 3D tách nền trong suốt 100%: KHÔNG khung viền,
    // KHÔNG nền tối, KHÔNG cắt `ClipOval`/`ClipRRect` ở góc nhìn chính diện.
    // Khi `dimmed == true` (tự thu nhỏ lúc nghỉ), hạ nhẹ độ rõ xuống 0.52 để
    // chữ phía sau luôn thoáng mắt.
    if (mode == SaraArticulatoryMode.front) {
      final frame = MascotSkinPreference.instance.frame;
      final scale = !kMascotFaceToFaceBeta || !skin.isHumanPortrait ? 1.0 : switch (frame) {
        MascotPortraitFrame.head => 1.35,
        MascotPortraitFrame.neck => 1.16,
        MascotPortraitFrame.bust => 1.0,
      };
      Widget portrait = scale == 1.0 ? inner : ClipRect(
        child: Transform.scale(
          scale: scale,
          // Anchor at the top: centering the zoom clipped hair in tall busts.
          alignment: Alignment.topCenter,
          child: inner,
        ),
      );
      if (kMascotFaceToFaceBeta && skin.isHumanPortrait && frame == MascotPortraitFrame.bust) {
        // Horizontal shared lower edge with a short fade, not a circular badge.
        // The source portrait/rig remains untouched; mascot forms are exempt.
        portrait = ShaderMask(
          key: const Key('mascot-bust-soft-edge'),
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Colors.white, Colors.transparent],
            stops: [0.0, 0.885, 0.915],
          ).createShader(bounds),
          child: portrait,
        );
      }
      return AnimatedOpacity(
        duration: const Duration(milliseconds: 220),
        opacity: dimmed ? 0.52 : 1.0,
        child: SizedBox(
          width: size,
          height: size,
          child: activeGlow
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(
                      child: IgnorePointer(
                        child: SizedBox(
                          width: size * 0.64,
                          height: size * 0.64,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: _kJade.withValues(alpha: 0.28),
                                  blurRadius: 14,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    portrait,
                  ],
                )
              : portrait,
        ),
      );
    }

    // Riêng chế độ mặt cắt dọc giải phẫu X-Ray (`sagittal`) giữ lớp đệm mờ dịu
    // để đường vẽ răng trắng & vòm ngạc nổi rõ trên cả trang sách nền sáng/Sepia.
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: dimmed ? 0.52 : 1.0,
      child: SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: circularClip ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: circularClip ? null : borderRadius,
            color: const Color(0xCC07101E),
          ),
          child: circularClip
              ? ClipOval(child: inner)
              : ClipRRect(borderRadius: borderRadius, child: inner),
        ),
      ),
    );
  }
}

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
import '../domain/articulatory_rig.dart';
import '../domain/sara_expressive_rig.dart';
import 'sara_portrait_mesh.dart';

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
  1, 0, 0, 0,
  0, 1, 0, 0,
  0, 0, 1, 0,
  0, 0, 0, 1,
]);

/// Painter khẩu hình & nét mặt biểu cảm của Sara theo [ArticulatoryRig7] + [SaraExpressivePose].
class SaraArticulatoryPainter extends CustomPainter {
  final ArticulatoryRig7 rig;
  final SaraArticulatoryMode mode;
  final MascotSkin skin;
  final bool overlayOnPortrait;
  final SaraExpressivePose pose;

  /// Ảnh `ui.Image` đã giải mã của chân dung 512×512 để biến dạng trực tiếp
  /// môi trên, môi dưới, má lúm và cằm 3D trên GPU kiểu Live2D.
  final ui.Image? portraitImage;

  const SaraArticulatoryPainter({
    required this.rig,
    this.mode = SaraArticulatoryMode.front,
    this.skin = MascotSkin.originLotusBoy,
    this.overlayOnPortrait = false,
    this.pose = SaraExpressivePose.rest,
    this.portraitImage,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    switch (mode) {
      case SaraArticulatoryMode.front:
        if (overlayOnPortrait) {
          final img = portraitImage;
          if (img != null &&
              (!isSilentArticulatoryRig(rig) || !pose.isRest)) {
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
      oldDelegate.rig != rig ||
      oldDelegate.mode != mode ||
      oldDelegate.skin != skin ||
      oldDelegate.overlayOnPortrait != overlayOnPortrait ||
      oldDelegate.pose != pose ||
      !identical(oldDelegate.portraitImage, portraitImage);

  // ── Live2D Split-Seam GPU Facial Mesh (dung hợp 100% chân dung 3D thật) ──

  void _paintLive2DPortraitMesh(Canvas canvas, Size size, ui.Image image) {
    final warm = skin.isWarmPalette;
    final tongueColor = warm ? _kTongue : _kPorcelainTongue;
    final tongueDeep = warm ? _kTongueDeep : _kPorcelainTongueDeep;
    final seamColor =
        warm ? const Color(0xFF7B3528) : const Color(0xFF2B4656);
    final rimHighlight =
        warm ? const Color(0xFFFFE2D8) : const Color(0xFFEAF7FF);

    // 1. Nền tối chuẩn đo từ góc ảnh để biên cằm hạ xuống không lộ viền.
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = skin.portraitBgColor,
    );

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
      final cavityTop = warm
          ? const Color(0xFF3A1618)
          : const Color(0xFF142634);
      final cavityBottom = warm
          ? const Color(0xFF562224)
          : const Color(0xFF243C4C);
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

      // 2b. Lưỡi 3D có khối sáng–tối nằm phía sau hàng răng cửa trên.
      if (rig.tongueTip > 0.65) {
        // Âm giữa răng TH (/θ, ð/): đầu lưỡi tiến nhẹ ra mép răng cửa.
        final tipRect = Rect.fromCenter(
          center: Offset(cx, holeBounds.top + apH * 0.56),
          width: apW * 0.62,
          height: math.max(3.0, apH * 0.88),
        );
        canvas.drawOval(
          tipRect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tongueColor, tongueDeep],
            ).createShader(tipRect),
        );
      } else if (rig.tongueTip > 0.32) {
        // Âm đầu lưỡi lợi DD / nn / RR (/t, d, n, l, r/): đầu lưỡi nâng lên lợi trên.
        final tipRect = Rect.fromCenter(
          center: Offset(cx, cy + apH * 0.06),
          width: apW * 0.66,
          height: math.max(3.0, apH * 1.05),
        );
        canvas.drawOval(
          tipRect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tongueColor, tongueDeep],
            ).createShader(tipRect),
        );
      } else if (apH > size.height * 0.016 || rig.tongueBack > 0.38) {
        // Nguyên âm mở / âm gốc lưỡi kk (/k, g, ŋ/): thân lưỡi tròn ấm dưới đáy miệng.
        final backLift = rig.tongueBack * apH * 0.28;
        final tongueRect = Rect.fromCenter(
          center: Offset(cx, holeBounds.bottom - apH * 0.14 - backLift),
          width: apW * 0.74,
          height: math.max(3.0, apH * 0.96),
        );
        canvas.drawOval(
          tongueRect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tongueDeep, tongueColor],
            ).createShader(tongueRect),
        );
      }

      // 2c. Vòm răng cửa trên cong 3D theo cung hàm & đổ bóng trụ ở hai khóe răng nanh.
      final showUpperTeeth =
          apH > size.height * 0.010 || rig.lipBite >= 0.28 || rig.lipSpread > 0.25;
      if (showUpperTeeth) {
        final teethW = apW * (0.78 - 0.14 * rig.lipRound.clamp(0.0, 1.0));
        final maxTeethH = size.height * (0.022 + 0.007 * rig.lipBite);
        final teethMidH = math.min(
          maxTeethH,
          apH * (0.36 + 0.24 * rig.lipBite + 0.06 * rig.lipSpread),
        );
        final topRefY = mesh.upperLipPoints[mesh.upperLipPoints.length ~/ 2].dy;
        final archLeft = cx - teethW * 0.5;
        final archRight = cx + teethW * 0.5;
        final archTop = topRefY - overlap * 1.1;
        final archSideBottom = topRefY + teethMidH * 0.58;
        final archMidBottom = topRefY + teethMidH;

        final archPath = Path()
          ..moveTo(archLeft, archTop)
          ..lineTo(archRight, archTop)
          ..lineTo(archRight, archSideBottom)
          ..quadraticBezierTo(
            cx,
            archMidBottom + teethMidH * 0.34,
            archLeft,
            archSideBottom,
          )
          ..close();

        final teethBounds = Rect.fromLTRB(
          archLeft,
          archTop,
          archRight,
          archMidBottom + teethMidH * 0.34,
        );
        final cornerShade = Color.lerp(_kIvory, cavityBottom, 0.34)!;
        // Khối trụ ngang giúp hai khóe răng tối ấm tự nhiên như phim hoạt hình 3D.
        canvas.drawPath(
          archPath,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [cornerShade, _kIvory, _kIvory, cornerShade],
              stops: const [0.0, 0.28, 0.72, 1.0],
            ).createShader(teethBounds),
        );
        // Bóng đổ nhẹ của vành môi trên lên chân răng cửa.
        final lipShadowRect = Rect.fromLTWH(
          archLeft,
          archTop,
          teethW,
          teethMidH * 0.45 + overlap,
        );
        canvas.drawPath(
          archPath,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                cavityTop.withValues(alpha: 0.34),
                cavityTop.withValues(alpha: 0.0),
              ],
            ).createShader(lipShadowRect),
        );
      }

      // 2d. Mép răng dưới hé nhẹ khi bè môi phát âm /s, z, i, e/ hoặc há rộng.
      if (rig.lipSpread > 0.38 || apH > size.height * 0.062) {
        final lowW = apW * 0.60;
        final lowH = math.min(size.height * 0.012, apH * 0.20);
        final botRefY = mesh.lowerLipPoints[mesh.lowerLipPoints.length ~/ 2].dy;
        final lowRect = Rect.fromLTWH(
          cx - lowW * 0.5,
          botRefY - lowH + overlap * 0.5,
          lowW,
          lowH,
        );
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            lowRect,
            topLeft: Radius.circular(lowH * 0.40),
            topRight: Radius.circular(lowH * 0.40),
          ),
          Paint()..color = _kIvory.withValues(alpha: 0.78),
        );
      }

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

    // 4. Viền bóng niêm mạc mềm ở mép trong môi thật giúp khoang miệng & môi 3D hòa làm một.
    if (mesh.apertureHeight > 0.45) {
      canvas.drawPath(
        mesh.mouthAperturePath,
        Paint()
          ..color = seamColor.withValues(alpha: 0.44)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.9, size.width * 0.0065)
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );

      // Ánh ẩm nhẹ tự nhiên trên lòng môi dưới thật khi đang mở lời.
      final midIdx = mesh.lowerLipPoints.length ~/ 2;
      if (midIdx >= 2 && midIdx + 2 < mesh.lowerLipPoints.length) {
        final pL = mesh.lowerLipPoints[midIdx - 2];
        final pM = mesh.lowerLipPoints[midIdx];
        final pR = mesh.lowerLipPoints[midIdx + 2];
        final dyGloss = size.height * 0.010;
        final glossPath = Path()
          ..moveTo(pL.dx, pL.dy + dyGloss * 0.85)
          ..quadraticBezierTo(pM.dx, pM.dy + dyGloss * 1.15, pR.dx, pR.dy + dyGloss * 0.85);
        canvas.drawPath(
          glossPath,
          Paint()
            ..color = rimHighlight.withValues(alpha: 0.26)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(0.9, size.width * 0.006)
            ..strokeCap = StrokeCap.round,
        );
      }
    } else if (rig.lipPress > 0.18 && mesh.upperLipPoints.length >= 3) {
      // Mím đôi môi /p, b, m/: nhấn nhẹ rãnh ép trên chính đôi môi 3D thật (không đè mảng màu giả).
      final pressPath = Path()
        ..moveTo(mesh.upperLipPoints.first.dx, mesh.upperLipPoints.first.dy);
      for (var i = 1; i < mesh.upperLipPoints.length; i++) {
        pressPath.lineTo(mesh.upperLipPoints[i].dx, mesh.upperLipPoints[i].dy);
      }
      canvas.drawPath(
        pressPath,
        Paint()
          ..color = seamColor.withValues(alpha: 0.34 * rig.lipPress)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, size.width * 0.007 * (0.8 + 0.4 * rig.lipPress))
          ..strokeCap = StrokeCap.round,
      );
    }

    // 5. Má ửng ấm & hoàn tất khép mí mắt mềm mại khi chớp sâu (> 0.15).
    _paintExpressiveEyesAndCheeks(canvas, size);
  }

  Path _buildExpandedAperturePath(
    List<Offset> upper,
    List<Offset> lower,
    double pad,
  ) {
    final path = Path();
    for (var i = 0; i < upper.length; i++) {
      final edgeFactor = (i == 0 || i == upper.length - 1) ? 0.35 : 1.0;
      final pt = Offset(upper[i].dx, upper[i].dy - pad * edgeFactor);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    for (var i = lower.length - 1; i >= 0; i--) {
      final edgeFactor = (i == 0 || i == lower.length - 1) ? 0.35 : 1.0;
      final pt = Offset(lower[i].dx, lower[i].dy + pad * edgeFactor);
      path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    return path;
  }

  // ── Chớp mắt tự nhiên & má ửng ấm trên chân dung 5 diện mạo ─────────────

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

    // 2. Mí mắt chớp tự nhiên theo đường cong sinh học (pha đầu do lưới GPU kéo
    //    mí trên thật xuống, pha khép sâu mới phủ mịn bầu mí mắt 3D).
    if (pose.blinkAmount > 0.14) {
      final blink = pose.blinkAmount.clamp(0.0, 1.0);
      final lidAlpha = ((blink - 0.14) / 0.36).clamp(0.0, 1.0);
      final eyeW = size.width * skin.eyeWidthRatio * 1.04;
      final eyeH = size.height * skin.eyeHeightRatio * 1.04;
      final cy = size.height * skin.eyeCenterY;
      final lidTop = cy - eyeH * 0.54;
      final currentLidBottom = lidTop + eyeH * 1.06 * blink;
      final lashColor = skin.isWarmPalette
          ? const Color(0xFF3E2218)
          : const Color(0xFF1F3B47);

      for (final eyeCxNorm in [skin.eyeLeftCx, skin.eyeRightCx]) {
        final ex = size.width * eyeCxNorm;
        final eyeOval = Rect.fromCenter(
          center: Offset(ex, cy),
          width: eyeW,
          height: eyeH,
        );
        canvas.save();
        canvas.clipPath(Path()..addOval(eyeOval));

        final lidRect = Rect.fromLTRB(
          ex - eyeW * 0.56,
          lidTop,
          ex + eyeW * 0.56,
          currentLidBottom,
        );
        canvas.drawRect(
          lidRect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                skin.eyelidColor.withValues(alpha: lidAlpha),
                Color.lerp(skin.eyelidColor, skin.skinBridgeBottom, 0.38)!
                    .withValues(alpha: lidAlpha),
              ],
            ).createShader(lidRect),
        );

        // Đường lông mi cong mềm theo độ khép mí mắt.
        final lashPath = Path()
          ..moveTo(ex - eyeW * 0.48, currentLidBottom - eyeH * 0.06)
          ..quadraticBezierTo(
            ex,
            currentLidBottom + eyeH * 0.12 * blink,
            ex + eyeW * 0.48,
            currentLidBottom - eyeH * 0.06,
          );
        canvas.drawPath(
          lashPath,
          Paint()
            ..color = lashColor.withValues(alpha: 0.85 * lidAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.2, size.width * 0.011)
            ..strokeCap = StrokeCap.round,
        );
        canvas.restore();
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
    final upperLipColor = warm
        ? const Color(0xFFD67867)
        : const Color(0xFF5D7E90);
    final lowerLipColor = warm
        ? const Color(0xFFE78E7B)
        : const Color(0xFF7798AA);
    final seamColor =
        warm ? const Color(0xFF8A3424) : const Color(0xFF2D495A);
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

    // Lưỡi 3D có gradient chiều sâu theo từng nhóm âm vị:
    if (rig.tongueTip > 0.68) {
      // TH (/θ, ð/): đầu lưỡi hé rõ ngay dưới mép răng cửa trên.
      final tipRect = Rect.fromCenter(
        center: Offset(cx, mouthRect.top + ry * 0.58),
        width: rx * 1.24,
        height: ry * 0.86,
      );
      canvas.drawOval(
        tipRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tongueColor, tongueDeep],
          ).createShader(tipRect),
      );
    } else if (rig.tongueTip > 0.35) {
      // DD / nn / RR (/t, d, n, l, r/): đầu lưỡi vươn cao chạm lợi trên.
      final tipRect = Rect.fromCenter(
        center: Offset(cx, mouthRect.center.dy + ry * 0.14),
        width: rx * 1.32,
        height: ry * 1.22,
      );
      canvas.drawOval(
        tipRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tongueColor, tongueDeep],
          ).createShader(tipRect),
      );
    } else if (effectiveOpen > 0.18 || rig.tongueBack > 0.42) {
      // Nguyên âm mở / âm gốc lưỡi kk (/k, g, ng/).
      final lift = rig.tongueBack * ry * 0.34;
      final tongueRect = Rect.fromCenter(
        center: Offset(cx, mouthRect.bottom - ry * 0.16 - lift),
        width: rx * 1.48,
        height: ry * 1.24,
      );
      canvas.drawOval(
        tongueRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tongueDeep, tongueColor],
          ).createShader(tongueRect),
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
    final width = (baseWidth *
            (0.55 + 0.65 * rig.lipSpread - 0.35 * rig.lipRound))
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
    final w = size.width;
    final h = size.height;
    final upperY = h * 0.22;
    final lowerBaseY = h * 0.78;
    final lowerY = lowerBaseY + rig.jawOpen * h * 0.12;

    final jawPaint = Paint()
      ..color = _kJade
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.08, upperY), Offset(w * 0.92, upperY), jawPaint);
    canvas.drawLine(Offset(w * 0.08, lowerY), Offset(w * 0.92, lowerY), jawPaint);

    final teethPaint = Paint()..color = _kIvory;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.68, upperY, w * 0.24, h * 0.1),
        const Radius.circular(2),
      ),
      teethPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.68, lowerY - h * 0.1, w * 0.24, h * 0.1),
        const Radius.circular(2),
      ),
      teethPaint,
    );

    final backX = w * 0.18;
    final backY = lowerY - rig.tongueBack * h * 0.35;
    final tipX = w * (0.62 + 0.28 * rig.tongueTip);
    final tipY = upperY + h * 0.06 + (1.0 - rig.tongueTip) * h * 0.28;
    final midX = w * 0.45;
    final midY = lowerY - h * 0.08 - rig.tongueBack * h * 0.1;

    final tonguePath = Path()
      ..moveTo(backX, backY)
      ..quadraticBezierTo(midX, midY, tipX, tipY)
      ..lineTo(tipX, tipY + h * 0.08)
      ..quadraticBezierTo(midX, lowerY, backX, backY + h * 0.08)
      ..close();
    canvas.drawPath(tonguePath, Paint()..color = _kTongue);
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
    final borderColor = activeGlow
        ? _kJade
        : skin.idleBorderColor.withValues(alpha: dimmed ? 0.38 : 0.78);
    final borderWidth = activeGlow ? 2.0 : 1.4;

    final Widget inner;
    if (mode == SaraArticulatoryMode.sagittal) {
      inner = Padding(
        padding: EdgeInsets.all(size * 0.10),
        child: CustomPaint(
          painter: SaraArticulatoryPainter(
            rig: rig,
            mode: SaraArticulatoryMode.sagittal,
            skin: skin,
            pose: effectivePose,
          ),
        ),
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
              // Giữ widget Image trong cây để AnimatedSwitcher đổi diện mạo mượt
              // và tương thích kiểm thử widget; khi lưới GPU Live2D đang vẽ thì
              // đặt opacity = 0.0 để không vẽ đè bóng cằm tĩnh phía sau!
              Opacity(
                key: const ValueKey<String>('sara-static-portrait-opacity'),
                opacity: useGpuMesh ? 0.0 : 1.0,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Image.asset(
                    skin.assetPath,
                    key: ValueKey<String>(skin.id),
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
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
                  portraitImage: portraitImg,
                ),
              ),
            ],
          );

          if (!effectivePose.isRest) {
            headStack = Transform.translate(
              offset: Offset(0.0, effectivePose.headNodDy * size),
              child: Transform.rotate(
                angle: effectivePose.headTiltRad,
                child: Transform.scale(
                  scale: effectivePose.headScale,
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

    final bgColor = mode == SaraArticulatoryMode.front
        ? skin.portraitBgColor
        : const Color(0xFF07101E);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: dimmed ? 0.68 : 1.0,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: circularClip ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circularClip ? null : borderRadius,
          color: bgColor,
          border: showBorder
              ? Border.all(color: borderColor, width: borderWidth)
              : null,
          boxShadow: [
            BoxShadow(
              color: activeGlow
                  ? _kJade.withValues(alpha: 0.28)
                  : AppColors.glassDeep.withValues(alpha: 0.42),
              blurRadius: activeGlow ? 14 : 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: circularClip
            ? ClipOval(child: inner)
            : ClipRRect(borderRadius: borderRadius, child: inner),
      ),
    );
  }
}

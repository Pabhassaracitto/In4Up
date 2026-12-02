// lib/features/mascot/lipsync/widgets/sara_articulatory_painter.dart
//
// LS-P0-4 — Renderer R0-Vector + Chân dung 2 mẫu Cậu bé tóc sen (`PLAN-062` D3):
//   * front (chính diện):
//       - Trong `SaraArticulatoryView`: hiển thị chân dung sứ 3D của 1 trong 2
//         diện mạo chính thức (`MascotSkin.originLotusBoy` mặc định / `waterLotusBoy`)
//         và vẽ lớp miệng 7 kênh `ArticulatoryRig7` khớp tọa độ `skin.mouthCenterY`.
//         Khi `rig` ở trạng thái nghỉ (`sil`) → không phủ đè, giữ nguyên nụ cười
//         gốc sắc nét trên chân dung.
//       - Khi gọi `SaraArticulatoryPainter` độc lập (`overlayOnPortrait == false`):
//         vẽ đầu vector tối giản + miệng 7 kênh.
//   * sagittal (mặt cắt dọc): lưỡi chạm răng/lợi/ngạc mềm — dạy phát âm chuẩn
//     xác (phân biệt TH lưỡi giữa răng vs DD lưỡi chạm lợi, kk gốc lưỡi nâng).
//
// Painter chỉ vẽ hình (không vẽ chữ — nhãn IPA/viseme do widget cha vẽ,
// tránh i18n trong painter). Kích thước khóa theo dp, không phình theo
// fontScale (V6 Q11). Không có Ticker — animation do `SaraLipSyncStage` /
// `MascotAvatar` lái khi đang nói, 0 Ticker khi idle.

import 'dart:math' as math;

import '../../../../core/language/localized_material.dart';
import '../../mascot_skin_preference.dart';
import '../domain/articulatory_rig.dart';

/// Góc nhìn của renderer R0.
enum SaraArticulatoryMode {
  /// Chính diện — chân dung Cậu bé tóc sen (hoặc đầu vector độc lập).
  front,

  /// Mặt cắt dọc khoang miệng — thấy vị trí đầu lưỡi / gốc lưỡi / răng.
  sagittal,
}

// Màu thương hiệu Sara — khớp mascot widgets.
const Color _kMidnight = Color(0xFF06121E);
const Color _kJade = Color(0xFF53D6BD);
const Color _kGold = Color(0xFFF4C95D);
const Color _kIvory = Color(0xFFF8F4EA);

// Màu chức năng khoang miệng & môi sứ 3D.
const Color _kMouthDark = Color(0xFF2A1215);
const Color _kPorcelainCavity = Color(0xFF1C3342);
const Color _kTongue = Color(0xFFE8A0A0);
const Color _kPorcelainTongue = Color(0xFFCF8780);

bool isSilentArticulatoryRig(ArticulatoryRig7 r) =>
    r.jawOpen < 0.025 &&
    r.lipRound < 0.04 &&
    r.lipSpread < 0.04 &&
    r.lipPress < 0.04 &&
    r.lipBite < 0.04 &&
    r.tongueTip < 0.04 &&
    r.tongueBack < 0.04;

/// Painter khẩu hình Sara theo [ArticulatoryRig7].
class SaraArticulatoryPainter extends CustomPainter {
  final ArticulatoryRig7 rig;
  final SaraArticulatoryMode mode;
  final MascotSkin skin;
  final bool overlayOnPortrait;

  const SaraArticulatoryPainter({
    required this.rig,
    this.mode = SaraArticulatoryMode.front,
    this.skin = MascotSkin.originLotusBoy,
    this.overlayOnPortrait = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    switch (mode) {
      case SaraArticulatoryMode.front:
        if (overlayOnPortrait) {
          _paintPortraitMouth(canvas, size);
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
      oldDelegate.overlayOnPortrait != overlayOnPortrait;

  // ── Chính diện trên chân dung Cậu bé tóc sen (7 kênh ArticulatoryRig7) ──

  void _paintPortraitMouth(Canvas canvas, Size size) {
    if (size.width < 24 || isSilentArticulatoryRig(rig)) {
      // Trạng thái nghỉ (sil): giữ nguyên nụ cười sứ gốc trên chân dung WebP.
      return;
    }

    final cx = size.width * 0.5;
    final cy = size.height * skin.mouthCenterY;
    final warm = skin.isWarmPalette;
    final cavityColor = warm ? _kMouthDark : _kPorcelainCavity;
    final tongueColor = warm ? _kTongue : _kPorcelainTongue;
    final seamColor =
        warm ? const Color(0xFF943B28) : const Color(0xFF355264);
    final rimColor =
        warm ? const Color(0xFFFAD0C0) : const Color(0xFFE8F5FC);

    // 1. Miếng vá mờ (RadialGradient) hòa tan rãnh cười tĩnh trên ảnh gốc.
    final patchW = size.width * skin.patchWidthRatio;
    final patchRect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: patchW,
      height: patchW * 0.325,
    );
    final patchPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Color.lerp(skin.skinBridgeTop, skin.skinBridgeBottom, 0.42)!
              .withValues(alpha: 0.94),
          skin.skinBridgeBottom.withValues(alpha: 0.0),
        ],
        stops: const [0.48, 1.0],
      ).createShader(patchRect);
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(1.0, 0.36);
    canvas.translate(-cx, -cy);
    canvas.drawCircle(Offset(cx, cy), patchW * 0.5, patchPaint);
    canvas.restore();

    // Tỷ lệ ngang/dọc từ 7 kênh cơ mặt:
    //   * lipSpread (E, ih, SS) kéo rộng khóe miệng
    //   * lipRound (oh, ou, CH, RR) thu tròn môi
    //   * jawOpen * (1 - 0.85 * lipPress) quyết định độ mở dọc
    final spreadFactor = 1.0 + 0.34 * rig.lipSpread - 0.34 * rig.lipRound;
    final wScale = skin.mouthWidthScale;
    final rx = (size.width * 0.038 * wScale * spreadFactor).clamp(
      size.width * 0.020 * wScale,
      size.width * 0.056 * wScale,
    );
    final effectiveOpen =
        (rig.jawOpen * (1.0 - 0.85 * rig.lipPress)).clamp(0.0, 1.0);

    // 2A. Mím môi (PP: /p, b, m/) hoặc khe khép hẹp.
    if (effectiveOpen < 0.09 && rig.lipBite < 0.35) {
      final pressWidth = rx * (1.0 - 0.12 * rig.lipPress);
      final seamPaint = Paint()
        ..color = seamColor
        ..style = PaintingStyle.stroke
        ..strokeWidth =
            math.max(1.1, size.width * (0.011 + 0.004 * rig.lipPress))
        ..strokeCap = StrokeCap.round;
      final path = Path()
        ..moveTo(cx - pressWidth, cy)
        ..quadraticBezierTo(
          cx,
          cy + size.height * (rig.lipPress > 0.4 ? 0.002 : 0.007),
          cx + pressWidth,
          cy,
        );
      canvas.drawPath(path, seamPaint);
      if (rig.lipPress > 0.4) {
        canvas.drawLine(
          Offset(cx - pressWidth * 0.72, cy + size.height * 0.008),
          Offset(cx + pressWidth * 0.72, cy + size.height * 0.008),
          Paint()
            ..color = rimColor.withValues(alpha: 0.38)
            ..strokeWidth = math.max(0.8, size.width * 0.006)
            ..strokeCap = StrokeCap.round,
        );
      }
      return;
    }

    // 2B. Răng cửa trên chạm môi dưới (FF: /f, v/).
    if (rig.lipBite >= 0.35 && effectiveOpen < 0.22) {
      final biteRy = size.height * 0.011;
      final cavity = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: rx * 1.85, height: biteRy * 2),
        Radius.circular(biteRy),
      );
      canvas.drawRRect(cavity, Paint()..color = cavityColor);
      canvas.save();
      canvas.clipRRect(cavity);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - rx * 0.68, cy - biteRy, rx * 1.36, biteRy * 1.25),
          const Radius.circular(1.6),
        ),
        Paint()..color = _kIvory.withValues(alpha: 0.92),
      );
      canvas.restore();
      canvas.drawRRect(
        cavity,
        Paint()
          ..color = rimColor.withValues(alpha: 0.44)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.8, size.width * 0.007),
      );
      return;
    }

    // 2C. Khoang miệng mở hữu cơ (aa, E, ih, oh, ou, TH, DD, kk, CH, SS, nn, RR).
    final ry = math.max(
      size.height * 0.008,
      size.height * (0.007 + 0.028 * effectiveOpen),
    );
    final mouthRect = Rect.fromCenter(
      center: Offset(cx, cy + ry * 0.16),
      width: rx * 2,
      height: ry * 2,
    );
    final cornerRadius = Radius.elliptical(
      rx * (0.62 + 0.38 * rig.lipRound),
      ry * (0.78 + 0.22 * rig.lipRound),
    );
    final mouthRRect = RRect.fromRectAndRadius(mouthRect, cornerRadius);

    canvas.drawRRect(mouthRRect, Paint()..color = cavityColor);

    canvas.save();
    canvas.clipRRect(mouthRRect);

    // Răng cửa trên sáng nhẹ khi hé hàm hoặc bè môi.
    if (effectiveOpen > 0.14 || rig.lipSpread > 0.25 || rig.tongueTip > 0.35) {
      final teethH = ry * (0.34 + 0.18 * rig.lipBite);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            cx - rx * 0.72,
            mouthRect.top - ry * 0.06,
            rx * 1.44,
            teethH,
          ),
          const Radius.circular(1.5),
        ),
        Paint()..color = _kIvory.withValues(alpha: 0.88),
      );
    }

    // Lưỡi: phân biệt TH (giữa răng), DD/nn (đầu lưỡi nâng), kk (gốc lưỡi), nguyên âm mở.
    if (rig.tongueTip > 0.68) {
      // TH (/θ, ð/): đầu lưỡi hé ngay dưới mép răng cửa trên.
      final tipRect = Rect.fromCenter(
        center: Offset(cx, mouthRect.top + ry * 0.56),
        width: rx * 1.15,
        height: ry * 0.78,
      );
      canvas.drawOval(tipRect, Paint()..color = tongueColor);
    } else if (rig.tongueTip > 0.35) {
      // DD / nn (/t, d, n, l/): đầu lưỡi vươn cao chạm lợi trên.
      final tipRect = Rect.fromCenter(
        center: Offset(cx, mouthRect.center.dy + ry * 0.18),
        width: rx * 1.22,
        height: ry * 1.15,
      );
      canvas.drawOval(tipRect, Paint()..color = tongueColor);
    } else if (effectiveOpen > 0.22 || rig.tongueBack > 0.45) {
      final lift = rig.tongueBack * ry * 0.28;
      final tongueRect = Rect.fromCenter(
        center: Offset(cx, mouthRect.bottom - ry * 0.22 - lift),
        width: rx * 1.38,
        height: ry * 1.18,
      );
      canvas.drawOval(tongueRect, Paint()..color = tongueColor);
    }

    canvas.restore();

    // Viền môi bắt sáng nhẹ chuẩn Apple 3D.
    canvas.drawRRect(
      mouthRRect,
      Paint()
        ..color = rimColor.withValues(alpha: 0.44)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, size.width * 0.007),
    );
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

/// View khẩu hình Sara (kích thước khóa theo dp, tự đồng bộ 2 diện mạo Lotus Boy).
class SaraArticulatoryView extends StatelessWidget {
  final ArticulatoryRig7 rig;
  final SaraArticulatoryMode mode;

  /// Kích thước cạnh (dp). Mặc định 44 (slot neo nội tuyến khi đọc).
  final double size;

  /// Ghi đè diện mạo (dùng trong bảng chọn hiển thị song song 2 mẫu).
  final MascotSkin? skinOverride;

  /// Bật vành sáng ngọc Jade khi AI đang suy nghĩ / xử lý (ngay cả khi im lặng).
  final bool busy;

  /// Làm dịu độ sáng khi bong bóng nổi thu nhỏ (autohide).
  final bool dimmed;

  /// Hiện viền tròn quanh chân dung.
  final bool showBorder;

  const SaraArticulatoryView({
    super.key,
    required this.rig,
    this.mode = SaraArticulatoryMode.front,
    this.size = 44.0,
    this.skinOverride,
    this.busy = false,
    this.dimmed = false,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    if (skinOverride != null) {
      return _buildForSkin(skinOverride!);
    }
    return ListenableBuilder(
      listenable: MascotSkinPreference.instance,
      builder: (context, _) => _buildForSkin(MascotSkinPreference.instance.skin),
    );
  }

  Widget _buildForSkin(MascotSkin skin) {
    final speaking = !isSilentArticulatoryRig(rig);
    final activeGlow = busy || speaking || mode == SaraArticulatoryMode.sagittal;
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
          ),
        ),
      );
    } else {
      inner = Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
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
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF163148), _kMidnight],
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
          CustomPaint(
            painter: SaraArticulatoryPainter(
              rig: rig,
              mode: SaraArticulatoryMode.front,
              skin: skin,
              overlayOnPortrait: true,
            ),
          ),
        ],
      );
    }

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: dimmed ? 0.68 : 1.0,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF07101E),
          border: showBorder
              ? Border.all(color: borderColor, width: borderWidth)
              : null,
          boxShadow: [
            BoxShadow(
              color: activeGlow
                  ? _kJade.withValues(alpha: 0.28)
                  : Colors.black.withValues(alpha: 0.34),
              blurRadius: activeGlow ? 14 : 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipOval(child: inner),
      ),
    );
  }
}

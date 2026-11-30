// lib/features/mascot/lipsync/widgets/sara_articulatory_painter.dart
//
// LS-P0-4 — Renderer R0-Vector: `SaraArticulatoryPainter` (PLAN-062 D3).
// Vẽ khẩu hình Sara bằng CustomPainter thuần Flutter — 0 MB tải thêm,
// 0 plugin mới, chạy cả 5 nền tảng (Android/iOS/Win/Linux/Web).
//
// Hai góc nhìn:
//   * front (chính diện): đầu lá bồ đề + môi/răng/lưỡi nhìn thẳng.
//   * sagittal (mặt cắt dọc): lưỡi chạm răng/lợi/ngạc mềm — dạy phát âm
//     chuẩn xác hơn 3D nhìn ngoài (phân biệt TH lưỡi giữa răng vs DD lưỡi
//     chạm lợi, kk gốc lưỡi chạm ngạc mềm).
//
// Painter chỉ vẽ hình (không vẽ chữ — nhãn IPA/viseme do widget cha vẽ,
// tránh i18n trong painter). Kích thước khóa theo dp, không phình theo
// fontScale (V6 Q11). Không có Ticker — animation do `SaraLipSyncStage`
// (P0-5) lái bằng Ticker 30 FPS khi speaking, 0 Ticker khi idle.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/articulatory_rig.dart';

/// Góc nhìn của renderer R0-Vector.
enum SaraArticulatoryMode {
  /// Chính diện — hòa quyện hình mẫu Lá Bồ Đề (Hidden Gift 04A).
  front,

  /// Mặt cắt dọc khoang miệng — thấy vị trí lưỡi.
  sagittal,
}

// Màu thương hiệu Sara (Hidden Gift 04A) — khớp mascot widgets.
const Color _kMidnight = Color(0xFF06121E);
const Color _kJade = Color(0xFF53D6BD);
const Color _kGold = Color(0xFFF4C95D);
const Color _kIvory = Color(0xFFF8F4EA);

// Màu chức năng miệng (ngoại lệ brand — cần phân biệt môi/răng/lưỡi).
const Color _kMouthDark = Color(0xFF2A1215);
const Color _kTongue = Color(0xFFE8A0A0);

/// Painter khẩu hình Sara theo [ArticulatoryRig7].
class SaraArticulatoryPainter extends CustomPainter {
  final ArticulatoryRig7 rig;
  final SaraArticulatoryMode mode;

  const SaraArticulatoryPainter({
    required this.rig,
    this.mode = SaraArticulatoryMode.front,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    switch (mode) {
      case SaraArticulatoryMode.front:
        _paintFront(canvas, size);
      case SaraArticulatoryMode.sagittal:
        _paintSagittal(canvas, size);
    }
  }

  @override
  bool shouldRepaint(covariant SaraArticulatoryPainter oldDelegate) =>
      oldDelegate.rig != rig || oldDelegate.mode != mode;

  // ── Chính diện ─────────────────────────────────────────────────────────

  void _paintFront(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final radius = math.min(size.width, size.height) / 2 * 0.92;

    // Đầu (lá bồ đề cách điệu — tròn, viền Jade).
    canvas.drawCircle(
      Offset(cx, cy),
      radius,
      Paint()..color = _kMidnight,
    );
    canvas.drawCircle(
      Offset(cx, cy),
      radius,
      Paint()
        ..color = _kJade
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Mắt.
    final eyeY = cy - radius * 0.28;
    final eyeR = radius * 0.08;
    final eyePaint = Paint()..color = _kIvory;
    canvas.drawCircle(Offset(cx - radius * 0.35, eyeY), eyeR, eyePaint);
    canvas.drawCircle(Offset(cx + radius * 0.35, eyeY), eyeR, eyePaint);

    // Miệng.
    final mouthCx = cx;
    final mouthCy = cy + radius * 0.38;
    final baseWidth = radius * 0.95;
    final width = (baseWidth *
            (0.55 + 0.65 * rig.lipSpread - 0.35 * rig.lipRound))
        .clamp(radius * 0.2, radius * 1.25);
    final maxHeight = radius * 0.6;
    var height = maxHeight * rig.jawOpen * (1.0 - rig.lipPress);
    if (height < 1.5) {
      // Mím môi / nghỉ: đường môi khép.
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
    // Môi ngoài (Gold).
    canvas.drawRRect(
      RRect.fromRectAndRadius(lipRect, Radius.circular(height / 2)),
      Paint()..color = _kGold,
    );
    // Khoang miệng (tối).
    final innerRect = Rect.fromCenter(
      center: Offset(mouthCx, mouthCy),
      width: width * 0.85,
      height: height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(innerRect, Radius.circular(height / 2)),
      Paint()..color = _kMouthDark,
    );
    // Răng trên (Ivory).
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
    // Lưỡi (hồng) — cao theo tongueTip.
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

  // ── Mặt cắt dọc ────────────────────────────────────────────────────────

  void _paintSagittal(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final upperY = h * 0.22;
    final lowerBaseY = h * 0.78;
    final lowerY = lowerBaseY + rig.jawOpen * h * 0.12;

    // Hàm trên + ngạc (Jade).
    final jawPaint = Paint()
      ..color = _kJade
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.08, upperY), Offset(w * 0.92, upperY), jawPaint);
    // Hàm dưới.
    canvas.drawLine(Offset(w * 0.08, lowerY), Offset(w * 0.92, lowerY), jawPaint);

    // Răng trên/dưới (Ivory) ở phía trước (phải).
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

    // Lưỡi: gốc (K) → đầu (N).
    // Gốc cao khi tongueBack=1 (kk chạm ngạc mềm); đầu cao khi tongueTip=1
    // (TH giữa răng) / 0.55 (DD chạm lợi).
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

/// View khẩu hình Sara (kích thước khóa theo dp).
class SaraArticulatoryView extends StatelessWidget {
  final ArticulatoryRig7 rig;
  final SaraArticulatoryMode mode;

  /// Kích thước cạnh (dp). Mặc định 44 (slot neo nội tuyến khi đọc).
  final double size;

  const SaraArticulatoryView({
    super.key,
    required this.rig,
    this.mode = SaraArticulatoryMode.front,
    this.size = 44.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: SaraArticulatoryPainter(rig: rig, mode: mode),
      ),
    );
  }
}

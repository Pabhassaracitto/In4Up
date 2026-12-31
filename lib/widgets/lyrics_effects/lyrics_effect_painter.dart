// lib/widgets/lyrics_effects/lyrics_effect_painter.dart
//
// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — vẽ bầy hạt.
//
// Chỉ 2 lệnh vẽ cho cả dòng (`drawRawPoints`), đệm `Float32List` tái sử dụng
// từ `LyricsEffectParticleField`. Không `saveLayer`, không `ImageFilter`, không
// đọc pixel, không cấp phát trong `paint()`.

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter/rendering.dart';

import '../../models/lyrics_effect_mode.dart';
import '../../services/lyrics_effect_timing.dart';
import 'lyrics_effect_particle_field.dart';

/// Nguồn thông báo vẽ lại: `CustomPainter.repaint` dùng chính đối tượng này,
/// nên khung hình mới KHÔNG dựng lại cây widget — chỉ `paint()` chạy lại.
class LyricsEffectFrameNotifier extends ChangeNotifier {
  LyricsEffectFrame? _frame;

  LyricsEffectFrame? get frame => _frame;

  /// Cập nhật khung hình; bỏ qua khi không đổi (nguồn phát đứng yên ⇒ không
  /// tốn pin cho việc vẽ lại vô ích).
  void update(LyricsEffectFrame? next) {
    if (next == null) {
      if (_frame == null) return;
      _frame = null;
      notifyListeners();
      return;
    }
    if (_frame != null && _frame!.sameAs(next)) return;
    _frame = next;
    notifyListeners();
  }

  void clear() => update(null);
}

class LyricsEffectPainter extends CustomPainter {
  LyricsEffectPainter({
    required this.field,
    required this.frames,
    required this.mode,
    required this.color,
  }) : super(repaint: frames);

  /// Bầy hạt đã dựng; `null` khi chưa lấy mẫu xong (chưa vẽ gì).
  final LyricsEffectParticleField? field;
  final LyricsEffectFrameNotifier frames;
  final LyricsEffectMode mode;
  final Color color;

  final Paint _paint = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = frames.frame;
    final field = this.field;
    if (frame == null || field == null) return;

    final alpha =
        LyricsEffectParticleField.alphaFor(frame).clamp(0.0, 1.0).toDouble();
    if (alpha <= .01) return;

    field.writeFrame(frame);
    final asPoints = mode != LyricsEffectMode.leafLetters;
    for (var bucket = 0; bucket < LyricsEffectParticleField.bucketCount; bucket++) {
      final slots = field.slotsFor(bucket);
      if (slots == 0) continue;
      final bucketAlpha = (alpha * (bucket == 0 ? .95 : .62)).clamp(0.0, 1.0);
      _paint
        ..color = color.withValues(alpha: bucketAlpha.toDouble())
        ..strokeWidth = bucket == 0 ? 1.6 : 2.4;
      canvas.drawRawPoints(
        asPoints ? ui.PointMode.points : ui.PointMode.lines,
        field.bufferFor(bucket),
        _paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant LyricsEffectPainter oldDelegate) =>
      oldDelegate.field != field ||
      oldDelegate.mode != mode ||
      oldDelegate.color != color;
}

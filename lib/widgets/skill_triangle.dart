import 'dart:math';

import 'package:in4up/core/language/localized_material.dart';

import '../core/theme/app_colors.dart';
import '../models/word_entry.dart';

class SkillTriangle extends StatelessWidget {
  final WordEntry word;
  final double size;
  final bool showLabels;
  final bool interactive;
  final void Function(Skill, double)? onScoreChanged;

  const SkillTriangle({
    super.key,
    required this.word,
    this.size = 120,
    this.showLabels = true,
    this.interactive = false,
    this.onScoreChanged,
  });

  String _localizedInitial(BuildContext context, String source) {
    final translated = context.uiText(source).trim();
    return translated.isEmpty ? '' : String.fromCharCode(translated.runes.first);
  }

  void _handleTouch(Offset localPosition) {
    final cb = onScoreChanged;
    if (!interactive || cb == null || size <= 0) return;
    final cx = size / 2;
    final cy = size / 2;
    final r = size * 0.42;
    if (r <= 0) return;

    final delta = localPosition - Offset(cx, cy);
    final axes = <Offset>[
      const Offset(0, -1),
      Offset(-cos(pi / 6), sin(pi / 6)),
      Offset(cos(pi / 6), sin(pi / 6)),
    ];

    var bestIdx = 0;
    var bestDot = -double.infinity;
    for (var i = 0; i < axes.length; i++) {
      final dot = delta.dx * axes[i].dx + delta.dy * axes[i].dy;
      if (dot > bestDot) {
        bestDot = dot;
        bestIdx = i;
      }
    }

    final projected = (bestDot / r).clamp(0.0, 1.0).toDouble();
    cb(Skill.values[bestIdx], projected);
  }

  @override
  Widget build(BuildContext context) {
    final chart = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TrianglePainter(
          understand: word.understand,
          listen: word.listen,
          read: word.read,
          showLabels: showLabels,
          interactive: interactive && onScoreChanged != null,
          labels: [
            _localizedInitial(context, 'HIỂU'),
            _localizedInitial(context, 'NGHE'),
            _localizedInitial(context, 'ĐỌC'),
          ],
        ),
      ),
    );

    if (!interactive || onScoreChanged == null) return chart;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (details) => _handleTouch(details.localPosition),
      onPanStart: (details) => _handleTouch(details.localPosition),
      onPanUpdate: (details) => _handleTouch(details.localPosition),
      child: chart,
    );
  }
}

class _TrianglePainter extends CustomPainter {
  final double understand, listen, read;
  final bool showLabels;
  final bool interactive;
  final List<String> labels;

  _TrianglePainter({
    required this.understand,
    required this.listen,
    required this.read,
    required this.labels,
    this.showLabels = true,
    this.interactive = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.shortestSide * 0.42;

    final vertices = <Offset>[
      Offset(cx, cy - r),
      Offset(cx - r * cos(pi / 6), cy + r * sin(pi / 6)),
      Offset(cx + r * cos(pi / 6), cy + r * sin(pi / 6)),
    ];

    // Frame
    final framePaint = Paint()
      ..color = Colors.white24
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final framePath = Path()..addPolygon(vertices, true);
    canvas.drawPath(framePath, framePaint);

    for (final v in vertices) {
      canvas.drawLine(Offset(cx, cy), v, framePaint);
    }

    // Data area
    final scores = [understand, listen, read];
    final dataPoints = List.generate(3, (i) {
      final dx = cx + (vertices[i].dx - cx) * scores[i];
      final dy = cy + (vertices[i].dy - cy) * scores[i];
      return Offset(dx, dy);
    });

    final fillPaint = Paint()
      ..color = _getAreaColor().withValues(alpha: 0.3)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = _getAreaColor()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final dataPath = Path()..addPolygon(dataPoints, true);
    canvas.drawPath(dataPath, fillPaint);
    canvas.drawPath(dataPath, strokePaint);

    // Dots
    final dotColors = [
      const Color(0xFF42A5F5),
      const Color(0xFF66BB6A),
      AppColors.danger,
    ];
    final dotRadius = interactive ? 5.5 : 4.0;
    for (int i = 0; i < 3; i++) {
      canvas.drawCircle(
        dataPoints[i],
        dotRadius,
        Paint()..color = dotColors[i],
      );
      if (interactive) {
        canvas.drawCircle(
          dataPoints[i],
          dotRadius,
          Paint()
            ..color = Colors.white70
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
      }
    }

    // Labels
    if (showLabels) {
      final labelOffsets = [
        Offset(cx - 4, cy - r - 16),
        Offset(cx - r * cos(pi / 6) - 14, cy + r * sin(pi / 6) + 4),
        Offset(cx + r * cos(pi / 6) + 4, cy + r * sin(pi / 6) + 4),
      ];

      for (int i = 0; i < 3; i++) {
        final tp = TextPainter(
          text: TextSpan(
            text: labels[i],
            style: TextStyle(
              color: dotColors[i],
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, labelOffsets[i]);
      }
    }
  }

  Color _getAreaColor() {
    final avg = (understand + listen + read) / 3;
    if (avg > 0.7) return AppColors.warning;
    if (avg > 0.4) return const Color(0xFF42A5F5);
    return AppColors.danger;
  }

  @override
  bool shouldRepaint(covariant _TrianglePainter old) =>
      old.understand != understand ||
      old.listen != listen ||
      old.read != read ||
      old.showLabels != showLabels ||
      old.interactive != interactive ||
      old.labels[0] != labels[0] ||
      old.labels[1] != labels[1] ||
      old.labels[2] != labels[2];
}

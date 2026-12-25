import 'dart:math' as math;
import 'sagittal_oral_geometry.dart';

/// A cubic segment in normalized sagittal coordinates, independent of Canvas.
class TongueContourSegment {
  const TongueContourSegment(
      this.start, this.control1, this.control2, this.end);
  final SagittalPoint start;
  final SagittalPoint control1;
  final SagittalPoint control2;
  final SagittalPoint end;

  SagittalPoint at(double t) {
    final u = 1 - t;
    return SagittalPoint(
      u * u * u * start.x +
          3 * u * u * t * control1.x +
          3 * u * t * t * control2.x +
          t * t * t * end.x,
      u * u * u * start.y +
          3 * u * u * t * control1.y +
          3 * u * t * t * control2.y +
          t * t * t * end.y,
    );
  }
}

/// Preserve the sampled contact landmark, but replace the extra apex vertex
/// and unconstrained Catmull overshoot with a single convex rounded cap.
/// The tip and ventral tip join with horizontal tangents, not a pointed horn.
/// All remaining controls stay in their segment's endpoint bounding box.
List<TongueContourSegment> roundedTongueContour(List<SagittalPoint> points,
    {required int tipIndex, double radius = .006}) {
  assert(points.length >= 4 &&
      tipIndex > 0 &&
      tipIndex < points.length - 2 &&
      radius > 0);
  final result = <TongueContourSegment>[];
  final n = points.length;
  SagittalPoint bounded(SagittalPoint p, SagittalPoint a, SagittalPoint b) =>
      SagittalPoint(
          p.x.clamp(math.min(a.x, b.x), math.max(a.x, b.x)).toDouble(),
          p.y.clamp(math.min(a.y, b.y), math.max(a.y, b.y)).toDouble());
  for (var i = 0; i < n; i++) {
    final a = points[i], b = points[(i + 1) % n];
    final prev = points[(i - 1 + n) % n], next = points[(i + 2) % n];
    var c1 = bounded(
        SagittalPoint(a.x + (b.x - prev.x) / 6, a.y + (b.y - prev.y) / 6),
        a,
        b);
    var c2 = bounded(
        SagittalPoint(b.x - (next.x - a.x) / 6, b.y - (next.y - a.y) / 6),
        a,
        b);
    if (i == tipIndex - 1) {
      c2 =
          SagittalPoint(b.x - math.min(radius * 2, (b.x - a.x).abs() / 2), b.y);
    } else if (i == tipIndex) {
      final front = math.max(a.x, b.x) + radius;
      c1 = SagittalPoint(front, a.y);
      c2 = SagittalPoint(front, b.y);
    } else if (i == tipIndex + 1) {
      c1 =
          SagittalPoint(a.x - math.min(radius * 2, (a.x - b.x).abs() / 2), a.y);
    }
    result.add(TongueContourSegment(a, c1, c2, b));
  }
  return result;
}

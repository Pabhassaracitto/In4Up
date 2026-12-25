import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/domain/articulatory_rig.dart';
import 'package:in4up/features/mascot/lipsync/domain/viseme_event.dart';
import 'package:in4up/features/mascot/lipsync/domain/sagittal_oral_geometry.dart';
import 'package:in4up/features/mascot/lipsync/domain/sagittal_tongue_contour.dart';

void checkCap(SagittalOralGeometry g) {
  final points = [...g.tongueDorsum, ...g.tongueVentral];
  final segments = roundedTongueContour(points, tipIndex: 3);
  expect(segments.length, points.length,
      reason: 'no extra pointed apex vertex');
  final tip = points[3], underside = points[4], cap = segments[3];
  expect(cap.start, tip);
  expect(cap.end, underside);
  expect(segments[2].end, tip);
  // Both joins have horizontal, consistently directed tangents.
  expect(segments[2].control2.y, tip.y);
  expect(cap.control1.y, tip.y);
  expect(cap.control2.y, underside.y);
  expect(segments[4].control1.y, underside.y);
  expect(cap.control1.x, greaterThan(tip.x));
  expect(segments[2].control2.x, lessThanOrEqualTo(tip.x));
  expect(cap.control2.x, greaterThan(underside.x));
  expect(segments[4].control1.x, lessThanOrEqualTo(underside.x));
  for (var i = 0; i <= 40; i++) {
    final p = cap.at(i / 40);
    expect(p.isFinite, isTrue);
    expect(
        p.y,
        inInclusiveRange(math.min(tip.y, underside.y) - 1e-9,
            math.max(tip.y, underside.y) + 1e-9));
    expect(p.x, lessThanOrEqualTo(math.max(tip.x, underside.x) + .006 + 1e-9));
  }
  for (var i = 0; i < segments.length; i++) {
    expect(segments[i].end, segments[(i + 1) % segments.length].start);
  }
}

void main() {
  test('all visemes keep a bounded rounded tip and exact sampled contact', () {
    for (final v in VisemeId.values) {
      checkCap(SagittalOralGeometry.sample(rigForViseme(v), viseme: v));
    }
  });
  test(
      'coarticulated tip stays rounded through transitions, without snapping targets',
      () {
    for (final a in VisemeId.values) {
      final first = SagittalOralGeometry.sample(rigForViseme(a), viseme: a);
      for (final b in [VisemeId.dd, VisemeId.th, VisemeId.aa, VisemeId.ou]) {
        final second = SagittalOralGeometry.sample(rigForViseme(b), viseme: b);
        for (final t in [.25, .5, .75]) {
          checkCap(first.lerpTo(second, t));
        }
      }
    }
  });
}

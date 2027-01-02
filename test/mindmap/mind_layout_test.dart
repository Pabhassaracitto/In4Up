// PLAN-065 §14 — bất biến của bộ máy bố cục: không chồng lấp, đúng phía,
// nhánh gập biến mất khỏi bản đồ.
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mindmap/mind_layout.dart';
import 'package:in4up/features/mindmap/mind_node.dart';
import 'package:in4up/features/mindmap/mind_outline.dart';

MindNode sample() => parseMindOutline('Gốc', '''
# A
- a1
- a2
# B
- b1
''');

void expectNoOverlaps(Map<String, Rect> rects) {
  final entries = rects.entries.toList();
  for (var i = 0; i < entries.length; i++) {
    for (var j = i + 1; j < entries.length; j++) {
      final a = entries[i].value;
      final b = entries[j].value;
      expect(a.overlaps(b), isFalse,
          reason: '${entries[i].key} chồng ${entries[j].key}');
    }
  }
}

void main() {
  group('balanced', () {
    test('mọi nút hiện có rect, không chồng lấp, nằm trong khung', () {
      final root = sample();
      final result = layoutMindTree(root);
      // Gốc + A + a1 + a2 + B + b1.
      expect(result.rects, hasLength(6));
      expectNoOverlaps(result.rects);
      for (final r in result.rects.values) {
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.top, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(result.size.width + 0.01));
        expect(r.bottom, lessThanOrEqualTo(result.size.height + 0.01));
      }
    });

    test('con chẵn ở bên phải gốc, con lẻ ở bên trái gốc', () {
      final root = sample();
      final result = layoutMindTree(root);
      final rootRect = result.rects[root.id]!;
      final a = root.children[0];
      final b = root.children[1];
      expect(result.rects[a.id]!.center.dx,
          greaterThan(rootRect.center.dx));
      expect(result.rects[b.id]!.center.dx, lessThan(rootRect.center.dx));
    });

    test('nhánh gập không có rect của nút con', () {
      final root = sample();
      root.children[0].collapsed = true; // gập A → a1, a2 ẩn
      final result = layoutMindTree(root);
      final a1 = root.children[0].children[0];
      expect(result.rects.containsKey(a1.id), isFalse);
      expect(result.rects.containsKey(root.children[0].id), isTrue);
    });
  });

  group('logic', () {
    test('mọi nút con nằm hẳn bên phải nút cha', () {
      final root = sample();
      final result = layoutMindTree(root, kind: MindLayoutKind.logic);
      expectNoOverlaps(result.rects);
      final rootRect = result.rects[root.id]!;
      for (final child in root.children) {
        expect(result.rects[child.id]!.left,
            greaterThanOrEqualTo(rootRect.right));
      }
      final a = root.children[0];
      final aRect = result.rects[a.id]!;
      for (final grandchild in a.children) {
        expect(result.rects[grandchild.id]!.left,
            greaterThanOrEqualTo(aRect.right));
      }
    });
  });

  test('cây chỉ có gốc vẫn bố cục được', () {
    final root = MindNode(id: 'n0', text: 'Một mình');
    final result = layoutMindTree(root);
    expect(result.rects, hasLength(1));
    expect(result.size.width, greaterThan(0));
  });
}

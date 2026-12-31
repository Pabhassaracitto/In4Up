// THƯ-59 — sửa cây mindmap (mind_edit): đổi nhãn / thêm nút con / xoá
// nút trên hàm thuần, gồm kỷ luật gốc không xoá và trần số nút.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mindmap/mind_edit.dart';
import 'package:in4up/features/mindmap/mind_node.dart';
import 'package:in4up/features/mindmap/mind_outline.dart';

MindNode sampleTree() => parseMindOutline('Gốc', '- A\n  - A1\n- B');

Set<String> allIds(MindNode root) {
  final out = <String>{};
  void walk(MindNode n) {
    out.add(n.id);
    n.children.forEach(walk);
  }

  walk(root);
  return out;
}

void main() {
  group('mindRenameNode', () {
    test('đổi nhãn nút có thật, cắt khoảng trắng hai đầu', () {
      final root = sampleTree();
      final a = root.children[0];
      expect(mindRenameNode(root, a.id, '  A mới  '), isTrue);
      expect(a.text, 'A mới');
    });

    test('nhãn rỗng bị từ chối và giữ nhãn cũ', () {
      final root = sampleTree();
      final a = root.children[0];
      expect(mindRenameNode(root, a.id, '   '), isFalse);
      expect(a.text, 'A');
    });

    test('id không tồn tại → false', () {
      final root = sampleTree();
      expect(mindRenameNode(root, 'n-khong-co', 'X'), isFalse);
    });
  });

  group('mindAddChildNode', () {
    test('thêm con vào đúng cha và mở nhánh đang gập', () {
      final root = sampleTree();
      final a = root.children[0]..collapsed = true;
      final created = mindAddChildNode(root, a.id, text: 'Con mới');
      expect(created, isNotNull);
      expect(a.children.last.id, created!.id);
      expect(created.text, 'Con mới');
      expect(a.collapsed, isFalse);
    });

    test('id mới không trùng id đang sống, kể cả sau khi xoá', () {
      final root = sampleTree();
      final first = mindAddChildNode(root, root.id)!;
      expect(mindRemoveNode(root, first.id), isTrue);
      mindAddChildNode(root, root.id);
      mindAddChildNode(root, root.id);
      final ids = <String>[];
      void walk(MindNode n) {
        ids.add(n.id);
        n.children.forEach(walk);
      }

      walk(root);
      expect(ids.toSet().length, ids.length, reason: 'id trùng: $ids');
      expect(allIds(root), containsAll(ids));
    });

    test('cha không tồn tại → null', () {
      final root = sampleTree();
      expect(mindAddChildNode(root, 'n-lac'), isNull);
    });

    test('chạm trần kMindMaxNodes → null', () {
      final root = sampleTree();
      final target = kMindMaxNodes - root.count();
      for (var i = 0; i < target; i++) {
        root.children.add(MindNode(id: 'x$i', text: 't$i'));
      }
      expect(root.count(), kMindMaxNodes);
      expect(mindAddChildNode(root, root.id), isNull);
    });
  });

  group('mindRemoveNode', () {
    test('xoá cả nhánh con bên dưới', () {
      final root = sampleTree();
      final a = root.children[0];
      final a1 = a.children.single;
      expect(mindRemoveNode(root, a.id), isTrue);
      expect(root.find(a.id), isNull);
      expect(root.find(a1.id), isNull);
      expect(root.children.map((c) => c.text), ['B']);
    });

    test('gốc không xoá được', () {
      final root = sampleTree();
      expect(mindRemoveNode(root, root.id), isFalse);
      expect(root.find(root.id), same(root));
    });

    test('id không tồn tại → false', () {
      final root = sampleTree();
      expect(mindRemoveNode(root, 'n-lac'), isFalse);
    });
  });

  test('dàn ý phản ánh các sửa đổi (cùng một cây cho Map và Outline)', () {
    final root = sampleTree();
    final b = root.children[1];
    mindRenameNode(root, b.id, 'B mới');
    final aChild = root.children[0].children.single;
    mindRemoveNode(root, aChild.id);
    mindAddChildNode(root, b.id, text: 'B-con');

    final lines = mindOutlineText(root).split('\n');
    expect(lines, contains('B mới'));
    expect(lines, contains('  B-con'));
    expect(lines.any((l) => l.trim() == 'A1'), isFalse);
    // Vòng tròn: dàn ý đã sửa đọc lại thành đúng cấu trúc.
    final rebuilt = parseMindOutline(root.text, mindOutlineText(root));
    expect(
      rebuilt.children.map((c) => c.text),
      containsAll(['A', 'B mới']),
    );
  });
}

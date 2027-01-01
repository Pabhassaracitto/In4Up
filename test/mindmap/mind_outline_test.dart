// PLAN-065 §14 — nửa Outline của mindmap: chữ thụt lề ⇄ cây, và JSON
// additive (thiếu khóa mới không hỏng dữ liệu cũ).
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mindmap/mind_node.dart';
import 'package:in4up/features/mindmap/mind_outline.dart';

List<String> structureOf(MindNode node) {
  final out = <String>[];
  void walk(MindNode n, int depth) {
    out.add('${'  ' * depth}${n.text}');
    for (final c in n.children) {
      walk(c, depth + 1);
    }
  }

  walk(node, 0);
  return out;
}

void main() {
  group('parseMindOutline', () {
    test('tiêu đề mở nhánh, bullet thụt lề lồng dưới dòng trước', () {
      final root = parseMindOutline('Bài học', '''
# Phần một
- ý 1.1
  - ý 1.1.1
- ý 1.2
## Phần một A
ý thường 1.A.1
# Phần hai
''');
      expect(structureOf(root), [
        'Bài học',
        '  Phần một',
        '    ý 1.1',
        '      ý 1.1.1',
        '    ý 1.2',
        '    Phần một A',
        '      ý thường 1.A.1',
        '  Phần hai',
      ]);
    });

    test('nhảy cấp đột ngột gắn vào nút nông nhất còn mở', () {
      final root = parseMindOutline('Gốc', '''
- một
      - thụt sáu cấp
- hai
''');
      expect(structureOf(root), [
        'Gốc',
        '  một',
        '    thụt sáu cấp',
        '  hai',
      ]);
    });

    test('bullet số và dấu sao được bỏ nhãn', () {
      final root = parseMindOutline('Gốc', '''
1. thứ nhất
2) thứ hai
* thứ ba
''');
      expect(root.children.map((c) => c.text).toList(),
          ['thứ nhất', 'thứ hai', 'thứ ba']);
    });

    test('vòng tròn dàn ý → cây → dàn ý giữ nguyên cấu trúc', () {
      final root = parseMindOutline('Gốc', '''
# A
- a1
  - a1.1
# B
- b1
''');
      final reparsed = parseMindOutline('Gốc', mindOutlineText(root));
      expect(structureOf(reparsed), structureOf(root));
    });

    test('thân rỗng cho cây chỉ có gốc', () {
      final root = parseMindOutline('Chỉ gốc', '');
      expect(root.children, isEmpty);
      expect(mindOutlineText(root), '');
    });
  });

  group('visibleMindRows', () {
    test('nhánh gập bị ẩn khỏi hàng đang hiện', () {
      final root = parseMindOutline('Gốc', '''
# A
- a1
# B
''');
      root.children.first.collapsed = true;
      final texts = visibleMindRows(root).map((r) => r.node.text).toList();
      expect(texts, ['Gốc', 'A', 'B']);
    });
  });

  group('JSON additive (trường ảnh/âm thanh bước sau)', () {
    test('round-trip giữ cấu trúc và trường img/aud', () {
      final root = MindNode(
        id: 'n0',
        text: 'Gốc',
        children: [
          MindNode(
            id: 'n1',
            text: 'Nhánh có ảnh',
            imageRef: 'media/cat.png',
            audioRef: 'media/cat.mp3',
          ),
        ],
      );
      final back = mindTreeFromJson(mindTreeToJson(root));
      expect(back, isNotNull);
      expect(structureOf(back!), ['Gốc', '  Nhánh có ảnh']);
      expect(back.children.single.imageRef, 'media/cat.png');
      expect(back.children.single.audioRef, 'media/cat.mp3');
    });

    test('JSON cũ thiếu khóa mới vẫn đọc được', () {
      final back = mindTreeFromJson({
        'v': 1,
        'root': {
          't': 'Gốc cũ',
          'id': 'n0',
          'k': [
            {'t': 'Con', 'id': 'n1'},
          ],
        },
      });
      expect(back, isNotNull);
      expect(back!.children.single.imageRef, isNull);
      expect(back.children.single.audioRef, isNull);
    });
  });
}

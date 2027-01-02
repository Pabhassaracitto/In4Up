// PLAN-065 §14 — chuyển đổi hai chiều giữa dàn ý chữ và cây MindNode.
//
// Đây là nửa "Outline" của cơ chế hai chế độ: cùng một cây vừa vẽ thành
// sơ đồ (mind_layout.dart) vừa hiện/sửa thành chữ thụt lề. Quy ước đọc
// (đơn giản hoá từ parseOutline của Artefact cho khớp thói quen ghi
// chú của In4Up):
//  * `#`..`######` mở nhánh theo cấp tiêu đề (gốc = cấp 0).
//  * Thụt lề (2 khoảng trắng hoặc 1 tab = một cấp) lồng dưới dòng trước.
//  * Gạch đầu dòng `-`, `*`, `•`, số `1.`/`1)` ở đầu dòng được bỏ nhãn,
//    cấp của chúng tính theo thụt lề (không thụt = con của gốc).
// Nhảy cấp đột ngột (thụt 4 cấp một lúc) gắn vào nút nông nhất còn mở —
// file hỏng vẫn dựng được cây tốt nhất có thể, không ném lỗi.
import 'mind_node.dart';

final RegExp _headingPattern = RegExp(r'^(#{1,6})\s+(.*)$');
final RegExp _bulletPattern = RegExp(r'^(?:[-*•]|\d+[.)])\s+(.*)$');

/// Dựng cây từ [title] (nút gốc) + thân [body] dạng dàn ý.
/// Trần [kMindMaxNodes] nút: quá trần thì dừng lặng phần còn lại.
MindNode parseMindOutline(String title, String body) {
  final root = MindNode(id: 'n0', text: title.trim());
  var nextId = 1;
  // Ngăn xếp (nút, cấp sâu): gốc ở cấp 0.
  final stack = <(MindNode, int)>[(root, 0)];
  // Cấp của tiêu đề gần nhất: dòng thường/bullet không thụt nằm DƯỚI tiêu
  // đề đó một cấp (như thói quen ghi chú thật), không phải ngang hàng.
  var headingBase = 0;

  for (final rawLine in body.split('\n')) {
    if (nextId >= kMindMaxNodes) break;
    final line = rawLine.replaceAll('\r', '');
    if (line.trim().isEmpty) continue;

    var depth = 0;
    String text;
    final heading = _headingPattern.firstMatch(line.trim());
    if (heading != null) {
      depth = heading.group(1)!.length; // # = 1, ## = 2, ...
      headingBase = depth;
      text = heading.group(2)!.trim();
    } else {
      var spaces = 0;
      for (final ch in line.codeUnits) {
        if (ch == 0x20) {
          spaces++;
        } else if (ch == 0x09) {
          spaces += 2;
        } else {
          break;
        }
      }
      depth = headingBase + 1 + (spaces ~/ 2);
      var content = line.trim();
      final bullet = _bulletPattern.firstMatch(content);
      if (bullet != null) content = bullet.group(1)!.trim();
      text = content;
    }
    if (text.isEmpty) continue;

    while (stack.length > 1 && stack.last.$2 >= depth) {
      stack.removeLast();
    }
    final node = MindNode(id: 'n$nextId', text: text);
    nextId++;
    stack.last.$1.children.add(node);
    stack.add((node, depth));
  }
  return root;
}

/// Cây thành dàn ý chữ: con của gốc không thụt, mỗi cấp sâu thêm 2 khoảng
/// trắng — đúng khuôn để `parseMindOutline` đọc lại ra cùng cấu trúc.
String mindOutlineText(MindNode root) {
  final lines = <String>[];
  void walk(MindNode node, int depth) {
    for (final child in node.children) {
      lines.add('${'  ' * depth}${child.text.replaceAll('\n', ' ').trim()}');
      walk(child, depth + 1);
    }
  }

  walk(root, 0);
  return lines.join('\n');
}

/// Một hàng của chế độ Outline: nút + cấp sâu của nó (gốc = 0).
typedef MindOutlineRow = ({MindNode node, int depth});

/// Các hàng đang hiện của cây (bỏ qua phần dưới nút đang gập), theo thứ
/// tự đọc của dàn ý. Gốc đứng đầu danh sách.
List<MindOutlineRow> visibleMindRows(MindNode root) {
  final rows = <MindOutlineRow>[];
  void walk(MindNode node, int depth) {
    rows.add((node: node, depth: depth));
    if (node.collapsed) return;
    for (final c in node.children) {
      walk(c, depth + 1);
    }
  }

  walk(root, 0);
  return rows;
}

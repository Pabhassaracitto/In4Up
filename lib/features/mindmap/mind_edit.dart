// PLAN-065 §14 (đợt rà mã THƯ-59 của hub) — sửa cây Mindmap tại chỗ:
// đổi nhãn, thêm nút con, xoá nút. Hàm thuần trên MindNode để test
// không cần widget; màn hình mind_map_screen chỉ lo gesture/dialog.
//
// Kỷ luật: nhãn rỗng không áp dụng; gốc không xoá được (cây luôn có
// gốc — tài liệu rỗng vẫn là gốc trơ); id nút mới không trùng id nào
// đang có trong cây (định dạng n<counter> như parser); trần
// kMindMaxNodes vẫn giữ.
import 'mind_node.dart';

/// Đặt lại nhãn cho nút [id]. Trả false khi không thấy nút hoặc nhãn
/// mới rỗng sau khi cắt khoảng trắng (nhãn cũ giữ nguyên).
bool mindRenameNode(MindNode root, String id, String newText) {
  final trimmed = newText.trim();
  if (trimmed.isEmpty) return false;
  final node = root.find(id);
  if (node == null) return false;
  node.text = trimmed;
  return true;
}

/// Id mới theo khuôn parser (`n<counter>`) mà chưa nút nào trong cây
/// dùng — kể cả sau khi đã xoá nút ở giữa phiên.
String _freshMindId(MindNode root) {
  final used = <String>{};
  void walk(MindNode n) {
    used.add(n.id);
    n.children.forEach(walk);
  }

  walk(root);
  var counter = root.count() + 1;
  while (used.contains('n$counter')) {
    counter++;
  }
  return 'n$counter';
}

/// Thêm một nút con dưới [parentId] với nhãn ban đầu (mặc định
/// "Ý mới" — màn hình mở trình sửa nhãn ngay sau đó). Nhánh cha đang
/// gập sẽ được mở để nút mới nhìn thấy được. Trả null khi không thấy
/// nút cha hoặc cây đã chạm trần [kMindMaxNodes].
MindNode? mindAddChildNode(
  MindNode root,
  String parentId, {
  String text = 'Ý mới',
}) {
  if (root.count() >= kMindMaxNodes) return null;
  final parent = root.find(parentId);
  if (parent == null) return null;
  final label = text.trim();
  final node = MindNode(
    id: _freshMindId(root),
    text: label.isEmpty ? 'Ý mới' : label,
  );
  parent.children.add(node);
  parent.collapsed = false;
  return node;
}

/// Xoá nút [id] cùng toàn bộ cây con dưới nó. Gốc không xoá được;
/// trả false khi id là gốc hoặc không thấy nút.
bool mindRemoveNode(MindNode root, String id) {
  if (id == root.id) return false;
  bool removeFrom(MindNode parent) {
    final index = parent.children.indexWhere((c) => c.id == id);
    if (index >= 0) {
      parent.children.removeAt(index);
      return true;
    }
    return parent.children.any(removeFrom);
  }

  return removeFrom(root);
}

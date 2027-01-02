// PLAN-065 §14 — cây ý tưởng cho Mindmap hai chế độ (Map ⇄ Outline).
//
// Model thuần, không Flutter widget: cây được dựng từ dàn ý chữ
// (mind_outline.dart) hoặc từ JSON đã lưu, vẽ bởi mind_layout.dart +
// mind_map_screen.dart. Học pattern từ Artefact (MindMap.kt) nhưng viết
// lại cho In4Up: ngữ nghĩa tri thức (ConceptNode/Evidence/ôn tập) là lớp
// việc sau (PLAN-043 Pha E), không nằm trong model này.
//
// Trường dành sẵn cho bước sau theo yêu cầu owner (chèn ảnh/âm thanh vào
// nút, rồi kiểm tra ôn tập ngay trên sơ đồ): `imageRef`/`audioRef` là
// tham chiếu tuỳ chọn (đường dẫn trong thư mục bền vững của app hoặc id
// tài sản trong pack) — hiện chưa có UI gắn vào, nhưng có trong schema
// từ đầu để mai này thêm vào là additive, không migrate dữ liệu cũ.
// Cùng kỷ luật đó: JSON cũ thiếu khóa ⇒ null; khóa lạ bị bỏ qua.

/// Trần số nút của một cây — chống file dàn ý khổng lồ làm layout treo.
const int kMindMaxNodes = 5000;

/// Một ý trong cây. [id] ổn định trong một phiên dựng cây (parser cấp
/// tuần tự `n0`, `n1`...); JSON đã lưu giữ nguyên id theo tệp.
class MindNode {
  MindNode({
    required this.id,
    required this.text,
    List<MindNode>? children,
    this.collapsed = false,
    this.imageRef,
    this.audioRef,
  }) : children = children ?? <MindNode>[];

  final String id;

  /// Nhãn nút — sửa được tại chỗ khi người dùng đổi tên nút trên màn
  /// Mindmap (mind_edit.dart); parser/JSON cấp giá trị lúc dựng cây.
  String text;
  final List<MindNode> children;

  /// Đang gập nhánh: layout và outline đều ẩn phần dưới nút này.
  bool collapsed;

  /// Bước sau (Phase 4b): ảnh gắn vào nút — hiện chỉ là tham chiếu dữ liệu.
  final String? imageRef;

  /// Bước sau (Phase 4b): âm thanh gắn vào nút (đọc từ/ghi âm) — hiện chỉ
  /// là tham chiếu dữ liệu.
  final String? audioRef;

  bool get hasChildren => children.isNotEmpty;

  /// Số nút trong cây con tính cả nút này (gồm cả nhánh đang gập).
  int count() {
    var n = 1;
    for (final c in children) {
      n += c.count();
    }
    return n;
  }

  /// Số nút con trực tiếp đang bị ẩn vì nút này đang gập (để vẽ "+N").
  int get hiddenDescendantCount => collapsed ? count() - 1 : 0;

  MindNode? find(String id) {
    if (this.id == id) return this;
    for (final c in children) {
      final hit = c.find(id);
      if (hit != null) return hit;
    }
    return null;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        't': text,
        'id': id,
        if (collapsed) 'f': true,
        if (imageRef != null && imageRef!.isNotEmpty) 'img': imageRef,
        if (audioRef != null && audioRef!.isNotEmpty) 'aud': audioRef,
        if (children.isNotEmpty)
          'k': children.map((c) => c.toJson()).toList(growable: false),
      };

  /// Đọc một nút từ JSON. [budget] là số nút còn lại được phép đọc (chống
  /// file hỏng/nested sâu vô hạn) — hết ngân sách thì dừng lặng, như cách
  /// Artefact đọc JSON mindmap của họ.
  static MindNode? fromJson(Object? raw, List<int> budget) {
    if (raw is! Map) return null;
    if (budget.isNotEmpty && budget.first <= 0) return null;
    if (budget.isNotEmpty) budget[0]--;
    final text = raw['t']?.toString() ?? '';
    final id = raw['id']?.toString() ?? '';
    final node = MindNode(
      id: id.isEmpty ? 'n?' : id,
      text: text,
      collapsed: raw['f'] == true,
      imageRef: _nonEmptyString(raw['img']),
      audioRef: _nonEmptyString(raw['aud']),
    );
    final kids = raw['k'];
    if (kids is List) {
      for (final k in kids) {
        final child = fromJson(k, budget);
        if (child != null) node.children.add(child);
      }
    }
    return node;
  }

  static String? _nonEmptyString(Object? v) {
    final s = v?.toString() ?? '';
    return s.trim().isEmpty ? null : s;
  }
}

/// Toàn bộ cây đã lưu: `{'v':1,'root':{...}}`. Đọc không bao giờ ném.
MindNode? mindTreeFromJson(Map<String, dynamic> json) {
  final budget = <int>[kMindMaxNodes];
  return MindNode.fromJson(json['root'], budget);
}

Map<String, dynamic> mindTreeToJson(MindNode root) => <String, dynamic>{
      'v': 1,
      'root': root.toJson(),
    };

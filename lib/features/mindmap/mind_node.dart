// PLAN-065 §14 — cây ý tưởng cho Mindmap hai chế độ (Map ⇄ Outline).
//
// Model thuần, không Flutter widget: cây được dựng từ dàn ý chữ
// (mind_outline.dart) hoặc từ JSON đã lưu, vẽ bởi mind_layout.dart +
// mind_map_screen.dart. Học pattern từ Artefact (MindMap.kt) nhưng viết
// lại cho In4Up: ngữ nghĩa tri thức (ConceptNode/Evidence/ôn tập) là lớp
// việc sau (PLAN-043 Pha E), không nằm trong model này.
//
// Trường dành cho Phase 4b (gắn ảnh/âm thanh vào nút): `imageRef`/
// `audioRef` là tham chiếu tuỳ chọn (đường dẫn trong thư mục bền vững
// của app hoặc id tài sản trong pack). Phase 4b S1 đã có UI gắn/bỏ tại
// chỗ (mind_map_screen) và round-trip qua JSON (`img`/`aud`) lẫn dàn
// ý chữ (`@img`/`@aud` — xem mind_outline.dart). Cùng kỷ luật additive:
// JSON cũ thiếu khóa ⇒ null; khóa lạ bị bỏ qua, không migrate dữ liệu.
//
// Phase 4b S2: `wordId` là khoá ĐÃ CÓ của hệ (`WordEntry.id`) — nút chỉ
// tham chiếu tới mục học sẵn có, TUYỆT ĐỐI không sinh identity từ vựng
// mới. JSON `wid` / dàn ý `@word <id>` additive như `img`/`aud`.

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
    this.wordId,
  }) : children = children ?? <MindNode>[];

  final String id;

  /// Nhãn nút — sửa được tại chỗ khi người dùng đổi tên nút trên màn
  /// Mindmap (mind_edit.dart); parser/JSON cấp giá trị lúc dựng cây.
  String text;
  final List<MindNode> children;

  /// Đang gập nhánh: layout và outline đều ẩn phần dưới nút này.
  bool collapsed;

  /// Bước sau (Phase 4b): ảnh gắn vào nút — tham chiếu đường dẫn trong
  /// thư mục bền vững của app (hoặc id tài sản trong pack). Để mutable
  /// như [text]/[collapsed] vì người dùng gắn/bỏ tại chỗ trên màn hình.
  String? imageRef;

  /// Bước sau (Phase 4b): âm thanh gắn vào nút (đọc từ/ghi âm) — tham
  /// chiếu đường dẫn, mutable như [imageRef].
  String? audioRef;

  /// Phase 4b S2: khoá `WordEntry.id` của mục học sẵn có. Null = nút
  /// chưa gắn mục học (giữ nguyên hành vi chạm cũ). Không tự chế ID mới.
  String? wordId;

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

  /// Gắn ảnh [ref] vào nút này (Phase 4b). Giá trị rỗng bị từ chối
  /// (giữ ảnh cũ) — cùng kỷ luật nhãn rỗng của mindRenameNode.
  void attachImage(String ref) {
    final trimmed = ref.trim();
    if (trimmed.isEmpty) return;
    imageRef = trimmed;
  }

  /// Gắn âm thanh [ref] vào nút này. Giá trị rỗng bị từ chối.
  void attachAudio(String ref) {
    final trimmed = ref.trim();
    if (trimmed.isEmpty) return;
    audioRef = trimmed;
  }

  /// Bỏ ảnh đã gắn (gọi khi người dùng chọn «Bỏ ảnh» hoặc xoá nút).
  void detachImage() => imageRef = null;

  /// Bỏ âm thanh đã gắn.
  void detachAudio() => audioRef = null;

  /// Gắn mục học sẵn có theo đúng khoá `WordEntry.id`. Ref rỗng bị từ chối.
  void attachWord(String wordEntryId) {
    final trimmed = wordEntryId.trim();
    if (trimmed.isEmpty) return;
    wordId = trimmed;
  }

  /// Bỏ liên kết tới mục học (không xoá WordEntry).
  void detachWord() => wordId = null;

  /// Có gắn ảnh hoặc âm thanh — dùng để hiện badge trên nút (Map/Outline).
  bool get hasMedia => imageRef != null || audioRef != null;

  /// Có gắn mục học sẵn có (Phase 4b S2).
  bool get hasWordLink => wordId != null && wordId!.trim().isNotEmpty;

  Map<String, dynamic> toJson() => <String, dynamic>{
        't': text,
        'id': id,
        if (collapsed) 'f': true,
        if (imageRef != null && imageRef!.isNotEmpty) 'img': imageRef,
        if (audioRef != null && audioRef!.isNotEmpty) 'aud': audioRef,
        if (hasWordLink) 'wid': wordId!.trim(),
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
      wordId: _nonEmptyString(raw['wid'])?.trim(),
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

// PLAN-065 §14 — bố cục cây cho chế độ Map, thuần số học (không widget).
//
// Hai bố cục đầu (chọn từ 6 kiểu của Artefact cho vừa nhu cầu thật):
//  * balanced — gốc ở giữa, con cấp 1 trải hai phía (chẵn bên phải,
//    lẻ bên trái), các cấp dưới đi tiếp theo phía của cha.
//  * logic — mọi nhánh đi một phía (trái→phải), đúng hình cây logic.
// Nhánh đang gập (`collapsed`) không được bố cục và không vẽ.
// Kích thước nút ước lượng theo độ dài chữ (chưa đo font thật) — đủ ổn
// định để layout kiểm chứng bằng test; painter vẽ chữ trong đúng rect
// này và cắt bằng ellipsis khi tràn.
import 'dart:ui' show Offset, Rect, Size;

import 'mind_node.dart';

enum MindLayoutKind { balanced, logic }

/// Con đang hiện của một nút (rỗng khi nút đang gập).
List<MindNode> visibleMindChildren(MindNode node) =>
    node.collapsed ? const [] : node.children;

const double _gapX = 56;
const double _gapY = 14;

double mindNodeWidthFor(String text, {required bool isRoot}) {
  final chars = text.runes.length;
  final base = chars * (isRoot ? 8.5 : 7.5) + 30;
  return base.clamp(isRoot ? 96 : 68, 264).toDouble();
}

double mindNodeHeightFor({required bool isRoot}) => isRoot ? 46 : 36;

/// Kết quả bố cục: rect từng nút theo id + kích thước toàn đồ.
final class MindLayoutResult {
  const MindLayoutResult({required this.rects, required this.size});

  final Map<String, Rect> rects;
  final Size size;

  Rect? rectOf(MindNode node) => rects[node.id];
}

final class _Box {
  const _Box({
    required this.width,
    required this.height,
    required this.rootDx,
    required this.rootDy,
  });

  final double width;
  final double height;

  /// Tâm của nút gốc của cây con, đo từ mép trái/trên của hộp cây con.
  final double rootDx;
  final double rootDy;
}

/// Bố cục toàn cây. Gốc luôn ở đầu ra; nút bị gập không có rect.
MindLayoutResult layoutMindTree(
  MindNode root, {
  MindLayoutKind kind = MindLayoutKind.balanced,
}) {
  final boxes = <String, _Box>{};
  _measureAll(root, true, boxes);
  final rects = <String, Rect>{};

  if (kind == MindLayoutKind.logic) {
    final box = boxes[root.id]!;
    _placeSubtree(root, box, 0, 0, false, true, boxes, rects);
    return MindLayoutResult(rects: rects, size: Size(box.width, box.height));
  }

  // Balanced: gom con cấp 1 theo chẵn/lẻ hai phía gốc.
  final kids = visibleMindChildren(root);
  final rootW = mindNodeWidthFor(root.text, isRoot: true);
  final rootH = mindNodeHeightFor(isRoot: true);
  final rightKids = <MindNode>[
    for (var i = 0; i < kids.length; i++)
      if (i.isEven) kids[i],
  ];
  final leftKids = <MindNode>[
    for (var i = 0; i < kids.length; i++)
      if (i.isOdd) kids[i],
  ];
  final rightSize = _groupSize(rightKids, boxes);
  final leftSize = _groupSize(leftKids, boxes);

  final leftPart = leftKids.isEmpty ? 0.0 : leftSize.width + _gapX;
  final rightPart = rightKids.isEmpty ? 0.0 : _gapX + rightSize.width;
  final totalW = leftPart + rootW + rightPart;
  final totalH = [rootH, leftSize.height, rightSize.height]
      .reduce((a, b) => a > b ? a : b);

  final rootCx = leftPart + rootW / 2;
  final rootCy = totalH / 2;
  final rootRect = Rect.fromCenter(
    center: Offset(rootCx, rootCy),
    width: rootW,
    height: rootH,
  );
  rects[root.id] = rootRect;

  _placeGroup(rightKids, false, rootRect, boxes, rects);
  _placeGroup(leftKids, true, rootRect, boxes, rects);
  return MindLayoutResult(rects: rects, size: Size(totalW, totalH));
}

Size _groupSize(List<MindNode> kids, Map<String, _Box> boxes) {
  if (kids.isEmpty) return Size.zero;
  var w = 0.0;
  var h = 0.0;
  for (final k in kids) {
    final b = boxes[k.id]!;
    if (b.width > w) w = b.width;
    h += b.height;
  }
  h += _gapY * (kids.length - 1);
  return Size(w, h);
}

_Box _measureAll(MindNode node, bool isRoot, Map<String, _Box> boxes) {
  final nodeW = mindNodeWidthFor(node.text, isRoot: isRoot);
  final nodeH = mindNodeHeightFor(isRoot: isRoot);
  final kids = visibleMindChildren(node);
  if (kids.isEmpty) {
    final box = _Box(
      width: nodeW,
      height: nodeH,
      rootDx: nodeW / 2,
      rootDy: nodeH / 2,
    );
    boxes[node.id] = box;
    return box;
  }
  var kidsW = 0.0;
  var kidsH = 0.0;
  for (final k in kids) {
    final b = _measureAll(k, false, boxes);
    if (b.width > kidsW) kidsW = b.width;
    kidsH += b.height;
  }
  kidsH += _gapY * (kids.length - 1);
  final h = nodeH > kidsH ? nodeH : kidsH;
  final box = _Box(
    width: nodeW + _gapX + kidsW,
    height: h,
    rootDx: nodeW / 2,
    rootDy: h / 2,
  );
  boxes[node.id] = box;
  return box;
}

void _placeGroup(
  List<MindNode> kids,
  bool flip,
  Rect rootRect,
  Map<String, _Box> boxes,
  Map<String, Rect> rects,
) {
  if (kids.isEmpty) return;
  var groupH = 0.0;
  for (final k in kids) {
    groupH += boxes[k.id]!.height;
  }
  groupH += _gapY * (kids.length - 1);
  var cursorTop = rootRect.center.dy - groupH / 2;
  for (final kid in kids) {
    final kidBox = boxes[kid.id]!;
    final kidW = mindNodeWidthFor(kid.text, isRoot: false);
    final double kidBoxLeft;
    if (flip) {
      final kidCx = (rootRect.left - _gapX) - kidW / 2;
      kidBoxLeft = kidCx - (kidBox.width - kidBox.rootDx);
    } else {
      final kidCx = (rootRect.right + _gapX) + kidW / 2;
      kidBoxLeft = kidCx - kidBox.rootDx;
    }
    _placeSubtree(kid, kidBox, kidBoxLeft, cursorTop, flip, false, boxes, rects);
    cursorTop += kidBox.height + _gapY;
  }
}

void _placeSubtree(
  MindNode node,
  _Box box,
  double left,
  double top,
  bool flip,
  bool isRoot,
  Map<String, _Box> boxes,
  Map<String, Rect> rects,
) {
  final nodeW = mindNodeWidthFor(node.text, isRoot: isRoot);
  final nodeH = mindNodeHeightFor(isRoot: isRoot);
  final cx = flip ? left + (box.width - box.rootDx) : left + box.rootDx;
  final cy = top + box.rootDy;
  rects[node.id] = Rect.fromCenter(
    center: Offset(cx, cy),
    width: nodeW,
    height: nodeH,
  );
  final rect = rects[node.id]!;
  final kids = visibleMindChildren(node);
  if (kids.isEmpty) return;

  var totalKidsH = 0.0;
  for (final k in kids) {
    totalKidsH += boxes[k.id]!.height;
  }
  totalKidsH += _gapY * (kids.length - 1);
  var cursorTop = rect.center.dy - totalKidsH / 2;
  for (final kid in kids) {
    final kidBox = boxes[kid.id]!;
    final kidW = mindNodeWidthFor(kid.text, isRoot: false);
    final double kidBoxLeft;
    if (flip) {
      final kidCx = (rect.left - _gapX) - kidW / 2;
      kidBoxLeft = kidCx - (kidBox.width - kidBox.rootDx);
    } else {
      final kidCx = (rect.right + _gapX) + kidW / 2;
      kidBoxLeft = kidCx - kidBox.rootDx;
    }
    _placeSubtree(kid, kidBox, kidBoxLeft, cursorTop, flip, false, boxes, rects);
    cursorTop += kidBox.height + _gapY;
  }
}

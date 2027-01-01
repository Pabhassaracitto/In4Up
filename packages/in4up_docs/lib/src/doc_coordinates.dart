// Quy đổi toạ độ (PLAN-065 S6): engine trả rect ở KHÔNG GIAN HIỂN THỊ —
// gốc trên-trái của trang đã xoay, y hướng xuống (phía engine:
// crates/render/src/text.rs: "origin at the top-left of the displayed
// page, rotation applied, y down"; khớp chú thích SearchHit.rects ở
// mobile.rs). In4Up lưu rect theo quy ước PDF-space của pdfrx
// (pdf_geometry.dart, ADR-0003): gốc dưới-trái của trang CHƯA xoay, y
// hướng lên, top >= bottom. File này là lớp chuyển đổi DUY NHẤT giữa hai
// quy ước — corpus S4 (test/great_library/doc_engine_corpus_test.dart)
// khóa hành vi bằng số đo thật trên cả hai engine trước khi Phase 1 dùng.

/// Một rect trong KHÔNG GIAN LƯU của In4Up: gốc dưới-trái của trang chưa
/// xoay, y hướng lên — `top` là cạnh chữ phía trên (y lớn), `bottom` nhỏ
/// hơn. Khớp nguyên văn `PdfRect` của pdfrx mà app chép vào khi lưu.
class DocStoredRect {
  const DocStoredRect({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  /// Rect rỗng mà các hàm quy đổi trả về khi đầu vào suy biến.
  static const DocStoredRect zero =
      DocStoredRect(left: 0, top: 0, right: 0, bottom: 0);

  final double left;
  final double top;
  final double right;
  final double bottom;

  /// Chiều rộng dương (right - left).
  double get width => right - left;

  /// Chiều cao dương trong quy ước y-up (top - bottom) — KHÁC dấu với
  /// `Rect.height` của Flutter nếu chép thẳng vào.
  double get height => top - bottom;

  @override
  String toString() =>
      'DocStoredRect(left: $left, top: $top, right: $right, '
      'bottom: $bottom)';
}

/// Gần nhất trong bốn hướng xoay của PDF (bội của 90°, chiều kim đồng hồ —
/// cùng quy ước với /Rotate và `PageInfo.rotation` của engine).
int snapDocRotation(int degrees) {
  final norm = degrees % 360;
  return ((norm + 45) ~/ 90 * 90) % 360;
}

/// Một điểm hiển thị → điểm trong không gian trang chưa xoay (gốc
/// dưới-trái, y lên). (displayWidth, displayHeight) là kích thước HIỂN THỊ
/// (`DocPageInfo.width/height`): với xoay 90/270, chúng là (cao, rộng) của
/// trang chưa xoay.
(double, double) _displayToUser(
  double dx,
  double dy,
  double displayWidth,
  double displayHeight,
  int rotation,
) =>
    switch (rotation) {
      90 => (dy, dx),
      // S4 đo được: với trang xoay 180, text-space của engine chỉ lật trục
      // x, trục y GIỮ NGUYÊN (rect thô dy≈696..718 cho chữ ở uy≈700..716 —
      // hiển thị đúng phải dy≈76..92). Khác trực giác quay 180° nên khóa
      // bằng corpus; các hướng 0/90/270 khớp hình học quay thông thường.
      180 => (displayWidth - dx, dy),
      270 => (displayHeight - dy, displayWidth - dx),
      _ => (dx, displayHeight - dy),
    };

/// Quy đổi một rect không gian hiển thị của engine (x0,y0,x1,y1 — hai góc
/// đối diện, y hướng xuống từ mép trên của trang đã xoay) sang rect lưu
/// của In4Up theo [rotation] và kích thước hiển thị của trang.
DocStoredRect engineDisplayRectToStored({
  required double x0,
  required double y0,
  required double x1,
  required double y1,
  required double displayWidth,
  required double displayHeight,
  required int rotation,
}) {
  if (displayWidth <= 0 || displayHeight <= 0) return DocStoredRect.zero;
  final rot = snapDocRotation(rotation);
  final minX = x0 < x1 ? x0 : x1;
  final maxX = x0 < x1 ? x1 : x0;
  final minY = y0 < y1 ? y0 : y1;
  final maxY = y0 < y1 ? y1 : y0;
  var left = double.infinity;
  var right = double.negativeInfinity;
  var bottom = double.infinity;
  var top = double.negativeInfinity;
  for (final (dx, dy) in <(double, double)>[
    (minX, minY),
    (minX, maxY),
    (maxX, minY),
    (maxX, maxY),
  ]) {
    final (ux, uy) = _displayToUser(dx, dy, displayWidth, displayHeight, rot);
    if (ux < left) left = ux;
    if (ux > right) right = ux;
    if (uy < bottom) bottom = uy;
    if (uy > top) top = uy;
  }
  return DocStoredRect(left: left, top: top, right: right, bottom: bottom);
}

/// Quy đổi danh sách phẳng `[x0,y0,x1,y1, …]` như `DocSearchHit.rects` của
/// shim sang các rect lưu. Phần tử lẻ ở cuối (danh sách hỏng) bị bỏ qua.
List<DocStoredRect> engineDisplayRectsToStored(
  List<double> flat, {
  required double displayWidth,
  required double displayHeight,
  required int rotation,
}) {
  final out = <DocStoredRect>[];
  for (var i = 0; i + 4 <= flat.length; i += 4) {
    out.add(engineDisplayRectToStored(
      x0: flat[i],
      y0: flat[i + 1],
      x1: flat[i + 2],
      y1: flat[i + 3],
      displayWidth: displayWidth,
      displayHeight: displayHeight,
      rotation: rotation,
    ));
  }
  return out;
}

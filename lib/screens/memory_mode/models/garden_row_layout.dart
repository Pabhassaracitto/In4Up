// lib/screens/memory_mode/models/garden_row_layout.dart

import 'memory_item.dart';
import 'memory_stage.dart';

/// Số cột tối đa cho phép đối với một giai đoạn trí nhớ trong lưới Vườn Nhớ.
///
/// - [MemoryStage.seed]: luôn đứng trọn 1 cột để dễ đọc từ mới và nghĩa.
/// - [MemoryStage.sprout], [MemoryStage.tree]: tối đa 2 cột.
/// - [MemoryStage.branch], [MemoryStage.bud]: tối đa 3 cột.
/// - [MemoryStage.bloom]: tối đa 4 cột cho từ đã thành thục.
int maxColumnsForStage(MemoryStage stage) {
  switch (stage) {
    case MemoryStage.seed:
      return 1;
    case MemoryStage.sprout:
    case MemoryStage.tree:
      return 2;
    case MemoryStage.branch:
    case MemoryStage.bud:
      return 3;
    case MemoryStage.bloom:
      return 4;
  }
}

/// ADR-0069 (D4) — phân hàng lưới Vườn Nhớ trong một lượt tuyến tính `O(N)`.
///
/// Khắc phục hai lỗi của thuật toán cũ:
/// 1. Tính lặp `startIdx` từ đầu danh sách ở mỗi hàng (`O(N²)` khi cuộn).
/// 2. Lấy `perRow` của thẻ đầu hàng áp cho cả hàng — khiến thẻ [MemoryStage.seed]
///    bị bóp nghẹt vào ô 1/4 màn hình nếu đứng sau thẻ [MemoryStage.bloom] khi
///    người học sắp xếp theo A–Z, Mới nhất hoặc Khẩn cấp.
///
/// Quy tắc bất biến: mọi thẻ trong cùng một hàng đều thỏa
/// `row.length <= maxColumnsForStage(card.stage)`.
List<List<MemoryItem>> buildAdaptiveGardenRows(List<MemoryItem> items) {
  if (items.isEmpty) return const <List<MemoryItem>>[];

  final rows = <List<MemoryItem>>[];
  var currentRow = <MemoryItem>[];
  var rowCap = 4;

  for (final item in items) {
    final itemCap = maxColumnsForStage(item.stage);
    final nextCap = currentRow.isEmpty
        ? itemCap
        : (itemCap < rowCap ? itemCap : rowCap);

    if (currentRow.isNotEmpty && currentRow.length >= nextCap) {
      rows.add(currentRow);
      currentRow = <MemoryItem>[item];
      rowCap = itemCap;
    } else {
      currentRow.add(item);
      rowCap = nextCap;
    }
  }

  if (currentRow.isNotEmpty) {
    rows.add(currentRow);
  }
  return rows;
}

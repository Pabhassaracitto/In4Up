// Thanh lọc theo **giai đoạn** của tab Nhớ — dùng chung cho Vườn và Danh sách.
//
// Vì sao tách ra: bản trước nằm riêng trong `memory_garden_view.dart` (lớp
// `_StageFilterBar`), nên:
//   1. **Danh sách** vẫn bị lọc (`controller.filteredItems`) mà **không có chỗ
//      đổi/xoá bộ lọc** — chuyển sang Danh sách thấy thiếu từ, không biết vì sao.
//   2. Chip chỉ vẽ **emoji + số**, không vẽ `label`: người mới không đọc được
//      chip nào là giai đoạn nào. Tham số `label` nhận vào rồi bỏ đó.
//
// Nay: một widget, hiện **emoji + nhãn chữ + số**, dùng ở cả hai chế độ xem.
import 'package:in4up/core/language/localized_material.dart';
import 'package:flutter/services.dart';

import '../models/memory_stage.dart';

class MemoryStageFilterBar extends StatelessWidget {
  const MemoryStageFilterBar({
    super.key,
    required this.selectedStage,
    required this.distribution,
    required this.onSelect,
  });

  /// Giai đoạn đang lọc; `null` = tất cả.
  final MemoryStage? selectedStage;

  /// Số từ ở mỗi giai đoạn — để người học biết bấm vào sẽ thấy bao nhiêu.
  final Map<MemoryStage, int> distribution;

  /// Bấm lại chip đang chọn = bỏ lọc (về «Tất cả»).
  final ValueChanged<MemoryStage?> onSelect;

  @override
  Widget build(BuildContext context) {
    final total = distribution.values.fold<int>(0, (a, b) => a + b);
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          _FilterChip(
            key: const Key('memory-stage-filter-all'),
            label: 'Tất cả',
            emoji: '🌍',
            count: total,
            isSelected: selectedStage == null,
            color: Colors.white,
            onTap: () => onSelect(null),
          ),
          const SizedBox(width: 6),
          ...MemoryStage.values.map((stage) {
            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _FilterChip(
                key: Key('memory-stage-filter-${stage.name}'),
                label: stage.label,
                emoji: stage.emoji,
                count: distribution[stage] ?? 0,
                isSelected: selectedStage == stage,
                color: stage.primaryColor,
                onTap: () => onSelect(selectedStage == stage ? null : stage),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.label,
    required this.emoji,
    required this.count,
    required this.isSelected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String emoji;
  final int count;
  final bool isSelected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.2)
              : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? color.withValues(alpha: 0.5) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 5),
            // Nhãn chữ — thứ bản cũ nhận vào nhưng không vẽ.
            Text(
              context.uiText(label),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isSelected ? color : Colors.grey[400],
              ),
            ),
            const SizedBox(width: 5),
            Text(
              '$count',
              style: TextStyle(
                color: isSelected ? color : Colors.grey,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Ngăn **tổng** tiện ích của tab Nhớ.
//
// Hai việc, cố ý để chung một cửa:
//  1. Quản hàng ngoài (`UtilityRailPanel`): ghim/gỡ, dời trái-phải, «Về mặc định».
//  2. **Dùng** mọi tiện ích, kể cả cái đã bị gỡ khỏi hàng ngoài.
//
// Việc 2 là điều kiện để gỡ không mất chức năng. Nếu ngăn này chỉ có ghim/gỡ thì
// gỡ một ô = chôn nó, đúng lỗi mà tab Đọc/Nghe đã phải sửa.
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/surface_tone.dart';
import '../models/memory_rail.dart';
import '../models/memory_utility.dart';

/// Mở ngăn tổng. [actions] phải có **mọi** id trong [kMemoryUtilities] (trừ
/// `more` — chính là cửa này), nếu thiếu thì tiện ích đó bị chôn.
void showMemoryUtilitiesSheet(
  BuildContext context, {
  required Map<String, VoidCallback> actions,
}) {
  HapticFeedback.selectionClick();
  showAppGlassModalSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75,
        ),
        decoration: BoxDecoration(
          color: AppSurfaceTone.modal,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(color: AppColors.borderSubtle),
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            key: const Key('memory-utilities-sheet'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.widgets_rounded,
                      size: 16, color: AppColors.success),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.uiText('Tiện ích Vườn Nhớ'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('memory-utilities-close'),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    color: Colors.white54,
                    tooltip: context.uiText('Đóng'),
                    onPressed: () => Navigator.of(sheetContext).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              // 1) Quản hàng ngoài — cùng widget với tab Đọc/Nghe.
              UtilityRailPanel(
                store: MemoryRail.instance,
                title: 'Hàng ngoài',
              ),
              const SizedBox(height: 14),
              Text(
                context.uiText('Dùng ngay — kể cả ô đã gỡ khỏi hàng ngoài'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                  color: Colors.grey[400],
                ),
              ),
              const SizedBox(height: 6),
              // 2) Mọi tiện ích, đọc từ CÙNG danh sách với rail ⇒ không lệch.
              for (final utility in kMemoryUtilities)
                if (utility.id != MemoryUtilityId.more)
                  _UtilityActionTile(
                    utility: utility,
                    pinned: MemoryRail.instance.outsideIds.contains(utility.id),
                    onTap: () {
                      final action = actions[utility.id];
                      Navigator.of(sheetContext).pop();
                      action?.call();
                    },
                  ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _UtilityActionTile extends StatelessWidget {
  const _UtilityActionTile({
    required this.utility,
    required this.pinned,
    required this.onTap,
  });

  final MemoryUtility utility;
  final bool pinned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key('memory-utility-action-${utility.id}'),
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
        child: Row(
          children: [
            Icon(utility.icon, size: 17, color: AppColors.success),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                context.uiText(utility.label),
                style: const TextStyle(fontSize: 12.5, color: Colors.white70),
              ),
            ),
            Text(
              context.uiText(pinned ? 'ở hàng ngoài' : 'trong ngăn'),
              style: TextStyle(fontSize: 11, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }
}

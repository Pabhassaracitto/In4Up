// Rail của tab **Nhớ** — ghim + thứ tự cho 7 tiện ích, nhớ qua các lần mở.
//
// Dùng chung xương sống `core/ui/utility_rail` với tab Đọc và tab Nghe, nên ba
// tab hành xử giống nhau: ghim/gỡ, dời trái-phải, «Về mặc định», chặn khi hàng
// ngoài đầy (`kUtilityRailMaxOutside`).
//
// Khác tab Nghe ở chỗ **không** có ô nào bị gỡ là mất chức năng: mọi tiện ích
// đều nằm trong ngăn tổng của tab Nhớ (xem `sheets/memory_utilities_sheet.dart`),
// nên gỡ khỏi hàng ngoài chỉ là *đưa vào ngăn*, không phải xoá.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_item.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_storage.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_store.dart';

import 'memory_utility.dart';

class MemoryRail extends UtilityRailStore {
  MemoryRail._({UtilityRailStorage? storage, bool autoLoad = false})
      : super(
          items: <UtilityRailItem>[
            for (final utility in kMemoryUtilities)
              UtilityRailItem(
                id: utility.id,
                label: utility.label,
                icon: utility.icon,
                defaultPinned: utility.defaultPinned,
                alwaysPinned: utility.alwaysPinned,
              ),
          ],
          storage: storage ?? const SharedPreferencesUtilityRailStorage(),
          storageKey: 'memory_rail_v1',
          maxOutside: kUtilityRailMaxOutside,
          defaultExpanded: false,
        ) {
    // Chỉ bản thật tự nạp đĩa; bản test nạp tay (xem `memoryForTest`).
    if (autoLoad) unawaited(load());
  }

  static final MemoryRail instance = MemoryRail._(
    storage: const SharedPreferencesUtilityRailStorage(),
    autoLoad: true,
  );

  @visibleForTesting
  factory MemoryRail.memoryForTest({UtilityRailStorage? storage}) =>
      MemoryRail._(storage: storage ?? MemoryUtilityRailStorage());

  /// Id các ô đang ở hàng ngoài, đúng thứ tự người dùng đã xếp.
  List<String> get outsideIds =>
      outside.map((item) => item.id).toList(growable: false);
}

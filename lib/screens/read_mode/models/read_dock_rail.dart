import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_item.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_storage.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_store.dart';
import 'package:in4up/models/read_chrome_layout.dart';

import 'read_dock_doors.dart';

/// Rail của **thanh công cụ đọc**: một `UtilityRailStore` trên đúng 3 cửa của
/// `read_dock_doors.dart`.
///
/// Khác rail phòng nghe ở một điểm có chủ ý: **cả 3 cửa đều `alwaysPinned`**.
/// Mỗi cửa ở đây là một *panel nội dung* khác nhau (Đọc · Công cụ đọc · Tùy
/// biến), không phải ba lối vào cùng một việc ⇒ gỡ cửa nào là mất nội dung
/// của cửa đó. Vì vậy rail Đọc chỉ cho **đổi thứ tự** và **về mặc định**;
/// quyền ghim/gỡ để dành cho những nơi có tiện ích trùng cửa thật (Nghe:
/// Lặp mở được từ 3 chỗ, Hẹn giờ ngủ từ 2 chỗ).
class ReadDockRail extends UtilityRailStore {
  ReadDockRail._({UtilityRailStorage? storage, bool autoLoad = false})
      : super(
          items: <UtilityRailItem>[
            for (final door in kReadDockDoors)
              UtilityRailItem(
                id: door.id,
                label: door.label,
                icon: _iconOf(door.panel),
                // Không truyền `build`: ô do `_PanelTabs` của dock vẽ.
                defaultPinned: true,
                // Cửa nội dung: không gỡ được.
                alwaysPinned: true,
              ),
          ],
          storage: storage ?? const SharedPreferencesUtilityRailStorage(),
          storageKey: 'read_rail_v1',
          maxOutside: kReadDockDoors.length,
          defaultExpanded: false,
        ) {
    // Chỉ bản thật tự nạp từ đĩa. Bản trong test KHÔNG tự nạp ⇒ không chạm
    // plugin `shared_preferences` khi chạy `flutter test` (sẽ ném
    // MissingPluginException trong async không ai bắt).
    if (autoLoad) unawaited(load());
  }

  static final ReadDockRail instance = ReadDockRail._(
    storage: const SharedPreferencesUtilityRailStorage(),
    autoLoad: true,
  );

  /// Bản dùng trong test: không tự đọc đĩa, không có tác dụng phụ async.
  @visibleForTesting
  factory ReadDockRail.memoryForTest({UtilityRailStorage? storage}) =>
      ReadDockRail._(storage: storage ?? MemoryUtilityRailStorage());

  static IconData _iconOf(ReadDockPanel panel) {
    switch (panel) {
      case ReadDockPanel.audio:
        return Icons.hearing_rounded;
      case ReadDockPanel.tools:
        return Icons.construction_rounded;
      case ReadDockPanel.display:
        return Icons.tune_rounded;
    }
  }

  /// Cửa theo **thứ tự người dùng đã xếp**, vẫn áp luật ẩn cũ: nhóm «Tùy
  /// biến» đang ẩn thì tab của nó không bày (đường mở sheet vẫn còn).
  List<ReadDockDoor> orderedDoors(ReadChromeLayout layout) {
    final byId = <String, ReadDockDoor>{
      for (final door in kReadDockDoors) door.id: door,
    };
    return outside
        .map((item) => byId[item.id])
        .whereType<ReadDockDoor>()
        .where((door) =>
            door.panel != ReadDockPanel.display || !layout.displayHidden)
        .toList(growable: false);
  }

  /// Dời cửa `id` (dùng cho menu «Sửa thanh đọc»).
  bool moveDoor(String id, int delta) => move(id, delta);
}

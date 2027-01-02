import 'dart:async';

import 'package:flutter/material.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_item.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_storage.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_store.dart';

import 'listen_utility.dart';

/// Rail của **phòng nghe**: 5 tiện ích dưới dạng đối tượng, có ghim + thứ tự.
///
/// Khác rail tab Đọc ở chỗ **gỡ được thật**: 5 ô này KHÔNG phải 5 panel nội
/// dung riêng, mà là 5 lối vào những việc đã có đường khác —
/// * «Lặp» mở được từ hàng ngoài, từ ngăn bung `_InlinePanel.repeat/ab`, và
///   từ sheet «Tiện ích phòng nghe» (3 cửa cho cùng một việc);
/// * «Hẹn giờ ngủ» nằm sau «Thêm» và cũng nằm trong sheet (2 cửa).
///
/// Nên ở đây gỡ một ô = đưa nó vào ngăn **tổng**, không mất chức năng — trừ
/// «Thêm»: nó là cửa bắt buộc mở ngăn tổng, gỡ đi thì không còn đường vào
/// (`alwaysPinned`).
class ListenRail extends UtilityRailStore {
  ListenRail._({UtilityRailStorage? storage, bool autoLoad = false})
      : super(
          items: const <UtilityRailItem>[
            UtilityRailItem(
              id: ListenUtilityId.speed,
              label: 'Tốc độ',
              icon: Icons.speed_rounded,
              defaultPinned: true,
              // Mở khoá: ngăn tổng đã có mục «Tốc độ nghe» (`_SpeedPanel`)
              // ⇒ gỡ ô khỏi hàng ngoài không mất đường vào.
            ),
            UtilityRailItem(
              id: ListenUtilityId.loop,
              label: 'Lặp',
              icon: Icons.repeat_rounded,
              defaultPinned: true,
            ),
            UtilityRailItem(
              id: ListenUtilityId.lyrics,
              label: 'Lời thoại',
              icon: Icons.lyrics_outlined,
              defaultPinned: true,
            ),
            UtilityRailItem(
              id: ListenUtilityId.soundlist,
              label: 'Âm mục',
              icon: Icons.bookmarks_outlined,
              defaultPinned: true,
              // Mở khoá: ngăn tổng đã có chip «Mở Âm mục».
            ),
            UtilityRailItem(
              id: ListenUtilityId.more,
              label: 'Thêm',
              icon: Icons.more_horiz_rounded,
              defaultPinned: true,
              // Cửa bắt buộc: mở sheet «Tiện ích phòng nghe».
              alwaysPinned: true,
            ),
          ],
          storage: storage ?? const SharedPreferencesUtilityRailStorage(),
          storageKey: 'listen_rail_v1',
          maxOutside: kUtilityRailMaxOutside,
          defaultExpanded: false,
        ) {
    // Chỉ bản thật tự nạp đĩa; bản test nạp tay (xem `memoryForTest`).
    if (autoLoad) unawaited(load());
  }

  static final ListenRail instance = ListenRail._(
    storage: const SharedPreferencesUtilityRailStorage(),
    autoLoad: true,
  );

  @visibleForTesting
  factory ListenRail.memoryForTest({UtilityRailStorage? storage}) =>
      ListenRail._(storage: storage ?? MemoryUtilityRailStorage());

  /// Id các ô đang ở hàng ngoài, đúng thứ tự người dùng đã xếp.
  List<String> get outsideIds =>
      outside.map((item) => item.id).toList(growable: false);
}

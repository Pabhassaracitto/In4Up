// lib/services/read_chrome_layout_store.dart
//
// READ-UI-120 — nguồn sự thật duy nhất cho cấu hình chrome tab Đọc.
//
// Dùng `ValueNotifier` (không cần đăng ký Provider mới trong main.dart) để cả
// ba nơi cùng phản ứng tức thì khi người dùng đổi trong màn
// «Tùy chỉnh giao diện shell»: app bar (main_shell), dock đáy
// (ReadModeScreen) và chính màn cài đặt.

import 'package:flutter/foundation.dart';

import '../models/read_chrome_layout.dart';
import 'storage_service.dart';

class ReadChromeLayoutStore {
  ReadChromeLayoutStore._();

  static final ReadChromeLayoutStore instance = ReadChromeLayoutStore._();

  final ValueNotifier<ReadChromeLayout> layout =
      ValueNotifier<ReadChromeLayout>(ReadChromeLayout.defaults);

  bool _loaded = false;

  /// Idempotent; gọi ở `initState` của màn shell / màn cài đặt / màn Đọc.
  /// Nếu Hive chưa sẵn sàng thì KHÔNG đánh dấu đã load — lần gọi sau sẽ đọc
  /// lại thay vì kẹt ở giá trị mặc định.
  void load() {
    final storage = StorageService();
    if (_loaded || !storage.isInitialized) return;
    _loaded = true;
    layout.value = storage.getReadChromeLayout();
  }

  Future<void> update(ReadChromeLayout next) async {
    if (layout.value == next) return;
    layout.value = next;
    await StorageService().saveReadChromeLayout(next);
  }

  /// READ-DOCK-GHOST-001 (owner 2026-11-24) — đóng panel và **không** để nó
  /// sống lại ở lần mở tab sau.
  ///
  /// Vì sao cần hàm riêng: `update()` ghi bền MỌI thay đổi, kể cả
  /// `toolsState`. Toggle "mở panel" và toggle "đóng panel" không đối xứng —
  /// mở là một hành động *trong lúc đọc*, còn trạng thái "panel đang mở" chỉ
  /// có nghĩa trong phiên đó. Lưu bền nó nghĩa là rời màn Đọc khi panel đang
  /// mở ⇒ hôm sau vào lại, panel vẫn mở sẵn, chắn mất một phần văn bản, và
  /// người dùng mô tả đúng hiện tượng: «thừa ra một đoạn trống» giữa dock và
  /// thanh điều hướng — thực chất là panel bị dựng sẵn.
  ///
  /// Ghi bền phần CÒN LẠI (vị trí công cụ, nguồn, tuỳ biến…) để hành vi cũ
  /// không đổi; chỉ ép `toolsState` về `collapsed`.
  Future<void> collapseToolsForSession() async {
    final current = layout.value;
    if (!current.toolsExpanded) return;
    final collapsed = current.collapsedTools(
      panel: current.lastPanel,
      open: false,
    );
    layout.value = collapsed;
    await StorageService().saveReadChromeLayout(collapsed);
  }

  Future<void> restoreDefaults() => update(ReadChromeLayout.defaults);
}

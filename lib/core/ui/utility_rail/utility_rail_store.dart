import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'utility_rail_item.dart';
import 'utility_rail_storage.dart';

/// Trần số ô ở hàng ngoài (đã chốt: 5 tiện ích + nút «Tiện ích» = 6).
const int kUtilityRailMaxOutside = 6;

/// Trạng thái một thanh tiện ích: **ghim ô nào · thứ tự nào · bung hay thu**.
///
/// Mô hình đã chốt:
/// * `outside` = `order` chiếu qua `pinned` (ngoài là **phép chiếu**, không
///   phải danh sách thứ hai phải đồng bộ tay).
/// * Một cờ [pin]/[unpin] cho mỗi tiện ích; **gỡ ≠ mất** — gỡ khỏi hàng
///   ngoài chỉ đưa ô vào ngăn tổng, đối tượng vẫn còn.
/// * Hàng ngoài đầy ⇒ **chặn và báo**, không tự đẩy ô khác ra.
/// * Nhớ theo **id chuỗi** ⇒ đổi nhãn/icon không làm mất trạng thái đã lưu.
class UtilityRailStore extends ChangeNotifier {
  UtilityRailStore({
    required List<UtilityRailItem> items,
    UtilityRailStorage? storage,
    this.storageKey = 'utility_rail_v1',
    this.maxOutside = kUtilityRailMaxOutside,
    this.defaultExpanded = true,
  })  : assert(maxOutside >= 2, 'Hàng ngoài phải đủ chỗ cho ít nhất 2 ô'),
        _items = List<UtilityRailItem>.unmodifiable(items),
        _storage = storage {
    _applyDefaults();
  }

  final List<UtilityRailItem> _items;
  final UtilityRailStorage? _storage;

  /// Khoá lưu; mỗi màn dùng một khoá riêng (`read_rail_v1`, `listen_rail_v1`).
  final String storageKey;

  final int maxOutside;
  final bool defaultExpanded;

  final Set<String> _pinned = <String>{};
  final List<String> _order = <String>[];
  bool _expanded = true;
  String? _blockedReason;

  List<UtilityRailItem> get items => _items;
  bool get expanded => _expanded;

  /// Lý do lần thao tác vừa rồi bị chặn (`null` = không bị chặn).
  String? get blockedReason => _blockedReason;

  UtilityRailItem? byId(String id) {
    for (final item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }

  bool isPinned(String id) {
    final item = byId(id);
    if (item == null) return false;
    return item.alwaysPinned || _pinned.contains(id);
  }

  /// Ô ở hàng ngoài, đúng thứ tự người dùng đã xếp.
  List<UtilityRailItem> get outside {
    final result = <UtilityRailItem>[];
    for (final id in _order) {
      final item = byId(id);
      if (item != null && isPinned(id) && !result.any((e) => e.id == id)) {
        result.add(item);
      }
    }
    for (final item in _items) {
      if (isPinned(item.id) && !result.any((e) => e.id == item.id)) {
        result.add(item);
      }
    }
    return List<UtilityRailItem>.unmodifiable(result);
  }

  /// Ô nằm trong ngăn tổng = **tổng − ngoài**.
  List<UtilityRailItem> get inside => List<UtilityRailItem>.unmodifiable(
        _items.where((item) => !isPinned(item.id)),
      );

  List<String> get defaultOrder =>
      _items.map((item) => item.id).toList(growable: false);

  Set<String> get defaultPinned => _items
      .where((item) => item.defaultPinned || item.alwaysPinned)
      .map((item) => item.id)
      .toSet();

  /// Đang đúng mặc định ⇒ nút “Về mặc định” không cần bấm nữa.
  bool get isAtDefaults {
    if (_expanded != defaultExpanded) return false;
    final expected = defaultOrder;
    if (_order.length != expected.length) return false;
    for (var i = 0; i < expected.length; i++) {
      if (_order[i] != expected[i]) return false;
    }
    final wanted = defaultPinned;
    final current = <String>{
      ..._pinned,
      ..._items.where((item) => item.alwaysPinned).map((item) => item.id),
    };
    return current.length == wanted.length && current.containsAll(wanted);
  }

  /// Ghim một tiện ích ra hàng ngoài. `false` = bị chặn (xem [blockedReason]).
  bool pin(String id) {
    final item = byId(id);
    if (item == null) return false;
    if (isPinned(id)) {
      _blockedReason = null;
      return true;
    }
    if (outside.length >= maxOutside) {
      _blockedReason =
          'Tối đa $maxOutside ô ở hàng ngoài — gỡ bớt một ô rồi thêm lại.';
      notifyListeners();
      return false;
    }
    _blockedReason = null;
    _pinned.add(id);
    if (!_order.contains(id)) _order.add(id);
    notifyListeners();
    unawaited(_save());
    return true;
  }

  /// Gỡ khỏi hàng ngoài — **không xoá** tiện ích, chỉ đưa vào ngăn tổng.
  bool unpin(String id) {
    final item = byId(id);
    if (item == null) return false;
    if (item.alwaysPinned) {
      _blockedReason =
          '«${item.label}» là cửa bắt buộc — không gỡ được khỏi hàng ngoài.';
      notifyListeners();
      return false;
    }
    _blockedReason = null;
    _pinned.remove(id);
    notifyListeners();
    unawaited(_save());
    return true;
  }

  bool togglePin(String id) => isPinned(id) ? unpin(id) : pin(id);

  /// Dời ô trong hàng ngoài (`delta` = −1 sang trái, +1 sang phải).
  bool move(String id, int delta) {
    final ids = outside.map((item) => item.id).toList();
    final from = ids.indexOf(id);
    if (from < 0) return false;
    final to = (from + delta).clamp(0, ids.length - 1).toInt();
    if (to == from) return false;
    ids.removeAt(from);
    ids.insert(to, id);
    final rest = _order.where((other) => !ids.contains(other)).toList();
    _order
      ..clear()
      ..addAll(ids)
      ..addAll(rest);
    notifyListeners();
    unawaited(_save());
    return true;
  }

  void setExpanded(bool value) {
    if (_expanded == value) return;
    _expanded = value;
    notifyListeners();
    unawaited(_save());
  }

  void toggleExpanded() => setExpanded(!_expanded);

  /// “Về mặc định”: thứ tự mặc định + các ô mặc định + trạng thái bung mặc
  /// định. **Không** đụng thiết lập đọc (cỡ chữ, tốc độ, giọng…) — những thứ
  /// đó có nút riêng ở sheet cài đặt của từng màn.
  void resetToDefaults() {
    _applyDefaults();
    notifyListeners();
    unawaited(_save());
  }

  void _applyDefaults() {
    _pinned
      ..clear()
      ..addAll(defaultPinned);
    _order
      ..clear()
      ..addAll(defaultOrder);
    _expanded = defaultExpanded;
    _blockedReason = null;
  }

  /// Đọc trạng thái đã lưu; dữ liệu hỏng/thiếu id ⇒ giữ mặc định, không ném.
  Future<void> load() async {
    final storage = _storage;
    if (storage == null) return;
    String? raw;
    try {
      raw = await storage.read(storageKey);
    } catch (_) {
      // Không có plugin (widget test) hoặc đọc đĩa lỗi: giữ mặc định.
      return;
    }
    if (raw == null || raw.isEmpty) return;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return;
      final pinnedRaw = data['pinned'];
      if (pinnedRaw is List) {
        _pinned
          ..clear()
          ..addAll(pinnedRaw.whereType<String>().where((id) => byId(id) != null));
      }
      final orderRaw = data['order'];
      if (orderRaw is List) {
        final known = orderRaw
            .whereType<String>()
            .where((id) => byId(id) != null)
            .toList(growable: true);
        for (final id in defaultOrder) {
          if (!known.contains(id)) known.add(id);
        }
        _order
          ..clear()
          ..addAll(known);
      }
      final expandedRaw = data['expanded'];
      if (expandedRaw is bool) _expanded = expandedRaw;
    } catch (_) {
      // JSON hỏng: bỏ qua, giữ mặc định.
      return;
    }
    notifyListeners();
  }

  Future<void> _save() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      await storage.write(
        storageKey,
        jsonEncode(<String, Object?>{
          'pinned': _pinned.toList(growable: false),
          'order': _order.toList(growable: false),
          'expanded': _expanded,
        }),
      );
    } catch (_) {
      // Mất lưu trạng thái thì thôi: phiên này vẫn dùng được.
    }
  }
}

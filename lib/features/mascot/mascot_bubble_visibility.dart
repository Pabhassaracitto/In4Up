// lib/features/mascot/mascot_bubble_visibility.dart
//
// MASCOT-004 nâng cấp (báo lỗi máy thật 2026-11-29: «nhấn con mắt gạch chéo
// thì nó ẩn trợ lý quản gia luôn, không biết làm sao để mở lại») — trạng thái
// hiển thị của bong bóng Sara là SINGLETON có thể đọc/ghi từ MỌI nơi:
// sheet («Ẩn linh vật») ghi false, Cài đặt → Giao diện shell đọc/ghi lại
// được. Prefs key giữ nguyên `mascot_bubble_visible_v1` (không migration).
//
// Pattern giống MascotProactiveService: widget tự lắng nghe qua listener
// (main_shell setState), KHÔNG yêu cầu Provider (harness widget test pump
// MainShell không có provider — bài học linux_shell_regression).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../services/storage_service.dart';

/// Prefs key — GIỮ NGUYÊN key cũ để cài đặt cũ vẫn đúng ý người dùng.
const String kMascotBubbleVisiblePrefKey = 'mascot_bubble_visible_v1';

class MascotBubbleVisibility extends ChangeNotifier {
  MascotBubbleVisibility._();

  static final MascotBubbleVisibility instance = MascotBubbleVisibility._();

  bool _visible = true;

  /// Lá bồ đề đang hiện hay không — đọc đồng bộ (Hive box mở sẵn ở app).
  bool get visible => _visible;

  /// Nạp prefs (gọi một lần lúc app khởi động). Đọc đồng bộ an toàn:
  /// box chưa mở ⇒ giữ mặc định `true` (không bao giờ "mất" Sara vì lỗi
  /// lưu trữ — đúng tinh thần bug #2).
  void load() {
    try {
      if (!Hive.isBoxOpen('settings')) {
        _visible = true;
        return;
      }
      _visible = StorageService()
              .getSetting<bool>(kMascotBubbleVisiblePrefKey,
                  defaultValue: true) ??
          true;
    } catch (e) {
      debugPrint('🍃 MASCOT-004: đọc prefs hiển thị Sara lỗi ($e)');
      _visible = true;
    }
  }

  /// Đổi trạng thái + lưu prefs. Ghi false = «Ẩn linh vật» (sheet), ghi
  /// true = «Hiện linh vật Sara» (Cài đặt — đường khôi phục duy nhất, giờ
  /// luôn tồn tại).
  Future<void> setVisible(bool value) async {
    if (_visible == value) return;
    _visible = value;
    notifyListeners();
    try {
      await StorageService().saveSetting(kMascotBubbleVisiblePrefKey, value);
    } catch (e) {
      debugPrint('🍃 MASCOT-004: lưu prefs hiển thị Sara lỗi ($e)');
    }
  }

  /// Test helper — reset về mặc định (không đụng prefs).
  @visibleForTesting
  void debugReset({bool visible = true}) {
    _visible = visible;
    notifyListeners();
  }
}

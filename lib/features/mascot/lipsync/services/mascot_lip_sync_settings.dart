// lib/features/mascot/lipsync/services/mascot_lip_sync_settings.dart
//
// LS-P0-5 — Cổng cha + 3 công tắc ngữ cảnh cho khẩu hình Sara (PLAN-062 D8):
//   * Cổng cha: `MascotBubbleVisibility.instance.visible` (`mascot_bubble_visible_v1`).
//     Nếu `false` → ẩn toàn bộ khẩu hình ở mọi bề mặt, không tự bung lại.
//   * 3 công tắc ngữ cảnh độc lập (Hive settings, không ảnh hưởng âm thanh TTS):
//       - Reading (`mascot_lipsync_reading_v1`): mặc định `false` — khi đọc
//         PDF/Web/Tipiṭaka chỉ hiện khi người dùng chủ động bật.
//       - Chat (`mascot_lipsync_chat_v1`): mặc định `true` — trong sheet Sara.
//       - Practice (`mascot_lipsync_practice_v1`): mặc định `true` — luyện từ/câu.
//   * Tôn trọng phiên học tập trung (`isFocusMode == true` → ẩn khẩu hình).
//   * Tắt hình KHÔNG BAO GIỜ tắt tiếng TTS (tách visual vs audio).
//
// Pattern giống `MascotBubbleVisibility`: singleton `ChangeNotifier`, không đòi
// `Provider` để widget test pump màn lẻ không lỗi thiếu provider.

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../../../services/storage_service.dart';
import '../../mascot_bubble_visibility.dart';

const String kMascotLipSyncReadingPrefKey = 'mascot_lipsync_reading_v1';
const String kMascotLipSyncChatPrefKey = 'mascot_lipsync_chat_v1';
const String kMascotLipSyncPracticePrefKey = 'mascot_lipsync_practice_v1';

/// Ngữ cảnh hiển thị khẩu hình Sara.
enum MascotLipSyncSurface {
  /// Đọc bài (PDF / Web / Tipiṭaka / Text Studio) — mặc định tắt (`false`).
  reading,

  /// Trò chuyện cùng Sara (`MascotChatSheet`) — mặc định bật (`true`).
  chat,

  /// Luyện phát âm / Shadowing / tra từ — mặc định bật (`true`).
  practice,
}

class MascotLipSyncSettings extends ChangeNotifier {
  MascotLipSyncSettings._() {
    MascotBubbleVisibility.instance.addListener(_onParentChanged);
  }

  static final MascotLipSyncSettings instance = MascotLipSyncSettings._();

  bool _readingEnabled = false;
  bool _chatEnabled = true;
  bool _practiceEnabled = true;
  bool _focusMode = false;

  bool get readingEnabled => _readingEnabled;
  bool get chatEnabled => _chatEnabled;
  bool get practiceEnabled => _practiceEnabled;
  bool get isFocusMode => _focusMode;

  /// Công tắc riêng của từng bề mặt (chưa xét cổng cha / focus mode).
  bool rawEnabledFor(MascotLipSyncSurface surface) => switch (surface) {
        MascotLipSyncSurface.reading => _readingEnabled,
        MascotLipSyncSurface.chat => _chatEnabled,
        MascotLipSyncSurface.practice => _practiceEnabled,
      };

  /// Cổng hiển thị hiệu lực: cổng cha `visible` ∧ ¬`focusMode` ∧ công tắc ngữ cảnh.
  bool shouldShow(MascotLipSyncSurface surface) {
    if (!MascotBubbleVisibility.instance.visible) return false;
    if (_focusMode) return false;
    return rawEnabledFor(surface);
  }

  /// Nạp prefs từ Hive (gọi an toàn nhiều lần; box chưa mở → giữ mặc định).
  void load() {
    try {
      if (!Hive.isBoxOpen('settings')) return;
      final storage = StorageService();
      _readingEnabled = storage.getSetting<bool>(
            kMascotLipSyncReadingPrefKey,
            defaultValue: false,
          ) ??
          false;
      _chatEnabled = storage.getSetting<bool>(
            kMascotLipSyncChatPrefKey,
            defaultValue: true,
          ) ??
          true;
      _practiceEnabled = storage.getSetting<bool>(
            kMascotLipSyncPracticePrefKey,
            defaultValue: true,
          ) ??
          true;
    } catch (e) {
      debugPrint('🍃 LS-P0-5: đọc prefs khẩu hình Sara lỗi ($e)');
    }
  }

  Future<void> setReadingEnabled(bool value) async {
    if (_readingEnabled == value) return;
    _readingEnabled = value;
    notifyListeners();
    await _save(kMascotLipSyncReadingPrefKey, value);
  }

  Future<void> setChatEnabled(bool value) async {
    if (_chatEnabled == value) return;
    _chatEnabled = value;
    notifyListeners();
    await _save(kMascotLipSyncChatPrefKey, value);
  }

  Future<void> setPracticeEnabled(bool value) async {
    if (_practiceEnabled == value) return;
    _practiceEnabled = value;
    notifyListeners();
    await _save(kMascotLipSyncPracticePrefKey, value);
  }

  Future<void> setSurfaceEnabled(
    MascotLipSyncSurface surface,
    bool value,
  ) =>
      switch (surface) {
        MascotLipSyncSurface.reading => setReadingEnabled(value),
        MascotLipSyncSurface.chat => setChatEnabled(value),
        MascotLipSyncSurface.practice => setPracticeEnabled(value),
      };

  /// Đặt trạng thái phiên học tập trung (ẩn khẩu hình ngay khi bật).
  void setFocusMode(bool value) {
    if (_focusMode == value) return;
    _focusMode = value;
    notifyListeners();
  }

  void _onParentChanged() {
    notifyListeners();
  }

  Future<void> _save(String key, bool value) async {
    try {
      if (!Hive.isBoxOpen('settings')) return;
      await StorageService().saveSetting(key, value);
    } catch (e) {
      debugPrint('🍃 LS-P0-5: lưu prefs khẩu hình Sara lỗi ($e)');
    }
  }

  @visibleForTesting
  void debugReset({
    bool reading = false,
    bool chat = true,
    bool practice = true,
    bool focusMode = false,
  }) {
    _readingEnabled = reading;
    _chatEnabled = chat;
    _practiceEnabled = practice;
    _focusMode = focusMode;
    notifyListeners();
  }
}

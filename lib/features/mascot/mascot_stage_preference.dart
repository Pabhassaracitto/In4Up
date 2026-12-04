// lib/features/mascot/mascot_stage_preference.dart
//
// PLAN-065 / ADR-0092 — Quản lý khung hiển thị kiểu «Streamer Cam» cho linh vật
// Sara (như cửa sổ webcam bình luận viên game: phóng lớn khi cần để nhìn rõ
// khẩu hình & cử chỉ trên cả điện thoại lẫn màn hình Windows rộng, kéo thả hút
// nam châm 4 góc, tự thu gọn hoặc nhìn xuyên để không che nội dung học tập).
//
// Tuân thủ đúng pattern `MascotSkinPreference` / `MascotBubbleVisibility`:
// SINGLETON `ChangeNotifier` độc lập `Provider`, kiểm tra `Hive.isBoxOpen`
// trước mọi thao tác đọc/ghi để hoàn toàn an toàn trong `FakeAsync` widget test.

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../services/storage_service.dart';

const String kMascotCamModePrefKey = 'mascot_cam_mode_v1';
const String kMascotCamCornerPrefKey = 'mascot_cam_corner_v1';
const String kMascotCamAutoExpandPrefKey = 'mascot_cam_auto_expand_v1';
const String kMascotCamGhostPrefKey = 'mascot_cam_ghost_v1';

/// Bốn cấp kích thước linh vật nổi trên màn hình chính (tự nhân hệ số trên màn rộng Windows).
enum MascotCamMode {
  /// Bong bóng tròn nhỏ gọn (40–60 dp).
  orb,

  /// Khung Streamer Cam vừa (136 dp điện thoại · 168 dp màn rộng Windows).
  streamerM,

  /// Khung Streamer Cam lớn (188 dp điện thoại · 224 dp màn rộng Windows).
  streamerL,

  /// Khung Streamer Cam đại (248 dp điện thoại · 288 dp màn rộng Windows — cận cảnh rõ từng nhịp môi/lưỡi).
  streamerXL;

  String get id => switch (this) {
        MascotCamMode.orb => 'orb',
        MascotCamMode.streamerM => 'streamer_m',
        MascotCamMode.streamerL => 'streamer_l',
        MascotCamMode.streamerXL => 'streamer_xl',
      };

  String get titleVi => switch (this) {
        MascotCamMode.orb => 'Bong bóng nhỏ',
        MascotCamMode.streamerM => 'Streamer vừa',
        MascotCamMode.streamerL => 'Streamer lớn',
        MascotCamMode.streamerXL => 'Streamer đại',
      };

  /// Cạnh sân khấu chân dung bên trong khung (dp cơ sở).
  double get avatarSize => switch (this) {
        MascotCamMode.orb => 54.0,
        MascotCamMode.streamerM => 114.0,
        MascotCamMode.streamerL => 164.0,
        MascotCamMode.streamerXL => 222.0,
      };

  /// Chiều rộng tổng của khung nổi (dp cơ sở).
  double get frameWidth => switch (this) {
        MascotCamMode.orb => 54.0,
        MascotCamMode.streamerM => 136.0,
        MascotCamMode.streamerL => 188.0,
        MascotCamMode.streamerXL => 248.0,
      };

  /// Chiều rộng khung thích ứng theo độ rộng cửa sổ (màn hình Windows/Desktop >= 960pt phóng rõ hơn).
  double frameWidthForViewport(double viewportWidth) {
    final desktopBoost = viewportWidth >= 960 ? 1.16 : 1.0;
    return (frameWidth * desktopBoost).roundToDouble();
  }

  /// Cạnh chân dung thích ứng theo độ rộng cửa sổ.
  double avatarSizeForViewport(double viewportWidth) {
    final desktopBoost = viewportWidth >= 960 ? 1.16 : 1.0;
    return (avatarSize * desktopBoost).roundToDouble();
  }

  static MascotCamMode fromId(String? raw) {
    if (raw == null || raw.isEmpty) return MascotCamMode.orb;
    for (final m in MascotCamMode.values) {
      if (m.id == raw) return m;
    }
    return MascotCamMode.orb;
  }
}

/// Bốn góc hút nam châm trên màn hình để né vùng nội dung đang đọc.
enum MascotCamCorner {
  bottomRight,
  bottomLeft,
  topRight,
  topLeft;

  String get id => switch (this) {
        MascotCamCorner.bottomRight => 'bottom_right',
        MascotCamCorner.bottomLeft => 'bottom_left',
        MascotCamCorner.topRight => 'top_right',
        MascotCamCorner.topLeft => 'top_left',
      };

  bool get isTop =>
      this == MascotCamCorner.topLeft || this == MascotCamCorner.topRight;

  bool get isLeft =>
      this == MascotCamCorner.topLeft || this == MascotCamCorner.bottomLeft;

  static MascotCamCorner fromId(String? raw) {
    if (raw == null || raw.isEmpty) return MascotCamCorner.bottomRight;
    for (final c in MascotCamCorner.values) {
      if (c.id == raw) return c;
    }
    return MascotCamCorner.bottomRight;
  }
}

class MascotStagePreference extends ChangeNotifier {
  MascotStagePreference._();

  static final MascotStagePreference instance = MascotStagePreference._();

  MascotCamMode _mode = MascotCamMode.orb;
  MascotCamCorner _corner = MascotCamCorner.bottomRight;
  bool _autoExpandWhenSpeaking = true;
  bool _ghostPeek = false;

  MascotCamMode get mode => _mode;
  MascotCamCorner get corner => _corner;
  bool get isStreamerExpanded => _mode != MascotCamMode.orb;

  /// Tự động bung khung Streamer khi Sara đang nói, thu gọn lại khi dứt lời.
  bool get autoExpandWhenSpeaking => _autoExpandWhenSpeaking;

  /// Chế độ bán trong suốt để nhìn xuyên văn bản phía dưới khung Streamer.
  bool get ghostPeek => _ghostPeek;

  void load() {
    if (!Hive.isBoxOpen('settings')) {
      _mode = MascotCamMode.orb;
      _corner = MascotCamCorner.bottomRight;
      _autoExpandWhenSpeaking = true;
      _ghostPeek = false;
      return;
    }
    final storage = StorageService();
    _mode = MascotCamMode.fromId(
      storage.getSetting<String>(kMascotCamModePrefKey),
    );
    _corner = MascotCamCorner.fromId(
      storage.getSetting<String>(kMascotCamCornerPrefKey),
    );
    _autoExpandWhenSpeaking = storage.getSetting<bool>(
          kMascotCamAutoExpandPrefKey,
          defaultValue: true,
        ) ??
        true;
    _ghostPeek = storage.getSetting<bool>(
          kMascotCamGhostPrefKey,
          defaultValue: false,
        ) ??
        false;
  }

  Future<void> setMode(MascotCamMode value) async {
    final changed = _mode != value;
    _mode = value;
    if (changed) notifyListeners();
    if (Hive.isBoxOpen('settings')) {
      await StorageService().saveSetting(kMascotCamModePrefKey, value.id);
    }
  }

  /// Đổi nối tiếp kích thước: Bong bóng nhỏ → Streamer vừa → Streamer lớn → Streamer đại → Bong bóng nhỏ.
  Future<void> cycleMode() {
    final next = switch (_mode) {
      MascotCamMode.orb => MascotCamMode.streamerM,
      MascotCamMode.streamerM => MascotCamMode.streamerL,
      MascotCamMode.streamerL => MascotCamMode.streamerXL,
      MascotCamMode.streamerXL => MascotCamMode.orb,
    };
    return setMode(next);
  }

  Future<void> setCorner(MascotCamCorner value) async {
    final changed = _corner != value;
    _corner = value;
    if (changed) notifyListeners();
    if (Hive.isBoxOpen('settings')) {
      await StorageService().saveSetting(kMascotCamCornerPrefKey, value.id);
    }
  }

  Future<void> setAutoExpandWhenSpeaking(bool value) async {
    final changed = _autoExpandWhenSpeaking != value;
    _autoExpandWhenSpeaking = value;
    if (changed) notifyListeners();
    if (Hive.isBoxOpen('settings')) {
      await StorageService().saveSetting(kMascotCamAutoExpandPrefKey, value);
    }
  }

  Future<void> setGhostPeek(bool value) async {
    final changed = _ghostPeek != value;
    _ghostPeek = value;
    if (changed) notifyListeners();
    if (Hive.isBoxOpen('settings')) {
      await StorageService().saveSetting(kMascotCamGhostPrefKey, value);
    }
  }

  @visibleForTesting
  void debugReset({
    MascotCamMode mode = MascotCamMode.orb,
    MascotCamCorner corner = MascotCamCorner.bottomRight,
    bool autoExpandWhenSpeaking = true,
    bool ghostPeek = false,
  }) {
    _mode = mode;
    _corner = corner;
    _autoExpandWhenSpeaking = autoExpandWhenSpeaking;
    _ghostPeek = ghostPeek;
    notifyListeners();
  }
}

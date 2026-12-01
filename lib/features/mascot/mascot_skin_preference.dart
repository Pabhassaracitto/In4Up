// lib/features/mascot/mascot_skin_preference.dart
//
// Quản lý diện mạo linh vật / chatbot Sara & I4U (2 phiên bản chính thức):
//   1. `originLotusBoy` (MẶC ĐỊNH — nguyên mẫu 03D · Bindu-Mitta):
//      cậu bé cầu tròn tóc cánh sen xanh ngọc & trắng ngà.
//   2. `waterLotusBoy` (05 · Āpo-Bindu):
//      cậu bé cầu tròn tóc cánh sen nước trong suốt phát sáng nhụy vàng.
//
// Thiết kế theo đúng pattern `MascotBubbleVisibility`: SINGLETON
// `ChangeNotifier` độc lập `Provider`, kiểm tra `Hive.isBoxOpen('settings')`
// trước khi đọc/ghi để mọi widget test không mở Hive vẫn chạy an toàn và luôn
// rơi về mặc định `MascotSkin.originLotusBoy`.

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:hive/hive.dart';

import '../../services/storage_service.dart';

const String kMascotSkinPrefKey = 'mascot_skin_v1';

/// Hai diện mạo chính thức của linh vật chatbot I4U / Sara.
enum MascotSkin {
  /// Nguyên mẫu mặc định (03D · Bindu-Mitta): cậu bé tóc sen xanh ngọc & trắng ngà.
  originLotusBoy,

  /// Phiên bản sen nước (05 · Āpo-Bindu): cậu bé tóc sen nước trong suốt.
  waterLotusBoy;

  /// Mã lưu bền trong Hive `settings`.
  String get id => switch (this) {
        MascotSkin.originLotusBoy => 'origin_lotus_boy',
        MascotSkin.waterLotusBoy => 'water_lotus_boy',
      };

  /// Đường dẫn ảnh Retina 512×512 WebP (đã khai báo qua thư mục `assets/icons/`).
  String get assetPath => switch (this) {
        MascotSkin.originLotusBoy => 'assets/icons/mascot_lotus_boy_origin.webp',
        MascotSkin.waterLotusBoy => 'assets/icons/mascot_lotus_boy_water.webp',
      };

  /// Tên hiển thị gốc tiếng Việt (dịch tự động qua `context.uiText` / pack 8 locale).
  String get titleVi => switch (this) {
        MascotSkin.originLotusBoy => 'Cậu bé tóc sen',
        MascotSkin.waterLotusBoy => 'Cậu bé tóc sen nước',
      };

  /// Mô tả ngắn gốc tiếng Việt (dịch qua `context.uiText` / pack 8 locale).
  String get subtitleVi => switch (this) {
        MascotSkin.originLotusBoy =>
          'Nguyên mẫu mặc định · cánh sen xanh ngọc & trắng ngà',
        MascotSkin.waterLotusBoy =>
          'Cánh sen nước trong suốt phát sáng nhụy vàng',
      };

  /// Tọa độ Y chuẩn hóa (0..1) của khe miệng trên khung 512×512 để khớp khẩu hình.
  double get mouthCenterY => switch (this) {
        MascotSkin.originLotusBoy => 0.6761,
        MascotSkin.waterLotusBoy => 0.6330,
      };

  /// Màu da sứ phía trên miệng (dùng cho miếng vá mờ khi mở khẩu hình nói).
  Color get skinBridgeTop => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFFA3B8C1),
        MascotSkin.waterLotusBoy => const Color(0xFFB3C0C9),
      };

  /// Màu da sứ phía dưới miệng (dùng cho miếng vá mờ khi mở khẩu hình nói).
  Color get skinBridgeBottom => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFF6C8698),
        MascotSkin.waterLotusBoy => const Color(0xFF8C9FAC),
      };

  /// Sắc viền đặc trưng ở trạng thái nghỉ (Bodhi Gold cho bản gốc, Crystal Aqua cho bản nước).
  Color get idleBorderColor => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFFF4C95D),
        MascotSkin.waterLotusBoy => const Color(0xFF7DD3FC),
      };

  /// Giải mã từ chuỗi lưu trữ; mọi giá trị lạ/rỗng/null đều về mặc định `originLotusBoy`.
  static MascotSkin fromId(String? raw) {
    if (raw == MascotSkin.waterLotusBoy.id) {
      return MascotSkin.waterLotusBoy;
    }
    return MascotSkin.originLotusBoy;
  }
}

/// Singleton quản lý diện mạo linh vật hiện hành, đồng bộ tức thì giữa
/// `MascotBubble`, `MascotChatSheet`, `SaraLipSyncStage`, `AiChatScreen`
/// và `ShellUiSettingsScreen`.
class MascotSkinPreference extends ChangeNotifier {
  MascotSkinPreference._();

  static final MascotSkinPreference instance = MascotSkinPreference._();

  MascotSkin _skin = MascotSkin.originLotusBoy;

  /// Diện mạo đang chọn — mặc định luôn là [MascotSkin.originLotusBoy].
  MascotSkin get skin => _skin;

  /// Đọc lựa chọn đã lưu từ Hive `settings`. Nếu box chưa mở (widget test cô lập)
  /// thì rơi an toàn về mặc định [MascotSkin.originLotusBoy].
  void load() {
    if (!Hive.isBoxOpen('settings')) {
      _skin = MascotSkin.originLotusBoy;
      return;
    }
    final raw = StorageService().getSetting<String>(kMascotSkinPrefKey);
    _skin = MascotSkin.fromId(raw);
  }

  /// Đặt diện mạo mới, thông báo mọi listener ngay lập tức và lưu bền nếu Hive mở.
  Future<void> setSkin(MascotSkin value) async {
    final changed = _skin != value;
    _skin = value;
    if (changed) notifyListeners();
    if (Hive.isBoxOpen('settings')) {
      await StorageService().saveSetting(kMascotSkinPrefKey, value.id);
    }
  }

  /// Đổi nhanh qua lại giữa 2 diện mạo chính thức.
  Future<void> toggleSkin() {
    final next = _skin == MascotSkin.originLotusBoy
        ? MascotSkin.waterLotusBoy
        : MascotSkin.originLotusBoy;
    return setSkin(next);
  }

  /// Chỉ dùng trong test — đặt lại trạng thái bộ nhớ giữa các case.
  @visibleForTesting
  void debugReset({MascotSkin skin = MascotSkin.originLotusBoy}) {
    _skin = skin;
  }
}

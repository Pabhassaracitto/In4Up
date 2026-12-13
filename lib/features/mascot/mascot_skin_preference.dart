// lib/features/mascot/mascot_skin_preference.dart
//
// Quản lý bộ sưu tập 6 diện mạo chính thức không khung của linh vật Sara & I4U:
//   1. `originLotusBoy` (MẶC ĐỊNH — nguyên mẫu 03D · Bindu-Mitta):
//      cậu bé cầu tròn tóc cánh sen xanh ngọc & trắng ngà.
//   2. `waterLotusBoy` (05 · Āpo-Bindu):
//      cậu bé cầu tròn tóc cánh sen nước trong suốt phát sáng nhụy vàng.
//   3. `saraBodhiGirl` (06 · Sara Cô bé Bồ Đề — Đời & Đạo giao thoa):
//      cô bạn học Pixar ấm áp đeo tai nghe Hi-Fi kem vàng, cài lá Bồ Đề phát sáng.
//   4. `kalyanaLotusKid` (08 · Kalyāṇa — Tiểu đồng sen hồng ấm áp):
//      cậu bé da hồng hào Pixar, tóc cánh sen hồng trắng & gương sen vàng.
//   5. `mittaBodhiBoy` (09A · Mitta — Bạn nam Bồ Đề đeo tai nghe có mic):
//      bạn nam hoodie trắng, tai nghe kem vàng CÓ MIC CẦN, lá Bồ Đề vàng.
//   6. `in4upSignature` (09B · In4Up Không Nền — Biểu tượng đặc trưng In4Up):
//      linh vật sứ ngà ấm tách nền trong suốt 100%, búp mũi tên Bồ Đề ngọc–vàng
//      & tai nghe kính biển sâu.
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

/// Sáu diện mạo chính thức (đều tách nền không khung 100%) của linh vật I4U / Sara.
enum MascotSkin {
  /// Nguyên mẫu mặc định (03D · Bindu-Mitta): cậu bé tóc sen xanh ngọc & trắng ngà.
  originLotusBoy,

  /// Phiên bản sen nước (05 · Āpo-Bindu): cậu bé tóc sen nước trong suốt.
  waterLotusBoy,

  /// Phiên bản Đời & Đạo giao thoa (06): cô bạn học đeo tai nghe cài lá Bồ Đề vàng.
  saraBodhiGirl,

  /// Phiên bản tiểu đồng ấm áp (08): cậu bé da hồng hào tóc cánh sen hồng.
  kalyanaLotusKid,

  /// Phiên bản bạn nam Bồ Đề (09A · Mitta): hoodie trắng, tai nghe có mic cần.
  mittaBodhiBoy,

  /// Phiên bản biểu tượng đặc trưng In4Up (09B · In4Up Cutout):
  /// búp mũi tên Bồ Đề ngọc–vàng, 4 chấm ngọc & tai nghe kính biển sâu.
  in4upSignature;

  /// Mã lưu bền trong Hive `settings`.
  String get id => switch (this) {
        MascotSkin.originLotusBoy => 'origin_lotus_boy',
        MascotSkin.waterLotusBoy => 'water_lotus_boy',
        MascotSkin.saraBodhiGirl => 'sara_bodhi_girl',
        MascotSkin.kalyanaLotusKid => 'kalyana_lotus_kid',
        MascotSkin.mittaBodhiBoy => 'mitta_bodhi_boy',
        MascotSkin.in4upSignature => 'in4up_signature',
      };

  /// Đường dẫn ảnh Retina 512×512 WebP tách nền trong suốt (`assets/icons/`).
  String get assetPath => switch (this) {
        MascotSkin.originLotusBoy => 'assets/icons/mascot_lotus_boy_origin.webp',
        MascotSkin.waterLotusBoy => 'assets/icons/mascot_lotus_boy_water.webp',
        MascotSkin.saraBodhiGirl => 'assets/icons/mascot_sara_bodhi_girl.webp',
        MascotSkin.kalyanaLotusKid =>
          'assets/icons/mascot_kalyana_lotus_kid.webp',
        MascotSkin.mittaBodhiBoy =>
          'assets/icons/mascot_bodhi_boy_headset.webp',
        MascotSkin.in4upSignature =>
          'assets/icons/mascot_in4up_signature.webp',
      };

  /// Tên hiển thị gốc tiếng Việt (dịch tự động qua `context.uiText` / pack 8 locale).
  String get titleVi => switch (this) {
        MascotSkin.originLotusBoy => 'Cậu bé tóc sen',
        MascotSkin.waterLotusBoy => 'Cậu bé tóc sen nước',
        MascotSkin.saraBodhiGirl => 'Sara Bồ Đề',
        MascotSkin.kalyanaLotusKid => 'Tiểu đồng sen hồng',
        MascotSkin.mittaBodhiBoy => 'Mitta Bồ Đề',
        MascotSkin.in4upSignature => 'In4Up Không Nền',
      };

  /// Nhãn huy hiệu ngắn gọn trong thẻ chọn diện mạo.
  String get badgeVi => switch (this) {
        MascotSkin.originLotusBoy => 'Mặc định',
        MascotSkin.waterLotusBoy => 'Cậu bé tóc sen nước',
        MascotSkin.saraBodhiGirl => 'Đời & Đạo',
        MascotSkin.kalyanaLotusKid => 'Sen hồng ấm',
        MascotSkin.mittaBodhiBoy => 'Trò chuyện',
        MascotSkin.in4upSignature => 'Không nền',
      };

  /// Mô tả ngắn gốc tiếng Việt (dịch qua `context.uiText` / pack 8 locale).
  String get subtitleVi => switch (this) {
        MascotSkin.originLotusBoy =>
          'Nguyên mẫu mặc định · cánh sen xanh ngọc & trắng ngà',
        MascotSkin.waterLotusBoy =>
          'Cánh sen nước trong suốt phát sáng nhụy vàng',
        MascotSkin.saraBodhiGirl =>
          'Bạn học tai nghe Hi-Fi ấm áp cài lá Bồ Đề vàng',
        MascotSkin.kalyanaLotusKid =>
          'Tiểu đồng hồng hào · tóc cánh sen hồng & gương sen',
        MascotSkin.mittaBodhiBoy =>
          'Bạn nam hoodie trắng · tai nghe có mic cần & lá Bồ Đề vàng',
        MascotSkin.in4upSignature =>
          'Gọn thoáng không che chữ · búp mũi tên Bồ Đề ngọc vàng & tai nghe kính',
      };

  /// Tất cả diện mạo chính thức đều đã tách nền alpha trong suốt 100%.
  bool get hasTransparentCutout => true;

  /// Tọa độ X chuẩn hóa (0..1) khóe trong môi trái.
  double get mouthLeftX => switch (this) {
        MascotSkin.originLotusBoy => 0.428,
        MascotSkin.waterLotusBoy => 0.440,
        MascotSkin.saraBodhiGirl => 0.416,
        MascotSkin.kalyanaLotusKid => 0.399,
        MascotSkin.mittaBodhiBoy => 0.420,
        MascotSkin.in4upSignature => 0.402,
      };

  /// Tọa độ X chuẩn hóa (0..1) khóe trong môi phải.
  double get mouthRightX => switch (this) {
        MascotSkin.originLotusBoy => 0.574,
        MascotSkin.waterLotusBoy => 0.564,
        MascotSkin.saraBodhiGirl => 0.604,
        MascotSkin.kalyanaLotusKid => 0.601,
        MascotSkin.mittaBodhiBoy => 0.600,
        MascotSkin.in4upSignature => 0.598,
      };

  /// Tọa độ X tâm khe miệng chuẩn hóa.
  double get mouthCenterX => (mouthLeftX + mouthRightX) * 0.5;

  /// Bề rộng thực tế chuẩn hóa của khe miệng trên chân dung 3D.
  double get realMouthWidthRatio => mouthRightX - mouthLeftX;

  /// Tọa độ Y chuẩn hóa (0..1) của tâm khe miệng trên khung 512×512.
  double get mouthCenterY => switch (this) {
        MascotSkin.originLotusBoy => 0.6795,
        MascotSkin.waterLotusBoy => 0.6289,
        MascotSkin.saraBodhiGirl => 0.7215,
        MascotSkin.kalyanaLotusKid => 0.7832,
        MascotSkin.mittaBodhiBoy => 0.7560,
        MascotSkin.in4upSignature => 0.7617,
      };

  /// Độ cong nhếch lên của hai khóe cười so với tâm môi trên ảnh 512×512.
  double get mouthCornerLiftY => switch (this) {
        MascotSkin.originLotusBoy => 0.0190,
        MascotSkin.waterLotusBoy => 0.0145,
        MascotSkin.saraBodhiGirl => 0.0210,
        MascotSkin.kalyanaLotusKid => 0.0235,
        MascotSkin.mittaBodhiBoy => 0.0137,
        MascotSkin.in4upSignature => 0.0254,
      };

  /// Tọa độ Y khóa chân mũi / gò má trên (lưới không biến dạng phía trên mốc này).
  double get noseLockY => switch (this) {
        MascotSkin.originLotusBoy => 0.585,
        MascotSkin.waterLotusBoy => 0.545,
        MascotSkin.saraBodhiGirl => 0.648,
        MascotSkin.kalyanaLotusKid => 0.710,
        MascotSkin.mittaBodhiBoy => 0.671,
        MascotSkin.in4upSignature => 0.692,
      };

  /// Tọa độ Y đáy cằm 3D thực tế trên ảnh 512×512 (hạ xuống tự nhiên theo jawOpen).
  double get chinBottomY => switch (this) {
        MascotSkin.originLotusBoy => 0.846,
        MascotSkin.waterLotusBoy => 0.772,
        MascotSkin.saraBodhiGirl => 0.852,
        MascotSkin.kalyanaLotusKid => 0.902,
        MascotSkin.mittaBodhiBoy => 0.895,
        MascotSkin.in4upSignature => 0.918,
      };

  /// Biên dưới khóa lưới dưới cằm.
  double get jawBottomLockY => switch (this) {
        MascotSkin.originLotusBoy => 0.885,
        MascotSkin.waterLotusBoy => 0.806,
        MascotSkin.saraBodhiGirl => 0.915,
        MascotSkin.kalyanaLotusKid => 0.955,
        MascotSkin.mittaBodhiBoy => 0.943,
        MascotSkin.in4upSignature => 0.968,
      };

  /// Bán kính ngang vùng cằm chịu ảnh hưởng khi hạ hàm (tắt về 0 trước tóc/tai nghe).
  double get jawCheekRx => switch (this) {
        MascotSkin.originLotusBoy => 0.145,
        MascotSkin.waterLotusBoy => 0.140,
        MascotSkin.saraBodhiGirl => 0.162,
        MascotSkin.kalyanaLotusKid => 0.166,
        MascotSkin.mittaBodhiBoy => 0.156,
        MascotSkin.in4upSignature => 0.166,
      };

  /// Bề rộng miếng vá mờ chuẩn hóa (fallback khi ảnh chưa giải mã xong).
  double get patchWidthRatio => switch (this) {
        MascotSkin.originLotusBoy => 0.172,
        MascotSkin.waterLotusBoy => 0.172,
        MascotSkin.saraBodhiGirl => 0.220,
        MascotSkin.kalyanaLotusKid => 0.215,
        MascotSkin.mittaBodhiBoy => 0.232,
        MascotSkin.in4upSignature => 0.228,
      };

  /// Hệ số co giãn bề ngang khoang miệng 7 kênh theo tỷ lệ khuôn mặt từng mẫu.
  double get mouthWidthScale => switch (this) {
        MascotSkin.originLotusBoy => 1.00,
        MascotSkin.waterLotusBoy => 1.00,
        MascotSkin.saraBodhiGirl => 1.16,
        MascotSkin.kalyanaLotusKid => 1.14,
        MascotSkin.mittaBodhiBoy => 1.14,
        MascotSkin.in4upSignature => 1.14,
      };

  /// Phối màu da ấm (Pixar/hồng đào) hay sứ xanh ngọc tĩnh tại.
  bool get isWarmPalette => switch (this) {
        MascotSkin.originLotusBoy || MascotSkin.waterLotusBoy => false,
        MascotSkin.saraBodhiGirl ||
        MascotSkin.kalyanaLotusKid ||
        MascotSkin.mittaBodhiBoy ||
        MascotSkin.in4upSignature =>
          true,
      };

  /// Màu da phía trên miệng / bầu mí trên sáng.
  Color get skinBridgeTop => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFFB5CAD2),
        MascotSkin.waterLotusBoy => const Color(0xFFB6C5CD),
        MascotSkin.saraBodhiGirl => const Color(0xFFF6BA94),
        MascotSkin.kalyanaLotusKid => const Color(0xFFF2C5AC),
        MascotSkin.mittaBodhiBoy => const Color(0xFFF4A476),
        MascotSkin.in4upSignature => const Color(0xFFECDBC3),
      };

  /// Màu da phía dưới miệng / viền hốc mắt trầm nhẹ 3D.
  Color get skinBridgeBottom => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFF8AA3B0),
        MascotSkin.waterLotusBoy => const Color(0xFF8E9FA9),
        MascotSkin.saraBodhiGirl => const Color(0xFFDF986E),
        MascotSkin.kalyanaLotusKid => const Color(0xFFDBA488),
        MascotSkin.mittaBodhiBoy => const Color(0xFFD68052),
        MascotSkin.in4upSignature => const Color(0xFFD4BEA4),
      };

  /// Sắc điểm nhấn đặc trưng của từng diện mạo.
  Color get idleBorderColor => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFFF4C95D),
        MascotSkin.waterLotusBoy => const Color(0xFF7DD3FC),
        MascotSkin.saraBodhiGirl => const Color(0xFFF4C95D),
        MascotSkin.kalyanaLotusKid => const Color(0xFFFDA4AF),
        MascotSkin.mittaBodhiBoy => const Color(0xFFF4C95D),
        MascotSkin.in4upSignature => const Color(0xFF53D6BD),
      };

  /// Toàn bộ diện mạo đều tách nền alpha trong suốt nên trả về `0x00000000`.
  Color get portraitBgColor => const Color(0x00000000);

  /// Tọa độ X tâm mắt trái chuẩn hóa (đã hiệu chuẩn trực tiếp theo tròng mắt thật).
  double get eyeLeftCx => switch (this) {
        MascotSkin.originLotusBoy => 0.355,
        MascotSkin.waterLotusBoy => 0.368,
        MascotSkin.saraBodhiGirl => 0.360,
        MascotSkin.kalyanaLotusKid => 0.362,
        MascotSkin.mittaBodhiBoy => 0.364,
        MascotSkin.in4upSignature => 0.322,
      };

  /// Tọa độ X tâm mắt phải chuẩn hóa.
  double get eyeRightCx => 1.0 - eyeLeftCx;

  /// Tọa độ Y tâm hốc mắt chuẩn hóa (nằm dưới chân mày để khi chớp không chạm mày).
  double get eyeCenterY => switch (this) {
        MascotSkin.originLotusBoy => 0.526,
        MascotSkin.waterLotusBoy => 0.496,
        MascotSkin.saraBodhiGirl => 0.538,
        MascotSkin.kalyanaLotusKid => 0.590,
        MascotSkin.mittaBodhiBoy => 0.558,
        MascotSkin.in4upSignature => 0.584,
      };

  /// Bề rộng chuẩn hóa của mỗi hốc mắt.
  double get eyeWidthRatio => switch (this) {
        MascotSkin.originLotusBoy => 0.168,
        MascotSkin.waterLotusBoy => 0.148,
        MascotSkin.saraBodhiGirl => 0.172,
        MascotSkin.kalyanaLotusKid => 0.156,
        MascotSkin.mittaBodhiBoy => 0.166,
        MascotSkin.in4upSignature => 0.176,
      };

  /// Chiều cao chuẩn hóa của mỗi hốc mắt.
  double get eyeHeightRatio => switch (this) {
        MascotSkin.originLotusBoy => 0.136,
        MascotSkin.waterLotusBoy => 0.124,
        MascotSkin.saraBodhiGirl => 0.128,
        MascotSkin.kalyanaLotusKid => 0.124,
        MascotSkin.mittaBodhiBoy => 0.124,
        MascotSkin.in4upSignature => 0.184,
      };

  /// Màu da mí mắt chuẩn lấy mẫu từ sống mũi / bầu mắt thực tế từng nhân vật.
  Color get eyelidColor => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFFAFC4CC),
        MascotSkin.waterLotusBoy => const Color(0xFFADBDC4),
        MascotSkin.saraBodhiGirl => const Color(0xFFF4B28C),
        MascotSkin.kalyanaLotusKid => const Color(0xFFECB69B),
        MascotSkin.mittaBodhiBoy => const Color(0xFFF09969),
        MascotSkin.in4upSignature => const Color(0xFFEBD9BF),
      };

  /// Giải mã từ chuỗi lưu trữ; mọi giá trị lạ/đã gỡ (`sunny_bodhi_sprout`)/rỗng
  /// đều rơi an toàn về mặc định `originLotusBoy`.
  static MascotSkin fromId(String? raw) {
    if (raw == null || raw.isEmpty) return MascotSkin.originLotusBoy;
    for (final candidate in MascotSkin.values) {
      if (candidate.id == raw) return candidate;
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
    var next = MascotSkin.originLotusBoy;
    try {
      if (Hive.isBoxOpen('settings')) {
        final raw = StorageService().getSetting<String>(
          kMascotSkinPrefKey,
          defaultValue: MascotSkin.originLotusBoy.id,
        );
        next = MascotSkin.fromId(raw);
      }
    } catch (_) {
      next = MascotSkin.originLotusBoy;
    }
    if (_skin != next) {
      _skin = next;
      notifyListeners();
    }
  }

  /// Đổi diện mạo và lưu bền vào Hive `settings` (nếu đã mở).
  Future<void> setSkin(MascotSkin value) async {
    if (_skin != value) {
      _skin = value;
      notifyListeners();
    }
    try {
      if (Hive.isBoxOpen('settings')) {
        await StorageService().saveSetting(kMascotSkinPrefKey, value.id);
      }
    } catch (_) {
      // Bỏ qua lỗi I/O trong môi trường test cô lập.
    }
  }

  /// Đổi nhanh giữa cậu bé tóc sen gốc và cậu bé tóc sen nước (tương thích ngược).
  Future<void> toggleSkin() => setSkin(
        _skin == MascotSkin.originLotusBoy
            ? MascotSkin.waterLotusBoy
            : MascotSkin.originLotusBoy,
      );

  /// Phục vụ unit/widget test đặt trạng thái ban đầu sạch mà không đụng Hive.
  @visibleForTesting
  void debugReset({MascotSkin skin = MascotSkin.originLotusBoy}) {
    _skin = skin;
    notifyListeners();
  }
}

// lib/features/mascot/mascot_skin_preference.dart
//
// Quản lý bộ sưu tập 7 diện mạo chính thức của linh vật / chatbot Sara & I4U:
//   1. `originLotusBoy` (MẶC ĐỊNH — nguyên mẫu 03D · Bindu-Mitta):
//      cậu bé cầu tròn tóc cánh sen xanh ngọc & trắng ngà.
//   2. `waterLotusBoy` (05 · Āpo-Bindu):
//      cậu bé cầu tròn tóc cánh sen nước trong suốt phát sáng nhụy vàng.
//   3. `saraBodhiGirl` (06 · Sara Cô bé Bồ Đề — Đời & Đạo giao thoa):
//      cô bạn học Pixar ấm áp đeo tai nghe Hi-Fi kem vàng, cài lá Bồ Đề phát sáng.
//   4. `sunnyBodhiSprout` (07 · Bodhi-Sprout — Mầm sương nắng đại chúng):
//      linh vật hạt mầm tròn phát sáng kem đào, đôi lá Bồ Đề nâng nụ sen vàng.
//   5. `kalyanaLotusKid` (08 · Kalyāṇa — Tiểu đồng sen hồng ấm áp):
//      cậu bé da hồng hào Pixar, tóc cánh sen hồng trắng & gương sen vàng.
//   6. `mittaBodhiBoy` (09 · Mitta — Bạn nam Bồ Đề đeo tai nghe có mic):
//      bạn nam hoodie trắng, tai nghe kem vàng CÓ MIC CẦN, lá Bồ Đề vàng.
//      Cặp đôi vai trò với Sara: Sara lắng nghe, Mitta trò chuyện.
//   7. `in4upSignature` (10 · In4Up Không Nền — Biểu tượng đặc trưng In4Up):
//      linh vật sứ ngà ấm tách nền trong suốt 100%, búp mũi tên Bồ Đề ngọc–vàng
//      & tai nghe kính biển sâu, gọn thoáng không che chữ khi nổi trên màn đọc.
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

/// Bảy diện mạo chính thức của linh vật chatbot I4U / Sara.
enum MascotSkin {
  /// Nguyên mẫu mặc định (03D · Bindu-Mitta): cậu bé tóc sen xanh ngọc & trắng ngà.
  originLotusBoy,

  /// Phiên bản sen nước (05 · Āpo-Bindu): cậu bé tóc sen nước trong suốt.
  waterLotusBoy,

  /// Phiên bản Đời & Đạo giao thoa (06): cô bạn học đeo tai nghe cài lá Bồ Đề vàng.
  saraBodhiGirl,

  /// Phiên bản biểu tượng đại chúng (07): mầm sương nắng Bồ Đề & nụ sen vàng.
  sunnyBodhiSprout,

  /// Phiên bản tiểu đồng ấm áp (08): cậu bé da hồng hào tóc cánh sen hồng.
  kalyanaLotusKid,

  /// Phiên bản bạn nam Bồ Đề (09 · Mitta): hoodie trắng, tai nghe có mic cần.
  ///
  /// Mốc giải phẫu đo trực tiếp trên ảnh 512×512 bằng cùng quy trình đã kiểm
  /// chuẩn ngược trên Sara & Kalyāṇa (sai số ≤ 0.005 so với hằng số đã chốt).
  mittaBodhiBoy,

  /// Phiên bản biểu tượng đặc trưng In4Up tách nền trong suốt (10 · In4Up Cutout):
  /// búp mũi tên Bồ Đề ngọc–vàng, 4 chấm ngọc & tai nghe kính biển sâu, hiển thị
  /// không viền tròn / không nền tối để gọn nhẹ và không che chữ trên màn hình.
  in4upSignature;

  /// Mã lưu bền trong Hive `settings`.
  String get id => switch (this) {
        MascotSkin.originLotusBoy => 'origin_lotus_boy',
        MascotSkin.waterLotusBoy => 'water_lotus_boy',
        MascotSkin.saraBodhiGirl => 'sara_bodhi_girl',
        MascotSkin.sunnyBodhiSprout => 'sunny_bodhi_sprout',
        MascotSkin.kalyanaLotusKid => 'kalyana_lotus_kid',
        MascotSkin.mittaBodhiBoy => 'mitta_bodhi_boy',
        MascotSkin.in4upSignature => 'in4up_signature',
      };

  /// Đường dẫn ảnh Retina 512×512 WebP (đã khai báo qua thư mục `assets/icons/`).
  String get assetPath => switch (this) {
        MascotSkin.originLotusBoy => 'assets/icons/mascot_lotus_boy_origin.webp',
        MascotSkin.waterLotusBoy => 'assets/icons/mascot_lotus_boy_water.webp',
        MascotSkin.saraBodhiGirl => 'assets/icons/mascot_sara_bodhi_girl.webp',
        MascotSkin.sunnyBodhiSprout =>
          'assets/icons/mascot_sunny_bodhi_sprout.webp',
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
        MascotSkin.sunnyBodhiSprout => 'Mầm sương nắng',
        MascotSkin.kalyanaLotusKid => 'Tiểu đồng sen hồng',
        MascotSkin.mittaBodhiBoy => 'Mitta Bồ Đề',
        MascotSkin.in4upSignature => 'In4Up Không Nền',
      };

  /// Nhãn huy hiệu ngắn gọn trong thẻ chọn diện mạo.
  String get badgeVi => switch (this) {
        MascotSkin.originLotusBoy => 'Mặc định',
        MascotSkin.waterLotusBoy => 'Cậu bé tóc sen nước',
        MascotSkin.saraBodhiGirl => 'Đời & Đạo',
        MascotSkin.sunnyBodhiSprout => 'Đại chúng',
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
        MascotSkin.sunnyBodhiSprout =>
          'Giọt nắng kem đào · lá Bồ Đề nâng nụ sen vàng',
        MascotSkin.kalyanaLotusKid =>
          'Tiểu đồng hồng hào · tóc cánh sen hồng & gương sen',
        MascotSkin.mittaBodhiBoy =>
          'Bạn nam hoodie trắng · tai nghe có mic cần & lá Bồ Đề vàng',
        MascotSkin.in4upSignature =>
          'Gọn thoáng không che chữ · búp mũi tên Bồ Đề ngọc vàng & tai nghe kính',
      };

  /// Chân dung đã tách nền alpha trong suốt (vẽ nổi trực tiếp không khung tròn tối,
  /// không cắt `ClipOval` mất chóp Bồ Đề hay tai nghe, giúp thoáng chữ tối đa).
  bool get hasTransparentCutout => this == MascotSkin.in4upSignature;

  /// Tọa độ X chuẩn hóa (0..1) khóe trong môi trái (giữ nguyên nếp lúm má ngoài).
  double get mouthLeftX => switch (this) {
        MascotSkin.originLotusBoy => 0.428,
        MascotSkin.waterLotusBoy => 0.440,
        MascotSkin.saraBodhiGirl => 0.416,
        MascotSkin.sunnyBodhiSprout => 0.447,
        MascotSkin.kalyanaLotusKid => 0.399,
        MascotSkin.mittaBodhiBoy => 0.420,
        MascotSkin.in4upSignature => 0.402,
      };

  /// Tọa độ X chuẩn hóa (0..1) khóe trong môi phải (giữ nguyên nếp lúm má ngoài).
  double get mouthRightX => switch (this) {
        MascotSkin.originLotusBoy => 0.574,
        MascotSkin.waterLotusBoy => 0.564,
        MascotSkin.saraBodhiGirl => 0.604,
        MascotSkin.sunnyBodhiSprout => 0.553,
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
        MascotSkin.sunnyBodhiSprout => 0.6562,
        MascotSkin.kalyanaLotusKid => 0.7832,
        MascotSkin.mittaBodhiBoy => 0.7560,
        MascotSkin.in4upSignature => 0.7617,
      };

  /// Độ cong nhếch lên của hai khóe cười so với tâm môi trên ảnh 512×512.
  double get mouthCornerLiftY => switch (this) {
        MascotSkin.originLotusBoy => 0.0190,
        MascotSkin.waterLotusBoy => 0.0145,
        MascotSkin.saraBodhiGirl => 0.0210,
        MascotSkin.sunnyBodhiSprout => 0.0205,
        MascotSkin.kalyanaLotusKid => 0.0235,
        MascotSkin.mittaBodhiBoy => 0.0137,
        MascotSkin.in4upSignature => 0.0254,
      };

  /// Tọa độ Y khóa chân mũi / gò má trên (lưới Live2D không biến dạng phía trên mốc này).
  double get noseLockY => switch (this) {
        MascotSkin.originLotusBoy => 0.585,
        MascotSkin.waterLotusBoy => 0.545,
        MascotSkin.saraBodhiGirl => 0.648,
        MascotSkin.sunnyBodhiSprout => 0.592,
        MascotSkin.kalyanaLotusKid => 0.710,
        MascotSkin.mittaBodhiBoy => 0.671,
        MascotSkin.in4upSignature => 0.692,
      };

  /// Tọa độ Y đáy cằm 3D thực tế trên ảnh 512×512 (hạ xuống tự nhiên theo jawOpen).
  double get chinBottomY => switch (this) {
        MascotSkin.originLotusBoy => 0.846,
        MascotSkin.waterLotusBoy => 0.772,
        MascotSkin.saraBodhiGirl => 0.852,
        MascotSkin.sunnyBodhiSprout => 0.892,
        MascotSkin.kalyanaLotusKid => 0.902,
        MascotSkin.mittaBodhiBoy => 0.895,
        MascotSkin.in4upSignature => 0.918,
      };

  /// Biên dưới khóa lưới dưới cằm (giữ nguyên bóng đổ sàn / gợn nước phía dưới đầu).
  double get jawBottomLockY => switch (this) {
        MascotSkin.originLotusBoy => 0.885,
        MascotSkin.waterLotusBoy => 0.806,
        MascotSkin.saraBodhiGirl => 0.915,
        MascotSkin.sunnyBodhiSprout => 0.945,
        MascotSkin.kalyanaLotusKid => 0.955,
        MascotSkin.mittaBodhiBoy => 0.943,
        MascotSkin.in4upSignature => 0.968,
      };

  /// Bán kính ngang vùng má–hàm chịu ảnh hưởng khi mở miệng / chu môi.
  double get jawCheekRx => switch (this) {
        MascotSkin.originLotusBoy => 0.155,
        MascotSkin.waterLotusBoy => 0.145,
        MascotSkin.saraBodhiGirl => 0.185,
        MascotSkin.sunnyBodhiSprout => 0.140,
        MascotSkin.kalyanaLotusKid => 0.190,
        MascotSkin.mittaBodhiBoy => 0.179,
        MascotSkin.in4upSignature => 0.188,
      };

  /// Bề rộng miếng vá mờ chuẩn hóa để phủ trọn khóe cười gốc khi mở khẩu hình.
  double get patchWidthRatio => switch (this) {
        MascotSkin.originLotusBoy => 0.172,
        MascotSkin.waterLotusBoy => 0.172,
        MascotSkin.saraBodhiGirl => 0.220,
        MascotSkin.sunnyBodhiSprout => 0.160,
        MascotSkin.kalyanaLotusKid => 0.215,
        MascotSkin.mittaBodhiBoy => 0.232,
        MascotSkin.in4upSignature => 0.228,
      };

  /// Hệ số co giãn bề ngang khoang miệng 7 kênh theo tỷ lệ khuôn mặt từng mẫu.
  double get mouthWidthScale => switch (this) {
        MascotSkin.originLotusBoy => 1.00,
        MascotSkin.waterLotusBoy => 1.00,
        MascotSkin.saraBodhiGirl => 1.16,
        MascotSkin.sunnyBodhiSprout => 0.90,
        MascotSkin.kalyanaLotusKid => 1.14,
        MascotSkin.mittaBodhiBoy => 1.14,
        MascotSkin.in4upSignature => 1.14,
      };

  /// Phối màu da ấm (Pixar/hồng đào) hay sứ xanh ngọc tĩnh tại.
  bool get isWarmPalette => switch (this) {
        MascotSkin.originLotusBoy || MascotSkin.waterLotusBoy => false,
        MascotSkin.saraBodhiGirl ||
        MascotSkin.sunnyBodhiSprout ||
        MascotSkin.kalyanaLotusKid ||
        MascotSkin.mittaBodhiBoy ||
        MascotSkin.in4upSignature =>
          true,
      };

  /// Màu da phía trên miệng (dùng cho miếng vá mờ khi mở khẩu hình nói).
  Color get skinBridgeTop => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFFA3B8C1),
        MascotSkin.waterLotusBoy => const Color(0xFFB3C0C9),
        MascotSkin.saraBodhiGirl => const Color(0xFFF2AA7E),
        MascotSkin.sunnyBodhiSprout => const Color(0xFFFEDD9B),
        MascotSkin.kalyanaLotusKid => const Color(0xFFF0C2A7),
        MascotSkin.mittaBodhiBoy => const Color(0xFFEE9864),
        MascotSkin.in4upSignature => const Color(0xFFE2CBB1),
      };

  /// Màu da phía dưới miệng (dùng cho miếng vá mờ khi mở khẩu hình nói).
  Color get skinBridgeBottom => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFF6C8698),
        MascotSkin.waterLotusBoy => const Color(0xFF8C9FAC),
        MascotSkin.saraBodhiGirl => const Color(0xFFF1AA7E),
        MascotSkin.sunnyBodhiSprout => const Color(0xFFFCD78F),
        MascotSkin.kalyanaLotusKid => const Color(0xFFE3B290),
        MascotSkin.mittaBodhiBoy => const Color(0xFFE08552),
        MascotSkin.in4upSignature => const Color(0xFFDAC0A5),
      };

  /// Sắc viền đặc trưng ở trạng thái nghỉ.
  Color get idleBorderColor => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFFF4C95D),
        MascotSkin.waterLotusBoy => const Color(0xFF7DD3FC),
        MascotSkin.saraBodhiGirl => const Color(0xFFF4C95D),
        MascotSkin.sunnyBodhiSprout => const Color(0xFF53D6BD),
        MascotSkin.kalyanaLotusKid => const Color(0xFFFDA4AF),
        MascotSkin.mittaBodhiBoy => const Color(0xFFF4C95D),
        MascotSkin.in4upSignature => const Color(0xFF53D6BD),
      };

  /// Màu nền tối chuẩn đo từ góc ảnh 512×512 để nghiêng/nhún đầu 2.5D liền mạch.
  /// Với mẫu tách nền trong suốt (`in4upSignature`) trả về `0x00000000`.
  Color get portraitBgColor => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFF06121B),
        MascotSkin.waterLotusBoy => const Color(0xFF09101B),
        MascotSkin.saraBodhiGirl => const Color(0xFF040A1D),
        MascotSkin.sunnyBodhiSprout => const Color(0xFF050E1D),
        MascotSkin.kalyanaLotusKid => const Color(0xFF080C1D),
        MascotSkin.mittaBodhiBoy => const Color(0xFF02071C),
        MascotSkin.in4upSignature => const Color(0x00000000),
      };

  /// Tọa độ X tâm mắt trái chuẩn hóa (đo pixel trực tiếp trên ảnh 512×512).
  double get eyeLeftCx => switch (this) {
        MascotSkin.originLotusBoy => 0.365,
        MascotSkin.waterLotusBoy => 0.367,
        MascotSkin.saraBodhiGirl => 0.367,
        MascotSkin.sunnyBodhiSprout => 0.350,
        MascotSkin.kalyanaLotusKid => 0.368,
        MascotSkin.mittaBodhiBoy => 0.370,
        MascotSkin.in4upSignature => 0.322,
      };

  /// Tọa độ X tâm mắt phải chuẩn hóa.
  double get eyeRightCx => 1.0 - eyeLeftCx;

  /// Tọa độ Y tâm mắt chuẩn hóa.
  double get eyeCenterY => switch (this) {
        MascotSkin.originLotusBoy => 0.528,
        MascotSkin.waterLotusBoy => 0.498,
        MascotSkin.saraBodhiGirl => 0.533,
        MascotSkin.sunnyBodhiSprout => 0.563,
        MascotSkin.kalyanaLotusKid => 0.589,
        MascotSkin.mittaBodhiBoy => 0.556,
        MascotSkin.in4upSignature => 0.586,
      };

  /// Bề rộng chuẩn hóa của mỗi mắt (dùng cho mí mắt chớp tự nhiên).
  double get eyeWidthRatio => switch (this) {
        MascotSkin.originLotusBoy => 0.172,
        MascotSkin.waterLotusBoy => 0.176,
        MascotSkin.saraBodhiGirl => 0.176,
        MascotSkin.sunnyBodhiSprout => 0.146,
        MascotSkin.kalyanaLotusKid => 0.178,
        MascotSkin.mittaBodhiBoy => 0.178,
        MascotSkin.in4upSignature => 0.168,
      };

  /// Chiều cao chuẩn hóa của mỗi mắt.
  double get eyeHeightRatio => switch (this) {
        MascotSkin.originLotusBoy => 0.139,
        MascotSkin.waterLotusBoy => 0.137,
        MascotSkin.saraBodhiGirl => 0.129,
        MascotSkin.sunnyBodhiSprout => 0.127,
        MascotSkin.kalyanaLotusKid => 0.119,
        MascotSkin.mittaBodhiBoy => 0.126,
        MascotSkin.in4upSignature => 0.176,
      };

  /// Màu mí mắt / da trán chuẩn (dùng khi chớp mắt & bàn tay đồng hành 2.5D).
  Color get eyelidColor => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFFA8BEC7),
        MascotSkin.waterLotusBoy => const Color(0xFFB0BFC6),
        MascotSkin.saraBodhiGirl => const Color(0xFFF0AC81),
        MascotSkin.sunnyBodhiSprout => const Color(0xFFFFE0A1),
        MascotSkin.kalyanaLotusKid => const Color(0xFFE5AF91),
        MascotSkin.mittaBodhiBoy => const Color(0xFFEC8F5B),
        MascotSkin.in4upSignature => const Color(0xFFE5CDB5),
      };

  /// Giải mã từ chuỗi lưu trữ; mọi giá trị lạ/rỗng/null đều về mặc định `originLotusBoy`.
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

  /// Đổi nhanh giữa 2 mẫu gốc (giữ tương thích ngược) hoặc xoay vòng khi ở mẫu mới.
  Future<void> toggleSkin() {
    if (_skin == MascotSkin.originLotusBoy) {
      return setSkin(MascotSkin.waterLotusBoy);
    }
    if (_skin == MascotSkin.waterLotusBoy) {
      return setSkin(MascotSkin.originLotusBoy);
    }
    final nextIndex = (_skin.index + 1) % MascotSkin.values.length;
    return setSkin(MascotSkin.values[nextIndex]);
  }

  /// Xoay vòng tuần tự qua toàn bộ 5 diện mạo linh vật.
  Future<void> cycleAllSkins() {
    final nextIndex = (_skin.index + 1) % MascotSkin.values.length;
    return setSkin(MascotSkin.values[nextIndex]);
  }

  /// Chỉ dùng trong test — đặt lại trạng thái bộ nhớ giữa các case.
  @visibleForTesting
  void debugReset({MascotSkin skin = MascotSkin.originLotusBoy}) {
    _skin = skin;
  }
}

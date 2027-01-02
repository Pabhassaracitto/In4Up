// lib/features/mascot/mascot_skin_preference.dart
//
// Quản lý bộ sưu tập 4 diện mạo chính và 2 phiên bản sen cũ không khung của linh vật Sara & I4U:
//   1. `originLotusBoy` (MẶC ĐỊNH — Sen ngọc–nước dung hợp):
//      cánh sen ngọc–nước, cổ cánh sen gọn (không thân lá).
//   2. `saraBodhiGirl` (06 · Sara Cô bé Bồ Đề — Đời & Đạo giao thoa):
//      cô bạn học Pixar ấm áp đeo tai nghe Hi-Fi kem vàng, cài lá Bồ Đề phát sáng.
//   3. `mittaBodhiBoy` (09A · Mitta — Bạn nam Bồ Đề đeo tai nghe có mic):
//      bạn nam hoodie trắng, tai nghe kem vàng CÓ MIC CẦN, lá Bồ Đề vàng.
//   4. `in4upSignature` (09B · In4Up Không Nền — Biểu tượng đặc trưng In4Up):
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
import 'mascot_conversation_view.dart';

const String kMascotSkinPrefKey = 'mascot_skin_v1';
const String kMascotPortraitFramePrefKey = 'mascot_portrait_frame_v1';

/// Illustrative crop of human portraits, independent of mascot forms.
enum MascotPortraitFrame { head, neck, bust }

/// Diện mạo I4U / Sara, gồm bốn mẫu chính và hai phiên bản sen cũ.
enum MascotSkin {
  /// Sen ngọc–nước dung hợp bản chọn ban đầu, không thân lá bổ sung.
  originLotusBoy,

  /// Phiên bản Đời & Đạo giao thoa (06): cô bạn học đeo tai nghe cài lá Bồ Đề vàng.
  saraBodhiGirl,

  /// Phiên bản bạn nam Bồ Đề (09A · Mitta): hoodie trắng, tai nghe có mic cần.
  mittaBodhiBoy,

  /// Phiên bản biểu tượng đặc trưng In4Up (09B · In4Up Cutout):
  /// búp mũi tên Bồ Đề ngọc–vàng, 4 chấm ngọc & tai nghe kính biển sâu.
  in4upSignature,

  /// Bản ngọc trước dung hợp. ID mới không thay đổi ý nghĩa ID đã lưu cũ.
  legacyLotusJade,

  /// Bản nước trước dung hợp, chọn chủ động từ bộ chọn phiên bản.
  legacyLotusWater,

  // Preview portraits use experimental, not device-validated facial rigs.
  tutorMinhAnh,
  tutorBaoChau,
  tutorBaoNam,
  tutorMinhTriet,
  tutorLinhDan,
  tutorNhaUyen,
  tutorKhoiNguyen,
  tutorTuTam,
  tutorNhanBan,
  tutorHienTriet,
  aquaSpirit,
  songbird,
  fishHead;

  /// Mã lưu bền trong Hive `settings`.
  String get id => switch (this) {
        MascotSkin.originLotusBoy => 'origin_lotus_boy',
        MascotSkin.saraBodhiGirl => 'sara_bodhi_girl',
        MascotSkin.mittaBodhiBoy => 'mitta_bodhi_boy',
        MascotSkin.in4upSignature => 'in4up_signature',
        MascotSkin.legacyLotusJade => 'lotus_legacy_jade_v1',
        MascotSkin.legacyLotusWater => 'lotus_legacy_water_v1',
        MascotSkin.tutorMinhAnh => 'preview_15_v1',
        MascotSkin.tutorBaoChau => 'preview_23_v1',
        MascotSkin.tutorBaoNam => 'preview_16_v1',
        MascotSkin.tutorMinhTriet => 'preview_17_v1',
        MascotSkin.tutorLinhDan => 'preview_18_v1',
        MascotSkin.tutorNhaUyen => 'preview_19_v1',
        MascotSkin.tutorKhoiNguyen => 'preview_20_v1',
        MascotSkin.tutorTuTam => 'preview_21_v1',
        MascotSkin.tutorNhanBan => 'preview_22_v1',
        MascotSkin.tutorHienTriet => 'preview_24_v1',
        MascotSkin.aquaSpirit => 'preview_11_v1',
        MascotSkin.songbird => 'preview_14_v1',
        MascotSkin.fishHead => 'preview_fish_head_v1',
      };

  /// Đường dẫn ảnh Retina 512×512 WebP tách nền trong suốt (`assets/icons/`).
  String get assetPath => switch (this) {
        MascotSkin.originLotusBoy =>
          'assets/icons/mascot_lotus_boy_origin.webp',
        MascotSkin.saraBodhiGirl => 'assets/icons/mascot_sara_bodhi_girl.webp',
        MascotSkin.mittaBodhiBoy =>
          'assets/icons/mascot_bodhi_boy_headset.webp',
        MascotSkin.in4upSignature => 'assets/icons/mascot_in4up_fish.webp',
        MascotSkin.legacyLotusJade => 'assets/icons/mascot_lotus_legacy_jade.webp',
        MascotSkin.legacyLotusWater => 'assets/icons/mascot_lotus_legacy_water.webp',
        MascotSkin.tutorMinhAnh => 'assets/icons/mascot_preview_15.webp',
        MascotSkin.tutorBaoChau => 'assets/icons/mascot_preview_23.webp',
        MascotSkin.tutorBaoNam => 'assets/icons/mascot_preview_16.webp',
        MascotSkin.tutorMinhTriet => 'assets/icons/mascot_preview_17.webp',
        MascotSkin.tutorLinhDan => 'assets/icons/mascot_preview_18.webp',
        MascotSkin.tutorNhaUyen => 'assets/icons/mascot_preview_19.webp',
        MascotSkin.tutorKhoiNguyen => 'assets/icons/mascot_preview_20.webp',
        MascotSkin.tutorTuTam => 'assets/icons/mascot_preview_21.webp',
        MascotSkin.tutorNhanBan => 'assets/icons/mascot_preview_22.webp',
        MascotSkin.tutorHienTriet => 'assets/icons/mascot_preview_24.webp',
        MascotSkin.aquaSpirit => 'assets/icons/mascot_preview_11.webp',
        MascotSkin.songbird => 'assets/icons/mascot_preview_14.webp',
        MascotSkin.fishHead => 'assets/icons/mascot_preview_fish_head.webp',
      };

  /// Tên hiển thị gốc tiếng Việt (dịch tự động qua `context.uiText` / pack 8 locale).
  String get titleVi => switch (this) {
        MascotSkin.originLotusBoy => 'Sen ngọc–nước',
        MascotSkin.saraBodhiGirl => 'Sara Bồ Đề',
        MascotSkin.mittaBodhiBoy => 'Mitta Bồ Đề',
        MascotSkin.in4upSignature => 'In4Up Không Nền',
        MascotSkin.legacyLotusJade => 'Sen ngọc cũ',
        MascotSkin.legacyLotusWater => 'Sen nước cũ',
        MascotSkin.tutorMinhAnh => 'Minh Anh',
        MascotSkin.tutorBaoChau => 'Bảo Châu',
        MascotSkin.tutorBaoNam => 'Bảo Nam',
        MascotSkin.tutorMinhTriet => 'Minh Triết',
        MascotSkin.tutorLinhDan => 'Linh Đan',
        MascotSkin.tutorNhaUyen => 'Nhã Uyên',
        MascotSkin.tutorKhoiNguyen => 'Khôi Nguyên',
        MascotSkin.tutorTuTam => 'Cô Từ Tâm',
        MascotSkin.tutorNhanBan => 'AI Nhân Bản',
        MascotSkin.tutorHienTriet => 'GS Hiền Triết',
        MascotSkin.aquaSpirit => 'Giọt Nước',
        MascotSkin.songbird => 'Chim Sẻ',
        MascotSkin.fishHead => 'In4Up · đầu chính diện',
      };

  /// Nhãn huy hiệu ngắn gọn trong thẻ chọn diện mạo.
  String get badgeVi => switch (this) {
        MascotSkin.originLotusBoy => 'Mặc định',
        MascotSkin.saraBodhiGirl => 'Đời & Đạo',
        MascotSkin.mittaBodhiBoy => 'Trò chuyện',
        MascotSkin.in4upSignature => 'Không nền',
        MascotSkin.legacyLotusJade => 'Phiên bản cũ',
        MascotSkin.legacyLotusWater => 'Phiên bản cũ',
        MascotSkin.tutorMinhAnh => 'Thử nghiệm',
        MascotSkin.tutorBaoChau => 'Thử nghiệm',
        MascotSkin.tutorBaoNam => 'Thử nghiệm',
        MascotSkin.tutorMinhTriet => 'Thử nghiệm',
        MascotSkin.tutorLinhDan => 'Thử nghiệm',
        MascotSkin.tutorNhaUyen => 'Thử nghiệm',
        MascotSkin.tutorKhoiNguyen => 'Thử nghiệm',
        MascotSkin.tutorTuTam => 'Thử nghiệm',
        MascotSkin.tutorNhanBan => 'Thử nghiệm',
        MascotSkin.tutorHienTriet => 'Thử nghiệm',
        MascotSkin.aquaSpirit => 'Thử nghiệm',
        MascotSkin.songbird => 'Thử nghiệm',
        MascotSkin.fishHead => 'Thử nghiệm',
      };

  /// Mô tả ngắn gốc tiếng Việt (dịch qua `context.uiText` / pack 8 locale).
  String get subtitleVi => switch (this) {
        MascotSkin.originLotusBoy =>
          'Nguyên mẫu mặc định · cánh sen xanh ngọc & trắng ngà',
        MascotSkin.saraBodhiGirl =>
          'Bạn học tai nghe Hi-Fi ấm áp cài lá Bồ Đề vàng',
        MascotSkin.mittaBodhiBoy =>
          'Bạn nam hoodie trắng · tai nghe có mic cần & lá Bồ Đề vàng',
        MascotSkin.in4upSignature =>
          'Gọn thoáng không che chữ · búp mũi tên Bồ Đề ngọc vàng & tai nghe kính',
        MascotSkin.legacyLotusJade => 'Bản ngọc trước dung hợp',
        MascotSkin.legacyLotusWater => 'Bản nước trước dung hợp',
        MascotSkin.tutorMinhAnh => 'Chuyển động thử nghiệm · cần kiểm tra',
        MascotSkin.tutorBaoChau => 'Chuyển động thử nghiệm · cần kiểm tra',
        MascotSkin.tutorBaoNam => 'Chuyển động thử nghiệm · cần kiểm tra',
        MascotSkin.tutorMinhTriet => 'Chuyển động thử nghiệm · cần kiểm tra',
        MascotSkin.tutorLinhDan => 'Chuyển động thử nghiệm · cần kiểm tra',
        MascotSkin.tutorNhaUyen => 'Chuyển động thử nghiệm · cần kiểm tra',
        MascotSkin.tutorKhoiNguyen => 'Chuyển động thử nghiệm · cần kiểm tra',
        MascotSkin.tutorTuTam => 'Chuyển động thử nghiệm · cần kiểm tra',
        MascotSkin.tutorNhanBan => 'Chuyển động thử nghiệm · cần kiểm tra',
        MascotSkin.tutorHienTriet => 'Chuyển động thử nghiệm · cần kiểm tra',
        MascotSkin.aquaSpirit => 'Chuyển động thử nghiệm · cần kiểm tra',
        MascotSkin.songbird => 'Chuyển động thử nghiệm · cần kiểm tra',
        MascotSkin.fishHead => 'Chuyển động thử nghiệm · cần kiểm tra',
      };

  /// Tất cả diện mạo chính thức đều đã tách nền alpha trong suốt 100%.
  bool get hasTransparentCutout => true;

  /// Concepts with preview UVs use an experimental, not device-validated rig.
  bool get isConceptPreview => index >= MascotSkin.tutorMinhAnh.index;
  bool get hasExperimentalRig => isConceptPreview;
  bool get isStaticPreview => isConceptPreview && !hasExperimentalRig;

  /// Earlier lotus versions and preview concepts are not released by default.
  bool get isBetaAppearance => isConceptPreview ||
      this == MascotSkin.legacyLotusJade || this == MascotSkin.legacyLotusWater;

  static MascotSkin forBuild(MascotSkin skin,
      {bool enableBeta = kMascotFaceToFaceBeta}) =>
      !enableBeta && skin.isBetaAppearance ? MascotSkin.originLotusBoy : skin;

  bool get isHumanPortrait => this == MascotSkin.saraBodhiGirl ||
      this == MascotSkin.mittaBodhiBoy ||
      (index >= MascotSkin.tutorMinhAnh.index && index <= MascotSkin.tutorHienTriet.index);

  static Iterable<MascotSkin> get calibratedValues =>
      values.where((skin) => !skin.isConceptPreview);

  /// Tọa độ X chuẩn hóa (0..1) khóe trong môi trái.
  double get mouthLeftX => switch (this) {
        MascotSkin.originLotusBoy => 0.4375,
        MascotSkin.saraBodhiGirl => 0.426,
        MascotSkin.mittaBodhiBoy => 0.437,
        MascotSkin.in4upSignature => 0.44375,
        MascotSkin.legacyLotusJade => 0.428,
        MascotSkin.legacyLotusWater => 0.440,
        MascotSkin.tutorMinhAnh => 0.431,
        MascotSkin.tutorBaoChau => 0.429,
        MascotSkin.tutorBaoNam => 0.432,
        MascotSkin.tutorMinhTriet => 0.428,
        MascotSkin.tutorLinhDan => 0.431,
        MascotSkin.tutorNhaUyen => 0.436,
        MascotSkin.tutorKhoiNguyen => 0.420,
        MascotSkin.tutorTuTam => 0.430,
        MascotSkin.tutorNhanBan => 0.424,
        MascotSkin.tutorHienTriet => 0.406,
        MascotSkin.aquaSpirit => 0.425,
        MascotSkin.songbird => 0.455,
        MascotSkin.fishHead => 0.398,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Tọa độ X chuẩn hóa (0..1) khóe trong môi phải.
  double get mouthRightX => switch (this) {
        MascotSkin.originLotusBoy => 0.5625,
        MascotSkin.saraBodhiGirl => 0.58,
        MascotSkin.mittaBodhiBoy => 0.594,
        MascotSkin.in4upSignature => 0.55625,
        MascotSkin.legacyLotusJade => 0.574,
        MascotSkin.legacyLotusWater => 0.564,
        MascotSkin.tutorMinhAnh => 0.567,
        MascotSkin.tutorBaoChau => 0.565,
        MascotSkin.tutorBaoNam => 0.568,
        MascotSkin.tutorMinhTriet => 0.564,
        MascotSkin.tutorLinhDan => 0.567,
        MascotSkin.tutorNhaUyen => 0.572,
        MascotSkin.tutorKhoiNguyen => 0.580,
        MascotSkin.tutorTuTam => 0.566,
        MascotSkin.tutorNhanBan => 0.576,
        MascotSkin.tutorHienTriet => 0.594,
        MascotSkin.aquaSpirit => 0.575,
        MascotSkin.songbird => 0.545,
        MascotSkin.fishHead => 0.605,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Tọa độ X tâm khe miệng chuẩn hóa.
  double get mouthCenterX => (mouthLeftX + mouthRightX) * 0.5;

  /// Bề rộng thực tế chuẩn hóa của khe miệng trên chân dung 3D.
  double get realMouthWidthRatio => mouthRightX - mouthLeftX;

  /// Tọa độ Y chuẩn hóa (0..1) của tâm khe miệng trên khung 512×512.
  double get mouthCenterY => switch (this) {
        MascotSkin.originLotusBoy => 0.703125,
        MascotSkin.saraBodhiGirl => 0.584,
        MascotSkin.mittaBodhiBoy => 0.584,
        MascotSkin.in4upSignature => 0.596,
        MascotSkin.legacyLotusJade => 0.6795,
        MascotSkin.legacyLotusWater => 0.6289,
        MascotSkin.tutorMinhAnh => 0.5293,
        MascotSkin.tutorBaoChau => 0.5156,
        MascotSkin.tutorBaoNam => 0.4316,
        MascotSkin.tutorMinhTriet => 0.4824,
        MascotSkin.tutorLinhDan => 0.5938,
        MascotSkin.tutorNhaUyen => 0.5781,
        MascotSkin.tutorKhoiNguyen => 0.5430,
        MascotSkin.tutorTuTam => 0.5020,
        MascotSkin.tutorNhanBan => 0.5859,
        MascotSkin.tutorHienTriet => 0.5664,
        MascotSkin.aquaSpirit => 0.7227,
        MascotSkin.songbird => 0.5723,
        MascotSkin.fishHead => 0.762,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Độ cong nhếch lên của hai khóe cười so với tâm môi trên ảnh 512×512.
  double get mouthCornerLiftY => switch (this) {
        MascotSkin.originLotusBoy => 0.016,
        MascotSkin.saraBodhiGirl => 0.012,
        MascotSkin.mittaBodhiBoy => 0.019,
        MascotSkin.in4upSignature => 0.0176,
        MascotSkin.legacyLotusJade => 0.0190,
        MascotSkin.legacyLotusWater => 0.0145,
        MascotSkin.tutorMinhAnh => 0.0127,
        MascotSkin.tutorBaoChau => 0.0146,
        MascotSkin.tutorBaoNam => 0.0145,
        MascotSkin.tutorMinhTriet => 0.0127,
        MascotSkin.tutorLinhDan => 0.0156,
        MascotSkin.tutorNhaUyen => 0.0117,
        MascotSkin.tutorKhoiNguyen => 0.0145,
        MascotSkin.tutorTuTam => 0.0107,
        MascotSkin.tutorNhanBan => 0.0135,
        MascotSkin.tutorHienTriet => 0.0155,
        MascotSkin.aquaSpirit => 0.0215,
        MascotSkin.songbird => 0.0185,
        MascotSkin.fishHead => 0.033,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Tọa độ Y khóa chân mũi / gò má trên (lưới không biến dạng phía trên mốc này).
  double get noseLockY => switch (this) {
        MascotSkin.originLotusBoy => 0.646,
        MascotSkin.saraBodhiGirl => 0.527,
        MascotSkin.mittaBodhiBoy => 0.525,
        MascotSkin.in4upSignature => 0.548,
        MascotSkin.legacyLotusJade => 0.585,
        MascotSkin.legacyLotusWater => 0.545,
        MascotSkin.tutorMinhAnh => 0.468386,
        MascotSkin.tutorBaoChau => 0.457992,
        MascotSkin.tutorBaoNam => 0.377032,
        MascotSkin.tutorMinhTriet => 0.424488,
        MascotSkin.tutorLinhDan => 0.539916,
        MascotSkin.tutorNhaUyen => 0.511182,
        MascotSkin.tutorKhoiNguyen => 0.481060,
        MascotSkin.tutorTuTam => 0.440440,
        MascotSkin.tutorNhanBan => 0.525138,
        MascotSkin.tutorHienTriet => 0.500128,
        MascotSkin.aquaSpirit => 0.664674,
        MascotSkin.songbird => 0.536466,
        MascotSkin.fishHead => 0.680,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Tọa độ Y đáy cằm 3D thực tế trên ảnh 512×512 (hạ xuống tự nhiên theo jawOpen).
  double get chinBottomY => switch (this) {
        MascotSkin.originLotusBoy => 0.835,
        MascotSkin.saraBodhiGirl => 0.684,
        MascotSkin.mittaBodhiBoy => 0.686,
        MascotSkin.in4upSignature => 0.696,
        MascotSkin.legacyLotusJade => 0.846,
        MascotSkin.legacyLotusWater => 0.772,
        MascotSkin.tutorMinhAnh => 0.631,
        MascotSkin.tutorBaoChau => 0.613,
        MascotSkin.tutorBaoNam => 0.518,
        MascotSkin.tutorMinhTriet => 0.588,
        MascotSkin.tutorLinhDan => 0.689,
        MascotSkin.tutorNhaUyen => 0.682,
        MascotSkin.tutorKhoiNguyen => 0.666,
        MascotSkin.tutorTuTam => 0.600,
        MascotSkin.tutorNhanBan => 0.697,
        MascotSkin.tutorHienTriet => 0.695,
        MascotSkin.aquaSpirit => 0.865,
        MascotSkin.songbird => 0.618,
        MascotSkin.fishHead => 0.900,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Biên dưới khóa lưới dưới cằm.
  double get jawBottomLockY => switch (this) {
        MascotSkin.originLotusBoy => 0.875,
        MascotSkin.saraBodhiGirl => 0.728,
        MascotSkin.mittaBodhiBoy => 0.735,
        MascotSkin.in4upSignature => 0.75,
        MascotSkin.legacyLotusJade => 0.885,
        MascotSkin.legacyLotusWater => 0.806,
        MascotSkin.tutorMinhAnh => 0.679,
        MascotSkin.tutorBaoChau => 0.661,
        MascotSkin.tutorBaoNam => 0.566,
        MascotSkin.tutorMinhTriet => 0.636,
        MascotSkin.tutorLinhDan => 0.737,
        MascotSkin.tutorNhaUyen => 0.730,
        MascotSkin.tutorKhoiNguyen => 0.720,
        MascotSkin.tutorTuTam => 0.648,
        MascotSkin.tutorNhanBan => 0.750,
        MascotSkin.tutorHienTriet => 0.748,
        MascotSkin.aquaSpirit => 0.920,
        MascotSkin.songbird => 0.665,
        MascotSkin.fishHead => 0.940,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Bán kính ngang vùng cằm chịu ảnh hưởng khi hạ hàm (tắt về 0 trước tóc/tai nghe).
  double get jawCheekRx => switch (this) {
        MascotSkin.originLotusBoy => 0.175,
        MascotSkin.saraBodhiGirl => 0.162,
        MascotSkin.mittaBodhiBoy => 0.156,
        MascotSkin.in4upSignature => 0.15,
        MascotSkin.legacyLotusJade => 0.145,
        MascotSkin.legacyLotusWater => 0.140,
        MascotSkin.tutorMinhAnh => 0.128,
        MascotSkin.tutorBaoChau => 0.125,
        MascotSkin.tutorBaoNam => 0.122,
        MascotSkin.tutorMinhTriet => 0.125,
        MascotSkin.tutorLinhDan => 0.126,
        MascotSkin.tutorNhaUyen => 0.124,
        MascotSkin.tutorKhoiNguyen => 0.132,
        MascotSkin.tutorTuTam => 0.124,
        MascotSkin.tutorNhanBan => 0.130,
        MascotSkin.tutorHienTriet => 0.142,
        MascotSkin.aquaSpirit => 0.142,
        MascotSkin.songbird => 0.115,
        MascotSkin.fishHead => 0.180,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Bề rộng miếng vá mờ chuẩn hóa (fallback khi ảnh chưa giải mã xong).
  double get patchWidthRatio => switch (this) {
        MascotSkin.originLotusBoy => 0.18,
        MascotSkin.saraBodhiGirl => 0.19,
        MascotSkin.mittaBodhiBoy => 0.195,
        MascotSkin.in4upSignature => 0.175,
        MascotSkin.legacyLotusJade => 0.172,
        MascotSkin.legacyLotusWater => 0.172,
        MascotSkin.tutorMinhAnh => 0.18,
        MascotSkin.tutorBaoChau => 0.18,
        MascotSkin.tutorBaoNam => 0.18,
        MascotSkin.tutorMinhTriet => 0.18,
        MascotSkin.tutorLinhDan => 0.18,
        MascotSkin.tutorNhaUyen => 0.18,
        MascotSkin.tutorKhoiNguyen => 0.18,
        MascotSkin.tutorTuTam => 0.18,
        MascotSkin.tutorNhanBan => 0.18,
        MascotSkin.tutorHienTriet => 0.18,
        MascotSkin.aquaSpirit => 0.18,
        MascotSkin.songbird => 0.18,
        MascotSkin.fishHead => 0.22,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Hệ số co giãn bề ngang khoang miệng 7 kênh theo tỷ lệ khuôn mặt từng mẫu.
  double get mouthWidthScale => switch (this) {
        MascotSkin.originLotusBoy => 1.0,
        MascotSkin.saraBodhiGirl => 1.12,
        MascotSkin.mittaBodhiBoy => 1.12,
        MascotSkin.in4upSignature => 1.0,
        MascotSkin.legacyLotusJade => 1.00,
        MascotSkin.legacyLotusWater => 1.00,
        MascotSkin.tutorMinhAnh => 1.0,
        MascotSkin.tutorBaoChau => 1.0,
        MascotSkin.tutorBaoNam => 1.0,
        MascotSkin.tutorMinhTriet => 1.0,
        MascotSkin.tutorLinhDan => 1.0,
        MascotSkin.tutorNhaUyen => 1.0,
        MascotSkin.tutorKhoiNguyen => 1.0,
        MascotSkin.tutorTuTam => 1.0,
        MascotSkin.tutorNhanBan => 1.0,
        MascotSkin.tutorHienTriet => 1.0,
        MascotSkin.aquaSpirit => 1.0,
        MascotSkin.songbird => 1.0,
        MascotSkin.fishHead => 1.0,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Phối màu da ấm (Pixar/hồng đào) hay sứ xanh ngọc tĩnh tại.
  bool get isWarmPalette => switch (this) {
        MascotSkin.originLotusBoy ||
        MascotSkin.legacyLotusJade ||
        MascotSkin.legacyLotusWater ||
        MascotSkin.aquaSpirit => false,
        MascotSkin.saraBodhiGirl ||
        MascotSkin.mittaBodhiBoy ||
        MascotSkin.in4upSignature => true,
        _ => true,
      };

  /// Màu da phía trên miệng / bầu mí trên sáng.
  Color get skinBridgeTop => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFFF6EEEA),
        MascotSkin.saraBodhiGirl => const Color(0xFFF6BA94),
        MascotSkin.mittaBodhiBoy => const Color(0xFFF4A476),
        MascotSkin.in4upSignature => const Color(0xFFECDBC3),
        MascotSkin.legacyLotusJade => const Color(0xFFB5CAD2),
        MascotSkin.legacyLotusWater => const Color(0xFFB6C5CD),
        MascotSkin.tutorMinhAnh => const Color(0xFFEBAE8E),
        MascotSkin.tutorBaoChau => const Color(0xFFE8AF90),
        MascotSkin.tutorBaoNam => const Color(0xFFF6C29A),
        MascotSkin.tutorMinhTriet => const Color(0xFFECBA98),
        MascotSkin.tutorLinhDan => const Color(0xFFF0B69C),
        MascotSkin.tutorNhaUyen => const Color(0xFFE9AF8C),
        MascotSkin.tutorKhoiNguyen => const Color(0xFFDE976D),
        MascotSkin.tutorTuTam => const Color(0xFFEAB08F),
        MascotSkin.tutorNhanBan => const Color(0xFFE6A77A),
        MascotSkin.tutorHienTriet => const Color(0xFFCEA076),
        MascotSkin.aquaSpirit => const Color(0xFFE4DEC9),
        MascotSkin.songbird => const Color(0xFFE6D0AE),
        MascotSkin.fishHead => const Color(0xFFECD8BD),
        _ => const Color(0xFF53D6BD),
      };

  /// Màu da phía dưới miệng / viền hốc mắt trầm nhẹ 3D.
  Color get skinBridgeBottom => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFFD6CEC7),
        MascotSkin.saraBodhiGirl => const Color(0xFFDF986E),
        MascotSkin.mittaBodhiBoy => const Color(0xFFD68052),
        MascotSkin.in4upSignature => const Color(0xFFD4BEA4),
        MascotSkin.legacyLotusJade => const Color(0xFF8AA3B0),
        MascotSkin.legacyLotusWater => const Color(0xFF8E9FA9),
        MascotSkin.tutorMinhAnh => const Color(0xFFCC977C),
        MascotSkin.tutorBaoChau => const Color(0xFFCA987D),
        MascotSkin.tutorBaoNam => const Color(0xFFD6A986),
        MascotSkin.tutorMinhTriet => const Color(0xFFCDA284),
        MascotSkin.tutorLinhDan => const Color(0xFFD19E88),
        MascotSkin.tutorNhaUyen => const Color(0xFFCB987A),
        MascotSkin.tutorKhoiNguyen => const Color(0xFFC1835F),
        MascotSkin.tutorTuTam => const Color(0xFFCC997C),
        MascotSkin.tutorNhanBan => const Color(0xFFC8916A),
        MascotSkin.tutorHienTriet => const Color(0xFFB38B67),
        MascotSkin.aquaSpirit => const Color(0xFFC6C1AF),
        MascotSkin.songbird => const Color(0xFFC8B597),
        MascotSkin.fishHead => const Color(0xFFE2BDA2),
        _ => const Color(0xFF53D6BD),
      };

  /// Sắc điểm nhấn đặc trưng của từng diện mạo.
  Color get idleBorderColor => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFFF4C95D),
        MascotSkin.saraBodhiGirl => const Color(0xFFF4C95D),
        MascotSkin.mittaBodhiBoy => const Color(0xFFF4C95D),
        MascotSkin.in4upSignature => const Color(0xFF53D6BD),
        MascotSkin.legacyLotusJade => const Color(0xFFF4C95D),
        MascotSkin.legacyLotusWater => const Color(0xFF7DD3FC),
        _ => const Color(0xFF53D6BD),
      };

  /// Toàn bộ diện mạo đều tách nền alpha trong suốt nên trả về `0x00000000`.
  Color get portraitBgColor => const Color(0x00000000);

  /// Tọa độ X tâm mắt trái chuẩn hóa (đã hiệu chuẩn trực tiếp theo tròng mắt thật).
  double get eyeLeftCx => switch (this) {
        MascotSkin.originLotusBoy => 0.378,
        MascotSkin.saraBodhiGirl => 0.405,
        MascotSkin.mittaBodhiBoy => 0.414,
        MascotSkin.in4upSignature => 0.4,
        MascotSkin.legacyLotusJade => 0.355,
        MascotSkin.legacyLotusWater => 0.368,
        MascotSkin.tutorMinhAnh => 0.397,
        MascotSkin.tutorBaoChau => 0.402,
        MascotSkin.tutorBaoNam => 0.422,
        MascotSkin.tutorMinhTriet => 0.412,
        MascotSkin.tutorLinhDan => 0.400,
        MascotSkin.tutorNhaUyen => 0.394,
        MascotSkin.tutorKhoiNguyen => 0.414,
        MascotSkin.tutorTuTam => 0.398,
        MascotSkin.tutorNhanBan => 0.408,
        MascotSkin.tutorHienTriet => 0.413,
        MascotSkin.aquaSpirit => 0.363,
        MascotSkin.songbird => 0.368,
        MascotSkin.fishHead => 0.340,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Tọa độ X tâm mắt phải chuẩn hóa.
  double get eyeRightCx => 1.0 - eyeLeftCx;

  /// Tọa độ Y tâm hốc mắt chuẩn hóa (nằm dưới chân mày để khi chớp không chạm mày).
  double get eyeCenterY => switch (this) {
        MascotSkin.originLotusBoy => 0.565,
        MascotSkin.saraBodhiGirl => 0.439,
        MascotSkin.mittaBodhiBoy => 0.439,
        MascotSkin.in4upSignature => 0.489,
        MascotSkin.legacyLotusJade => 0.526,
        MascotSkin.legacyLotusWater => 0.496,
        MascotSkin.tutorMinhAnh => 0.369,
        MascotSkin.tutorBaoChau => 0.364,
        MascotSkin.tutorBaoNam => 0.288,
        MascotSkin.tutorMinhTriet => 0.330,
        MascotSkin.tutorLinhDan => 0.452,
        MascotSkin.tutorNhaUyen => 0.402,
        MascotSkin.tutorKhoiNguyen => 0.380,
        MascotSkin.tutorTuTam => 0.340,
        MascotSkin.tutorNhanBan => 0.426,
        MascotSkin.tutorHienTriet => 0.392,
        MascotSkin.aquaSpirit => 0.570,
        MascotSkin.songbird => 0.478,
        MascotSkin.fishHead => 0.558,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Bề rộng chuẩn hóa của mỗi hốc mắt.
  double get eyeWidthRatio => switch (this) {
        MascotSkin.originLotusBoy => 0.14,
        MascotSkin.saraBodhiGirl => 0.125,
        MascotSkin.mittaBodhiBoy => 0.12,
        MascotSkin.in4upSignature => 0.14,
        MascotSkin.legacyLotusJade => 0.168,
        MascotSkin.legacyLotusWater => 0.148,
        MascotSkin.tutorMinhAnh => 0.106,
        MascotSkin.tutorBaoChau => 0.102,
        MascotSkin.tutorBaoNam => 0.090,
        MascotSkin.tutorMinhTriet => 0.084,
        MascotSkin.tutorLinhDan => 0.114,
        MascotSkin.tutorNhaUyen => 0.102,
        MascotSkin.tutorKhoiNguyen => 0.100,
        MascotSkin.tutorTuTam => 0.098,
        MascotSkin.tutorNhanBan => 0.102,
        MascotSkin.tutorHienTriet => 0.086,
        MascotSkin.aquaSpirit => 0.152,
        MascotSkin.songbird => 0.146,
        MascotSkin.fishHead => 0.190,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Chiều cao chuẩn hóa của mỗi hốc mắt.
  double get eyeHeightRatio => switch (this) {
        MascotSkin.originLotusBoy => 0.125,
        MascotSkin.saraBodhiGirl => 0.1,
        MascotSkin.mittaBodhiBoy => 0.1,
        MascotSkin.in4upSignature => 0.14,
        MascotSkin.legacyLotusJade => 0.136,
        MascotSkin.legacyLotusWater => 0.124,
        MascotSkin.tutorMinhAnh => 0.070,
        MascotSkin.tutorBaoChau => 0.062,
        MascotSkin.tutorBaoNam => 0.054,
        MascotSkin.tutorMinhTriet => 0.060,
        MascotSkin.tutorLinhDan => 0.082,
        MascotSkin.tutorNhaUyen => 0.068,
        MascotSkin.tutorKhoiNguyen => 0.060,
        MascotSkin.tutorTuTam => 0.058,
        MascotSkin.tutorNhanBan => 0.060,
        MascotSkin.tutorHienTriet => 0.056,
        MascotSkin.aquaSpirit => 0.138,
        MascotSkin.songbird => 0.132,
        MascotSkin.fishHead => 0.190,
        _ => throw UnsupportedError('Static preview has no calibrated facial geometry'),
      };

  /// Màu da mí mắt chuẩn lấy mẫu từ sống mũi / bầu mắt thực tế từng nhân vật.
  Color get eyelidColor => switch (this) {
        MascotSkin.originLotusBoy => const Color(0xFFE6DED7),
        MascotSkin.saraBodhiGirl => const Color(0xFFF4B28C),
        MascotSkin.mittaBodhiBoy => const Color(0xFFF09969),
        MascotSkin.in4upSignature => const Color(0xFFEBD9BF),
        MascotSkin.legacyLotusJade => const Color(0xFFAFC4CC),
        MascotSkin.legacyLotusWater => const Color(0xFFADBDC4),
        MascotSkin.tutorMinhAnh => const Color(0xFFEBAE8E),
        MascotSkin.tutorBaoChau => const Color(0xFFE8AF90),
        MascotSkin.tutorBaoNam => const Color(0xFFF6C29A),
        MascotSkin.tutorMinhTriet => const Color(0xFFECBA98),
        MascotSkin.tutorLinhDan => const Color(0xFFF0B69C),
        MascotSkin.tutorNhaUyen => const Color(0xFFE9AF8C),
        MascotSkin.tutorKhoiNguyen => const Color(0xFFDE976D),
        MascotSkin.tutorTuTam => const Color(0xFFEAB08F),
        MascotSkin.tutorNhanBan => const Color(0xFFE6A77A),
        MascotSkin.tutorHienTriet => const Color(0xFFCEA076),
        MascotSkin.aquaSpirit => const Color(0xFFE4DEC9),
        MascotSkin.songbird => const Color(0xFFE6D0AE),
        MascotSkin.fishHead => const Color(0xFFECD8BD),
        _ => const Color(0xFF53D6BD),
      };

  /// Full static portrait remains useful in thumbnails / reading-visual OFF.
  /// The animated renderer uses a separate body UV texture for the fish.
  String get portraitAssetPath => this == MascotSkin.in4upSignature
      ? 'assets/icons/mascot_in4up_fish_body.webp'
      : assetPath;

  String? get tailAssetPath => this == MascotSkin.in4upSignature
      ? 'assets/icons/mascot_in4up_fish_tail.webp'
      : null;

  /// Giải mã từ chuỗi lưu trữ; giá trị lạ/đã gỡ/rỗng
  /// đều rơi an toàn về mặc định `originLotusBoy`.
  static MascotSkin fromId(String? raw) {
    // Preserve the water-lotus choice made in 1.40.0; the matching old
    // portrait remains available as a legacy variant in the beta picker.
    if (raw == 'water_lotus_boy') return MascotSkin.legacyLotusWater;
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
  MascotPortraitFrame _frame = MascotPortraitFrame.bust;
  MascotPortraitFrame get frame => _frame;

  Future<void> setFrame(MascotPortraitFrame value) async {
    if (_frame != value) {
      _frame = value;
      notifyListeners();
    }
    try {
      if (Hive.isBoxOpen('settings')) {
        await StorageService().saveSetting(kMascotPortraitFramePrefKey, value.name);
      }
    } catch (_) {}
  }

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
        next = MascotSkin.forBuild(MascotSkin.fromId(raw));
        final frameName = StorageService().getSetting<String>(
          kMascotPortraitFramePrefKey, defaultValue: MascotPortraitFrame.bust.name);
        _frame = kMascotFaceToFaceBeta
            ? MascotPortraitFrame.values.firstWhere(
                (frame) => frame.name == frameName,
                orElse: () => MascotPortraitFrame.bust,
              )
            : MascotPortraitFrame.bust;
      }
    } catch (_) {
      next = MascotSkin.originLotusBoy;
    }
    _skin = next;
    notifyListeners();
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

  /// Đổi nhanh giữa Sen dung hợp và Mitta (không khôi phục mẫu Sen Nước cũ).
  Future<void> toggleSkin() => setSkin(
        _skin == MascotSkin.originLotusBoy
            ? MascotSkin.mittaBodhiBoy
            : MascotSkin.originLotusBoy,
      );

  /// Phục vụ unit/widget test đặt trạng thái ban đầu sạch mà không đụng Hive.
  @visibleForTesting
  void debugReset({MascotSkin skin = MascotSkin.originLotusBoy}) {
    _skin = skin;
    _frame = MascotPortraitFrame.bust;
    notifyListeners();
  }
}

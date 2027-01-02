// Tiện ích của tab **Nhớ** — mỗi tiện ích là một ĐỐI TƯỢNG.
//
// Trước bản này, thanh trên của tab Nhớ là một `Row` cứng:
// `memory_top_bar.dart` dựng 3 chip (SRS · Ôn nhanh · Khó) + 4 nút icon
// (Thống kê · Tự đọc · Cài đặt ôn tập · Sắp xếp) theo đúng thứ tự viết trong mã.
// Hệ quả: (1) không gỡ được cái không dùng, (2) không đổi được thứ tự, (3) muốn
// thêm/bớt phải sửa `Row` — mỗi lần sửa là một nguy cơ mất nút.
//
// Nay danh sách dưới đây là **nguồn duy nhất**: hàng ngoài, ngăn tổng, và test
// đều đọc từ đây. Thêm tiện ích = thêm một dòng vào danh sách.
import 'package:flutter/material.dart';

/// Id của từng tiện ích — dùng làm khoá lưu ghim/thứ tự.
class MemoryUtilityId {
  MemoryUtilityId._();

  static const String srs = 'srs';
  static const String cram = 'cram';
  static const String difficult = 'difficult';
  static const String stats = 'stats';
  static const String autoRead = 'auto_read';
  static const String reviewSettings = 'review_settings';
  static const String sort = 'sort';
  static const String more = 'more';
}

/// Một tiện ích: nhãn, icon, và mặc định có ghim hay không.
class MemoryUtility {
  const MemoryUtility({
    required this.id,
    required this.label,
    required this.icon,
    this.defaultPinned = true,
    this.alwaysPinned = false,
  });

  final String id;
  final String label;
  final IconData icon;

  /// Có nằm ở hàng ngoài lúc mới mở không (người dùng đổi được).
  final bool defaultPinned;

  /// Không gỡ được: đây là **cửa bắt buộc** (mở ngăn tổng). Gỡ nó = mất đường
  /// vào những tiện ích đã bị gỡ khác ⇒ chức năng biến mất, không phải chỉ bị ẩn.
  final bool alwaysPinned;
}

/// Bảy tiện ích + cửa «Thêm».
const List<MemoryUtility> kMemoryUtilities = <MemoryUtility>[
  MemoryUtility(
    id: MemoryUtilityId.srs,
    label: 'SRS',
    icon: Icons.water_drop,
  ),
  MemoryUtility(
    id: MemoryUtilityId.cram,
    label: 'Ôn nhanh',
    icon: Icons.local_fire_department,
  ),
  MemoryUtility(
    id: MemoryUtilityId.difficult,
    label: 'Khó',
    icon: Icons.warning_amber,
  ),
  MemoryUtility(
    id: MemoryUtilityId.stats,
    label: 'Thống kê Vườn Nhớ',
    icon: Icons.bar_chart_rounded,
  ),
  // Mặc định **không** ghim: hàng ngoài chỉ có 6 chỗ (`kUtilityRailMaxOutside`),
  // và 6 chỗ đó đã dành cho 3 kiểu ôn + Thống kê + Sắp xếp + «Thêm». Ô này vẫn
  // dùng được ngay trong ngăn tổng, và người dùng ghim được nếu muốn.
  MemoryUtility(
    id: MemoryUtilityId.autoRead,
    label: 'Tự đọc từ vựng',
    icon: Icons.record_voice_over_rounded,
    defaultPinned: false,
  ),
  // «Cài đặt ôn tập» PHẢI ở hàng ngoài: đây là cửa sửa phạm vi ôn, người dùng
  // mở nó thường xuyên, và có test chạm thẳng vào nút này
  // (`test/vocabulary/vocab_topic_review_test.dart:333`).
  MemoryUtility(
    id: MemoryUtilityId.reviewSettings,
    label: 'Cài đặt ôn tập',
    icon: Icons.tune_rounded,
  ),
  // «Sắp xếp» mặc định nằm trong ngăn: đổi thứ tự danh sách là việc thỉnh
  // thoảng, không đáng chiếm một trong 6 chỗ thường trực. Vẫn dùng ngay được
  // từ ngăn tổng và ghim được.
  MemoryUtility(
    id: MemoryUtilityId.sort,
    label: 'Sắp xếp',
    icon: Icons.sort_rounded,
    defaultPinned: false,
  ),
  MemoryUtility(
    id: MemoryUtilityId.more,
    label: 'Thêm',
    icon: Icons.more_horiz_rounded,
    alwaysPinned: true,
  ),
];

/// Tiện ích theo id — không ném khi id lạ (dữ liệu đĩa có thể cũ).
MemoryUtility? memoryUtilityById(String id) {
  for (final utility in kMemoryUtilities) {
    if (utility.id == id) return utility;
  }
  return null;
}

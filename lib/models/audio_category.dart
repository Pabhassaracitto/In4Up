import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
/// Sáu hạng mục thư viện âm thanh.
///
/// GLASS-TAB-001 — màu phải đọc như MỘT bộ phân loại, không phải sáu màu
/// ngẫu nhiên. Bộ cũ: vàng `#FFD700` (chroma 0.18), xanh lá `#4CAF50` (trùng
/// vùng tab Nhớ), tím `#9C27B0` (trùng vùng tab Nghe/chế độ Xem), jade, cam
/// đỏ `#FF5722`, xám. Ba màu trong đó va trực tiếp với bảng tab.
///
/// Nay dùng màu cấp 3 đã đo cách mọi tab ≥ 24°, và giữ jade cho "Nhạc" vì
/// đó là hạng mục gắn với Sara (thiền nhạc trong app).
enum AudioCategory {
  dharma('Pháp thoại', '☸️', AppColors.warning), // hổ phách ấm
  english('Tiếng Anh', '🇬🇧', AppColors.categoryVideo), // cam đất
  meditation('Thiền', '🧘', AppColors.categoryGrammar), // hồng san hô
  music('Nhạc', '🎵', AppColors.jade), // chất Sara
  podcast('Podcast', '🎙️', AppColors.success), // lam ngọc
  other('Khác', '📁', AppColors.categoryPhoneme); // xám ấm

  const AudioCategory(this.label, this.emoji, this.color);

  final String label;
  final String emoji;
  final Color color;
}
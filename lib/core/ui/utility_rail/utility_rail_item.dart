import 'package:flutter/widgets.dart';

/// Một ô tiện ích trong thanh tiện ích (rail).
///
/// Nguyên tắc: **mỗi tiện ích là một ĐỐI TƯỢNG**, không phải một nhánh
/// `case`. Nhờ vậy thêm/bớt/đổi thứ tự/ghi nhớ trạng thái chỉ là thao tác
/// trên dữ liệu, không phải sửa `switch` ở ba bốn màn khác nhau.
///
/// Hai cờ KHÁC nghĩa nhau, đừng gộp:
/// * [defaultPinned] — trạng thái **mặc định** (nút “Về mặc định” trả về đây).
/// * [alwaysPinned] — **luật cứng**: luôn ở hàng ngoài, người dùng không gỡ.
///   Dùng cho lối vào không được phép biến mất (cửa nhập tài liệu, nút
///   «Tiện ích» mở ngăn tổng) — tương ứng `allowHide = false` đã có ở
///   `lib/models/read_chrome_layout.dart:80`.
@immutable
class UtilityRailItem {
  const UtilityRailItem({
    required this.id,
    required this.label,
    required this.icon,
    this.build,
    this.defaultPinned = false,
    this.alwaysPinned = false,
  });

  /// Khoá ổn định, lưu xuống đĩa. **Không đổi** khi đổi nhãn/icon.
  final String id;

  /// Nhãn tiếng Việt gốc; nơi hiển thị phải đi qua `context.uiText(label)`.
  final String label;

  final IconData icon;

  /// Dựng nút của tiện ích khi nó nằm ở hàng ngoài.
  ///
  /// `null` = **chỉ là mô tả** (id/nhãn/icon), dùng khi màn đã tự có widget vẽ
  /// ô (ví dụ tab Đọc: cửa do `_PanelTabs` vẽ). Khi đó `UtilityRail` vẽ ô mặc
  /// định thay thế, và màn tự tra `outside` để biết thứ tự.
  final Widget Function(BuildContext context)? build;

  /// Mặc định có nằm ở hàng ngoài hay không.
  final bool defaultPinned;

  /// Luôn ở hàng ngoài, không cho gỡ (cửa bắt buộc).
  final bool alwaysPinned;
}

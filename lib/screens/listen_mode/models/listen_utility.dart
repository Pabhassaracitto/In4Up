import 'package:flutter/material.dart';

/// Id ổn định của 5 ô tiện ích phòng nghe — khoá lưu trạng thái ghim/thứ tự.
///
/// Đổi **nhãn** thì được; đổi **id** là mất trạng thái đã lưu của người dùng.
abstract final class ListenUtilityId {
  static const String speed = 'listen.speed';
  static const String loop = 'listen.loop';
  static const String lyrics = 'listen.lyrics';
  static const String soundlist = 'listen.soundlist';
  static const String more = 'listen.more';
}

/// Một ô ở hàng ngoài phòng nghe.
///
/// Trước đây mỗi ô là một khối `Expanded(flex: …)` viết tay trong `Row`, kèm
/// icon/nhãn/badge/`onTap`/`onLongPress` riêng ⇒ muốn đổi thứ tự hay bớt ô là
/// phải sửa tay cả khối. Nay ô là **dữ liệu**: danh sách ô do
/// `ListenRail` (ghim + thứ tự) quyết định, `_ActionTile` chỉ vẽ.
@immutable
class ListenUtilityTile {
  const ListenUtilityTile({
    required this.id,
    required this.icon,
    required this.label,
    required this.color,
    required this.isActive,
    required this.onTap,
    this.onLongPress,
    this.badge,
    this.widgetKey,
    this.flex = 10,
  });

  /// Trùng `ListenUtilityId.*`.
  final String id;
  final IconData icon;

  /// Nhãn tiếng Việt gốc (`_ActionTile` tự đi qua `context.uiText`).
  final String label;
  final Color color;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? badge;
  final Key? widgetKey;

  /// Tỉ lệ bề ngang — giữ đúng như bản viết tay (9/10/12/10/9).
  final int flex;
}

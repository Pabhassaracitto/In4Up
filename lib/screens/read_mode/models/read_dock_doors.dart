import 'package:flutter/foundation.dart';
import 'package:in4up/models/read_chrome_layout.dart';

/// Một **cửa** của thanh công cụ đọc (tab trong ngăn bung).
///
/// Trước đây mỗi cửa là một nhánh trong bản đồ nhãn viết cứng
/// (`lib/screens/read_mode/widgets/read_bottom_dock.dart` — `const entries =
/// <ReadDockPanel, String>{…}`) cộng thêm một `if` lọc riêng cho «Tùy biến».
/// Nay cửa là **dữ liệu**: thêm/bớt/đổi nhãn/đổi thứ tự không phải sửa `if`.
@immutable
class ReadDockDoor {
  const ReadDockDoor({
    required this.panel,
    required this.id,
    required this.label,
  });

  /// Panel tương ứng trong `lib/models/read_chrome_layout.dart:42`.
  final ReadDockPanel panel;

  /// Khoá ổn định (dùng khi lưu trạng thái ghim/thứ tự). Không đổi khi đổi nhãn.
  final String id;

  /// Nhãn tiếng Việt gốc — nơi hiển thị phải đi qua `context.uiText`.
  final String label;
}

/// Danh sách cửa, đúng thứ tự đang bày. Ba cửa hiện có đều là cửa nội dung
/// của ngăn bung; cửa «Nguồn» nằm ngoài ngăn nên không có trong danh sách này.
const List<ReadDockDoor> kReadDockDoors = <ReadDockDoor>[
  ReadDockDoor(panel: ReadDockPanel.audio, id: 'read.audio', label: 'Đọc'),
  ReadDockDoor(
    panel: ReadDockPanel.tools,
    id: 'read.tools',
    label: 'Công cụ đọc',
  ),
  // PSRC-235: «Hiển thị» → «Tùy biến» (hết trùng tên với sheet/popup).
  ReadDockDoor(
    panel: ReadDockPanel.display,
    id: 'read.display',
    label: 'Tùy biến',
  ),
];

ReadDockDoor readDockDoorOf(ReadDockPanel panel) =>
    kReadDockDoors.firstWhere((door) => door.panel == panel);

/// Cửa đang bày. Luật cũ giữ nguyên: nhóm «Tùy biến» bị ẩn
/// (`displayHidden`) thì tab của nó không bày — nhưng đường mở sheet vẫn còn
/// (`_togglePanelSlot` trong `read_bottom_dock.dart`).
List<ReadDockDoor> visibleReadDockDoors(ReadChromeLayout layout) => kReadDockDoors
    .where((door) =>
        door.panel != ReadDockPanel.display || !layout.displayHidden)
    .toList(growable: false);

/// «Về mặc định cách bày thanh đọc».
///
/// **Cố ý hẹp**: chỉ trả 3 nhóm gập + panel về mặc định. KHÔNG đụng
/// `toolsPlacement`, `rememberExpanded`, `autoTranslateOnBilingual`,
/// `playbackScope`, `quickSlot` — những thứ người dùng đặt có chủ ý và nằm
/// chung một đối tượng `ReadChromeLayout`. Một nút “về mặc định” quét sạch
/// cả object là bẫy: bấm để dọn thanh công cụ mà mất luôn thiết lập dịch nền.
ReadChromeLayout resetReadDockLayout(ReadChromeLayout layout) => layout.copyWith(
      sourceState: ReadChromeLayout.defaults.sourceState,
      toolsState: ReadChromeLayout.defaults.toolsState,
      displayState: ReadChromeLayout.defaults.displayState,
      lastPanel: ReadChromeLayout.defaults.lastPanel,
    );

/// Đang đúng mặc định ⇒ nút «Về mặc định» không cần bấm.
bool isReadDockAtDefaults(ReadChromeLayout layout) =>
    resetReadDockLayout(layout) == layout;

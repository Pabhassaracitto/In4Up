// lib/features/docx_reader/docx_layout_settings.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — HUB 02/01/2027: **tạm dừng quyết định nhập
// bộ đọc DOCX riêng**. Bộ đọc bố cục bằng Flutter (PoC, hướng (D) trong báo
// cáo khảo sát §3) vẫn giữ nguyên mã và test, nhưng KHÔNG còn là đường mặc
// định của tab Đọc:
//
//   * Mặc định (cờ TẮT): mở `.docx` ở tab Đọc đi theo **đường văn bản hiện
//     hữu** (`TextProvider.loadTextFile` → `TextSourceLoader`) — đúng hành vi
//     trước THƯ-42, tra từ / đọc to / chọn câu chạy như cũ, không dựng thêm
//     một trình đọc thứ hai.
//   * Cờ BẬT (`--dart-define=DOCX_LAYOUT_POC=true`): mở màn đọc "gần nguyên
//     bản" để so sánh, đo và làm phương án dự phòng khi thiết bị không có
//     backend sát bố cục (gói ngoài) hoặc nền tảng không hỗ trợ.
//
// Vì sao dùng cờ chứ không xoá: HUB yêu cầu giữ PoC để **so sánh trên cùng
// tài liệu mẫu** (độ giống Word, tra từ/TTS, dung lượng, RAM, tốc độ, lỗi,
// offline) trước khi chọn phương án. Xoá mã là mất bằng chứng so sánh; bật
// mặc định là "nhập nguyên một trình đọc thứ hai chỉ vì đã viết xong" — cả hai
// đều sai theo thư.
//
// Cờ đọc từ môi trường build, KHÔNG đọc từ mạng/SharedPreferences: hành vi
// của bản phát hành phải xác định được từ artefact (dart-define nằm trong
// build), không phụ thuộc trạng thái máy người dùng.

class DocxLayoutSettings {
  DocxLayoutSettings._();

  /// Tên cờ build — ghi vào log QA/CI để biết bản build đang bật hay tắt.
  static const String envKey = 'DOCX_LAYOUT_POC';

  /// Giá trị mặc định lấy từ `--dart-define`; không có ⇒ TẮT.
  static const bool _buildDefault =
      bool.fromEnvironment(envKey, defaultValue: false);

  static bool _enabled = _buildDefault;

  /// Cờ build của bản đang chạy (ghi log để truy vết artefact).
  static bool get buildDefault => _buildDefault;

  /// `true` = mở `.docx` bằng màn đọc bố cục (PoC). Mặc định `false`.
  static bool get layoutPocEnabled => _enabled;

  /// Đổi cờ trong test/QA. Không dùng cho UI: người dùng cuối không tự bật
  /// trình đọc thứ hai khi chưa có quyết định của HUB.
  static void setLayoutPocEnabled(bool value) => _enabled = value;

  /// Trả về đúng giá trị build (dùng ở `tearDown` của test).
  static void resetToBuildDefault() => _enabled = _buildDefault;
}

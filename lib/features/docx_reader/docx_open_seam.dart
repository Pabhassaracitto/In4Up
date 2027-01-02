// lib/features/docx_reader/docx_open_seam.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 · HQ-004 — ĐIỂM NỐI duy nhất giữa cổng import
// của tab Đọc và màn đọc Word (`DocxReaderScreen`).
//
// Vì sao tách riêng thành một tệp nhỏ thay vì rải if/else khắp nơi:
//   * #387 (THƯ-37, EPUB) đang sửa đúng những tệp của cổng import
//     (`unified_read_import_service.dart`, `incoming_file_router.dart`,
//     `library_*.dart`). Nhánh này chỉ chạm **một khối** trong cổng import và
//     gọi seam này — nhánh EPUB thêm khối của nó bên cạnh, hai bên không đè
//     nhau (`DocxOpenSeam` không hề biết EPUB tồn tại, và ngược lại).
//   * Seam là hàm THUẦN (không `BuildContext`, không `dart:io`) ⇒ unit test
//     được mọi nhánh nhận diện mà không cần widget, không cần thiết bị.
//
// Nguyên tắc (đúng thư 42):
//   * Chỉ nhận `.docx` THẬT (ZIP có `word/document.xml`) hoặc đuôi `.docx`
//     khi người dùng vừa chọn tệp. KHÔNG nhận `.doc` cũ, KHÔNG "đoán" để đổi
//     đuôi giả vờ chuyển định dạng.
//   * Luồng văn bản hiện hữu (`TextSourceLoader` → tra từ/đọc to/selection)
//     KHÔNG bị thay: màn đọc Word có nút chuyển sang "Văn bản thuần", và
//     `TextProvider` vẫn nạp chữ như trước.
//   * Không ghi, không gửi mạng: seam chỉ đọc vài byte đầu để nhận diện.

import 'dart:typed_data';

import 'package:flutter/material.dart' as material;

import 'docx_layout_backends.dart';
import 'docx_layout_settings.dart';
import 'docx_reader_screen.dart';

/// Một điểm nối, hai hàm thuần, ba câu trả lời.
class DocxOpenSeam {
  const DocxOpenSeam._();

  /// Đuôi tệp được coi là Word hiện đại. `.doc` (Word 97–2003) CỐ Ý không có
  /// trong danh sách này: định dạng OLE nhị phân không đọc được bằng parser
  /// OOXML, và thư 42 cấm đổi đuôi giả vờ chuyển định dạng.
  static const List<String> extensions = <String>['docx'];

  /// ZIP local file header — mọi `.docx` chuẩn đều bắt đầu bằng chuỗi này.
  static const List<int> _zipMagic = <int>[0x50, 0x4B];

  /// OLE Compound File magic (`D0 CF 11 E0`) — `.doc` cũ, hoặc `.docx` đặt
  /// mật khẩu (EncryptedPackage). Cả hai KHÔNG mở được ở chế độ gần nguyên
  /// bản, phải báo đúng lý do thay vì thử đọc rồi vỡ.
  static const List<int> _oleMagic = <int>[0xD0, 0xCF, 0x11, 0xE0];

  /// `true` nếu đường dẫn/tên tệp là `.docx`.
  ///
  /// Chỉ dựa vào ĐUÔI tệp (không đọc đĩa) vì hàm này được gọi ngay sau khi
  /// người dùng chọn tệp — chỗ đó đã có `preferredName` do trình chọn trả về,
  /// và trên Android `content://` hay trả đường dẫn tạm mất đuôi, nên phải
  /// kiểm cả hai.
  static bool isDocxPath(String? path, {String? preferredName}) {
    if (_endsWithDocx(path)) return true;
    if (_endsWithDocx(preferredName)) return true;
    return false;
  }

  /// Có mở **trình đọc bố cục** (PoC Flutter) cho tệp này không?
  ///
  /// Điều kiện DUY NHẤT để cổng import đẩy màn đọc bố cục lên: là `.docx` VÀ
  /// cờ build `DOCX_LAYOUT_POC` đang bật (xem `DocxLayoutSettings`).
  ///
  /// Cờ TẮT (mặc định từ HUB 02/01/2027) ⇒ `.docx` đi đường **văn bản** hiện
  /// hữu, không có trình đọc thứ hai. Đây là chỗ duy nhất quyết định việc đó —
  /// service gọi hàm này, test khoá lại đúng hàm này.
  static bool shouldOpenLayoutReader(String? path, {String? preferredName}) =>
      isDocxPath(path, preferredName: preferredName) &&
      DocxLayoutSettings.layoutPocEnabled;

  /// Route mở bố cục cho [path] theo **thứ tự ưu tiên của owner 02/01/2027**:
  ///
  ///   1. **Engine pack đã cài** (Artefact/PLAN-065) — sát bố cục Word nhất;
  ///      gói tải riêng, không nằm trong APK.
  ///   2. **PoC Flutter** — chỉ khi cờ `DOCX_LAYOUT_POC` bật (dự phòng khi
  ///      người dùng không cài gói, hoặc nền tảng không hỗ trợ `.so` tải về).
  ///   3. `null` — không có backend nào ⇒ đi **đường văn bản** như trước
  ///      THƯ-42, không dựng trình đọc thứ hai.
  ///
  /// Fail-closed: engine lỗi/không tương thích ⇒ tự rơi xuống mức kế tiếp.
  static material.Route<void>? layoutRouteFor(
      String? path, {String? preferredName}) {
    if (!isDocxPath(path, preferredName: preferredName)) return null;
    final target = path;
    if (target == null || target.trim().isEmpty) return null;

    final engineRoute = DocxLayoutBackends.engineRoute(target);
    if (engineRoute != null) return engineRoute;

    if (!DocxLayoutSettings.layoutPocEnabled) return null;
    return routeFor(target);
  }

  /// Có backend bố cục nào cho tệp này không (engine hoặc PoC)?
  static bool hasLayoutBackend(String? path, {String? preferredName}) {
    if (!isDocxPath(path, preferredName: preferredName)) {
      // `layoutRouteFor` cần đường dẫn thật; ở đây chỉ cần biết "có khả năng".
      return false;
    }
    if (DocxLayoutBackends.engineAvailable) return true;
    return DocxLayoutSettings.layoutPocEnabled;
  }

  static bool _endsWithDocx(String? value) {
    if (value == null) return false;
    final v = value.trim().toLowerCase();
    if (v.isEmpty) return false;
    return v.endsWith('.docx');
  }

  /// `true` nếu byte đầu là ZIP — dùng khi tên tệp mất đuôi (`msf_10023`,
  /// `.bin`) nhưng nội dung là gói OOXML.
  ///
  /// KHÔNG kết luận "là .docx" chỉ vì thấy ZIP: EPUB, APK, `.zip` thường cũng
  /// là ZIP. Hàm này chỉ dùng để **không từ chối** tệp đã được cổng import
  /// phân loại là Word, và để màn đọc tự báo `corrupt` nếu thiếu
  /// `word/document.xml`.
  static bool looksLikeZip(Uint8List bytes) {
    if (bytes.length < _zipMagic.length) return false;
    for (var i = 0; i < _zipMagic.length; i++) {
      if (bytes[i] != _zipMagic[i]) return false;
    }
    return true;
  }

  /// `true` nếu là OLE — `.doc` cũ hoặc `.docx` đặt mật khẩu. Dùng để màn đọc
  /// hiện đúng thông điệp (`legacyDoc` / `encrypted`) thay vì "file hỏng".
  static bool looksLikeOle(Uint8List bytes) {
    if (bytes.length < _oleMagic.length) return false;
    for (var i = 0; i < _oleMagic.length; i++) {
      if (bytes[i] != _oleMagic[i]) return false;
    }
    return true;
  }

  /// Route mở màn đọc Word. Giữ đúng một API (`route(filePath)`) để cổng
  /// import không phụ thuộc chi tiết bên trong màn đọc.
  static material.Route<void> routeFor(String filePath) =>
      DocxReaderScreen.route(filePath);
}

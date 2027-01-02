// lib/features/docx_reader/docx_layout_backends.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — chỗ cắm cho **gói engine tài liệu tải về**
// (PLAN-065 / Artefact, nhánh `arena/97d1779c-in4up` lo Phase 2–4).
//
// Bối cảnh (owner 02/01/2027): Artefact là repo GitHub `ArtefactApp/Artefact`;
// In4Up **build engine của nó thành gói riêng**, ai cần thì tải về rồi *nhập
// gói* để tích hợp — người không cần thì APK không nặng thêm. Gói đó là
// **Tầng 2 — Engine pack** (`.i4upack`, `.so`/`.dll`, sha256 ghim trong bản
// build, verify trước khi nạp) theo PLAN-065 §13, do nhánh PLAN-065 sở hữu.
//
// Nhánh này (THƯ-42) chỉ sở hữu **điểm quyết định mở `.docx` bằng backend
// nào**. Vì vậy ở đây KHÔNG có mã tải/giải nén/nạp `.so` (viết lại là trùng
// lặp và sẽ lệch với installer của PLAN-065) — chỉ có một **thanh ghi** để
// gói engine tự cắm vào khi nó được nạp:
//
//   1. Có engine đã cài, đúng `apiVersion`  → mở bằng engine (sát bố cục Word)
//   2. Không có engine, cờ PoC bật           → mở bằng PoC Flutter (dự phòng)
//   3. Còn lại                               → đường văn bản như trước THƯ-42
//
// Quy tắc bắt buộc: **fail-closed**. Engine ném lỗi khi hỏi trạng thái, hoặc
// trả route `null`, đều bị coi là "không có engine" và rơi xuống mức kế tiếp —
// không bao giờ làm hỏng việc mở tệp, không bao giờ báo "đã có engine" khi
// thật ra không nạp được (đúng nguyên tắc "không hứa suông" ở PLAN-065 §13.3).

import 'package:flutter/widgets.dart';

/// Một backend bố cục đã đăng ký: biết mình *có dùng được* không và *dựng
/// route* mở tệp. Cả hai đều có thể ném lỗi — thanh ghi sẽ nuốt và coi như
/// không dùng được.
class DocxLayoutBackend {
  const DocxLayoutBackend({
    required this.id,
    required this.isAvailable,
    required this.open,
  });

  /// Tên để log/QA (`artefact`, `poc-flutter`…), không dùng cho logic.
  final String id;

  final bool Function() isAvailable;
  final Route<void> Function(String path) open;
}

class DocxLayoutBackends {
  DocxLayoutBackends._();

  static DocxLayoutBackend? _engine;

  /// Gói engine gọi hàm này **sau khi** đã nạp thư viện native thành công và
  /// tự kiểm `apiVersion` (shim báo qua `in4up_doc_api_version()`). Gọi lại
  /// nhiều lần được — lần sau ghi đè lần trước (dùng khi cập nhật gói).
  static void registerEngine(DocxLayoutBackend backend) {
    _engine = backend;
  }

  /// Gỡ engine (người dùng xoá gói, hoặc nạp gói mới thất bại).
  static void unregisterEngine() {
    _engine = null;
  }

  /// Có engine nào đã đăng ký chưa (chưa nói gì về việc *dùng được*).
  static bool get engineRegistered => _engine != null;

  /// Engine đang dùng được thật? Nuốt lỗi ⇒ `false` (fail-closed).
  static bool get engineAvailable {
    final engine = _engine;
    if (engine == null) return false;
    try {
      return engine.isAvailable();
    } catch (_) {
      return false;
    }
  }

  /// Route của engine cho [path], hoặc `null` nếu không dùng được.
  ///
  /// Trả `null` cả khi engine dựng route lỗi — điểm gọi sẽ rơi xuống PoC/văn
  /// bản thay vì làm sập luồng mở tệp.
  static Route<void>? engineRoute(String path) {
    final engine = _engine;
    if (engine == null) return null;
    try {
      if (!engine.isAvailable()) return null;
      return engine.open(path);
    } catch (_) {
      return null;
    }
  }

  /// Chỉ dùng cho test: xoá sạch thanh ghi để không rò trạng thái giữa các ca.
  @visibleForTesting
  static void resetForTest() {
    _engine = null;
  }
}

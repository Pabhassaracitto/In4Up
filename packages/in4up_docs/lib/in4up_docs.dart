/// Document Engine cho In4Up (PLAN-065): đọc mọi tài liệu qua shim C-ABI
/// `in4up-doc-ffi` bọc engine Artefact đã vendor.
///
/// Thư viện native là gói Tier 2 (§13): app chỉ nạp nó khi người dùng đã cài
/// gói (tải từ mạng hoặc nhập file cục bộ) — xem `DocumentEngineGate` phía
/// app. Package này thuần FFI + model, không dart:io, không Flutter widget.
library;

export 'src/doc_coordinates.dart';
export 'src/doc_engine_error.dart';
export 'src/document_engine.dart';
export 'src/document_models.dart';
export 'src/document_session.dart';

// Điểm nạp thư viện Document Engine đã cài (Tier 2 §13): đường dẫn tuyệt
// đối tới libin4up_doc_ffi.* trong thư mục gói. Package này không tự dò
// thư mục nền tảng — DocumentEngineGate phía app quyết định đường dẫn;
// ở đây chỉ có phép kiểm tra phiên bản giao thức và tên file theo OS.
import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'doc_engine_error.dart';
import 'document_engine_bindings.dart';
import 'document_models.dart';
import 'document_session.dart';

/// Engine đã nạp trong bộ nhớ. Một tiến trình nạp mỗi thư viện một lần;
/// nhiều [DocumentSession] độc lập dùng chung.
class DocumentEngine {
  DocumentEngine._(this._native);

  final In4UpDocNative _native;

  /// Phiên bản giao thức C-ABI mà bản Dart này hiểu. Nâng khi shim đổi ABI
  /// không tương thích ngược; gate từ chối nạp gói lệch phiên bản này.
  static const int supportedApiVersion = 1;

  /// [version] lấy từ `in4up_doc_api_version()` có được hỗ trợ không.
  static bool isSupportedApiVersion(int version) =>
      version == supportedApiVersion;

  /// Tên file thư viện shim theo hệ điều hành (đúng tên cargo-ndk/Rust xuất
  /// ra). Giá trị lạ rơi về dạng Linux/Android (.so) — phía app chỉ gọi hàm
  /// này với OS đã biết từ Platform.
  static String libraryFileNameFor(String os) => switch (os) {
        'windows' => 'in4up_doc_ffi.dll',
        'macos' || 'ios' => 'libin4up_doc_ffi.dylib',
        _ => 'libin4up_doc_ffi.so',
      };

  /// Nạp thư viện native tại [path] tuyệt đối. Mọi lỗi (thiếu file, sai ABI,
  /// thiếu symbol của shim) đều thành DocEngineException(libraryLoad) —
  /// tầng trên nuốt thành "chưa cài" theo kỷ luật Tier 2.
  factory DocumentEngine.load(String path) {
    final DynamicLibrary library;
    try {
      library = DynamicLibrary.open(path);
    } on Object catch (error) {
      throw DocEngineException(
        kind: DocEngineErrorKind.libraryLoad,
        engineMessage: '$error',
      );
    }
    try {
      return DocumentEngine._(In4UpDocNative(library));
    } on Object catch (error) {
      throw DocEngineException(
        kind: DocEngineErrorKind.libraryLoad,
        engineMessage: '$error',
      );
    }
  }

  /// Phiên bản giao thức C-ABI của thư viện đã nạp.
  int get apiVersion => _native.apiVersion();

  /// Phiên bản engine nguồn (vd '0.14.0'), để chẩn đoán/hiển thị.
  String get engineVersion =>
      callOwnedString(_native, _native.engineVersion);

  /// Tạo phiên làm việc mới với engine.
  DocumentSession createSession() => createDocumentSession(_native);

  /// Ảnh bìa trang 1 của tài liệu tại [path] (không mở phiên). Dùng cho
  /// danh sách tệp; file lỗi/không đọc được → ngoại lệ theo mã trạng thái.
  RenderedDocPage fileThumbnail(String path, int maxSide) {
    final pathPtr = allocString(path);
    final ptrOut = malloc<Pointer<Uint8>>();
    final lenOut = malloc<Size>();
    final widthOut = malloc<Uint32>();
    final heightOut = malloc<Uint32>();
    try {
      checkDocStatus(
        _native,
        _native.fileThumbnail(
            pathPtr, maxSide, ptrOut, lenOut, widthOut, heightOut),
      );
      return RenderedDocPage(
        width: widthOut.value,
        height: heightOut.value,
        rgba: _native.takeBuffer(ptrOut.value, lenOut.value),
      );
    } finally {
      freeInput(pathPtr);
      malloc.free(ptrOut);
      malloc.free(lenOut);
      malloc.free(widthOut);
      malloc.free(heightOut);
    }
  }
}

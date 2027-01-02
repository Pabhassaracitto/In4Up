// Cầu dart:ffi tới libin4up_doc_ffi (xem packages/in4up_docs/rust/src/lib.rs
// để biết giao thức: mã trạng thái i32, chuỗi xuất sở hữu bởi Rust phải giải
// phóng bằng free_string, buffer RGBA bằng free_buffer).
//
// Package này CỐ Ý không import dart:io: nền tảng được truyền vào dưới dạng
// chuỗi ('android', 'linux', …) để tầng app (kể cả bản web) quyết định có nạp
// hay không — xem DocumentEngineGate ở phía app.
import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'doc_engine_error.dart';

typedef NativeApiVersion = Uint32 Function();
typedef DartApiVersion = int Function();

typedef NativeCreateSession = Int32 Function(Pointer<Pointer<Void>>);
typedef DartCreateSession = int Function(Pointer<Pointer<Void>>);

typedef NativeDestroySession = Void Function(Pointer<Void>);
typedef DartDestroySession = void Function(Pointer<Void>);

typedef NativeStringOut = Int32 Function(Pointer<Pointer<Char>>);
typedef DartStringOut = int Function(Pointer<Pointer<Char>>);

typedef NativeLastError = Pointer<Char> Function();
typedef DartLastError = Pointer<Char> Function();

typedef NativeFreeString = Void Function(Pointer<Char>);
typedef DartFreeString = void Function(Pointer<Char>);

typedef NativeFreeBuffer = Void Function(Pointer<Uint8>, Size);
typedef DartFreeBuffer = void Function(Pointer<Uint8>, int);

typedef NativeOpen = Int32 Function(
  Pointer<Void>,
  Pointer<Char>,
  Pointer<Char>,
  Pointer<Uint64>,
  Pointer<Pointer<Char>>,
);
typedef DartOpen = int Function(
  Pointer<Void>,
  Pointer<Char>,
  Pointer<Char>,
  Pointer<Uint64>,
  Pointer<Pointer<Char>>,
);

typedef NativeClose = Int32 Function(Pointer<Void>, Uint64, Int32);
typedef DartClose = int Function(Pointer<Void>, int, int);

/// (handle, doc, outJson) — document_info / outline / reading_blocks /
/// tools / export_formats dùng chung hình dạng này.
typedef NativeDocJson = Int32 Function(
  Pointer<Void>,
  Uint64,
  Pointer<Pointer<Char>>,
);
typedef DartDocJson = int Function(
  Pointer<Void>,
  int,
  Pointer<Pointer<Char>>,
);

/// (handle, outJson) — riêng `tools` không có đỉnh doc.
typedef NativeSessionJson = Int32 Function(
  Pointer<Void>,
  Pointer<Pointer<Char>>,
);
typedef DartSessionJson = int Function(
  Pointer<Void>,
  Pointer<Pointer<Char>>,
);

typedef NativePageJson = Int32 Function(
  Pointer<Void>,
  Uint64,
  Uint32,
  Pointer<Pointer<Char>>,
);
typedef DartPageJson = int Function(
  Pointer<Void>,
  int,
  int,
  Pointer<Pointer<Char>>,
);

typedef NativeRenderPage = Int32 Function(
  Pointer<Void>,
  Uint64,
  Uint32,
  Float,
  Int32,
  Uint32,
  Uint32,
  Uint32,
  Uint32,
  Pointer<Pointer<Uint8>>,
  Pointer<Size>,
  Pointer<Uint32>,
  Pointer<Uint32>,
);
typedef DartRenderPage = int Function(
  Pointer<Void>,
  int,
  int,
  double,
  int,
  int,
  int,
  int,
  int,
  Pointer<Pointer<Uint8>>,
  Pointer<Size>,
  Pointer<Uint32>,
  Pointer<Uint32>,
);

typedef NativeFileThumbnail = Int32 Function(
  Pointer<Char>,
  Uint32,
  Pointer<Pointer<Uint8>>,
  Pointer<Size>,
  Pointer<Uint32>,
  Pointer<Uint32>,
);
typedef DartFileThumbnail = int Function(
  Pointer<Char>,
  int,
  Pointer<Pointer<Uint8>>,
  Pointer<Size>,
  Pointer<Uint32>,
  Pointer<Uint32>,
);

typedef NativeFindInPage = Int32 Function(
  Pointer<Void>,
  Uint64,
  Uint32,
  Pointer<Char>,
  Int32,
  Int32,
  Pointer<Pointer<Char>>,
);
typedef DartFindInPage = int Function(
  Pointer<Void>,
  int,
  int,
  Pointer<Char>,
  int,
  int,
  Pointer<Pointer<Char>>,
);

typedef NativeExecute = Int32 Function(
  Pointer<Void>,
  Pointer<Char>,
  Pointer<Char>,
  Pointer<Pointer<Char>>,
);
typedef DartExecute = int Function(
  Pointer<Void>,
  Pointer<Char>,
  Pointer<Char>,
  Pointer<Pointer<Char>>,
);

/// (path, password, outJson) — S4a đọc certificate qua API mobile trực tiếp.
/// Không có handle session vì certificate là file, không phải tài liệu mở.
typedef NativeDigitalIdInfo = Int32 Function(
  Pointer<Char>,
  Pointer<Char>,
  Pointer<Pointer<Char>>,
);
typedef DartDigitalIdInfo = int Function(
  Pointer<Char>,
  Pointer<Char>,
  Pointer<Pointer<Char>>,
);

typedef NativeExportOffice = Int32 Function(
  Pointer<Void>,
  Uint64,
  Pointer<Char>,
  Pointer<Char>,
);
typedef DartExportOffice = int Function(
  Pointer<Void>,
  int,
  Pointer<Char>,
  Pointer<Char>,
);

typedef NativeSaveOffice =
    Int32 Function(Pointer<Void>, Uint64, Pointer<Char>);
typedef DartSaveOffice = int Function(Pointer<Void>, int, Pointer<Char>);

/// Bảng hàm đã tra cứu từ thư viện. Tra cứu một lần lúc nạp; thiếu symbol
/// là ArgumentError lúc lookup — DocumentEngine.load bắt và đổi thành
/// DocEngineException(libraryLoad).
class In4UpDocNative {
  In4UpDocNative(this.library) {
    apiVersion = library.lookupFunction<NativeApiVersion, DartApiVersion>(
        'in4up_doc_api_version');
    createSession = library
        .lookupFunction<NativeCreateSession, DartCreateSession>(
            'in4up_doc_create_session');
    destroySession = library
        .lookupFunction<NativeDestroySession, DartDestroySession>(
            'in4up_doc_destroy_session');
    engineVersion = library
        .lookupFunction<NativeStringOut, DartStringOut>(
            'in4up_doc_engine_version');
    lastError = library.lookupFunction<NativeLastError, DartLastError>(
        'in4up_doc_last_error');
    freeString = library.lookupFunction<NativeFreeString, DartFreeString>(
        'in4up_doc_free_string');
    freeBuffer = library.lookupFunction<NativeFreeBuffer, DartFreeBuffer>(
        'in4up_doc_free_buffer');
    open = library.lookupFunction<NativeOpen, DartOpen>('in4up_doc_open');
    close = library.lookupFunction<NativeClose, DartClose>('in4up_doc_close');
    documentInfo = library.lookupFunction<NativeDocJson, DartDocJson>(
        'in4up_doc_document_info');
    outline = library
        .lookupFunction<NativeDocJson, DartDocJson>('in4up_doc_outline');
    renderPage = library.lookupFunction<NativeRenderPage, DartRenderPage>(
        'in4up_doc_render_page');
    fileThumbnail = library
        .lookupFunction<NativeFileThumbnail, DartFileThumbnail>(
            'in4up_doc_file_thumbnail');
    readingBlocks = library.lookupFunction<NativePageJson, DartPageJson>(
        'in4up_doc_reading_blocks');
    pagePlainText = library.lookupFunction<NativePageJson, DartPageJson>(
        'in4up_doc_page_plain_text');
    findInPage = library.lookupFunction<NativeFindInPage, DartFindInPage>(
        'in4up_doc_find_in_page');
    tools = library.lookupFunction<NativeSessionJson, DartSessionJson>(
        'in4up_doc_tools');
    execute = library
        .lookupFunction<NativeExecute, DartExecute>('in4up_doc_execute');
    exportFormats = library.lookupFunction<NativeDocJson, DartDocJson>(
        'in4up_doc_export_formats');
    exportOffice = library
        .lookupFunction<NativeExportOffice, DartExportOffice>(
        'in4up_doc_export_office');
    saveOffice = library
        .lookupFunction<NativeSaveOffice, DartSaveOffice>(
            'in4up_doc_save_office');
    // S4a là capability additive của ABI 1. Gói shim cũ chưa có symbol này
    // vẫn phải nạp được cho các tool cũ; digitalIdInfo trả null khi vắng.
    try {
      digitalIdInfo = library.lookupFunction<
          NativeDigitalIdInfo, DartDigitalIdInfo>('in4up_doc_digital_id_info');
    } on ArgumentError {
      digitalIdInfo = null;
    }
  }

  final DynamicLibrary library;

  late final DartApiVersion apiVersion;
  late final DartCreateSession createSession;
  late final DartDestroySession destroySession;
  late final DartStringOut engineVersion;
  late final DartLastError lastError;
  late final DartFreeString freeString;
  late final DartFreeBuffer freeBuffer;
  late final DartOpen open;
  late final DartClose close;
  late final DartDocJson documentInfo;
  late final DartDocJson outline;
  late final DartRenderPage renderPage;
  late final DartFileThumbnail fileThumbnail;
  late final DartPageJson readingBlocks;
  late final DartPageJson pagePlainText;
  late final DartFindInPage findInPage;
  late final DartSessionJson tools;
  late final DartExecute execute;

  /// Null trên gói shim cũ chưa có S4a; không làm hỏng đường load chung.
  late final DartDigitalIdInfo? digitalIdInfo;

  late final DartDocJson exportFormats;
  late final DartExportOffice exportOffice;
  late final DartSaveOffice saveOffice;

  /// Thông điệp lỗi engine trên luồng hiện tại (bản sao Dart, an toàn dùng
  /// sau các lần gọi Rust khác).
  String readLastError() {
    final ptr = lastError();
    if (ptr == nullptr) return '';
    // `toDartString` chỉ có trên Pointer<Utf8> — cast cùng vùng nhớ (char
    // của shim luôn là byte UTF-8 do CString::new từ String Rust).
    return ptr.cast<Utf8>().toDartString();
  }

  /// Nhận quyền sở hữu chuỗi từ shim: copy sang Dart rồi trả lại Rust.
  String takeString(Pointer<Char> ptr) {
    if (ptr == nullptr) return '';
    final value = ptr.cast<Utf8>().toDartString();
    freeString(ptr);
    return value;
  }

  /// Nhận quyền sở hữu buffer từ shim: copy sang [Uint8List] rồi trả lại.
  Uint8List takeBuffer(Pointer<Uint8> ptr, int length) {
    if (ptr == nullptr || length <= 0) return Uint8List(0);
    final copy = Uint8List.fromList(ptr.asTypedList(length));
    freeBuffer(ptr, length);
    return copy;
  }
}

/// Cấp phát chuỗi C để truyền vào engine. Bên gọi [freeInput] khi xong.
Pointer<Char> allocString(String value) => value.toNativeUtf8().cast<Char>();

void freeInput(Pointer<Char> ptr) {
  if (ptr != nullptr) {
    malloc.free(ptr.cast<Utf8>());
  }
}

/// Đổi mã trạng thái ≠ 0 thành ngoại lệ kèm thông điệp của engine.
void checkDocStatus(In4UpDocNative native, int code) {
  if (code != 0) {
    throw DocEngineException(
      kind: kindFromStatus(code),
      engineMessage: native.readLastError(),
    );
  }
}

/// Gọi hàm trả chuỗi sở hữu-bởi-Rust qua out-param: nhận bản sao Dart, trả
/// bộ nhớ cho shim, giải phóng out-param.
String callOwnedString(
  In4UpDocNative native,
  int Function(Pointer<Pointer<Char>>) call,
) {
  final out = malloc<Pointer<Char>>();
  try {
    checkDocStatus(native, call(out));
    return native.takeString(out.value);
  } finally {
    malloc.free(out);
  }
}

/// Giải mã JSON object từ engine; hỏng định dạng → lỗi engine (không để
/// FormatException thô lọt ra UI).
Map<String, dynamic> decodeDocObject(String source) {
  try {
    final decoded = jsonDecode(source);
    if (decoded is Map<String, dynamic>) return decoded;
  } on FormatException catch (e) {
    throw DocEngineException(
      kind: DocEngineErrorKind.engine,
      engineMessage: 'invalid JSON object from engine: ${e.message}',
    );
  }
  throw const DocEngineException(
    kind: DocEngineErrorKind.engine,
    engineMessage: 'engine returned non-object JSON',
  );
}

/// Giải mã JSON array từ engine (cùng kỷ luật như [decodeDocObject]).
List<dynamic> decodeDocList(String source) {
  try {
    final decoded = jsonDecode(source);
    if (decoded is List) return decoded;
  } on FormatException catch (e) {
    throw DocEngineException(
      kind: DocEngineErrorKind.engine,
      engineMessage: 'invalid JSON array from engine: ${e.message}',
    );
  }
  throw const DocEngineException(
    kind: DocEngineErrorKind.engine,
    engineMessage: 'engine returned non-array JSON',
  );
}

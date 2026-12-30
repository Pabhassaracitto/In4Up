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

typedef _NativeApiVersion = Uint32 Function();
typedef _DartApiVersion = int Function();

typedef _NativeCreateSession = Int32 Function(Pointer<Pointer<Void>>);
typedef _DartCreateSession = int Function(Pointer<Pointer<Void>>);

typedef _NativeDestroySession = Void Function(Pointer<Void>);
typedef _DartDestroySession = void Function(Pointer<Void>);

typedef _NativeStringOut = Int32 Function(Pointer<Pointer<Char>>);
typedef _DartStringOut = int Function(Pointer<Pointer<Char>>);

typedef _NativeLastError = Pointer<Char> Function();
typedef _DartLastError = Pointer<Char> Function();

typedef _NativeFreeString = Void Function(Pointer<Char>);
typedef _DartFreeString = void Function(Pointer<Char>);

typedef _NativeFreeBuffer = Void Function(Pointer<Uint8>, Size);
typedef _DartFreeBuffer = void Function(Pointer<Uint8>, int);

typedef _NativeOpen = Int32 Function(
  Pointer<Void>,
  Pointer<Char>,
  Pointer<Char>,
  Pointer<Uint64>,
  Pointer<Pointer<Char>>,
);
typedef _DartOpen = int Function(
  Pointer<Void>,
  Pointer<Char>,
  Pointer<Char>,
  Pointer<Uint64>,
  Pointer<Pointer<Char>>,
);

typedef _NativeClose = Int32 Function(Pointer<Void>, Uint64, Int32);
typedef _DartClose = int Function(Pointer<Void>, int, int);

/// (handle, doc, outJson) — document_info / outline / reading_blocks /
/// tools / export_formats dùng chung hình dạng này.
typedef _NativeDocJson = Int32 Function(
  Pointer<Void>,
  Uint64,
  Pointer<Pointer<Char>>,
);
typedef _DartDocJson = int Function(
  Pointer<Void>,
  int,
  Pointer<Pointer<Char>>,
);

/// (handle, outJson) — riêng `tools` không có đỉnh doc.
typedef _NativeSessionJson = Int32 Function(
  Pointer<Void>,
  Pointer<Pointer<Char>>,
);
typedef _DartSessionJson = int Function(
  Pointer<Void>,
  Pointer<Pointer<Char>>,
);

typedef _NativePageJson = Int32 Function(
  Pointer<Void>,
  Uint64,
  Uint32,
  Pointer<Pointer<Char>>,
);
typedef _DartPageJson = int Function(
  Pointer<Void>,
  int,
  int,
  Pointer<Pointer<Char>>,
);

typedef _NativeRenderPage = Int32 Function(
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
typedef _DartRenderPage = int Function(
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

typedef _NativeFileThumbnail = Int32 Function(
  Pointer<Char>,
  Uint32,
  Pointer<Pointer<Uint8>>,
  Pointer<Size>,
  Pointer<Uint32>,
  Pointer<Uint32>,
);
typedef _DartFileThumbnail = int Function(
  Pointer<Char>,
  int,
  Pointer<Pointer<Uint8>>,
  Pointer<Size>,
  Pointer<Uint32>,
  Pointer<Uint32>,
);

typedef _NativeFindInPage = Int32 Function(
  Pointer<Void>,
  Uint64,
  Uint32,
  Pointer<Char>,
  Int32,
  Int32,
  Pointer<Pointer<Char>>,
);
typedef _DartFindInPage = int Function(
  Pointer<Void>,
  int,
  int,
  Pointer<Char>,
  int,
  int,
  Pointer<Pointer<Char>>,
);

typedef _NativeExecute = Int32 Function(
  Pointer<Void>,
  Pointer<Char>,
  Pointer<Char>,
  Pointer<Pointer<Char>>,
);
typedef _DartExecute = int Function(
  Pointer<Void>,
  Pointer<Char>,
  Pointer<Char>,
  Pointer<Pointer<Char>>,
);

typedef _NativeExportOffice = Int32 Function(
  Pointer<Void>,
  Uint64,
  Pointer<Char>,
  Pointer<Char>,
);
typedef _DartExportOffice = int Function(
  Pointer<Void>,
  int,
  Pointer<Char>,
  Pointer<Char>,
);

typedef _NativeSaveOffice =
    Int32 Function(Pointer<Void>, Uint64, Pointer<Char>);
typedef _DartSaveOffice = int Function(Pointer<Void>, int, Pointer<Char>);

/// Bảng hàm đã tra cứu từ thư viện. Tra cứu một lần lúc nạp; thiếu symbol
/// là ArgumentError lúc lookup — DocumentEngine.load bắt và đổi thành
/// DocEngineException(libraryLoad).
class In4UpDocNative {
  In4UpDocNative(this.library) {
    apiVersion = library.lookupFunction<_NativeApiVersion, _DartApiVersion>(
        'in4up_doc_api_version');
    createSession = library
        .lookupFunction<_NativeCreateSession, _DartCreateSession>(
            'in4up_doc_create_session');
    destroySession = library
        .lookupFunction<_NativeDestroySession, _DartDestroySession>(
            'in4up_doc_destroy_session');
    engineVersion = library
        .lookupFunction<_NativeStringOut, _DartStringOut>(
            'in4up_doc_engine_version');
    lastError = library.lookupFunction<_NativeLastError, _DartLastError>(
        'in4up_doc_last_error');
    freeString = library.lookupFunction<_NativeFreeString, _DartFreeString>(
        'in4up_doc_free_string');
    freeBuffer = library.lookupFunction<_NativeFreeBuffer, _DartFreeBuffer>(
        'in4up_doc_free_buffer');
    open = library.lookupFunction<_NativeOpen, _DartOpen>('in4up_doc_open');
    close = library.lookupFunction<_NativeClose, _DartClose>('in4up_doc_close');
    documentInfo = library.lookupFunction<_NativeDocJson, _DartDocJson>(
        'in4up_doc_document_info');
    outline = library
        .lookupFunction<_NativeDocJson, _DartDocJson>('in4up_doc_outline');
    renderPage = library.lookupFunction<_NativeRenderPage, _DartRenderPage>(
        'in4up_doc_render_page');
    fileThumbnail = library
        .lookupFunction<_NativeFileThumbnail, _DartFileThumbnail>(
            'in4up_doc_file_thumbnail');
    readingBlocks = library.lookupFunction<_NativePageJson, _DartPageJson>(
        'in4up_doc_reading_blocks');
    pagePlainText = library.lookupFunction<_NativePageJson, _DartPageJson>(
        'in4up_doc_page_plain_text');
    findInPage = library.lookupFunction<_NativeFindInPage, _DartFindInPage>(
        'in4up_doc_find_in_page');
    tools = library.lookupFunction<_NativeSessionJson, _DartSessionJson>(
        'in4up_doc_tools');
    execute = library
        .lookupFunction<_NativeExecute, _DartExecute>('in4up_doc_execute');
    exportFormats = library.lookupFunction<_NativeDocJson, _DartDocJson>(
        'in4up_doc_export_formats');
    exportOffice = library
        .lookupFunction<_NativeExportOffice, _DartExportOffice>(
        'in4up_doc_export_office');
    saveOffice = library
        .lookupFunction<_NativeSaveOffice, _DartSaveOffice>(
            'in4up_doc_save_office');
  }

  final DynamicLibrary library;

  late final _DartApiVersion apiVersion;
  late final _DartCreateSession createSession;
  late final _DartDestroySession destroySession;
  late final _DartStringOut engineVersion;
  late final _DartLastError lastError;
  late final _DartFreeString freeString;
  late final _DartFreeBuffer freeBuffer;
  late final _DartOpen open;
  late final _DartClose close;
  late final _DartDocJson documentInfo;
  late final _DartDocJson outline;
  late final _DartRenderPage renderPage;
  late final _DartFileThumbnail fileThumbnail;
  late final _DartPageJson readingBlocks;
  late final _DartPageJson pagePlainText;
  late final _DartFindInPage findInPage;
  late final _DartSessionJson tools;
  late final _DartExecute execute;
  late final _DartDocJson exportFormats;
  late final _DartExportOffice exportOffice;
  late final _DartSaveOffice saveOffice;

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

// Phiên làm việc với engine: một `MobileSession` phía Rust, nhiều tài liệu.
// Bảng 155 công cụ headless chỉ tới được qua hai cổng whitelist tường minh:
// [executeReadOnly] cho tool chỉ-đọc đã duyệt (Dart duyệt + engine tự khai
// readOnly khi tra cứu runtime) và [executeWrite] cho tập tool ghi Phase 1
// đã duyệt tường minh từng tên (xem [kDocEngineWriteTools]) — không có
// "execute" mở. Các thao tác file (export/saveOffice) là hàm riêng.
import 'dart:convert';
import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

import 'doc_engine_error.dart';
import 'document_engine_bindings.dart';
import 'document_models.dart';

/// Các công cụ chỉ-đọc đã duyệt ở phía Dart (PLAN-065 S3), trích từ bảng
/// tool của engine tại rev ghim (cờ `.ro()` trong
/// crates/automation/src/tools.rs). Điều kiện đủ còn phải thoả cờ readOnly
/// mà engine trả về lúc runtime — xem [docToolMayRunReadOnly]. Thêm tên vào
/// đây là một quyết định bảo mật có chủ đích, không phải việc tiện tay.
const Set<String> kDocEngineReadOnlyTools = <String>{
  'accessibility_autotag_preview',
  'accessibility_check',
  'accessibility_figures',
  'accessibility_find_untagged',
  'accessibility_review_load',
  'accessibility_tag_content',
  'accessibility_tags',
  'action_list',
  'command_list',
  'comment_image_preview',
  'comment_list',
  'content_list',
  'doc_audit_space',
  'doc_compare',
  'doc_info',
  'doc_inspect',
  'doc_list',
  'form_actions',
  'form_fields',
  'image_hit',
  'js_document_scripts',
  'link_list',
  'measure_info',
  'measure_list',
  'measure_snap',
  'object_list',
  'ocr_status',
  'page_images',
  'page_render',
  'pdfa_verify',
  'photo_find_document',
  'print_readiness',
  'printer_options',
  'printers',
  'redact_clear',
  'render_preview',
  'sign_keychain_ids',
  'sign_list',
  'sign_windows_ids',
  'text_edit_layout',
  'text_extract',
  'text_find',
  'text_font_files',
  'text_fonts',
  'text_lines',
  'text_paragraphs',
  'text_word_count',
};

/// Điều kiện chạy một tool ở chế độ chỉ-đọc: phải có trong danh sách duyệt
/// của Dart VÀ engine tự khai readOnly tại runtime. Thiếu một trong hai →
/// chặn. (Thuần Dart để test mà không cần thư viện native.)
bool docToolMayRunReadOnly({
  required String name,
  required Set<String> runtimeReadOnly,
}) =>
    kDocEngineReadOnlyTools.contains(name) && runtimeReadOnly.contains(name);

/// Các công cụ GHI đã duyệt ở phía Dart (PLAN-065 Phase 1: lát 3 thao
/// tác trang cơ bản + undo/redo + lưu; lát 4 thêm chèn trang trống/
/// chèn trang từ file/di chuyển trang; lát 5 thêm gộp/tách tài liệu —
/// doc_combine chạy ở cấp phiên, không gắn với tài liệu đang mở;
/// lát 6 thêm đặt mật khẩu mở file; lát 7 thêm watermark; lát 9 đốt
/// ghi chú vào trang; lát 10 thêm nén tối ưu doc_reduce — ghi bản
/// nhỏ hơn ra file đích, tài liệu đang mở không đổi; lát 11 thêm bỏ
/// mật khẩu doc_unprotect; lát 12 thêm ghi chú hai chiều tối thiểu
/// — thêm ghi chú và trả lời. Phase 3 lát S2 thêm **điền biểu mẫu**
/// `form_fill`: đặt giá trị các field AcroForm (nhiều field một lượt =
/// một bước hoàn tác), CHỈ đặt giá trị — không đụng cấu trúc field);
/// Phase 3 S3 thêm che vùng nhạy cảm `redact_mark`/`redact_apply`.
/// Mỗi tên ở đây là một quyết
/// định có chủ đích — chỉ thêm khi có lát cắt UI tương ứng đi qua xác
/// nhận của người dùng và burn-in trên host. Điều kiện đủ kèm theo:
/// tool phải tồn tại trong bảng runtime của engine và KHÔNG được khai
/// readOnly (fail-closed cả hai chiều) — xem [docToolMayRunWrite].
///
/// CỐ Ý KHÔNG có ở đây (lát S2 chỉ đặt giá trị): `form_reset` (xoá biểu
/// mẫu — destructive), `form_add_field`, `form_add_field_table`,
/// `form_delete_field`, `form_set_props`, `form_set_actions`,
/// `form_set_script`, `form_set_image`, `form_tab_order`,
/// `form_calculation_order`, `form_detect_fields`, `xfa_to_static`.
/// Tool không có thật trong bảng `crates/automation/src/tools.rs` tại rev
/// ghim thì không bao giờ được thêm (INV #3).
const Set<String> kDocEngineWriteTools = <String>{
  'page_rotate',
  'page_delete',
  'page_insert_blank',
  'page_insert_file',
  'page_move',
  'doc_combine',
  'doc_split',
  'doc_protect',
  'doc_watermark',
  'doc_flatten',
  'doc_reduce',
  'doc_unprotect',
  'comment_add',
  'comment_reply',
  'form_fill',
  'redact_mark',
  'redact_apply',
  'text_edit',
  'edit_undo',
  'edit_redo',
  'doc_save',
  'sign_document',
};

/// Điều kiện chạy một tool ghi: có trong danh sách duyệt của Dart,
/// tồn tại ở runtime, và runtime KHÔNG khai readOnly. (Thuần Dart để
/// test mà không cần thư viện native.)
bool docToolMayRunWrite({
  required String name,
  required Set<String> runtimeKnown,
  required Set<String> runtimeReadOnly,
}) =>
    kDocEngineWriteTools.contains(name) &&
    runtimeKnown.contains(name) &&
    !runtimeReadOnly.contains(name);

/// Tạo session mới trên engine đã nạp. Thường gọi qua
/// `DocumentEngine.createSession()`.
DocumentSession createDocumentSession(In4UpDocNative native) {
  final out = malloc<Pointer<Void>>();
  try {
    checkDocStatus(native, native.createSession(out));
    return DocumentSession._(native, out.value);
  } finally {
    malloc.free(out);
  }
}

/// Một phiên engine. Không dùng sau [dispose]; huỷ hai lần là no-op.
class DocumentSession {
  DocumentSession._(this._native, this._handle);

  final In4UpDocNative _native;
  Pointer<Void> _handle;
  bool _disposed = false;
  List<DocToolInfo>? _toolsCache;

  void _requireAlive() {
    if (_disposed) {
      throw const DocEngineException(
          kind: DocEngineErrorKind.sessionDisposed);
    }
  }

  /// Giải phóng session phía Rust. Mọi tài liệu đang mở trong phiên bị đóng
  /// theo — tầng trên phải đóng tài liệu trước nếu cần lưu thay đổi.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _native.destroySession(_handle);
    _handle = nullptr;
  }

  // -------------------------------------------------------------------------
  // Tài liệu
  // -------------------------------------------------------------------------

  /// Mở tài liệu tại [path] (PDF/Office của engine đều qua cổng này).
  /// Mật khẩu sai/cần mật khẩu đi qua mã lỗi riêng của shim.
  DocInfo open(String path, {String? password}) {
    _requireAlive();
    final pathPtr = allocString(path);
    final passwordPtr = password == null ? nullptr : allocString(password);
    final docOut = malloc<Uint64>();
    final jsonOut = malloc<Pointer<Char>>();
    try {
      checkDocStatus(
        _native,
        _native.open(_handle, pathPtr, passwordPtr, docOut, jsonOut),
      );
      return DocInfo.fromJson(
          decodeDocObject(_native.takeString(jsonOut.value)));
    } finally {
      freeInput(pathPtr);
      if (passwordPtr != nullptr) freeInput(passwordPtr);
      malloc.free(docOut);
      malloc.free(jsonOut);
    }
  }

  /// Đọc certificate `.p12`/`.pfx` qua shim S4a. Trả `null` khi engine hoặc
  /// symbol S4a vắng mặt (gói ABI 1 cũ); sai mật khẩu ném
  /// [DocEngineErrorKind.wrongPassword]. Password chỉ dùng cho lần gọi này và
  /// được giải phóng khỏi bộ nhớ native ngay trong `finally`.
  DigitalIdInfo? digitalIdInfo(String path, String password) {
    _requireAlive();
    if (!p.isAbsolute(path)) {
      throw ArgumentError.value(
        path,
        'path',
        'Document Engine requires an absolute path',
      );
    }
    final nativeDigitalIdInfo = _native.digitalIdInfo;
    if (nativeDigitalIdInfo == null) return null;
    final pathPtr = allocString(path);
    final passwordPtr = allocString(password);
    final jsonOut = malloc<Pointer<Char>>();
    try {
      checkDocStatus(
        _native,
        nativeDigitalIdInfo(pathPtr, passwordPtr, jsonOut),
      );
      return DigitalIdInfo.fromJson(
        decodeDocObject(_native.takeString(jsonOut.value)),
      );
    } finally {
      freeInput(pathPtr);
      freeInput(passwordPtr);
      malloc.free(jsonOut);
    }
  }

  /// Thông tin mới nhất của tài liệu đang mở (dirty/generation đổi sau khi
  /// công cụ ghi chạy — Phase 1+).
  DocInfo info(int doc) {
    _requireAlive();
    return DocInfo.fromJson(decodeDocObject(
        callOwnedString(
            _native, (out) => _native.documentInfo(_handle, doc, out))));
  }

  /// Đóng tài liệu. [discard] xoá thay đổi chưa lưu thay vì lỗi.
  void close(int doc, {bool discard = false}) {
    _requireAlive();
    checkDocStatus(_native, _native.close(_handle, doc, discard ? 1 : 0));
  }

  /// Mục lục phẳng của tài liệu.
  List<DocOutlineEntry> outline(int doc) {
    _requireAlive();
    final list = decodeDocList(
        callOwnedString(_native, (out) => _native.outline(_handle, doc, out)));
    return list
        .whereType<Map<String, dynamic>>()
        .map(DocOutlineEntry.fromJson)
        .toList(growable: false);
  }

  // -------------------------------------------------------------------------
  // Render (copy-buffer RGBA)
  // -------------------------------------------------------------------------

  /// Dựng trang [page] (0-based) ở [scale], tùy chọn một [tile] pixel.
  RenderedDocPage renderPage(
    int doc,
    int page, {
    double scale = 1,
    DocRenderTile? tile,
  }) {
    _requireAlive();
    final ptrOut = malloc<Pointer<Uint8>>();
    final lenOut = malloc<Size>();
    final widthOut = malloc<Uint32>();
    final heightOut = malloc<Uint32>();
    try {
      checkDocStatus(
        _native,
        _native.renderPage(
          _handle,
          doc,
          page,
          scale,
          tile == null ? 0 : 1,
          tile?.x ?? 0,
          tile?.y ?? 0,
          tile?.width ?? 0,
          tile?.height ?? 0,
          ptrOut,
          lenOut,
          widthOut,
          heightOut,
        ),
      );
      return RenderedDocPage(
        width: widthOut.value,
        height: heightOut.value,
        rgba: _native.takeBuffer(ptrOut.value, lenOut.value),
      );
    } finally {
      malloc.free(ptrOut);
      malloc.free(lenOut);
      malloc.free(widthOut);
      malloc.free(heightOut);
    }
  }

  // -------------------------------------------------------------------------
  // Trích text + tìm kiếm
  // -------------------------------------------------------------------------

  /// Khối đọc của trang — đường vào study pipeline (Phase 2).
  List<DocReadingBlock> readingBlocks(int doc, int page) {
    _requireAlive();
    final list = decodeDocList(callOwnedString(
        _native, (out) => _native.readingBlocks(_handle, doc, page, out)));
    return list
        .whereType<Map<String, dynamic>>()
        .map(DocReadingBlock.fromJson)
        .toList(growable: false);
  }

  /// Toàn bộ chữ thuần của trang (không khối, không glyph).
  String pagePlainText(int doc, int page) {
    _requireAlive();
    return callOwnedString(
        _native, (out) => _native.pagePlainText(_handle, doc, page, out));
  }

  /// Tìm trong một trang. Rect trả về theo quy ước điểm hiển thị của engine
  /// (gốc trên-trái) — chuyển đổi về y-up thuộc tầng trên (S6).
  List<DocSearchHit> findInPage(
    int doc,
    int page,
    String query, {
    bool caseSensitive = false,
    bool wholeWords = false,
  }) {
    _requireAlive();
    final queryPtr = allocString(query);
    try {
      final text = callOwnedString(
        _native,
        (out) => _native.findInPage(
          _handle,
          doc,
          page,
          queryPtr,
          caseSensitive ? 1 : 0,
          wholeWords ? 1 : 0,
          out,
        ),
      );
      return decodeDocList(text)
          .whereType<Map<String, dynamic>>()
          .map(DocSearchHit.fromJson)
          .toList(growable: false);
    } finally {
      freeInput(queryPtr);
    }
  }

  // -------------------------------------------------------------------------
  // Bảng công cụ headless — cổng whitelist
  // -------------------------------------------------------------------------

  /// Toàn bộ bảng công cụ engine tự khai báo (kèm cờ readOnly). Kết quả được
  /// cache trong phiên — bảng công cụ không đổi theo tài liệu.
  List<DocToolInfo> tools() {
    _requireAlive();
    final cached = _toolsCache;
    if (cached != null) return cached;
    final list = decodeDocList(
        callOwnedString(_native, (out) => _native.tools(_handle, out)));
    final parsed = list
        .whereType<Map<String, dynamic>>()
        .map(DocToolInfo.fromJson)
        .toList(growable: false);
    _toolsCache = parsed;
    return parsed;
  }

  /// Chạy một công cụ CHỈ-ĐỌC đã được duyệt qua cả hai lớp whitelist.
  /// Mọi công cụ ghi phải có đường riêng tường minh ở Phase 1+; hàm này
  /// ném [DocEngineErrorKind.notWhitelisted] thay vì gọi engine.
  String executeReadOnly(String name, Map<String, Object?> args) {
    _requireAlive();
    final runtimeReadOnly =
        tools().where((tool) => tool.readOnly).map((tool) => tool.name).toSet();
    if (!docToolMayRunReadOnly(name: name, runtimeReadOnly: runtimeReadOnly)) {
      throw const DocEngineException(
          kind: DocEngineErrorKind.notWhitelisted);
    }
    return _runToolViaFfi(name, args);
  }

  /// Chạy một công cụ GHI trong [kDocEngineWriteTools] đã được duyệt
  /// tường minh (PLAN-065 Phase 1). Mọi tên khác — kể cả tool ghi thật
  /// của engine chưa qua lát cắt UI/burn-in — ném
  /// [DocEngineErrorKind.notWhitelisted] tại đây, không gọi engine.
  /// Xác nhận với người dùng và undo là trách nhiệm của tầng gọi.
  String executeWrite(String name, Map<String, Object?> args) {
    _requireAlive();
    final known = <String>{};
    final readOnly = <String>{};
    for (final tool in tools()) {
      known.add(tool.name);
      if (tool.readOnly) readOnly.add(tool.name);
    }
    if (!docToolMayRunWrite(
      name: name,
      runtimeKnown: known,
      runtimeReadOnly: readOnly,
    )) {
      throw const DocEngineException(
          kind: DocEngineErrorKind.notWhitelisted);
    }
    return _runToolViaFfi(name, args);
  }

  /// Đường FFI dùng chung cho hai cổng whitelist ở trên.
  String _runToolViaFfi(String name, Map<String, Object?> args) {
    final namePtr = allocString(name);
    final argsPtr = allocString(jsonEncode(args));
    try {
      return callOwnedString(
        _native,
        (out) => _native.execute(_handle, namePtr, argsPtr, out),
      );
    } finally {
      freeInput(namePtr);
      freeInput(argsPtr);
    }
  }

  // -------------------------------------------------------------------------
  // Xuất Office
  // -------------------------------------------------------------------------

  /// Định dạng xuất được cho tài liệu này (vd ['docx', 'pdf', …]).
  List<String> exportFormats(int doc) {
    _requireAlive();
    final list = decodeDocList(callOwnedString(
        _native, (out) => _native.exportFormats(_handle, doc, out)));
    return list.whereType<String>().toList(growable: false);
  }

  /// Xuất tài liệu sang [format] tại [path].
  void exportOffice(int doc, String format, String path) {
    _requireAlive();
    final formatPtr = allocString(format);
    final pathPtr = allocString(path);
    try {
      checkDocStatus(
          _native, _native.exportOffice(_handle, doc, formatPtr, pathPtr));
    } finally {
      freeInput(formatPtr);
      freeInput(pathPtr);
    }
  }

  /// Lưu bản đang mở (định dạng gốc của nó) ra [path].
  void saveOffice(int doc, String path) {
    _requireAlive();
    final pathPtr = allocString(path);
    try {
      checkDocStatus(_native, _native.saveOffice(_handle, doc, pathPtr));
    } finally {
      freeInput(pathPtr);
    }
  }
}

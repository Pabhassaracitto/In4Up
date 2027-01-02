//! in4up-doc-ffi — PLAN-065 Phase 0 S3.
//!
//! Lớp C-ABI mỏng bọc `MobileSession` của engine Artefact đã vendor
//! (`third_party/artefact`, crate `artefact-mobile`). CỐ Ý không dùng UniFFI:
//! bản Dart của uniffi-dart ổn định đang nhắm UniFFI 0.31 trong khi engine
//! ghim 0.32.2, và callback đồng bộ (`PageRecognizer`) không thể băng qua
//! Dart an toàn — xem PLAN-065 §8. Thay vào đó: C ABI thuần, gọi trực tiếp
//! các phương thức Rust công khai của `MobileSession` (725+ dòng API), trả
//! dữ liệu dạng JSON cho phần chữ và copy-buffer cho pixel.
//!
//! Giao thức (phía Dart ở `packages/in4up_docs`):
//!  * Mọi hàm trả `i32` mã trạng thái: 0 = OK, âm = lỗi (hằng số dưới).
//!    Thông điệp lỗi của engine nằm ở `in4up_doc_last_error()` (thread-local).
//!  * Chuỗi xuất: hàm ghi `*mut c_char` vào out-param; Dart copy rồi gọi
//!    `in4up_doc_free_string`. Buffer nhị phân (RGBA): out-param ptr+len;
//!    Dart copy rồi gọi `in4up_doc_free_buffer(ptr, len)`.
//!  * Handle session là `*mut c_void` giữ `Arc<MobileSession>`; mọi truy cập
//!    đều qua `catch_unwind` để panic của engine không băng qua FFI.
//!  * Toạ độ giữ nguyên quy ước của engine (điểm hiển thị, gốc trên-trái,
//!    đã qua /Rotate) — lớp chuyển đổi về rect y-up của In4Up (ADR-0003) là
//!    việc của tầng Dart ở Phase 1/2 (S6), shim không tự lật trục.

use std::cell::RefCell;
use std::ffi::{c_char, c_void, CStr, CString};
use std::os::raw::c_int;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::Arc;

use artefact::{DocumentKind, MobileError, MobileSession};

pub const IN4UP_DOC_OK: c_int = 0;
pub const IN4UP_DOC_ERR_INVALID_ARG: c_int = -1;
pub const IN4UP_DOC_ERR_ENGINE: c_int = -2;
pub const IN4UP_DOC_ERR_PANIC: c_int = -3;
pub const IN4UP_DOC_ERR_NO_DOCUMENT: c_int = -4;
pub const IN4UP_DOC_ERR_NEEDS_PASSWORD: c_int = -5;
pub const IN4UP_DOC_ERR_WRONG_PASSWORD: c_int = -6;

/// Phiên bản giao thức C-ABI của shim này. Gate (§13) đối chiếu với số này
/// trước khi dùng bất kỳ hàm nào khác — tăng khi bề mặt ABI đổi không tương
/// thích ngược.
pub const IN4UP_DOC_API_VERSION: u32 = 1;

thread_local! {
    static LAST_ERROR: RefCell<CString> =
        RefCell::new(CString::new("").expect("empty cstring is valid"));
}

fn set_last_error(message: &str) {
    let value = CString::new(message)
        .unwrap_or_else(|_| CString::new("engine error").expect("static cstring is valid"));
    LAST_ERROR.with(|cell| *cell.borrow_mut() = value);
}

fn status_from_mobile_error(error: MobileError) -> c_int {
    set_last_error(&error.to_string());
    match error {
        MobileError::NoDocument(_) => IN4UP_DOC_ERR_NO_DOCUMENT,
        MobileError::NeedsPassword => IN4UP_DOC_ERR_NEEDS_PASSWORD,
        MobileError::WrongPassword => IN4UP_DOC_ERR_WRONG_PASSWORD,
        _ => IN4UP_DOC_ERR_ENGINE,
    }
}

fn guard<F: FnOnce() -> c_int>(body: F) -> c_int {
    match catch_unwind(AssertUnwindSafe(body)) {
        Ok(code) => code,
        Err(_) => {
            set_last_error("engine panicked");
            IN4UP_DOC_ERR_PANIC
        }
    }
}

/// Đọc chuỗi UTF-8 từ `*const c_char` (null → None). Trả bản sao để không giữ
/// tham chiếu xuyên qua các lần gọi engine.
fn read_string(ptr: *const c_char) -> Option<String> {
    if ptr.is_null() {
        return None;
    }
    // SAFETY: ptr trỏ chuỗi NUL-terminated của bên gọi trong suốt lần gọi.
    unsafe { CStr::from_ptr(ptr) }.to_str().ok().map(str::to_owned)
}

/// Ghi một chuỗi sở hữu Rust vào out-param. Bên gọi sở hữu và phải giải phóng
/// bằng `in4up_doc_free_string`.
fn write_string(out: *mut *mut c_char, value: &str) -> c_int {
    if out.is_null() {
        set_last_error("null string out-parameter");
        return IN4UP_DOC_ERR_INVALID_ARG;
    }
    match CString::new(value) {
        Ok(text) => {
            unsafe {
                *out = text.into_raw();
            }
            IN4UP_DOC_OK
        }
        Err(_) => {
            set_last_error("string contains an interior NUL byte");
            IN4UP_DOC_ERR_INVALID_ARG
        }
    }
}

/// Chuyển quyền sở hữu bytes cho bên gọi (copy-buffer protocol). Buffer rỗng
/// được biểu diễn bằng ptr null + len 0 để `free_buffer` no-op an toàn.
fn write_buffer(out_ptr: *mut *const u8, out_len: *mut usize, bytes: Vec<u8>) -> c_int {
    if out_ptr.is_null() || out_len.is_null() {
        set_last_error("null buffer out-parameter");
        return IN4UP_DOC_ERR_INVALID_ARG;
    }
    if bytes.is_empty() {
        unsafe {
            *out_ptr = std::ptr::null();
            *out_len = 0;
        }
        return IN4UP_DOC_OK;
    }
    let len = bytes.len();
    let boxed = Box::into_raw(bytes.into_boxed_slice()) as *const u8;
    unsafe {
        *out_ptr = boxed;
        *out_len = len;
    }
    IN4UP_DOC_OK
}

fn session_ref<'a>(handle: *const c_void) -> Option<&'a MobileSession> {
    if handle.is_null() {
        return None;
    }
    // SAFETY: handle chỉ được tạo bởi in4up_doc_create_session và giữ tới
    // khi in4up_doc_destroy_session; Dart giữ tham chiếu tới Pointer tới nó.
    Some(unsafe { &**(handle as *const Arc<MobileSession>) })
}

fn require_session(handle: *const c_void) -> Result<&'static MobileSession, c_int> {
    // SAFETY: xem session_ref. Trả tham chiếu 'static vì vòng đời do handle
    // của bên gọi quản lý trong suốt một lần gọi FFI đồng bộ.
    match session_ref(handle) {
        Some(session) => Ok(session),
        None => {
            set_last_error("null session handle");
            Err(IN4UP_DOC_ERR_INVALID_ARG)
        }
    }
}

fn require_string(ptr: *const c_char, what: &str) -> Result<String, c_int> {
    match read_string(ptr) {
        Some(text) => Ok(text),
        None => {
            set_last_error(&format!("null or non-UTF-8 {what}"));
            Err(IN4UP_DOC_ERR_INVALID_ARG)
        }
    }
}

fn optional_string(ptr: *const c_char) -> Option<String> {
    read_string(ptr)
}

fn write_json(out: *mut *mut c_char, value: &serde_json::Value) -> c_int {
    write_string(out, &value.to_string())
}

fn document_info_json(info: &artefact::DocumentInfo) -> serde_json::Value {
    let kind = match info.kind {
        DocumentKind::Pdf => "pdf",
        DocumentKind::Word => "word",
        DocumentKind::Slides => "slides",
        DocumentKind::Sheets => "sheets",
    };
    serde_json::json!({
        "id": info.id,
        "kind": kind,
        "name": info.name,
        "path": info.path,
        "pageCount": info.pages.len(),
        "pages": info.pages.iter().map(|page| serde_json::json!({
            "width": page.width,
            "height": page.height,
            "label": page.label,
            "rotation": page.rotation,
        })).collect::<Vec<_>>(),
        "title": info.title,
        "author": info.author,
        "subject": info.subject,
        "keywords": info.keywords,
        "creator": info.creator,
        "producer": info.producer,
        "pdfVersion": info.pdf_version,
        "fileSize": info.file_size,
        "encrypted": info.encrypted,
        "tagged": info.tagged,
        "readOnlyReason": info.read_only_reason,
        "allowsPrinting": info.allows_printing,
        "allowsCopying": info.allows_copying,
        "allowsAnnotation": info.allows_annotation,
        "allowsFormFilling": info.allows_form_filling,
        "allowsAssembly": info.allows_assembly,
        "dirty": info.dirty,
        "undo": info.undo,
        "redo": info.redo,
        "fields": info.fields,
        "hasOutline": info.has_outline,
        "attachments": info.attachments,
        "signed": info.signed,
        "commentsHidden": info.comments_hidden,
        "generation": info.generation,
    })
}

// ---------------------------------------------------------------------------
// Phiên bản + vòng đời session + giải phóng bộ nhớ
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "C" fn in4up_doc_api_version() -> u32 {
    IN4UP_DOC_API_VERSION
}

#[no_mangle]
pub extern "C" fn in4up_doc_engine_version(out: *mut *mut c_char) -> c_int {
    guard(|| write_string(out, &artefact::engine_version()))
}

/// Đọc certificate của một file `.p12`/`.pfx` qua đúng API mobile của engine.
/// Không mở thư viện hay tra symbol UniFFI: đây là lời gọi Rust trực tiếp tới
/// `artefact::digital_id_info`. Password chỉ nằm trong biến tạm của lần gọi và
/// không được đưa vào `LAST_ERROR` hay JSON kết quả.
///
/// Symbol này là phần mở rộng tương thích ngược của ABI 1: Dart tra nó tùy
/// chọn để gói shim cũ vẫn dùng được các chức năng hiện có.
#[no_mangle]
pub extern "C" fn in4up_doc_digital_id_info(
    path: *const c_char,
    password: *const c_char,
    out: *mut *mut c_char,
) -> c_int {
    guard(|| {
        if out.is_null() {
            set_last_error("null string out-parameter");
            return IN4UP_DOC_ERR_INVALID_ARG;
        }
        // Không để lại pointer cũ nếu lần gọi thất bại.
        unsafe {
            *out = std::ptr::null_mut();
        }
        let path = match require_string(path, "digital ID path") {
            Ok(value) => value,
            Err(code) => return code,
        };
        let password = match require_string(password, "digital ID password") {
            Ok(value) => value,
            Err(code) => return code,
        };
        let info = match artefact::digital_id_info(path, password) {
            Ok(info) => info,
            Err(error) => return status_from_mobile_error(error),
        };
        write_json(
            out,
            &serde_json::json!({
                "name": info.name,
                "issuer": info.issuer,
                "email": info.email,
                "validFrom": info.valid_from,
                "validTo": info.valid_to,
                "selfSigned": info.self_signed,
                "sha256": info.sha256,
                "problem": info.problem,
            }),
        )
    })
}

#[no_mangle]
pub extern "C" fn in4up_doc_last_error() -> *const c_char {
    LAST_ERROR.with(|cell| cell.borrow().as_ptr())
}

#[no_mangle]
pub extern "C" fn in4up_doc_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        // SAFETY: ptr đến từ write_string (CString::into_raw).
        unsafe {
            drop(CString::from_raw(ptr));
        }
    }
}

#[no_mangle]
pub extern "C" fn in4up_doc_free_buffer(ptr: *const u8, len: usize) {
    if ptr.is_null() || len == 0 {
        return;
    }
    // SAFETY: ptr/len đến từ write_buffer (Box<[u8]> bị leak cố ý).
    unsafe {
        let slice = std::slice::from_raw_parts_mut(ptr as *mut u8, len);
        drop(Box::from_raw(slice as *mut [u8]));
    }
}

#[no_mangle]
pub extern "C" fn in4up_doc_create_session(out: *mut *mut c_void) -> c_int {
    guard(|| {
        if out.is_null() {
            set_last_error("null session out-parameter");
            return IN4UP_DOC_ERR_INVALID_ARG;
        }
        let handle = Box::into_raw(Box::new(MobileSession::new())) as *mut c_void;
        unsafe {
            *out = handle;
        }
        IN4UP_DOC_OK
    })
}

#[no_mangle]
pub extern "C" fn in4up_doc_destroy_session(handle: *mut c_void) {
    if handle.is_null() {
        return;
    }
    // SAFETY: handle đến từ in4up_doc_create_session, chưa huỷ trước đó.
    drop(unsafe { Box::from_raw(handle as *mut Arc<MobileSession>) });
}

// ---------------------------------------------------------------------------
// Tài liệu: mở / đóng / thông tin / mục lục
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "C" fn in4up_doc_open(
    handle: *const c_void,
    path: *const c_char,
    password: *const c_char,
    out_doc: *mut u64,
    out_json: *mut *mut c_char,
) -> c_int {
    guard(|| {
        let session = match require_session(handle) {
            Ok(s) => s,
            Err(code) => return code,
        };
        let path = match require_string(path, "path") {
            Ok(s) => s,
            Err(code) => return code,
        };
        if out_doc.is_null() || out_json.is_null() {
            set_last_error("null open out-parameter");
            return IN4UP_DOC_ERR_INVALID_ARG;
        }
        match session.open(path, optional_string(password)) {
            Ok(info) => {
                let doc_id = info.id;
                let code = write_json(out_json, &document_info_json(&info));
                if code == IN4UP_DOC_OK {
                    unsafe {
                        *out_doc = doc_id;
                    }
                }
                code
            }
            Err(error) => status_from_mobile_error(error),
        }
    })
}

#[no_mangle]
pub extern "C" fn in4up_doc_close(handle: *const c_void, doc: u64, discard: c_int) -> c_int {
    guard(|| {
        let session = match require_session(handle) {
            Ok(s) => s,
            Err(code) => return code,
        };
        match session.close(doc, discard != 0) {
            Ok(()) => IN4UP_DOC_OK,
            Err(error) => status_from_mobile_error(error),
        }
    })
}

#[no_mangle]
pub extern "C" fn in4up_doc_document_info(
    handle: *const c_void,
    doc: u64,
    out_json: *mut *mut c_char,
) -> c_int {
    guard(|| {
        let session = match require_session(handle) {
            Ok(s) => s,
            Err(code) => return code,
        };
        match session.document(doc) {
            Ok(info) => write_json(out_json, &document_info_json(&info)),
            Err(error) => status_from_mobile_error(error),
        }
    })
}

#[no_mangle]
pub extern "C" fn in4up_doc_outline(
    handle: *const c_void,
    doc: u64,
    out_json: *mut *mut c_char,
) -> c_int {
    guard(|| {
        let session = match require_session(handle) {
            Ok(s) => s,
            Err(code) => return code,
        };
        match session.outline(doc) {
            Ok(entries) => {
                let value = serde_json::json!(entries
                    .iter()
                    .map(|e| serde_json::json!({
                        "title": e.title,
                        "level": e.level,
                        "page": e.page,
                        "children": e.children,
                    }))
                    .collect::<Vec<_>>());
                write_json(out_json, &value)
            }
            Err(error) => status_from_mobile_error(error),
        }
    })
}

// ---------------------------------------------------------------------------
// Render + thumbnail (copy-buffer RGBA)
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "C" fn in4up_doc_render_page(
    handle: *const c_void,
    doc: u64,
    page: u32,
    scale: f32,
    has_tile: c_int,
    tile_x: u32,
    tile_y: u32,
    tile_width: u32,
    tile_height: u32,
    out_ptr: *mut *const u8,
    out_len: *mut usize,
    out_width: *mut u32,
    out_height: *mut u32,
) -> c_int {
    guard(|| {
        let session = match require_session(handle) {
            Ok(s) => s,
            Err(code) => return code,
        };
        if out_width.is_null() || out_height.is_null() {
            set_last_error("null render size out-parameter");
            return IN4UP_DOC_ERR_INVALID_ARG;
        }
        let tile = if has_tile != 0 {
            Some(artefact::TileRect {
                x: tile_x,
                y: tile_y,
                width: tile_width,
                height: tile_height,
            })
        } else {
            None
        };
        match session.render_page(doc, page, scale, tile) {
            Ok(image) => {
                let code = write_buffer(out_ptr, out_len, image.rgba);
                if code == IN4UP_DOC_OK {
                    unsafe {
                        *out_width = image.width;
                        *out_height = image.height;
                    }
                }
                code
            }
            Err(error) => status_from_mobile_error(error),
        }
    })
}

#[no_mangle]
pub extern "C" fn in4up_doc_file_thumbnail(
    path: *const c_char,
    max_side: u32,
    out_ptr: *mut *const u8,
    out_len: *mut usize,
    out_width: *mut u32,
    out_height: *mut u32,
) -> c_int {
    guard(|| {
        let path = match require_string(path, "path") {
            Ok(s) => s,
            Err(code) => return code,
        };
        if out_width.is_null() || out_height.is_null() {
            set_last_error("null thumbnail size out-parameter");
            return IN4UP_DOC_ERR_INVALID_ARG;
        }
        match artefact::file_thumbnail(path, max_side) {
            Ok(image) => {
                let code = write_buffer(out_ptr, out_len, image.rgba);
                if code == IN4UP_DOC_OK {
                    unsafe {
                        *out_width = image.width;
                        *out_height = image.height;
                    }
                }
                code
            }
            Err(error) => status_from_mobile_error(error),
        }
    })
}

// ---------------------------------------------------------------------------
// Trích text + tìm kiếm (JSON)
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "C" fn in4up_doc_reading_blocks(
    handle: *const c_void,
    doc: u64,
    page: u32,
    out_json: *mut *mut c_char,
) -> c_int {
    guard(|| {
        let session = match require_session(handle) {
            Ok(s) => s,
            Err(code) => return code,
        };
        match session.reading_blocks(doc, page) {
            Ok(blocks) => {
                let value = serde_json::json!(blocks
                    .iter()
                    .map(|b| serde_json::json!({
                        "text": b.text,
                        "range": {
                            "page": b.range.page,
                            "start": b.range.start,
                            "end": b.range.end,
                        },
                        "glyphOfChar": b.glyph_of_char,
                    }))
                    .collect::<Vec<_>>());
                write_json(out_json, &value)
            }
            Err(error) => status_from_mobile_error(error),
        }
    })
}

#[no_mangle]
pub extern "C" fn in4up_doc_page_plain_text(
    handle: *const c_void,
    doc: u64,
    page: u32,
    out: *mut *mut c_char,
) -> c_int {
    guard(|| {
        let session = match require_session(handle) {
            Ok(s) => s,
            Err(code) => return code,
        };
        match session.page_plain_text(doc, page) {
            Ok(text) => write_string(out, &text),
            Err(error) => status_from_mobile_error(error),
        }
    })
}

#[no_mangle]
pub extern "C" fn in4up_doc_find_in_page(
    handle: *const c_void,
    doc: u64,
    page: u32,
    query: *const c_char,
    case_sensitive: c_int,
    whole_words: c_int,
    out_json: *mut *mut c_char,
) -> c_int {
    guard(|| {
        let session = match require_session(handle) {
            Ok(s) => s,
            Err(code) => return code,
        };
        let query = match require_string(query, "query") {
            Ok(s) => s,
            Err(code) => return code,
        };
        match session.find_in_page(doc, page, query, case_sensitive != 0, whole_words != 0) {
            Ok(hits) => {
                let value = serde_json::json!(hits
                    .iter()
                    .map(|h| serde_json::json!({
                        "range": {
                            "page": h.range.page,
                            "start": h.range.start,
                            "end": h.range.end,
                        },
                        "rects": h.rects,
                        "context": h.context,
                    }))
                    .collect::<Vec<_>>());
                write_json(out_json, &value)
            }
            Err(error) => status_from_mobile_error(error),
        }
    })
}

// ---------------------------------------------------------------------------
// Bảng 155 công cụ headless: execute JSON + danh sách tools + xuất Office
// (Whitelist CHỌN tool nào được chạy nằm ở Dart — xem in4up_docs; shim chỉ
// chuyển tiếp nguyên văn để Dart làm cổng kiểm soát duy nhất.)
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "C" fn in4up_doc_tools(handle: *const c_void, out_json: *mut *mut c_char) -> c_int {
    guard(|| {
        let session = match require_session(handle) {
            Ok(s) => s,
            Err(code) => return code,
        };
        let value = serde_json::json!(session
            .tools()
            .iter()
            .map(|tool| {
                let schema: serde_json::Value =
                    serde_json::from_str(&tool.input_schema).unwrap_or_else(|_| {
                        serde_json::json!({ "raw": tool.input_schema })
                    });
                serde_json::json!({
                    "name": tool.name,
                    "title": tool.title,
                    "description": tool.description,
                    "inputSchema": schema,
                    "readOnly": tool.read_only,
                })
            })
            .collect::<Vec<_>>());
        write_json(out_json, &value)
    })
}

#[no_mangle]
pub extern "C" fn in4up_doc_execute(
    handle: *const c_void,
    name: *const c_char,
    args_json: *const c_char,
    out: *mut *mut c_char,
) -> c_int {
    guard(|| {
        let session = match require_session(handle) {
            Ok(s) => s,
            Err(code) => return code,
        };
        let name = match require_string(name, "tool name") {
            Ok(s) => s,
            Err(code) => return code,
        };
        let args = match require_string(args_json, "tool arguments JSON") {
            Ok(s) => s,
            Err(code) => return code,
        };
        match session.execute(name, args) {
            Ok(result) => write_string(out, &result),
            Err(error) => status_from_mobile_error(error),
        }
    })
}

#[no_mangle]
pub extern "C" fn in4up_doc_export_formats(
    handle: *const c_void,
    doc: u64,
    out_json: *mut *mut c_char,
) -> c_int {
    guard(|| {
        let session = match require_session(handle) {
            Ok(s) => s,
            Err(code) => return code,
        };
        write_json(out_json, &serde_json::json!(session.export_formats(doc)))
    })
}

#[no_mangle]
pub extern "C" fn in4up_doc_export_office(
    handle: *const c_void,
    doc: u64,
    format: *const c_char,
    path: *const c_char,
) -> c_int {
    guard(|| {
        let session = match require_session(handle) {
            Ok(s) => s,
            Err(code) => return code,
        };
        let format = match require_string(format, "format") {
            Ok(s) => s,
            Err(code) => return code,
        };
        let path = match require_string(path, "path") {
            Ok(s) => s,
            Err(code) => return code,
        };
        match session.export_office(doc, format, path) {
            Ok(()) => IN4UP_DOC_OK,
            Err(error) => status_from_mobile_error(error),
        }
    })
}

#[no_mangle]
pub extern "C" fn in4up_doc_save_office(
    handle: *const c_void,
    doc: u64,
    path: *const c_char,
) -> c_int {
    guard(|| {
        let session = match require_session(handle) {
            Ok(s) => s,
            Err(code) => return code,
        };
        let path = match require_string(path, "path") {
            Ok(s) => s,
            Err(code) => return code,
        };
        match session.save_office(doc, path) {
            Ok(()) => IN4UP_DOC_OK,
            Err(error) => status_from_mobile_error(error),
        }
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::ptr;

    #[test]
    fn api_version_is_one() {
        assert_eq!(in4up_doc_api_version(), 1);
    }

    #[test]
    fn create_and_destroy_session() {
        let mut handle: *mut c_void = ptr::null_mut();
        assert_eq!(in4up_doc_create_session(&mut handle), IN4UP_DOC_OK);
        assert!(!handle.is_null());
        in4up_doc_destroy_session(handle);
        // Huỷ handle null là no-op, không crash.
        in4up_doc_destroy_session(ptr::null_mut());
    }

    #[test]
    fn null_session_is_rejected_without_touching_engine() {
        let path = CString::new("/nonexistent/in4up-doc-ffi-test.pdf").unwrap();
        let mut doc: u64 = 0;
        let mut json: *mut c_char = ptr::null_mut();
        let code = in4up_doc_open(
            ptr::null(),
            path.as_ptr(),
            ptr::null(),
            &mut doc,
            &mut json,
        );
        assert_eq!(code, IN4UP_DOC_ERR_INVALID_ARG);
        assert!(json.is_null());
    }

    #[test]
    fn engine_version_round_trips_and_frees() {
        let mut out: *mut c_char = ptr::null_mut();
        assert_eq!(in4up_doc_engine_version(&mut out), IN4UP_DOC_OK);
        assert!(!out.is_null());
        let text = unsafe { CStr::from_ptr(out) }.to_str().unwrap();
        assert!(!text.is_empty());
        in4up_doc_free_string(out);
        in4up_doc_free_string(ptr::null_mut());
    }

    #[test]
    fn open_missing_file_reports_engine_error() {
        let mut handle: *mut c_void = ptr::null_mut();
        assert_eq!(in4up_doc_create_session(&mut handle), IN4UP_DOC_OK);
        let path = CString::new("/nonexistent/in4up-doc-ffi-test.pdf").unwrap();
        let mut doc: u64 = 0;
        let mut json: *mut c_char = ptr::null_mut();
        let code = in4up_doc_open(
            handle,
            path.as_ptr(),
            ptr::null(),
            &mut doc,
            &mut json,
        );
        assert_eq!(code, IN4UP_DOC_ERR_ENGINE);
        assert!(json.is_null());
        let message = unsafe { CStr::from_ptr(in4up_doc_last_error()) }
            .to_str()
            .unwrap();
        assert!(!message.is_empty());
        in4up_doc_destroy_session(handle);
    }

    use std::path::{Path, PathBuf};
    use std::sync::atomic::{AtomicU32, Ordering};
    use serde_json::{json, Value};

    const TEST_ID_PASSWORD: &str = "shim-test-only-password";

    fn scratch() -> PathBuf {
        static NEXT: AtomicU32 = AtomicU32::new(0);
        let dir = std::env::temp_dir().join(format!(
            "in4up-doc-ffi-s4a-test-{}-{}",
            std::process::id(),
            NEXT.fetch_add(1, Ordering::Relaxed)
        ));
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    fn c_path(path: &Path) -> CString {
        CString::new(path.to_string_lossy().into_owned()).unwrap()
    }

    fn execute(session: &MobileSession, name: &str, args: Value) -> Value {
        let raw = session
            .execute(name.to_owned(), args.to_string())
            .unwrap();
        serde_json::from_str(&raw).unwrap()
    }

    fn mint_test_id(session: &MobileSession, path: &Path) {
        execute(
            session,
            "sign_id_create",
            json!({
                "name": "Shim Test Signer",
                "email": "shim@example.com",
                "password": TEST_ID_PASSWORD,
                "path": path.to_string_lossy(),
                "key": "p256",
            }),
        );
    }

    fn take_json(out: *mut c_char) -> Value {
        assert!(!out.is_null());
        let text = unsafe { CStr::from_ptr(out) }.to_str().unwrap();
        let value = serde_json::from_str(text).unwrap();
        in4up_doc_free_string(out);
        value
    }

    #[test]
    fn digital_id_info_reads_certificate_and_maps_wrong_password() {
        let dir = scratch();
        let id = dir.join("me.p12");
        let session = MobileSession::new();
        mint_test_id(&session, &id);
        let before = std::fs::read(&id).unwrap();

        let path = c_path(&id);
        let password = CString::new(TEST_ID_PASSWORD).unwrap();
        let mut out = ptr::null_mut();
        assert_eq!(
            in4up_doc_digital_id_info(path.as_ptr(), password.as_ptr(), &mut out),
            IN4UP_DOC_OK
        );
        let info = take_json(out);
        assert_eq!(info["name"], "Shim Test Signer");
        assert!(!info["issuer"].as_str().unwrap().is_empty());
        assert_eq!(info["email"], "shim@example.com");
        assert!(info["selfSigned"].as_bool().unwrap());
        assert!(info["validTo"].as_i64().unwrap() > info["validFrom"].as_i64().unwrap());
        assert!(info["problem"].is_null());
        assert_eq!(info["sha256"].as_str().unwrap().replace(' ', "").len(), 64);

        let wrong = CString::new("definitely-wrong").unwrap();
        let mut wrong_out = ptr::null_mut();
        assert_eq!(
            in4up_doc_digital_id_info(path.as_ptr(), wrong.as_ptr(), &mut wrong_out),
            IN4UP_DOC_ERR_WRONG_PASSWORD
        );
        assert!(wrong_out.is_null());
        let message = unsafe { CStr::from_ptr(in4up_doc_last_error()) }
            .to_str()
            .unwrap();
        assert!(message.contains("password"));
        assert!(!message.contains("definitely-wrong"));
        assert_eq!(std::fs::read(&id).unwrap(), before);
    }

    #[test]
    fn sign_document_writes_a_copy_and_preserves_the_source() {
        let dir = scratch();
        let source = dir.join("original.pdf");
        let signed = dir.join("original-da-ky.pdf");
        let fixture = MobileSession::new();
        let created = execute(&fixture, "doc_create", json!({"from": "blank", "pages": 1}));
        let created_id = created["doc"].as_u64().unwrap();
        execute(
            &fixture,
            "doc_save",
            json!({"doc": created_id, "path": source.to_string_lossy()}),
        );
        fixture.close(created_id, false).unwrap();
        let original = std::fs::read(&source).unwrap();
        let id = dir.join("me.p12");
        mint_test_id(&fixture, &id);

        let mut handle = ptr::null_mut();
        assert_eq!(in4up_doc_create_session(&mut handle), IN4UP_DOC_OK);
        let source_c = c_path(&source);
        let mut doc = 0;
        let mut open_json = ptr::null_mut();
        assert_eq!(
            in4up_doc_open(handle, source_c.as_ptr(), ptr::null(), &mut doc, &mut open_json),
            IN4UP_DOC_OK
        );
        in4up_doc_free_string(open_json);

        let sign_name = CString::new("sign_document").unwrap();
        let wrong_args = CString::new(
            json!({
                "doc": doc,
                "id": id.to_string_lossy(),
                "out": signed.to_string_lossy(),
                "password": "definitely-wrong",
            })
            .to_string(),
        )
        .unwrap();
        let mut wrong_out = ptr::null_mut();
        assert_eq!(
            in4up_doc_execute(
                handle,
                sign_name.as_ptr(),
                wrong_args.as_ptr(),
                &mut wrong_out,
            ),
            IN4UP_DOC_ERR_ENGINE
        );
        assert!(wrong_out.is_null());
        assert!(!signed.exists());
        assert_eq!(std::fs::read(&source).unwrap(), original);
        let wrong_message = unsafe { CStr::from_ptr(in4up_doc_last_error()) }
            .to_str()
            .unwrap();
        assert!(wrong_message.contains("password"));

        let args = CString::new(
            json!({
                "doc": doc,
                "id": id.to_string_lossy(),
                "out": signed.to_string_lossy(),
                "password": TEST_ID_PASSWORD,
            })
            .to_string(),
        )
        .unwrap();
        let mut sign_out = ptr::null_mut();
        assert_eq!(
            in4up_doc_execute(handle, sign_name.as_ptr(), args.as_ptr(), &mut sign_out),
            IN4UP_DOC_OK
        );
        let signed_result = take_json(sign_out);
        assert!(signed.exists());
        assert_eq!(
            std::fs::read(&signed).unwrap().len() as u64,
            signed_result["bytes"].as_u64().unwrap()
        );
        assert_eq!(std::fs::read(&source).unwrap(), original);
        assert_eq!(in4up_doc_close(handle, doc, 1), IN4UP_DOC_OK);

        // Đọc lại từ file đích, không dựa vào trạng thái mark_signed trong phiên cũ.
        let signed_c = c_path(&signed);
        let mut signed_doc = 0;
        let mut signed_open_json = ptr::null_mut();
        assert_eq!(
            in4up_doc_open(
                handle,
                signed_c.as_ptr(),
                ptr::null(),
                &mut signed_doc,
                &mut signed_open_json,
            ),
            IN4UP_DOC_OK
        );
        in4up_doc_free_string(signed_open_json);
        let list_name = CString::new("sign_list").unwrap();
        let list_args = CString::new(json!({"doc": signed_doc}).to_string()).unwrap();
        let mut list_out = ptr::null_mut();
        assert_eq!(
            in4up_doc_execute(
                handle,
                list_name.as_ptr(),
                list_args.as_ptr(),
                &mut list_out,
            ),
            IN4UP_DOC_OK
        );
        let list = take_json(list_out);
        assert_eq!(list["signed"].as_u64(), Some(1));
        assert_eq!(list["signatures"].as_array().unwrap().len(), 1);
        assert_eq!(
            list["signatures"][0]["certificate"]["name"],
            "Shim Test Signer"
        );
        assert_eq!(std::fs::read(&source).unwrap(), original);
        assert_eq!(in4up_doc_close(handle, signed_doc, 1), IN4UP_DOC_OK);
        in4up_doc_destroy_session(handle);
    }
}

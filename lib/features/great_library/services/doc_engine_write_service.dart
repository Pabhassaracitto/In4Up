// lib/features/great_library/services/doc_engine_write_service.dart
//
// PLAN-065 Phase 1 — đường GHI tường minh của Document Engine cho tầng
// app, song song với đường chỉ-đọc của DocEngineToolRunner:
//
//   DocEngineWriteService.openHandle  →  DocEngineWriteHandle (phiên
//   stateful giữ tài liệu mở để thao tác nối tiếp dùng chung ngăn xếp
//   undo của engine: xoay/xoá trang → hoàn tác/làm lại → lưu).
//
// Tường lửa nằm ở facade của package in4up_docs (`executeWrite` chỉ
// nhận các tên trong `kDocEngineWriteTools`); tầng này không tự nới
// danh sách. Xác nhận với người dùng trước thao tác phá huỷ là trách
// nhiệm của UI (sheet công cụ) — service chỉ thực thi và ném lỗi.
//
// Kỷ luật vắng mặt như đường đọc: opener null (chưa cài pack / nền
// tảng không hỗ trợ) ⇒ openHandle trả null. Lỗi engine (gồm
// needsPassword) ném nguyên DocEngineException sau khi đã huỷ phiên
// vừa mở dở.
//
// Lưu ý vòng đời handle: close() ĐỒNG BỘ (FFI của shim vốn đồng bộ) để
// widget đóng handle được ngay trong dispose(). Mọi thao tác sau
// close() ném StateError (lỗi lập trình của tầng gọi).

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:in4up_docs/in4up_docs.dart';
import 'package:path/path.dart' as p;

import 'doc_engine_info_service.dart';
import 'document_engine_gate.dart';
import 'engine_pack_wiring.dart';

/// Mặt tối thiểu của một phiên engine cho đường ghi — tách interface
/// để test thuần giả lập được (cùng khuôn DocToolSession ở runner).
abstract interface class DocWriteSession {
  int open(String path, {String? password});

  String executeReadOnly(String name, Map<String, Object?> args);

  String executeWrite(String name, Map<String, Object?> args);

  /// Đọc certificate `.p12`/`.pfx` qua phiên engine. Trả `null` khi native
  /// symbol S4a vắng mặt; sai mật khẩu ném [DocEngineErrorKind.wrongPassword].
  DigitalIdInfo? digitalIdInfo(String path, String password);

  /// Đường render trực tiếp của shim: RGBA thô của trang [page]
  /// (0-based) ở [scale] (pixel/point).
  RenderedDocPage renderPage(int doc, int page, double scale);

  /// Đóng tài liệu; [discardChanges] huỷ thay đổi chưa lưu thay vì để
  /// engine từ chối đóng (hành vi thật của engine, đo ở burn-in B6).
  void close(int doc, {bool discardChanges = false});

  void dispose();
}

class _LiveDocWriteSession implements DocWriteSession {
  _LiveDocWriteSession(this._session);

  final DocumentSession _session;

  @override
  int open(String path, {String? password}) =>
      _session.open(path, password: password).id;

  @override
  String executeReadOnly(String name, Map<String, Object?> args) =>
      _session.executeReadOnly(name, args);

  @override
  String executeWrite(String name, Map<String, Object?> args) =>
      _session.executeWrite(name, args);

  @override
  DigitalIdInfo? digitalIdInfo(String path, String password) =>
      _session.digitalIdInfo(path, password);

  @override
  RenderedDocPage renderPage(int doc, int page, double scale) =>
      _session.renderPage(doc, page, scale: scale);

  @override
  void close(int doc, {bool discardChanges = false}) =>
      _session.close(doc, discard: discardChanges);

  @override
  void dispose() => _session.dispose();
}

/// Nhà cung cấp phiên ghi: null = engine vắng mặt (chưa cài/không hỗ trợ).
typedef DocWriteSessionOpener = Future<DocWriteSession?> Function();

void _requireAbsoluteEnginePath(String value, String label) {
  if (!p.isAbsolute(value)) {
    throw ArgumentError.value(
      value,
      label,
      'Document Engine requires an absolute path',
    );
  }
}

/// Tên đích mặc định của S4a: `<tên-gốc>-da-ky.pdf` cùng thư mục nguồn.
String defaultDigitalSignaturePath(String sourcePath) {
  _requireAbsoluteEnginePath(sourcePath, 'sourcePath');
  return p.join(
    p.dirname(sourcePath),
    '${p.basenameWithoutExtension(sourcePath)}-da-ky.pdf',
  );
}

/// Tay cầm một tài liệu đang mở ở chế độ ghi trong một phiên engine.
/// Mọi phương thức ném [DocEngineException] nguyên vẹn từ engine.
class DocEngineWriteHandle {
  DocEngineWriteHandle._(this._session, this._docId);

  final DocWriteSession _session;
  final int _docId;
  bool _closed = false;

  bool get isClosed => _closed;

  void _requireOpen() {
    if (_closed) {
      throw StateError('DocEngineWriteHandle đã đóng');
    }
  }

  Object? _write(String tool, Map<String, Object?> args) {
    _requireOpen();
    return jsonDecode(_session.executeWrite(tool, args));
  }

  /// Xoay các trang [pages] (1-based) thêm [degrees] độ theo chiều kim
  /// đồng hồ; [degrees] phải là bội của 90 (engine kiểm tra).
  Object? rotatePages(List<int> pages, int degrees) => _write(
    'page_rotate',
    {'doc': _docId, 'pages': pages, 'degrees': degrees},
  );

  /// Xoá các trang [pages] (1-based). Hoàn tác được tới khi lưu.
  Object? deletePages(List<int> pages) =>
      _write('page_delete', {'doc': _docId, 'pages': pages});

  /// Chèn một trang trống để nó trở thành trang số [at] (1-based;
  /// at = số trang + 1 nghĩa là thêm vào cuối). Kích thước theo trang
  /// kề bên. Hoàn tác được tới khi lưu.
  Object? insertBlankPage(int at) =>
      _write('page_insert_blank', {'doc': _docId, 'at': at});

  /// Chèn các trang của file PDF khác tại [path] (ĐƯỜNG DẪN TUYỆT ĐỐI —
  /// engine từ chối path tương đối) để trang đầu của chúng trở thành
  /// trang số [at] (1-based). Hoàn tác được tới khi lưu.
  Object? insertPagesFromFile(String path, {required int at}) =>
      _write('page_insert_file', {'doc': _docId, 'path': path, 'at': at});

  /// Di chuyển các trang [pages] (1-based) sao cho trang đầu của chúng
  /// đậu ở vị trí [to] (1-based, đếm theo vị trí trước khi di chuyển).
  /// Hoàn tác được tới khi lưu.
  Object? movePages(List<int> pages, int to) =>
      _write('page_move', {'doc': _docId, 'pages': pages, 'to': to});

  /// Tách tài liệu đang mở thành nhiều file `<tên>-partK.pdf` trong
  /// thư mục TUYỆT ĐỐI [outDir]: mỗi file gồm [every] trang (null =
  /// engine tự quyết). Không sửa tài liệu đang mở (không làm bẩn,
  /// không qua ngăn xếp undo) — các file đích tự đứng vững.
  Object? split({required String outDir, int? every}) => _write('doc_split', {
    'doc': _docId,
    'out_dir': outDir,
    if (every != null) 'every': every,
  });

  /// Đặt mật khẩu mở file cho tài liệu: mã hoá áp dụng ở lần [save]
  /// kế tiếp (engine ghi lại toàn bộ file). Hoàn tác được tới khi lưu.
  /// [permissionsPassword] (tuỳ chọn) bật hệ hạn chế quyền của engine
  /// — để trống để mọi quyền giữ nguyên, chỉ thêm mật khẩu mở.
  Object? protect({
    required String openPassword,
    String? permissionsPassword,
  }) => _write('doc_protect', {
    'doc': _docId,
    'open_password': openPassword,
    if (permissionsPassword != null)
      'permissions_password': permissionsPassword,
  });

  /// Thêm watermark chữ [text] lên các trang [pages] (null = mọi trang)
  /// với mặc định của engine (xoay 45°, mờ 0.5). Là một edit thường:
  /// hoàn tác được tới khi lưu.
  Object? addWatermark({required String text, List<int>? pages}) =>
      _write('doc_watermark', {
        'doc': _docId,
        'text': text,
        if (pages != null) 'pages': pages,
      });

  /// Hoàn tác bước ghi cuối cùng trong phiên này.
  Object? undo() => _write('edit_undo', {'doc': _docId});

  /// Làm lại bước vừa hoàn tác.
  Object? redo() => _write('edit_redo', {'doc': _docId});

  /// Lưu tài liệu: vào chính file gốc khi [path] null (cập nhật tăng
  /// dần), hoặc ghi ra [path] tuyệt đối khi có.
  Object? save({String? path}) => _write('doc_save', {
    'doc': _docId,
    if (path != null) 'path': path,
  });

  /// Dựng trang [page] (1-based) thành ảnh PNG ở [dpi] bằng đường
  /// render trực tiếp của shim (RGBA → mã hoá PNG). Chỉ đọc: không
  /// làm bẩn tài liệu, và gồm cả thay đổi chưa lưu trong phiên.
  Uint8List renderPagePng(int page, {double dpi = 150}) {
    _requireOpen();
    final rendered = _session.renderPage(_docId, page - 1, dpi / 72);
    final image = img.Image.fromBytes(
      width: rendered.width,
      height: rendered.height,
      bytes: rendered.rgba.buffer,
      numChannels: 4,
    );
    return img.encodePng(image);
  }

  /// Đốt ghi chú (mặc định) và/hoặc trường biểu mẫu (mặc định) vào
  /// nội dung trang: từ đó xem/in được khắp nơi nhưng không sửa được
  /// nữa. Là một edit của engine — hoàn tác được tới khi lưu.
  Object? flatten({bool comments = true, bool fields = true}) =>
      _write('doc_flatten', {
        'doc': _docId,
        'comments': comments,
        'fields': fields,
      });

  /// Gỡ bảo vệ mật khẩu của tài liệu (phải đã mở bằng mật khẩu
  /// quyền): áp dụng ở lần [save] kế tiếp như [protect], hoàn tác
  /// được tới khi lưu.
  Object? unprotect() => _write('doc_unprotect', {'doc': _docId});

  /// Che một vùng nhạy cảm trên trang [page] (1-based) rồi áp dụng
  /// ngay (PLAN-065 Phase 3 S3): đánh dấu rect hiển thị — [x], [y] là
  /// góc trên-trái, [width]×[height] tính bằng pt theo quy ước điểm
  /// hiển thị của engine — rồi chạy `redact_apply` chỉ trên trang đó.
  /// Engine xoá hẳn chữ, ảnh, ghi chú và trường biểu mẫu nằm dưới
  /// vùng, vẽ hộp che thay thế và tự kiểm chứng không còn gì đọc
  /// được (còn sót ⇒ toàn bộ thao tác hỏng, tài liệu không đổi).
  ///
  /// Là edit của phiên ghi: hoàn tác được tới khi lưu; khi lưu engine
  /// ghi lại toàn bộ file nên nội dung dưới vùng không còn trong bản
  /// đã lưu (đo ba lớp ở burn-in B26). Args gửi engine chỉ mang số
  /// trang + toạ độ — không chứa nội dung vùng che (T3). Ép
  /// [width]/[height] > 0 và [x]/[y] ≥ 0 tại đây: vùng rỗng/ngược là
  /// lỗi lập trình của tầng gọi, chặn trước khi chạm engine.
  Object? redactRegion({
    required int page,
    required double x,
    required double y,
    required double width,
    required double height,
  }) {
    _requireOpen();
    if (page < 1 || width <= 0 || height <= 0 || x < 0 || y < 0) {
      throw ArgumentError(
        'Vùng che không hợp lệ: cần trang ≥ 1, x/y ≥ 0, rộng/cao > 0',
      );
    }
    _write('redact_mark', {
      'doc': _docId,
      'page': page,
      'rect': [x, y, x + width, y + height],
    });
    return _write('redact_apply', {
      'doc': _docId,
      'pages': [page],
    });
  }

  /// Thêm ghi chú dính (note) vào trang [page] (1-based) với nội dung
  /// [contents] tại điểm [at] theo toạ độ HIỂN THỊ của engine (gốc
  /// trên-trái, y xuống — quy ước của mọi tool comment). Mặc định
  /// góc trên-trái trang (24, 24)pt cho tới khi viewer cho chọn điểm
  /// chạm. Hoàn tác được tới khi lưu.
  Object? addNote({
    required int page,
    required String contents,
    List<num> at = const <num>[24, 24],
  }) => _write('comment_add', {
    'doc': _docId,
    'page': page,
    'type': 'note',
    'at': at,
    'contents': contents,
    'author': 'In4Up',
  });

  /// Trả lời ghi chú tại ([page], [index]) 1-based như `comment_list`
  /// báo. Hoàn tác được tới khi lưu.
  Object? replyToComment({
    required int page,
    required int index,
    required String text,
  }) => _write('comment_reply', {
    'doc': _docId,
    'page': page,
    'index': index,
    'text': text,
    'author': 'In4Up',
  });

  /// Danh sách đoạn văn trên trang [page] (1-based) từ `text_paragraphs`
  /// (chỉ-đọc): mỗi phần tử có `paragraph`/`number` (1-based), `text`,
  /// `box` (toạ độ hiển thị gốc trên-trái).
  List<Map<String, Object?>> listTextParagraphs(int page) {
    _requireOpen();
    final raw = _session.executeReadOnly('text_paragraphs', {
      'doc': _docId,
      'page': page,
    });
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) return const [];
    final items = decoded['paragraphs'];
    if (items is! List) return const [];
    return items.whereType<Map<String, Object?>>().toList(growable: false);
  }

  /// Sửa nội dung chữ của một đoạn ([paragraph], 1-based từ
  /// `text_paragraphs`) hoặc một dòng ([line], 1-based từ `text_lines`)
  /// trên trang [page] (1-based) bằng `text_edit`. Hoàn tác được tới khi lưu.
  Object? editText({
    required int page,
    int? paragraph,
    int? line,
    required String text,
  }) {
    if (paragraph == null && line == null) {
      throw ArgumentError('Cần chỉ định paragraph hoặc line cho text_edit');
    }
    return _write('text_edit', {
      'doc': _docId,
      'page': page,
      if (paragraph != null) 'paragraph': paragraph,
      if (line != null) 'line': line,
      'text': text,
    });
  }

  /// Tạo bản nén của tài liệu đang mở tại [outPath] TUYỆT ĐỐI bằng
  /// `doc_reduce` (kiểu Acrobat Reduce File Size: hạ ảnh thừa ppi,
  /// gộp đối tượng trùng, bỏ đối tượng không dùng, object streams).
  /// Tài liệu đang mở KHÔNG đổi (không bẩn, không undo); nếu bản nén
  /// không nhỏ hơn, engine không ghi file (`written: false` trong
  /// map kết quả gồm bytes_before/bytes_after).
  Object? reduceTo(String outPath) =>
      _write('doc_reduce', {'doc': _docId, 'path': outPath});

  /// Điền biểu mẫu AcroForm (PLAN-065 Phase 3 S2): đặt [values] —
  /// `tên field → giá trị` đúng kiểu engine nhận ở `form_fill` (chuỗi cho
  /// text/combo/radio, `true`/`false` cho ô kiểm, mảng chuỗi cho list
  /// nhiều lựa chọn). Nhiều field một lượt là MỘT bước hoàn tác của
  /// engine ⇒ `undo()` gỡ sạch cả lượt. Chỉ đặt giá trị, không đụng cấu
  /// trúc field (INV). Trả map kết quả của engine (gồm `filled`,
  /// `warnings`, `alerts` nếu có) để tầng trên báo trung thực.
  Object? fillFormFields(Map<String, Object?> values) {
    if (values.isEmpty) {
      throw ArgumentError.value(values, 'values', 'cần ít nhất một field');
    }
    return _write('form_fill', {'doc': _docId, 'values': values});
  }

  /// Thông tin mới nhất của tài liệu trong phiên (đọc qua đường
  /// chỉ-đọc trên cùng phiên ghi — gồm cờ dirty/undo/redo).
  DocEngineInfo refreshInfo() {
    _requireOpen();
    final raw = _session.executeReadOnly('doc_info', {'doc': _docId});
    return parseDocEngineInfo(jsonDecode(raw));
  }

  /// Danh sách field biểu mẫu của tài liệu ĐANG MỞ trong phiên ghi
  /// (`form_fields`, chỉ-đọc) — gồm cả giá trị vừa điền chưa lưu.
  List<DocEngineFormField> refreshFormFields() {
    _requireOpen();
    final raw = _session.executeReadOnly('form_fields', {'doc': _docId});
    return parseDocEngineFormFields(jsonDecode(raw));
  }

  /// Đóng tài liệu và huỷ phiên. Engine TỪ CHỐI đóng khi còn thay đổi
  /// chưa lưu trừ khi [discardUnsavedChanges] — sheet truyền true vì
  /// đóng sheet đồng nghĩa bỏ thay đổi chưa lưu (đã báo cho người dùng).
  /// Gọi nhiều lần chỉ đóng một lần; phiên luôn được huỷ ở finally.
  void close({bool discardUnsavedChanges = false}) {
    if (_closed) return;
    _closed = true;
    try {
      _session.close(_docId, discardChanges: discardUnsavedChanges);
    } finally {
      _session.dispose();
    }
  }
}

/// Mở phiên ghi Document Engine trên một file. Opener tiêm được để
/// test; mặc định đi qua cổng Tier 2 (DocumentEngineGate) như runner.
class DocEngineWriteService {
  DocEngineWriteService({DocWriteSessionOpener? opener})
    : _opener = opener ?? _gateOpener;

  final DocWriteSessionOpener _opener;

  static Future<DocWriteSession?> _gateOpener() async {
    final installer = await createEnginePackInstaller();
    final gate = DocumentEngineGate(
      installer: installer,
      operatingSystem: _operatingSystemName(),
    );
    final engine = await gate.tryLoad();
    if (engine == null) return null;
    return _LiveDocWriteSession(engine.createSession());
  }

  /// Tên hệ điều hành suy từ [defaultTargetPlatform] (web-safe; gate
  /// luôn đóng trên web/iOS như ở runner).
  static String _operatingSystemName() => switch (defaultTargetPlatform) {
    TargetPlatform.android => 'android',
    TargetPlatform.iOS => 'ios',
    TargetPlatform.linux => 'linux',
    TargetPlatform.windows => 'windows',
    TargetPlatform.macOS => 'macos',
    _ => 'unknown',
  };

  /// Mở [absolutePath] ở chế độ ghi; null khi engine vắng mặt. Lỗi mở
  /// (gồm needsPassword) ném nguyên vẹn sau khi huỷ phiên dở.
  Future<DocEngineWriteHandle?> openHandle(
    String absolutePath, {
    String? password,
  }) async {
    final session = await _opener();
    if (session == null) return null;
    try {
      final docId = session.open(absolutePath, password: password);
      return DocEngineWriteHandle._(session, docId);
    } on Object {
      session.dispose();
      rethrow;
    }
  }

  /// Đọc certificate tại [absolutePath] trong một phiên riêng. Trả null khi
  /// engine vắng mặt hoặc native symbol S4a chưa hỗ trợ. Password chỉ đi qua
  /// lần gọi này; không lưu vào handle, log hay kết quả.
  Future<DigitalIdInfo?> readDigitalId(
    String absolutePath,
    String password,
  ) async {
    _requireAbsoluteEnginePath(absolutePath, 'absolutePath');
    final session = await _opener();
    if (session == null) return null;
    try {
      return session.digitalIdInfo(absolutePath, password);
    } finally {
      session.dispose();
    }
  }

  /// Ký file nguồn thành một bản sao tại [outPath] bằng `sign_document`.
  /// Phiên này luôn mở [sourcePath] riêng và đóng với `discardChanges: true`;
  /// không dùng handle/undo của tài liệu đang mở ở sheet. [outPath] phải khác
  /// cả file nguồn lẫn file certificate để không thể ghi đè nguồn một cách
  /// vô tình. Trả null khi engine vắng mặt.
  Future<Object?> signDocumentCopy({
    required String sourcePath,
    required String digitalIdPath,
    required String outPath,
    required String password,
    String? sourcePassword,
  }) async {
    _requireAbsoluteEnginePath(sourcePath, 'sourcePath');
    _requireAbsoluteEnginePath(digitalIdPath, 'digitalIdPath');
    _requireAbsoluteEnginePath(outPath, 'outPath');
    if (p.equals(sourcePath, outPath) || p.equals(digitalIdPath, outPath)) {
      throw ArgumentError.value(
        outPath,
        'outPath',
        'Signed copy must not overwrite the source or digital ID',
      );
    }
    final session = await _opener();
    if (session == null) return null;
    int? docId;
    try {
      final openedDoc = session.open(sourcePath, password: sourcePassword);
      docId = openedDoc;
      try {
        return jsonDecode(
          session.executeWrite('sign_document', {
            'doc': openedDoc,
            'id': digitalIdPath,
            'out': outPath,
            'password': password,
          }),
        );
      } on DocEngineException catch (error) {
        // `sign_document` mở P12 qua tool layer: sai mật khẩu đến đây là
        // Command/InvalidArgs, không phải MobileError::WrongPassword.
        if (error.kind == DocEngineErrorKind.engine &&
            error.engineMessage.contains(
              'the digital ID password is incorrect',
            )) {
          throw DocEngineException(
            kind: DocEngineErrorKind.wrongPassword,
            engineMessage: error.engineMessage,
          );
        }
        rethrow;
      }
    } finally {
      try {
        final id = docId;
        if (id != null) session.close(id, discardChanges: true);
      } finally {
        session.dispose();
      }
    }
  }

  /// Gộp các file tại [paths] (ĐƯỜNG DẪN TUYỆT ĐỐI, tối thiểu 2 file)
  /// thành một PDF tại [outPath] tuyệt đối bằng `doc_combine` của
  /// engine. Tool chạy ở cấp PHIÊN (không cần tài liệu đang mở) nên
  /// method này mở phiên riêng rồi huỷ ngay sau khi chạy. Trả null
  /// khi engine vắng mặt; lỗi engine ném nguyên [DocEngineException].
  Future<Object?> combine(
    List<String> paths, {
    required String outPath,
  }) async {
    final session = await _opener();
    if (session == null) return null;
    try {
      return jsonDecode(
        session.executeWrite('doc_combine', {
          'paths': paths,
          'out': outPath,
        }),
      );
    } finally {
      session.dispose();
    }
  }
}

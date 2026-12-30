// Mã trạng thái C-ABI (in4up-doc-ffi) → lỗi Dart có khóa bản địa hoá.
// Engine không bao giờ ném chuỗi thô ra UI: Dart map mã trạng thái thành
// [DocEngineErrorKind] + [DocEngineException.messageKey] (câu tiếng Việt làm
// khóa tra `uiText` ở tầng app); chuỗi của engine chỉ giữ lại để chẩn đoán.

/// Loại lỗi của Document Engine, đủ cho UI chọn thông điệp mà không cần
/// đọc chuỗi của engine/trình nạp thư viện.
enum DocEngineErrorKind {
  /// Tham số sai/null, hoặc handle hỏng — thường là lỗi lập trình.
  invalidArgument,

  /// Engine từ chối/thất bại không thuộc các loại riêng dưới đây.
  engine,

  /// Engine panic (đã chặn ở shim bằng catch_unwind).
  panic,

  /// Không có tài liệu đang mở với id đó.
  noDocument,

  /// Tài liệu cần mật khẩu.
  needsPassword,

  /// Mật khẩu sai.
  wrongPassword,

  /// Không nạp được thư viện native (thiếu file, sai ABI, thiếu symbol…).
  libraryLoad,

  /// Tool không nằm trong whitelist chỉ-đọc của tầng Dart (PLAN-065 S3).
  notWhitelisted,

  /// Session đã huỷ nhưng vẫn gọi tiếp.
  sessionDisposed,

  /// Mã trạng thái lạ từ shim.
  unknown,
}

/// Ngoại lệ duy nhất của package — UI bắt rồi hiển thị [messageKey] qua
/// `context.uiText(...)`; [engineMessage] để ghi log/chẩn đoán.
class DocEngineException implements Exception {
  const DocEngineException({
    required this.kind,
    this.engineMessage = '',
  });

  final DocEngineErrorKind kind;

  /// Chuỗi gốc của engine hoặc lỗi nạp thư viện (để chẩn đoán, KHÔNG hiện
  /// thẳng cho người dùng).
  final String engineMessage;

  /// Khóa thông điệp tiếng Việt — tra bản dịch bằng `uiText` ở tầng app.
  String get messageKey => messageKeyForKind(kind);

  @override
  String toString() =>
      'DocEngineException(${kind.name}'
      '${engineMessage.isEmpty ? '' : ': $engineMessage'})';
}

/// Map mã trạng thái của shim (`IN4UP_DOC_*` trong rust/src/lib.rs) sang kind.
DocEngineErrorKind kindFromStatus(int code) => switch (code) {
      -1 => DocEngineErrorKind.invalidArgument,
      -2 => DocEngineErrorKind.engine,
      -3 => DocEngineErrorKind.panic,
      -4 => DocEngineErrorKind.noDocument,
      -5 => DocEngineErrorKind.needsPassword,
      -6 => DocEngineErrorKind.wrongPassword,
      _ => DocEngineErrorKind.unknown,
    };

/// Khóa thông điệp cho từng kind — viết một chỗ để UI/test dùng chung, tránh
/// chuỗi thô bay khắp nơi.
String messageKeyForKind(DocEngineErrorKind kind) => switch (kind) {
      DocEngineErrorKind.invalidArgument =>
        'Tham số truyền vào Document Engine không hợp lệ',
      DocEngineErrorKind.engine => 'Document Engine xử lý thất bại',
      DocEngineErrorKind.panic => 'Document Engine gặp lỗi nội bộ',
      DocEngineErrorKind.noDocument => 'Tài liệu chưa được mở',
      DocEngineErrorKind.needsPassword => 'Tài liệu này cần mật khẩu',
      DocEngineErrorKind.wrongPassword => 'Mật khẩu không đúng',
      DocEngineErrorKind.libraryLoad =>
        'Không nạp được thư viện Document Engine',
      DocEngineErrorKind.notWhitelisted =>
        'Công cụ này không nằm trong danh sách được phép',
      DocEngineErrorKind.sessionDisposed => 'Phiên Document Engine đã đóng',
      DocEngineErrorKind.unknown => 'Lỗi không xác định khi xử lý tài liệu',
    };

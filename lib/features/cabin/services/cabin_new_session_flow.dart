// CABIN-SESSION-RESET-001 (THƯ-48) — hợp đồng quyết định cho nút «Phiên mới».
//
// Tách thành logic THUẦN vì HUB (rà 30ea283, mục 1+3) yêu cầu:
//   • kết quả của luồng lưu phải RÕ, không đoán — "hủy/đóng sheet hoặc lưu thất
//     bại thì KHÔNG xóa nội dung, KHÔNG bắt đầu phiên mới, giữ khả năng lưu lại";
//   • có test HÀNH VI chạy thật. Sandbox không có Flutter SDK ⇒ widget test màn
//     Cabin không pump được, nên phần quyết định nằm ở đây và chạy bằng test
//     thuần Dart trong CI (`flutter test test/cabin/`).
//
// File này KHÔNG import Flutter ⇒ không plugin, không thiết bị.

/// Lựa chọn của người dùng trong dialog «Bắt đầu phiên mới?».
enum CabinNewSessionChoice { cancel, startNow, saveFirst }

/// Kết quả THẬT của luồng lưu phiên (`handleFinishedCabinSession`) — HUB mục 1:
/// `_checkPendingSession()` cũ trả `void` nên caller không biết đã lưu chưa.
enum CabinSaveOutcome {
  /// Không có phiên nào chờ lưu (chưa từng mở recorder, hoặc phiên rỗng bị
  /// `finish()` xóa theo hợp đồng CABIN-SAVE-001).
  none,

  /// Đã lưu xác nhận (`CabinSessionStore.save` trả về session).
  saved,

  /// Người dùng bấm «Bỏ phiên» — mất nội dung là Ý của họ, không phải tai nạn.
  discarded,

  /// Sheet đóng mà không lưu (quay lại vật lý, host không còn sống): phiên vẫn
  /// nằm trên đĩa ở trạng thái `unsaved` ⇒ còn mở lại được từ Thư viện.
  keptUnsaved,

  /// Lưu THẤT BẠI (hết dung lượng, quyền lưu trữ…). Không được coi là đã an toàn.
  failed,
}

/// Việc được phép làm sau khi đã dừng phiên và (có thể) chạy luồng lưu.
enum CabinNewSessionAction {
  /// Người dùng Hủy ⇒ không đụng gì.
  abort,

  /// Dọn vùng hiển thị + bắt đầu phiên mới: còn BẢN TRÊN ĐĨA (đã lưu, còn
  /// `unsaved` trong Thư viện, hoặc user vừa Bỏ phiên).
  proceed,

  /// KHÔNG xóa, KHÔNG bắt đầu — nội dung trên màn hình đang là bản duy nhất.
  /// Giữ nguyên để user sao chép / lưu lại bằng chính nút này.
  keepContent,
}

class CabinNewSessionFlow {
  const CabinNewSessionFlow._();

  /// Nguyên tắc: **không bao giờ âm thầm xóa** (THƯ-48) và **không hứa hộ**
  /// (HUB mục 2: dialog không được khẳng định "không có gì bị xóa" khi chưa có
  /// bằng chứng lưu bền vững).
  ///
  /// `captionsBackedOnDisk` = service xác nhận mọi caption đang hiển thị đều đã
  /// nằm trong journal của một phiên (`SttsCabinService.visibleContentBacked`),
  /// tức dọn màn hình không phá bản duy nhất.
  static CabinNewSessionAction decide({
    required CabinNewSessionChoice choice,
    required bool hasVisibleContent,
    required CabinSaveOutcome outcome,
    required bool captionsBackedOnDisk,
  }) {
    if (choice == CabinNewSessionChoice.cancel) return CabinNewSessionAction.abort;
    if (!hasVisibleContent) return CabinNewSessionAction.proceed;
    return switch (outcome) {
      // Đã lưu chính thức, hoặc user vừa Bỏ phiên (ý của họ) ⇒ an toàn dọn.
      CabinSaveOutcome.saved || CabinSaveOutcome.discarded =>
          CabinNewSessionAction.proceed,
      // Lưu hỏng ⇒ màn hình đang là bản duy nhất.
      CabinSaveOutcome.failed => CabinNewSessionAction.keepContent,
      // Còn trên đĩa (Thư viện, trạng thái `unsaved`) ⇒ "Bắt đầu ngay" an toàn;
      // nhưng user chọn "Lưu trước" mà chưa lưu xong ⇒ giữ để lưu lại.
      CabinSaveOutcome.keptUnsaved => choice == CabinNewSessionChoice.saveFirst
          ? CabinNewSessionAction.keepContent
          : CabinNewSessionAction.proceed,
      // Không có phiên nào vừa đóng.
      CabinSaveOutcome.none => captionsBackedOnDisk
          ? CabinNewSessionAction.proceed
          : CabinNewSessionAction.keepContent,
    };
  }
}

/// Chạy MỘT lần cho nhiều lời gọi đồng thời, mọi caller nhận CÙNG kết quả.
///
/// Khác `CoalescingAsyncAction` (packages/in4up_stt) ở chỗ có giá trị trả về —
/// luồng lưu phiên cần trả bằng chứng, không chỉ "đã xong". Dùng cho
/// `_checkPendingSession` (HUB mục 1: listener và nút có thể gọi đồng thời) và
/// chặn bấm «Phiên mới» hai lần liên tiếp.
class CabinSharedTask<T> {
  Future<T>? _running;

  bool get isRunning => _running != null;

  Future<T> runOnce(Future<T> Function() body) {
    final running = _running;
    if (running != null) return running;
    late final Future<T> operation;
    // `Future(...)` hẹn body chạy ở vi task sau ⇒ `_running` kịp gán trước khi
    // body bắt đầu, kể cả khi body completes ngay. Dọn cờ NGAY trong body
    // (không `.whenComplete` lên một future vứt đi — future đó sẽ ném lỗi
    // "unhandled" khi body fail).
    operation = Future<T>(() async {
      try {
        return await body();
      } finally {
        if (identical(_running, operation)) _running = null;
      }
    });
    _running = operation;
    return operation;
  }
}

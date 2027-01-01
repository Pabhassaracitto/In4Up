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
///
/// Hợp đồng: body khởi động **đồng bộ tới `await` đầu tiên**, nên `isRunning`
/// bật lên ngay trong lần bấm đầu và lượt bấm thứ hai (cùng vi task) chắc chắn
/// nhập chung — không có cửa sổ "đã gọi mà chưa chạy".
class CabinSharedTask<T> {
  Future<T>? _inFlight;
  bool _started = false;

  bool get isRunning => _started;

  /// Khởi động body **đồng bộ tới `await` đầu tiên** rồi mới gán future đang chạy.
  /// Vì vậy `isRunning` và việc nhập chung có hiệu lực ngay ở lần bấm thứ hai,
  /// kể cả khi hai caller đi liền nhau trong cùng một vi task.
  Future<T> runOnce(Future<T> Function() body) {
    final inFlight = _inFlight;
    if (_started && inFlight != null) return inFlight;
    _started = true;
    Future<T> operation;
    try {
      operation = body();
    } catch (error, stack) {
      operation = Future<T>.error(error, stack);
    }
    late final Future<T> tracked;
    tracked = operation.whenComplete(() {
      // So theo danh tính: nếu đã có lượt mới chạy thì không được xóa nhầm cờ.
      if (identical(_inFlight, tracked)) {
        _inFlight = null;
        _started = false;
      }
    });
    _inFlight = tracked;
    return tracked;
  }
}

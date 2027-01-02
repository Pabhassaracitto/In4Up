// CABIN-SESSION-RESET-001 (THƯ-48) — hợp đồng quyết định cho nút «Phiên mới».
//
// Tách thành logic THUẦN vì HUB (rà 30ea283, mục 1+3) yêu cầu:
//   • kết quả của luồng lưu phải RÕ, không đoán — "hủy/đóng sheet hoặc lưu thất
//     bại thì KHÔNG xóa nội dung, KHÔNG bắt đầu phiên mới, giữ khả năng lưu lại";
//   • có test HÀNH VI chạy thật. Sandbox không có Flutter SDK ⇒ widget test màn
//     Cabin không pump được, nên phần quyết định nằm ở đây và chạy bằng test
//     thuần Dart trong CI (`flutter test test/cabin/`).
//
// File này chỉ import **model dữ liệu thuần** (`cabin_session.dart` →
// `flutter/foundation` để `@immutable`): không plugin, không platform channel,
// không thiết bị ⇒ `flutter test test/cabin/` chạy trực tiếp, kể cả với store và
// recorder thật (round 5, HUB: "test tương tác với phần đã nhập, không chỉ kiểm
// source hoặc analyze").
import '../models/cabin_session.dart';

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

  /// Người dùng bấm «Bỏ phiên» trong sheet, **có chứng cứ theo đúng session id**
  /// (round 4, HUB mục 2: không được suy ra discarded chỉ vì đĩa không có record —
  /// thiếu record có thể là phiên chưa kịp ghi hoặc lỗi bị tầng dưới che).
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
  /// `unsaved` trong Thư viện, hoặc user Bỏ phiên có chứng cứ).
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
      // Đã lưu chính thức ⇒ an toàn dọn.
      CabinSaveOutcome.saved => CabinNewSessionAction.proceed,
      // "Bỏ phiên" CÓ CHỨNG CỨ theo đúng session (round 4, HUB mục 2): user bấm
      // Bỏ ngay trong sheet ⇒ ý của họ, dọn được. Nhưng nếu user chọn «Lưu trước»
      // mà kết cục là Bỏ ⇒ hai ý định mâu thuẫn, chọn đường an toàn: giữ chữ.
      CabinSaveOutcome.discarded =>
          choice == CabinNewSessionChoice.saveFirst
              ? CabinNewSessionAction.keepContent
              : CabinNewSessionAction.proceed,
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

/// Trạng thái của phiên vừa đóng **trên đĩa**, đọc từ `CabinSessionStore.list()`
/// (không có import Flutter ⇒ test được chính sách bằng chứng mà không cần plugin).
enum CabinDiskRecord {
  /// Không tìm thấy record nào mang id của phiên.
  absent,

  /// Có record, trạng thái đã lưu chính thức.
  saved,

  /// Có record, còn `unsaved` (mở lại được từ Thư viện).
  stillUnsaved,

  /// Có record nhưng phiên chưa đóng thật.
  notClosed,

  /// Không đọc được đĩa (lỗi I/O) ⇒ coi như không có bằng chứng.
  unreadable,
}

/// Dựng kết quả **có chứng cứ** cho [CabinNewSessionFlow.decide] — round 4,
/// HUB mục 2: "việc không tìm thấy không tự chứng minh có thao tác Bỏ".
class CabinSaveEvidence {
  const CabinSaveEvidence._();

  /// Ánh xạ "đĩa nói gì về phiên này" → [CabinDiskRecord].
  ///
  /// Đặt ở file thuần để **cả UI lẫn test integration dùng chung một chính sách**
  /// (round 5): test chạy `CabinSessionStore.list()` thật rồi đưa kết quả vào đây,
  /// không sao chép logic sang chỗ khác.
  static CabinDiskRecord diskRecordFor(
      CabinSession closing, Iterable<CabinSession> onDisk) {
    for (final session in onDisk) {
      if (session.id != closing.id) continue;
      return switch (session.status) {
        CabinSessionStatus.saved => CabinDiskRecord.saved,
        CabinSessionStatus.unsaved => CabinDiskRecord.stillUnsaved,
        // Chưa đóng thật ⇒ chưa có bản ổn định trên đĩa.
        CabinSessionStatus.recording => CabinDiskRecord.notClosed,
      };
    }
    return CabinDiskRecord.absent;
  }

  /// `provenPerSession` = kết quả luồng lưu ghi **theo đúng session id**
  /// (`discarded`/`failed`…); `null` = không có kết quả nào cho phiên này.
  /// `flowOutcome` = kết quả tổng của lượt chạy save flow (có thể thuộc phiên
  /// khác vì listener cạnh tranh) ⇒ chỉ dùng để thiên về an toàn (`failed`).
  static CabinSaveOutcome from({
    required bool hasClosingSession,
    required CabinDiskRecord disk,
    required CabinSaveOutcome? provenPerSession,
    required CabinSaveOutcome flowOutcome,
    required bool captionsBackedOnDisk,
  }) {
    if (!hasClosingSession) {
      // Chưa từng mở recorder: chỉ còn chữ trên màn hình ⇒ phải có journal thật.
      return captionsBackedOnDisk
          ? CabinSaveOutcome.keptUnsaved
          : CabinSaveOutcome.none;
    }
    // Không có bằng chứng riêng cho phiên này: nếu save flow báo lỗi thì càng
    // phải giữ nội dung, còn lại coi như chưa lưu.
    final fallback = flowOutcome == CabinSaveOutcome.failed
        ? CabinSaveOutcome.failed
        : CabinSaveOutcome.none;
    return switch (disk) {
      CabinDiskRecord.saved => CabinSaveOutcome.saved,
      CabinDiskRecord.stillUnsaved => CabinSaveOutcome.keptUnsaved,
      CabinDiskRecord.notClosed ||
      CabinDiskRecord.unreadable =>
        provenPerSession ?? fallback,
      // ĐĨA KHÔNG CÓ RECORD: chỉ được là `discarded` khi chính user bấm «Bỏ
      // phiên» cho ĐÚNG id này (có chứng cứ). Không thì = chưa lưu ⇒ giữ chữ.
      CabinDiskRecord.absent => switch (provenPerSession) {
          CabinSaveOutcome.discarded => CabinSaveOutcome.discarded,
          CabinSaveOutcome.failed => CabinSaveOutcome.failed,
          _ => fallback,
        },
    };
  }
}

/// Kết cục của một lượt chạy luồng «Phiên mới» (để UI biết đường báo về).
enum CabinNewSessionResult {
  /// User Hủy / đóng dialog, hoặc state không còn hợp lệ ⇒ **không dừng, không
  /// lưu, không xin quyền, không start, không xóa** (round 4, HUB mục 1).
  aborted,

  /// Có bước chặn giữa đường (mất `mounted` sau khi đã dừng) ⇒ dừng ở đây,
  /// không start, không dọn.
  stoppedHalfway,

  /// Chưa có bằng chứng lưu ⇒ giữ nguyên nội dung trên màn hình.
  keptContent,

  /// Start thất bại (thiếu quyền, lỗi engine, thiếu model) ⇒ service KHÔNG dọn
  /// vùng hiển thị, chữ cũ còn nguyên; `lastError` giải thích bằng banner.
  startFailed,

  /// Phiên mới đã mở và service dọn vùng hiển thị lúc đó.
  started,
}

/// Toàn bộ thứ tự thao tác của nút «Phiên mới», tách khỏi Widget để **test hành
/// vi được thật** (round 4, HUB mục 1: "test hành vi luồng màn hình/service fake
/// … không chỉ test `decide` thuần").
///
/// Sandbox không pump được `LiveCabinScreen` (permission/record/path_provider),
/// nên thay vì chỉ quét chuỗi nguồn, UI chỉ còn là adapter mỏng gọi [run] và test
/// truyền fake ghi lại ĐÚNG danh sách lời gọi — nhờ đó chứng minh được:
///   Hủy ⇒ `stop` / `saveFlow` / `readEvidence` / `ensurePermission` / `start`
///   đều KHÔNG được gọi, và state của service fake giữ nguyên.
///
/// File này vẫn KHÔNG import Flutter.
class CabinNewSessionRunner {
  const CabinNewSessionRunner._();

  static Future<CabinNewSessionResult> run({
    required bool live,
    required bool hasVisibleContent,
    required Future<CabinNewSessionChoice?> Function() askChoice,
    required Future<void> Function() stopRecording,
    required Future<CabinSaveOutcome> Function() runSaveFlow,
    required Future<CabinSaveOutcome> Function(CabinSaveOutcome flowOutcome)
        readEvidence,
    required bool Function() captionsBackedOnDisk,
    required bool Function() stillMounted,
    required Future<bool> Function() ensurePermission,
    required Future<bool> Function() startNewSession,
    required void Function() onKeepContent,
    required void Function() onStarted,
  }) async {
    var choice = CabinNewSessionChoice.startNow;
    if (live || hasVisibleContent) {
      // Đóng dialog bằng back ⇒ coi như Hủy, không phải "Bắt đầu ngay".
      choice = await askChoice() ?? CabinNewSessionChoice.cancel;
    }
    // Round 4 (HUB mục 1): HỦY phải return TRƯỚC mọi stop/lưu/quyền/start.
    if (choice == CabinNewSessionChoice.cancel) {
      return CabinNewSessionResult.aborted;
    }
    var flow = CabinSaveOutcome.none;
    if (live) {
      await stopRecording();
      if (!stillMounted()) return CabinNewSessionResult.stoppedHalfway;
    }
    if (choice == CabinNewSessionChoice.saveFirst) {
      flow = await runSaveFlow();
      if (!stillMounted()) return CabinNewSessionResult.stoppedHalfway;
    }
    final outcome = await readEvidence(flow);
    switch (CabinNewSessionFlow.decide(
      choice: choice,
      hasVisibleContent: hasVisibleContent,
      outcome: outcome,
      captionsBackedOnDisk: captionsBackedOnDisk(),
    )) {
      case CabinNewSessionAction.abort:
        return CabinNewSessionResult.aborted;
      case CabinNewSessionAction.keepContent:
        onKeepContent();
        return CabinNewSessionResult.keptContent;
      case CabinNewSessionAction.proceed:
        break;
    }
    if (!await ensurePermission()) return CabinNewSessionResult.aborted;
    if (!await startNewSession()) return CabinNewSessionResult.startFailed;
    onStarted();
    return CabinNewSessionResult.started;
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

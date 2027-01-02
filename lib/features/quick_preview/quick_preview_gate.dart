// lib/features/quick_preview/quick_preview_gate.dart
//
// PLAN-065 S3 — máy quyết định THUẦN DART cho Quick Preview (thẻ kính nổi
// trên app khác khi mở file PDF/Office lúc In4Up đang ở nền).
//
// Vì sao quyết định nằm ở Dart dù điểm chặn thật là native: theo khuôn
// XLAT-SCR-003 của bong bóng dịch màn hình, mọi quyết định "thiếu quyền thì
// làm gì" phải có máy bắt chạy trong CI, mà Kotlin chưa có CI biên dịch đầy
// đủ cho logic nghiệp vụ. `QuickPreviewOverlayService` (Kotlin) hiện thực
// đúng các điều kiện dưới đây ở điểm chặn warm-intent trong MainActivity;
// invariant test khoá hai bên dùng chung danh sách đuôi tệp và cùng một
// hằng số quyền — lệch một phía là test đỏ.
//
// Luật (đừng đảo, mỗi luật có lý do):
//   1. Nền tảng không có overlay toàn hệ thống (iOS/desktop/web)
//      → `openDirectly` (tính năng tự ẩn, INV 2).
//   2. Thiếu SYSTEM_ALERT_WINDOW → `openDirectly`. KHÔNG bao giờ tự xin
//      quyền ở đây: quyền chỉ được xin từ nơi có giải thích sẵn (thẻ Cài
//      đặt của bong bóng dịch dùng CÙNG một quyền hệ thống).
//   3. Intent lạnh (cold start, app chưa chạy) → `openDirectly`. Engine còn
//      đang dựng và chưa có "app nguồn" để thẻ nổi lên trên một cách chắc
//      chắn; đường mở thẳng hiện nay giữ nguyên độ tin cậy.
//   4. Tệp ngoài PDF/Office → `openDirectly` (âm thanh/video/văn bản thuần
//      mở thẳng như PSRC-222, đúng phạm vi lát).
//   5. Còn lại → `showCard`.

/// Hành động cho một lần mở tệp từ ngoài app.
enum QuickPreviewDecision {
  /// Giơ thẻ kính trên app nguồn; vuốt lên/chạm mới vào reader.
  showCard,

  /// Không giơ thẻ: mở thẳng bằng đường PSRC-222 hiện có.
  openDirectly,
}

/// Cổng quyết định Quick Preview — thuần Dart, không plugin/context.
class QuickPreviewGate {
  const QuickPreviewGate._();

  /// Đuôi tệp được giơ thẻ: PDF + Office mở được qua PSRC-222 router
  /// (`.docx` → textDocument, `.pptx` và biến thể → slides).
  ///
  /// PHẢI khớp `DOCUMENT_EXTENSIONS` trong `QuickPreviewOverlayService.kt`
  /// — invariant test đọc cả hai file và bắt buộc trùng tập hợp.
  static const Set<String> documentExtensions = <String>{
    'pdf',
    'docx',
    'pptx',
    'pptm',
    'ppsx',
    'potx',
    'potm',
  };

  /// Tệp này có thuộc nhóm PDF/Office được giơ thẻ không (theo đuôi tên).
  static bool isDocumentDisplayName(String displayName) {
    final dot = displayName.lastIndexOf('.');
    if (dot < 0 || dot == displayName.length - 1) return false;
    final ext = displayName.substring(dot + 1).trim().toLowerCase();
    return documentExtensions.contains(ext);
  }

  /// Quyết định cho một lần mở tệp.
  ///
  /// [platformSupported]: Android có `SYSTEM_ALERT_WINDOW` (xem
  /// `QuickPreviewChannel.platformSupported` — iOS/web/desktop tự ẩn).
  /// [warmIncoming]: intent tới khi app ĐÃ chạy (điểm chặn native báo).
  static QuickPreviewDecision resolve({
    required bool platformSupported,
    required bool overlayGranted,
    required bool warmIncoming,
    required String displayName,
  }) {
    if (!platformSupported) return QuickPreviewDecision.openDirectly;
    if (!overlayGranted) return QuickPreviewDecision.openDirectly;
    if (!warmIncoming) return QuickPreviewDecision.openDirectly;
    if (!isDocumentDisplayName(displayName)) {
      return QuickPreviewDecision.openDirectly;
    }
    return QuickPreviewDecision.showCard;
  }
}

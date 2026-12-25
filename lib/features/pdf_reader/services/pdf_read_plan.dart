// S1 (PDF-STUDY-EXPORT-001 · THƯ-41) — kế hoạch trang cho "PDF đọc".
//
// Thuần Dart, không đụng pdfrx/đĩa: quyết định trang nào được xuất, theo thứ tự
// tài liệu, và đếm số trang bị cắt bởi trần. Tách riêng để test trên host VM.

/// Trần số trang cho PDF đọc. Ghi từng trang xuống đĩa nên RAM không tăng theo
/// số trang; trần này chặn thời gian và dung lượng tệp. Đề xuất ban đầu — chờ
/// Owner xác nhận sau khi đo máy thật.
const int kPdfReadMaxPages = 200;

final class PdfReadPlan {
  const PdfReadPlan({required this.pages, required this.omittedCount});

  /// Chỉ số trang 0-based, đúng thứ tự tài liệu.
  final List<int> pages;

  /// Số trang bị cắt bởi trần (0 nếu đủ trang).
  final int omittedCount;

  bool get isTruncated => omittedCount > 0;
}

/// Mọi trang theo thứ tự, cắt ở [maxPages]. Trang âm/tổng bằng 0 ⇒ kế hoạch rỗng.
PdfReadPlan planReadPdfPages({
  required int totalPages,
  int maxPages = kPdfReadMaxPages,
}) {
  if (totalPages <= 0) {
    return const PdfReadPlan(pages: <int>[], omittedCount: 0);
  }
  final cap = maxPages < 0 ? 0 : maxPages;
  final take = totalPages < cap ? totalPages : cap;
  return PdfReadPlan(
    pages: List<int>.generate(take, (i) => i, growable: false),
    omittedCount: totalPages - take,
  );
}

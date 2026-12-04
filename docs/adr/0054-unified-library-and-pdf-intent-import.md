# ADR-0054 — Hợp nhất luồng nhập tài liệu/âm thanh, Smart PDF Intent và điều hướng thư viện không phá hủy

Trạng thái: Đã chấp thuận (2026-11-24)
Tham chiếu: `docs/plans/PLAN-056-unified-library-import-hub.md`, ADR-0002 (i18n), ADR-0009 (OCR), ADR-0030 (Read Settings)

## Bối cảnh

Trước ADR này:
1. Các điểm nhập tài liệu ở tab **Đọc** (`ReadLibraryScreen`, `LibraryAddSheet`, tab `Thiết bị`, `TextLibraryDrawer`) chia tách bộ lọc đuôi tệp văn bản (`txt, docx, md, srt, lrc, json`) khỏi `pdf`, khiến tệp `.pdf` bị khóa mờ trong trình chọn tệp văn bản và ngược lại. Một số nhánh mở tệp trực tiếp từ đường dẫn cache của `file_picker` nên dễ gặp lỗi mất tệp (`FPDF_ER_FILE:2` / `ENOENT`) sau khi hệ điều hành thu hồi bộ nhớ tạm.
2. Mọi tệp `.pdf` khi chọn đều bị đẩy cứng vào `PdfReaderScreen` (xem trang cố định), dù nhiều người học chỉ muốn rút lớp chữ của PDF sang **Text Studio (`ReadMode`)** để phân tích CEFR/từ loại, tra từ nhanh, hiện IPA và dịch song ngữ theo dòng.
3. Nút «Xem tất cả» ở `QuickLibrarySheet` và `QuickAudioSheet` lần lượt gọi `TextProvider.clearText()` và `PlayerProvider.clearCurrentSong()` để lộ màn thư viện rỗng phía dưới, làm đứt ngang tài liệu đang đọc hoặc bài âm thanh đang phát.

## Quyết định

1. **Một cổng nhập tài liệu thống nhất (`UnifiedReadImportService`)**:
   - Trình chọn tệp mặc định cho phép chọn đồng thời cả văn bản lẫn PDF (`pdf, txt, docx, md, markdown, srt, lrc, json`), vẫn giữ đường lọc riêng khi người dùng chủ động bấm lối tắt chuyên biệt.
   - Mọi tệp cục bộ được sao chép bền vững vào thư mục tài liệu của ứng dụng (`in4up_texts/` cho văn bản, `in4up_pdfs/` cho PDF) trước khi nạp hoặc ghi vào `RecentFilesService`.

2. **Bảng hỏi ý định mở PDF thông minh (`PdfImportIntentSheet`)**:
   - Ngay sau khi kiểm tra an toàn tệp (`inspectPdfForOpen`), hệ thống chạy thăm dò nhanh tối đa 5 trang phân bố đều (`pdfTextLayerProbePages` + `classifyPdfTextLayer`) để xác định PDF có sẵn lớp chữ (`textLayer`) hay là bản chụp (`scanned`).
   - Người dùng được chọn rõ giữa:
     - **Đọc nguyên bản trang PDF (`PdfReaderScreen`)**; hoặc
     - **Trích xuất thành Văn bản học sâu (`ReadMode`)**: trích xuất toàn văn qua `PdfTextExtractor.extractFullText` (nếu có lớp chữ) và lưu thành tệp `.txt` bền vững để lần mở sau tức thì, hoặc chuyển sang `PdfReaderScreen` mở sẵn bảng quét OCR hàng loạt (`PdfOcrSheet`) nếu là PDF scan (tuân thủ ADR-0009: OCR luôn qua bước xem trước/chỉnh sửa, không nạp mù).
   - Cho phép bật «Nhớ lựa chọn này cho lần sau» trong `SharedPreferences`, kèm khả năng đổi/đặt lại bất kỳ lúc nào.

3. **Điều hướng Thư viện Đọc & Nghe không phá hủy phiên hiện tại**:
   - Cấm dùng `clearText()` hoặc `clearCurrentSong()` làm cơ chế điều hướng về thư viện.
   - Khi mở thư viện trong lúc đang có bài đọc (`tp.hasLyrics`) hoặc bài nghe (`player.currentSongPath != null`), đẩy `ReadLibraryScreen(showBackButton: true)` hoặc `ListenLibraryScreen(showBackButton: true)` như một route có nút quay lại, đồng thời hiển thị thẻ **«Đang đọc» / «Đang phát»** ngay đầu thư viện để quay về phiên học bằng 1 chạm.

4. **Hợp nhất nhập âm thanh (`UnifiedAudioImportService`)**:
   - Hỗ trợ chọn một hoặc nhiều tệp âm thanh trong cùng một thao tác (`allowMultiple: true`), sao lưu bền vững qua `AudioImportService`, và tự động gắn tệp lời `.lrc` / `.srt` cùng tên nếu tồn tại trong cùng thư mục nguồn.

## Hệ quả

- **Tích cực**: Xóa bỏ hoàn toàn lỗi không thấy tệp `.pdf` khi nhập tài liệu, chấm dứt tình trạng mất bài đang đọc/đang nghe khi mở thư viện đổi bài, và nối liền mạch kho sách PDF vào pipeline học sâu của `ReadMode`.
- **Ràng buộc bảo toàn**: Giữ nguyên hàm `inspectPdfForOpen` tại `ReadLibraryScreen` và `PdfReaderScreen` (hợp đồng `AUDIT-1.21.0 #4`), giữ nguyên cấu trúc nhóm gập không animation trong `ReadSettingsSheet` (ADR-0030), và giữ nguyên bố cục đáp ứng màn hẹp của `AudioLibraryDrawer`.

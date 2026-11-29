# PLAN-056 — Hợp nhất Thư viện & Luồng Nhập tài liệu / Âm thanh (Apple HIG Hub)

Trạng thái: Đang thực thi (`READ-IMPORT-001` · `LISTEN-LIB-UNIFY-001` · `MEDIA-HUB-003`)
Ngày lập: 2026-11-24
ADR liên quan: `docs/adr/0054-unified-library-and-pdf-intent-import.md`

## 1. Bối cảnh & Vấn đề cốt lõi

Qua rà soát toàn bộ bề mặt **Đọc** và **Nghe**, hai nguyên nhân kiến trúc gây đứt gãy trải nghiệm người dùng:

1. **Phân mảnh luồng nhập tài liệu & PDF bị chặn ở ô chọn file văn bản**:
   - `ReadLibraryScreen`, `LibraryAddSheet`, tab `Thiết bị` và `TextLibraryDrawer` tách cứng 2 nút «File văn bản» (`txt, lrc, srt, md, docx, json`) và «File PDF» (`pdf`), khiến người dùng bấm chọn file từ thiết bị thấy tệp `.pdf` bị làm mờ/không chọn được.
   - Tệp PDF/văn bản mở từ `TextLibraryDrawer` dùng đường dẫn tạm của `file_picker` thay vì sao lưu bền vững vào thư mục ứng dụng (`in4up_texts` / `in4up_pdfs`), dẫn tới lỗi mất file khi hệ điều hành dọn cache.
   - Khi chọn tệp `.pdf`, ứng dụng ép đẩy thẳng sang `PdfReaderScreen` mà không hỏi ý định người học: **đọc nguyên bản trang PDF** hay **trích xuất chữ sang Text Studio (`ReadMode`)** để tô màu ngữ pháp/độ khó, hiện IPA và dịch song ngữ từng dòng.

2. **Về thư viện làm đứt phiên Đọc / Nghe đang chạy**:
   - `QuickLibrarySheet` gọi `tp.clearText()` và `QuickAudioSheet` gọi `player.clearCurrentSong()` chỉ để lộ màn thư viện nền, vô tình xóa mất văn bản đang đọc hoặc cắt ngang bài nghe đang phát.
   - Khi đang đọc dở hoặc nghe dở, thiếu thanh **«Đang đọc tiếp» / «Đang phát tiếp»** kiểu Apple Books / Apple Music trong màn thư viện chính để quay lại đúng vị trí bằng 1 chạm.

## 2. Kiến trúc thực thi 3 Pha

### Pha 1 — `READ-IMPORT-001`: Unified Read Import + Smart PDF Intent + 1-Tap Read Library
- **`UnifiedReadImportService`** (`lib/screens/read_mode/services/unified_read_import_service.dart`):
  - Một danh sách đuôi tệp chuẩn duy nhất `kUnifiedReadExtensions = ['pdf', 'txt', 'docx', 'md', 'markdown', 'srt', 'lrc', 'json']`.
  - Sao lưu bền vững mọi tệp nhập vào `in4up_texts/` hoặc `in4up_pdfs/` (tránh lỗi cache `file_picker` bị xóa).
  - Thăm dò nhanh lớp chữ PDF (`pdfTextLayerProbePages` + `classifyPdfTextLayer`, chỉ đọc tối đa 5 trang mẫu phân bố đều) để phân loại `PdfTextLayerKind.textLayer` hay `PdfTextLayerKind.scanned`.
- **`PdfImportIntentSheet`** (`lib/screens/read_mode/widgets/pdf_import_intent_sheet.dart`):
  - Hiển thị rõ tên tệp, số trang và huy hiệu trạng thái lớp chữ (*Có sẵn lớp chữ* / *Bản chụp scan*).
  - Hai lựa chọn ngang quyền:
    1. **Mở nguyên bản trang PDF (`PdfReaderScreen`)** — giữ nguyên dàn trang, mục lục, tìm kiếm và chú thích trên trang.
    2. **Trích xuất thành Văn bản học sâu (`ReadMode`)** — nếu có lớp chữ thì trích xuất tức thì qua `PdfTextExtractor.extractFullText` (có thanh tiến độ theo trang) rồi nạp thẳng vào `TextProvider` + lưu bản `.txt` bền vững; nếu là PDF scan thì mở `PdfReaderScreen` kèm luồng quét OCR hàng loạt (`PdfOcrSheet` / `runPdfOcrBatchFlow`).
  - Tùy chọn **«Nhớ lựa chọn này cho lần sau»** (lưu `SharedPreferences`, có thể đặt lại về *Luôn hỏi* ngay trong `PdfImportIntentSheet` hoặc nhóm cài đặt đọc).
- **Điều hướng Thư viện Đọc không phá hủy phiên đọc**:
  - `QuickLibrarySheet` mở `ReadLibraryScreen(showBackButton: true)` thay vì gọi `tp.clearText()`.
  - `TextLibraryDrawer` có lối mở thẳng `ReadLibraryScreen(showBackButton: true)` 1 chạm và hợp nhất nút nhập tài liệu.
  - `ReadLibraryScreen` hiển thị thẻ **«Đang đọc»** (Apple Books style) khi `tp.hasLyrics == true` để chạm quay về bài đang đọc ngay lập tức.

### Pha 2 — `LISTEN-LIB-UNIFY-001`: Unified Audio Import + Non-destructive Listen Library
- **`UnifiedAudioImportService`** (`lib/screens/listen_mode/services/unified_audio_import_service.dart`):
  - Hợp nhất chọn 1 hoặc nhiều file âm thanh (`allowMultiple: true`), tự động sao lưu bền vững qua `AudioImportService.instance.ensurePersistent`.
  - Tự động phát hiện tệp lời phụ đề đi kèm cùng tên (`.lrc` / `.srt` nằm cạnh file gốc) để gắn sẵn nếu có.
  - Nếu chọn 1 bài → phát ngay + nạp lời đi kèm (nếu có); nếu chọn nhiều bài → tạo hàng đợi phát (`player.startQueue`) mượt mà.
- **Điều hướng Thư viện Nghe không cắt nhạc**:
  - `ListenLibraryScreen` hỗ trợ `showBackButton` (giống `ReadLibraryScreen`) và hiển thị thẻ **«Đang phát»** ở đầu màn khi `player.currentSongPath != null`, kèm lối tắt mở nhanh nguồn **Drive · YouTube · Pháp thoại**.
  - `QuickAudioSheet` («Xem tất cả thư viện») push `ListenLibraryScreen(showBackButton: true)` thay vì gọi `player.clearCurrentSong()`, giữ nhạc phát liên tục không ngắt quãng.

### Pha 3 — `MEDIA-HUB-003`: Tinh gọn Drawer + Chuẩn hóa HIG & Đa ngôn ngữ 8 Locale
- Hợp nhất các nút chọn file trùng lặp trong `LibraryAddSheet`, tab `Thiết bị`, `TextLibraryDrawer` và `AudioLibraryDrawer` về hai service chuẩn.
- Đảm bảo 100% nhãn UI mới tuân thủ Quy tắc vàng #5 (`tool/priority_native_pack.json` đủ 8 ngôn ngữ `en, hi, zh, zh_TW, si, my, th, ja` → sinh lại `generated_priority_native_pack.dart`), cỡ chữ `>= 11sp`, vùng chạm `>= 40dp`, và không dùng widget co giãn gây nháy đen trên GPU di động.

## 3. Tiêu chí nghiệm thu & Kiểm chứng

- Unit test cho phân loại lựa chọn PDF, lưu/đặt lại tùy chọn mặc định PDF, chuẩn hóa danh sách đuôi tệp và phát hiện tệp `.lrc/.srt` đi kèm audio.
- Widget & contract test khóa chặt:
  - Không còn `tp.clearText()` trong `QuickLibrarySheet` hay `player.clearCurrentSong()` trong `QuickAudioSheet`.
  - Mọi hợp đồng cũ (`PSRC-246`, `PSRC-247`, `PSRC-236`, `AUDIT-1.21.0 #4`, `AudioLibraryDrawer` màn hẹp `262.4px`) giữ nguyên xanh 100%.
  - Độ phủ 8 ngôn ngữ trong `priority_native_pack.json` khớp tuyệt đối với `generated_priority_native_pack.dart`.

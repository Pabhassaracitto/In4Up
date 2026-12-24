# THƯ-41 · PDF-STUDY-EXPORT-001 — Báo cáo khảo sát (bước 1)

> Mã việc: `PDF-STUDY-EXPORT-001` · Nhánh: `arena/84a68405-in4up` · PR #394
> Phạm vi báo cáo này: **khảo sát và đề xuất lát cắt**. Chưa sửa code xuất PDF.
> Lý do: sandbox không có Flutter/Dart SDK, không tải được package pub (pub.dev
> ngoài danh sách host được phép), nên không thể biên dịch hay chạy test Dart.
> Viết code không biên dịch được sẽ làm đỏ CI — không đáng.

## 1. Hiện trạng (đo trên `arena/01a0251e-in4up` @ `f6b588f`)

| Thành phần | Vị trí | Thực tế |
|---|---|---|
| Nút xuất trong UI | `lib/features/pdf_reader/widgets/pdf_export_row.dart` | Bốn nút: JSON, XFDF, «PDF ảnh», Nhập JSON. Không có nút xuất nội dung học. |
| Dịch vụ xuất | `lib/features/pdf_reader/services/pdf_export_service.dart` | Chỉ xuất **annotation** (highlight/ghi chú). Trần `kPdfSnapshotMaxPages = 24`, chỉ các trang có chú thích. |
| Bộ ghi PDF | `services/pdf_snapshot_pdf_writer.dart` | Tự viết, **không có Font** (không có `/Font`, không có `Tj`). Mỗi trang là một ảnh XObject. ⇒ **không tạo được text chọn/tìm được** và **không in được Unicode tiếng Việt**. |
| Quét OCR nhiều trang | `services/pdf_batch_ocr.dart` | Trả về `PdfBatchOcrOutcome` **trong bộ nhớ**; không ghi đĩa. Các trang nối bằng `\n\n`. Không có lưu trữ bền vững nào trên nhánh nền. |
| Dịch theo câu | `models/pdf_page_translation.dart` | Có `bounds` (từ `PdfSentenceCue`), nhưng với OCR `bounds = Rect.zero` ⇒ **không ghép cặp đáng tin** cho trang scan. |
| Phụ đề / căn chỉnh | THƯ-38 (#386) | Chưa thấy schema cặp gốc–dịch đã land trên nhánh nền. |

## 2. Kết luận chính

1. **Không có dữ liệu để xuất “tài liệu học hoàn chỉnh”** trên nhánh nền: OCR nhiều
   trang không được lưu bền vững, nên không thể xuất đủ trang theo thứ tự sau khi
   đóng app. Phần này phụ thuộc THƯ-40 (#393, đang DRAFT, nhánh `arena/2a482cb7-in4up`).
   Không nhân đôi pipeline quét; đề xuất **định nghĩa một giao diện đọc** (`PdfStudyPageSource`)
   để PDF-STUDY-EXPORT-001 đọc trang đã quét qua giao diện đó.
2. **Bản văn bản (text layer) cần font nhúng.** Bộ ghi tự viết hiện tại không làm
   được. Hai hướng:
   - (a) Nhúng một font TTF có hỗ trợ tiếng Việt (ví dụ Noto Sans, OFL) và
     tự viết `/Type0` + `CIDFontType2` + `ToUnicode`. Không thêm package; nhưng
     phải kiểm đầy đủ subset và font size. Ước lượng: lớn, cần QA trên máy thật.
   - (b) Dùng package `pdf` (MIT) của pub. Dễ hơn nhưng **thêm dependency lớn** —
     theo đề bài phải **báo HUB trước khi tích hợp**, và phải có so sánh APK/RAM.
   Khuyến nghị: (a) nếu HUB chấp nhận font trong asset; nếu không, (b) sau khi HUB duyệt.
3. **Bản ảnh (PDF ảnh)** làm được ngay bằng `pdf_snapshot_pdf_writer.dart` đã có,
   mở rộng từ "trang có chú thích" sang "mọi trang đã quét", có tiến độ và hủy.
   Đây là lát cắt an toàn nhất để làm trước. Ghi rõ: **không có chữ chọn được**.
4. **Song ngữ trên–dưới / hai cột:** chỉ làm khi cặp đến từ nguồn có căn chỉnh
   tin cậy (phụ đề có timestamp hoặc cặp câu có `bounds`). Trang OCR: hiển thị đơn,
   báo rõ “thiếu cặp”.
5. **CEFR / từ loại:** hiện **không có dữ liệu** nào được gắn với tài liệu trong
   pipeline xuất. Theo thư: đưa nhãn “chưa hỗ trợ”, không tạo phân loại giả.
   Đề xuất đầu vào có cấu trúc (`PdfStudyTokenInfo?` theo trang, mặc định `null`).

## 3. Đề xuất lát cắt (theo thứ tự rủi ro tăng dần)

| Lát | Nội dung | Phụ thuộc | Trạng thái |
|---|---|---|---|
| S1 | Mở rộng bản ảnh: mọi trang có dữ liệu (không chỉ trang có chú thích), trần cấu hình được, tiến độ, hủy, ghi tạm + chia sẻ | Không | Có thể làm khi có Flutter SDK |
| S2 | Giao diện `PdfStudyPageSource` + fixture 1/11/20+ trang, thiếu trang, thứ tự | THƯ-40 land | Chờ #393 |
| S3 | Bản text: font nhúng + `ToUnicode`, kiểm trích xuất bằng `pdftotext` ngoài sandbox | Quyết định HUB (font/package) | Chờ HUB |
| S4 | Song ngữ trên–dưới / hai cột với cặp tin cậy; thiếu cặp hiển thị rõ | THƯ-38 (#386), S2 | Chờ |
| S5 | Khung dữ liệu CEFR/từ loại + nhãn “chưa hỗ trợ” | S2 | Chờ dữ liệu thật |

## 4. Việc cần người quyết (không tự quyết)

- **HUB:** chọn (a) font nhúng tự viết hay (b) package `pdf`; cho phép thêm asset font không?
- **HUB / owner:** xác nhận THƯ-40 land trước khi S2 bắt đầu.
- **Owner:** ngưỡng số trang mới cho bản ảnh (hiện 24).

## 5. Chưa kiểm (ghi rõ)

- Chưa biên dịch / chưa chạy `flutter analyze` / chưa chạy test (không có SDK).
- Chưa đo APK, RAM, dung lượng PDF, chất lượng font: cần thiết bị Android thật.
- Chưa có CI đúng SHA cho thay đổi này (chỉ có một dòng AGENT-SYNC + báo cáo này).

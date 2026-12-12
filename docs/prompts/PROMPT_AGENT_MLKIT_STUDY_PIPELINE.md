# I4U — Giao việc MLKIT-STUDY-001: Quét sách thành bài học, giữ đúng nguồn

## Yêu cầu người sở hữu

Tiến hành đề xuất đã lưu tại `docs/plans/PLAN-064-mlkit-learning-pipeline.md`.
Bạn phụ trách luồng **quét → OCR → preview/sửa → Đọc → nghe/dịch → lưu từ →
mở lại đúng nguồn**. Đây là prompt để owner dán vào phiên Arena khác, chưa có
agent nào tự được khởi chạy. Chỉ làm trên nhánh Arena cấp cho phiên bạn;
không switch/create/rename branch, không tự merge/release/deploy.

## Đọc trước và audit bắt buộc

Đọc `AGENTS.md`, `docs/GOVERNANCE.md`, PLAN-064, ADR-0009, ADR-0003,
`docs/plans/mlkit_ocr_integration_plan.md`, `docs/skills/i18n-localization/SKILL.md`
(nếu file không tồn tại, ghi rõ rồi áp dụng luật trong AGENTS), `test/ocr/`,
`ocr_flow.dart`, `ocr_result_dialog.dart`, `ocr_precheck.dart`, `ocr_scan_guard.dart`,
`ocr_service.dart`, `pdf_page_ocr.dart`, `pdf_batch_ocr.dart`, `pdf_ocr_sheet.dart`,
TextProvider phần nguồn OCR và nhánh reopen OCR trong unified knowledge sheet.
Không suy hiện trạng từ plan OCR cũ: nhiều chức năng cancellation/batch/AI refine
đã được thêm; phải đọc code trước khi thêm một phiên bản trùng.

Lập ma trận một/nhiều ảnh + scanner/gallery/PDF, hủy/lỗi giữa trang, sửa text,
lưu từ, reopen sau restart. Với mỗi ô ghi được/chưa được, đường code, test có
sẵn. Chốt lỗ hổng thực tế, không thay cả subsystem.

## Phạm vi sở hữu

- `lib/features/ocr/ocr_flow.dart`, `ocr_result_dialog.dart`, `ocr_source_sheet.dart`.
- File mới lưu draft/provenance OCR dưới `lib/features/ocr/` nếu ADR xác nhận.
- Tích hợp nguồn ở TextProvider/model/reopen/PDF services chỉ khi audit cho thấy
  cần; liệt kê file trước trong báo cáo để điều phối kiểm tra overlap.
- Test riêng draft/page provenance/lifecycle và test OCR UI cần thiết.
- ADR bổ sung mới, i18n cần thiết và `docs/project/card_updates/MLKIT-STUDY-001.md`.

KHÔNG sửa `ocr_service.dart`, `ocr_script.dart`, `ocr_script_picker.dart`, native
model linking, LanguageDetector/AutoLanguageIdentifier, TranslationMixin/service,
TTS facade, PLAN/KANBAN, pubspec/version/lock, workflow hoặc DSP/FFI/SM-2.
Nếu một điểm tích hợp cần file bị khóa, mô tả diff cho điều phối, không tự sửa.

## Hợp đồng lane OCR script

Lane A bổ sung `OcrScript { latin, chinese, devanagari }` và named argument
`script` mặc định Latin cho các entry point OCR. Picker độc lập
`OcrScriptPicker.show(context, {initial: OcrScript.latin})` trả script hoặc null.
Bạn có thể audit/provenance song song; **chỉ nối script khi lane A đã bàn giao**.
Không tự tạo bản enum/picker cạnh tranh. Không import file chưa tồn tại rồi
báo task compile xong. Nếu chưa có lane A, làm phần Latin độc lập trước.

Flow capture script cho toàn job, truyền cùng lựa chọn đến file/files/bitmap
và PDF path phù hợp. Không dùng mutable global script, không đổi job đang chạy
khi user chọn script cho job kế tiếp. Nếu gặp UI/call site cần sửa file lane A
sở hữu, trao đổi contract thay vì sửa cả hai bên.

## Bất biến dữ liệu/UX

1. Preview có ô sửa trước khi nạp, không tự ghi đè văn bản đang học. Nếu chọn
   "giữ kết quả một phần" sau hủy, phải nói rõ những trang đã xong/chưa xong.
2. Audit nguồn temp scanner/gallery có bền không. Nếu cần copy vào app storage,
   có vòng đời/cleanup rõ ràng, ghi atomically, không nuốt lỗi lưu rồi báo thành
   công. Không xóa nguồn còn được flashcard/context tham chiếu.
3. Nhiều trang phải có danh tính từng trang và mapping text↔nguồn. Đừng lưu
   mỗi ảnh đầu tiên rồi gắn toàn văn các trang vào nó. Giữ text sửa tay khi
   reopen; không nhận là "đúng nguồn" nếu chỉ quét lại từ đầu mất vị trí.
4. PDF dùng `PdfFileIdentity` + helper `pdf_geometry.dart`; rect persist y-up
   `top > bottom` là có chủ ý. Không đổi quy ước, không thay thành đường dẫn
   thuần, không trỏ fake path từ bitmap chưa encode/lưu thành công.
5. Trước persistence/schema/provenance mới, viết ADR additive + tương thích
   dữ liệu cũ và review. Thiếu metadata cũ → fallback trung thực, không crash.
6. Giữ `ocr_precheck`/scan session/guard/watchdog hiện tại. Scanner không dùng
   được thì hướng dẫn Gallery, không bypass GMS/RAM để thử may rủi.
7. UI không setState/notify/dispose sai sau await; cancel/đóng dialog/rời màn
   không còn áp text muộn. Token/hủy của tác vụ A không đóng progress job B.
8. Không gắn ngôn ngữ explicit từ dự đoán OCR. Auto trong Đọc sẽ xử lý văn bản
   đã sửa; nguồn/ngôn ngữ người dùng chọn luôn có quyền ưu tiên.
9. HIG + SafeArea + i18n theo repo; không thêm tab hoặc đổ nhiều chip lên toolbar.

## Nghiệm thu

- Synthetic multi-page draft round-trip, lưu text sửa tay và source mapping.
- Reopen đúng ảnh/trang/rect, restart, file mất, record legacy, lỗi ghi đĩa.
- Hủy giữa trang, hủy trước nạp, close dialog, đổi tài liệu lúc đang đợi:
  không mất văn bản cũ hoặc áp kết quả muộn; partial results không giả success.
- Scanner không khả dụng → Gallery; desktop/web guard không crash.
- Locale EN + một locale ưu tiên không có chrome VI; parity/coverage tests.
- QA Android/iOS thật cho scanner/camera/PDF lớn chưa chạy thì ghi chưa chạy.
- Chạy hồi quy OCR/PDF/source reopen; không bỏ/skip test cũ để làm xanh.

## Đầu ra

Code + ADR + tests + `docs/project/card_updates/MLKIT-STUDY-001.md` có ma trận
audit, file thay đổi, tiêu chí đạt/chưa đạt, commit/run. Nếu chưa đủ quyết định
schema, giao phần audit/ADR rõ ràng, không tự tuyên bố hoàn thiện provenance.
Không đánh dấu toàn cục done, không tự thay số liệu README, không tạo release.

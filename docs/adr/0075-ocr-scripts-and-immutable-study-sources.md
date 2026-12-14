# ADR-0075 — OCR theo hệ chữ và nguồn học nhiều trang bất biến

- Ngày: 2026-12-03.
- Trạng thái: được owner yêu cầu triển khai, chờ review/CI/QA thiết bị.
- Liên quan: ADR-0009, ADR-0003, ADR-0074, PLAN-064;
  `MLKIT-SCRIPT-001`, `MLKIT-STUDY-001`.

## Audit hiện trạng

| Luồng | Có sẵn | Lỗ hổng cần sửa |
|---|---|---|
| Gallery/scanner một ảnh | precheck, watchdog, timeout/cancel, preview/AI sửa | evidence có thể là file tạm; sửa tay không được lưu cho reopen |
| Nhiều ảnh | OCR tuần tự | trang lỗi/hủy bỏ hết; text ghép chỉ tham chiếu ảnh đầu |
| PDF batch | scope, tiến độ/hủy/skip/giữ partial, retry render | preview không giữ page identity; TT áp text trước xác nhận |
| PDF bitmap đơn | guard stride, blank-page và preview | không có nguồn để reopen |
| Lưu từ từ Đọc | context có line index và ref | nguồn OCR chỉ biết ảnh đầu, không biết trang |
| Reopen OCR | quét lại ảnh qua ML Kit | mất bản sửa, không dùng được khi ảnh tạm đã mất |

## Quyết định

1. `OcrScript { latin, chinese, devanagari }` là tham số theo request cho mọi
   entry point OCR (file/files/bitmap/blocks). Latin vẫn mặc định. Link đúng
   native model Chinese/Devanagari Android 16.0.1 và iOS ~9.0.0 theo README
   plugin `google_mlkit_text_recognition` 0.16.0 tại commit `f29f844e8`.
   Không nâng package, không tải model khi bootstrap; model bundled tăng
   binary, cần đo trước release, không tắt size guard.
2. Nguồn OCR mới là **snapshot immutable** nhiều trang. Mỗi trang lưu text
   đã sửa và nguồn: ảnh copy vào app documents, hoặc PDF path +
   `PdfFileIdentity` + page index. Không tạo rect giả khi chỉ biết cả trang.
   Bitmap đơn không có PDF identity thì lưu PNG nguồn, không fake path.
3. Store ghi một thư mục staging, copy ảnh nguồn rồi ghi manifest version 1,
   rename cả thư mục để publish atomically. Lỗi lưu không nạp text vào provider.
   Không overwrite snapshot cũ: sửa qua preview tạo snapshot mới; từ đã lưu
   vẫn trỏ bản cũ. Không tự garbage-collect snapshot đang được tham chiếu.
4. Manifest `study.i4u-ocr.json` chứa trang theo thứ tự (kể cả trang rỗng),
   script, partial/planned-count và title; ảnh dùng tên tương đối được kiểm
   tra traversal. Đọc có validate version/limits. Không commit tài liệu cá
   nhân/ảnh/model vào repo.
5. `sourceRefType = ocrDocument` additive; ref là manifest path với suffix
   `#ocr-page=N` cho trang tương ứng. Dữ liệu `ocrImage` cũ vẫn quét lại như
   cũ. Provider phân đoạn từng trang theo splitter hiện hành để một dòng
   không cắt qua hai nguồn; map dòng→trang gắn khi lưu từ. Sửa toàn văn ngoài
   preview bỏ map trang thay vì đoán sai; các ref từ đã lưu vẫn bất biến.
6. Reopen snapshot không OCR lại: mở trang gốc đúng index trong preview,
   giữ bản sửa đã lưu. Ảnh có thể zoom. PDF mở reader tại page index sau
   kiểm stat identity mới (không tin cache session khi kiểm thay file).
   Nguồn mất/đổi: báo rõ, vẫn giữ text ôn tập; không mở nhầm PDF thay thế.
7. Flow capture document revision trước await; rời màn/đổi tài liệu/hủy không
   nạp kết quả muộn. Progress gỡ đúng route, token được hủy nếu route bị đóng.
   Multi-image batch giữ trang hoàn thành, báo partial để user giữ/bỏ qua
   preview; retry bằng hành động quét hiện có. Không tự đánh dấu partial success.
8. Preview theo từng trang, AI refine chỉ trên trang hiện tại; không ghép rồi
   cố suy lại page mapping. Chỉ nạp/lưu sau xác nhận. PDF TT chỉ áp bản sửa
   sau xác nhận và nếu reader vẫn là tài liệu ban đầu.
9. Snapshot vào thư viện gần đây để mở lại sau restart; không gọi đọc JSON
   như plain text. Không đổi nguồn/ngôn ngữ explicit từ phỏng đoán OCR.

## Ranh giới

- Không chạm DSP/FFI, SM-2, PDF rect y-up hoặc migration Knowledge.
- Native OCR không hủy thật: UI ngừng chờ; close client khi request native
  hoàn tất/thất bại, không đóng dưới một inference còn chạy.
- Không hứa OCR Pali hoặc chữ dọc hoàn hảo; Chinese/Devanagari cần máy thật.
- Không xóa nguồn snapshot tự động; quản lý dung lượng/di chuyển nguồn PDF
  cần đợt riêng. PDF bị di chuyển hiện báo không còn nguồn, không tự dò file.
- Skill i18n được AGENTS nhắc không tồn tại ở checkout này; áp dụng trực tiếp
  luật AGENTS và priority-native-pack 8 locale + English fallback.

## Cổng kiểm chứng

Tests: map script/channel/lifecycle/timeout, default Latin, file/bitmap;
round-trip/store atomic/ảnh gốc bị xóa/legacy/invalid manifest; page mapping;
partial/cancel/đổi tài liệu; preview sửa trang, close và locale; hồi quy OCR/PDF.
CI host không chứng minh chất lượng model hoặc native Android/iOS build.

## Amendment — lưu lựa chọn picker (THƯ-21)

Lựa chọn hợp lệ gần nhất của người dùng được lưu cục bộ để **prefill** picker
PDF/ảnh; giá trị đã chọn vẫn được chụp rõ thành tham số của từng job (không có
lựa chọn global thay đổi job đang chạy). Giá trị thiếu/hỏng fallback Latin;
không suy đoán từ tên file hay nội dung OCR.

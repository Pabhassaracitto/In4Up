# MLKIT-SCRIPT-001 — Báo cáo triển khai

Ngày 2026-12-03 · nhánh `arena/2e233497-in4up`.
Trạng thái **doing**, không nghiệm thu native chỉ bằng CI host.

## Đã thực hiện

- Commit `3008187`: enum app `OcrScript { latin, chinese, devanagari }`;
  `recognizeFile`, `recognizeFiles`, `recognizeBitmap`,
  `recognizeBitmapBlocks` nhận named `script`, mặc định Latin. Không có
  mutable global script; mỗi request tạo recognizer từ giá trị đã chụp.
- Map Devanagari sang typo native `TextRecognitionScript.devanagiri` tại
  adapter, không lộ enum plugin vào UI. Giữ chuẩn hóa text/block, BGRA và
  kiểm tra kích thước/ảnh trắng, timeout/cancel, scanner precheck/watchdog.
- Recognizer đóng trong tác vụ native sau inference, **không** close dưới
  native task còn chạy khi UI đã timeout/cancel. Request đến muộn không nạp UI.
- Picker độc lập `OcrScriptPicker.show(context, {initial: OcrScript.latin})`;
  null = hủy. Nối vào Gallery/scanner và field chọn hệ chữ trong PDF scope.
  Hệ chữ không tự biến thành ngôn ngữ explicit của dịch/TTS.
- `ocr_script_test.dart`: mock đúng MethodChannel của plugin; test default,
  mapping, file/bitmap/blocks, concurrency, cancel/timeout/close, unsupported,
  pre-cancel, partial batch.
- ADR-0075 giải thích phạm vi Chinese + Devanagari là bước đầu điều phối đề
  xuất, không phải lời xác nhận thị trường của owner. Không bật hệ chữ khác.
- Nhãn mới có en/hi/zh/zh_TW/si/my/th/ja trong priority native pack và test.

## Đối chiếu native API

Đọc source/README tại commit upstream
`f29f844e84221aea0ecd20bc42e81c8f48aae618`, khớp plugin
`google_mlkit_text_recognition` 0.16.0 trong lock:

- Enum native: latin=0, chinese=1, devanagiri=2, japanese=3, korean=4.
- Channel `google_mlkit_text_recognizer`, method
  `vision#startTextRecognizer`, payload `script.index`.
- Android thêm bundled `com.google.mlkit:text-recognition-chinese:16.0.1`
  và `com.google.mlkit:text-recognition-devanagari:16.0.1`.
- iOS thêm `GoogleMLKit/TextRecognitionChinese` và
  `GoogleMLKit/TextRecognitionDevanagari` `~> 9.0.0` dưới Runner.
- Không sửa pubspec/lock hoặc version app; không thêm tải model bootstrap.
  `ios/Podfile.lock` chưa có trong repository, nên đây là cấu hình dependency,
  **không phải bằng chứng CocoaPods đã resolve/link thành công**.

## Kiểm chứng và cổng còn mở

- WASM port dart_style parse/format các file thay đổi: qua; không thay thế
  Flutter analyzer. Sandbox không có Flutter/Dart SDK native.
- `python3 tool/generate_priority_native_pack.py --check`: qua.
- Run `47198188168` trên `3008187`: web compile qua, analyzer qua bước analyze;
  lane ML Kit bắt được lỗi test filesystem trong fake clock (kết quả chưa về
  khi assert). `a34c3d5` thay bằng test confirmation thật có `runAsync` cho I/O,
  thêm accept/cancel/stale/write-failure và guard controller dispose.
- CI cuối trên `d3b2f72`: run **47199882887 success 6/6** (xem bên dưới).
- Native Android/iOS build, pod resolution/link, binary delta: **chưa chạy/đo**.
  Không dispatch workflow full-build hiện có vì workflow đó có bước publish
  Release; không tự phát hành artifact trong nhiệm vụ này.
- Size guard + baseline giữ nguyên. Cần build baseline và nhánh này cùng
  ABI/flavor/toolchain rồi đo chênh lệch; nếu vượt budget phải xin quyết định
  cơ chế model, không đổi/tắt guard để làm xanh.
- QA thiết bị bắt buộc: Latin Việt/Pāḷi có dấu; Chinese ngang/dọc; Devanagari
  dấu ghép; ảnh nghiêng/mờ/trắng; hủy/timeout; thiết bị không có scanner/Play
  services. Không hứa độ chính xác Pāḷi/chữ dọc, handwriting hoặc desktop OCR.

## Hợp đồng cho tích hợp

UI chỉ import `ocr_script.dart` và picker; service giữ default Latin cho call
site cũ. Lane study đã được cùng điều phối tích hợp trên nhánh này (không có
agent song song). Nhật ký study: `MLKIT-STUDY-001.md`.

## Kết quả chốt CI host — 20:57 UTC

- Code `d3b2f72`, [App Analyze run 47199882887](https://github.com/Pabhassaracitto/In4Up/actions/runs/47199882887): **success 6/6**:
  - `analyze-and-locale-test`: full analyzer, locale/Rule 5 và hồi quy rộng OCR/PDF/Read/TTS.
  - `mlkit-language-regressions`: cả thư mục `test/ocr` + Language-ID/source pinning/TTS routing.
  - `web-build-validation`: compile entrypoint web, không publish.
  - `knowledge-regressions`, `vocabulary-tools`, `review-audio-regressions`: success.
- [Docs stats 47199882977](https://github.com/Pabhassaracitto/In4Up/actions/runs/47199882977): success.
- `b830ea2` còn lỗi finder test nút Hủy bị trùng loại với nút AI;
  `d3b2f72` dùng key riêng, giữ nguyên test/các nhánh accept/cancel/stale/failure,
  không skip hoặc nới assertion để làm xanh. Các run cũ được lưu làm lịch sử;
  hai run superseded 47198497637/47198857162 đã hủy để tiết kiệm runner.
- Native build/link, binary delta, QA thiết bị và review ADR vẫn chưa nghiệm thu.
  **Giữ card doing**, không tuyên bố release-ready chỉ vì host CI xanh.

# I4U — Giao việc MLKIT-SCRIPT-001: OCR Chinese + Devanagari

## Yêu cầu người sở hữu

Tiến hành đề xuất ML Kit đã lưu tại `docs/plans/PLAN-064-mlkit-learning-pipeline.md`.
Bạn phụ trách mở rộng OCR có chọn lọc. KHÔNG làm lại OCR, không đổi engine dịch.
Đây là prompt để owner dán vào **một phiên Arena khác**, không phải agent đang
chạy sẵn. Chỉ làm trên nhánh hiện tại mà Arena cấp cho phiên của bạn; không
checkout/create/rename branch, không tự merge/release/deploy.

## Đọc trước

`AGENTS.md`, `docs/GOVERNANCE.md`, PLAN-064, ADR-0009, ADR-0074,
`docs/plans/mlkit_ocr_integration_plan.md`, `docs/skills/i18n-localization/SKILL.md`
(nếu file không tồn tại, báo rõ và dùng luật i18n trong AGENTS), toàn bộ
`lib/features/ocr/ocr_service.dart`, `ocr_cancel_token.dart`, `ocr_block.dart`,
`ocr_result_dialog.dart`, và `test/ocr/`.
Đọc source plugin **đúng version lock**, không suy API từ bản mới nhất.

## Phạm vi sở hữu / tránh conflict

ĐƯỢC sửa:
- `lib/features/ocr/ocr_service.dart` — truyền script xuyên mọi OCR entry point.
- File mới `lib/features/ocr/ocr_script.dart`.
- File mới `lib/features/ocr/ocr_script_picker.dart` — picker độc lập.
- Native model linking `android/app/build.gradle.kts` và `ios/Podfile` nếu cần.
- Test mới `test/ocr/ocr_script*_test.dart`.
- ADR bổ sung mới (kiểm số không đụng ADR hiện có), i18n catalog cần thiết.
- `docs/project/card_updates/MLKIT-SCRIPT-001.md`.

KHÔNG sửa `ocr_flow.dart`, `ocr_source_sheet.dart`, `ocr_result_dialog.dart`,
PDF flow, TextProvider/source reopen, PLAN/KANBAN, `.github/workflows/**`,
`pubspec.yaml`/lock hoặc version: lane khác/điều phối sở hữu. Nếu native dep
cần thay pubspec, đưa diff nhỏ trong báo cáo, điều phối áp và chạy CI.
Nếu cần sửa file ngoài phạm vi, dừng và trao đổi thay vì tự mở rộng.

## Hợp đồng giao nhau (để lane B tích hợp)

- Enum app: `enum OcrScript { latin, chinese, devanagari }` tại `ocr_script.dart`.
- `recognizeFile`, `recognizeFiles`, `recognizeBitmap` thêm named optional
  `OcrScript script = OcrScript.latin`; audit thêm entry point hiện có, giữ
  nguyên tên/tham số/kết quả khác. Không mutable global script.
- Mỗi native recognizer phải dùng script snapshot của request và được close
  đúng lifecycle hiện có. Nếu API plugin spell `devanagiri`, map ở adapter,
  KHÔNG đổi enum app theo typo của plugin.
- Picker: `OcrScriptPicker.show(BuildContext context,
  {OcrScript initial = OcrScript.latin}) -> Future<OcrScript?>`.
  Null là hủy, không tự OCR. Lane B nối picker vào flow sau khi hợp đồng sẵn.
- Native recognizer/config dùng service entry points; không chuyển enum
  plugin vào UI. Latin call sites cũ phải compile và hành vi không đổi.

## Các bước bắt buộc

1. Audit API/version + đủ Android/iOS model artifact cho script thực sự bật.
   Enum có sẵn KHÔNG chứng minh native model đã được đóng gói.
2. ADR nhỏ cho lựa chọn Chinese + Devanagari; ghi đây là phạm vi ban đầu do
   điều phối đề xuất, không phải owner đã xác nhận thị trường/ngôn ngữ riêng.
3. Implement contract, giữ scan guard, timeout, cancellation, raw BGRA/stride,
   normalize text và tọa độ block. Không chạm DSP/FFI hoặc SM-2.
4. Picker theo theme/token/HIG; dùng cơ chế localization hiện hành, đủ locale
   yêu cầu; không hardcode VI trong chrome. Không tải model lúc bootstrap.
5. Unit/mock-channel test: default Latin, map hai script mới, snapshot hai
   request khác script, unsupported platform, cancellation/close, cả file và
   bitmap. Dùng dữ liệu synthetic, không commit sách/ảnh riêng tư.
6. Ghi kiểm chứng thực tế và phần chưa chạy. Đề xuất QA thật Chinese chữ dọc/
   ngang, Devanagari dấu ghép, Latin VI/Pali; không hứa OCR chính xác Pali.
7. Đo hoặc nêu rõ chưa đo binary delta. Nếu vượt guard dung lượng, dừng báo
   chọn cơ chế model phù hợp; không tắt guard.

## Không làm

Không tự bật Japanese/Korean/Sinhala/Thai/Myanmar, AICore/GenAI, camera live,
nhận dạng chữ viết tay, dịch UI runtime, tải model ngầm, thay version package
hàng loạt hoặc tuyên bố Windows/Linux/Web có ML Kit native.

## Đầu ra

- Code + tests + ADR + báo cáo `card_updates/MLKIT-SCRIPT-001.md`.
- Báo rõ commit, file sở hữu, tests/CI nào đã chạy; máy thật chưa chạy thì ghi
  chưa chạy. Gửi hợp đồng public cho điều phối/lane B.
- Không đánh dấu card toàn cục done, không tự sửa README số liệu.

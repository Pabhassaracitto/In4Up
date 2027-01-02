# THƯ-50 · WP0 — Khảo sát tính khả thi action "Tra bằng In4Up" trong menu chọn chữ Android

> Thuộc việc: `DICT-BUBBLE-AUDIT-001` (THƯ-50, nâng cấp bong bóng tra từ Android)
> Giai đoạn: WP0 — **chỉ khảo sát + báo phương án**, chưa thêm intent/manifest hay code sản phẩm.
> HUB duyệt riêng trước khi có bất kỳ thay đổi sản phẩm nào.

## 1. Câu hỏi WP0

Có thể thêm một action "Tra bằng In4Up" vào menu văn bản (text selection / "bôi chọn
→ chia sẻ") của Android để người dùng tra nhanh một từ/cụm từ đang đọc ở app khác
không? Cần đánh giá: điều kiện bảo mật, giới hạn ứng dụng khác/API, UX, chi phí, tests.

## 2. Phát hiện then chốt — tính năng ĐÃ TỒN TẠI (ADR-0018)

Không cần xây mới. Cơ chế menu chọn chữ `ACTION_PROCESS_TEXT` đã được triển khai và
đang hoạt động:

| Lớp | Vị trí | Vai trò |
|---|---|---|
| Manifest | `android/app/src/main/AndroidManifest.xml` (intent-filter `ACTION_PROCESS_TEXT`, `text/plain`, label `@string/app_name`) | Đăng ký In4Up vào menu chọn chữ của hệ thống |
| Native | `MainActivity.kt` — `selectedProcessText()`, `onNewIntent()`, `pendingProcessText`, `processTextChannel` (`in4up/process_text`) | Chỉ lấy `EXTRA_PROCESS_TEXT` rồi chuyển tiếp **chuỗi thô** cho Dart; giữ nguyên một lần (warm/cold start) |
| Dart | `lib/features/dictionary/services/process_text_router.dart` (`ProcessTextRouter`) | Smart split: **1 từ → `DictionaryScreen`**; **cụm/câu → `ReadSelectionTranslateSheet`** (dùng chung engine dịch toolbar Đọc) |
| Contract test | `test/dictionary/process_text_native_contract_test.dart` | Khóa: đúng 1 route PROCESS_TEXT xử lý cả cold/warm start, giới hạn 32768 ký tự, không rò rỉ |

=> **Feasibility: ĐÃ THỰC HIỆN.** HUB không cần phê duyệt "thêm action menu chọn
chữ" vì nó đã có. Mọi đánh giá bên dưới áp dụng cho cơ chế hiện tại.

## 3. Điều kiện bảo mật (đạt)

- Native **chỉ** đọc `Intent.EXTRA_PROCESS_TEXT` do hệ thống giao — không đọc/clipboard,
  không accessibility service, không `MediaProjection`, không capture màn hình, không
  gửi nội dung lên mạng. Chuỗi được chuyển nguyên trạng cho Dart router.
- Không cấp quyền mới (không `QUERY_ALL_PACKAGES`, không accessibility).
- App gọi action do Android quyết định hiển thị; In4Up không chủ động quét app khác.

## 4. Giới hạn ứng dụng khác / API (phải nói rõ — không hứa "mọi app")

- Menu "Tra bằng In4Up" chỉ xuất hiện khi **app nguồn cung cấp `ACTION_PROCESS_TEXT`**
  với `text/plain`. Android quyết định app nào hiện menu này — In4Up **không thể ép**
  mọi ứng dụng hiển thị action. Một số app (trình duyệt đặc thù, PDF reader tùy biến,
  game) không cung cấp selection menu chuẩn.
- Manifest chỉ khai `text/plain`. Chọn **hình ảnh/PDF** không đi qua route này
  (hình ảnh đi đường `ACTION_SEND`/`EXTRA_STREAM`, PDF đi `in4up://open`).
- Warm start: app đang chạy (`singleTop`) → `onNewIntent` gọi `onProcessText` ngay.
  Cold start: `pendingProcessText` lưu qua `onSaveInstanceState` rồi phát sau khi Dart
  sẵn sàng (`processTextListenerReady`). Đã có guard trùng lặp 3 giây.
- Web/iOS/desktop: không có handler hệ điều hành tương ứng → ADR-0018 bỏ qua an toàn.

## 5. UX (đạt, có điểm cải tiến tùy chọn)

- Smart split đã đúng nguyên tắc "nghĩa gọn trước": 1 từ mở thẳng Từ điển, cụm/câu mở
  sheet dịch — tái dùng cùng màn với mọi đường vào khác (không sinh luồng UI mới).
- **Điểm cải tiến (cần duyệt riêng, nằm ngoài WP0):** label menu hiện là
  `@string/app_name` ("In4Up"). Có thể đổi thành "Tra bằng In4Up" (bản địa hoá) — nhưng
  đổi label manifest là thay đổi sản phẩm, phải HUB duyệt.
- **Điểm cải tiến (cần duyệt riêng):** hiện action mở **app chính**. Nếu muốn action
  mở thẳng **bong bóng overlay** (đã có từ THƯ-50) thay vì app, cần thêm luồng native
  từ PROCESS_TEXT → start `DictionaryBubbleService` — vi phạm tinh thần "WP0 chỉ khảo
  sát", báo HUB riêng.

## 6. Chi phí

- **0 chi phí runtime/mạng:** toàn bộ xử lý cục bộ (từ điển SQLite / engine dịch nội
  bộ). Không gọi API ngoài, không tải thêm.
- Không tăng quyền, không tăng dung lượng đáng kể (chỉ reuse code có sẵn).

## 7. Tests hiện có và đề xuất bổ sung

- Đã có: `process_text_native_contract_test.dart` (khóa native contract + manifest).
- Đề xuất (không bắt buộc cho WP0): widget test `ProcessTextRouter.routeProcessText`
  với input "một từ" vs "cụm ba từ" để khoá hành vi smart split ở tầng Dart.

## 8. Kết luận & đề xuất gửi HUB

1. **Không cần thêm intent/manifest/code** cho mục tiêu "tra từ menu chọn chữ" — đã có
   sẵn từ ADR-0018, đúng tiêu chí bảo mật của THƯ-50 (không clipboard/accessibility/
   capture/mạng).
2. **Không hứa** action xuất hiện ở *mọi* ứng dụng — phụ thuộc Android + app nguồn.
3. Các cải tiến (label bản địa hoá, mở thẳng bong bóng overlay) là **việc riêng**,
   báo HUB duyệt trước khi làm. WP0 dừng ở đây.

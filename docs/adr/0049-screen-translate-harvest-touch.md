# ADR-0049 — Chạm bong bóng dịch để thu hoạch từ vựng (D1 / XLAT-SCR-006)

## Bối cảnh

Bong bóng dịch (XLAT-SCR-002) vẽ bản dịch đè lên màn hình app khác bằng một
cửa sổ overlay `FLAG_NOT_TOUCHABLE` — người dùng vẫn cuộn/bấm app bên dưới.
Chủ dự án muốn bong bóng kiêm "nhà sưu tầm từ vựng": đọc tài liệu nước ngoài,
chạm vào bản dịch, lưu ngay từ mới vào Wordlist mà không phải mở In4Up rồi gõ
lại (đề xuất XLAT-SCR-006, 2026-10-24; lộ trình PLAN-054 chốt D1 là bước kế
tiếp sau P1).

Ràng buộc:

- Overlay `FLAG_NOT_TOUCHABLE` là hợp đồng cũ — đổi nó ảnh hưởng MỌI lượt dịch,
  không chỉ lúc thu hoạch ⇒ phải có ADR (quy ước GOVERNANCE) và **chỉ đổi khi
  người dùng chủ động bật**.
- Wordlist nằm ở Hive trong **engine UI** (`VocabularyProvider` +
  `VocabularyBridge.init` ở `main_shell.dart`). Engine NỀN (isolate riêng của
  service) KHÔNG mở lại box `vocabulary_v2` — hai isolate cùng ghi một file
  Hive là đường hỏng dữ liệu, cấm.
- Luật vàng: KHÔNG tự lưu mọi khối OCR (phần lớn là nhãn UI/số) — thu hoạch
  phải có chủ đích.

## Quyết định

1. **Công tắc "Thu hoạch từ vựng"** (`screen_translate_harvest_mode`,
   SharedPreferences, **mặc định TẮT**) trong thẻ Cài đặt. Tắt ⇒ overlay giữ
   nguyên hành vi `FLAG_NOT_TOUCHABLE` như hôm nay (không đổi gì).
2. **Bật** ⇒ service thêm các *touch target* trong suốt, đúng khung từng khối
   **có bản dịch** (dùng lại cơ chế cửa sổ con của chip thu gọn PSRC-211:
   `syncChipTouchTargets`), cửa sổ overlay chính vẫn `FLAG_NOT_TOUCHABLE`.
   Chạm một khối ⇒ popup native hiện **chữ gốc + bản dịch** + nút
   **"Lưu vào Wordlist"** (không tự lưu).
3. **Đường lưu:** service → channel `in4up/screentranslate` (method
   `saveHarvestWord`, plugin đang giữ channel trong engine UI) → Dart
   `attachScreenTranslateHarvestSaveHandler` → `VocabularyBridge.addContextual`.
   - Ứng dụng đã bị giết (plugin detached) ⇒ trả `not_ready`, native báo rõ
     "Không lưu được — mở In4Up rồi thử lại". KHÔNG lén ghi Hive từ isolate
     nền.
   - Từ được lưu: Dart tách **candidate = token dài nhất gồm chữ Unicode
     (3–32 ký tự)** từ chữ gốc (`harvestCandidateWord`, thuần Dart có test);
     nguyên khối dùng làm `example`. Khối toàn số/ký hiệu ⇒ trả `no_word`
     (G2 sẽ gợi ý nhiều token hơn).
4. Bật/tắt có hiệu lực ngay cả khi service đang chạy (`setHarvestMode`), và
   đồng bộ lại touch target khi overlay đang hiện.

## Hệ quả

- **Tích cực:** giữ nguyên 100% hành vi cũ khi công tắc tắt; cơ chế touch
  target + popup overlay đã có (chip thu gọn) nên không thêm loại cửa sổ mới;
  đường lưu đi qua đúng singleton Wordlist đã có trong app (không lưu trùng:
  `addWithAutoClassify` smart-fill nghĩa còn trống).
- **Rủi ro đã chấp nhận:**
  - Khi bật, các rect khối dịch chặn chạm app bên dưới trong khu vực đó
    (đúng mục đích "chế độ thu hoạch"; bong bóng vẫn nằm trên cùng và bấm để
    ẩn overlay như cũ).
  - Popup dùng `AlertDialog` kiểu `TYPE_APPLICATION_OVERLAY` — cùng rủi ro
    ROM/overlay đã ghi ở ADR-0046.
  - Candidate `3–32 ký tự` chưa hợp với CJK (không có khoảng trắng) — để sang
    A1 (OCR phi-Latin) sau.
  - Lưu yêu cầu engine UI còn sống; bộ nhớ app bị hệ thống kill giữa chừng ⇒
    phải bật lại app (thông báo rõ, không im lặng).
- **Không làm (giai đoạn này):** tự lưu, G2 gợi ý token, G3 telemetry tần
  suất, chạm để copy/mở popup cho mọi khối (B1 — làm chung ADR này khi làm).

## Tham chiếu

- XLAT-SCR-006 (đề xuất G1/G2/G3) — `docs/project/KANBAN.md`
- PLAN-054 lộ trình D1 → A1 → D2 → D4 → D3 → C
- ADR-0011 (chụp+vẽ native, hiểu+dịch Dart), ADR-0046 (pattern popup overlay)
- PSRC-211 vòng 2 (touch target chip thu gọn — cơ chế tái dùng)

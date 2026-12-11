# PLAN-054 — Phụ lục C5: Ma trận nghiệm thu máy thật (Dịch màn hình toàn hệ thống)

> Cùng với `PLAN-054-screen-translate-upgrade-roadmap.md`. Mục tiêu P1: đóng rủi
> ro **R1** ("code done nhưng chưa nghiệm thu máy thật"). Tài liệu này là checklist
> cho chủ dự án / tester chạy trên thiết bị thật — sandbox không có adb/Flutter SDK
> nên agent KHÔNG thể tự chạy.

## 1. Ma trận thiết bị tối thiểu

| Trường hợp | Android 12 | Android 13 | Android 14 |
|---|---|---|---|
| Bong bóng hiện trên mọi app | ✅ | ✅ | ✅ |
| Chụp → dịch ≤ 3s, overlay đúng vị trí (kể cả landscape) | ✅ | ✅ | ✅ |
| Tắt/bật lại xin consent lại (không dùng quyền cũ) | n/a* | ✅ | ✅ |
| Máy bật **cỡ chữ hệ thống lớn** (1.3–2.0×) | ✅ | ✅ | ✅ |
| App thực tế: web (EN), PDF reader, game, launcher | ✅ | ✅ | ✅ |

\* Android 12/13 không bắt consent mỗi phiên; chỉ Android 14+ (API 34) bắt buộc.

## 2. Theo dõi qua logcat (telemetry đã có)

```bash
adb logcat | grep -iE "in4up|screentranslate|MediaProjection|ActivityTaskManager|WindowManager"
```

- Overlay: tag `[in4up-xlat-overlay]` (XLAT-SCR-006).
- Số liệu funnel một lượt (PSRC-211): `screen translate blocks: ocr=N paragraphs=M … translated=K drawn=L pending=P`.
  - `translated != drawn` ⇒ layout phải bỏ khối vì hết chỗ (cần xem lại `layoutTranslatedBlocks`).
  - `pending > 0` nhiều lượt liên tiếp ⇒ chip "Dịch tiếp" đang hoạt động đúng.

## 3. Checklist từng card

### XLAT-SCR-002 (core)
- [ ] Tiêu chí #1–#7 trong `docs/prompts/PROMPT_AGENT_DICH_MAN_HINH.md` đều xanh trên Android 12/13/14.
- [ ] Dùng đúng engine đang chọn trong Cài đặt; lặp lại cùng màn hình KHÔNG tốn thêm request (cache — xem `[in4up-xlat]`/`cacheHits`).

### XLAT-SCR-003 (consent)
- [ ] Android 12/13: chạm bong bóng → hỏi consent → đồng ý → ≤3s có bản dịch.
- [ ] **Android 14: tắt rồi bật lại → hỏi consent LẠI** → vẫn chạy (không dùng quyền cũ).
- [ ] Thu hồi quyền overlay trong Cài đặt → chạm bong bóng → **có hướng dẫn rõ**, KHÔNG im lặng.
- [ ] Từ chối consent → có thông báo, bong bóng vẫn sống, app KHÔNG crash.
- [ ] Logcat KHÔNG có dòng `ActivityTaskManager: Background activity start ...` khi xin consent lúc foreground.

### XLAT-SCR-004 (crash)
- [ ] Kéo chọn vùng (region select) → **KHÔNG sập app** (crash kéo-vùng đã sửa bằng `FLAG_MUTABLE` + bắt NullPointerException/empty region).
- [ ] `screenTranslateMain` entrypoint đã import vào `main.dart` ⇒ engine nền tạo được root isolate (không lỗi `library not found`).

### XLAT-SCR-005 (perf + region + language)
- [ ] Bong bóng đổi trạng thái (tím nhấp nháy → ✓ xanh → ! đỏ) + nhãn tiến trình.
- [ ] Kéo chọn vùng → ít khối hơn, nhanh hơn hẳn.
- [ ] Đổi ngôn ngữ nguồn/đích khi đang chạy có hiệu lực ngay (không cần tắt/bật).
- [ ] Sheet Cài đặt dịch hiện "Engine đang dùng" + nút "Kiểm tra engine ngay".

### XLAT-SCR-006 (overlay layout)
- [ ] **Máy cỡ chữ lớn (1.3–2.0×): chữ KHÔNG bị cắt**, không bị bóp nhỏ dưới 10sp, các ô KHÔNG chồng lên nhau.
- [ ] Khung có chữ dài hơn chỗ ⇒ chip thu gọn góc trên-phải; chạm chip mở popup đủ bản dịch.
- [ ] Tai thỏ / thanh điều hướng (cutout/insets — **B7**) ⇒ khối KHÔNG bị đè dưới notch.

## 4. Các hạng mục P1 mới cần nghiệm thu (session này)

| Hạng mục | Cách kiểm | Kỳ vọng |
|---|---|---|
| **B4 — nội dung bảo mật** | Mở app ngân hàng / trang nhập mật khẩu rồi bấm bong bóng | Toast/bong bóng "Màn hình bảo mật — không thể dịch"; KHÔNG overlay rỗng im lặng. |
| **B5 — loại trừ ứng dụng** | Đưa bàn phím (Gboard) hoặc app mật khẩu lên foreground rồi bấm bong bóng | "Đã loại trừ ứng dụng này khỏi dịch màn hình"; KHÔNG dịch bàn phím. |
| **B7 — cutout/insets** | Máy có tai thỏ (Pixel 7/8, Samsung dòng tai thỏ) | Khối dịch không nằm dưới notch / không đè thanh điều hướng. |

> Lưu ý: B4 dùng **hai tín hiệu**. (1) Cờ `secureDetected` do native báo khi
> MediaProjection từ chối chụp (`FLAG_SECURE`) — tín hiệu có quyền lực nhất,
> short-circuit trước OCR. (2) Heuristic frame đồng nhất **tối** (`isUniformCaptureFrame`
> + `maxLightSum`) — chỉ tham vấn khi OCR **không thấy chữ nào**, nên màn hình
> bình thường có chữ không bao giờ bị báo nhầm; màn hình trắng trống vẫn là
> `noText`. Nếu thấy báo nhầm trên app thật, nâng `kSecureCaptureMaxLightSum`
> (hiện 48 = tổng R+G+B) hoặc nới ngưỡng 2% mẫu khác biệt.

## 5. Quy trình ghi nhận

Mỗi lượt nghiệm thu ⇒ ghi 1 dòng vào card tương ứng trong `docs/project/KANBAN.md`
(append-only): `YYYY-MM-DD | HH:MM UTC | from→to | who | evidence`. Nếu phát hiện
lỗi trên máy thật ⇒ mở card mới (theo GOVERNANCE) thay vì sửa mò, kèm logcat.

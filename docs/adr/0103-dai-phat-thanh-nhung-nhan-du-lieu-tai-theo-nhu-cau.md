# ADR-0103 — Đài phát thanh: nhúng nhân + dữ liệu tải theo nhu cầu (không port mã AGPL)

- **Trạng thái:** 🔨 proposed — agent lập theo yêu cầu owner 2026-12-31
  (session `arena/7de0348c-in4up`); **chờ owner ratify**.
- **Mã việc (đề xuất, chưa có trong KANBAN):** `STREAM-002-PLAYLIST` …
  `STREAM-010-ARTWORK` — danh sách đầy đủ ở PLAN-065 §7. Vùng `STREAM` vì cổng
  `tool/ma_viec_guard.py` chỉ nhận vùng trong `VALID_AREAS`, và `hop_thu.py` chỉ
  nhận mã ba phần.
- **Kèm theo:** [PLAN-065](../plans/PLAN-065-dai-phat-thanh-chung-cat-omnibeat.md)
  (khảo sát + số đo), [`docs/reports/OMNIBEAT-SURVEY-2026-12-31.md`](../reports/OMNIBEAT-SURVEY-2026-12-31.md)
  (bảng sinh tự động), `scripts/omnibeat_survey.py`.
- **Liên quan:** ADR-0091 (model VieNeu 188 MB ra khỏi APK, thư viện native vài MB
  ở lại), ADR-0099 (linh vật 2D nhúng / 3D tải theo nhu cầu), ADR-0067 (cổng
  model theo nhu cầu), ADR-0036 D1/D3 (gói `.i4upack`, `pack_download_manager`),
  ADR-0074 (không tải gì lúc bootstrap), PLAN-039 (hàng đợi Tab Nghe).

## Bối cảnh

Owner yêu cầu khảo sát [`Vikindor/omnibeat`](https://github.com/Vikindor/omnibeat)
— app radio Internet Android (Kotlin/Compose, 13.657 dòng, **AGPL-3.0-only**) — để
«chưng cất tinh túy» vào In4Up, và hỏi thẳng: **chi phí dung lượng nên theo kiểu
plugin (ai cần mới tải) hay tích hợp sẵn?**

Đo được (PLAN-065 §2, §5):

- In4Up đã có sẵn toàn bộ phần *đắt*: `just_audio 0.10.5` kéo
  `media3-exoplayer 1.4.1` + `-hls` + `-dash` + `-smoothstreaming` (đo tại tag
  `just_audio-v0.10.5`), `media_kit`/libmpv cho desktop, và `icyMetadataStream`.
  ⇒ HLS/M3U8, DASH/MPD, progressive, «đang phát» **không tốn thêm byte**.
- Phần *nhân* của OmniBeat (`stream` + `radio` + `data/export` + `model` ≈ 1.400
  dòng) viết lại thành Dart ≈ **2.550 dòng ≈ 91 KB mã nguồn**, tức **0,91 %** ngân
  sách dung lượng Android của repo (baseline 195,8 MB, cho phép +5 % = 9,8 MB —
  `tool/size_guard.py`). Phần lớn còn lại của OmniBeat — **66 %** là UI Compose +
  widget, **77 %** nếu tính cả `MediaLibraryService` — được I4Up thay bằng thứ đã
  có (design token, `home_widgets`, `just_audio`).
- Thứ thật sự nặng là **danh mục đài**: 53.000–70.000 đài, bản sao offline tinh gọn
  ~18–25 MB thô (~3,5–5 MB nén), đầy đủ ~50–66 MB thô (~7–9 MB nén) — và URL đài
  chết theo tháng.
- Rào cản pháp lý: OmniBeat AGPL-3.0-only; repo này là giấy phép Source-Available
  phi thương mại. AGPL đòi tác phẩm phái sinh phát hành AGPL và cấm thêm điều kiện
  hạn chế ⇒ **không thể trộn mã**.

## Quyết định

### D1. Không port mã AGPL — chỉ chưng cất hành vi

Không chép, không dịch từng dòng, không copy file Kotlin. Viết lại **độc lập từ
đặc tả**: PLS, M3U/M3U8, XSPF, ASX/WAX/WMX, HLS (RFC 8216), DASH, ICY/Shoutcast.
Được dùng: API công khai Radio Browser (kèm `User-Agent` riêng + đóng góp
`/json/url/<uuid>`), định dạng sao lưu JSON `schemaVersion 2` / TXT của OmniBeat để
**di trú thư viện người dùng** (interop, không phải mã). Ghi công OmniBeat + tác giả
trong tài liệu và phần Credits.

### D2. Mã thì nhúng sẵn — vì Flutter không cho «plugin mã»

Dart biên dịch AOT, tree-shake lúc build; app **không nạp mã Dart lúc chạy**. «Tải
tính năng khi cần» chỉ khả thi nếu tính năng là (a) thư viện native `.so` qua FFI,
hoặc (b) WebView/JS. Với 91 KB mã, cả hai đều đắt hơn lợi ích. ⇒ Toàn bộ nhân +
UI radio đi vào APK như mọi feature khác.

### D3. Ngưỡng đóng gói dùng chung (áp cho mọi feature từ nay)

| Kích thước phần thêm | Đóng gói |
|---|---|
| ≤ **512 KB** | Nhúng sẵn (≈ 5 % của «khoản vay» 5 % mà `size_guard` cho) |
| 512 KB – 8 MB | Nhúng **nếu** >50 % người dùng chạm trong phiên đầu; ngược lại tải |
| ≥ **8 MB** | Bắt buộc tải theo nhu cầu, qua hạ tầng gói sẵn có |
| Dữ liệu thay đổi nhanh / hết hạn (danh mục, bìa, feed) | Không nhúng; mạng + cache TTL, kèm bản seed nhỏ nếu cần dùng offline |

### D4. Radio cụ thể

1. **Nhúng:** `STREAM-003-STATION-STORE..007` (≤ 138 KB mã) + **gói khởi động** 150 đài đã kiểm
   (25–60 KB) để mở lần đầu không mạng vẫn nghe được.
2. **Mạng + cache TTL:** danh mục Radio Browser (0 B nhúng), ảnh bìa (LRU trên đĩa).
3. **Tải theo nhu cầu:** chỉ *bản sao toàn danh mục để offline thật* (`STREAM-009-OFFLINE-PACK`),
   đóng gói kiểu `.i4upack` với `PackType` mới `radio` **thêm ở cuối enum**
   (append-only, SPEC_VOCAB_MASTERY) và đi qua `pack_download_manager` (resume
   byte-range + verify SHA-256) — **không** dựng trình tải thứ hai.

### D5. Không thương lượng trong bản đầu

Không thêm tab; không đụng `lib/ffi/`/UltraTimeStretch; không time-stretch luồng
live; không tải/ghi âm nội dung đài; không thêm dependency mới (dùng `http`, Hive,
`just_audio` đã có); không tải gì lúc bootstrap; UI mới phải qua design token +
ARB đủ `hi/zh/zh_TW/si` trong cùng PR.

## Hệ quả

**Được:** tính năng radio với Δ dung lượng kỳ vọng **0,3–0,6 MB** APK (cổng: ≤ 1,5 MB
đo bằng `flutter build apk --analyze-size`); người dùng OmniBeat chuyển sang không
mất danh sách đài; toàn bộ đường ống có test (OmniBeat có **0** file test); không nợ
giấy phép.

**Mất / chấp nhận:** app phụ thuộc một dịch vụ tình nguyện (giảm thiểu bằng seed +
nhập tay + `hidebroken`); không có widget/Android Auto như OmniBeat; ICY trên
iOS/desktop phải đo thiết bị; nếu cần thông báo media trên khóa màn hình thì phải
khai báo lại `audio_service` (hiện `pubspec.lock` ghi *direct main* nhưng
`pubspec.yaml` không còn khai — khoá lệch, xử lý ở `STREAM-006-LIVE-PLAY`).

## Phương án đã loại

- **Nhúng tất cả (kể cả danh mục):** +25–66 MB, vượt 2,5–7× ngân sách ⇒ `size_guard`
  đỏ, và bản sao URL đài đóng băng trong APK là **sai** sau vài tháng.
- **«Plugin» tải cả tính năng:** không khả thi với Dart AOT; nếu ép bằng WebView/`.so`
  thì phí kiến trúc lớn hơn 91 KB rất nhiều, và app trống ở lần mở đầu không mạng.
- **Port nguyên `PlaybackService` Media3:** trùng lặp `AudioPlayerService`, kéo
  `media3-session` + notification service + hàng trăm dòng native — vi phạm vùng bảo
  vệ âm thanh realtime và không thêm năng lực nào.

> 2026-12-31 (bổ sung, không sửa dòng cũ): script khảo sát đã chuyển sang `scripts/omnibeat_survey.py` — `tool/*.py` là file nam châm, không được thêm/sửa ngoài cổng. Câu "số đo sinh bằng `tool/omnibeat_survey.py`" phía trên giữ nguyên theo bản gốc.

# PLAN-065 — Đài phát thanh I4U: chưng cất OmniBeat (khảo sát + chi phí dung lượng)

- **Nguồn:** yêu cầu của chủ dự án, 2026-12-31 (session `arena/7de0348c-in4up`):
  «khảo sát omnibeat trên github để tính toán, đo, chiết suất, chưng cất tinh túy
  vào dự án in4up. Và cho biết chi phí dung lượng: nên theo kiểu plugin (ai cần
  mới tải) hay tích hợp sẵn?»
- **Trạng thái:** khảo sát xong + quyết định đề xuất — **chưa viết mã, chưa có UI**.
  Chờ owner chốt; ADR kèm theo là [ADR-0103](../adr/0103-dai-phat-thanh-nhung-nhan-du-lieu-tai-theo-nhu-cau.md).
- **Đối tượng khảo sát:** [`Vikindor/omnibeat`](https://github.com/Vikindor/omnibeat)
  tại commit `60304ed51ce8` (v1.22.1, 2026-11-22), giấy phép **AGPL-3.0-only**.
- **Số liệu:** toàn bộ bảng trong tài liệu này sinh bằng
  `python3 scripts/omnibeat_survey.py --omnibeat <bản checkout>`; bản in đầy đủ ở
  [`docs/reports/OMNIBEAT-SURVEY-2026-12-31.md`](../reports/OMNIBEAT-SURVEY-2026-12-31.md).
  Cột **LOC dự kiến** là ước lượng có ghi căn cứ, không phải số đo — đã đánh dấu rõ.
- **Không làm trong tài liệu này:** không sửa `KANBAN.md` / `PLAN.md` /
  `pubspec.yaml` (nhánh con bị cấm), không thêm tab, không tự bump version,
  không phát hành gì.

---

## 0. Trả lời ngắn cho câu hỏi «plugin hay tích hợp sẵn»

**Tích hợp sẵn phần mã — tải theo nhu cầu phần dữ liệu.** Ba lý do, mỗi lý do có số:

1. **Mã thì không thể «plugin hoá» trong Flutter.** Dart biên dịch AOT, cây gọi bị
   tree-shake lúc build; app không nạp thêm mã Dart lúc chạy. Muốn «ai cần mới tải
   về» một *tính năng* thì chỉ có hai đường: (a) thư viện native `.so` gọi qua FFI,
   (b) nhét vào WebView/JS. Cả hai đều biến một việc 91 KB thành một hệ thống tải +
   kiểm tra phiên bản + bắt tay ABI. **Không đáng.**
2. **91 KB là toàn bộ giá của tính năng.** Chưng cất hết đường ống đài phát thanh
   của OmniBeat thành Dart tốn khoảng **2.550 dòng ≈ 91 KB mã nguồn**, tức **0,91 %**
   ngân sách dung lượng mà repo đã tự đặt (`tool/size_guard.py`: baseline Android
   arm64 195,8 MB, cho phép +5 % = **9,8 MB**). Nhúng thẳng, không cần cơ chế gì.
3. **Thứ thật sự nặng là dữ liệu, và dữ liệu thì đã có nhà.** Danh mục đài
   Radio Browser là 53.000–70.000 đài; bản sao offline tinh gọn ~18–25 MB thô
   (~3,5–5 MB nén), bản đầy đủ ~50–66 MB thô (~7–9 MB nén) — và **URL đài chết
   theo tháng**. Đây là hạng mục duy nhất phải đi qua hạ tầng gói tải theo nhu cầu
   đã có sẵn trong repo (`lib/features/great_library/` — `pack_manifest.dart`,
   `pack_download_manager.dart`, resume theo byte-range + verify SHA-256).

Nói cách khác: **nhân thì nhúng, dữ liệu thì tải, danh mục thì để trên mạng.**
Chi tiết ngưỡng ở §6, bản quyết định ở ADR-0103.

---

## 1. Luật chơi trước khi chưng cất: giấy phép

| | OmniBeat | In4Up (repo này) |
|---|---|---|
| Giấy phép | **AGPL-3.0-only** (dòng đầu `LICENSE`) | **VipSound Source-Available, Non-Commercial** (`LICENSE`) |
| Hệ quả khi trộn | AGPL §5 đòi tác phẩm phái sinh phát hành theo AGPL và §13 đòi mở mã cho người dùng qua mạng; AGPL cũng **cấm thêm điều kiện hạn chế** — trong khi giấy phép của repo **cấm dùng thương mại** | Trộn mã AGPL vào là mâu thuẫn giấy phép hai chiều |

⇒ **Không chép mã Kotlin, không «dịch máy» từng dòng, không copy file sang `lib/`.**
Được phép và đủ để làm tính năng:

- **Chuẩn mở** — PLS (NoneSoft), M3U/M3U8, XSPF, ASX/WAX/WMX, HLS (RFC 8216), DASH,
  ICY/Shoutcast metadata. Viết lại từ đặc tả, không cần đọc mã OmniBeat.
- **API công khai của Radio Browser** — dịch vụ của cộng đồng (`radio-browser.info`),
  không thuộc OmniBeat. Giao kèo của họ: gửi `User-Agent` riêng, lấy danh sách
  mirror qua DNS `all.api.radio-browser.info` rồi xáo thứ tự, gọi `/json/url/<uuid>`
  khi người dùng thật sự bấm phát để đóng góp thống kê.
- **Định dạng sao lưu của OmniBeat** (`schemaVersion 2` JSON + TXT) — đọc để **di
  trú thư viện của người dùng**, viết lại độc lập từ mô tả định dạng (interop).
  Đây là điểm cộng lớn: người đang dùng OmniBeat chuyển sang I4Up không mất danh sách đài.
- **Ý tưởng kiến trúc/UX** (ý tưởng không phải mã). Khi tài liệu hoá, ghi công
  OmniBeat + tác giả Vikindor trong `docs/` và trong phần Credits của app.

---

## 2. OmniBeat là gì (đo tại chỗ, không phải đọc quảng cáo)

Ứng dụng radio Internet cho Android 14+, viết Kotlin + Jetpack Compose, không quảng
cáo/không tracker, phát trực tiếp từ máy chủ của đài (không qua relay của họ).

| Hạng mục | Số đo |
|---|---|
| Mã nguồn | **66 file Kotlin · 13.657 dòng** |
| Test trong repo | **0 file test** (mọi kiểm chứng ở I4Up phải viết mới) |
| APK phát hành | v1.22.1 = **6,37 MB**; v1.17.1 = 5,42 MB; v1.12.0 = 5,32 MB (GitHub Releases) |
| Tài nguyên `res/` | 88 file · 579 KB (byte thật; `du` báo 846 KB do block) |
| Chuỗi UI | 337 chuỗi · chỉ **en + ru** (`values/`, `values-ru/`) |
| SDK | min 34 (Android 14) · target 37 |
| Phụ thuộc chính | Media3 1.11.1 (exoplayer + **dash** + **hls** + session), Compose BOM 2026.09.00, DataStore 1.3.0, Glance 1.2.0 (widget), coroutines 1.11.0, reorderable 3.1.0 |

### 2.1 Mã nằm ở đâu

| Module | File | Dòng | Nội dung |
|---|---:|---:|---|
| `ui` | 31 | 8.512 | Toàn bộ màn hình Compose |
| `data` | 9 | 1.827 | Repository, DataStore prefs, nhập/xuất, cache ảnh bìa |
| `playback` | 4 | 1.564 | `MediaLibraryService` (Media3), thư viện media, sleep timer |
| `widget` | 4 | 452 | Widget màn hình chính (Glance) |
| `radio` | 1 | 360 | Client Radio Browser (mirror, facet, cache) |
| `stream` | 1 | 299 | `StreamResolver` (PLS/M3U/XSPF/ASX) + `IcyMetadataParser` |
| `model` | 10 | 197 | `Station`, `Playlist`, sort, theme |
| `network` | 1 | 15 | `NetworkStatus` |

**Đọc bảng này là thấy ngay tỉ lệ tinh túy:** 8.512/13.657 dòng là UI Compose — thứ
I4Up **không** cần và **không được** bê (I4Up có design token Apple-HIG riêng, có
skill `aesthetic-consolidation`). Nhân thật sự chỉ ~1.400 dòng `stream + radio +
data(export) + model`.

---

## 3. Bảng chưng cất: giữ gì, bỏ gì

| Thành phần OmniBeat | Dòng | Giữ? | Vào I4Up thành | Ghi chú |
|---|---:|---|---|---|
| `StreamResolver` | 299 | ✅ **giữ hành vi** | `lib/features/radio/services/stream_playlist_resolver.dart` (thuần Dart, test được) | Nhận diện theo đuôi + `Content-Type`, ưu tiên `File1=` của PLS, `#` comment của M3U, `<location>` XSPF, `<ref href>` ASX, URL tương đối ⇒ resolve theo base. Viết lại từ đặc tả. |
| `IcyMetadataParser` | ~40 | ⚠️ **một phần** | Dùng `AudioPlayer.icyMetadataStream` của just_audio (đã có trong app) | Chỉ tự parse khi nền tảng không cấp (desktop/iOS cần đo thiết bị). |
| `RadioBrowserClient` | 360 | ✅ **giữ kiến trúc** | `.../radio/radio_browser_client.dart` | Mirror failover qua DNS + xáo thứ tự, cache facet (quốc gia/ngôn ngữ) TTL 3 ngày, `url_resolved` ưu tiên hơn `url`, `hidebroken=true`, phân trang `limit/offset`. Bỏ `AtomicFile` (dùng cache của repo). |
| `StationRepository` | 732 | ⚠️ **~450 dòng** | `.../radio/station_store.dart` (Hive, như `AudioLibrary`) | Giữ: yêu thích, tag, sắp xếp, playlist nhiều tab, sleep timer, khôi phục đài cuối. Bỏ: 30 khoá DataStore, theme, widget prefs, cờ «xoá tracking param». |
| `StationExport` + `SimpleStationTextCodec` | 357 + ~70 | ✅ **giữ** | `.../radio/omnibeat_import.dart` | Cửa di trú: đọc JSON `schemaVersion 2` + TXT (`Tên\nURL\ntag,tag`). Chế độ Merge/Replace. |
| `StationArtworkCache` | 271 | ⚠️ **nguyên tắc, không mã** | Cache ảnh bìa: LRU theo byte + TTL + chỉ tải khi mạng «không tính phí» | Repo đã có `cached_network_image`? **Chưa** — nếu cần thì đây là quyết định riêng (xem §7 STREAM-010-ARTWORK). |
| `PlaybackService` (Media3 `MediaLibraryService`) | 1.110 | ❌ **không port** | In4Up đã có `AudioPlayerService` (just_audio) | Việc cần làm chỉ là *mở* API phát URL sống + hàng đợi đài; **cấm** đụng UltraTimeStretch/`lib/ffi/`. |
| UI Compose (31 file) | 8.512 | ❌ | Dựng lại 1 sheet + 1 danh sách bằng token I4U | Mỗi màn hình một màu nhấn, vùng chạm ≥48 dp, không neon. |
| Widget Glance | 452 | ❌ | Repo đã có `lib/features/home_widgets/` | Không mở hệ widget thứ hai. |
| Android Auto | — | ❌ | Ngoài phạm vi bản đầu | |
| Tự cập nhật trong app | 189 | ❌ | Repo đã có `package_info_plus` + luồng phát hành riêng | |
| Nhập gói bản dịch | ~320 | ❌ | Repo có hệ i18n riêng (ARB + priority native pack) | Hai hệ i18n cùng tồn tại là nợ kỹ thuật. |

**Kết luận chưng cất:** 13.657 dòng Kotlin → **~2.550 dòng Dart** (≈ 19 %), trong đó
nhân logic ~1.450 dòng và UI ~1.100 dòng.

---

## 4. Ghép vào kiến trúc In4Up — chỗ nào, và chỗ nào **không**

### 4.1 Phần đắt nhất của OmniBeat đã nằm trong app rồi (đo được)

`pubspec.yaml` ghim `just_audio: ^0.10.5`; tại đúng tag `just_audio-v0.10.5`,
`just_audio/android/build.gradle` khai:

```gradle
def exoplayer_version = "1.4.1"
implementation "androidx.media3:media3-exoplayer:$exoplayer_version"
implementation "androidx.media3:media3-exoplayer-dash:$exoplayer_version"
implementation "androidx.media3:media3-exoplayer-hls:$exoplayer_version"
implementation "androidx.media3:media3-exoplayer-smoothstreaming:$exoplayer_version"
```

⇒ **HLS/M3U8, DASH/MPD, progressive MP3/AAC/OGG đã phát được, thêm 0 byte.** Desktop
đã có `media_kit`/libmpv (cũng phát HLS). `just_audio` còn có sẵn
`icyMetadataStream` và ví dụ chính thức `example_radio.dart`. Nghĩa là **không cần
thêm dependency nào** cho bản đầu — đây là lý do chính khiến giá tính năng chỉ 91 KB.

### 4.2 Chỗ đặt

| Việc | Chỗ | Không được |
|---|---|---|
| Model + kho đài | `lib/features/radio/models/station.dart`, `.../services/station_store.dart` | Không nhét vào `lib/models/` chung |
| Phân giải playlist | `lib/features/radio/services/stream_playlist_resolver.dart` (thuần Dart, **0 import Flutter**) | Không gọi mạng trong hàm parse |
| Client danh mục | `.../radio/radio_browser_client.dart` (dùng `http` đã có) | Không thêm SDK lạ |
| Phát | Thêm `playStream(Uri)` vào `AudioPlayerService` **bên cạnh** API file | Không sửa đường dẫn realtime/FFI của UltraTimeStretch |
| UI | Sheet «Tìm đài» + danh sách đài trong **Tab Nghe** (đã có hàng đợi từ PLAN-039) | Không thêm tab thứ 8, không thêm màn hình rời |
| Gói dữ liệu | `great_library` (`PackType` append-only ⇒ thêm `radio` ở **cuối** enum) | Không dựng trình tải thứ hai |
| i18n | ARB + 4 locale ưu tiên (`hi/zh/zh_TW/si`) ngay trong PR | Không hard-code tiếng Việt ra `Text` |

### 4.3 Ràng buộc riêng của một nguồn «luôn trực tiếp»

I4Up là app offline-first; radio là nguồn **live** đầu tiên. Ba luật để không phá
bản sắc đó:

1. Không mạng ⇒ không được là màn hình trắng: hiện **gói khởi động** (đài đã chọn
   sẵn) + đài đã lưu trong máy, kèm nhãn «cần mạng để phát».
2. **Không time-stretch radio live.** 0,05×–10× là cho file; kéo dãn một luồng
   sống sẽ trôi buffer vô hạn. Nếu owner muốn «nghe chậm radio», phải là tính năng
   ghi-rồi-nghe (khác hoàn toàn, và có vấn đề bản quyền) — **không làm trong bản này**.
3. Không tự động phát khi mở app, không tự tải ảnh bìa/không gọi mạng khi người
   dùng chưa bấm (đúng tinh thần ADR-0074/ADR-0099: không tải gì lúc bootstrap).

---

## 5. Chi phí dung lượng — phần đo được

| Hạng mục | Số | Nguồn |
|---|---:|---|
| Ngân sách dung lượng Android arm64 của repo | **195,8 MB** baseline, **+9,8 MB** cho phép | `tool/baseline_app_sizes.json` + `tool/size_guard.py` (budget 5 %) |
| `assets/` hiện tại | **14,0 MB** (fonts 5,9 · dictionary 3,5 · db 1,7 · iconize 1,5 · icons 0,9…) | `scripts/omnibeat_survey.py` |
| Tỉ lệ byte/dòng Dart trong `lib/features` | **36,7 byte/dòng** (223.648 dòng / 7,8 MB) | như trên |
| Chi phí mã của cả đường ống đài | **~2.550 dòng ≈ 91 KB ≈ 0,91 %** ngân sách | §6 bảng chi tiết |
| OmniBeat APK (để so sánh) | 5,3–6,4 MB | GitHub Releases |

### 5.1 Chi phí dữ liệu (ước lượng có công thức, chưa đo được offline)

Danh mục Radio Browser: **53.377 đài / 225 quốc gia** (11-2026) đến **69.932 đài /
235 quốc gia** (12-2026, `/json/stats` của mirror `de1`). Một bản ghi đầy đủ ~0,9–1,0 KB
JSON; bản tinh gọn 8 trường (`stationuuid, name, url_resolved, tags, countrycode,
codec, bitrate, favicon`) ~0,35 KB.

| Phương án dữ liệu | Thô | Nén (gzip ≈ 7:1) | Đánh giá |
|---|---:|---:|---|
| Không nhúng, chỉ gọi API + cache TTL | 0 B | 0 B | ✅ mặc định |
| Gói khởi động 150 đài đã chọn (Dhamma/en/vi/zh/hi/si) | 25–60 KB | ~10 KB | ✅ nhúng |
| Bản sao tinh gọn toàn danh mục (offline thật) | 18–25 MB | 3,5–5 MB | ⚠️ tải theo nhu cầu |
| Bản sao đầy đủ mọi trường | 50–66 MB | 7–9 MB | ❌ |

Cách đo lại khi có mạng (để thay số ước lượng bằng số thật):

```bash
UA='I4Up/1.41 (+https://github.com/Pabhassaracitto/In4Up)'
BASE=$(curl -s -H "User-Agent: $UA" 'https://all.api.radio-browser.info/json/servers' \
        | python3 -c 'import json,sys,random; s=json.load(sys.stdin); random.shuffle(s); print("https://"+s[0]["name"])')
curl -s -H "User-Agent: $UA" "$BASE/json/stations?hidebroken=true&limit=1000" \
  | python3 -c 'import json,sys; d=json.load(sys.stdin); \
k=("stationuuid","name","url_resolved","tags","countrycode","codec","bitrate","favicon"); \
full=len(json.dumps(d)); trim=len(json.dumps([{x:r.get(x) for x in k} for r in d])); \
print("đài/1 bản ghi: full=%.0f B trim=%.0f B"%(full/len(d), trim/len(d)))'
```

---

## 6. Quyết định chi phí: nhúng hay tải (bảng ngưỡng)

Ngưỡng dùng chung cho mọi tính năng mới, không riêng radio (đã ghi thành ADR-0103):

| Lát cắt | Kích thước | Ngưỡng | Quyết định |
|---|---|---:|---|
| Nhân: parse playlist, ICY, model, kho đài, nhập/xuất | 11–16 KB mỗi lát | ≤ **512 KB** | **NHÚNG SẴN** — phải có ngay lần mở đầu, không được phụ thuộc mạng |
| Danh mục đài trực tuyến | 0 B (API) | — | **MẠNG + cache TTL** |
| Gói khởi động 150 đài | 25–60 KB | ≤ 512 KB | **NHÚNG SẴN** |
| Ảnh bìa đài | 0 B | — | **MẠNG + LRU trên đĩa** |
| Bản sao toàn danh mục để offline | 3,5–25 MB | ≥ **8 MB** | **TẢI THEO NHU CẦU** qua `great_library` pack |
| Vùng xám 512 KB – 8 MB | — | — | Nhúng **nếu** >50 % người dùng chạm trong phiên đầu; ngược lại tải |

Vì sao ngưỡng đặt ở đó (không phải cảm tính):

- **512 KB** ≈ 5 % ngân sách 5 % (9,8 MB) — một tính năng lẻ không được ăn quá 1/20
  «khoản vay» dung lượng mà `size_guard` cho phép. Dưới ngưỡng này, chi phí thêm một
  bước tải (UI tiến trình, lỗi mạng, checksum, phiên bản) **lớn hơn** chi phí byte.
- **8 MB** là mức mà một bước tải trở nên *đáng*: nó tương đương ~4 % APK Android
  hiện tại, đủ để người dùng ở mạng di động phải nghĩ. Đây cũng là chỗ tiền lệ
  trong repo đã chọn tải: model VieNeu **188 MB** ra khỏi APK, thư viện native vài
  MB thì ở lại (ADR-0091); linh vật 3D 5–15 MB mặc định tắt, 2D Lottie nhúng
  (ADR-0099).
- **Dữ liệu chết nhanh** là lý do thứ ba, riêng cho danh mục đài: URL đài chết theo
  tháng (chính Radio Browser phải kiểm tra từng đài hằng ngày và đánh dấu
  `lastcheckok`). Nhúng bản sao 25 MB nghĩa là nhúng **sai** sau vài tháng — nặng và
  lỗi thời cùng lúc.

### 6.1 So sánh ba phương án

| | A. Nhúng tất cả | B. «Plugin» tải cả tính năng | C. **Nhúng nhân + tải dữ liệu** |
|---|---|---|---|
| Δ dung lượng cài | +25–66 MB (vượt 2,5–7× ngân sách ⇒ `size_guard` đỏ) | +0 khi mới cài, +MB khi tải | **+91 KB mã + 25–60 KB seed** |
| Lần mở đầu, không mạng | tốt | **màn hình trống** | tốt (seed + đài đã lưu) |
| Khả thi kỹ thuật | có | **không** (Dart AOT, không nạp mã runtime) | có |
| Dữ liệu cũ | nhúng sai vĩnh viễn (bản phát hành đóng băng) | cập nhật được | cập nhật được |
| Công sức | nhỏ | lớn (trình tải + ABI + ký + rollback) | nhỏ |
| Kết luận | ❌ | ❌ | ✅ |

---

## 7. Lộ trình card (đề xuất — **chưa** ghi vào KANBAN)

> Nhánh con không được sửa `KANBAN.md`; đây là danh sách để HUB/owner tạo thẻ.
> Mỗi thẻ ghi kèm **ngân sách byte** — vượt là CI `size_guard` đỏ.
>
> **Mã việc dùng vùng `STREAM`** (không phải `OMNI-…` như bản nháp đầu): cổng
> `tool/ma_viec_guard.py` chỉ nhận vùng có trong `VALID_AREAS` (đã có `STREAM`),
> và `tool/hop_thu.py` chỉ nhận mã **ba phần** `<VÙNG>-<SỐ>-<VIỆC>` — mã hai
> phần như `OMNI-002` sẽ bị cả hai cổng từ chối. Đổi ngay ở tài liệu để không
> sinh thẻ KANBAN sai dạng.

| Mã | Việc | Ngân sách | Nghiệm thu |
|---|---|---|---|
| `STREAM-003-STATION-STORE` | Model `RadioStation` + kho Hive (yêu thích/tag/sắp xếp) | ≤ 20 KB | Test thuần: thêm/xoá/sắp xếp/khôi phục; không mạng |
| `STREAM-002-PLAYLIST` | `StreamPlaylistResolver` (PLS/M3U/XSPF/ASX, URL tương đối, `Content-Type`) | ≤ 15 KB | ≥ 20 test với fixture chuỗi thật; không import Flutter |
| `STREAM-005-CATALOG` | Client Radio Browser (mirror DNS + xáo, facet cache 3 ngày, `hidebroken`) | ≤ 18 KB | Test với transport giả; lỗi mạng ⇒ dùng cache cũ |
| `STREAM-006-LIVE-PLAY` | Mở `playStream(Uri)` + hàng đợi đài + sleep timer | ≤ 15 KB | Máy thật: phát 3 định dạng, mất mạng giữa chừng có thông báo; **không đụng** `lib/ffi/` |
| `STREAM-004-OMNIBEAT-IMPORT` | Nhập JSON v2 + TXT của OmniBeat (Merge/Replace) | ≤ 15 KB | Nhập file thật của OmniBeat, không mất đài, chống file rác |
| `STREAM-010-ARTWORK` | Ảnh bìa + LRU đĩa (hoặc quyết định bỏ ở bản đầu) | 0–10 KB | Có/không ảnh đều không crash |
| `STREAM-007-STATION-UI` | UI: sheet «Tìm đài» + danh sách trong Tab Nghe (ARB đủ 4 locale) | ≤ 45 KB | HIG/token xanh, không chuỗi `vi` khi locale ≠ vi |
| `STREAM-008-SEED-PACK` | Gói khởi động 150 đài (dữ liệu, không mã) | 25–60 KB | Mở máy bay: vẫn thấy đài seed; mỗi URL có `lastcheckok` tại thời điểm soạn |
| `STREAM-009-OFFLINE-PACK` (tuỳ chọn) | Pack `radio` offline toàn danh mục qua `great_library` | 3,5–25 MB **tải sau** | Tải/resume/verify SHA-256/xoá sạch; không có trong APK |

**Cổng dung lượng cho cả nhánh:** `flutter build apk --analyze-size` — Δ APK arm64
≤ **1,5 MB** (kỳ vọng ~0,3–0,6 MB); vượt là dừng lại hỏi owner.

---

## 8. Rủi ro và điều chưa biết (nói thẳng)

1. **Radio Browser là dịch vụ tình nguyện** — F-Droid còn gắn nhãn «TetheredNet» cho
   chính OmniBeat. Nếu họ đổi API/ngừng hoạt động, tính năng tìm đài chết theo.
   Giảm thiểu: gói khởi động + nhập URL/JSON thủ công + `hidebroken` ⇒ app vẫn dùng được.
2. **Bản quyền nội dung**: chỉ phát trực tiếp, **không tải về, không ghi âm, không
   cắt đoạn** thành nội dung học. Không làm «radio slow-down», không làm «lưu bài hát».
3. **iOS/desktop ICY metadata** chưa đo được trên thiết bị. Kế hoạch: có thì hiện
   «đang phát», không có thì hiện tên đài — không được để trắng chỗ.
4. **Δ APK thật** chưa đo (sandbox không có Flutter SDK). Con số 91 KB là **mã
   nguồn**; AOT + tree-shake có thể nhỏ hơn hoặc lớn hơn. Vì thế có cổng 1,5 MB ở §7.
5. **Chưa có test nào để thừa kế**: OmniBeat 0 file test. Mọi test ở I4Up là viết mới
   — đừng tưởng «hành vi đã được chứng minh».
6. **`pubspec.lock` đang lệch**: ghi `audio_service 0.18.19` + `audio_session 0.2.2`
   là *direct main*, nhưng `pubspec.yaml` **không còn khai báo**. Nếu bản radio cần
   thông báo media trên khóa màn hình thì phải **khai báo lại tường minh** (gói đã
   từng có trong cây phụ thuộc, không phải công nghệ mới) — hoặc chấp nhận phát
   không có notification ở bản đầu. Việc này thuộc `STREAM-006-LIVE-PLAY`, cần owner chốt.

---

## 9. Dựng lại mọi con số trong tài liệu này

```bash
git clone --depth 1 https://github.com/Vikindor/omnibeat.git /tmp/omnibeat
python3 scripts/omnibeat_survey.py --omnibeat /tmp/omnibeat \
  > docs/reports/OMNIBEAT-SURVEY-2026-12-31.md
python3 tool/size_guard.py --list          # ngân sách dung lượng của repo
```

Mọi bảng ở §2, §5 do script sinh; cột LOC §3, §6 là ước lượng có ghi căn cứ ngay
trong `SLICES` của script (sửa căn cứ ⇒ sửa số, không sửa tay tài liệu).

---

## 10. Trạng thái cổng máy (chạy trong nhánh con)

`python3 scripts/check_commit_ready.py`:

| Cổng | Kết quả |
|---|---|
| `dart_glass_lint` (1.175 file `lib/`) | ✅ 0 lỗi — nhánh này **không** sửa mã Dart |
| pack i18n ưu tiên | ✅ 4.955 entry khớp |
| số liệu README | ❌ **chỉ một số**: ADR 127 ⇒ **128** vì tài liệu này thêm `docs/adr/0103-…` |

Theo `AGENTS.md`, **nhánh con không được sửa `README.md`/`README.vi.md` kể cả số
liệu** (HUB độc quyền). Vì vậy dòng `**128** ADR files` để HUB ghi sau khi nhập:

```bash
python3 scripts/check_commit_ready.py --fix   # chỉ sửa đúng số liệu README
```

Không có lỗi nào khác; không có thay đổi `pubspec.yaml` / `KANBAN.md` / `PLAN.md`.

---

## 11. Khuyến nghị của agent: **có tích hợp, nhưng cắm rễ trước — mọc cành sau**

Owner hỏi «theo bạn nên tích hợp vô dự án hiện tại không». Trả lời: **có**, với phạm
vi hẹp hơn bảng 9 card ở §7, và chia theo **cái gì cần máy thật / cái gì không**.

### 11.1 Vì sao nên (3 lý do, không phải cảm tính)

1. **Đúng chỗ trống lớn nhất của vòng học.** Bốn nguồn nghe hiện tại — file tự
   mang vào, YouTube, PDF, Tipiṭaka — đều do người dùng **mang đến**. Radio là nguồn
   *vô hạn, miễn phí, giọng bản ngữ thật, nhiều accent/ngôn ngữ*, đúng thứ người
   học CEFR thấp–trung thiếu nhất: nghe «tiếng Anh thật» thay vì tự đi xoay audio.
2. **Giá rẻ nhất trong backlog tính theo byte.** 91 KB mã nguồn, **0 dependency
   mới**, Δ APK kỳ vọng 0,3–0,6 MB trên nền 195,8 MB. Không có hạng mục nào khác
   trong danh sách chờ có tỉ lệ giá-trị/dung-lượng tốt như vậy.
3. **Nhân có giá trị độc lập với radio.** Đã kiểm: `lib/` **không có** chỗ nào đọc
   `.m3u`/`.pls`/`.xspf` ⇒ người dùng có playlist `.m3u` trong máy/Drive hiện phải
   thêm từng file một. `STREAM-002-PLAYLIST` sửa luôn lỗ hổng đó cho thư viện audio cục bộ —
   lợi ích có thật **kể cả khi không bao giờ làm UI radio**.

### 11.2 Vì sao chưa nên làm cả gói ngay

- **Nút thắt của dự án là nghiệm thu thiết bị, không phải viết thêm.** Nhánh này
  đang **124 thẻ đang làm**, khoảng **100 thẻ chờ nghiệm thu máy**. Ba card radio
  (`STREAM-006-LIVE-PLAY` âm thanh, `STREAM-007-STATION-UI` UI, `STREAM-008-SEED-PACK` seed) đều **cần máy thật** ⇒
  chúng làm nặng đúng chỗ đang nghẽn. Bốn card còn lại thì **không cần máy**.
- **Radio là nguồn live đầu tiên, đi ngược câu chuyện offline-first.** Không phải
  lý do để bỏ, nhưng là lý do để nó **không** được làm mặc định: phải có nhãn
  «Trực tiếp (cần mạng)», không tự phát, không tải nội dung, ghi công rõ.
- **Không thừa kế được gì:** OmniBeat có **0 file test**, nên mọi hành vi vẫn phải
  chứng minh lại từ đầu — không được coi là «đã chạy rồi».

### 11.3 Nên làm gì, theo thứ tự

| Đợt | Card | Vì sao đợt này | Cần máy thật? |
|---|---|---|---|
| **Ngay** | `STREAM-002-PLAYLIST` resolver (+ dùng cho `.m3u`/`.pls` cục bộ) | Thuần Dart, test được, 15 KB, có lợi cả khi không làm UI | ❌ |
| **Ngay** | `STREAM-003-STATION-STORE` model + kho đài (Hive) | 20 KB, test máy được, là nền của mọi thứ sau | ❌ |
| **Ngay** | `STREAM-004-OMNIBEAT-IMPORT` nhập JSON/TXT OmniBeat | 15 KB, mở cửa di trú người dùng OmniBeat | ❌ |
| **Sau beta 1.29.0** (khi nợ nghiệm thu máy giảm) | `STREAM-005-CATALOG` client danh mục → `STREAM-006-LIVE-PLAY` stream + notification → `STREAM-007-STATION-UI` UI → `STREAM-008-SEED-PACK` seed | Chuỗi này mới cần máy thật để nghiệm thu | ✅ |
| **Không làm** | `STREAM-009-OFFLINE-PACK` mirror offline toàn danh mục; time-stretch radio; ghi âm/tải nội dung đài | Dữ liệu chết theo tháng; time-stretch luồng sống = trôi buffer; bản quyền | — |

### 11.4 Điều kiện đổi ý (stop rules)

- Nếu mục tiêu quý tới là **giảm nợ nghiệm thu máy** ⇒ hoãn cả 3 card «ngay», không
  riêng radio. Radio không phải ngoại lệ.
- Nếu mục tiêu là **một tính năng mới để kể trong bản kế** ⇒ radio là ứng viên rẻ
  nhất và đúng bản sắc «Nghe» nhất; làm đợt 1 + đợt 2 liền nhau.
- Nếu Radio Browser đổi API/ngừng dịch vụ trước khi `STREAM-005-CATALOG` xong ⇒ dừng ở đợt 1
  (resolver + kho + nhập tay vẫn dùng được, chỉ mất phần «tìm đài»).

**Kết luận một câu:** nên tích hợp — nhưng lấy **~50 KB phần không cần máy thật**
ngay (và nó sửa luôn lỗ hổng nhập playlist cục bộ), còn phần cần máy thật thì xếp
sau đợt trả nợ nghiệm thu, và không bao giờ nhúng bản sao danh mục đài.

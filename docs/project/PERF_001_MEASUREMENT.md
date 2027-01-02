# PERF-001 — Đo RAM & khựng trên MÁY THẬT

> Task: `PERF-001` (giảm RAM, hết khựng) — **không chuyển Rust**, không đổi
> kiến trúc, không đổi UI/UX.
>
> File này là **quy trình đo** + **biên bản những gì đã xét & loại**. Các ô số
> liệu "trước / sau" **CỐ Ý ĐỂ TRỐNG**: agent làm việc trong sandbox **không có
> Flutter/Android SDK, không adb, không thiết bị** ⇒ mọi con số RAM dưới đây
> phải do owner đo trên máy thật. **Không có số nào trong file này là số đo
> thật của app.**

---

## 1. Chuẩn bị (một lần)

```bash
# Bản build cần đo: flavor stable, profile hoặc release (debug làm số RAM sai)
flutter build apk --profile --flavor stable
adb install -r build/app/outputs/flutter-apk/app-profile-stable.apk

# Xác nhận đúng package (flavor khác nhau ⇒ package khác nhau)
adb shell pm list packages | grep in4up
#  com.in4up          ← stable
#  com.in4up.dev      ← dev (KHÔNG dùng để so sánh với stable)
#  com.in4up.beta     ← beta
```

DevTools (để chụp heap Dart):

```bash
adb forward tcp:9222 localabstract:flutter-devtools   # hoặc dùng nút "DevTools" trong IDE
```

---

## 2. Đo tổng RAM tiến trình (TOTAL PSS) — lệnh copy-paste được

```bash
# (a) 1 lần, đọc dòng TOTAL PSS
adb shell dumpsys meminfo com.in4up | grep -E "TOTAL PSS|TOTAL RSS|Native Heap|Dalvik Heap|Graphics|GL mtrack"

# (b) Theo dõi liên tục mỗi 2 giây (Ctrl+C để dừng) — thấy "RAM leo dốc" hay không
while true; do
  adb shell dumpsys meminfo com.in4up | grep "TOTAL PSS";
  sleep 2;
done
```

Cách đọc nhanh 3 dòng quan trọng:

| Dòng | Nghĩa | Nếu tăng nhiều ⇒ thủ phạm |
|---|---|---|
| `Native Heap` | bộ nhớ C++ (llama.cpp GGUF, sherpa-onnx, audio.cpp) | **model đang nạp** ⇒ PERF-001-B (nhả model) |
| `Graphics` / `GL mtrack` | texture/ảnh đã decode | **ảnh** ⇒ PERF-001-A (`cacheWidth`, hạn mức cache) |
| `Dalvik Heap` (Dart) | object Dart | parse/dựng object quá nhiều ⇒ PERF-001-D |

> Trên Android 11+ nên dùng `adb shell dumpsys meminfo <pid>` (theo pid) nếu
> có nhiều process cùng package.

---

## 3. Chụp heap snapshot ở 4 mốc

Mỗi mốc: mở DevTools → **Memory** → `Take Heap Snapshot`, đặt tên
`moc1..moc4`. Giữa các mốc **không** force-stop app (để thấy RAM có được trả
lại hay không).

| Mốc | Thao tác trước khi chụp | Câu hỏi cần trả lời |
|---|---|---|
| **M1** | Mở app, đứng ở tab Đọc (chưa mở gì) | Nền của app là bao nhiêu? |
| **M2** | Mở 1 PDF 50 trang, cuộn hết, **quay lại** tab Đọc | Rời màn PDF xong RAM có tụt? (PERF-001-A) |
| **M3** | Mở sheet chọn ảnh của 1 từ, cuộn ~200 ảnh từ vựng, đóng sheet | Ảnh có bị giữ mãi? (`imageCache` ≤ 48 MB?) |
| **M4** | Dịch 1 đoạn bằng Hy-MT offline, **chờ 5–6 phút** không thao tác | Model có được nhả? (PERF-001-B) |
| **M5** *(tuỳ chọn)* | Sau M4, dịch lại 1 đoạn | Nạp lại được, không báo "chưa import model"? |

Với mỗi mốc ghi lại: **TOTAL PSS**, **Native Heap**, **Graphics**, và (nếu
đang chạy bản debug) số ở **Settings → Quản lý Model AI → Hiệu năng & bộ nhớ →
Chẩn đoán bộ nhớ** (màn này **chỉ có ở build debug**, `kReleaseMode` guard).

---

## 4. Đọc kết quả ⇒ chọn việc

| Quan sát | Kết luận | Việc tương ứng |
|---|---|---|
| Native Heap cao & **không tụt** sau M4 | model GGUF còn nằm trong RAM | PERF-001-B (watchdog) — kiểm logcat `[in4up-perf] unload ...` |
| Graphics/GL cao & tăng dần khi cuộn ảnh | ảnh decode quá to / cache quá lớn | PERF-001-A (`cacheWidth`, `ImageCachePolicy`) |
| Dalvik Heap tăng vọt khi mở file text/LRC lớn | parse trên luồng UI | PERF-001-D (isolate) |
| TOTAL PSS tụt sau M4 nhưng M5 lỗi | watchdog nhả **quá tay** | tắt công tắc "Nhả model khi rảnh" + báo lại kèm logcat |

Xem log watchdog:

```bash
adb logcat -s flutter | grep "in4up-perf"
# [in4up-perf] image-cache: tối đa 48 MB / 160 ảnh
# [in4up-perf] image-cache trim #1 (…)
# [in4up-perf] unload hymt sau 300s rảnh
```

---

## 5. Bảng "TRƯỚC / SAU" — **owner điền** (để trống có chủ ý)

Thiết bị: `________` · Android: `________` · Build: `________`

| Mốc | TRƯỚC — TOTAL PSS | TRƯỚC — Native Heap | TRƯỚC — Graphics | SAU — TOTAL PSS | SAU — Native Heap | SAU — Graphics |
|---|---|---|---|---|---|---|
| M1 app mới mở | | | | | | |
| M2 sau PDF 50 trang (đã quay lại) | | | | | | |
| M3 sau cuộn 200 ảnh từ vựng | | | | | | |
| M4 sau dịch Hy-MT + 5 phút rảnh | | | | | | |
| M5 dịch lại sau khi nhả (nạp lại) | | | | | | |

Ghi chú của owner:

```
(khựng còn không? ở màn nào? mất bao lâu? …)
```

---

## 5b. Cách NHANH NHẤT để có số: `tool/perf_001_measure.sh` (~15 phút)

Không cần nhớ lệnh, không cần DevTools: script gom đúng M1–M5 của §3 thành 5
lần bấm Enter, tự ghi CSV + log watchdog, và in ra **một bảng Markdown** để
dán lại cho agent.

```bash
# 1) Cài bản CẦN ĐO (profile, flavor stable — debug làm số RAM sai)
flutter build apk --profile --flavor stable
adb install -r build/app/outputs/flutter-apk/app-profile-stable.apk

# 2) Mở app, để yên ở tab Đọc, rồi chạy
bash tool/perf_001_measure.sh
#    (máy khác package: PKG=com.in4up.dev bash tool/perf_001_measure.sh)

# 3) Muốn biết % giảm: chạy lại trên bản build từ commit NỀN rồi đặt tên khác
#    git checkout b4a64258 && flutter build apk --profile --flavor stable
#    CASE=truoc bash tool/perf_001_measure.sh
```

Kết quả nằm trong `perf-out/`: `<sau|truoc>-<thời điểm>-table.md` (bảng để dán),
`-raw.txt` (dumpsys nguyên văn), `-perf.log` (log `[in4up-perf]`).

**Không cần bản TRƯỚC vẫn kết luận được** — chỉ cần bản SAU:
`M4 < M2/M3` ⇒ watchdog nhả model thật; `Graphics` ở M3 không leo dốc ⇒ trần
48 MB đúng; `Dalvik Heap` không vọt khi mở file lớn ⇒ parse đã ra khỏi luồng UI.

### Không có PC / không cài được adb?

Dùng màn **chẩn đoán trong app** (chỉ build **debug**):
`Cài đặt → Quản lý Model AI → mục 9 "Hiệu năng & bộ nhớ" → "Chẩn đoán bộ nhớ"`.
Màn này hiện `ImageCache` (MB đang giữ / trần), số ảnh, **RAM tiến trình (RSS)**,
số lần cache bị trim. Chụp màn hình ở **M1, M3, M4** là đủ để agent nhận định
(thiếu `Native Heap` riêng — chỉ có RSS, nhưng RSS tụt sau M4 vẫn là bằng chứng).

### Dán lại cho agent cái gì

1. Khối bảng Markdown (`*-table.md`) — bắt buộc.
2. Ảnh chụp màn hình chẩn đoán (nếu đo bằng đường không adb).
3. Các dòng `[in4up-perf]` trong `*-perf.log` (có `unload ... sau 300s rảnh`?).
4. Mô tả khựng: màn nào, bao lâu, có lặp lại, mở file LRC dài có thấy giật không.

---

## 6. Kỳ vọng của code đã sửa (**kỳ vọng**, không phải số đo)

| Việc | Kỳ vọng | Căn cứ |
|---|---|---|
| PERF-001-A hạn mức ảnh | Trần ảnh giảm từ **100 MB → 48 MB**, số ảnh 1000 → 160 | `lib/services/image_cache_policy.dart` |
| PERF-001-A `cacheWidth` | Ảnh thumbnail decode **160 px** thay vì ảnh web 1280 px ⇒ mỗi ảnh nhỏ hơn ~64× số điểm ảnh | `ImageCachePolicy.thumbCacheWidth` |
| PERF-001-B nhả model khi rảnh | Native Heap tụt sau M4 (Hy-MT Q4_K_M **~1,13 GB** theo `hymt_engine.dart:448` `expectedBytes`; VieNeu Q8_0 ~170 MB; Gemma bf16 ~292 MB) | log `[in4up-perf] unload …` |
| PERF-001-D parse isolate | Mở LRC 2 giờ / text lớn: khung hình **không** rơi | `parseLrcContentOffThread`, `splitTextOffThreadIfLarge` |

---

## 7. Đã xét và **LOẠI** (không sửa code)

### 7.1 Catalog i18n (3,4 MB nguồn) — **LOẠI**, lợi ích < 2 MB

Đo lại bằng script (2026-11-08, nhánh `arena/e563943a-in4up`):

| File | Dung lượng nguồn | Entry |
|---|---|---|
| `lib/core/language/generated_priority_native_pack.dart` | 1,85 MB | 3.554 (399 có placeholder `{}`) |
| `lib/core/language/generated_ui_translations.dart` | 0,92 MB | 982 (52 có placeholder) |
| `lib/core/language/priority_ui_overrides.dart` | 0,44 MB | 1.212 (**66** có placeholder) |
| `lib/core/language/generated_legacy_ui_fallbacks.dart` | 0,16 MB | 2.252 (309 có placeholder) |
| **Tổng** | **3,38 MB chữ** | |

Lý do **KHÔNG** tái cấu trúc:

1. Cả 4 catalog là **`const` map** ⇒ ở build AOT nằm trong vùng dữ liệu
   **chỉ-đọc** của binary, **không** nằm trong Dart heap; OS có thể đẩy ra khi
   thiếu RAM ⇒ **không phải** 3,4 MB heap.
2. Phần **thật sự dựng object lúc chạy** (`_templateCatalogs` trong
   `lib/core/language/app_ui_translations.dart:22` — chỉ entry **có `{}`**):
   **399 + 52 + 66 = 517 template**. (Ước lượng trước đó ghi 399+52+65 = 516 —
   chênh 1 entry do cách đếm; đã đếm lại bằng script, con số đúng là 517.)
3. Kết luận: lợi ích **< 2 MB** ⇒ **không đáng** đổi rủi ro 26 file ARB +
   rule #5 (sàn T2 = 1,0 cho `hi/zh/zh_TW/si`).
4. **Không tìm thấy** chỗ nào tạo object lúc chạy nhiều hơn 517 template ⇒
   không có gì để báo owner.

⇒ **Diff i18n của PERF-001 chỉ có 8 chuỗi MỚI** cho mục "Hiệu năng & bộ nhớ"
(`priority_ui_overrides.dart` + `generated_legacy_ui_fallbacks.dart` +
`tool/legacy_ui_english_overrides.json`), **không** sửa cấu trúc catalog, không
đụng `lib/l10n/*.arb`.

### 7.2 STT/Sherpa — **CỐ Ý** không nối watchdog (quy tắc dừng #3)

Đã đọc code trước khi nối:

* `packages/in4up_stt/lib/sherpa_model_manager.dart:3016` — `dispose()` đóng
  `asrState` / `piperState` / `vadState` rồi đặt `_instance = null`. Đây là
  **teardown singleton**, KHÔNG phải "nhả model". Gọi nó từ watchdog lúc app
  đang chạy sẽ làm **hỏng mọi listener** của màn Quản lý Model AI.
* `packages/in4up_stt/lib/stt_service_facade.dart:1365` — `dispose()` cũng là
  teardown facade (đóng `_progressSubject`, `_partialSubject`).
* Model sherpa **đã được free sau MỖI lần transcribe**:
  `SherpaSttEngine.dispose()` (`packages/in4up_stt/lib/stt_engine_sherpa.dart:759`,
  gọi `_offline?.free()`) và facade gọi nó trong `finally`
  (`stt_service_facade.dart:1124`). ⇒ Không có model sherpa "nằm không" để nhả.

⇒ Cần một `unloadModel()` **riêng** trên engine STT trước khi nối watchdog.
Việc này **vượt phạm vi** PERF-001 (đổi API nội bộ của package STT) ⇒ **chờ
owner quyết định**, không tự làm.

### 7.3 `web_reader` — không có widget ảnh Flutter để thêm `cacheWidth`

`lib/features/web_reader/**` render ảnh **trong WebView** (HTML), không dùng
`Image.network`/`Image.file` ⇒ bước "thêm cacheWidth cho web_reader" của
PERF-001-A **không áp dụng được** cho ảnh trong bài đọc. Test
`test/perf/image_cache_policy_test.dart` pin lại sự thật này để không ai tưởng
bị bỏ sót.

---

## 8. Việc **CHƯA** kiểm được trong sandbox (đúng sự thật)

1. **Không có Flutter/Android SDK, không adb, không thiết bị** ⇒ chưa build
   APK, chưa chạy app, **chưa có một số RAM nào**.
2. Mọi kiểm chứng ở trên là **test Dart thuần / source-scan chạy trên CI**
   (`.github/workflows/app_analyze.yml` step `PERF-001`), không phải đo máy thật.
3. Hành vi native khi `dispose()` model giữa 2 lượt dùng (Hy-MT isolate kill,
   VieNeu `audio.cpp` free, Gemma isolate kill) **chưa** chạy trên máy thật —
   chỉ suy ra từ code đã có (facade tự `restartEngine` khi state = `disposed`).
4. Cảm giác "hết khựng" chỉ owner xác nhận được (mở PDF 50 trang, cuộn 200
   ảnh, mở LRC 2 giờ).

---

## 9. Chỉ có điện thoại + Termux (không có máy tính) — làm được gì?

Owner hiện không có PC. Mọi bước dưới đây chạy **trên chính điện thoại**.

### 9.1 Cài công cụ (một lần)

```bash
pkg update && pkg install -y python git gh unzip android-tools
gh auth login            # chọn GitHub.com → HTTPS → login bằng trình duyệt (device code)
```

### 9.2 Lấy APK về điện thoại (không cần build trên máy)

**Bản beta đã phát hành (đường chắc chắn nhất — tên tệp phải tra, KHÔNG đoán):**

```bash
gh release list --limit 5                       # xem tag đang có
gh release view 1.41.1-beta.1 --json assets \
  --jq '.assets[].name'                         # in TÊN THẬT của asset
gh release download 1.41.1-beta.1 \
  --pattern 'in4up-Android-*.apk' --dir ~/apk    # tải đúng tệp .apk (không phải zip)
ls -lh ~/apk
termux-open ~/apk/in4up-Android-*.apk            # trình cài đặt Android
sha256sum ~/apk/*.apk                            # đối chiếu SHA256SUMS.txt của release
```

**Artifact của một run CI (chỉ có sau khi workflow có bước upload):**

```bash
gh run list --limit 10                           # tìm run có artifact APK
gh run view <RUN_ID>                             # xem mục "Artifacts" — tên thật
gh run download <RUN_ID> -n '<tên-artifact>' --dir ~/dl
ls -lh ~/dl                                      # artifact có thể là .apk HOẶC .zip
```

⚠️ `gh run download` **không** phải lúc nào cũng tạo ZIP, và tệp bên trong **không**
phải lúc nào cũng tên `app-release.apk`. Luôn `ls` sau khi tải rồi mới mở/kích
hoạt. Không có artifact ⇒ nhờ cổng chạy `build_final_complete.yml` (workflow là
**nam châm**: agent không tự sửa).

### 9.3 Đo dung lượng + kiểm ABI ngay trên điện thoại

```bash
APK=$(ls -1 ~/apk/*.apk | head -1)     # đổi cho đúng tệp bạn vừa tải
bash tool/apk_size_report.sh "$APK"    # nặng ở đâu (nhóm, top phần tử, ABI)
bash tool/apk_abi_guard.sh  "$APK"     # CHẶN nếu còn ABI ngoài arm64-v8a
```

Không cần Flutter, không cần adb, không cần máy tính. Kết luận ABI do script đọc
**từ chính APK**, không dựa vào tên tệp. Chi tiết: `docs/project/SIZE_AUDIT.md` §5b.

### 9.4 Đo janky % / RAM: 2 đường, chọn đường nào chạy được

**Đường A — adb nối vào chính máy mình (Android 11+, "Gỡ lỗi không dây"):**

```bash
# Cài đặt → Hệ thống → Tuỳ chọn nhà phát triển → Gỡ lỗi không dây → Ghép bằng mã
adb pair localhost:<PORT_GHÉP>        # nhập mã 6 số trên màn hình
adb connect localhost:<PORT_KẾT_NỐI>
adb devices                           # phải thấy "device"
adb shell dumpsys gfxinfo com.in4up reset
# … giờ mở app, làm M1→M5 bằng tay …
adb shell dumpsys gfxinfo com.in4up | head -30
adb shell dumpsys meminfo com.in4up | head -20
```

⚠️ Đường này **không phải máy nào cũng chạy** (một số ROM chặn tự-kết-nối). Nếu
`adb devices` không ra `device` thì đừng mất thời gian — sang đường B.

**Đường B — không cần adb (luôn chạy được):**

1. Bật **Tuỳ chọn nhà phát triển → Hiển thị tốc độ làm mới / "GPU rendering profile"**
   để thấy cột frame trên màn hình khi cuộn — đủ để nói "mượt / khựng" bằng mắt.
2. Quay màn hình (`Ctrl` trong quick settings) 5 mốc M1–M5, gửi kèm.
3. Bản **debug** có màn chẩn đoán RAM (`PERF-001-C`): Cài đặt → (mục hiệu năng)
   → đọc số MB ảnh/model ngay trong app, chụp ảnh màn hình 5 mốc.
4. Log `[in4up-perf]` xem bằng `logcat` app (nếu có app đọc logcat) hoặc màn chẩn đoán.

**Số nào được coi là "bằng chứng"?** Chỉ số đọc từ §9.3/§9.4 trên máy thật của
owner. Không có số nào trong tài liệu này là số đo — mọi con số trong §6 đều ghi rõ
là **kỳ vọng**.

---

## 10. Trạng thái WATCHDOG sau rà PR #422 — **CHƯA NỐI ENGINE** (trơ)

Lý do (HUB nêu đúng): `checkIdle()` đánh dấu `unloaded` rồi `await
entry.unload()`, trong khi phía **engine** chưa có khoá vòng đời chung (VieNeu:
`await _core.dispose()` vs `synthesize()`/`init()`; Hy-MT: `disposeRuntime()`
vs `translate()`). Watchdog chỉ tuần tự hoá **phía mình**, không đóng được
khoảng hở check-then-act của engine khi `isBusy` vừa trả `false` mà request mới
vừa tới.

Đã làm trong lát này (đủ để phần native **không rủi ro** trong beta):
* **Công tắc một điểm** `ModelIdleWatchdog.engineWiringEnabled = false`:
  `register()` là no-op và `checkIdle()` trả `false` ngay ⇒ dù Hy-MT / VieNeu /
  hook Gemma vẫn còn lệnh gọi `register()`/`touch()` trong mã, **không** engine
  nào được theo dõi và **không** lệnh nhả model nào chạy.
* `defaultEnabled = false`; công tắc Settings **bị khoá** (`onChanged: null`)
  khi chưa nối để không hứa hẹn điều app chưa làm; khoá
  `perf_model_idle_unload_enabled` vẫn đọc/ghi nên lựa chọn của người dùng
  không mất khi bật lại.
* `ModelIdleWatchdog.effectiveEnabled(stored)` — hàm **thuần**, dùng chung ở
  `main()` và màn Settings: khi chưa nối thì **luôn** `false`, kể cả máy đã
  lưu `true` từ bản trước (HUB: "ai đã lưu true vẫn vào race"). Công tắc hiển
  thị **giá trị đang áp dụng** (TẮT) chứ không phải giá trị đã lưu.
* Tuần tự hoá phía watchdog: mọi `unload()` đi qua một chuỗi `Future`, thêm
  `drainUnloads()`.
* Test: ca **TRƠ** (bật công tắc + rảnh 1 giờ ⇒ `register()` không đăng ký,
  `checkIdle()` không nhả), 3 ca `Completer`, và source-scan chốt công tắc
  một điểm.

Điều kiện đổi `engineWiringEnabled` → `true` (ghi trong mã):
1. mỗi engine có `unload()`/`ensureLoaded()` đi qua CÙNG một khoá `Future`;
2. test `Completer` cho request-đến-lúc-đang-dispose, huỷ, lỗi, nạp lại, nhiều
   instance;
3. QA máy thật bật công tắc, dịch/đọc/TTS liên tục qua mốc 5 phút.

⇒ **M4/M5 trong bản này DỰ KIẾN không tụt** (watchdog trơ) và đó **không phải
lỗi**: chỉ số M1–M3 (ImageCache/PDF/Web) và M6 (parse isolate) có hiệu lực.
Muốn đo M4/M5 phải làm đủ (1)+(2)+(3) rồi bật công tắc một điểm.

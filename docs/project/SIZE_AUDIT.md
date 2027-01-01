# SIZE-001 — APK hơn 200 MB: nặng ở đâu, cắt được gì, có cần Rust

Ngày: 2026-11-08 · nhánh `arena/e563943a-in4up` · nối tiếp `PERF-001` (`docs/project/PERF_001_AUDIT.md`).
Điều kiện làm việc: **owner chỉ có điện thoại Android + Termux**, không có máy tính ⇒
mọi việc dưới đây phải làm được bằng điện thoại hoặc bằng CI của repo.

---

## 0. TL;DR — thứ tự làm, rẻ trước

| # | Việc | Cắt được | Rủi ro | Ai làm |
|---|------|----------|--------|--------|
| 1 | **Đo** bằng `tool/apk_size_report.sh <apk>` (§2) | — (chỉ để biết cắt chỗ nào) | 0 | owner, trên Termux, ~1 phút |
| 2 | `--split-debug-info=symbols/` khi build APK | vài MB từ `libapp.so` | 0 | cổng build (workflow là nam châm ⇒ cần owner) |
| 3 | Bật **R8** (`isMinifyEnabled`/`isShrinkResources`) | dex nhỏ hơn đáng kể | vừa — phải thử bản **beta** (đăng nhập Firebase/MLKit hay vỡ nếu thiếu keep-rule) | cần 1 bản beta + 1 lượt cài thử |
| 4 | **Gói tải sau** cho 3 asset nặng: `tipitaka.sqlite`, `cmudict.dict`, font NotoSerif | xem §3 (11,0 MB raw) | vừa — cần chỗ host + lần đầu dùng phải có mạng | thiết kế ở §4, làm dần theo tính năng |
| 5 | `GGML_CPU_ALL_VARIANTS=OFF` cho llama.cpp | thường là **miếng to nhất** trong `libllama.so` | vừa — máy mới có thể chậm hơn, phải đo lại M4/M5 | owner bật, đo lại bằng `tool/perf_001_measure.sh` |
| 6 | Gỡ bớt gói MLKit không dùng | mỗi gói vài MB + model | **quyết định tính năng** (không phải kỹ thuật) | owner quyết |

**Chuyển sang Rust: KHÔNG cần** — xem §6. Lý do ngắn: Rust không làm APK nhỏ đi,
không sửa được nguyên nhân khựng (đã sửa bằng lazy-list/cache/isolate), và vi phạm
đúng ràng buộc "không đổi kiến trúc" mà chủ dự án đặt ra.

---

## 1. Nguyên tắc số liệu

* Số nào **đo được trong repo** (byte thật của từng file asset, cấu hình build thật)
  thì ghi kèm số byte, ai cũng kiểm lại được.
* Số nào **chưa đo được** (dung lượng từng `.so` sau khi biên dịch, dung lượng dex…)
  thì ghi rõ là **giả thuyết + cách xác nhận**, **không** ghi thành số.
  Lý do: sandbox này không có Flutter/NDK, `third_party/*` (llama.cpp, audio.cpp,
  pdfium) là **submodule chưa checkout** ⇒ không có `.so` nào để cân.

---

## 2. Đo trước — 1 phút, trên điện thoại

```bash
pkg install python                 # Termux, một lần
bash tool/apk_size_report.sh  In4Up.apk           # hoặc --top 30
```

Script in 4 bảng: tổng quan (file / giải nén / phần đã nén), bảng **nhóm**
(`lib/<abi>/<tên>.so`, `classes*.dex`, `assets/flutter_assets/<mục>`, `res/`, …),
top phần tử nặng nhất, và riêng danh sách **thư viện native**.

Đọc kết quả thế nào:

* `lib/*.so` mà chiếm **> 50 %** ⇒ câu chuyện là **native**, cắt asset vô nghĩa;
  đi §5-B5/B6.
* `assets/flutter_assets/*` chiếm lớn ⇒ đi §4 (gói tải sau).
* `classes*.dex` lớn ⇒ đi §5-B3 (R8).
* Nhiều `lib/<abi>` **khác nhau** ⇒ bản đang cài là **universal 3 ABI** (bản cũ),
  không phải bản arm64-only hiện tại ⇒ chỉ cần cài đúng bản arm64 là xong.

Muốn có số "theo từng package Dart" thì cần `flutter build apk --analyze-size`
(mở bằng DevTools) — **cần máy tính**, nên với owner hiện tại: dùng CI
(build xong tải artifact) hoặc bỏ qua, vì câu hỏi "nặng ở đâu" đã trả lời được
bằng §2 mà không cần DevTools.

---

## 3. Cái ĐO ĐƯỢC ngay trong repo (số thật, 2026-11-08)

### 3.1 Toàn bộ asset đóng vào APK: **14.731.453 byte = 14,05 MB**

| Thư mục | Byte | MB | File lớn nhất | Dùng ở đâu (đọc từ mã) |
|---|---:|---:|---|---|
| `assets/fonts/noto_serif/` | **6.227.276** | 5,94 | `NotoSerif-Italic.ttf` 2.448.496 | font có chân `NotoSerifTipitaka` — `pubspec.yaml` khối `fonts:`, `lib/models/read_chrome_layout.dart:149` |
| `assets/dictionary/` | **3.620.348** | 3,45 | `cmudict.dict` 3.618.488 | chỉ dùng cho **Shadowing** — `lib/features/shadowing/services/cmu_dictionary_service.dart:52` |
| `assets/db/` | **1.785.856** | 1,70 | `tipitaka.sqlite` | DB Tipiṭaka mẫu; `pubspec.yaml:214` ghi rõ "production builds **may omit** it" |
| `assets/iconize/` | **1.608.857** | 1,53 | `icons_bundle.bin` 1.378.963 | bộ icon "Iconize" |
| `assets/icons/` | **946.229** | 0,90 | — | icon tĩnh |
| `assets/animations/` | **329.285** | 0,31 | 100 file Lottie | concept pack PLAN-041 |
| `assets/tts/vieneu/` | **192.333** | 0,18 | `voices_v3_turbo.json` 180.332 | danh mục giọng VieNeu |
| `assets/glossary/` | **21.269** | 0,02 | — | glossary |
| `assets/whisper_models/` | **0** | 0 | chỉ `.gitkeep` | **rỗng** — model tải ngoài (đúng thiết kế) |

⇒ **Kết luận quan trọng #1:** asset chỉ ~14 MB. **Không thể** giải thích 200 MB.
Dù xoá sạch asset cũng chỉ giảm ~14 MB raw (và ít hơn nữa trong file .apk vì
zip đã nén text/sqlite khá tốt) — tức **< 10 %**.

### 3.2 Cấu hình build hiện tại (đọc từ mã, không phải suy đoán)

| Điều | Bằng chứng |
|---|---|
| Chỉ 1 ABI: `arm64-v8a` | `android/app/build.gradle.kts:124-126` `abiFilters += "arm64-v8a"`; `.github/workflows/build_final_complete.yml:366` `--target-platform android-arm64` |
| Bản **universal 3 ABI ≈ 212 MB** là có thật trong lịch sử | comment `build.gradle.kts:117` ("universal 3-ABI (212 MB)") |
| **R8 đang TẮT** | `build.gradle.kts` `isMinifyEnabled = false`, `isShrinkResources = false` |
| Native build = **llama.cpp + audio.cpp** (static vào 1 lib) | `android/app/src/main/cpp/ai/CMakeLists.txt` (`add_subdirectory(llama.cpp)`, `target_link_libraries(in4up_ai_native PRIVATE llama)`) |
| Còn 1 CMakeLists nữa (`ultratimestretch`, V1/V2 time-stretch) **không** được trỏ tới | `externalNativeBuild { cmake { path = file("src/main/cpp/ai/CMakeLists.txt") } }` — file `cpp/CMakeLists.txt` không nằm trong đường build ⇒ nhiều khả năng **mã chết**, cần owner xác nhận trước khi xoá |
| MLKit **5 gói** (mỗi gói kéo thư viện native + model) | `google_mlkit_translation`, `_language_id`, `_text_recognition`, `_document_scanner`, `_subject_segmentation` trong `pubspec.yaml:101-122` |
| PDF = PDFium qua path dep | `pubspec.yaml:174` `pdfium_flutter: path: third_party/pdfium_flutter` |
| Firebase | `firebase_core`, `firebase_auth` |

### 3.3 Giả thuyết phân rã 200 MB (nói rõ là giả thuyết)

Bản arm64-only mà **> 200 MB** thì gần như chắc chắn phần lớn nằm ở **native**:

1. `libllama.so`/`libin4up_ai_native.so` — llama.cpp + toàn bộ kernel ggml cho
   nhiều dòng CPU (ARMv8.0 / 8.2+dotprod+i8mm / 8.7 / SVE…). Đây là thứ phình
   nhanh nhất và **nén gần như không được**.
2. `libpdfium.so` (PDFium) — thường chục MB.
3. Thư viện MLKit (5 gói) + model đóng kèm.
4. `libapp.so` (AOT Dart) + `classes*.dex`.
5. Asset 14 MB (§3.1).

**Cách xác nhận dứt điểm: chạy §2 rồi xem §4 của output.** Không cần tin bảng trên.

---

## 4. "Flag mục chưa cần — tách ra, tải sau": thiết kế

Mục tiêu: giữ app cài được **nhỏ**, tính năng nặng **tải khi cần**. Áp dụng được
cho **asset/dữ liệu**, **không** áp dụng cho `.so` native (xem §7-1).

### 4.1 Ba gói đề nghị (theo thứ tự an toàn)

| Gói | Nội dung | Raw | Ai cần | Hành vi khi chưa có gói |
|---|---|---:|---|---|
| `pack-tipitaka` | `assets/db/tipitaka.sqlite` | 1,70 MB | người đọc Tipiṭaka | tab Tipiṭaka hiện thẻ "Tải dữ liệu (1,7 MB)" + nút Tải; app **vẫn chạy bình thường** |
| `pack-cmudict` | `assets/dictionary/cmudict.dict` | 3,45 MB | Shadowing | Shadowing hiện "Tải từ điển phiên âm (3,5 MB)"; phần còn lại của app không đụng |
| `pack-serif` | 3 file NotoSerif | 5,94 MB | người chọn font có chân | chọn font Serif ⇒ hỏi "Tải font 5,9 MB?"; chưa tải thì dùng serif hệ thống (đã có đường `serif('serif', …)` trong `read_chrome_layout.dart`) |

Tổng **11,1 MB raw**. Trong file `.apk` mức giảm **thực tế sẽ ít hơn**
(font .ttf nén được ~40–50 %, sqlite ~40 %, dict text ~30 %) — **số chính xác
phải đọc cột "nén" của `tool/apk_size_report.sh` trước/sau**, đừng lấy raw.

### 4.2 Khuôn chung (dùng lại hạ tầng sẵn có)

1. `assets/pack_manifest.json` (mới, ~1 KB, luôn đóng trong APK):
   `{ "id": "pack-tipitaka", "version": 1, "url": "...", "sha256": "...", "bytes": 1785856 }`
   — **sha256 bắt buộc** để không chạy dữ liệu hỏng.
2. Tải về thư mục app-support (đã có tiền lệ: `saf_model_folder_service.dart`,
   `offline_model_gate.dart` quản lý model ngoài) ⇒ không cần quyền mới,
   không đụng SAF.
3. Đọc: `AssetPackStore.resolve('tipitaka.sqlite')` → có file local thì dùng,
   không thì `rootBundle` (dev build vẫn có sẵn) — **file mã cũ đổi rất ít**.
4. Cổng: nếu `pubspec.yaml` bỏ asset ⇒ **không** dùng `rootBundle` nữa; mã phải
   đi qua `AssetPackStore`. Đây là lý do phải làm **từng gói một**, mỗi gói 1 PR,
   test riêng (không gộp 3 gói vào 1 lần: hỏng là hỏng cả app).

### 4.3 Không nên tách

`assets/icons/` (0,90 MB) + `assets/iconize/` (1,53 MB) + `assets/animations/` (0,28 MB):
nhỏ, dùng khắp UI, tách ra chỉ thêm độ phức tạp + nguy cơ icon trắng.

---

## 5. Thang cắt chi tiết (việc + cách làm + rủi ro)

### B1. Đo (bắt buộc làm trước)
`bash tool/apk_size_report.sh In4Up.apk` → dán output vào báo cáo. 0 rủi ro.

### B2. `--split-debug-info` (rẻ nhất, 0 rủi ro)
Build APK thêm `--split-debug-info=build/symbols --obfuscate`? **Chỉ cần
`--split-debug-info`**: ký hiệu gỡ khỏi `libapp.so` và ghi ra file riêng
(giữ lại để đọc crash). Không đổi tính năng. Sửa ở **workflow** (nam châm) ⇒
owner/cổng thêm vào `build_final_complete.yml` cạnh dòng 366.
Mức giảm: **chưa biết chính xác**, đo bằng B1 trước/sau.

### B3. Bật R8 + shrinkResources (dex)
Hiện `isMinifyEnabled = false`, `isShrinkResources = false` (`build.gradle.kts`).
Bật lên ⇒ R8 xoá mã không dùng khỏi dex + `res/`. Flutter/Dart **không** bị ảnh
hưởng (mã Dart nằm trong `libapp.so`), nhưng **Java/Kotlin của plugin** thì có:
Firebase Auth, MLKit, webview, workmanager… dễ vỡ nếu thiếu keep-rule.

Cách làm an toàn (không đoán):
1. Tạo nhánh riêng, bật `isMinifyEnabled = true` + `isShrinkResources = true`.
2. Build bản **beta** (`--flavor beta`), cài máy thật, đi qua checklist:
   đăng nhập Google, OCR 1 ảnh, dịch 1 đoạn MLKit, mở 1 PDF, mở 1 webview.
3. Nếu vỡ ⇒ thêm `-keep` đúng class báo lỗi vào `android/app/proguard-rules.pro`.
4. Giữ lại: **không** bật R8 cho `--flavor stable` trước khi beta sạch.

Rủi ro trung bình, lợi ích thật nhưng **phải đo** (dex trong app Flutter thường
không phải phần to nhất). **Không** tự bật trong PR này vì sandbox không build
được APK để kiểm.

### B4. Gói tải sau — §4.

### B5. Thu nhỏ bộ kernel ggml của llama.cpp (miếng to nhất, nếu §2 xác nhận)
llama.cpp mặc định biên dịch **nhiều biến thể CPU** cho `ggml-cpu` (baseline,
dotprod+i8mm, ARMv8.7, SVE…), mỗi biến thể nhân thêm dung lượng — đây là lý do
`libllama.so` hay nặng vài chục MB. Cách cắt: thêm vào
`android/app/src/main/cpp/ai/CMakeLists.txt` (cạnh các `set(GGML_* …)` đã có):
`set(GGML_CPU_ALL_VARIANTS OFF CACHE BOOL "" FORCE)` để chỉ build bản baseline.
Đánh đổi: máy đời mới **có thể chậm hơn** khi sinh token ⇒ **bắt buộc** đo lại
M4/M5 bằng `tool/perf_001_measure.sh` trước/sau. Đây là đánh đổi
dung lượng ↔ tốc độ, không phải "miễn phí".

### B6. Gỡ gói MLKit / Firebase không dùng
5 gói MLKit trong `pubspec.yaml`. Nếu có gói chỉ để cho một tính năng thử nghiệm
(ví dụ `subject_segmentation`, `document_scanner`) thì gỡ dependency là cắt được
cả `.so` + model — nhưng **mất tính năng**. Đây là quyết định sản phẩm, cần owner
chọn. Đo trước bằng §2 (nhìn `lib/*mlkit*`, `lib/*docscan*`…).

### B7. AAB thay APK (chỉ khi phát hành qua Google Play)
`flutter build appbundle` ⇒ Play chia theo ABI/màn hình/ngôn ngữ, bản tải về nhỏ
hơn APK cùng nội dung. Với **cài trực tiếp (sideload)**, AAB không dùng được ⇒
chỉ có ý nghĩa nếu owner đưa app lên Play.

---

## 6. Có cần chuyển sang Rust không? — **KHÔNG**

1. **Rust không làm APK nhỏ đi.** Vấn đề 200 MB là *dung lượng thư viện native
   đang có* (llama.cpp/ggml, PDFium, MLKit). Viết lại phần Dart bằng Rust
   **thêm** một runtime native nữa (hoặc thay `libapp.so` bằng lib Rust ~cùng cỡ)
   ⇒ dung lượng **không giảm**, khả năng cao còn tăng.
2. **Rust không sửa được nguyên nhân khựng đã tìm ra.** Audit `PERF_001_AUDIT.md`
   chỉ ra 3 nguyên nhân thật: (a) grid ảnh bị phá lazy bởi `shrinkWrap` — **đã
   sửa bằng sliver**; (b) sort toàn bộ danh sách trong `build()` — **đã sửa**;
   (c) giải nén ảnh quá cỡ + cache không giới hạn — **đã sửa**. Không có ca nào
   cần tốc độ cấp Rust: mọi thứ đều là "đừng làm việc thừa", không phải "tính
   toán nặng".
3. **Phần nặng đã chạy native rồi.** llama.cpp, PDFium, MLKit đều là C/C++ sẵn;
   Dart chỉ là lớp điều phối. Đổi lớp điều phối sang Rust = 0 lợi ích hiệu năng
   đo được, rủi ro cao.
4. **Chi phí & rủi ro thật:** phải thêm Rust toolchain vào CI + NDK + 3 nền tảng
   (Android/iOS/Windows), `flutter_rust_bridge` (thêm codegen, thêm version pin),
   viết lại ~1177 file Dart dần dần ⇒ nhiều tháng, gãy test/nam châm liên tục,
   trong khi app đã có **642** file test đang chạy.
5. **Chủ dự án đã chốt:** "không chuyển Rust, không đổi kiến trúc/UI-UX".
   Đề xuất này cũng không có bằng chứng nào (số đo) chống lại quyết định đó.

**Khi nào mới cân nhắc Rust (ghi lại để sau, không làm bây giờ):** nếu sau này
có một khối tính toán thuần CPU *rất nặng và lặp lại hàng nghìn lần mỗi giây*
(ví dụ xử lý âm thanh realtime phức tạp) và đã đo thấy nó chiếm > 30 % thời gian
frame — lúc đó mới bàn. Hiện chưa có phép đo nào như vậy.

---

## 7. Những điều **KHÔNG** nên làm

1. **Tải `.so` lúc chạy.** Android không cho nạp thư viện native tải về từ ngoài
   (kể từ API 23+, `System.load` chỉ chấp nhận lib trong APK/thư mục lib của app;
   đồng thời Play Policy cấm "dynamic code loading" cho mã thực thi). Muốn tách
   native thì phải dùng **Dynamic Feature Module** — chỉ có tác dụng khi phát
   hành qua Play (B7), không dùng được cho sideload.
2. **Bật R8 mà không thử bản beta** — đăng nhập Firebase là chỗ vỡ đầu tiên.
3. **Xoá font NotoSerif "cho nhẹ"** — đó là font của chế độ đọc Tipiṭaka; xoá là
   đổi UI-UX (bị cấm).
4. **Gộp 3 gói tải-sau vào 1 PR** — hỏng 1 gói là mất luôn tính năng của cả 3.
5. **Đoán dung lượng rồi báo cáo.** Chỉ báo số từ `tool/apk_size_report.sh`.

---

## 8. Điều audit này CHƯA chứng minh (đúng sự thật)

1. **Không có số `.so`/dex thật** — sandbox không build được APK, `third_party/`
   (llama.cpp, audio.cpp, pdfium) là submodule chưa checkout.
2. **Không biết bản APK owner đang cài là arm64-only hay universal** — nếu là
   universal (212 MB theo comment lịch sử) thì "cắt" đầu tiên chỉ là **cài đúng
   bản arm64**. §2 phân biệt được ngay (nhiều thư mục `lib/<abi>`).
3. Mọi mức giảm ở §5 ghi "đo bằng B1 trước/sau" thay vì con số — cố ý, để không
   bịa.
4. Chưa rà `assets/` xem file nào **không còn được mã tham chiếu**. Đã kiểm nhanh
   một ca: `assets/fonts/noto_serif/` có 4 file nhưng pubspec chỉ khai 3 font —
   file thứ 4 là `OFL.txt` (4.396 B, giấy phép) chứ không phải font lãng phí.

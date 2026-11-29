# Kế hoạch tối ưu I4U (In4Up) — Đánh giá chuyên gia & lộ trình

> Bản đánh giá được thực hiện 2026-11-29 trên branch `arena/07736fef-in4up`
> (tip `12fb2248`). Tất cả số liệu **đo trực tiếp từ repo**, không ước lượng.
> Phạm vi: đánh giá + kế hoạch. **Không tự thực hiện** các thay đổi kiến trúc
> trọng yếu mà không qua ADR + review theo luật của `docs/GOVERNANCE.md`.
>
> **Trạng thái thực thi:** Phase 0 đã thi công xong 2026-11-29 (card `OPT-001`,
> kế hoạch `PLAN-054`): gỡ dep dư, refresh README, CI guards. Phase 1+ còn lại —
> chi tiết bằng chứng ở card `OPT-001` trong `docs/project/KANBAN.md`.

---

## 1. Tóm tắt đánh giá

**I4U là một ứng dụng học ngôn ngữ đa nền tảng (Android/iOS/Windows/Linux/Web)**,
offline-first, với engine âm thanh gốc C++ (UltraTimeStretch 0.05×–10×), 7 chế độ
học (Nghe/Đọc/Hiểu/Nói/Ghi nhớ/Từ vựng/Tipiṭaka), AI on-device (Whisper, Sherpa,
Piper, llama.cpp), dịch đa engine, OCR, PDF/Web reader, đồng bộ đa thiết bị,
widget, linh vật AI. Đây là dự án **có độ chín cao**: quy trình ADR (38 ADR),
KANBAN (hàng trăm card), CI 12 workflow, 412 file test, release 1.31.0 đã ra đủ
4 nền tảng.

| Tiêu chí | Hiện trạng (đo thực tế) | Đánh giá |
|---|---|---|
| Quy mô code | **929** file Dart · **~386.7K** dòng `lib/` (README còn ghi 750 file/332.6K — đã lỗi thời) | Rất lớn |
| Test | **412** file `*_test.dart`, trải 34 cụm | Rõ mạnh |
| Native | ~7.4K dòng C/C++ + ~9.2K dòng Kotlin | Tốt, có vùng bảo vệ |
| CI | 12 workflow, release 4/4 🟢 | Rõ mạnh |
| Kích thước app | APK **205.3 MB** · IPA **95.9 MB** · Linux 52.1 MB · Windows 54.8 MB | Cần giảm |
| Tài nguyên | fonts 6.0 MB · dictionary 3.5 MB · db 1.8 MB · animations 484 KB · whisper_models 0 (tải sau) | Có thể thu gọn |
| i18n | 26 locale · 555 key ARB + pack bản địa **40.1K dòng / 36K entry** | Cần đánh giá hiệu năng |
| Tài liệu | README badge vẫn `1.25.0` (thực tế `1.31.0+34`) | Cần làm mới |

### Điểm mạnh — cần **giữ vững**, không đập đi xây lại
- Quy trình ADR nghiêm ngặt + KANBAN là nguồn sự thật duy nhất.
- Test thuần logic dày đặc, CI phân luồng rõ ràng (analyze / read-translation /
  listen-queue / web / native).
- Luật bảo vệ vùng nhạy (UltraTimeStretch FFI, 3 kỹ năng tách điểm, rect PDF y-up).
- Apple HIG Design System mới (PR #223) với **cổng kiểm machine-check** (fontSize<11,
  BoxConstraints<40, chrome không tiếng Việt) — đây là mô hình nên nhân rộng.

---

## 2. Vấn đề và mức độ ưu tiên

### P0 — Quick wins (an toàn,见效 nhanh, 1–2 tuần)

**P0-1. Dependency và asset dư (kích thước + thời gian build)**
- **Đã xác nhận 0 import** (`package:x` không xuất hiện ở bất kỳ file nào):
  - `graphview` (dependency) — 0 usage
  - `device_preview` (dependency) — 0 usage
  - `audio_service` (dependency) — 0 usage (phát âm nền tảng thực tế dùng `just_audio`)
  - `audio_session` (dependency) — 0 usage (thường đi cùng audio_service)
  - `cupertino_icons` (font asset) — 0 ref `CupertinoIcons` → font vẫn đóng gói
- Các dep "dư" này **giảm dung lượng, giảm cây dependency, giảm rủi ro**.
- **Cần kiểm tra lại**: `flutter pub remove graphview device_preview audio_service
  audio_session cupertino_icons` → `flutter pub get` → CI xanh → nghiệm thu phát
  âm nền tảng/phátvideo không bị ảnh hưởng. Nếu có triệu chứng, restore trong PR
  riêng và ghi ADR.

**P0-2. Tài liệu lỗi thời (độ tin cậy)**
- README.md/README.vi.md: badge `1.25.0` → thực tế `1.31.0+34`; bảng "Status at a
  glance" (750 file/332.6K dòng/278 test) → 929 file/386.7K dòng/412 test.
- **Kế hoạch**: viết script `tool/refresh_readme_stats.py` (đo thực tế theo cùng
  công thức README đã dùng) chạy trong CI, tự ghi số liệu → README không bao giờ
  lỗi thời. Cần chủ sở hữu phê duyệt số liệu công bố.

**P0-3. Kiểm tra "sức khỏe" định kỳ bằng máy**
- Thêm job CI nhỏ: **bảo vệ kích thước** (APK/IPA ≤ ngân sách, báo tăng > 5%) và
  **bảo vệ thời gian** (phân tích `flutter analyze` báo số info-lint đang giảm,
  không tăng đột biến). Tương tự cổng HIG đã làm rất tốt.

### P1 — Hiệu năng và trải nghiệm (2–4 tuần, cần đo baseline trước)

**P1-1. Khởi động cold start**
- `lib/main.dart` import ~40+ module và khởi tạo nhiều thứ cùng lúc (Firebase,
  Hive, ffmpeg/whisper bootstrap, 20+ provider). Có nguy cơ startup chậm trên
  thiết bị thấp.
- **Kế hoạch**: đo baseline cold start (Android/iOS/desktop) bằng macrobenchmark
  hoặc nhật ký thời gian; phân thành phase:
  1. Phase 0: binding + theme + locale (phát màn hình đầu nhanh).
  2. Phase 1: Firebase, Hive, shared_preferences.
  3. Phase 2 (lazy): ffmpeg/whisper bootstrap, OCR, mascot, STT — **chỉ tải khi
     dùng** (hệ thống đã có "model tải khi user bấm" cho ML Kit — mở rộng
     nguyên tắc này).
- Tiêu chí: cold start trung bình giảm ≥ 30% hoặc đạt mục tiêu owner đặt ra.

**P1-2. Rebuild & virtualization audit**
- Đo thẳng từ static scan: **116** `build()` lớn hơn 3.000 ký tự, **240** State
  class > 800 ký tự, 10+ file trên **3.000 dòng** (`yt_player_screen` 3.818 ·
  `db_service` 3.739 · `main_shell` 3.714 · `listen_mode_screen` 3.708 ·
  `word_list_screen` 3.619 · `write_studio_screen` 3.533).
- Kẻ thù của hiệu năng là rebuild toàn bộ màn hình khi state thay đổi nhỏ.
- **Kế hoạch**: audit các màn hình lớn nhất, ưu tiên:
  - Tách widget con thành `const` (không rebuild).
  - Dùng `Selector`/`Consumer` tinh tế hơn (provider đang dùng) hoặc tách state.
  - Danh sách dài: đảm bảo virtualization (đã dùng `scrollable_positioned_list`
    cho karaoke — kiểm tra lại các list khác: library, word list, queue, catalog).
  - Heavy work (OCR, dịch, STT) chắc chắn ở isolate — đã có, kiểm tra lại boundary.

**P1-3. i18n: pack 40.1K dòng + ARB**
- `generated_priority_native_pack.dart` (40.1K dòng) + `generated_ui_translations.dart`
  (27.5K dòng) được biên dịch vào mọi build → bộ nhớ và startup.
- **Kế hoạch**: benchmark tải locale; nếu đáng kể, chuyển pack bản địa sang
  **asset JSON tải khi dùng theo locale** (giữ nguyên contract `AppUITranslations`
  phía trên). Đây là thay đổi kiến trúc → **phải có ADR** + test parity (rule #5
  locale chrome) trước/sau. Nếu baseline cho thấy ảnh hưởng < 2%, **không làm**
  — tránh rủi ro không cần thiết.

### P2 — Kiến trúc & bảo trì lâu dài (4–8 tuần, từng bước có test kèm)

**P2-1. Phá vỡ các file khổng lồ (maintainability)**
- Phân nhỏ 10 file > 3.000 dòng thành screen + widgets + services + mixins,
  mỗi bước: split → test golden/widget → CI xanh → merge. Ưu tiên theo thứ tự
  "được sử dụng nhiều nhất, dễ break nhất": `yt_player_screen`, `main_shell`,
  `listen_mode_screen`, `word_list_screen`, `write_studio_screen`.
- Tạo quy ước: **1 screen = 1 file ≤ ~1.500 dòng**, `build()` ≤ ~2.000 ký tự
  (ngoại lệ có lý do ghi comment).

**P2-2. Đánh giá dependency định kỳ**
- Cây dependency lớn, nhiều pin có lý do (ML Kit 0.14/0.16 vì Dart SDK 3.11.5,
  pdfrx 2.2.24 + fork pdfium, just_audio pin). Không nâng đại điện.
- **Kế hoạch**: mỗi quý, tạo PR "deps review": `flutter pub outdated`, kiểm tra
  CVE (`dart audit`), gộp các pin bằng nhau, bỏ dep dư (P0-1). Mỗi nâng versions
  có ADR nếu đổi API.

**P2-3. Test: từ "rộng" sang "có chiều sâu"**
- 412 file test là lợi thế lớn. Thêm:
  - **Golden tests** cho Design System (HIG) — đã có precedent tốt.
  - **Widget tests cho màn hình lớn nhất** (hiện thiếu coverage trực tiếp).
  - **Perf/benchmark tests** (có `sentence_structure_perf_test` rồi — nhân rộng
    cho: tải library, render queue nghe, mở PDF lớn, tải pack i18n).
  - **Coverage gate** ở mức tối thiểu (ví dụ lib/ ≥ 70%) chỉ báo cáo, không chặn,
    để không tạo áp lực giả.
- Luôn chạy **cùng CI phân luồng**, không thêm test nặng làm đỏ oracle chung.

**P2-4. Observability**
- Hiện chưa có Crashlytics/analytics. Firebase đã có mặt — thêm
  `firebase_crashlytics` (opt-in) + telemetry tối thiểu (anonymous, không thu nội
  dung người dùng) để phát hiện crash & điểm nghẽn trên thiết bị thật.
- Đây là quyết định product → cần owner chốt + ADR.

**P2-5. Web/Desktop parity**
- Web đã deployed (`deploy-web.yml`) + wasm build. Kiểm tra bundle size web,
  tải lazy các engine nặng (whisper/sherpa) trên web, và UX fallback rõ ràng.

---

## 3. Lộ trình đề xuất (4 giai đoạn)

### Giai đoạn 0 — Quick wins (Tuần 1)
1. `flutter pub remove` 5 dep/asset dư (P0-1), CI xanh.
2. Làm mới README + script số liệu tự động (P0-2).
3. Thêm CI size/analyze-guard (P0-3).
4. **Baseline đo**: cold start, APK/IPA size, analyze info-lint count, test pass.

### Giai đoạn 1 — Performance (Tuần 2–4)
5. Lazy-init startup theo 3 phase, đo lại (P1-1).
6. Audit rebuild + virtualization cho 5 màn hình lớn nhất, tối ưu từng cái (P1-2).
7. Benchmark i18n pack, quyết định giữ/tải lazy qua ADR (P1-3).

### Giai đoạn 2 — Cấu trúc (Tuần 4–8)
8. Split 5 file > 3.000 dòng (P2-1), mỗi split kèm test.
9. Dependency quarterly review + `dart audit` (P2-2).
10. Bổ sung golden/widget/perf tests (P2-3).

### Giai đoạn 3 — Chiến lược (liên tục)
11. Crashlytics/telemetry (P2-4, cần owner).
12. Web/desktop parity + lazy engine (P2-5).
13. Áp dụng tối ưu vào các card KANBAN mới (PLAN-049/050/053 đã làm tốt —
    giữ tiêu chuẩn tương tự cho mọi feature mới).

---

## 4. Chỉ số đo (KPI)

| KPI | Baseline (hiện tại) | Mục tiêu đề xuất | Cách đo |
|---|---|---|---|
| APK size | 205.3 MB | ≤ 190 MB (giảm ≥ 7%) | CI size-guard |
| Cold start (Android mid-range) | chưa đo | đo baseline → giảm ≥ 30% | macrobenchmark/log |
| `flutter analyze` info-lint | chưa thống kê | số info giảm dần, 0 error | CI log |
| Test pass | 412 file | giữ 100% xanh | CI |
| Coverage (lib/) | chưa đo | ≥ 70% (báo cáo) | `flutter test --coverage` |
| Số file > 3.000 dòng | 10+ | ≤ 3 | static scan script |
| README số liệu | lỗi thời | tự động sync | CI script |

---

## 5. Rủi ro & luật bảo vệ (bắt buộc tuân thủ)

- **KHÔNG đụng** `UltraTimeStretch` C++ FFI / `lib/ffi/` (vùng bảo vệ).
- **KHÔNG gộp** 3 kỹ năng SM-2 (Hiểu–Nghe–Đọc) thành 1 điểm số.
- **KHÔNG làm mất** khả năng reopen đúng vị trí nguồn (PDF rect y-up, Web
  url/scroll, Audio timestamp) — mọi quy đổi qua `pdf_geometry.dart` và
  `PdfFileIdentity`.
- Mọi thay đổi kiến trúc: **ADR trước, code sau**, không "hội đồng AI".
- Locale ≠ vi: chrome không tiếng Việt; thiếu dịch thì English; **không fallback
  về `vi`**; key ARB mới phải đủ 4 locale ưu tiên trong cùng PR.
- Tối ưu hiệu năng **không đổi hành vi visible** — mỗi thay đổi kèm test
  regression, CI xanh trước khi merge.

---

## 6. Ghi chú phương pháp

- Environment hiện tại **không có Flutter SDK** và **không có egress đến pub.dev**,
  nên mọi đo lường trong bản đánh giá này là **static** (số liệu file, dependency,
  scan code). Các bước hành động cần chạy `flutter analyze`, `flutter test`,
  `flutter pub remove/get` trên môi trường có Flutter 3.44.1 (CI hoặc máy chủ).
- Các công cụ scan được cung cấp để reproducibility: script tính số liệu README,
  script guard kích thước, script liệt kê file lớn (đề xuất đặt vào `tool/`).

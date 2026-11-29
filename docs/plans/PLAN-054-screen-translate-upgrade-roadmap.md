# PLAN-054 — Nâng cấp "Dịch màn hình toàn hệ thống" (I4U): Đánh giá chuyên gia & lộ trình

> **Tác giả:** Agent chuyên gia (Arena.ai), trên branch `arena/13075bf9-in4up`
> **Bối cảnh:** Chủ dự án yêu cầu xem xét & lên kế hoạch nâng cấp chức năng dịch
> màn hình (lane `XLAT-SCR-002` · ADR-0011).
> **Phạm vi:** Đánh giá hiện trạng từ code thực tế + đề xuất lộ trình ưu tiên.
> **Trạng thái:** 📋 proposed (chờ chủ dự án chốt hướng trước khi mở card/ADR).

---

## 0. Bằng chứng đã đọc (không đánh giá mò)

- `lib/features/screen_translate/` (10 file Dart, thuần/hỗn hợp):
  `screen_translate_controller.dart` (bộ não: debounce, vùng chọn, song song 3
  luồng, gộp khối trùng, "Dịch tiếp" phần dư), `screen_translate_geometry.dart`
  (map toạ độ + hoán R/B + cắt padding + kéo vùng), `screen_translate_models.dart`
  (giao thức 2 chiều), `screen_translate_overlay_layout.dart` (xếp chỗ: nới rộng
  → nới cao → thu nhỏ riêng → đẩy → chip thu gọn, fontScale),
  `screen_translate_text_flow.dart` (gộp dòng đoạn, reflow, lọc rác),
  `screen_translate_permission.dart` (máy trạng thái quyền), `screen_translate_prefs/
  card/channel/entrypoint`.
- `lib/features/ocr/ocr_service.dart` — **cứng `TextRecognitionScript.latin`**
  (dòng 334, 468). OCR phi-Latin chưa có.
- `lib/features/translation/translation_service.dart` — pipeline cache → online
  (DeepLX/Google Free/MyMemory/Libre/LLM-MT) → offline (ML Kit + Hy-MT), có
  glossary Pāḷi protect-tokens.
- Native Kotlin `android/.../com/in4up/screentranslate/`: `ScreenTranslateService`,
  `ScreenCaptureRequestActivity`, `ScreenTranslatePlugin`, `TranslationOverlayView`,
  `RegionSelectView` (5 file).
- KANBAN: `XLAT-SCR-002/003/004/005/006` (code + CI 🟢, **chờ nghiệm thu máy thật**),
  `PSRC-211` (text flow), `XLAT-SCR-WIN-001` (Windows, plan sẵn).
- Test thuần: 10 file `test/screen_translate/`.

**Kết luận trạng thái:** Tính năng đã ở mức **rất chín** về kiến trúc Dart
(photo→OCR→dịch→overlay, xếp chỗ không chồng, fontScale, vùng chọn, tiến trình).
Các " điểm yếu" còn lại nằm ở 4 chỗ: (1) **chưa nghiệm thu máy thật**, (2) **Kotlin
chưa build thật trong CI**, (3) **chỉ OCR Latin**, (4) **chưa có tương tác/không có
auto-follow**.

---

## 1. Đánh giá chuyên gia

### 1.1 Điểm mạnh (giữ nguyên, đừng đụng)
- Tách biệt sạch "chụp+vẽ ở native, hiểu+dịch ở Dart" → tái dùng 100% `OcrService`
  + `TranslationService`, test thuần Dart chạy trong CI. Rất đúng.
- `CaptureGate` + `kScreenTranslateConcurrency=3` + gộp khối trùng giải quyết gốc
  độ trễ (32 khối × tuần tự → song song + cache).
- `ScreenTranslatePermissionResolver` (máy trạng thái quyền, thuần Dart) là cách
  đúng để tránh "chạm bong bóng không có gì xảy ra" im lặng.
- Xếp chỗ overlay (`layoutTranslatedBlocks`) đã xử lý fontScale, chip thu gọn,
  coverBottom — cực kỳ công phu, đúng hợp đồng "đủ chữ, ≥10sp, không chồng".

### 1.2 Điểm mỏng / rủi ro (đây mới là chỗ để nâng cấp)
| # | Rủi ro | Mức | Bằng chứng |
|---|---|---|---|
| R1 | **Chưa nghiệm thu máy thật** — mọi card "chờ máy". XLAT-SCR-003 (consent), 004 (crash PendingIntent), 006 (chip trên máy cỡ chữ lớn) chỉ chắc chắn trên CI, chưa trên thiết bị. | 🔴 cao | KANBAN dòng 148/159/161/162 |
| R2 | **Kotlin chưa build thật trong CI** — `build.yml` chỉ chạy theo tag/dispatch; app_analyze lọc `android/**`. Lỗi native chỉ lộ trên máy. | 🔴 cao | PROMPT P2 §2.1; KANBAN 002 |
| R3 | **OCR chỉ Latin** — tiếng Trung/Nhật/Hàn (phần lớn nội dung user VN hay dịch) → bong bóng "không thấy chữ". | 🟠 TB | `ocr_service.dart:334,468` |
| R4 | **Không tương tác khối** — chạm để copy/xem gốc/lưu từ vựng chưa có (overlay `FLAG_NOT_TOUCHABLE`). | 🟠 TB | P2 §2.2; XLAT-SCR-006 proposed |
| R5 | **One-shot theo thiết kế** (ADR-0011) → không tự cập nhật khi màn hình đổi; user phải bấm lại. | 🟠 TB | ADR-0011 |
| R6 | **Quota engine online** — 32 khối × nhiều lượt dễ gặp 429 của Google Free/MyMemory; auto-loop sẽ nặng hơn. | 🟡 thấp–TB | controller comment |
| R7 | **Nội dung bảo mật** — `FLAG_SECURE`/mật khẩu/ngân hàng → MediaProjection trả đen/fail, chưa có cảnh báo rõ. | 🟡 | chưa có code |
| R8 | **cutout/insets** (tai thỏ, thanh điều hướng) chưa xử lý trong xếp chỗ. | 🟡 | git log "Còn nợ L4 vòng 2: …cutout/insets" |

---

## 2. Ma trận nâng cấp (phân loại)

### A. Chất lượng dịch & đa ngữ (cốt lõi)
- **A1. OCR phi-Latin (CJK: Trung/Nhật/Hàn).** Thêm dependency ML Kit script riêng
  + chọn script theo `sourceLanguage`. **Cần ADR** (tăng APK). Giá trị rất cao với
  thị trường VN. Nỗ lực **L**.
- **A2. RTL (Arabic/Hebrew).** Khi có A1, overlay cần xếp chữ RTL (StaticLayout
  đã hỗ trợ, nhưng ước lượng cỡ chữ & map toạ độ cần kiểm). Thuộc ADR của A1.
- **A3. Glossary Pāḷi áp cho screen translate.** Xác nhận `translateText` đã áp
  protect-tokens; nếu chưa thì bật. Nỗ lực **S**.
- **A4. Dịch có ngữ cảnh khối.** Nhãn UI ngắn ("Save", "File") dịch sai nghĩa vì
  thiếu context. Bơm ngữ cảnh (đoạn lân cận) vào engine hỗ trợ (LLM-MT/DeepL).
  Opt-in, cẩn trọng cache/rate-limit. Nỗ lực **M**.
- **A5. Phát hiện ngôn ngữ TỪNG khối** (màn hình pha trộn EN+JP). Hiện source cả
  màn = 1 ngôn ngữ. Dùng langid nhẹ hoặc đoán theo script. Nỗ lực **M–L**.

### B. Trải nghiệm người dùng
- **B1. Chạm khối → xem gốc / copy / lưu** (P2.2 đã ghi). Đổi hợp đồng overlay
  `FLAG_NOT_TOUCHABLE` → cần **ADR** (như XLAT-SCR-006 vocabulary). Nỗ lực **M**.
- **B2. Chế độ "tự theo dõi" (auto-loop).** ADR-0011 cố ý one-shot. Mở loop cần
  đánh giá pin/nhiệt + cập nhật ADR + diff block chỉ dịch khối đổi. Nỗ lực **L**.
  Giá trị cao.
- **B3. Giữ overlay khi màn hình không đổi** (tránh flicker khi tương tác nhẹ) —
  cache kết quả theo hash blocks. Thuộc B2 hoặc riêng. Nỗ lực **S–M**.
- **B4. Phát hiện & cảnh báo nội dung bảo mật** (FLAG_SECURE/password/banking).
  Nỗ lực **S**. Riêng tư.
- **B5. Loại trừ app** (bàn phím, ngân hàng, password manager). Nỗ lực **S**.
- **B6. Tương phản tự động** — auto chọn màu nền/viền theo vùng gốc để đọc rõ trên
  mọi app (hiện "nền mờ tối + chữ"). Nỗ lực **S**.
- **B7. cutout/insets** (tai thỏ, navigation bar) trong xếp chỗ. Nỗ lực **S**.

### C. Nền tảng & phủ sóng
- **C1. Desktop Windows** — `XLAT-SCR-WIN-001` + `docs/plans/windows_screen_translate_plan.md`
  đã có sẵn. Nỗ lực **L**.
- **C2. Desktop Linux** — `maim`/`scrot` + Tesseract. Nỗ lực **M–L**.
- **C3. iOS** — repo chốt **KHÔNG làm** (không overlay toàn hệ thống). Ghi rõ để
  owner không kỳ vọng.
- **C4. CI Kotlin build thật** — thêm job `./gradlew :app:compileStableDebugKotlin`
  (hoặc build APK debug) kích hoạt khi `android/**` đổi. ROI cực cao vì bắt lỗi
  native sớm. Nỗ lực **M**.
- **C5. Ma trận nghiệm thu máy thật** — Android 12/13/14 + máy bật cỡ chữ lớn +
  app thực tế (web, PDF, game, banking). Nỗ lực vận hành **M**.

### D. Tính năng mới (giá trị cao, đúng tinh thần app)
- **D1. Nhà sưu tầm từ vựng** (XLAT-SCR-006 proposed): bong bóng kiêm harvest từ
  → Wordlist. Cần **ADR** (overlay touchable). G1 giữ lâu bong bóng → chạm khối →
  sheet gốc+dịch+"Lưu". G2 gợi ý từ đáng lưu. G3 telemetry tần suất (tắt được).
  Nỗ lực **M–L**. Rất khớp app học từ vựng Pāḷi.
- **D2. Chế độ học:** chạm chữ → phiên âm/ngữ nghĩa từ Wordlist (nối D1).
- **D3. Accessibility:** TalkBack đọc overlay (content description). Nỗ lực **M**.
- **D4. Lịch sử cặp ngôn ngữ & vùng hay dịch** (cục bộ, tắt được) — telemetry.

---

## 3. Lộ trình ưu tiên

### P1 — Làm ngay (thấp rủi ro, ROI cao, mở khóa sự tin cậy)
| ID | Hạng mục | Nỗ lực | Phụ thuộc | Nghiệm thu |
|---|---|---|---|---|
| C4 | CI biên dịch Kotlin thật (compileStableDebugKotlin / build APK debug khi `android/**` đổi) | M | workflow | Máy bắt lỗi service/plugin/PendingIntent/entrypoint |
| C5 | Ma trận nghiệm thu máy thật cho 002/003/004/005/006 | M (vận hành) | thiết bị | 7 tiêu chí × Android 12/13/14 × cỡ chữ lớn đều xanh |
| B4 | Cảnh báo nội dung bảo mật (FLAG_SECURE/ngân hàng) | S | — | Bắt được màn hình bảo mật → toast rõ |
| B5 | Loại trừ app (bàn phím/ngân hàng/mật khẩu) | S | prefs | Không dịch các app đó |
| A3 | Xác nhận + bật glossary Pāḷi cho screen translate | S | — | Từ Pāḷi trên màn hình giữ nguyên nghĩa |
| B7 | Xử lý cutout/insets trong xếp chỗ overlay | S | — | Tai thỏ/scrim không đè chữ |

### P2 — Giá trị lớn (cần ADR / device)
| ID | Hạng mục | Nỗ lực | Phụ thuộc | Nghiệm thu |
|---|---|---|---|---|
| A1 | OCR phi-Latin (Trung/Nhật/Hàn) + chọn script | L | **ADR mới** | Dịch được màn hình CJK |
| B1 | Chạm khối: copy/xem gốc | M | **ADR overlay touchable** | Chạm → clipboard + sheet |
| D1 | Nhà sưu tầm từ vựng (G1→G3) | M–L | **ADR overlay touchable** | Chạm block → "Lưu Wordlist" |
| B2 | Auto-follow loop (diff block) | L | **cập nhật ADR-0011** + đánh giá pin | Màn hình tự dịch khi đổi, không nóng |
| C1 | Desktop Windows | L | plan sẵn | Build Windows dịch được |

### P3 — Tương lai
| ID | Hạng mục | Nỗ lực |
|---|---|---|
| A4 | Dịch có ngữ cảnh khối | M |
| A5 | Phát hiện ngôn ngữ từng khối | M–L |
| A2 | RTL | M (thuộc A1) |
| B3 | Giữ overlay khi không đổi | S–M |
| B6 | Tương phản tự động | S |
| C2 | Desktop Linux (Tesseract) | M–L |
| D2/D3/D4 | Chế độ học / TalkBack / lịch sử | M |

---

## 4. Khuyến nghị ngay (3 việc chủ dự án nên làm trước)

1. **Đóng R2 + R1 cùng lúc:** thêm job CI build Kotlin (C4) và chạy ma trận máy
   thật (C5) cho các card đã "done". Đây là rủi ro lớn nhất — mọi "xanh CI" chưa
  等于 "chạy được trên máy". Ưu tiên XLAT-SCR-003 (consent) và 004 (crash).
2. **A1 (CJK)** là nâng cấp giá trị nhất với user VN nhưng nặng (APK + ADR) → nên
   mở ADR riêng và làm sau khi P1 ổn định. Trong lúc đó, B4/B5/B7 (S) cho cảm giác
   "hoàn thiện & an toàn" ngay.
3. **D1 (nhà sưu tầm từ vựng)** là差异化 nhất so với Google Lens thường — đúng tinh
   thần app học Pāḷi. Nên gom với B1 (chạm khối) thành một ADR "overlay tương tác".

---

## 5. Điều kiện tiên quyết / luật vàng giữ nguyên
- Không đụng `lib/ffi/`, không gộp 3 skill SM-2, giữ reopen-at-source.
- ADR cho mọi đổi kiến trúc (A1, B1/D1 overlay touchable, B2 auto-loop).
- i18n rule #5: en/hi/zh/zh_TW/si trong `priority_ui_overrides.dart`; **không** chạy
  `tool/generate_arbs.py`.
- Không tải model lúc bootstrap; build release `--flavor stable`.
- Mọi claim "đã chạy" phải nói rõ chạy được gì (CI/test thuần) và gì chờ máy thật.

---

## 6. Tiến độ thực hiện (session P1 — củng cố tin cậy)

### A3 — Glossary Pāḷi (✅ đã có, không cần code)
Xác nhận `ScreenTranslateController._translateBlock` gọi
`TranslationService().translateText`, và `translation_service.dart`
(`_translateTextInternal` → `_ensureGlossary()` → `_translateWithPipeline`) đã áp
dụng **glossary protect-tokens Pāḷi/Buddhist** trước khi gửi engine. ⇒ Dịch màn
hình ĐÃ giữ nguyên nghĩa thuật ngữ Phật học như PDF Reader. Không thay đổi thêm.

### B4 — Nội dung bảo mật (✅ code + test)
- `screen_translate_geometry.dart`: thêm `isUniformCaptureFrame` (phát hiện frame
  đen/đồng nhất — triệu chứng `FLAG_SECURE`) với tham số `maxLightSum` +
  `kSecureCaptureMaxLightSum` (chỉ frame đồng nhất **tối** mới là secure —
  trang trắng trống vẫn `noText`).
- `screen_translate_controller.dart` `_run`: hai đường riêng:
  1. `secureDetected == true` (native báo) ⇒ trả `secureContent` NGAY, trước OCR.
  2. Heuristic frame đồng nhất tối ⇒ chỉ tham vấn **sau khi OCR không thấy chữ**
     (`ocr.blocks.isEmpty`). Màn hình bình thường có chữ thì OCR đã tìm thấy ⇒
     không bao giờ rơi vào nhánh này — loại false-positive "báo nhầm secure trên
     app tối có ít chữ" (bài học từ CI: fixture frame đen + OCR giả từng khiến
     heuristic nuốt nhánh `noText`).
- `screen_translate_models.dart`: thêm status `secureContent`.
- i18n `priority_ui_overrides.dart`: 'Màn hình bảo mật — không thể dịch'.

### B5 — Loại trừ ứng dụng (✅ code + test)
- `screen_translate_prefs.dart`: `kDefaultScreenTranslateExcludedPackages` (bàn
  phím, app mật khẩu, chính app In4Up) + `isScreenTranslatePackageBlocked` (thuần) +
  load/save/remove danh sách user (SharedPreferences).
- `screen_translate_controller.dart` `_run`: đọc `topPackageName` từ frame, nếu bị
  chặn ⇒ `screenExcluded` + thông điệp, bỏ qua SỚM (trước OCR).
- `screen_translate_entrypoint.dart`: nạp danh sách user 1 lần, truyền vào controller.
- `screen_translate_models.dart`: thêm status `screenExcluded`.
- i18n: 'Đã loại trừ ứng dụng này khỏi dịch màn hình', 'Ứng dụng loại trừ'.

### B7 — cutout/insets (✅ code + test)
- `screen_translate_geometry.dart`: `ScreenCaptureGeometry` thêm 4 trường
  `safeInsetLeft/Top/Right/Bottom` (+ `fromMap`/`toMap`); `mapCaptureRectToOverlay`
  kẹp khung vào vùng an toàn (không đè tai thỏ / thanh điều hướng).

### C4 — CI Kotlin thật (✅ workflow mới)
- `.github/workflows/android-screen-translate-compile.yml`: job `kotlin-compile`
  biên dịch CẢ 5 file Kotlin screentranslate bằng `kotlinc` + `android.jar`, stub
  `io.flutter.*` + `com.in4up.R` (tự sinh). Kích hoạt khi `android/**` thay đổi.
  Oracle tối hậu vẫn là `flutter build apk --flavor stable` (build_final_complete.yml
  khi tag) — job này bắt lỗi NHANH (~1–2 phút) thay vì chờ build APK.

### C5 — Ma trận nghiệm thu máy thật (✅ tài liệu)
- `docs/plans/PLAN-054-device-verification.md`: ma trận Android 12/13/14 × cỡ chữ
  lớn × app thực tế, checklist từng card 002/003/004/005/006, và 3 hạng mục P1 mới
  (B4/B5/B7), kèm logcat/telemetry để theo dõi.

### Test thuần (chạy trong CI `app_analyze.yml`)
- `test/screen_translate/screen_translate_p1_hardening_test.dart`: B7 (insets), B4
  (uniform frame), B5 (matcher), và controller short-circuit (excluded/secure đi
  đúng trạng thái, KHÔNG gọi OCR).

> Chưa chạy được trên sandbox (không Flutter SDK/Android SDK) ⇒ dartfmt + phân
> tích tĩnh đã làm; CI `app_analyze.yml` là máy bắt. Kotlin compile chờ runner CI.


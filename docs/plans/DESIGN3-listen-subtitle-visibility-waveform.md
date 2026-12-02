# DESIGN3 — Tab Nghe khi có phụ đề: 2 trục Gốc × Dịch (rõ → mờ → ẩn) + gói gọn sóng

- **Trạng thái:** Phase 1 đã triển khai (code + test); chờ CI và nghiệm thu thiết bị.
- **Nguồn:** owner 2026-12-02 — yêu cầu review tab Nghe khi có phụ đề, hỏi thừa hưởng
  gì từ tab Đọc/ghi âm để tăng hiệu quả học ngôn ngữ (làm mờ gốc, làm mờ dịch…)
  và giảm diện tích thanh sóng nếu nó chiếm nhiều chỗ.
- **Phạm vi đã chốt với owner:** (1) Thiết kế + triển khai Phase 1 — làm mờ/ẩn
  phụ đề trong rèm LRC + giảm không gian sóng; (2) mô hình **2 trục độc lập
  Gốc × Dịch**, mỗi trục 3 mức, kế thừa `TranscriptVisibility` của tab Viết.
- **Tham chiếu:** `DISCUSSION-read-tab-ux.md` §1/§3 (3-state Dịch, 3 mức mờ —
  WRITE-TRANSLATE-001/WRITE-TRANSCRIPT-001), ADR-0055 + PLAN-057 (khung 5-slot
  Read/Listen, `doing`), YT-AUDIT-02/IN4-98 (kỹ thuật nhoè), READ-TOOLBAR-001
  (cấm ImageFilter/MaskFilter), PSRC-234 (word-tap), PSRC-244 (blur gốc ở Đọc).

---

## 1. Audit hiện trạng — tab Nghe thiếu gì so với các tab khác

| Khả năng | Đọc (Read) | Viết (Write) | YouTube | **Nghe (Listen)** (trước Phase 1) |
|---|---|---|---|---|
| 3 mức hiển thị bản dịch | ✅ Ẩn/Dưới/Cột + 3-state Dịch | ✅ `TranscriptVisibility` | ✅ 4-mode picker | ❌ chỉ công tắc on/off `showTranslation` |
| Làm mờ bản dịch (luyện nghe) | ✅ `blurTranslations` + bấm để hiện | ✅ shadow-smear | ✅ blur + reveal | ❌ |
| Làm mờ/ẩn **bản gốc** | ❌ (PSRC-244 còn Backlog) | ✅ 3 mức trên transcript | ✅ ẩn gốc | ❌ |
| Hiện tạm (soi đáp án) | ✅ `_TranslationText` | ✅ bấm cycle | ✅ `_translationRevealed` | ❌ |
| Word-tap tra từ | ✅ PSRC-234 (`line_word_hit`) | ❌ | ❌ | ❌ (tap = seek, long-press = copy) |
| IPA theo dòng | ✅ `IpaDisplayMode` | ❌ | ❌ | ❌ |
| Dịch song ngữ xếp cạnh | ✅ `sideBySide` | ❌ | ❌ | ❌ |
| Focus mode ẩn chrome | ✅ `isFocusMode` | ❌ | ❌ | ❌ |

Kết luận: Nghe **chưa thừa hưởng gì** trong số các tính năng học tập nói trên;
tài sản sẵn có để kế thừa là mô hình 3 trạng thái của tab Viết, kỹ thuật nhoè
đã nghiệm thu của tab YouTube, từ vựng chip/preset của tab Đọc, và cây
`KaraokeTranscriptView` dùng chung Nghe–Hiểu.

**Khoảng trống dịch thuật (ghi nhận, không làm ở Phase 1):** Listen/Understand
chỉ lấy bản dịch qua `resolveLrcTranslation` (ghép dòng LRC với `TextItem`
đã dịch ở tab Đọc). Không có đường batch-dịch LRC từ Nghe (`translateAll`
chỉ thuộc chuỗi Read/PDF). Người dùng chưa từng dịch ở tab Đọc sẽ thấy lớp
Dịch trống — đây là ứng viên cho Phase 2.

## 2. Quyết định thiết kế

### 2.1 Mô hình: 2 trục độc lập Gốc × Dịch, mỗi trục rõ → mờ → ẩn

- Mới: `lib/models/subtitle_visibility.dart` — `SubtitleVisibility
  {clear, blurred, hidden}` + extension `next`/`icon`/`chromeLabel`, **giống
  hệt** `TranscriptVisibility` của tab Viết (icon visibility/blur_on/
  visibility_off, cycle rõ→mờ→ẩn). Enum đặt trong `lib/models` thay vì import
  `write_studio_widgets.dart` để provider không phụ thuộc widget tab Đọc; tab
  Viết sẽ hợp nhất vào enum này khi làm PSRC-244.
- `KaraokeStyle` thêm `sourceVisibility` (mặc định `clear`) và
  `translationVisibility` (mặc định `hidden`); **`showTranslation` còn giữ như
  getter + tham số tương thích** (`KaraokeStyle(showTranslation: true)` của
  test cũ → `clear`, `false` → `hidden`; `copyWith` ưu tiên trục mới).
- Persist: khoá mới `karaoke_source_visibility` / `karaoke_translation_visibility`
  (ghi `name`); migrate từ khoá cũ `karaoke_show_translation` khi load; vẫn ghi
  khoá cũ để app phiên bản cũ không vỡ.
- **Vì sao không phải 4-mode của `YtTranslationMode`:** 4-mode gộp 2 lớp vào
  một trục (ẩn gốc+ẩn dịch trong một mức) nên không bật/tắt độc lập được —
  owner đã chọn 2 trục độc lập. **Vì sao không phải 2 mức (chỉ mờ):** thiếu
  mức "ẩn hẳn" để luyện chép chính tả và để khớp chuẩn tab Viết/Đọc.

### 2.2 Render: kỹ thuật nhoè đã ship, không phát minh mới

- **Mờ:** double-shadow smear đúng hằng số YT-AUDIT-02/IN4-98
  (`color 0x33FFFFFF` + `Shadow(0xCC000000, 12)` + `Shadow(0x99000000, 7)`)
  — glyph gần như trong suốt, giữ nguyên cao dòng, không đọc được.
  **Cấm** `ImageFilter.blur` (Impeller raster trống) và `MaskFilter`
  (Impeller bỏ qua) — đúng READ-TOOLBAR-001. Dòng đang phát bị mờ thì **bỏ
  word-highlight** (nền tô từng từ sẽ làm chữ đọc được).
- **Ẩn — dòng Gốc:** dòng không phát → `Opacity(0)` giữ chỗ (chiêu của
  `TranscriptCard`, cuộn không nhảy); dòng đang phát → icon
  `visibility_off` + semantic "Đang ẩn · bấm để hiện rõ" (tooltip đã 8 locale).
- **Ẩn — lớp Dịch:** **không dựng khối** — cùng hành vi
  `TranslationDisplayMode.hidden` của tab Đọc và `showTranslation=false` cũ
  (`find.text` không thấy → test cũ không vỡ). Dịch ở mức **mờ** thì dựng
  khối nhoè và bấm được để soi.
- Dịch mờ/đang hiện-tạm: `GestureDetector` bọc **khối dịch**, con thắng cha
  trong gesture arena → bấm chỉ hiện/thu dịch, **không seek**; bấm chỗ khác
  trên dòng vẫn seek như cũ.

### 2.3 Vòng đời "soi đáp án" (peek)

- Trạng thái `_sourcePeek` / `_translationPeek` nằm trong
  `KaraokeTranscriptView` (dùng chung Nghe–Hiểu).
- Bấm **dòng đang phát** = bật/tắt peek lớp Gốc (chỉ khi lớp không đang rõ);
  bấm **dòng khác** = seek như cũ. Bấm **khối dịch** = peek lớp Dịch.
- Tự tắt khi `currentLineIndex` đổi (chuyển dòng là mờ/ẩn lại — đúng vòng
  đời `_translationRevealed` của YouTube/Đọc) hoặc khi đổi mức trong tuỳ
  chỉnh (`resetReveal`).

### 2.4 Không gian sóng khi rèm mở (Phase 1)

- `listen_mode_screen.dart`: sau block normalize của LISTEN-LRC-001, thêm
  **sàn hiển thị `openFloor = viewport − songInfo(68) − controls(178) −
  panelReserve − bottomPad − waveformOpenH(112)`, clamp `[64, maxH]`**;
  `displayHeight < openFloor` thì render = openFloor.
- Hiệu quả: rèm mở ⇒ vùng sóng **≤ 112dp** (RollingWaveformView tự co theo
  constraint nên lấp đầy, hết khoảng chết trên máy cao), phần dư chuyển cho
  lời phụ đề. Rèm đóng thì sóng giữ nguyên hành vi cũ (Expanded, widget 200).
- **Không đổi:** `_lrcDefaultHeight = 220` (vẫn là "cửa số" thô, giá trị
  render mới bị floor), `_lrcMinHeight=64`, `waveformMin=64` ở `maxH`, mọi
  gesture kéo/ vuốt nhanh để ẩn/ snap / nút Ẩn / pill mở lại — nên các pin
  test cũ (`_lrcHeight = double.maxFinite`, `_lrcHeight = normalized`,
  `.clamp(_lrcMinHeight, 650.0)`, `displayHeight > maxH`) giữ nguyên.
- Màn nhỏ (F < 332): floor tự vô hiệu vì mặc định 220 đã cho sóng < 112 —
  không hành vi nào xấu đi so với trước.

### 2.5 UX cài đặt (sheet "Tuỳ chỉnh karaoke")

- Bỏ `SwitchListTile 'Hiện bản dịch (nếu có)'`; thay bằng **2 hàng
  SegmentedButton icon** (Bản gốc / Bản dịch), tooltip = đúng 3 chuỗi trạng
  thái của tab Viết ("Đang rõ · bấm để làm mờ"…). Touch target SegmentedButton
  mặc định ≥ 40dp (HIG contract).
- **3 preset chip** cùng từ vựng tab Đọc: `Song ngữ` (rõ/rõ),
  `Luyện nghe` (gốc mờ/dịch ẩn — nghe trước, bấm soi), `Chép chính tả`
  (ẩn/ẩn). Từ vựng: `Bản gốc`, `Bản dịch`, `Song ngữ`, `Luyện nghe`,
  `Chép chính tả`, 3 tooltip — **tất cả đã có trong
  `tool/priority_native_pack.json` đủ 8 locale → Phase 1 KHÔNG thêm chuỗi
  UI mới** (Golden Rule #5 tự thỏa mãn; `generate_priority_native_pack.py
  --check` xanh, khoá i18n trong `karaoke_view_test` được nới thêm 8 nhãn).

## 3. Phase 1 — những gì đã code

| File | Thay đổi |
|---|---|
| `lib/models/subtitle_visibility.dart` | **Mới** — enum 3 mức + `next`/`icon`/`chromeLabel` |
| `lib/providers/karaoke_settings_provider.dart` | `KaraokeStyle` 2 trục, getter/param tương thích `showTranslation`, persist + migrate 2 khoá mới |
| `lib/widgets/karaoke_lyrics_line.dart` | Render mờ (smear)/ẩn (Opacity 0 + icon soi), bỏ word-highlight khi mờ, khối dịch bấm để hiện |
| `lib/widgets/karaoke_transcript_view.dart` | `_sourcePeek`/`_translationPeek`, `_handleLineTap`, reset theo dòng/style |
| `lib/widgets/karaoke_settings_sheet.dart` | 2 hàng segmented + 3 preset chip; bỏ switch cũ |
| `lib/screens/listen_mode/listen_mode_screen.dart` | `waveformOpenH=112` + `openFloor` (sân khấu cho sóng khi rèm mở) |
| `test/karaoke_subtitle_visibility_test.dart` | **Mới** — 15 test: mô hình/migrate/render/peek/pin nguồn |
| `test/read_listen_speak_navigation_audit_test.dart` | +3 pin Design 3 (không phá pin cũ) |
| `test/karaoke_view_test.dart` | +8 nhãn i18n vào khoá priority pack |

Tab Hiểu tự động thừa hưởng (cùng `KaraokeTranscriptView` +
`KaraokeSettingsProvider`).

## 4. Phase 2 — đề xuất thứ tự (chưa làm)

1. **Nối PSRC-244**: cho tab Đọc mờ/ẩn bản gốc dùng chung
   `SubtitleVisibility` + technique smear (hợp nhất với
   `TranscriptVisibility` của tab Viết).
2. **Word-tap ở Nghe** (kế thừa PSRC-234): chỉ trên dòng đang phát để không
   đụng gesture seek; dùng `services/line_word_hit.dart`; mở `WordMiniPop`.
3. **Dịch từ Nghe**: gọi `translateAll`/TextProvider cho dòng LRC chưa có
   bản dịch (đóng khoảng trống §1).
4. **IPA layer** cho karaoke (mô hình `IpaDisplayMode` sẵn, chưa có render).
5. **Dịch xếp cạnh** (`TranslationDisplayMode.sideBySide`) khi rèm đủ rộng.
6. **Focus mode** port từ `ReadModeController.isFocusMode` (ẩn header/controls).
7. Gói vào PLAN-057/ADR-0055: chip "Luyện nghe" có thể đưa xuống Slot 5 của
   hàng 5-slot thay vì chỉ trong sheet.

## 5. Cổng kiểm (sandbox này KHÔNG có Flutter SDK — chưa chạy được)

CI/PR phải xanh trước khi merge:

- `test/karaoke_subtitle_visibility_test.dart` (mới) — mô hình, migrate,
  render, peek, pin nguồn 112dp.
- `test/read_listen_speak_navigation_audit_test.dart` — pin rèm + 3 pin mới.
- `test/karaoke_view_test.dart`, `test/karaoke_tabs_integration_test.dart`,
  `test/karaoke_timing_test.dart` — hành vi cũ không đổi.
- `test/locale_chrome_no_vietnamese_test.dart` +
  `test/read_mode/read_listen_understand_owner_requests_test.dart` —
  Golden Rule #5.
- `python3 tool/generate_priority_native_pack.py --check` — đã xanh tại chỗ.
- Nghiệm thu thiết bị: 320×500, 390×800, máy cao (rèm mở ⇒ sóng 112dp);
  kéo rèm/vuốt ẩn/pill mở lại; bấm dòng để soi rồi chuyển dòng là mờ lại;
  3 preset; kiểm8 locale (vi/en/ja…) ở sheet.

## 6. Ghi chú tương thích

- Màn hình tuỳ chỉnh giữ nguyên các mục cũ (kiểu dòng, cỡ chữ, căn lề) —
  chỉ phần bản dịch đổi.
- `karaoke_tabs_integration_test` 390×800: rèm mở giờ cao hơn (floor) ⇒
  vùng dòng rộng hơn, mọi pin `hitTestable` vẫn thỏa; 320×500: floor vô hiệu
  (mặc định đã ≥ floor) nên hành vi reopen pill giữ nguyên.
- Rủi ro cần mắt người: độ "đọc được" của chữ mờ trên nền `0xFF121212` ở
  cỡ chữ lớn (≤32) — nếu chưa đủ mờ, chỉnh hằng số `blurRadius` trong
  `ghostStyle` (một chỗ duy nhất).

# Tipiṭaka — Đồng bộ đánh giá từ vựng + kế thừa Đọc/YouTube (karaoke) + âm thanh tùy chọn (Plan TPI-LEARN-002)

> Nguồn: owner 2026-12-02 (nhận xét sau TPI-LEARN-001). Ba nội dung:
>
> 1. **Sửa đánh giá từ vựng**: agent đã làm "đóng hộp" riêng cho từ Pāli, owner
>    muốn đồng bộ với **tab Đọc + wordlist** (mục A/B — trọng tâm).
> 2. **Kế thừa từ tab Đọc + YouTube** vào quy trình Tipiṭaka, đặc biệt **chữ
>    karaoke** (mục C/D).
> 3. **Bổ sung theo owner**: tab Đọc đang hiển thị chữ — cơ chế đọc âm thanh thì
>    sao? Cần cho người dùng **tùy chọn phát âm ngôn ngữ** (mục E).
>
> Nguyên tắc xuyên suốt (kế thừa `docs/plans/tipitaka_worklist_learning_plan.md`):
> **không tạo một hệ thống từ vựng thứ ba**; tái dùng `WordEntry`,
> `VocabularyProvider`, `VocabularyBridge`.

---

## 0. TL;DR

- **Đánh giá từ vựng Tipiṭaka hiện tách biệt**: enum + store SharedPreferences
  riêng (`tipitaka.word_difficulty.v1`), chỉ áp cho block PĀḶI. Trong khi đó
  Đọc/PDF/Web/YouTube/wordlist đều dùng chung `WordEntry.userDifficulty`
  (`DifficultyLevel`) qua `VocabularyBridge.upsertDifficulty`.
- **P0**: đổi đường ghi/đọc sang kho chung + migration prefs cũ + wordlist hiển
  thị độ khó + **chuẩn hoá khoá từ Unicode** (đang có lệch: ghi `[^\w']` vs đọc
  `\p{L}\p{M}` ⇒ màu mất sau restart với từ có dấu).
- **P1**: chữ karaoke mức K1 (highlight cụm từ theo TTS) + auto-follow cuộn
  theo đoạn đang đọc.
- **P2**: độ phủ từ vựng (YouTube), "ôn từ khó" (Đọc), cài đặt read-along
  (YouTube), karaoke K2/K3.
- **E — Âm thanh tùy chọn**: chế độ phát âm độc lập chế độ hiển thị
  (`theo màn hình | Pāli | Bản dịch | Song ngữ`) trong cài đặt reader.

---

## A. Chẩn đoán — bằng chứng code

### A.1 Tipiṭaka đang "đóng hộp"

| Thành phần | Vị trí | Vấn đề |
|---|---|---|
| Enum riêng `TipitakaWordLevel` (none/easy/medium/hard) + màu riêng | `models/word_difficulty.dart` | Song song với `DifficultyLevel` (easy/medium/hard/veryHard) của `packages/in4up_core/lib/vocab_level_difficulty.dart` |
| Store riêng, prefs `tipitaka.word_difficulty.v1` + `…books.v1` | `services/tipitaka_word_difficulty_store.dart` | Không ai ngoài Tipiṭaka đọc được |
| Chỉ block **PĀḶI** nhận `wordStore` | `reader_screen.dart:1691–1695` → `_SectionBlock` giao cho `_TextBlock` Pāli (dòng 2005); block bản dịch (2022) + English (2034) **không nhận** | Đúng như owner phản ánh: "chỉ riêng từ Pali" |
| Sheet đánh giá ghi riêng | `reader_screen.dart` `_openWordRatingSheet` → `store.setLevel(...)` | Không đụng kho từ vựng chung |

### A.2 Kho chung mà 4 tính năng khác đã dùng

| Nơi ghi | Đường ghi |
|---|---|
| Tab Đọc | `text_provider.dart:1791` → `VocabularyBridge.upsertDifficulty` |
| PDF reader | `pdf_reader_controller.dart:1761` → cùng hàm |
| Web reader | `web_reader_controller.dart:810` → cùng hàm |
| YouTube | `yt_player_screen.dart:1264` → cùng hàm (comment 1230 ghi rõ bài học: *"cùng một từ, tab Đọc nói 'Rất khó', YouTube nói 'Đã biết'"* — chính lỗi Tipiṭaka đang lặp lại) |

Kho = `WordEntry.userDifficulty` trong Hive `vocabulary_v2`
(`lib/models/word_entry.dart:172`), đọc lại khi phân tích chữ
(`syntax_highlighter_service.dart:157–167`). **Tab wordlist**
(`word_list_screen.dart:127` `Consumer<VocabularyProvider>`) render đúng kho
này — nhưng hiện **chưa có UI hiển thị độ khó** (grep `userDifficulty` trong
`lib/screens/tools/word_list/` = 0 kết quả).

### A.3 Lệch chuẩn hoá khoá từ (bug tiềm ẩn, phải sửa trước khi sync)

| Đường | Hàm | Với `"cá"` / `"dhammā"` |
|---|---|---|
| **Ghi** (Đọc) | `text_provider.dart:1765` `[^\w']` (ASCII) | → `"c"` / `"dhamm"` |
| **Đọc lại** (hydration) | `syntax_highlighter_service.dart:37` `\p{L}\p{M}\p{N}'+` (Unicode) | → `"cá"` / `"dhammā"` — **không khớp khoá đã ghi** |
| Tipiṭaka | `normalizeTipitakaWord` giữ đúng dấu Pāli (test khẳng định `dhammā` ≠ `dhamma`) nhưng cắt mép theo bảng chữ Pāli ⇒ `"ếch"` → `"ch"` khi áp cho tiếng Việt | |

⇒ Kết quả: màu độ khó tab Đọc **mất sau restart** với từ có dấu; ba hệ khoá
khác nhau không thể đồng bộ. Chuẩn chung đề xuất: **Unicode-aware, mẫu
`cleanToken`** (giữ `\p{L}\p{M}\p{N}` + `'`, lowercase) — đặt cạnh
`DifficultyLevel` trong `vocab_level_difficulty.dart`.

### A.4 Tài sản đã có sẵn cho việc nối lại

- `TipitakaWorklistService.saveSelection` đã ghi vào `VocabularyProvider` +
  `TipitakaSourceAnchor` (`tipitaka_worklist_service.dart:35–38`) — cầu nối
  word↔đoạn **đã thông**, chỉ phần điểm số đi đường khác.
- `VocabContext.sourceRef`/`sourceType` cho phép ghi nguồn `tipitaka:<bookCode>`
  (mẫu YouTube: `sourceRef: 'youtube:<id>'`).
- `VocabularyBridge` là static, khởi ở `main` — reader luôn có sau boot; test
  không init thì no-op (YouTube đã làm `try/catch` quen).

---

## B. P0 — Đồng bộ đánh giá từ vựng (tab Đọc + wordlist + Tipiṭaka)

### B.1 Quyết định thiết kế

1. **Một nguồn sự thật duy nhất**: `WordEntry.userDifficulty`
   (`DifficultyLevel`), ghi qua `VocabularyBridge.upsertDifficulty`.
   - `TipitakaWordLevel` **bị thay thế** bằng `DifficultyLevel`
     (`none` → `null`; thêm `veryHard` = 4 chip, cùng tab Đọc).
   - Bảng màu = bảng màu dùng chung (`DifficultyLevel.color`: xanh lá/cam/đỏ/tím)
     — đồng bộ thị giác với Đọc/wordlist/PDF/Web/YouTube.
2. **Store `TipitakaWordDifficultyStore` tái cơ chế thành facade read-model**:
   - Lắng nghe `VocabularyProvider` (qua `VocabularyBridge`), dựng
     `Map<String, DifficultyLevel>` **một lần mỗi notify** (O(1) khi tô chip,
     tránh `firstWhere` tuyến tính trên mỗi build — kỷ luật perf của plan
     TPI-LEARN-001).
   - Ghi: `setLevel(word, level, {bookKey})` → `upsertDifficulty` kèm
     `VocabContext(sourceType: 'tipitaka', sourceRef: 'tipitaka:<bookKey>')`.
   - `profileForBook(bookKey)` (rail thư viện) đếm từ khoá context
     `sourceRef` thay vì map sách riêng.
   - Migration 1 lần prefs cũ (`tipitaka.word_difficulty.v1` + `books.v1`)
     → kho chung, đánh dấu cờ `tipitaka.word_difficulty.migrated.v1`;
     dữ liệu cũ giữ nguyên làm dấu vết (không xoá — hồi phục được).
   - Bridge chưa init (test/màn độc lập) → no-op an toàn, đúng mẫu YouTube.
3. **Chuẩn hoá khoá chung**: thêm `normalizeVocabKey()` vào
   `vocab_level_difficulty.dart`; dùng ở:
   - `text_provider.markWordDifficulty` (sửa bug A.3 cho cả tab Đọc),
   - facade Tipiṭaka,
   - (khớp ngữ nghĩa với `cleanToken` để hydration tìm thấy).

### B.2 UI

- **Reader**: sheet đánh giá → 4 chip `DifficultyLevel` (nhãn
  `context.uiText(level.label)` — đã có key `'Dễ'/'Trung bình'/'Khó'`, kiểm tra
  `'Rất khó'`); `_WordDifficultyPaliText` + legend đọc từ facade;
  `fadeKnownWords` giữ nguyên (mờ chip `easy`).
- **Wordlist** (mới): chip màu độ khó trên thẻ từ + bộ lọc theo độ khó
  (bảng `VocabFilterBar` hiện có mẫu type/language/topic để bám theo) +
  sort theo độ khó. Nhãn chrome qua `context.uiText` + key mới trong
  `priority_ui_overrides.dart`.
- **Không đổi**: schema DB Tipiṭaka, `TipitakaDb` API, hợp đồng
  `TipitakaSourceAnchor` (AGENTS.md #3), FSRS/SM-2 (điều #2 — `userDifficulty`
  là lớp riêng, không đụng 3 skill input).

### B.3 Test

- Unit: `normalizeVocabKey` (Pāli giữ dấu, tiếng Việt đủ dấu, punctuation-only → rỗng);
  facade map level ↔ `DifficultyLevel`; migration prefs cũ → kho chung (SharedPreferences fake);
  `profileForBook` đếm đúng theo `sourceRef`.
- Widget/pin: sheet đánh giá 4 chip; card wordlist hiện chip màu.
- Không đỏ: `tipitaka_dictionary_i18n_coverage_test`,
  `tipitaka_word_difficulty_test` (cập nhật theo enum mới),
  `audit_1_21_0_wiring_test`.

---

## C. Bản đồ kế thừa từ tab Đọc & YouTube (đã xác minh)

### C.1 Tab Đọc

| # | Tài sản | Vị trí | Dùng cho Tipiṭaka |
|---|---|---|---|
| 1 | `VocabularyBridge.upsertDifficulty` | `vocabulary_bridge.dart:114` | P0 (mục B) |
| 2 | Hydrate `userDifficulty` khi phân tích | `syntax_highlighter_service.dart:157–167` | P0 — đọc ngược màu |
| 3 | `WordActionsSheet` (chạm=phát âm, giữ=bảng: IPA + chip + lưu) | `read_mode/sheets/word_actions_sheet.dart` | Mẫu cho sheet đánh giá + mở `UnifiedKnowledgeSheet` (`lib/widgets/unified_knowledge_sheet.dart`) |
| 4 | `speakDifficultWordsFirst()` — đọc từ khó trước, theo `ttsSpeed`/`repeatCount` của level | `text_provider.dart:1817–1858` | "Ôn từ khó của sách này" (P2) |
| 5 | Chính sách auto-follow + cửa sổ dòng `[start_i, start_{i+1})` | `read_auto_scroll_policy.dart`, `read_line_sync.dart` | P1 — tự cuộn theo TTS (Tipiṭaka **chưa tự cuộn**: vòng `_toggleArticleTts` `reader_screen.dart:1239–1260` chỉ đổi nền `isSpeaking`) |
| 6 | `ColoredTextWidget` — ô chạm từng từ, IPA inline, chọn nhiều từ | `read_mode/widgets/colored_text_widget.dart` | Nâng `_WordDifficultyPaliText` (đang chạm=đánh giá, **mất selection** — ghi chú ở dòng 2489): chạm=phát âm, giữ=đánh giá, chọn cụm=lưu worklist |
| 7 | `lineIndexForPosition()` thuần Dart | `read_line_sync.dart` | Nền karaoke K2/K3 (test CI không cần widget) |

### C.2 YouTube

| # | Tài sản | Vị trí | Dùng cho Tipiṭaka |
|---|---|---|---|
| 1 | `YtCoverageService.isKnownWord` (3 nguồn: kho / easy / đã có nghĩa) | `yt_coverage_service.dart:304–341` | **Độ phủ từ vựng** theo đoạn/sách — *"bạn đã biết ~62% đoạn này"*; cần list từ chức năng Pāli (list hiện là tiếng Anh, code tự ghi nhận) |
| 2 | `YtReadAloudController` + `YtReadAloudSequence` — lặp N lượt, xen kẽ nguồn↔dịch, khoảng nghỉ, tô dòng đang đọc | `services/yt_read_aloud_*.dart`, `widgets/yt_read_aloud_sheet.dart` | `tipitakaSpeechChunks` đã có Pāli→dịch→EN nhưng đọc tuần 1 lượt, không cài đặt ⇒ kế thừa model cài đặt + sheet |
| 3 | Panel từ: IPA + thanh độ khó + Đã biết/Đang học/Bỏ qua + giải thích | `widgets/yt_word_panel.dart` | Khung sheet đánh giá Tipiṭaka (nguồn IPA/dictionary Pāli cần khảo riêng) |
| 4 | Ánh xạ `WordState → DifficultyLevel` (3→4, ghi 1 chiều) | `yt_player_screen.dart:1243–1256` | Mẫu ánh xạ + triết lý "không đọc ngược" |

---

## D. Chữ karaoke cho Tipiṭaka — 3 mức

| Mức | Cơ chế | Kế thừa | Đánh giá |
|---|---|---|---|
| **K1 — không cần mốc giờ** | Chia chunk TTS thành cụm từ; `await speak()` mỗi cụm xong → highlight nhảy cụm kế | Vòng `_speakSegmentChunks` (`reader_screen.dart:1186`) đã tuần tự; renderer mượn span của `KaraokeLyrics_line` (`lib/widgets/karaoke_lyrics_line.dart` — khớp token về đúng chữ gốc, fallback an toàn) | ✅ Làm được ngay, mọi engine, đúng kiểu đọc từ–từ học Pāli |
| **K2 — ước lượng** | Thời gian thực của chunk + chia đều theo ký tự | `LrcWord.estimateFromWithDuration` (`packages/in4up_stt/stt_lrc_converter.dart:28–42`), cài đặt màu từ `KaraokeSettingsProvider` | ⚠️ Mượt, sai số tùy tốc độ |
| **K3 — mốc giờ thật** | Parse metadata WordBoundary của Edge TTS | Payload **đã bật** `wordBoundaryEnabled: true` (`edge_tts_engine.dart:1101`) nhưng metadata **chưa parse** | ✅ Chính xác nhất; riêng Edge, cần nâng `TtsService` |

Kèm P1: **auto-follow cuộn** theo policy tab Đọc (mục C.1 #5) — tránh cảnh
highlight chạy mà màn hình đứng (bài học audit PSRC-233). Cài đặt karaoke
(cỡ chữ, màu, dịch) tái dùng `KaraokeStyle`/`KaraokeSettingsProvider`.

---

## E. Âm thanh tùy chọn — phát âm ngôn ngữ độc lập hiển thị (bổ sung owner)

### E.1 Hiện trạng

- Âm thanh Tipiṭaka **có**: nút nói đoạn/cả bài, chip ngôn ngữ theo
  `tipitakaSpeechChunks` (`services/tipitaka_tts.dart`) — nhưng chunk **bám
  chặt `displayMode`**: `bilingual` → Pāli (giọng `hi`) rồi bản dịch;
  `paliOnly` → chỉ Pāli; `translationOnly` → chỉ dịch.
- Cài đặt reader có `ReaderVoiceTile(TtsReader.tipitaka)` (engine/giọng theo
  reader, ADR-0062) + tốc độ 0.5–1.5x (`reader_screen.dart:808–830`).
- `ReaderVoicePreference.voiceFor(engine, lang)`
  (`features/tts/reader_voice_preference.dart:14`) đã hỗ trợ giọng theo
  ngôn ngữ (khớp locale) — chunk Pāli `hi` tự dùng giọng Hindi mặc định nếu
  người dùng chọn giọng vi.

⇒ Người dùng **chưa chọn được ngôn ngữ phát âm độc lập** muốn nhìn (ví dụ: xem
song ngữ nhưng muốn nghe Pāli thôi, hoặc nghe xen kẽ hai bên).

### E.2 Đề xuất

1. Enum mới `TipitakaAudioMode` trong `reader_appearance.dart`:
   - `followDisplay` (mặc định — hành vi hiện tại),
   - `paliOnly` — chỉ phát Pāli,
   - `translationOnly` — chỉ phát bản dịch chính,
   - `bilingual` — Pāli rồi dịch, **bất kể hiển thị đang là gì**.
   - Lưu bền theo mẫu `apparatusInline`: key `tipitaka.reader.audio_mode`,
     migrate `?? default` an toàn.
2. `tipitakaSpeechChunks(...)` nhận thêm `audioMode` → lọc/đảo chunk
   (hàm thuần Dart, unit test được; giữ nguyên ngữ nghĩa `includeEnglish`).
3. UI: hàng **"Ngôn ngữ phát âm"** (4 chip) trong sheet cài đặt reader, ngay
   trên `ReaderVoiceTile`; nhãn qua `context.uiText` + key mới
   (`tipitaka.audio.follow_display` / `…pali` / `…translation` / `…bilingual`)
   trong `priority_ui_overrides.dart` (Rule #5).
4. Không đổi `TtsService`, không đổi routing engine — chỉ đổi danh sách chunk
   trước khi gửi đi.

---

## F. Lộ trình pha (mỗi pha = 1 commit logic)

| Pha | Nội dung | DoD |
|---|---|---|
| **F0** | `normalizeVocabKey` + sửa `markWordDifficulty` (tab Đọc) | Unit test khoá Pāli/Việt; test wiring cũ còn xanh |
| **F1** | Facade store + enum→`DifficultyLevel` + migration prefs + reader sheet/legend/rail | Đánh 1 từ trong Tipiṭaka → hiện màu ở tab Đọc & wordlist sau restart; migration prefs cũ không mất dữ liệu |
| **F2** | Wordlist: chip màu + lọc/sort theo độ khó | Thẻ từ hiện chip; lọc chạy; i18n 5 locale |
| **F3** | Karaoke K1 + auto-follow TTS | Highlight cụm từ chạy đúng thứ tự; cuộn theo đoạn đang đọc, nhường tay người dùng 5s |
| **F4** | Âm thanh tùy chọn (mục E) | Đổi audio mode nghe thấy khác ngay; persists sau restart; Pāli-only không phát dịch |
| **F5** | Độ phủ từ vựng + ôn từ khó + read-along settings (P2) | % hiển thị ở reader/library; `speakDifficultWordsFirst` đọc đúng thứ tự khó→dễ |

**i18n (Rule #5 vàng)**: mọi nhãn chrome mới = `context.uiText('…')` + key +
English trong `lib/core/language/priority_ui_overrides.dart`; KHÔNG chạy
`tool/generate_arbs.py`; chạy `test/tipitaka_dictionary_i18n_coverage_test.dart`
trước bàn giao. Wordlist nằm ngoài thư mục quét của test Tipiṭaka nhưng vẫn
phải đủ key (chrome chung).

**CI**: sandbox Arena không có Flutter SDK ⇒ push sớm, GitHub Actions
(`.github/workflows/app_analyze.yml`) làm oracle: analyze 0 error + `flutter
test` full. Đỏ thì `docs/skills/ci-red-debugging/SKILL.md`.

---

## G. Ràng buộc & rủi ro

- **Không đụng**: UltraTimeStretch FFI, 3 skill SM-2, hợp đồng
  `TipitakaSourceAnchor`, schema DB Tipiṭaka, API `TipitakaWorkspaceScreen`.
- **Dữ liệu legacy tab Đọc** đã ghi khoá bị cắt dấu (`"c"` của `"cá"`) không
  tự phục hồi được (không đoán ngược được) — ghi nhận trong F0; chỉ các khoá
  mới/từ ASCII là đúng.
- **Perf**: facade dựng map mỗi notify provider (số từ ~nghìn — rẻ); không
  query SQLite thêm trên đường đọc.
- **Nhầm lẫn màu**: màu độ khó (nền chip theo `DifficultyLevel.color`) khác
  highlight đoạn (nền `TipitakaHighlight`) và chế độ study rail FSRS của
  TPI-LEARN-001 — ba lớp vẫn tách bạch.
- **Test hiện có**: `test/tipitaka_word_difficulty_test.dart` pin màu/nhãn enum
  cũ ⇒ cập nhật cùng pha F1 (đổi expectations theo `DifficultyLevel`).

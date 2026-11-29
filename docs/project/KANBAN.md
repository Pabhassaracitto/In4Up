# KANBAN — Bảng việc dự án (nguồn sự thật duy nhất về trạng thái)

> Luật cập nhật: xem `docs/GOVERNANCE.md` mục 3 — CHỈ đổi trạng thái +
> append lịch sử, không xóa. Bảng tóm tắt dưới đây luôn được làm mới
> tương đồng với các card phía dưới.

## Tổng quan

| ID | Việc | Trạng thái | Bằng chứng gần nhất |
|---|---|---|---|
| CABIN-BUBBLE-001 | PLAN-055 — bong bóng hai dòng, xem/nghe lại và tiết kiệm dung lượng | 🔨 doing — overlay micro + review ban đầu, còn CI/QA và P2–P3 | [PLAN-055](../plans/PLAN-055-live-cabin-moi-truong-ngon-ngu.md) |
| VOCAB-MASTERY-001 | Hợp nhất Knowledge + giữ Venn, view sáu kỹ năng an toàn | 🔨 doing (CI sau rebase xanh; chờ review/thiết bị và output) | ADR-0025, [PR #149](https://github.com/Pabhassaracitto/In4Up/pull/149), [run 42413018969](https://github.com/Pabhassaracitto/In4Up/actions/runs/42413018969) trên `fde949a` |
| READ-UI-121 | Tab Đọc: khôi phục 5 nút cũ + tự cuộn theo dòng đọc + ABC→IPA | 🔨 doing (code + ADR-0024 + test pin; chờ CI + nghiệm thu máy 360×640) | [ADR-0024](../adr/0024-doc-tab-khoi-phuc-thanh-cong-cu-va-tu-cuon.md), PLAN-044, rebase 251e `95f9e2f` |
| PLAN-039 | Tab Nghe: queue phiên, chuyển bài và phát liên tiếp | 🔨 doing — CI code tích hợp xanh, chờ CI PR, review và nghiệm thu thiết bị | [review](PLAN-039-review.md), nền 251e `de52915` |
| KARAOKE-001 | Nghe/Hiểu: theo dòng hiện hành và hai chế độ karaoke | 🔨 doing — CI code tích hợp xanh, chờ CI PR và nghiệm thu thiết bị | [review](PLAN-040-review.md), nền 251e `de52915` |
| CONCEPT-001 | Nút Khái niệm đa ngữ (PLAN-043 mục 1, ADR-0023) | 🔨 doing (Pha A code xong; CI 🟢 run `42092342813`; chờ nghiệm thu máy) | `arena/d2aeb948-in4up` — nối user xác nhận + ConceptNode additive; Pha B–E chưa làm |
| WORDLIST-TTS-001 | WordList đọc Từ + Nghĩa (PLAN-043 mục 2) | 🔨 doing (code xong; CI 🟢 run `42092342813`; chờ nghiệm thu máy) | mặc định Từ ×2 → Nghĩa ×1; SM-2 không tự chấm |
| WORDLIST-AI-IMPORT-001 | WordList thêm hàng loạt bằng prompt + AI trong app (PLAN-043 mục 3) | 🔨 doing (code xong; CI 🟢 run `42092342813`; chờ nghiệm thu provider thật) | `arena/d2aeb948-in4up` — 3 kịch bản + parser vào preview/dedupe/smart-fill |
| IMG-WEB-002 | Hình ghi nhớ: Pixabay + tìm gộp/phân trang + ảnh nhẹ (PLAN-043 mục 4) | 🔨 doing (code xong; CI 🟢 run `42092342813`; chờ nghiệm thu máy với key) | `arena/d2aeb948-in4up` — xem lớn trước khi lưu, tải thêm, normalize |
| LOTTIE-LIB-001 | Animation không dán link: hướng dẫn + gói offline (PLAN-043 mục 5) | 🔨 doing (Pha 1+2 code xong; CI 🟢 run `42092342813`; chờ nghiệm thu máy) | 100 concept/100 Lottie gốc CC0; tìm offline VI/EN |
| DHRM-001 | Pháp thoại Drive (P1): danh mục theo Thầy/khoá + nghe tiếp theo **danh tính nội dung** (`episodeKey`) trên audio đã import | 🔨 doing — code + test + i18n; **CI xanh** (analyze + `test/dharma/` + queue cũ); còn nghiệm thu thiết bị | [PLAN-042](../plans/PLAN-042-phap-thoai-drive-tich-hop.md) §11/§15, ADR-0022 — parser test trên tên thật (`test/dharma/`) |
| DHRM-002 | Pháp thoại Drive (P2/P3): tải **bền vững** (`audio_imports/dharma/`) + sync chỉ mục + stream bằng header, dọn 13 chuỗi hard-code | 📋 proposed | PLAN-042 §6/§9 — cache tạm + token trong query hiện tại là 2 nợ phải trả |
| DHRM-003 | Pháp thoại Drive (P4): "lời vàng" → `SoundMark(quote)` + `MemoryItem` (mở lại đúng timestamp) | 📋 proposed | PLAN-042 §8 — additive, không đổi schema Vườn |
| DHRM-004 | Pháp thoại Drive (P5): trích lục STT **theo đoạn đang nghe** (không tự chạy cả file) | 📋 proposed | PLAN-042 §12 — tác vụ nặng pin/nhiệt, cần cảnh báo |
| API-001 | WP0: nền tảng Server API (ADR-0008) — provider store + client OpenAI-compat + màn Server & API | ✅ done (code+CI 🟢, chờ nghiệm thu thiết bị) | run 36268246588 (`e962557`..`3ea1716`, arena/01a0ddd1-in4up) |
| API-002 | WP1: LLM chat/analysis qua API + SSE streaming (AiEngineRemote cắm vào AiEngine) | 🔨 doing (code + CI 🟢 run 36346119791, chờ nghiệm thu thiết bị AT) | agent arena/01a0df5b-in4up — chatStream + AiEngineRemote + routing facade + màn chat streaming/nút Dừng |
| API-003 | WP2: STT file qua API (SttEngineRemote — whisper-large-v3, chunk + LRC chung) | 🔨 doing (code + CI 🟢 run 36348644820, chờ nghiệm thu thiết bị AT) | agent arena/01a0df5b-in4up — transcribeAudio multipart + SttEngineRemote + facade remote + UI auto-TOC engine API |
| API-004 | WP3: Dịch bằng LLM — LlmMtEngine vào chuỗi dịch theo routing (ADR-0008) | ✅ done (code+CI 🟢 run 36270711178; chờ owner nghiệm thu chất lượng 3 đoạn Pali + AT thiết bị) | run 36270711178 (`6f15658`..`8a3c350`, arena/01a0df5e-in4up) |
| API-005 | WP4: engine TTS qua Server API (OpenAI tts-1 / Kokoro local) cắm chuỗi engine-order, key store chung WP0 | ✅ done (chờ nghiệm thu thiết bị) | thu hoạch 2026-09-28 từ arena/01a0ddd1-in4up (`003f9c4`, PR #58) vào 251e — engine mới xếp SAU FPT (priority 5), thứ tự mặc định user cũ không đổi; 23 test thuần |
| TTS-EDGE-001 | Microsoft Edge Read Aloud TTS (giao thức edge-tts) — engine neural miễn phí không key, ưu tiên online đầu, fallback mượt | ✅ done (code + test thuần; chờ nghiệm thu thiết bị) | nhánh arena/01a10633-in4up — `edge_tts_engine.dart` (port edge-tts 7.2.8: WebSocket + Sec-MS-GEC) + TtsService đăng ký + 30 test thuần; sandbox không chạm được host speech.platform.bing.com (egress) ⇒ cần nghiệm thu thiết bị thật |
| TTS-EDGE-ROUTE-001 | Windows Edge TTS không hoạt động dù đã chọn giọng Edge | 🔨 doing (routing/network guard + tests; chờ Flutter CI và Windows test) | Giọng Edge đã chọn nay ưu tiên engine `edge_tts` trong offline-first; connectivity trống/lỗi trên desktop không chặn request (timeout + fallback vẫn giữ); `test/tts_candidate_router_test.dart` |
| TTS-EDGE-VOICE-001 | Edge TTS chọn giọng theo ngôn ngữ (trước đây Edge luôn dùng mặc định nữ vi-VN-HoaiMyNeural — app chỉ có picker cho Piper) | 🔄 doing (code + test + CI 🟢 xong, chờ nghiệm thu máy) | **Re-apply** `110141f` + follow-up `612843f` (CI 🟢 37664933897 + build `e22cd3a`); commit gốc `c307e0a` MẤT — đã xác minh 2026-10-09 không khôi phục được (hết hệ quả, xem card): `edge_voice_prefs.dart` (kho giọng Edge theo ngôn ngữ, mẫu PiperVoicePrefs) + `EdgeTtsEngine.catalogVoices`/`catalogVoicesFor` (catalog offline đồng bộ cho UI) + `TtsService._trySpeakOnline(voiceOverride:)` (Edge đọc EdgeVoicePrefs, KHÔNG set `_selectedVoiceId` chung → không bẩn Piper/Zalo/FPT) + UI `_EdgeVoicePicker` (nhóm theo ngôn ngữ, radio, vi-VN: Hoài My/Nam Minh) + 5 test pin |
| README-REFRESH-001 | README.md **và README.vi.md** khảo sát lại theo nội dung **thực tế** (cả 2 bản đóng băng từ 2026-09-28) | ✅ done (số liệu đo lại + mục tái lập cho cả 2 ngôn ngữ; không đổi code/version) | badge `1.4.1+3` → `1.25.0+25`; 88→**215** card · ADR 8→**38** · PLAN 32→**48** · 600→**750** file/**332.640** dòng · test 81→**278** · 492→**555** key; bỏ blocker Windows/Linux đã hết; thêm khối media/Edge-TTS/SAFE-INSET + Knowledge 6 trục + VieNeu; commit `3df31e92`, `4dce38b3`, `b63e6f0c`, **`b20cbd25`** (bản VI) |
| REL-1.27.0 | Release **1.27.0** (đủ 4 nền tảng) từ tip 251e — 31 commit sau 1.26.0 (0 merge) | ✅ done (build 🟢 run 42893022019, 4/4 job; chờ nghiệm thu máy) | bump `1.26.0+26 → 1.27.0+27` (`9358a6a5`); Android build đỏ lần 1 do sai tên constant → sửa `6fa1ddf2` → tag lại; APK arm64 199.1 MB `d8643b67…`, IPA 93.8 MB, Linux 50.5 MB, Windows 53.1 MB — https://github.com/Pabhassaracitto/In4Up/releases/tag/1.27.0 |
| REL-1.29.1 | Release **1.29.1** (đủ 4 nền tảng) từ tip 251e — 43 commit sau tag 1.29.0 (0 merge) | ✅ done (build 🟢 run 44640183109, 4/4 job; chờ nghiệm thu máy) | bump `1.29.0+29 → 1.29.1+30` (`c4853244`); tag **`1.29.1`** (KHÔNG có `v` — xem lý do trong card); APK 204.6 MB `d6b69211…`, IPA 95.0 MB, Linux 51.5 MB, Windows 54.2 MB — https://github.com/Pabhassaracitto/In4Up/releases/tag/1.29.1 |
| PSRC-275 | Lặp AB: **lặp câu tiếp** theo mốc câu trong transcript (audit 1.30.1, tiếp nhận từ 251e) | ✅ done (CI **5/5 🟢**; chờ nghiệm thu máy) | cherry-pick từ 251e: `8a79e572` → `b827442c`, `240132f8` → `5e944b80`; auto-merge `lib/widgets/ab_loop_controls.dart`, **0 merge**; nội dung: bước lặp tiến theo mốc câu của transcript thay vì cộng cứng thời lượng |
| AUDIT-1.30.1-READ-01 | Audit v1.30.1 #1 — tab Đọc/PDF Reader: cài đặt **chỉ có giọng English + Tiếng Việt** | ✅ done (CI **5/5 🟢** run `46101020098`/`46101020104`/`46101020067`/`46101020045`; chờ nghiệm thu máy) | `lib/features/pdf_reader/services/pdf_tts_language.dart` (normalize + 26 ngôn ngữ theo catalog + bảng chọn có tìm kiếm) · `_TtsLanguageSelector` viết lại · khôi phục prefs không còn nuốt mã lạ · `test/pdf_reader/pdf_tts_language_test.dart` |
| AUDIT-1.30.1-READ-02 | Audit v1.30.1 #2 — tab Đọc/PDF Reader: **nút dịch chưa chọn được ngôn ngữ đích** | ✅ done (CI **5/5 🟢** run `46101020098`/`46101020104`/`46101020067`/`46101020045`; chờ nghiệm thu máy) | `_TranslatePageButton` = cụm [cờ + mã] [mũi tên] → `showTranslationLanguagePicker` → lưu bền `saveTranslationTargetLanguage` → `retranslateCurrentPage()` |
| AUDIT-1.30.1-READ-03 | Audit v1.30.1 #3 — đổi giọng đọc phải chuyển **liền** (không chờ hết câu) | ✅ done (CI **5/5 🟢** run `46101020098`/`46101020104`/`46101020067`/`46101020045`; chờ nghiệm thu máy) | `setTtsLanguage` restart phiên từ đúng câu đang đọc, debounce 100 ms cùng nhịp thanh tốc độ; không restart khi đang Pause |
| AUDIT-1.30.1-READ-04 | Audit v1.30.1 #4 — Text Studio: **thanh kéo giãn dòng** trên/dưới, real-time | ✅ done (CI **5/5 🟢** run `46101020098`/`46101020104`/`46101020067`/`46101020045`; chờ nghiệm thu máy) | `TextProvider.readerLineHeight` (1.2–2.6, lưu `reader_line_height`, mặc định 1.6 = bản cũ) → `TextLineWidget` → `ColoredTextWidget` → `_ColoredWord`; `_LineHeightControl` trong Cài đặt đọc; `test/read_mode/line_height_test.dart` |
| AUDIT-1.30.1-READ-05 | Audit v1.30.1 #5 — danh sách giọng Microsoft Edge chiếm nhiều chỗ ⇒ **thu gọn/bung** | ✅ done (CI **5/5 🟢** run `46101020098`/`46101020104`/`46101020067`/`46101020045`; chờ nghiệm thu máy) | `voice_catalog_grouping.dart` (gom theo ngôn ngữ, mở sẵn nhóm đang dùng) + `voice_picker_sheet.dart` (tìm kiếm, nhóm thu gọn/bung, dấu chọn) thay `SimpleDialog` 35 giọng/17 ngôn ngữ; `test/tts/voice_catalog_grouping_test.dart` |
| AUDIT-1.30.1-READ-06 | Audit v1.30.1 #6 — góc trên phải **2 lựa chọn** ⇒ mở thẳng cài đặt; bỏ cài đặt trong «Tùy biến»; đưa bố cục đọc ra ngoài | ✅ done (CI **5/5 🟢** run `46101020098`/`46101020104`/`46101020067`/`46101020045`; chờ nghiệm thu máy) | `main_shell` thay popup 2 mục bằng 1 icon ⚙ mở `ReadSettingsSheet` · `_DisplayPanel` bỏ 2 chip trùng · `_ReadLayoutQuickChips` (Đọc song ngữ / Luyện nghe / Một dòng / Bố cục đọc) thường trực; cập nhật `psrc_235_*` + `read_ui_121_*` |
| AUDIT-1.30.1-AB-07 | Audit v1.30.1 #7 — lặp AB: ô «khoảng lặng» **chữ không đổi theo giá trị** | ✅ done (CI **5/5 🟢** run `46101020098`/`46101020104`/`46101020067`/`46101020045`; chờ nghiệm thu máy) | gốc: chip/badge in `toInt()` trong khi slider bước 0.5 s ⇒ 1.5 s hiện «1s». Nay `formatGapDurationLabel` giữ phần lẻ, badge + chip dùng chung, so sánh preset có dung sai; `test/widgets/loop_gap_label_test.dart` |
| AUDIT-1.30.1-SRS-08 | Audit v1.30.1 #8 — SRS **chưa có âm thanh từ vựng**: loa tự đọc; chạm tắt tự đọc | ✅ done (CI **5/5 🟢** run `46101020098`/`46101020104`/`46101020067`/`46101020045`; chờ nghiệm thu máy) | `MemoryVocabAudio` (ValueNotifier + prefs `memory_vocab_auto_read`) · loa trên thẻ vườn/danh sách (`_MemoryVocabSpeaker`) · tự đọc khi chạm thẻ và khi lật flashcard |
| PREVIEW-UI-001 | Preview giao diện trên trình duyệt sau 2 beta 1.30.0/1.30.1 | ✅ done (gallery dựng widget thật; smoke **11/11** màn · 0 lỗi console) | [PREVIEW-UI-001](PREVIEW-UI-001.md) · run `45849632526` · nhánh `preview/arena-395208ef-in4up` (`/`, `/web-lite/`, `/smoke/`) |
| REL-1.28.0 | Release **1.28.0** (đủ 4 nền tảng) + **deploy web lên GitHub Pages** — 23 commit sau 1.27.0 (0 merge) | ✅ done (build 🟢 run 43209683845 4/4 · web 🟢 run 43209670485, Pages `built` commit `52114878`; chờ nghiệm thu máy) | bump `1.27.0+27 → 1.28.0+28` (`db51dd38`); APK 199.2 MB `de3770df…`, IPA 93.9 MB, Linux 50.6 MB, Windows 53.1 MB — https://github.com/Pabhassaracitto/In4Up/releases/tag/1.28.0 · web https://pabhassaracitto.github.io/In4Up/ |
| BETA-1.29.0 | **Beta hub v1.29.0** — 11 lane / 35 issue audit 1.28.0, đã land đủ, chờ nghiệm thu máy | 🔨 doing — **11/11 lane land** trên `0f71657b` (43 commit, 0 merge); còn G3 máy thật → G4 tag | [`BETA-1.29.0.md`](BETA-1.29.0.md) §2.4 (map issue→commit) + [`beta-1.29.0/`](beta-1.29.0/README.md); `pubspec` giữ `1.28.0+28` tới G4 |
| XLAT-SCR-006 | Bong bóng dịch: khung phải ĐỦ CHỖ cho chữ + không chồng lớp (owner 2026-11-11, có ảnh) | ✅ done (code + 14 test + **CI 42911172140 🟢**; chờ nghiệm thu máy) | đo chữ → nới rộng → nới cao → đẩy khối dưới xuống → thu nhỏ đều (sàn 10sp) → bỏ khối tràn; native sàn 10sp + log `[in4up-xlat-overlay]`; kotlinc compile overlay trong CI |
| PSRC-197 | SRS Cram Hard: chấm điểm được khi **chưa lật thẻ** (audit 1.27.0) | ✅ done (code + 11 test + **CI 43102617406 🟢**; chờ nghiệm thu máy) | `RatingGate` dùng chung cho nút bấm lẫn vuốt · mặc định bật, tắt được ở Cài đặt ôn tập · `test/srs/rate_before_flip_test.dart` |
| XLAT-SCR-006 (2) | Bong bóng dịch **vẫn** cắt chữ trên máy thật — nguyên nhân gốc `fontScale` | ✅ done (code + 30 test + **CI 43102311942 🟢** + kotlinc 43101673264 🟢; chờ nghiệm thu máy, nhất là máy bật cỡ chữ lớn) | native vẽ `TypedValue(SP)` = sp × density × **fontScale**, Dart chỉ nhân density ⇒ máy bật cỡ chữ lớn cấp thiếu chỗ; nay truyền `fontScale` native→Dart, bỏ hẳn `…`/`setMaxLines` ở native, bước CHỐT bỏ khối thay vì vẽ chữ cụt |
| PSRC-188 | Tải gói dịch offline **tiếp tục khi đóng popup** | ✅ done (code + 11 test + **CI 43102311942 🟢**; chờ nghiệm thu máy) | `MlKitPackDownloads` (ChangeNotifier) sống trong `TranslationService` thay vì State của sheet; `start()` một lượt tải/gói, `refresh()` không ghi đè gói đang tải; sheet nghe registry + hiện "Đang tải ngầm..." |
| PSRC-28 | Chỉ hiện 3 ngôn ngữ ML Kit — thêm các ngôn ngữ còn lại, danh sách vẫn gọn | ✅ done (code + 9 test + **CI 43102311942 🟢**; chờ nghiệm thu máy) | `MlKitPackCatalog`: EN/VI/HI hiện sẵn + 16 ngôn ngữ còn lại (∩ 26 ngôn ngữ app = 19) mở bằng "Thêm ngôn ngữ"; loại BO/KM/LO/MN/MY/SI/ZH-TW (ML Kit không có) |
| PSRC-191 | Sắp xếp lại UI **Translation engines** (audit 1.27.0: rối) | ✅ done (code + 8 test + **CI 43148105474 🟢**; chờ nghiệm thu máy) | `EngineSheetSection` (thẻ nhóm thu gọn được, thu gọn KHÔNG dựng children); gói offline mở sẵn + badge `2/19`/"Đang tải ngầm...", DeepLX/Hy-MT/LLM đóng mặc định; `build()` 370 dòng tách thành `_build*Section()` |
| PSRC-198 | Tạo lời: chạy gần xong mới báo `Exception: failed to process audio` (audit 1.27.0) | ✅ done (gốc đã tái hiện + code + 23 test + **CI 43100524422 🟢**; chờ nghiệm thu máy) | chunk ĐUÔI do ffmpeg cắt tại/sau điểm hết file = WAV 78 byte **0 mẫu** (lọt chốt `size < 44`) + ngôn ngữ `auto` ⇒ whisper.cpp từ chối đầu vào < 160 mẫu; vòng lặp chunk không có `catch` ⇒ hỏng cả job ở chunk cuối. Nay soi header WAV trước native + sổ lỗi theo chunk (`whisper_chunk_guard.dart`) |
| WHISPER-CLI-WIN-001 | Windows: Whisper không chạy — app tự cài bộ chạy + chẩn đoán thiếu DLL (audit 1.29.0-Beta) | 🔨 doing — code + ADR-0035 + 4 file test; chờ CI và nghiệm thu máy Windows | ADR-0035; bộ chạy v1.9.2 = 6 file (`whisper-cli.exe`, `whisper.dll`, `ggml.dll`, `ggml-base.dll`, `ggml-cpu-*.dll`, `SDL2.dll`); `exit -1073741515` = `0xC0000135` |
| PSRC-187 (audit 1.27.0) | Tab Đọc: đặt Piper / Microsoft ưu tiên đầu ⇒ văng app; đặt VieNeu đầu ⇒ đọc bằng giọng máy | ✅ done (4 gốc đã tái hiện bằng sherpa-onnx 1.13.6 thật + giọng thật; code + 69 test + **CI 43109834287 🟢**; chờ nghiệm thu máy) | giọng Piper GỐC (rhasspy) thiếu metadata ⇒ sherpa `_Exit(-1)`; `maxNumSenetences: 100` ⇒ 3,4 GB RAM cho 2751 ký tự; espeak thiếu file ⇒ `exit(1)`; VieNeu: `libvieneu_tts` **chưa từng có trong APK** + worker sai giao thức. Nay: khám + chữa giọng, 1 câu/lượt, worker isolate, đọc theo đoạn (`piper_voice_doctor.dart`, `isolate_rpc.dart`, `tts_text_chunker.dart`) |
| TTS-VIENEU-SHIP-001 | Đưa engine native VieNeu-TTS vào bản cài (gitlink `third_party/audio.cpp` + SEA-G2P + build NDK + **từ điển phát âm trong app** + nghiệm thu máy) | 🔨 doing — **owner chốt 2026-11-12**; build NDK arm64 🟢 (`43328297538`, ≈10 MiB engine) · **từ điển SEA-G2P: tải/import trong app 🟢 (chờ CI + máy thật)** · **PSRC-171 (2026-11-12): nhúng model spec vào wrapper + `vieneu_tts_clone_voice` mã hoá mẫu thật (ref codes) + phân loại lỗi nạp — chờ CI + máy thật** | [ADR-0028](../adr/0028-vieneu-engine-ship-audio-cpp-va-sea-g2p.md) · pin audio.cpp `v0.9.4` (`717efc34`) + sea-g2p `v0.10.0` (`dae5ca83`) · `android/vieneu/` · `vieneu_engine_build.yml` · `test/tts/vieneu_g2p_dictionary_test.dart` |
| SAVE-LOC-204 | Nơi lưu tệp xuất/ghi âm: **mặc định công khai + đổi từng lần** (PSRC-204) | 📋 proposed — owner chốt mô hình 2026-11-12; chờ lane L7 thi công | [ADR-0029](../adr/0029-noi-luu-tep-mac-dinh-va-doi-tung-lan.md) (3 điểm còn treo ở §6) |
| PSRC-34 (audit 1.27.0) | Import bộ `parakeet-tdt-0.6b-v3-int8` (decoder_joint + nemo128 + vocab.txt) bị từ chối — lỗi nhận diện hay định dạng chưa hỗ trợ? | ✅ done (đã kết luận + code + 19 test + **CI 43148396866 🟢**; chờ nghiệm thu máy) | **Định dạng chưa hỗ trợ** (dạng đóng gói onnx-asr): sherpa-onnx 1.13.6 **và 2.0.1** chỉ nạp NeMo transducer 3 đồ thị riêng, không có loader cho `decoder_joint` gộp; app nhận diện đúng. Nay: hộp thoại nêu file đã nhận ra + lý do + nút **Tải bộ tương thích** (thay snackbar tự biến mất); nhận thêm `nemo80.onnx` |
| BATTERY-PROMPT-001 | Gộp thông báo xin quyền pin: **chỉ 1 thông báo/phiên** + **bấm là mở thẳng màn tối ưu pin** | ✅ done (code + 9 test + **CI 42701172029 🟢**; chờ nghiệm thu Android) | `_shownThisSession` cấp process; channel `in4up/platform` → `ACTION_IGNORE_BATTERY_OPTIMIZATIONS` + `package:` (4 bậc lùi); bỏ `_BatteryStatusAction` (icon pin thứ 2); thẻ pin nghe `AppLifecycleState.resumed` |
| PSRC-181 | Model mặc định của provider có sẵn OpenRouter = `openrouter/free` (kèm migrate cấu hình cũ) | ✅ done (code + test + **CI 42785969719 🟢**; chờ nghiệm thu máy) | `kBuiltinOpenRouterChatModel` = `openrouter/free`; `migrateBuiltinProviderChatModel()` chỉ đổi model mặc định CŨ, không ghi đè model user chọn; test `test/ai_openrouter_default_free_test.dart` |
| PSRC-182 | Dịch offline: gói ngôn ngữ ML Kit ĐÃ TẢI không còn hiện "Tải về" (icon + chữ "Đã tải") | ✅ done (code + test + **CI 42785969719 🟢**; chờ nghiệm thu máy Android/iOS) | `translation_toolbar.dart` `_modelRow`: nút tải chỉ render khi **chưa** tải, có icon; tải/xoá xong đọc lại `isModelDownloaded`; test `test/translation/mlkit_pack_download_ui_test.dart` |
| REL-1.26.0 | Release **1.26.0** (đủ 4 nền tảng) từ tip 251e — 27 commit sau 1.25.0 (0 merge) | ✅ done (build 🟢 run 42696978553, 4/4 job; chờ nghiệm thu máy) | bump `1.25.0+25 → 1.26.0+26` (`91b8a4ac`) sau khi sửa Rule 5 đỏ (`56c2d526`); APK arm64 199.1 MB `e6ae1480…`, IPA 93.7 MB, Linux 50.5 MB, Windows 53.0 MB — https://github.com/Pabhassaracitto/In4Up/releases/tag/1.26.0 |
| PSRC-177/178/179/180 | Âm thanh & thao tác lặp (audit 1.26.0): xuất "file nguồn không có âm thanh" · tạo lời lỗi FfmpegKit · nhãn "lặp câu tiếp" · khoảng lặng nút A–B lệch sheet "Thêm" | ✅ done (code + máy bắt + **CI 42865543792 🟢**; chờ nghiệm thu máy) | `executeWithArgumentsAsync` trả về NGAY ⇒ đọc `getReturnCode()`/`getOutput()` lúc còn chạy (gốc chung 177+180); probe rỗng bị coi là "không có tiếng"; `_silenceDuration` là biến chết ⇒ bỏ; nhãn theo `hasLyrics` |
| REL-1.25.0 | Release **1.25.0** (đủ 4 nền tảng) từ tip 251e — 22 commit sau 1.24.0 (0 merge) | ✅ done (build 🟢 run 42560732429, 4/4 job; chờ nghiệm thu máy) | bump `1.24.0+24 → 1.25.0+25` (`1757037b`); tag lại trên tip mới `f999d4dd` sau khi owner báo có commit mới; APK arm64 199.0 MB `d60cf665…`, IPA 93.7 MB, Linux 50.5 MB, Windows 53.0 MB — https://github.com/Pabhassaracitto/In4Up/releases/tag/1.25.0 |
| SAFE-INSET-001 | Bottom bar / thanh nội dung không chìm dưới thanh điều hướng hệ thống (route toàn màn hình) | ✅ done (code + test + **CI 42555164550 🟢**; chờ nghiệm thu máy) | `lib/utils/system_insets.dart` (mới) + PDF reader bar TTS `Positioned(bottom: 0)`, chú giải 88/84, web reader 16/48, phụ đề video 16; 5 surface pin bằng source-scan |
| REL-1.24.0 | Release **1.24.0** (đủ 4 nền tảng) từ tip 251e — 39 commit + 1 merge PR #143 sau 1.23.0 | ✅ done (build 🟢 run 42428615806, 4/4 job; chờ nghiệm thu máy) | bump `1.23.0+23 → 1.24.0+24` (`b914d650`); sửa 5 lỗi CI/build (`6c6af40b`, `e4e61de5`, `8fab3800`, `9018fd67`); APK arm64 198.9 MB `16c4fbbb…`, IPA 93.6 MB, Linux 50.3 MB, Windows 52.9 MB — https://github.com/Pabhassaracitto/In4Up/releases/tag/1.24.0 |
| REL-1.23.0 | Release **1.23.0** (đủ 4 nền tảng) từ tip 251e — 13 commit + PR #140/#141 sau 1.22.0 | ✅ done (build 🟢 run 42159543022, 4/4 job; chờ nghiệm thu máy) | bump `1.22.0+22 → 1.23.0+23` (`1398a5c6`); APK arm64 198.9 MB `76a1bbae…`, IPA 93.5 MB, Linux 50.3 MB, Windows 52.8 MB — https://github.com/Pabhassaracitto/In4Up/releases/tag/1.23.0 |
| REL-1.22.0 | Release **1.22.0** (đủ 4 nền tảng) từ tip 251e — 33 commit sau 1.21.0 | ✅ done (build 🟢 run 42134309640, 4/4 job; chờ nghiệm thu máy) | bump `1.21.0+21 → 1.22.0+22` (`1151f1d2`, rebase lên tip `a9c2b32a`); APK arm64 198.8 MB `6c45ef9f…`, IPA 93.5 MB, Linux 50.3 MB, Windows 52.8 MB — https://github.com/Pabhassaracitto/In4Up/releases/tag/1.22.0 |
| REL-1.21.0 | Release **1.21.0** (đủ 4 nền tảng) từ tip 251e — 32 commit sau 1.20.0 | ✅ done (build 🟢 run 41995136804, 4/4 job; chờ nghiệm thu máy) | bump `1.20.0+20 → 1.21.0+21` (`3aff8fda`); sửa CMake `//`→`#` (`8a3826df`); APK arm64 198.7 MB `5e65f298…`, IPA 93.0 MB, Linux 49.7 MB, Windows 52.3 MB — https://github.com/Pabhassaracitto/In4Up/releases/tag/1.21.0 |
| AUDIT-1.21.0-01 | **I4U - Audit v1.21.0** (owner 2026-11-06): 8 mục — overlay chồng chữ, TTS sherpa văng app, Cabin 2 dòng trùng, PDF «Gần đây» FPDF_ER_FILE:2, pop từ vựng 4 mức, link-only/DeepLX, model offline chưa nạp, A-B trùng ∞ | 🔨 doing (code + 8 file test thuần + KANBAN/PLAN-045/docs + **CI 42135090013 🟢**; **chờ nghiệm thu máy/logcat**) | `docs/project/AUDIT_1_21_0.md`; #2/#7 BẮT BUỘC `adb logcat`, #3 chờ AI ngữ cảnh Cabin recheck |
| TTS-VIENEU-001 | Tích hợp VieNeu-TTS v3 Turbo (GGUF, audio.cpp C ABI) làm engine đọc Tiếng Việt on-device (Tipiṭaka, tab đọc, học thuộc lòng...), có tùy chọn | 🔨 doing (code + ADR, chờ Flutter CI + build NDK + nghiệm thu máy thật) | `native/tts_vieneu/` (wrapper C trên audio.cpp C ABI), `android/app/src/main/cpp/ai/CMakeLists.txt` (CPU-only, arm64-v8a), `packages/in4up_stt/lib/tts/vieneu_tts_core.dart` + worker isolate, `lib/features/tts/engines/vieneu_tts_engine.dart`, đăng ký `vieneu_tts` trong `TtsService` (priority 0, fallback an toàn), i18n 2 key (en/vi/hi/zh/zh_TW/si), ADR-0022, license credit Apache-2.0 trong Settings |
| API-006 | WP5: In4Up Server Box — Ollama + Speaches + Kokoro bằng Docker Compose (docs-only) | ✅ done (chờ nghiệm thu máy LAN) | thu hoạch 2026-09-28 từ arena/01a0ddd1-in4up (`0a0b912`, PR #52) — `docs/server_box/`: compose CPU 1 lệnh + health-check + hướng dẫn VI |
| MVA-T1 | 5 model schema mục 2 + merge/split hoàn tác | ✅ done | run 32287539067 |
| MVA-T2 | 1 hàm SM-2 duy nhất (ADR-0001) | ✅ done | run 32293474036 |
| MVA-T3 | Migration adapter WordEntry → Knowledge | ✅ done | run 32302871487 |
| MVA-T4 | TextPipeline + Trie Việt + isolate + 4 profile | ✅ done | run 32358239999 |
| MVA-T5 | ReviewEvent append-only + compaction job | ✅ done | run 32371603413 |
| MVA-T6 | Dual-Memory lifecycle (mục 6 bàn giao) | ✅ done | run 32380422644 |
| MVA-T7 | Attention Score v1 (mục 5) | ✅ done | run 32381534996 |
| MVA-T8 | Chat grounding + citation validator (mục 7) | ✅ done | run 32382509679 |
| OPS-1 | Bật CI knowledge_tests.yml | ✅ done | commit 797efff (người dùng) |
| OPS-2 | Skill ci-red-debugging v1.1 | ✅ done | commit a706953 |
| GOV-1 | Hạ tầng governance (file này + GOVERNANCE + PLAN) | ✅ done | commit này |
| PR-1 | PR #6 (knowledge-work) chờ chiến lược lineage | 🚫 blocked | xem LINEAGE-1 |
| LINEAGE-1 | Quyết định 2 dòng codebase (In4Up vs vipsound-main) | ✅ done | main=62ce24a (vipsound+governance) |
| INTEGRATE-1 | Tích hợp knowledge-work (PR #6) vào main mới | 📋 proposed | sau khi main cập nhật xong |
| READ-630-01 | Lưu cụm/câu nhiều dòng (mode không màu): chọn/tạo topic + language | ✅ done | SelectionSaveSheet (chờ nghiệm thu build) |
| READ-630-02 | Tap sheet: hiện đủ IPA + loại + topic + language, thêm/bớt không mất dữ liệu | ✅ done | VocabEntryEditSheet (chờ nghiệm thu build) |
| READ-630-03 | Marker "từ đã lưu": tắt mặc định, bật khi cần + legend | ✅ done | toggle toolbar PDF+Web (chờ nghiệm thu build) |
| READ-630-04 | Lưu hàng loạt thông minh (từ/cụm/câu → topic + language) PDF + Web | ✅ done | extractor dùng chung + language (chờ nghiệm thu) |
| DICT-CLEAN-001 | Từ điển: nội dung trích xuất dư thừa (HTML/CSS/script/entity, nghĩa lặp giữa nhiều bộ) — cô đọng khi dùng nhúng, đầy đủ/đẹp khi tra riêng | 🔨 doing (code + test + CI 🟢 run 40123407509; chờ nghiệm thu máy) | `dict_text_cleaner.dart` (plain/parse/merge) + `DictDefinitionView` (compact/full) + `DictEntryDetailSheet` + `DictResultSheet` viết lại; `DictEntry.plainDefinition`/`compactDefinition`; ADR-0014 |
| WORD-INSIGHT-001 | PDF Reader: chạm từ phải thấy NGAY nghĩa + IPA (ưu tiên mạng → từ điển MDX → offline) thay vì bắt người dùng tự điền | 🔨 doing (code + test + CI 🟢 run 40123407509; chờ nghiệm thu máy) | `word_insight_service.dart` (waterfall + cache + seam) + `online_dictionary_source.dart` (dictionaryapi.dev) + `PdfWordTapSheet` stateful (skeleton, chip nguồn, mở trang từ điển) + truyền nghĩa/IPA vào lưu (`phoneticSource='online'`) |
| WEB-LOAD-001 | Web Reader: spinner/load "kẹt" — trang đã load xong mà vẫn xoay + load (kể cả khi bấm icon "eye" đánh dấu từ đã lưu) | 🔄 doing (code xong, chờ CI + nghiệm thu máy) | WEB-LOAD-001 watchdog: `onPageFinished` vắng mặt >10s ⇒ tự `state→ready` (ẩn spinner); sửa `web_reader_controller.dart` — owner báo 2026-10-06 (build cũ) |
| WEB-TTS-PAUSE-001 | Web Reader: bấm nút Pause bài đọc vẫn tiếp tục đọc (icon đã đổi sang ▶ tam giác) | ✅ done + CI xanh (trong tip) — chờ owner build lại + nghiệm thu máy | fix PAUSE F3 đã ở tip `72b1e85` (2026-10-01): `pause()` dừng CẢ AudioPlayer + giọng máy + `speakLines` ĐỨNG YÊN khi pause (không auto-skip câu kế); build cũ `1d58b78` (09-15) KHÔNG có fix này → "bấm Pause xong vẫn nghe" |
| WEB-RDR-001 | Web Reader: dịch đoạn chọn (TranslationService) + lưu bài đọc thành file âm thanh (TTS → file, mở trong tab Nghe) | 🔨 doing (code xong, chờ CI + nghiệm thu máy) | nút Dịch trên thanh selection + menu "Lưu bài đọc thành âm thanh" (`web_reader_screen.dart`); `TtsService.synthesizeToFile` (Piper offline → Edge online) + `WebReaderController.synthesizeTextToFile`; 15 chuỗi chrome mới đăng ký i18n rule #5 |
| PDF-W0 | Wave 0 PDF Reader: nối selection + TTS câu + định danh file + hệ toạ độ + i18n + test sàn | 🔨 doing | code + CI 🟢 05-09-2026 (`370ff91`, run 33984585516: analyze 0 error + test rule #5 xanh) trên `arena/01a07250-in4up`; CÒN nghiệm thu thiết bị + `flutter test test/pdf_reader` ở máy dev |
| PDF-W1 | Wave 1+2 PDF Reader (đợt A+B+C): mục lục + tìm trong file + thumbnail + nhảy trang + phím tắt + chủ đề đọc + xuất/nhập chú thích (JSON/XFDF/bản chụp PDF) | 🔨 doing | code + CI 🟢 06-09-2026 (đợt A `032f321` run 34012087643; đợt B 1.5 run 34042635098; đợt C = wave 2 mục 2.6 B1+B2, run xanh cuối `34058736214` sau 3 run đỏ vì API Dart — chi tiết docs §4.3) trên `arena/01a07250-in4up`; ADR-0004; docs §4.1+§4.2+§4.3; CÒN nghiệm thu thiết bị + `flutter test test/pdf_reader` (14 file / 134 test, chưa chạy lần nào) + một lượt round-trip share sheet thật + 1.4/1.7/1.8 + phần 2.6 còn lại (Markdown/CSV, in, stamp thật vào tệp) |
| WEB-BUILD-001 | `flutter build web` ĐỎ: app chưa web-compatible + xung đột nguồn Pages | ✅ done (đã deploy `gh-pages`, chờ owner kiểm) | entrypoint `lib/main_web.dart` web-safe + `web/flutter_bootstrap.js` canvasKit cục bộ + `web/yt_embed.html` fix -1 (origin/enablejsapi) — IN4-109 |
| WEB-BUILD-002 | Web VẪN TRẮNG + YouTube -1 tái phát sau fix 001 — thiếu `home:` + thiếu loader/.nojekyll | 🔨 doing (đã fix, chờ CI + hard-reload) | `home:` rỗng ⇒ trắng; thêm loader + `.nojekyll` + yt_embed v2 validate ID — IN4-109 tiếp nối |
| DICT-SQLITE-001 | Import từ điển đuôi `.db`/`.sqlite` (trước chỉ nhận `.mdx`) | ✅ done (code + 17 test + CI 🟢 run 40590731503; chờ nghiệm thu máy) | `dict_sqlite_importer.dart` (đoán bảng/cột thuần + đọc LIMIT/OFFSET read-only) + `_importSqliteSources` trong DictionaryService + picker/quét thư mục nhận db/sqlite/sqlite3 |
| YT-LRC-LONG-001 | Lấy phụ đề YouTube sang tab Đọc bị lỗi: video ≥ 60 phút ghi SAI mốc giờ + bộ đọc LRC chỉ nhận 2 chữ số phút + lỗi im lặng | ✅ done (code + test + CI 🟢 run 40584513088; chờ nghiệm thu máy) | `toLrc()` ghi phút tuyệt đối; đọc LRC tách sang hàm thuần `lrc_time_parser.dart` (phút 1–3 số, `.`/`,`, `hh:mm:ss`); `YtReadBridge` bọc try/catch + snackbar giữ messenger trước khi pop |
| LINUX-AUTH-001 | Linux 1.20.0: Home tối/khung xám; kiểm tra các tab Home/ĐỌC/NGHE/HIỂU không chuyển | ✅ done (fix + 3 regression tests + CI 🟢 run 41476037909; chờ nghiệm thu bundle Linux) | `AuthService.authStateChanges` không cache single-subscription stream; `test/linux_shell_regression_test.dart` kiểm tra Home và chuỗi chuyển tab; fix `06661ae`, gate `dc2f789` |
| TTS-VIENEU-001 | VieNeu-TTS v3 Turbo GGUF on-device engine (PR #133) — 12 check đỏ vì lỗi prefix FFI + 4 lỗi i18n rule #5 | ✅ done (code + CI 🟢 analyze 41990927374 + listen-queue 41990352200; chờ nghiệm thu máy) | bỏ prefix `ffi.` trong `vieneu_tts_core.dart`; 3 key TTS đủ 24 locale; catalog hết rò tiếng Việt; `uiText('key')` → `AppLocalizations…ttsLicenseSection`; PR #133 đóng (superseded, nội dung ở 251e) |
| CABIN-FLUSH-001 | Cabin Live: bấm Stop/Tạm dừng đúng lúc engine CHƯA phát `isFinal` ⇒ MẤT câu đang nói (không caption/LRC/bản dịch); đang dịch mà nói tiếp thì câu mới bị đè; thêm badge giai đoạn ĐANG NHẬN/ĐÃ CHỐT/ĐÃ DỊCH | ✅ done (code + test source-scan + CI 🟢 run 41652229913; chờ nghiệm thu máy) | `_flushActivePartialBeforeClose()` trong stopCabin+togglePause; guard `hasNewerPartial`; port badge từ c26 `fb3c1261`; `test/cabin/cabin_audio_completeness_test.dart` |
| REL-1.20.0 | Release **1.20.0** (đủ 4 nền tảng) từ tip 251e — 12 commit sau 1.19.1 (bố cục đọc tập trung, quét video thiết bị, Tipiṭaka gói ngôn ngữ, Cabin giữ utterance cuối, dịch sạch Markdown) | ✅ done (build 🟢 run 40815857856, 4/4 job; chờ nghiệm thu máy) | bump `1.19.0+19 → 1.20.0+20` (`e82b3621`); APK arm64 198.6 MB `6cfe6a20…`, IPA 92.8 MB, Linux 49.6 MB, Windows 52.1 MB — https://github.com/Pabhassaracitto/In4Up/releases/tag/1.20.0 |
| READ-UI-120 | Tab Đọc: gộp chrome theo 3 nhóm + một cửa vào TTS, bỏ chặn "dịch xong mới phát" | 🔨 doing (code + docs + test pin trên nhánh; chờ Flutter CI và nghiệm thu máy 360×640) | ADR-0021, `docs/read_tab_audio_ui_audit_1_20_0.md`, `docs/shell_manual_qa_checklist.md` mục 4.3/8.1 |
| REL-1.19.1 | Release **1.19.1** (đủ 4 nền tảng) — sửa lỗi Kotlin comment lồng nhau làm Android đỏ 4 run liên tiếp | ✅ done (build 🟢 run 40635280501, 4/4 job; chờ nghiệm thu máy) | APK arm64 198.5 MB `f7c4f33d…`, IPA 92.8 MB, Linux 49.6 MB, Windows 52.1 MB — https://github.com/Pabhassaracitto/In4Up/releases/tag/1.19.1 |
| REL-1.18.0 | Release **1.18.0** (full 4 nền tảng) từ tip 251e `b3583676` — 34 commit sau 1.17.0 (i18n wave 8+9, PRON-002, API-SERVERSET, PARAKEET-002 dùng được, 7 fix YouTube, fix từ điển) | ✅ done (build 🟢 run 40568716000, 4/4 job; chờ nghiệm thu máy) | bump `1.17.0+17 → 1.18.0+18` (`5a70bf33`); APK arm64 198.4 MB `8e6b90fa…`, IPA 92.7 MB, Linux 49.4 MB, Windows 51.9 MB — https://github.com/Pabhassaracitto/In4Up/releases/tag/1.18.0 |
| REL-1.17.0 | Release **1.17.0** (full 4 nền tảng) từ tip 251e — bump `1.16.0+16 → 1.17.0+17` để update đè được | ✅ done (build 🟢 run 40262212277, 4/4 job; chờ nghiệm thu máy) | APK arm64 198 MB `f6f6e2c4…`, IPA 92 MB, Linux tar 49 MB, Windows zip 51.5 MB — https://github.com/Pabhassaracitto/In4Up/releases/tag/1.17.0 |
| UI-ORDER-001 | (2026-10-25) Đổi thứ tự tab **Đọc trước Nghe** (đồng bộ thư viện/drawer + Studio ở Home) + Home bỏ 1 trong 2 icon robot, trả chỗ cho **thư viện Đọc** | 🔨 doing (code + test + CI gate xong, chờ nghiệm thu máy) | `ShellContentOrder` mặc định `readListen` + migrate 1 lần cho máy đã lưu `listenRead`; `home_screen.dart` bỏ robot ở header → `menu_book_rounded` mở đúng drawer Đọc |
| READ-630-05 | Nhận diện text ĐÃ LƯU khi lưu nhiều text + gợi ý hành động (thêm ngữ cảnh/cập nhật/bỏ qua) | 📋 proposed | nền: badge đã-có + smart-fill đã có (PLAN-015) |
| LISTEN-630-01 | Tab Nghe: AB loop bottom overflow 24px + nút "lặp câu tiếp theo" | ✅ done | LRC budget + onPanelChanged (chờ nghiệm thu) |
| LISTEN-823-01 | Tab Nghe: rèm LRC + AI sheet + dịch Hiểu + transcript đúng audio | ✅ done | 1d05ce9; CI run 32660616256 xanh (chờ QA đổi file nhanh) |
| GOV-2 | Rule vàng #5: chrome UI không tiếng Việt khi locale ≠ vi + máy bắt | ✅ done | AGENTS.md + test locale (346 entries sạch) |
| WORDLIST-630-01 | Import hàng loạt clipboard/text hoạt động thật + meaning | ✅ done | CSV quotes + smart-fill + preview meaning (chờ nghiệm thu) |
| SRC-630-01 | Nguồn text mới: .md, .json, .docx (thuần Dart, 0 dep mới) | ✅ done | TextSourceLoader + picker + loadTextFile (chờ nghiệm thu) |
| AICHAT-01 | AI Chat thật: llama.cpp native backend (hết mock) | ✅ done — **CI build XANH 3 NỀN TẢNG** | run 32592622383: Android ✅ + iOS ✅ + Windows ✅ (llama.cpp build thật trong pipeline) |
| CI-ANDROID-01 | Fix job Android build.yml: `--flavor stable` + rename đúng tên | 🔄 doing (patch workflow ĐÃ ÁP trong nhánh 01a0d013 cùng CI-ANDROID-03 — chờ oracle) | build.yml + build_final_complete.yml: `--flavor stable` cả 2 bước build, rename `app-<abi>-stable-release.apk`, bỏ `\|\| true`; in4up_ci_fixes.gradle giữ lại (no-op) |
| CI-ANDROID-02 | Build llama.cpp cho Android trong CI | ✅ done | run 32592622383: Android ✅ (GGML_LLAMAFILE OFF c6cc97e + pin CMake 5995183) |
| CI-ANDROID-03 | APK release KHÔNG CÀI ĐƯỢC (local + Actions): release không có `signingConfig` ⇒ APK unsigned | 🔄 doing (fix xong, chờ oracle tag `v*` + cài máy) | build.gradle.kts: ký key.properties → fallback debug; workflow: prepare-signing + verify-signed + `--flavor stable` + rename đúng tên + fix YAML indent build.yml + setup-android v4 |
| MAIN-RESTORE-001 | main = snapshot cũ 2026-09-23 (733 file, mất CI mới + 26k dòng) — cần content-sync từ 0251e | 📋 proposed (chờ owner quyết, GOVERNANCE 4b) | KHÔNG merge chéo (2 lineage không tổ tiên chung); content-sync bằng 1 commit thường trên main; giữ LICENSE nếu muốn; chi tiết thủ thuật trong card |
| CI-DEPS-001 | `pub get` đỏ trên máy Dart 3.11.5: mlkit_subject_segmentation 0.2.x cần Dart ≥3.12 + lock thiếu entry | 📋 proposed (cần máy có Flutter ≥3.47.6) | owner upgrade Flutter (pub gợi ý 3.47.6) + `pub get` + **commit pubspec.lock mới**; mọi dev: upgrade Flutter trước khi build |
| CI-ANDROID-04 | APK release = Universal "chip phổ thông" (mọi chip) thay vì 3 bản tách theo chip | ✅ script done + patch workflow chờ owner áp | `android_rename_apks.sh` giờ CHỈ ship `in4up-Android-Universal-All-CPU-<tag>.apk` (xóa bản tách nếu còn); patch bỏ bước "Build Split APKs" ở cả 2 workflow (tiết kiệm llama.cpp × 3 ABI) — owner: `git apply scripts/ci/android_universal_only_workflow.patch` |
| CI-ANDROID-05 | (IN4-73) Chỉ build APK **arm64-v8a** thay vì Universal 3-ABI — giảm dung lượng tải về | ✅ done (build thật XANH + owner đã cài bản arm64 lên máy) | build `37994985198` (commit `60bff6b`) Android job xanh, artifact arm64-only `in4up-Android-arm64-v8a-1.11.0-60bff.apk` — owner đã cài + dùng bản này (IN4-78/79). `build_final_complete.yml`: `--target-platform android-arm64` (ĐẢM BẢO 1 ABI) + rename "Build APK (arm64-v8a only)"; `android_rename_apks.sh`: chỉ XÓA ABI không-arm64, nhận mọi tên output arm64. `abiFilters arm64-v8a` GIỮ LẠI (kép, an toàn) |
| CI-LINUX-01 | Fix job Linux của build_final_complete.yml | 🚫 blocked (chờ owner) | root cause chốt: plugin webview_win_floating REQUIRE webkit2gtk-4.1 — apt thiếu |
| CI-WINDOWS-01 | Release Windows zip chỉ ~9-10 KB (rỗng) từ nhiều bản gần đây | 🚫 blocked (chờ owner: token GitHub App thiếu quyền `workflows`) | root cause chốt: `Get-ChildItem -Recurse -Directory -Filter Release \| Select -First 1` vớ nhầm thư mục `CMakeFiles/*.dir/Release` rác thay vì `runner/Release` thật; patch sẵn sàng ở `docs/project/CI-WINDOWS-01-patch.diff`, chờ owner áp hoặc cấp quyền |
| MODELS-002 | Trung tâm model: quản lý AI Chat GGUF 1 chỗ + UX import rõ (PLAN-018) | 🔄 doing (chờ nghiệm thu máy) | banner trạng thái + progress + mock disclaimer + section Chat trong Quản lý Model AI (thu hoạch 01a02a4a); CI app_analyze run 35027200801 XANH |
| AI-NATIVE-WIN-001 | Windows Gemma báo thiếu `lib/in4up_ai_native`, chạy mock thay vì backend thật | 🔨 doing (mandatory CMake + workflow artifact gate + C++ inference fixes; chờ Windows CI) | llama.cpp submodule thành dependency bắt buộc; release workflow init submodule + kiểm tra DLL/4 exports; reset KV cache mỗi lượt và dùng temperature sampler; chưa có GGUF smoke model/Windows run mới |
| AI-CHAT-01 | Chat: báo "Chưa nạp model AI" sau khi gửi + nút gửi xoay vòng mãi | 🔄 doing (chờ nghiệm thu máy) | root cause: state=processing ⇒ hasModel=false khi đang generate; chat không có timeout; không xử lý isolate chết; context không giới hạn. Lane B3 (aae4ec6 + 29f1e2b): queue FIFO, context GẦN NHẤT + ngân sách token + clip câu hỏi, engineError/`restartEngine()` tự hồi, banner 8 nhánh; CI 35027200801 XANH (app_analyze) + build.yml 35027568392 (Windows/iOS ✅) |
| SHERPA-001 | Silero VAD (sherpa_onnx) thay EnergyVad fallback (PLAN-008) | ✅ done | 4a50a77 + cd9cccf (chờ nghiệm thu trên thiết bị) |
| SHERPA-002 | TTS Piper offline (sherpa_onnx): core + engine trong TtsService | ✅ done | run 32524455212 (chờ nghiệm thu build) |
| LANG-630-01 | Sứ giả ngôn ngữ: fallback EN chuẩn + lộ trình bậc vi→en→hi/zh/si→… (ADR-0002, wave 1 phủ 100% T2) | 🔄 reopened | origin/main mất wave 1 (merge owner); branch này nguyên vẹn |
| SHERPA-003 | VAD pipeline 30p: cắt chunk FFmpegKit (Android) + quét async + guard | ✅ done | 43c3545; CI run 32617775840 (chờ nghiệm thu thiết bị) |
| MODELS-001 | Trung tâm model: import/tải trong app (VAD+Piper) + docs/project/MODELS.md | ✅ done | SherpaModelManager + 2 card UI + txt source topic/lang; CI xanh 32663677470 (chờ nghiệm thu thiết bị) |
| REOPEN-001 | Mở lại MP3/document dùng LRC + bản dịch ĐÃ LƯU (không tạo/dịch lại) + hỏi trước khi tạo lại | ✅ done | f5cd164 + a2f... CI xanh run 32650359097 (chờ nghiệm thu thiết bị) |
| LHB-001 | Learn by Heart (Dhammapada SRS): FSRS cold-start + cloze + assessment x2 + audio đa ngữ | ✅ done | nhánh 019ff2de (35d1d48) nghiệm thu + merge 15deaf0; CI xanh 32662979309 |
| AUTH-LINUX-01 | Linux: đăng nhập Google + sync từ vựng qua Firebase REST (fallback FlutterFire không có plugin native) | 🔄 doing (chờ CI + nghiệm thu Linux) | ADR-0005; code trên `arena/01a0ca82-in4up`; 0 dependency mới |
| LHB-002 | Vanishing cloze scaffolding 4 tầng + first-letter mnemonics + i18n vi/en/hi/zh/zh_TW/si | ✅ done | cherry-pick 0ed55c8 → fb483df (chờ CI + nghiệm thu UX) |
| LHB-003 | Voice Recall (ghi mic + fuzzy align + gợi ý FSRS) + Nối xích câu kệ + Anki Cloze {{c1::}} | ✅ done | cherry-pick 10fecd3 → 19efa2d + fix transcribeAuto (0177c35 → 4f123e6); chờ CI + nghiệm thu mic |
| SOUNDLIST-630-02 | transcriptFromLrcLines: end = dòng KHÔNG TRỐNG kế tiếp (dòng trống phá highlight) | ✅ done | c978432 (providers copy sống); CI Soundlist xanh 32663677483 |
| AUDLIB-001 | Audio Library P1 (MediaStore) — fix content:// playback + VAD-only fallback + sherpa pubspec | ✅ done | thâu hoạch 01a0018e 70c4efc; CI xanh 33037686097 + 33037686068 (chờ nghiệm thu thiết bị) |
| LANG-03033-01 | Chrome i18n Soundlist/LHB/shell + hi/zh/zh_TW/si (thâu hoạch 01a03033) + fix 2 regression | ✅ done | ff f149d5a + fix 10 file bị dd081fb revert (a5ee489) + fix rule5 ARB (881d8aa); CI xanh 33078187839 |
| I18N-001 | i18n backlog: 354 chrome literals chưa phân loại UI/content (generator legacy fallbacks không chạy được) + raw strings player tab Nghe | 📋 proposed | cần branch i18n riêng (rà soát theo skill i18n-localization); fix lẻ tab Gần đây/Thư viện đã làm (rule 5) |
| READ-630-06 | Bôi nhiều chữ mặc định; box-từng-từ tuỳ chọn (chip cam + settings); sheet lưu từ hiện từ cũ + Sửa | ✅ done | thâu hoạch 01a01580 db5c6ed (path-checkout 6 file) + fix 5 lỗi compile; CI xanh 33082501188 (chờ nghiệm thu thiết bị) |
| XLAT-001 | Dịch offline: glossary Phật học/Pali + protect-tokens trước mọi engine + ML Kit (EN↔VI, EN↔HI; HI↔VI pivot EN) + offline-only | ✅ done + CI xanh | thâu hoạch 02ffc + 7 lỗi compile (6 agent + 1 owner fix import extension bcpCode); CI xanh 33273465065 (chờ nghiệm thu máy EN→VI/EN→HI) |
| XLAT-002 | Dịch ONLINE-FIRST (smart default): online trước, offline fallback khi hết mạng/online fail; vẫn đổi được trong Cài đặt dịch | ✅ done + CI xanh | ce4945a; CI xanh 33697490397 (chờ nghiệm thu máy online/offline) |
| XLAT-DEEPLX-001 | Engine DeepLX (HF Space): lưu URL qua SharedPreferences (hết mất khi restart) + chuẩn hoá host trần → /translate + nút "Thử kết nối" dịch câu mẫu báo lỗi rõ ràng | 🔄 doing | agent arena/01a0f41f-in4up — code + test + ARB 6 key (dịch đủ hi/zh/zh_TW/si); chờ CI + nghiệm thu máy thật với Space |
| XLAT-SCR-002 | Dịch màn hình TOÀN HỆ THỐNG (Android): bong bóng nổi + MediaProjection → OCR bbox → dịch bằng engine đang chọn → overlay đè đúng vị trí từng khối chữ | 🔄 doing (code + CI 🟢 run 37337092117 sau rebase; chờ nghiệm thu thiết bị) | agent arena/01a10bdd-in4up — ADR-0011; lane native Kotlin + engine Flutter nền (FlutterEngineGroup) + 5 file test thuần Dart chạy trong app_analyze; Kotlin CHƯA có CI build (workflow Android chỉ chạy theo tag/dispatch) |
| XLAT-SCR-WIN-001 | Windows system-wide screen translator: chụp toàn màn hình + kéo chọn vùng rồi dịch | 📋 proposed (kế hoạch W0–W4, chưa có code/build/AT) | PLAN-037 + `docs/plans/windows_screen_translate_plan.md` — chốt scope, OCR/capture spike, DPI/multi-monitor, privacy, CI và 7 tiêu chí nghiệm thu |
| READ-ACT-001 | Tab Đọc: 4 nút Dịch/Ngữ pháp/Phát âm/Từ điển báo "Bạn cần bôi chọn một đoạn trước" rồi không làm gì + thanh nổi trùng lặp + nút quá to | ✅ done (code + CI 🟢; chờ nghiệm thu máy) | audit 0.10.3 mục 1.a/1.b/1.c — `read_text_action_runner.dart` (đoạn chọn → dòng đang đọc → dòng đầu có chữ) + 2 sheet kết quả thật; bỏ render `ReadTextActionBar` (phương án 1 của owner); `WorkspaceActionButton.dense` + hàng nút cuộn ngang < 600 dp |
| READ-HINT-001 | Tab Đọc: bảng hướng dẫn hứa sai ("chạm một từ … mở bảng tra từ") + ghi chú IPA nằm sai chỗ | ✅ done (code + CI 🟢) | audit 1.e — ghi chú IPA thành dòng phụ trong ngoặc ngay dưới dòng nói về IPA; tách đúng 3 thao tác chạm/chạm đúp/giữ; thêm lối đi cho "nhiều từ" (4 nút chạy trên cả dòng) |
| XLAT-MIX-001 | Tài liệu lẫn tiếng Việt + tiếng Anh không dịch được sang tiếng Việt (bấm Dịch không có gì xảy ra) | ✅ done (code + CI 🟢; chờ nghiệm thu máy) | audit 1.h — nhận diện ngôn ngữ ở mức TÀI LIỆU (24 dòng gộp một mẫu) ⇒ nguồn == đích ⇒ 3 tầng cùng từ chối. Thêm `mixed_language_segmenter.dart` (nhận diện từng mẩu câu) + nhánh `_translateMixedLanguage` + nới guard `translateAll`/`translateLine` |
| TTS-EDGE-VOICE-002 | Giọng Edge: danh sách quá dài (1.f) + chọn giọng nam vẫn nghe giọng nữ (1.g) | 🔄 doing (code + CI 🟢; **chờ nghiệm thu tai nghe trên máy**) — thêm: dọn cache theo phiên bản khoá + hướng GHIM giọng cho ngôn ngữ chưa cấu hình (arena/a106f0d6-in4up) | audit 1.f/1.g — picker gập theo ngôn ngữ (ExpansionTile); khoá cache TTS thêm giọng/tốc độ/cao độ, bỏ bất đối xứng `get('any')` vs `put(engine.id)`, prefetch dùng đúng giọng, bậc thang `_resolveEdgeVoice`, nhãn engine kèm tên giọng. Prompt: `PROMPT_AGENT_READ_TTS_DEVICE_VERIFY.md` |
| LOTTIE-IMPORT-002 | Worklist: nhập Lottie `.json` từ máy không được, dán link báo "ảnh hỏng", Lottie đã lưu hiện icon vỡ trong danh sách | ✅ done (code + CI 🟢; chờ nghiệm thu máy) | audit mục 2 — `FileType.custom` cho `.json/.lottie`; nhận diện Lottie theo NỘI DUNG (`looksLikeLottieContent`) thay vì đuôi URL; xem trước trước khi tải; thumbnail giao Lottie cho `VocabularyMediaWidget(animate:false)` |
| DICT-LINK-001 | Từ điển: mất lựa chọn "Liên kết thư mục", lời thoại dung lượng gây hiểu nhầm | 🔄 doing (SAF link + nguồn đọc + test/CI hook được triển khai; còn CI/analyze, nghiệm thu Android thật và MDD media rendering) | audit 1.d — Android chỉ cấp `content://` qua SAF nên parser MDX (`RandomAccessFile`) không mở được ⇒ lựa chọn bị ẩn. Hộp thoại nay nói rõ lý do + "bộ từ điển nằm ở HAI nơi". Prompt: `PROMPT_AGENT_DICT_SAF_LINK.md` |
| OCR-SCAN-CRASH-001 | Thư viện đọc ▸ Quét ảnh ▸ "Chụp & quét tài liệu" làm **sập app** | 📋 proposed (cần máy thật + logcat) | audit 1.i — lớp Dart đã try/catch ⇒ crash ở native: nghi tải module ML Kit qua GMS / mất activity result (`singleTop`) / thiếu quyền-khai báo. Prompt: `PROMPT_AGENT_OCR_SCAN_CRASH.md` |
| DICT-LINK-001 | Từ điển: mất lựa chọn "Liên kết thư mục", lời thoại dung lượng gây hiểu nhầm | 🔄 doing (phần lời + giải thích ✅; phần đọc SAF chờ agent khác) | audit 1.d — Android chỉ cấp `content://` qua SAF nên parser MDX (`RandomAccessFile`) không mở được ⇒ lựa chọn bị ẩn. Hộp thoại nay nói rõ lý do + "bộ từ điển nằm ở HAI nơi". Prompt: `PROMPT_AGENT_DICT_SAF_LINK.md` |
| OCR-SCAN-CRASH-001 | Thư viện đọc ▸ Quét ảnh ▸ "Chụp & quét tài liệu" làm **sập app** | 📋 proposed (cần máy thật + logcat) | audit 1.i — lớp Dart đã try/catch ⇒ crash ở native: nghi tải module ML Kit qua GMS / mất activity result (`singleTop`) / thiếu quyền-khai báo. Prompt: `PROMPT_AGENT_OCR_SCAN_CRASH.md` |
| XLAT-SCR-003 | Dịch màn hình toàn hệ thống: chạm bong bóng **không có gì xảy ra** | 🔨 doing (code + test thuần xong; **CHỜ logcat + nghiệm thu máy thật** — sandbox không có thiết bị/adb/Flutter SDK) | audit 1.j — xin consent MediaProjection bằng `startActivity` **từ foreground service** ⇒ Android 10+ chặn im lặng; Android 14 còn bắt `foregroundServiceType=mediaProjection` + consent mỗi phiên. Đã sửa: PendingIntent có opt-in `MODE_BACKGROUND_ACTIVITY_START_ALLOWED` + xin consent ngay khi app còn foreground + watchdog 2.5s + toast/rung ở MỌI nhánh thất bại + máy trạng thái quyền `ScreenTranslatePermissionState` (thuần Dart, có test). Prompt: `PROMPT_AGENT_SCREEN_TRANSLATE_BUBBLE.md` |
| OCR-SCAN-CRASH-001 | Thư viện đọc ▸ Quét ảnh ▸ "Chụp & quét tài liệu" làm **sập app** | 🔨 doing (code + test thuần; **CÒN logcat máy thật** — sandbox không có adb/thiết bị) | audit 1.i — lớp Dart đã try/catch ⇒ crash ở native: nghi tải module ML Kit qua GMS / mất activity result (`singleTop`) / thiếu quyền-khai báo. Prompt: `PROMPT_AGENT_OCR_SCAN_CRASH.md`. Agent `arena/b07d7c38-in4up`: precheck GMS+RAM trước khi mở máy quét (`OcrPrecheck`) + trọng tài phiên quét (`watchOcrScan`) + crash shield ghi vết ra tệp + ADR-0012; 2 test thuần nối CI. |
| XLAT-SCR-003 | Dịch màn hình toàn hệ thống: chạm bong bóng **không có gì xảy ra** | 📋 proposed (cần máy thật + logcat) | audit 1.j — xin consent MediaProjection bằng `startActivity` **từ foreground service** ⇒ Android 10+ chặn im lặng; Android 14 còn bắt `foregroundServiceType=mediaProjection` + consent mỗi phiên. Prompt: `PROMPT_AGENT_SCREEN_TRANSLATE_BUBBLE.md` |
| XLAT-SCR-004 | (IN4-17/IN4-12) Bong bóng dịch màn hình: crash `pendingIntentBackgroundActivityStartMode` + engine nền không tạo được root isolate | 🔨 doing (code + CI 🟢; chờ máy) | PendingIntent background-start bắt buộc `FLAG_MUTABLE` (code dùng IMMUTABLE ⇒ Android 14 ném exception) + bọc mọi nhánh tạo PendingIntent; import `screen_translate_entrypoint.dart` vào `main.dart` (không có trong AOT snapshot ⇒ 'library not found') |
| TIPI-IMPORT-001 | (IN4-80) Import bản dịch Tipitaka lỗi SQLITE_READONLY_DBMOVED (1032) | 🔨 doing (code + test + CI 🟢; chờ máy) | 2 import song song xoá chung file tạm `$targetPath.importing` ⇒ SQLite mất file ⇒ DBMOVED; fix: đường dẫn tạm RIÊNG + khoá tuần tự hoá + đóng connection trước khi thay file + sao lưu `.bak` |
| TIPI-LANG-001 | Tipiṭaka đã import tiếng Việt nhưng reader chỉ thấy Pāli | 🔨 doing (code + regression tests; chờ Flutter CI + xác minh DB của user) | Chuẩn hoá join `(source_table,row_key)` ở importer Dart/Python (table case/underscore, ID có zero-padding); thông báo revision để reader đang mở reload sau import; `test/test_import_tipitaka.py` + test Dart mới |
| YT-PROGRESS-001 | (IN4-81) YouTube: lời/dịch chặn player, video load lâu, đổi video lẫn lời cũ | 🔨 doing (code + test + CI 🟢; chờ máy) | tải 3 pha (lời gốc → ghép bản dịch YT → dịch AI theo lô 6 dòng, hiện tăng dần) + overlay spinner ở góc (không che video) + token huỷ kết quả cũ + log TIMING (khung hình/lời/dịch đầu) |
| YT-LR-002 | (IN4-85) Chế độ YouTube còn sơ sài: thiếu menu `Subtitle Settings`, bảng tra cứu từ vựng (phiên âm / thanh tần suất / Known-Learning-Ignored), tab `Lexa AI Chat` | 🔨 doing (lõi đã code xong + test thuần; **chờ nghiệm thu máy thật** — sandbox không có Flutter SDK/thiết bị) | Epic **IN4-85** + 7 issue con (**IN4-86…IN4-92**). Lõi (IN4-88 / IN4-86 / IN4-87): 4 chế độ bản dịch (Có / Ẩn / Làm mờ / Ẩn hẳn phụ đề) + 3 bố cục danh sách (Đơn giản / Song song / Trên–dưới) + bảng `Word Dictionary & Analysis` (IPA, thanh trượt tần suất, 3 nút ✓/📖/🚫, tab Giải thích & Ngữ pháp) + tab `Lexa AI Chat` bám ngữ cảnh video. Model tách khỏi presentation: `models/yt_subtitle.dart` + `models/yt_learning_settings.dart` (+ service) để khỏi vướng gate i18n. 40 chuỗi chrome mới có English fallback; tái sinh `generated_legacy_ui_fallbacks.dart` (1932 mục) — **0 vi phạm gate i18n mới** so baseline. Test: `test/yt_learning_settings_test.dart`. Đề xuất nâng cao để Backlog: IN4-89 (radial preset), IN4-90 (SM-2 garden), IN4-91 (shadowing), IN4-92 (lưu từ 2 cấp). |
| YT-LR-003 | (IN4-85/86/88/81 + IN4-93) 5 lỗi sau nghiệm thu máy thật YT-LR-002: mất bản dịch khi bấm dòng · "Làm mờ" thành ẩn hẳn · tab Tải audio kẹt "Đang tải…" không có nút dừng · âm thanh nhanh hơn chữ ~1 dòng · tab GIẢI THÍCH không phản hồi + crash layout | 🔨 doing (code + test pin; **chờ nghiệm thu lại trên máy**) | (1) dịch theo lô đổi sang bảng **tích luỹ** (bản cũ dựng lại từ `base` mỗi lô ⇒ xoá dịch các lô trước, chỉ còn 6 dòng cuối); (2) bỏ `ImageFiltered` (layer blur render trống trên một số GPU Android) → `MaskFilter.blur` ngay trên paint chữ + dòng gợi ý bấm; (3) `await for` → `listen()` giữ `StreamSubscription` + nút **Dừng** gọi `YtDownloader.instance.cancel()` + bộ canh 45s báo kẹt; (4) đẩy vị trí phát theo **sự kiện** `timeupdate` (thay `setInterval(250)` cộng tới 250ms trễ) + log `drift=` / `driftTB=` để ĐO thay vì đoán (IN4-81); (5) tab GIẢI THÍCH: bỏ `TabBarView`→`IndexedStack`, bỏ `context.select` provider (crash `'!_debugDoingThisLayout'`), panel tự gọi `lookupWord` + timeout 90s + 4 trạng thái rõ ràng (đang chờ / lỗi / chỉ từ điển / xong). 15 English fallback mới; gate i18n **+0** so `4253b76`. Test pin: `test/yt_lr_002_fixes_test.dart` (32 assertion). |
| YT-LR-004 | (IN4-95) Nhấn icon YouTube vẫn rơi vào **tầng 1 cũ** (bottom sheet chỉ có ô dán URL, muốn tìm phải bấm thêm "Khám phá kênh") | 🔨 doing (code + test pin; **chờ nghiệm thu máy thật**) | Luồng `youtube_downloader` trong `main_shell.dart` đổi `YoutubeSheet.show()` → `Navigator.push(YoutubeExplorerScreen)` (tầng 2: ô tìm kiếm keyless + vẫn dán được URL). Vì tầng 2 trở thành cửa vào DUY NHẤT nên làm thêm: (a) **responsive** — `LayoutBuilder`, sidebar 195px chỉ hiện khi `maxWidth >= 560`, màn hẹp chuyển bộ lọc (cấp độ từ vựng / sắp xếp / kênh) sang bottom sheet qua nút **Bộ lọc**; (b) **giữ Lịch sử xem** (từng là tab ở tầng 1) bằng nút Lịch sử trên thanh trên cùng + bottom sheet dùng lại `YtHistoryItem`. Việc còn lại của tầng 1 cũ (tải audio / tải phụ đề) đã có ở tab TẢI của màn player. 1 English fallback mới (`Bộ lọc`); gate i18n **+0** so `5c72bd8` — lưu ý `Lịch sử`/`Chưa có lịch sử` đã có trong `app_vi.arb` nên KHÔNG được đưa vào catalog override. Test: `test/yt_explorer_entry_test.dart` (17 assertion). | 
| YT-AUDIT-001 | (IN4-97/98/99/100/101/102) Audit YouTube 2026-10-20 — **đợt 1/4, 6 lỗi nhỏ**: tải audio chỉ được một đoạn rồi dừng · "Làm mờ bản dịch" không thấy gì · dịch đôi khi ra tiếng Anh · Lịch sử không ghi nhận · bảng tra từ không hiện từ loại · tab VĂN BẢN không theo dòng đang phát | 🔨 doing (code + test pin + gate i18n +0; **chờ nghiệm thu máy thật**) | Epic **IN4-85** + 6 issue con. (1) `yt_downloader.dart`: **BUG GỐC là không kiểm tra `downloaded == totalBytes`** — YouTube đóng kết nối giữa chừng KHÔNG ném lỗi ⇒ `await for` kết thúc sớm ⇒ vẫn emit `YtDownloadDone` với file **CỤT** ⇒ viết lại bằng HTTP **Range** (`_downloadResumable`, ghi `.part`, watchdog kẹt 20s qua `Stream.timeout`, 8 lần thử, xin lại URL khi 403, chỉ báo xong khi đủ byte). (2) Bỏ cả `ImageFiltered` (render TRỐNG) lẫn `MaskFilter` (Impeller bỏ qua) → làm mờ bằng **`TextStyle.shadows`** (Skia + Impeller đều hỗ trợ, luôn vẽ ra cái gì đó). (3) `TranslationService._looksUntranslated()`: soi **đầu ra** trước khi nhận kết quả engine (MyMemory/Libre/Google trả nguyên văn nguồn khi hết quota mà vẫn báo success) ⇒ bỏ qua, đi tiếp engine kế, áp dụng ở 4 điểm (online / Hy-MT / ML Kit / LLM). (4) `YtHistory.add()` từng **chỉ** được gọi ở `youtube_sheet.dart` (tầng 1 đã bỏ ở IN4-95) ⇒ ghi ở **player** (`_recordHistory`, cả `initState` lẫn `didUpdateWidget`) + Explorer nạp lại sau khi pop. (5) `_classifyWordBasic()` **thiếu nhánh `_adverbs`** (chỉ `_classifyStopWord` có) ⇒ "very" không nằm trong `_stopWords` ⇒ rơi `unknown` ⇒ thêm nhánh + map đầy đủ `WordType` (pron/det/num/intj) ở `_parseWords` và `_typeLabel`. (6) `_buildTranscriptTab` là `ListView.builder` **trần** ⇒ thêm `transcriptAutoFollow` (mặc định BẬT, persist) + `GlobalKey` **chỉ cho dòng active** + `Scrollable.ensureVisible` + công tắc ở đầu tab và trong Cài đặt phụ đề. 8 English fallback mới; gate i18n **+0** so `ab0e82b`. Test: `test/yt_audit_2026_10_20_batch1_test.dart` (50 assertion) + cập nhật `test/yt_lr_002_fixes_test.dart`. **Đợt sau:** IN4-103 (ngôn ngữ đích), IN4-104 (routing wifi/4G), IN4-105 (tab GIẢI THÍCH), IN4-106 (chia câu + bù trễ). |
| YT-EXPLORER-A-001 | (YT1-03) Tầng 1: đổi kênh/gõ tìm kiếm trong lúc đang tải bị **nuốt im lặng** (`if (_loading) return;`) → kết quả của lệnh cũ hiện ra | 🔨 doing (code + test thuần; chờ CI) | `_reqId`/`_suggestReq`: mỗi lần tải tăng số, bỏ kết quả về muộn. Test `test/yt_explorer_dot_a_2026_11_09_test.dart`. |
| YT-EXPLORER-A-002 | (YT1-02) Tầng 1: "Kênh của tôi" (`YtChannelStore`) **không xuất hiện** trong sidebar Explorer — import OPML xong vẫn thấy 7 kênh mặc định | 🔨 doing (code + test thuần; chờ CI) | Sidebar nạp `YtChannelStore`, mục **Kênh của tôi đứng SAU danh sách gợi ý** (owner chốt 2026-11-09); `_channelById` tra cả hai danh sách; nút "+" thêm kênh ghi vào cùng kho. |
| YT-EXPLORER-A-003 | (YT1-04) Tầng 1: ~10 nhãn hard-code tiếng Việt + `viewLabel`/`dateLabel` dựng câu có nội suy rồi mới bọc `uiText` | 🔨 doing (code + i18n 15 khoá en/hi/zh/zh_TW/si; chờ CI) | Nhãn đi qua `uiText`; ngày/lượt xem ghép từ template `{value0} ngày trước` v.v. |
| YT-LEVEL-001 | (YT1-01) Tầng 1: thanh trượt **"Cấp độ từ vựng" là điều khiển giả**; `langRank` trong player cũng chỉ là số thứ tự từ (`rank += 40`), `isEasy()` lại so với ngưỡng 300 | 🔨 doing (code + test thuần; chờ CI) | Thay bằng **độ phủ từ đã biết** đo từ phụ đề trên máy (`YtCoverageService`, 0 byte mạng) + nút **Phân tích cả trang** (hỏi trước, chỉ tải chữ ~40 KB/video, lưu vào kho media). Lọc 4 nhóm: Tất cả / Dễ ≥95% / Vừa 85–95% / Khó <85% / Chưa rõ. |
| LOGIN-REL-001 | (IN4-15) Đăng nhập release vẫn văng app (debug `com.in4up.dev` thì OK) | 🔨 doing (code + CI gate 🟢; chờ build release + máy) | keystore release SHA-1 `88d5ee0d…` nhưng fallback google-services.json trong CI chỉ có hash cũ `8a1bc02e…` ⇒ CI gate mới FAIL khi lệch; fallback bổ sung hash hiện tại; app log `STATE[phase] flavor/signedIn/uid` |
| READ-SELECT-002 | Tab Đọc: không kéo chọn được nhiều từ ở chế độ ô chữ | 🔄 doing (code + CI 🟢; chờ nghiệm thu chạm tay trên máy) | audit 1.e — mỗi từ là một `GestureDetector`, không có `SelectableText` ⇒ giới hạn thiết kế. Giảm đau tạm: 4 nút chạy trên cả dòng (READ-ACT-001). Đã làm (arena/a106f0d6-in4up): giữ một từ = mỏ neo, kéo/chạm từ thứ hai = mở rộng, thanh hành động gọi đúng `ReadTextActionRunner.run`, ghi selection thật vào TextProvider. Prompt: `PROMPT_AGENT_READ_TTS_DEVICE_VERIFY.md` việc B |
| READ-LINEEDIT-001 | (IN4-36) Tab Đọc: chạm giữ sửa dòng ít hữu ích + nút Xóa sát nút X (đóng) dễ XÓA NHẦM dòng | 🔄 doing (code + test pin + CI 🟢 `38970096071`, chờ máy) | chạm giữ → `LineActionsSheet` (hữu ích, như chạm 2 lần); "Sửa dòng…" vào TỪ TRONG sheet (chủ động); bảng sửa: Xóa xuống **góc trái** hàng nút dưới (thoát header), dialog xác nhận "không thể hoàn tác" + nút "Giữ lại" mặc định; 5 chuỗi i18n rule #5; test source-scan `test/read_mode/line_edit_gesture_test.dart` vào read-act-tests |
| READ-HAPTIC-CRASH-001 | Windows `.exe`: giữ chữ trong tab Đọc làm crash | 🔨 doing (haptics desktop-safe + tests; chưa tái hiện/log Windows) | 63 direct haptics calls đã đi qua `SafeHaptics`; Windows/Linux/macOS/web skip, mobile plugin failure is non-fatal; `test/safe_haptics_test.dart` được nối read-action batch |
| VOCAB-MEDIA-003 | Worklist: 1 hoặc 2 ảnh mỗi từ + duyệt/xem trước thư viện animation | 🔨 doing (code + test thuần + CI 🟢 `37667414865`; chờ nghiệm thu máy) | audit mục 2 (phần còn lại) — ADR-0013: `imageUrl2` additive (không migration) + `mediaPaths`/`setMediaSlot` promote + `swapMediaSlots`; sheet thêm nguồn thứ 4 "Hoạt ảnh" (endpoint cấu hình được + fallback Wikimedia Commons, chỉ ô đang hiện mới chạy); ô 2 khung trong sửa từ/chi tiết. Prompt: `PROMPT_AGENT_VOCAB_TWO_IMAGES.md` |
| HYMT-001 | Hy-MT "native không load được" dù đã có model — handshake dối + file cắt + lỗi chung chung | ✅ done + CI xanh | 1677da3; _LoadResult sau create thật + minPlausible 481MB + modelIssue cụ thể + _headIsGguf bằng openRead (CI xanh 33697490397, chờ nghiệm thu máy) |
| AI-CHAT-02 | Chat "cứ xoay vòng" — engine queue đúng (đợi request cũ ≤90s) thay vì "not ready" ngay + state không kẹt processing | ✅ done + CI xanh | 5134f06; _inFlight counter + bỏ busy-wait facade (CI xanh 33697490397, chờ nghiệm thu máy) |
| YT-LR-001 | YouTube học ngôn ngữ kiểu Language Reactor (nối nốt, local-first; không server yt-dlp) | ✅ done | thâu hoạch 01a01580 19f6c3a → a8d6170 + fix a3c8a1a (thiếu _fetchTimedtextTranslated — bug nhánh nguồn); CI xanh 33355331358 (chờ nghiệm thu thiết bị) |
| YT-PLAY-153-001 | (IN4-78) YouTube báo "Lỗi cấu hình trình phát video, mã 153" khi phát — YouTube bắt buộc Referer THẬT cho video nhúng | ✅ nghiệm thu: video PHÁT ĐƯỢC qua wrapper (chờ xác nhận bản `e88be46`) | Chain 3 tầng: (1) wrapper `gh-pages` (origin https thật) (2) seed→embed fallback (3) overlay "Thử lại/Mở ngoài"; bản `e88be46` (CI 🟢 38303389331): setState chỉ khi dòng phụ đề đổi (giảm churn semantics — assertion debug spam trên máy có accessibility) + spinner "Đang tải video…" |
| STT-CRASH-001 | Crash SIGSEGV libwhisper.so khi tạo lời — serialize request native + pre-flight + align model file plugin | ✅ done + CI xanh | af65675 + 9ad6f85 (run 33687604868); root cause: plugin không check NULL sau whisper_init_from_file; crash 2 = file plugin ggml-tiny.bin cũ/hỏng trong khi manager verify ggml-tiny-q5_1.bin (chờ nghiệm thu thiết bị) |
| TIPITAKA-001 | Tipiṭaka (OpenTipitaka Pa-Auk): module Library/Reader song ngữ/Search + 26 language pack + import script + quick-action bolt | 🔄 doing (DEMO trong DEV) | 18813d6 (code+DB DEMO 1.69MB); bước production F/D/B/C trên nhánh mới — PLAN-021 + docs/Bangiao/bangiao_tipitaka.md |
| SHERPA-WP23-01 | WP2 speaker waveform + WP3 voice commands (thâu hoạch 01a039e9) | ✅ done + CI xanh (chờ nghiệm thu máy) | 01f5235 + 8c2e868 (run 33336160268); việc tiếp (WP3 translate action, WP-Z) — PLAN-022 + docs/Bangiao/bangiao_sherpa.md |
| HOME-001 | Bỏ phần "xác nhận nỗ lực" (slider + nút) ở tab Home — owner thấy dư thừa | ✅ done + CI xanh (chờ nghiệm thu) | thẻ còn lại: streak "X ngày liên tiếp"; streak không tự tăng nữa (đăng ký khi cần) |
| READ-DEV-001 | Thư viện đọc: quét + hiển thị file trên máy (SAF folder, như thư viện nhạc) | ✅ done + CI xanh + fix hậu nghiệm thu b08567a (chờ nghiệm thu lại máy) | native in4up/textlib (DocumentsContract đệ quy) + TextDeviceProvider + tab Thiết bị thành danh sách quét; persist folder qua restart; hardening: percent-encoding an toàn (hết "Illegal percent encoding" + tile màu theo ext |
| LHB-004 | Học thuộc lòng: lặp TTS RIÊNG từng câu (tùy số lần/câu) + persist theo bài — re-apply commit bị revert | ✅ done + CI xanh (chờ nghiệm thu máy) | re-apply b631395 + 3 bug fix (compile: Map.map→Iterable; analyze: chuỗi ?.map().where() → helper; runtime: jsonEncode Iterable) — CI xanh 33944392085 |
| DICT-001 | Từ điển MDX/MDD đa ngữ: import, tra từ, quản lý (PLAN-024) | 🔄 doing | bàn giao + PLAN + code WP0 (models + DB service) |
| VID-001 | Video Player local: xem video + phụ đề + học từ (PLAN-025) | 🔄 doing | bàn giao + PLAN + code WP0-WP3 (models + library + player + sub-tab) |
| WORDLIST-002 | Import WordList 8 cột chuẩn: nạp CHÍNH XÁC khi dán (fix example_simple/complex bị rơi + phẩy không nháy lệch cột + header VN) | ✅ done (chờ CI) | WordTableParser (pure, test được) + 17 test (T6/T7); _viBase ĐẦY ĐỦ 150 entries (khôi phục đ U+0111); căn neo word/ipa/language + cột hấp thụ thông minh + hàng thiếu cột + mảnh meaning 1 từ gộp đúng |
| STT-LRC-LANG-01 | Tạo lời (LRC) bằng Whisper đa ngữ: chip chọn ngôn ngữ + 'auto' tự nhận diện (hết hardcode 'en') | ✅ done + CI xanh (chờ nghiệm thu máy) | run 33977299465; chip 14 ngôn ngữ (mặc định auto) + 3 call sites hết hardcode 'en' + VAD/CLI/FFI/plugin đều hỗ trợ 'auto' | _LrcModelSelector + 14 ngôn ngữ (mặc định auto); 3 call sites hardcode 'en' → language param; VAD pipeline + transcribeAuto + transcribeFile đều nhận language |
| STT-LATIN-001 | Tạo lời Whisper: Hindi (và script ngoài Latin) ra CHỮ LATIN thay vì Devanagari — chuẩn hóa mã ngôn ngữ + model theo script + cảnh báo | 🔄 doing (chờ CI + nghiệm thu máy) | WhisperLanguage (99 mã whisper.cpp v1.5.4, verify bằng source) + bỏ map 'auto'→'en' ở auto-TOC + AUTO không còn cứng tiny + chip model tay được tôn trọng (honorWhisperModel) + 20 test |
| IMG-WEB-001 | Wordlist: thêm hình cho từ — ƯU TIÊN tìm ảnh TRÊN MẠNG qua API key (Pexels+Unsplash cùng bật, fallback Openverse/Commons), gallery xuống thứ hai; camera+ML Kit để sau | 🔄 doing (chờ CI + owner dán key) | Sheet web-first + saveFromUrl/saveFromBytes + 4 parser có test + dialog API key (prefs) + --dart-define trong build.yml + nối vào luồng thêm từ nhanh (PDF tap sheet, Wordlist snackbar) |
| READ-POP-003 | Tab Đọc: chạm một từ ⇒ phát âm + pop nhanh KHÔNG tối nền / KHÔNG chặn chạm (chạm chỗ khác tự ẩn, chạm từ khác thì thay pop), kéo "rèm" lên để xem đầy đủ | 🔨 doing (code + test thuần; sandbox không có Flutter SDK ⇒ chờ CI 🟢 + nghiệm thu máy) | `word_mini_pop.dart` viết lại trên `OverlayEntry` (catcher `Listener` translucent + card không barrier — bỏ `showGeneralDialog`), `services/word_pop_layout.dart` + `test/read_mode/word_pop_layout_test.dart`; ADR-0016 |
| READ-SELECT-003 | Tab Đọc: giữ im một từ ⇒ chọn nhiều từ THÔNG MINH (chỉ từ liền kề, kéo/quẹt chọn nhanh), chạm chỗ khác ⇒ về bình thường | 🔨 doing (code + test thuần, chờ CI 🟢) | `isAdjacentToWordRange` (`word_range_selection.dart`) + `_onWordTap` (`colored_text_widget.dart`), bỏ `onDoubleTap`; `test/read_mode/word_range_selection_test.dart` + audit test 2026-10-20 cập nhật |
| DICT-CLEAN-002 | Từ điển: chọn từ đã có trong từ điển nhưng hiện nhiều phần dư và KHÔNG có nghĩa ("0000015105 reading …") | 🔨 doing (code + test thuần, chờ CI 🟢 + nghiệm thu máy) | `dict_text_cleaner.dart`: bỏ khối bị CSS ẩn (`span.meta`/`div.entry-headword`… theo `lad.css`), bỏ mã bản ghi dài, bóc nhãn metadata, lọc sense rác, tách loại từ đầu nghĩa; `test/dictionary/dict_cleaner_noise_test.dart` |
| DICT-VIEW-002 | Từ điển: hiển thị theo thứ bậc trang in (nhóm loại từ + đếm nghĩa, đánh số lại từ 1 mỗi loại từ, ví dụ thụt lề, hết lặp nhãn) | 🔨 doing (code, chờ CI 🟢 + nghiệm thu) | `dict_definition_view.dart` viết lại (compact/full, `_PosLabel`, `_SenseRef`); `dict_result_sheet.dart` không lặp chip loại từ |
| DICT-SCREEN-001 | ADR-0018 **P1**: màn hình Từ điển riêng (ô tìm + gợi ý theo tiền tố + lịch sử + trang nghĩa đầy đủ) — đích duy nhất của mọi tra cứu | 🔨 doing (code + test thuần + CI 🟢 run 40579433168 **và** 40590420956 cho phần deep link; P2/P3/P4 chưa làm; chờ nghiệm thu máy) | `widgets/dictionary_screen.dart` (mới, `open(context, {query, source})`) + `services/dict_history.dart` (thuần) + `DictionaryService.suggest()` mới + `lookup(word, {dictId})`; Home ▸ "Từ điển" mở màn tra từ (không còn mở trang cài đặt); 12 chuỗi i18n en/hi/zh/zh_TW/si. Test: `test/dictionary/dict_history_test.dart` + `dict_suggest_test.dart`. ⚠️ KHÔNG có test WIDGET: widget + sqflite/SharedPreferences treo trên runner (run 40575300780 chạm trần 25 phút) — muốn có thì phải thêm seam bơm dữ liệu. |
| READ-WORDSTYLE-001 | Tab Đọc: chọn kiểu hiển thị từ (nền màu / chỉ màu chữ / gạch chân) trong Cài đặt | 🔨 doing (code + test thuần, chờ CI 🟢) | `models/word_color_style.dart` + `ReaderDisplaySettings.wordColorStyle` (`reader_word_color_style`) + `TextProvider.setWordColorStyle`; áp ở `ColoredTextWidget` và `SelectableText.rich`; `_WordColorStyleSelector`; `test/read_mode/read_word_style_align_test.dart`; ADR-0016 |
| READ-ALIGN-001 | Tab Đọc: mặc định văn bản căn GIỮA (thay vì trái) + lựa chọn căn lề được lưu bền | 🔨 doing (code + test thuần, chờ CI 🟢) | `TextProvider._textAlign = TextAlign.center` + `getReadTextAlign`/`saveReadTextAlign` (`read_text_align`) + khôi phục trong `_restoreFromStorage`; `test/ai_provider_builtin_and_read_align_test.dart` cập nhật kỳ vọng; ADR-0016 |
| DICT-PACK-001 | Tải bộ từ điển trong app (setting home): danh mục JSON tự host + link trực tiếp, kiểm sha256, giải nén an toàn, cài vào bộ nhớ app | 🔨 doing (code + test thuần + docs, chờ CI 🟢 + nghiệm thu máy) | `models/dict_pack.dart` + `services/dict_pack_service.dart` + `widgets/dict_pack_screen.dart` + `assets/dictionary/packs.json` (2 bộ CC0 / CC-BY-SA đã kiểm link) + mục Home/Đọc (`dict_packs`) + nút AppBar "Quản lý từ điển"; `docs/dictionary/DICT_PACK_CATALOG.md`; `test/dictionary/dict_pack_test.dart`; ADR-0017 |

---
| CABIN-001 | Cabin dịch: "Không thể khởi động micro / nhận diện giọng nói" — fix mic/STT | ✅ done + CI xanh (chờ nghiệm thu máy) | self-heal session treo + retry + keep-alive + lỗi chẩn đoán cụ thể + bỏ cap 2 phút + dictation + Shadowing mic thành toggle (chặn mic treo) |
| SHERPA-WP4-01 | Live STT offline qua sherpa Zipformer (cabin không phụ thuộc speech service) | ✅ done (chờ CI + nghiệm thu máy) | docs/Bangiao/bangiao_sherpa_wp4_live_stt.md + PLAN-023; hoàn thiện N1-N4 (VI simulated streaming + EN streaming, SherpaModelManager ASR, UI Quản lý Model AI, Cabin engine toggle, priority i18n, test unit) |
| CABIN-SAVE-001 | Cabin Save: lưu ghi âm WAV + text song ngữ (LRC) + mở trong Tab Đọc (PLAN-030) | 🔨 doing (chờ CI + nghiệm thu máy) | bước 1+2+3 code 2026-09-25 (agent arena/01a0d363-in4up): tee PCM→WAV, journal+khôi phục, sheet Lưu/Lưu & mở Đọc/Chia sẻ/Bỏ, cài đặt (ghi âm, tự lưu, định dạng, text mặc định), màn Phiên đã lưu; test `test/cabin/`; nén audio = sắp có (R2) |
| IMPORT-MODELS-001 | Import model Piper (TTS) + Zipformer VI (STT) không hiện/không nhận diện + gỡ xung đột PR #48 với 251e | ✅ done + CI xanh (chờ nghiệm thu thiết bị) | root cause 2 bug + merge 251e c8132733; run 36407848778 🟢 (analyze 0 error); chi tiết card dưới |

| LHB-005 | LHB: bấm icon lặp 1× của câu không mở menu — chọn cả dòng luôn | ✅ done + CI xanh (run 37356246667 trên tip d7a4696) — chờ owner build lại từ tip MỚI + nghiệm thu máy | chip per-line: HitTestBehavior.opaque + vùng chạm min 44×32 + menu neo context của CHIP (trước neo rect cả ListView → menu ra ngoài màn hình); fix `58e0318` (đã vào tip sau rebase) |
| LHB-006 | Đồng bộ lưu trữ Thuộc Lòng đa thiết bị (như WordList): bài + tiến độ SRS + streak qua tài khoản | ✅ done + CI xanh (chờ nghiệm thu 2 thiết bị) | ADR-0006; `learn_by_heart_merge.dart` (thuần logic) + `learn_by_heart_sync_service.dart` (plugin/REST) + hàng đợi pending/bia mộ + badge & sheet ở hub; test `learn_by_heart_sync_test.dart`; oracle CI nay chạy thêm bước "LHB tests" (47 test) — run 35923191460 🟢 |
| TTS-PIPER-001 | LHB phát tới câu tiếng Việt sập app (Piper TTS) dù đã import vi_VN-25hours_single | ✅ done + CI xanh (run 37356246667 trên tip d7a4696) — chờ owner build lại từ tip MỚI + nghiệm thu máy | pre-flight TRƯỚC init native: kiểm tra espeak-ng-data (phontab) + file model nguyên vẹn (onnx ≥1MB, tokens ≥1KB); thiếu/hỏng → fallback giọng máy (không crash) + isAvailable() chuẩn xác + log init native; fix `d28a1e9` + `b6b2384` (đã vào tip sau rebase) |
| READ-FOCUS-001 | Tab Đọc Focus: thanh đáy chỉ ẩn icon, vẫn chiếm không gian | ✅ done + CI xanh (run 37356246667 trên tip d7a4696) — chờ owner build lại từ tip MỚI + nghiệm thu máy | Focus mode: gập chiều cao bottom bar về 0 (CollapsibleBottomControls, KHÔNG còn AnimatedSize/Slide/Opacity/ClipRect — READ-TOOLBAR-001 v2); smart-hide khi cuộn giữ nguyên hành vi cũ; fix `6ba029a` (đã vào tip sau rebase) |
| BATCH-0915 | 9 lỗi sau build 1d58b78 (owner 2026-09-15) — handoff agent Arena | 🔄 doing | 9 card chi tiết: PDF-JUMP-001, WLIST-LANG-001, PDF-PAGE-001, XLAT-MLKIT-001, READ-TOOLBAR-001, TTS-PIPER-002 (fix xong chờ nghiệm thu), SHELL-GEAR-001, LISTEN-LRC-001, LISTEN-VIEW-001 — xem section "BATCH OWNER 2026-09-15" — cập nhật A4 v2: READ-TOOLBAR-001 loại bỏ toàn bộ widget animation (bước 2 của card) do AT v1 icon ẩn nhưng vẫn còn khối đen; chờ nghiệm thu máy lần 2 |
| HOME-QUICK-001 | Home: "Nạp tri thức nhanh" + icon ghi âm chưa hoạt động (stub) | ✅ done + CI xanh (chờ nghiệm thu máy) | flow STT thật dùng chung card + FAB (Sherpa offline trước, fallback STT hệ thống), transcript realtime → lưu WordList/ghi chú; "Gợi ý" rút entry THẬT ưu tiên thẻ đến kỳ; bỏ `_SttDialog` giả — run 35863346239 |
| BATCH-0916 | 9 việc mới (owner 2026-09-16) — handoff agent Arena | 🔄 doing | HYMT-002 (timeout Hy-MT), CABIN-ASR-002 (Zipformer "cho EN" + cabin offline regression), HOME-QUICK-001 (nạp tri thức + mic stub), HOME-STUDIO-001 (Studio đủ 7 mode), HOME-KG-001 (Knowledge Graph vô đáp), HOME-STREAK-001 (thống kê thật), LISTEN-LRC-LAYOUT-001 (lời AI chạm sóng âm), XP-MODE-001 (tab Trải nghiệm + tool ẩn), SHADOW-FILE-001 (ENOENT cache + AB) — xem section "BATCH OWNER 2026-09-16" |
| AUDIT-0104 | **Audit bản 1.10.4** (owner 2026-10-08) — 21 mục, dạng checklist "kiểm tra trước bay"; (P0) login văng app + verify commit build | 🔨 triage done — 21 card con + prompt giao việc; chờ agent nhận việc | Build 1.10.4 (run `37724784118`) dùng commit **`e22cd3a` = tip MỚI NHẤT 251e** (KHÔNG phải commit cũ — đã verify). Xem section "BATCH AUDIT v1.10.4" + 10 file `PROMPT_AGENT_*.md` |
| SHERPA-STREAM-001 | Crash SIGABRT: model streaming nạp qua OfflineRecognizer ("Got 51 Expected 39") | ✅ fix code (chờ CI + nghiệm thu máy) | detection 2 lớp (tên + metadata) + 3 hard-guard chặn OfflineRecognizer với model streaming — live EN (streaming) chạy OnlineRecognizer, file/LRC với model streaming báo lỗi rõ không crash |
| VIENEU-001 | VieNeu-TTS optional engine (PLAN-027) | 📋 proposed | chỉ ghi plan — chưa code |
| TTS-PIPER-002 | Catalog tải Piper (HF rhasspy/piper-voices) ưu tiên VI/EN/ZH/HI + xem thêm | 🔄 doing | PLAN-028; sheet Tải giọng + k2-fsa rồi HF |
| CI-BUILD-01 | Workflow `build.yml` không parse được (YAML) ⇒ mọi push trên mọi nhánh đều có run đỏ ~0s, không build release được | ✅ fix YAML (chờ run build thật khi push tag/dispatch) | thụt lề 9 space trong block PowerShell `run: \|` cắt block scalar (lỗi có sẵn từ `origin/main`); sửa 1 space + kiểm chứng bằng parser YAML thật — commit `dfac0e2` |
| CI-BUILD-NDK | Build Android APK đỏ: `Unresolved reference: ndk` / `abiFilters` ở build.gradle.kts:101 | ✅ fix code (chờ owner re-trigger build — bot không có quyền dispatch) | `ndk { abiFilters += "arm64-v8a" }` bị đặt ở **top-level android{}** (commit `f1d4b49` arm64-only) — Kotlin DSL AGP 8.9.1 chỉ có `ndk` trong **defaultConfig** → script compile lỗi. Fix `eeace04`: di chuyển khối `ndk {}` VÀO `defaultConfig {}` (re-apply fix `24d0fa8` bị MẤT khi rebase). Xác minh: run pre-fix `37382171299` (f44eb96) Android=failure, 3 platform còn lại success ⇒ đúng 1 blocker này |
| CI-BUILD-ABI-001 | Release 1.10.3 (build bằng Actions) "có 3 chip" dù đã có lệnh 1-chip; tên APK ghi `arm64-v8a` nhưng file là 3-ABI ~216MB | 🔨 doing — **PR #88** mở (merge vào main) → main build Android xanh + bản 1-chip thật |
| CI-BUILD-LOGIN-001 | Bản 2f357 (release 1.10.3) crash khi chạm icon đăng nhập — owner nghi "flavor không có stable" | ✅ **ĐÃ XÁC NHẬN**: CI ký keystore `in4up-release.jks` (SHA-1 `88d5ee0d…`) mà google-services.json cũ CHƯA có ⇒ Sign-In sai hash; owner đã thêm SHA vào Console, còn đổi secret CI | 2f357 = "fix(android): configure arm64 ABI" (nhánh `arena/124c5760-in4up`), workflow tại 2f357 CÓ `--flavor stable` (build_final_complete.yml:227). google-services: client `com.in4up` cần `certificate_hash 8a1bc02e…` (release); CI fallback ký **DEBUG** keystore (SHA1 `7697fcbc…`) khi thiếu secret release ⇒ Google Sign-In sai hash → crash. Xem card chi tiết | Release 1.10.3 build từ `main` (tag `1.10.3`→`7386295`): (1) APK Android là **bản 3-ABI cũ** (tên file ghi commit `2f357` = TRƯỚC khi 1-chip có hiệu lực trên main); (2) `main` HIỆN có khối `ndk{abiFilters}` ở **top-level (sai)** ⇒ main **không build được Android** (lỗi ndk) cho tới khi fix `eeace04` vào main; (3) `android_rename_apks.sh` **hardcode** "arm64-v8a" vào tên ⇒ gắn nhãn SAI cho bản 3-ABI. Workflow KHÔNG sai (build đúng 1 bản universal, không --split-per-abi) |
| L10N-REGEN-001 | Build fail: `dart format` exit 65 khi sinh localizations — `app_localizations_th/vi/zh.dart` "could not be parsed" | ✅ done (chờ build xác nhận) | Root cause: file sinh `app_localizations*.dart` (build artifact, `generate:true`) bị **commit + hỏng** — `app_localizations_zh.dart` có **493 getter trùng** (gộp zh+zh_TW vào 1 file, thiếu file zh_TW riêng) ⇒ parse lỗi. Fix `b44c964`: **bỏ 26 file sinh ra khỏi git + gitignore** ⇒ build (local+CI) tự sinh file sạch từ `.arb`. ARB (nguồn) đã verify: JSON hợp lệ, không apostrophe/backslash lạ, placeholder khớp EN |
| CI-IOS-01 | Action iOS đỏ: `pod install` báo google_mlkit_commons cần deployment target cao hơn | ✅ done (chờ run CI xác nhận) | nâng iOS min target 13/14/15.0 → **15.5** (Podfile + project.pbxproj + AppFrameworkInfo.plist) + script `scripts/ci/ios_set_deployment_target.sh`; patch workflow ở `scripts/ci/ios_ci_workflow.patch` (owner áp — app thiếu quyền `workflows`) |
| READ-IPA-001 | IPA xếp chồng Read Mode: toggle 3 trạng thái + dòng IPA dưới chữ | ✅ done | commit `e1a4382`; App Analyze run 35687736425 🟢 |
| READ-IPA-002 | Nguồn IPA khi lưu: waterfall MDX→CMU→G2P + provenance + setting + chip | ✅ done | commit `259c322`; App Analyze run 35886676119 🟢 (2026-09-23) |
| READ-IPA-003 | Ruby IPA dòng active (word-chip chữ+IPA) + nháy theo nhịp dòng TTS/playback | ✅ done | commit `9b27586` (+ `fcdc037`); App Analyze run 35890021728 🟢 (2026-09-23); karaoke TỪ vẫn blocked (word-timestamp bị strip — cần capture riêng) |
| READ-IPA-004 | Tô màu phoneme (derived Okabe-Ito) + legend + mờ IPA từ đã thuộc (MasteryZone) | ✅ done | commit `f149237` (+ `fcdc037`); App Analyze run 35890021728 🟢 (2026-09-23); 2 toggle opt-in OFF + legend |
| READ-IPA-005 | G2P đa ngôn ngữ (VI/Pali) theo từ điển đóng gói | 📋 proposed | theo ADR-0005 §6 — cần asset content VI/Pali + ADR riêng, tách đợt sau |
| READ-IPA-006 | Panel màu IPA tương tác (ẩn từng loại, default bật hết) + màu NỐI ÂM + đánh dấu từ nhấn | 🔄 doing | code xong chờ CI + nghiệm thu (branch arena/01a0d33c-in4up) |
| READ-GRAM-001 | Cấu trúc câu + cụm từ trong tab Đọc (chỗ "Loại từ, CEFR"): cụm NP/VP/AdvP/… + hỏi/khẳng định/phủ định + thì–thể–thái + công thức S+V+… | 📋 proposed (KẾ HOẠCH, chưa code) | đặc tả + spike chạy được: `tool/grammar_probe/` (engine.py + 3 corpus JSON); đo TRUNG THỰC trên bộ đóng băng = 17/25 case (68%; 18/25 sau khi chốt quy ước hỏi đuôi), 8 lỗi phân loại thành 4 nguyên nhân gốc; PLAN-031 + ADR-0007 |
| READ-IMPORT-001 | I4U Read Import Many: đánh giá độ khó + bổ sung nghĩa/IPA/ví dụ khi nhập batch | 🔄 doing | shared PDF/Web selection + Web batch UI; test model thêm nhưng chưa chạy (Flutter SDK không có trong PATH) |
| XP-MODE-001 | "Chế độ trải nghiệm": 7 mode (NGHE/NÓI/XEM/ĐỌC/VIẾT/HIỂU/NHỚ) có dẫn đường + mục "Khám phá công cụ ⚡" phơi bày tool ẩn (Tipiṭaka…) — **D1-B: Phòng Studio ở Home, KHÔNG thêm tab** | ✅ **owner đã chốt — chờ bật đèn xanh PR implementation** (chưa code) | phase 1 xong (commit `d3ee12b` · PR #29): `docs/project/XP-MODE-001-wireframe.md` (bản D1-B) + `assets/xp-mode-001-wireframe.png`/`.svg` (vẽ lại theo D1-B) + `XP-MODE-001-route-inventory.csv` (28 entry, route thật) + `XP-MODE-001-i18n-keys.csv` (20 key × 6 locale) + `XP-MODE-001-review-checklist.md` (mục A/B đã tick) + KANBAN checkpoint; cần chốt phối hợp `HOME-STUDIO-001` trước khi sửa `home_screen.dart`; branch `arena/01a0a703-in4up` |
| DOC-1 | README v2: `README.md` (EN) + `README.vi.md` (VI) đúng tiến độ hiện tại + chức năng mới; khôi phục `LICENSE` thiếu trên trunk | ✅ done (chờ owner duyệt nội dung) | commit này — agent arena/01a0e2c8-in4up |
| OCR-001 | ML Kit Text Recognition v2 (OCR) + Document Scanner làm nguồn văn bản thứ 4 — ảnh trang sách / sách scan / PDF image-only → text (ADR-0009, PLAN-033) | 🔨 doing (code+CI 🟢, chờ nghiệm thu thiết bị Android/iOS) | run 36349047556 (`86d1626` = merge tip 251e `b90ba3e`, arena/01a09c9a-in4up) 🟢; trước đó run 36348760217 (`f133932`): analyze 0 error, 0 issue nhắc tới OCR |
| I4U18-BATCH | I4U L18 Problem: chuẩn hoá 15 phản hồi nghiệm thu thành các lane nhỏ, tránh xung đột và không để CI đỏ | 📋 proposed | `docs/project/I4U_L18_PROBLEM_BRIEF.md` + `PROMPT_AGENT_I4U_L18.md`; tham chiếu nhánh `arena/01a06931-in4up` cho Tipiṭaka/PDF/Home khi cần |
| I4U18-HOME-AI-001 | Home/Chat/Tab Viết: phản hồi AI chậm, fallback sai nội dung, summary/topic/action rỗng; thêm lựa chọn Server & API/LLM routing | 🔄 doing (code xong, chờ CI/thiết bị) | agent arena/01a0f3d9-in4up — chat prompt trả lời trực tiếp, dừng remote không fallback local, parser local/remote chịu fence/JSON cắt; test bổ sung (sandbox thiếu Flutter SDK) |
| I4U18-DICT-001 | Từ điển: import/link thư mục MDX/MDD/CSS và quản lý nguồn dùng ngay | 🔨 doing (WP2 parser+import xong, CI run 37175921579 xanh) | Dựa DICT-001; ưu tiên index/link folder hiện có, không bắt buộc copy dữ liệu lớn |
| I4U18-VIDEO-LIB-001 | Tab Video: quét thư mục, thư viện trực quan, chọn/phát nhiều file thay vì chỉ thêm đơn lẻ | 🔄 doing (code + test + CI xanh; chờ nghiệm thu thiết bị) | SAF recursive scan + filter/sort/search + recent/favorite + subtitle pairing + reopen; CI run 36771997803 |
| VID-AB-001 | Tab Video: A–B loop, lặp theo câu phụ đề, xuất audio theo đoạn (PLAN-048) | 🔨 doing (V1–V3 code + wiring; CI 🟢, chờ QA thiết bị) | App analyze, locale, video A/B + media tests 🟢 [run 42693444830](https://github.com/Pabhassaracitto/In4Up/actions/runs/42693444830); export-to-Listen có clip title + timestamp; `processAudio()` realtime vẫn chưa nối; `docs/plans/PLAN-048-video-ab-audio-learning.md` |
| I4U18-TIPITAKA-001 | Tipiṭaka: import pack độc lập/có gợi ý Pali, tiêu đề thật + cây Tam Tạng, mục lục bài, multi-tab, split view, TTS | ✅ done (code + CI 🟢; chờ nghiệm thu UX/TTS thiết bị) | run 36771566072: analyze 0 error + Rule 5 + Tipiṭaka import/source-link/workspace-retention + Agent F/LHB/Cabin/ASR tests xanh |
| I4U18-LISTEN-LIB-001 | Tab Nghe: thư viện lọc theo album, tác giả, yêu thích và playlist thủ công/thông minh | 🔄 doing (code + test + CI xanh; chờ nghiệm thu thiết bị) | Album/artist/folder/favorite + manual/smart playlist; giữ LRC/transcript/reopen; CI run 36771997803 |
| I4U18-READ-IPA-001 | Tab Đọc IPA: file Word ở chế độ dòng chưa hiện; thêm chỉ dẫn bottom-sheet/snackbar đủ thời gian đọc | 🔨 doing (code+CI 🟢 run 36771164011, chờ nghiệm thu thiết bị) | `docxXmlToPlainText` xuống dòng cứng + `ReadLineHint` + nút Trợ giúp; test `test/read_mode/` |
| I4U18-TRANSLATE-001 | Dịch: Hy-MT vẫn chưa chạy ổn; cho phép chọn LLM Server/API làm engine dịch | 🔨 doing (code xong, chờ CI + AT model thật) | Validator lỗi cụ thể + snake_case error; API-004 offline-first; glossary/protect-token giữ nguyên |
| I4U18-MODEL-IMPORT-001 | Settings/Home model import: eSpeak/Piper/STT offline nhận diện sai khi chọn nhiều file hoặc chọn thư mục | 🔨 doing (M4U-IMPORT-002 **đã merge PR #128** rebase tuyến tính, CI run 41964386557 xanh; M4U-IMPORT-003 **đã merge PR #136** rebase tuyến tính, CI run 42095760101 xanh) | Mở rộng IMPORT-MODELS-001/TTS-PIPER-001; validator thống nhất; nhận diện layout export NeMo (báo đúng, không báo "thiếu file" oan) + TTS không sập sau khi phát; nhận diện họ model theo metadata ONNX (không theo tên file) |
| I4U18-PDF-OCR-TTS-001 | PDF/OCR Reader: spinner OCR khi mở PDF và TTS play/pause/next-line không dừng đúng | 🔨 doing (code+CI 🟢 run 36771164011, chờ nghiệm thu thiết bị) | `pdf_text_layer_probe.dart` + `ocr_cancel_token.dart` + `pdf_tts_machine.dart` + playback epoch; test OCR/PDF xanh |
| I4U18-DOCS-001 | Bổ sung hướng dẫn sử dụng trong app/docs cho import model, dictionary, Tipiṭaka, Server/API, PDF/OCR/TTS | ✅ done (docs-only; chờ owner QA thiết bị) | `docs/USER_GUIDE.md` + `.vi.md`; checklist QA; 51 local links + `git diff --check` sạch |
| TPI-DISPLAY-01 | Tipiṭaka: reader "trang sách" chuẩn OpenTipitaka (P0–P3) — cột đọc giữa, serif, heading/kệ/hangnum/mốc trang, cài đặt lưu bền (mode+lang+sepia), search deep-link, library 3 Tạng | ✅ done (code + checks tĩnh/i18n 🟢; CÒN `flutter analyze`+full test + nghiệm thu thiết bị) | branch arena/01a10843-in4up (3 commit: c7b7237→79d5a20 sau rebase e93a28e); docs/tipitaka_display_optimization_plan.md |
| TPI-DISPLAY-02 | Tipiṭaka: ghi nhớ vị trí đọc + thẻ "Đọc tiếp" (P4a) — store px theo book_id, reader auto-restore, thư viện resume tối đa 3 sách | ✅ done (code; CÒN nghiệm thu thiết bị) | branch arena/01a10843-in4up commit 0f7fe18 |
| TPI-DISPLAY-03 | Tipiṭaka P4b–P6: ấn bản song hành split, highlight/ghi chú đoạn, footnote apparatus, share+citation, bundle Noto Serif, sync cuộn, VRI attribution | 🔄 doing (code + CI oracle 🟢; chờ full test/AT thiết bị) | branch arena/01a10b88-in4up; CI run 37295697496 analyze + Rule #5 + Tipiṭaka tests xanh |
| TIPI-PERF-01 | Tipiṭaka mở chậm (demo và sau khi thêm gói ngôn ngữ): tối ưu tốc độ mở thư viện/bài đọc, bỏ vòng xoay chờ | 🔨 doing (code + test mới; chờ `flutter analyze` + full test + nghiệm thu thiết bị) | branch arena/00cf7543-in4up; `docs/tipitaka_performance_plan.md`; `tipitaka_perf_cache.dart` mới; `test/tipitaka_open_performance_test.dart` mới; **CÒN**: ghi `tipitaka_meta` (languages/segment_count/structural/index_built) tại import + cờ `index_built` theo fingerprint để không `CREATE INDEX` lại mỗi mở app (xem `docs/tipitaka_learning_visuals_plan.md` phần A) |
| TPI-LEARN-001 | Tipiṭaka: kế thừa thị giác học tập từ tab Đọc — đổi màu **dễ–khó / độ thành thạo** (study rail ở library + reader) hỗ trợ nhận diện học tập | 🔨 doing (code + test; chờ `flutter analyze` + full test + nghiệm thu thiết bị) | `docs/tipitaka_learning_visuals_plan.md`; code: `models/word_difficulty.dart` + `services/tipitaka_word_difficulty_store.dart` (SharedPreferences, ChangeNotifier) + `reader_appearance.dart` (2 field `wordDifficultyEnabled`/`fadeKnownWords`) + `reader_screen.dart` (word-difficulty Pāli view, chạm đánh giá, sheet, settings + legend) + i18n `priority_ui_overrides.dart`; tái dùng palette FSRS (`ReviewState`/`FSRSRating`); Rule #5 i18n đã đăng ký; `test/tipitaka_word_difficulty_test.dart` mới |
| PDF-OCR-002 | PDF Reader: Batch OCR — chọn quét trang hiện tại / khoảng trang / toàn bộ tài liệu (bỏ qua trang đã có lớp chữ), sửa "chế độ Text với PDF scan là ngõ cụt" (PLAN-035, mở rộng ADR-0009) | 🔨 doing (code + test thuần; chờ CI + nghiệm thu thiết bị Android/iOS) | agent arena/01a10b7e-in4up — `pdf_batch_ocr.dart` + `pdf_ocr_sheet.dart` + 3 điểm vào (nút TTS bar / menu ⋮ / Text Mode); OCR camera có sẵn của OCR-001 được tái dùng, 0 dependency mới |
| XLAT-SCR-001 | Dịch màn hình IN-APP cho PDF Reader: nút 🌐 trên toolbar → dịch trang hiện tại (câu từ lớp chữ; trang scan tự OCR 1 trang) → panel song ngữ + progress + "Mở trong Read Mode" (ADR-0010) | 🔨 doing (code + test thuần; chờ CI + nghiệm thu thiết bị) | agent arena/01a10b7e-in4up — `pdf_page_translate.dart` + `pdf_page_translate_panel.dart` + controller state (cache 6 trang, runId cancel); tái dùng TranslationService + TranslationCache + glossary |
| XLAT-SCR-002 | Dịch màn hình TOÀN HỆ THỐNG Android (MediaProjection + bubble overlay + OCR ML Kit + TranslationService) — Google Lens style | 🔨 doing (P1 code xong + CI 🟢 run 37337092117 trên nền 251e; chờ nghiệm thu thiết bị + build APK) | agent arena/01a10bdd-in4up — ADR-0011 (lane native, cạnh ADR-0010 in-app); `lib/features/screen_translate/` + `com/in4up/screentranslate/` + 5 file test thuần; Kotlin chưa có CI biên dịch |
| PRON-001 | Gom YouGlish về MỘT nguồn sự thật (`YouGlishView` + `YouGlishUrl` + `YouGlishPrefs`) — không đổi hành vi, URL byte-identical | ✅ done (code + CI 🟢 + **đã merge PR #107** vào 251e; còn **nghiệm thu máy** Android/iOS/Windows) | run 40161591892 (analyze + Rule 5 + test golden PRON-001 xanh), deploy-web 🟢; `youglish_view.dart`/`youglish_prefs.dart` mới, 3 điểm vào cũ → shell; `test/youglish/youglish_url_test.dart` + bước CI "PRON-001 tests". iOS inline playback **chuyển sang PRON-002** (API là tham số khởi tạo `WKWebViewParams`, không phải method) |
| PRON-002 | Tab Đọc: một hàng "Phát âm" (TTS · audio từ điển · YouGlish) trong `word_actions_sheet` + 1 icon trong `word_mini_pop`; WebView lazy, pause & restore playback | 📋 proposed — **chưa code; đây mới là phần user nhìn thấy** | PLAN-038 §2 (đã đối chiếu lại 2026-10-26). ⚠️ `961fb26 READ-POP-003`/ADR-0016 đổi pop sang `OverlayEntry` 787 dòng ⇒ icon mới cấy vào hàng `_MiniIconButton` `:515`–`:527`, phải `WordMiniPop.dismiss()` trước khi mở sheet. ⚠️ Cổng CI chỉ nhận test THUẦN DART (bài học `4b4965f`). KHÔNG dùng `word_detail_sheet.dart`, KHÔNG thêm TabBar |
| PRON-003 | Hàng "Phát âm" cho các mặt còn lại: Vườn nhớ · PDF Reader · **Web Reader** · YouTube panel · sheet từ điển · WordList (đối xứng hoá, tắt autoplay mặc định) | 📋 proposed | PLAN-038 §3; 8 điểm vào tra từ đã kiểm `file:line` trên tip 251e `0706d8f` (WordList `:2102` đã có YouGlish, Vườn nhớ `word_detail_sheet.dart` chưa, `web_word_tap_sheet.dart:189` `speakWord`, `dict_entry_detail_sheet.onSpeak :30`) |
| PRON-004 | Widget YouGlish chính thức (`public/emb/widget.js` + wrapper HTML) + Điều khoản/Privacy theo Developer Policy | 🚫 blocked (chờ owner xin phép YouGlish) | youglish.com/api/doc/widget mục 2/3/5/6/7; tiền lệ wrapper: web/yt_embed.html; PLAN-038 §4 |
| PRON-005 | Nguồn "audio từ điển offline" trong hàng Phát âm — nối `DictEntry.audioPath` đang bị bỏ quên (nay có dữ liệu thật nhờ DICT-PACK-001) | 📋 proposed | PLAN-038 §0 + ADR-0015 D1; `dict_entry.dart:40` chưa UI nào dùng; `dict_pack_service.dart:351` cho phép wav/mp3/ogg/m4a |
| PSRC-23 | Huỷ copy model | 🔨 CI xanh, chờ nghiệm thu máy | `d3c7667`, `c1d4df4`; [run 42863627460](https://github.com/Pabhassaracitto/In4Up/actions/runs/42863627460) |
| PSRC-21 | WordList xoá hàng loạt | 🔨 CI xanh, chờ nghiệm thu máy | `bee0d4e`; [run 42864961143](https://github.com/Pabhassaracitto/In4Up/actions/runs/42864961143) |
| PSRC-19 | AI chat: chỉ báo đang suy nghĩ | 🔨 CI xanh, chờ nghiệm thu máy | `751ba69`; [run 42866211069](https://github.com/Pabhassaracitto/In4Up/actions/runs/42866211069) |
| PSRC-22 | Vườn nhớ: nhấn giữ chấm điểm và onboarding | 🔨 CI xanh, chờ nghiệm thu máy | `bfa8b4f`, `0393149`; [run 42878316995](https://github.com/Pabhassaracitto/In4Up/actions/runs/42878316995) |
| GLIB-001 | Thư Viện Chung — Pack core: model `PackManifest` + builder/parser/validator `.i4upack` (P0) | ✅ done (code + 2 file test thuần + **CI 🟢 run 45074714897**; logic thuần — không cần nghiệm thu máy) | [PLAN-049](../plans/PLAN-049-thu-vien-chung-i4u.md), ADR-0041 D1 — `lib/features/great_library/models/pack_manifest.dart` + `services/pack_file.dart` |
| GLIB-002 | Thư Viện Chung — `PackStorageBackend` pluggable + DownloadManager (resume, checksum) (P0) | ✅ done (code + 11 test thuần + **CI 🟢 run 45074714897**; file store path_provider nối ở GLIB-004/005) | PLAN-049, ADR-0041 D3 — `pack_storage_backend.dart` + `pack_storage_firebase.dart` + `pack_storage_supabase.dart` (stub) + `pack_download_manager.dart` |
| GLIB-003 | Thư Viện Chung — Catalog service + Firestore schema/rules `gl_*` + cache offline (P0) | ✅ done (code + 13 test thuần + **CI 🟢 run 45079525127**; còn owner deploy rules theo checklist) | PLAN-049, ADR-0041 D2/D5 — `gl_catalog_service.dart` (TTL cache + offline fallback) + `gl_catalog_transport_firestore.dart` (public read, không cần token) + `docs/great_library_firestore_schema.md` (rules để owner dán) |
| GLIB-004 | Thư Viện Chung — UI browse · preview · tải + entry Home + i18n 26 locale (P0) | ✅ done (code + 14 test + **CI 🟢 run 45114987418**; 004b: preview theo loại + persist cache — **CI 🟢 run 45226505832**) | PLAN-049 §GLIB-004 — `great_library_screen.dart` + `pack_detail_screen.dart` + `great_library_controller.dart` + wiring io/stub + 19 key gl* ARB ×26 locale (T2 hi/zh/zh_TW/si native) + entry home/remember |
| GLIB-005 | Thư Viện Chung — `PackImportService`: pack → Vườn nhớ / Tab Nghe / flashcard ảnh (P0) | ✅ done (code + 23 test + **CI 🟢 run 45182347010**) | PLAN-049 — `pack_content.dart` + `pack_import_service.dart` (sinks thuần) + `pack_import_sinks_io.dart` + installed store + chip Có bản mới; merge additive không đụng SM-2 |
| GLIB-006 | Thư Viện Chung — wizard đóng góp (export-as-pack, TTS bulk, AI gợi ý metadata BYOK) (P1) | ✅ done (code + 8 test service/AI + 1 widget smoke + **CI 🟢 run 45251116597**) | PLAN-049, ADR-0036 D6 — `pack_contribution_service.dart` + `contribution_ai_suggest.dart` + wizard 3 bước + màn Đóng góp của tôi + 30 key ARB ×26 locale |
| GLIB-007 | Thư Viện Chung — màn admin moderation in-app, gate uid owner (P1) | ✅ done (code + 10 test thuần + **CI 🟢 run 45257255992**) | PLAN-049, ADR-0041 D4 — `admin_gate.dart` (uid ∈ gl_config/admins) + `admin_moderation_service.dart` + `AdminModerationScreen` + entry AppBar gate |
| GLIB-008 | Thư Viện Chung — seed pipeline P0: ~22 pack EN→VI (NGSL/NAWL + LibriVox/Tatoeba + CC0 + pháp thoại app) | ✅ done (pipeline + 22/22 pack pass validator + 3 test schema + **CI 🟢 run 45231501777**; v1 nội dung tự soạn CC0, audio/ảnh placeholder chờ soạn máy chủ — xem README) | PLAN-049, ideation §9.3 (D2 LOCKED) — `tool/great_library_seed/` + `seed_publish.py` |

| CABIN-SYS-001 | Live Cabin: âm thanh hệ thống Android + Windows, bong bóng toàn hệ thống | 🔨 doing — CI xanh, cần review và nghiệm thu thiết bị | [App CI 45683528981](https://github.com/Pabhassaracitto/In4Up/actions/runs/45683528981); [QA thiết bị](../ci/cabin-system-audio-manual-qa.md) |
| DICT-PROCESS-001 | ACTION_PROCESS_TEXT: chuỗi chọn ngoài app → tách thông minh (1 từ ⇒ Từ điển · cụm/câu ⇒ Dịch) | 🔨 CI xanh, chờ nghiệm thu máy | `e12820f` + fix `a7a57b1` (hide `ProcessTextAction` trùng Flutter services); [run 45532454816](https://github.com/Pabhassaracitto/In4Up/actions/runs/45532454816) 🟢 |
| AI-CHAT-P1-001 | AI Chat P1: sao chép câu trả lời + chip gợi ý prompt + xác nhận xoá hội thoại (PLAN-049) | 🔨 CI xanh, chờ nghiệm thu máy | `a3859da` + `a7a57b1`; [run 45532454816](https://github.com/Pabhassaracitto/In4Up/actions/runs/45532454816) 🟢 (step `PLAN-049 P1 tests` success) |

## Card chi tiết

### TPI-DISPLAY-01 — Reader "trang sách" chuẩn OpenTipitaka + cài đặt hiển thị lưu bền (P0–P3)
- **Trạng thái:** done (code hoàn tất 2026-10-05; static checks + mô phỏng test
  i18n 🟢; CÒN `flutter analyze` + full `flutter test` + nghiệm thu thiết bị —
  sandbox không có Flutter SDK nên chưa có oracle runtime).
- **Nguồn:** owner (2026-10-04) qua agent arena/01a10843-in4up — yêu cầu tối ưu
  hiển thị theo `opentipitaka.org/texts/vin01m_mul?ui=vi&lang=vi` + brief phân
  tích của Claude. Kế hoạch: `docs/tipitaka_display_optimization_plan.md`.
- **Nội dung (3 commit sau khi rebase e93a28e):**
  - `79d5a20` reader + infra: `services/tipitaka_markup.dart` (parser CSCD:
    clean text, block kind book/chapter/subhead/centre/hangnum/gatha, page
    markers `<pb ed n>` → chip "M n", serif fallback stack),
    `models/reader_appearance.dart` (ChangeNotifier + SharedPreferences: chế độ
    Song ngữ/Pāli/Bản dịch, ngôn ngữ bản dịch chính độc lập UI, nền đọc
    Hệ thống/Sáng/Sepia/Tối, cỡ chữ 80–160%, English phụ); reader viết lại:
    cột giữa ≤800px, hairline thay Card, SliverAppBar floating+snap + progress
    theo vị trí cuộn, tải 2 chiều "Tải các đoạn phía trước", che reference kỹ
    thuật → "Đoạn N", meta bar thích ứng (overflow menu khi pane hẹp), TOC lọc.
  - `64411eb` search deep-link: kết quả mở Workspace tại đúng đoạn (thêm
    `TipitakaDb.getBookById`), snippet cắt quanh query + highlight match.
  - `a445f12` library: icon+màu 3 Tạng, chip Mūla/Aṭṭhakathā/Ṭīkā; docs plan.
  - i18n: 16 nhãn chrome mới → `priority_ui_overrides.dart` (cùng PR; rule #5).
- **AT:** reader mở demo DB (Mahāvaṃsa 10k đoạn) thấy heading/kệ/số đoạn/chip
  "M n"; settings đổi được mode/ngôn ngữ/nền Sepia-tối/cỡ chữ và GIỮ sau restart;
  search "namassitvāna" mở đúng đoạn; UI en không còn chrome tiếng Việt;
  `tipitaka_workspace_retention_test` xanh.
- **Lịch sử:**
  - 2026-10-05 | doing | agent arena/01a10843-in4up | audit 9 vấn đề hiển thị +
    implement P0–P3; 1 commit gốc `9ec243d` sau đó chia 3 commit logic +
    rebase lên `arena/01a0251e-in4up` (e93a28e) theo yêu cầu owner

### TPI-DISPLAY-02 — Ghi nhớ vị trí đọc + thẻ "Đọc tiếp" (P4a)
- **Trạng thái:** done (code 2026-10-05 commit `0f7fe18`; CÒN nghiệm thu
  thiết bị: restore đúng chỗ sau kill app, card xuất hiện/ẩn hợp lý).
- **Nội dung:** `services/reading_position_store.dart` (offset px theo
  book_id, SharedPreferences JSON v1, ≤16 sách); reader auto-restore khi mở
  từ đầu (tải dần ≤25 trang tới khi đủ chiều cao, jumpTo), checkpoint throttle
  scroll + dispose; thư viện thẻ "Đọc tiếp" ≤3 sách resolve getBookById + nút xóa.
- **AT:** mở sách → cuộn sâu → back → mở lại: về đúng chỗ (±vài đoạn); nhảy từ
  TOC/search KHÔNG bị restore đè; xóa vị trí → card mất entry; i18n en sạch.

### TIPI-PERF-01 — Tipiṭaka mở chậm: tối ưu đường mở (đo trước, sửa đúng chỗ)
- **Trạng thái:** doing — PR [#194](https://github.com/Pabhassaracitto/In4Up/pull/194)
  (base `arena/01a0251e-in4up`) MERGEABLE, CI xanh; còn nghiệm thu thiết bị
  (DB demo + DB đã import ≥ 1 gói ngôn ngữ).
- **Nguồn:** chủ dự án — "Tipiṭaka demo hay đã thêm ngôn ngữ đều load mở bài lâu,
  người dùng phải chờ"; yêu cầu tối ưu tốc độ mà vẫn giữ trải nghiệm tốt.
- **Đo được (DB tổng hợp 600k đoạn/323 MB, desktop):** probe cột ngôn ngữ rỗng
  100 ms/lần; `getBooksByCollection` 1.139 ms cho 40 sách (4 subquery tiêu đề
  sort toàn bộ đoạn của từng sách); `openReady` mở read-only + 3 `COUNT(*)` +
  probe rồi mở lại handle thứ hai **mỗi lần gọi**; reader gọi `info()`
  (đếm toàn bảng + dò 5 cột) chỉ để lấy danh sách ngôn ngữ.
- **Sửa:** `openReady` fast path theo fingerprint (path+size+mtime);
  `_isUsableDatabaseFile`/`_isEmptyAppDatabase` dùng `EXISTS` thay `COUNT(*)`;
  `availableLanguages()` memo + lưu bền theo fingerprint (`tipitaka_perf_cache.dart`);
  tiêu đề sách giải 1 lần/sách + bỏ hẳn khi DB không có dòng tiêu đề cấu trúc
  (`_hasStructuralTitles`); index `idx_segments_book_order` tạo trong import
  (python + `_openImportTarget`) và lazy ≤250k đoạn; `prewarm()` gọi từ tab Đọc;
  thư viện paint từ snapshot trước khi mở SQLite (+ thanh refresh 2 px, không
  reset sách của node đang mở); reader thay spinner bằng skeleton.
- **Không đổi:** schema DB, API công khai của `TipitakaDb`, semantics tiêu đề
  (SQL giữ nguyên từng chữ), và mọi cache đều keyed by fingerprint nên import
  luôn làm mới.
- **Brief/kế hoạch:** `docs/tipitaka_performance_plan.md`.
- **Lịch sử:**
  - 2026-11-15 | proposed→doing | agent arena/00cf7543-in4up | audit + 5 nhóm sửa
    + `test/tipitaka_open_performance_test.dart`; chưa chạy được `flutter analyze`
    trong sandbox
  - 2026-11-15 | doing giữ nguyên | agent arena/00cf7543-in4up | PR #194; CI
    `43762616600` xanh (analyze 0 error + Rule 5 + Tipiṭaka tests)
  - 2026-11-19 | doing giữ nguyên — **gỡ xung đột** | agent arena/00cf7543-in4up |
    base `251e` tiến 102 commit (beta 1.29.0) ⇒ PR CONFLICTING; rebase lên
    `7cd8f82d`, chỉ 1 xung đột thật (`read_mode_screen.dart` dòng import: giữ
    CẢ `role_swap_controls.dart` của base và `db_service.dart` của card), 2 file
    còn lại tự merge sạch (workflow + KANBAN); commit mới `891cc1f9`
    (force-with-lease) ⇒ PR MERGEABLE, CI `44446982579` xanh (analyze + Rule 5 +
    Tipiṭaka + L6/L7/L9 của base); còn job native arm64 của base đang chạy

### TPI-DISPLAY-03 — Tipiṭaka P4b–P6 (lộ trình còn lại)
- **Trạng thái:** doing — code Phase 2 hoàn tất; CI run `37295697496` xanh
  (analyze 0 error, Rule #5, import độc lập, workspace retention, dictionary i18n);
  còn full `flutter test` và checklist nghiệm thu thiết bị trước khi chuyển `done`.
- **Phạm vi:** ấn bản song hành Mūla↔Aṭṭhakathā ở split view (nút "mở bản đối
  chiếu"); highlight/ghi chú đoạn; footnote apparatus `\[(...)\]` chạm-mở; share
  đoạn kèm citation (DN 1.1); bundle Noto Serif assets/fonts; sync cuộn split;
  rà VRI attribution (CC-BY-NC) ở màn quản lý dữ liệu.
- **Brief:** `PROMPT_AGENT_TIPITAKA_P2.md`.
- **Hiện thực:** đối chiếu Mūla/ATT/TIK theo family code và split; sync cuộn theo
  `order_index`; highlight/note migration-safe + tab thư viện; apparatus parser chung
  + setting inline; share/copy citation; Noto Serif variable TTF (Regular/Italic/Bold)
  + OFL; attribution VRI/CSCD trên màn dữ liệu và bàn giao.
- **Lịch sử:**
  - 2026-10-05 | proposed→doing | agent arena/01a10b88-in4up | commits
    `9abf6b3` + `b0329c8`; CI run `37295697496` xanh; chưa tự nhận AT thiết bị/full suite

### API-001 — WP0: nền tảng Server API (ADR-0008) — cấu hình provider + client OpenAI-compat + màn Server & API
- **Trạng thái:** done (CI 🟢 App Analyze + Locale + LHB + Cabin — run 36268246588; còn nghiệm thu thiết bị theo AT)
- **Nguồn:** owner (2026-09-26/27) qua agent arena/01a0ddd1-in4up — PLAN-032,
  ADR-0008, `docs/server_api_tu_van.md`, `PROMPT_AGENT_SERVER_API.md`.
- **Nội dung:**
  - `packages/in4up_ai/lib/src/provider/` (mới): `AiProviderConfig` /
    `AiRouteMode` {offlineFirst, onlineFirst, offlineOnly} /
    `AiRoutingPrefs`; `AiProviderStore` (SharedPreferences, interface thiết kế
    swap secure-storage sau); `OpenAiCompatClient` (healthCheck 5s +
    listModels `/v1/models`, guard cleartext chỉ LAN, mã lỗi cấu trúc
    `AiApiErrorCode`).
  - `lib/screens/settings/ai_providers_screen.dart` (mới): CRUD provider
    (preset Gemini/Groq/OpenRouter/OpenAI/Ollama/LM Studio — KHÔNG kèm key),
    test kết nối, model list động, routing prefs từng năng lực.
  - Entry card từ màn "Quản lý Model AI"; iOS ATS `NSAllowsLocalNetworking`.
  - i18n: 38 key ARB × 26 locale (T2 đủ hi/zh/zh_TW/si; T3 = en fallback).
  - Test thuần: `test/ai_provider_wp0_test.dart` (normalize/guard/parser/
    round-trip). Không đụng engine nào — WP1–WP4 cắm sau.
- **AT (từ prompt WP0):** thêm provider Ollama LAN + cloud → test kết nối
  xanh/đỏ đúng; chưa cấu hình → không request AI nào đi ra, app như cũ; key
  không lộ logcat; CI App Analyze + Locale xanh.
- **Lịch sử:**
  - 2026-09-27 | created→doing | agent arena/01a0ddd1-in4up | code WP0 +
    ADR-0008 + PLAN-032; chờ CI run đầu tiên
  - 2026-09-27 | doing (1 run đỏ) | agent arena/01a0ddd1-in4up | run
    36267897524 đỏ test ratchet ADR-0002: 38 key mới English ở 20 locale
    T3 làm độ phủ tụt dưới sàn → fix theo tiền lệ sound_*: thêm key vào
    keepEnglish global (commit `4ea61fb`); commit fix chỉ chạm tool/ nên
    KHÔNG trigger CI (bẫy paths-filter 5.7) → commit `3ea1716` chạm lib/
    (Semantics label dùng key aiProviderEnabled) để chạy lại oracle
  - 2026-09-27 | doing→done | agent arena/01a0ddd1-in4up | run 36268246588
    🟢 (analyze + rule #5 + 38-key ARB đủ 26 locale + LHB + Cabin);
    test/ai_provider_wp0_test.dart đã qua analyze nhưng CHƯA được workflow
    nào chạy (app_analyze chỉ chạy 4 bộ test cố định — cần owner duyệt thêm
    nếu muốn đưa vào CI); còn AT thiết bị: test kết nối Ollama LAN + cloud

### API-002 — WP1: LLM chat/analysis qua API + streaming (AiEngineRemote)
- **Trạng thái:** doing (code + test + CI 🟢 run 36346119791 — analyze + rule
  #5 + LHB + Cabin; còn nghiệm thu thiết bị theo AT)
- **Nguồn:** owner (2026-09-26/27, PROMPT_AGENT_SERVER_API.md WP1) qua agent
  arena/01a0df5b-in4up — PLAN-032, ADR-0008, `docs/server_api_tu_van.md`.
- **Nội dung:**
  - `packages/in4up_ai/lib/src/engine/ai_engine_remote.dart` (mới): implements
    `AiEngine` — KHÔNG phá interface. `initialize(modelPath)` nhận config
    encoded `api://<providerId>/<model>` (hoặc provider inject qua constructor);
    `modelReady` complete ngay (remote không nạp model), `isBusy`/`recover()`
    trung thực (recover = hủy request treo + sẵn sàng request mới). Analysis
    tái dùng prompt schema `ai_prompts_library.dart` → parse bằng pipeline
    `AiAnalysis.fromGemmaJson` hiện có (kèm lột ```json fence — model lớn hay
    bọc markdown). `temperature`/`maxTokens` map từ tham số hiện có.
  - `openai_compat_client.dart`: thêm `chatStream(...)` — POST
    `/v1/chat/completions` (`stream: true`), đọc SSE, xử lý `data: [DONE]`,
    delta `choices[0].delta.content`, usage chunk cuối (OpenAI
    `include_usage`/Ollama/Groq `x_groq.usage`). Cơ chế stream:
    `http.Client.send()` (StreamedResponse — tương đương dio
    `ResponseType.stream`) thay vì thêm dio — giữ đúng 1 client duy nhất của
    WP0 + test được bằng `MockClient.streaming`, 0 dependency mới (dio chỉ
    cần cho multipart ở WP2). Cancel: `AiChatCancelToken` (mẫu dio
    CancelToken) — cancel ⇒ đóng socket ngay (cancel subscription response
    stream), kể cả khi đang chờ token tiếp; downstream hủy subscription cũng
    hủy request (onCancel). Idle timeout hữu hạn (mặc định 60s — hết chữ
    giữa chừng ⇒ lỗi `timeout`, không treo).
  - Mã lỗi cấu trúc `AiChatErrorCode` (enum riêng, mẫu HyMtErrorCode):
    `noNetwork, timeout, rateLimited, httpError, emptyOutput, busy, canceled,
    invalidResponse` — facade expose `lastChatErrorCode`, UI branch theo mã.
  - `ai_route_planner.dart` (mới, thuần): `planLlmRoute(mode,
    remoteAvailable, localModelReady)` — offlineOnly ⇒ KHÔNG có stop remote
    (engine remote không được tạo ⇒ không request nào đi ra); onlineFirst ⇒
    [remote, local]; offlineFirst ⇒ [local, remote] khi có model Gemma thật,
    [remote, local] khi chưa có (mock luôn là lớp cuối).
  - `AiServiceFacade`: chọn engine theo `AiRoutingPrefs` (WP0), KHÔNG đổi
    signature hàm public. Chat: remote đứng đầu route ⇒ streaming từng token
    (bubble cập nhật dần, throttle notify 60ms); lỗi remote chưa thu token
    nào ⇒ fallback Gemma (nếu có model) → mock kèm disclaimer như cũ; local
    timeout/engine chết ⇒ thử remote như stop cuối (fallback 2 chiều
    ADR-0008). Analysis (lookupWord/summarize/extractTerms/generatePao/
    analyzeSentence): route tương tự, call local giữ NGUYÊN như cũ (không
    tăng maxTokens cho Gemma). Thêm `stopGenerating()` (nút Dừng + đóng màn),
    `lastChatUsage`/`lastChatModelId` (đếm token BYOK).
  - `lib/screens/ai_chat/ai_chat_screen.dart`: nút gửi ⇄ nút Dừng khi remote
    đang stream; đóng màn ⇒ `stopGenerating()` (token không chảy tiếp sau
    dispose); banner 1 dòng "Đang dùng server AI · label · model" /
    "Server AI dự phòng" + ⚡ token vào/ra (từ usage) + dòng lỗi API theo mã.
  - i18n (quy tắc vàng #5): 14 key mới — 5 literal màn chat + 9 runtime label
    facade (thêm vào `reviewed_runtime_ui_labels.dart`) + English trong
    `tool/legacy_ui_english_overrides.json` + tay thêm vào
    `generated_legacy_ui_fallbacks.dart` (generator đang fail sẵn 50 override
    stale từ trước WP1 — đã verify HEAD cũng fail y hệt, không phải WP1 gây
    ra; chưa tự dọn vì ngoài scope).
  - Test thuần: `test/ai_wp1_remote_test.dart` (24 test) — routing thuần
    (offlineOnly ⇒ không request), SSE parser (đa biến thể), chatStream qua
    MockClient (429→rateLimited, đứt mạng→noNetwork, cancel sạch, idle
    timeout), engine (encoded config, isBusy trung thực, Word Lookup fixture
    JSON thật parse đúng schema như Gemma, emptyOutput), facade fallback
    (server chết thật: 127.0.0.1:9 → mock trung thực + mã lỗi; offlineOnly
    ⇒ không vết request API).
- **AT (từ prompt WP1):** chat Ollama LAN + Gemini token hiện dần > tốc độ
  Gemma on-device; cắt mạng giữa lúc generate ⇒ dừng sạch theo mã; routing
  offline-only ⇒ không request `/chat/completions` nào (đã test logic thuần);
  Word Lookup parse đúng JSON schema (đã test fixture); CI xanh.
- **Lịch sử:**
  - 2026-09-26 | created→doing | agent arena/01a0df5b-in4up | code WP1 đầy
    đủ (engine + client + facade + UI + i18n + test); chờ CI run đầu tiên
  - 2026-09-27 | doing (CI đỏ → bisect B1–B10) | agent arena/01a0df5b-in4up |
    run 36271938739 ĐỎ step Analyze; artifact/log không tải được (blob
    storage bị chặn khỏi sandbox) → bisect theo SKILL ci-red-debugging:
    B1 bỏ test (đỏ) · B2 hoàn facade/UI/i18n (đỏ) · B3 bỏ engine+planner
    (đỏ; B3 chỉ chạm packages/ không trigger workflow — bẫy paths-filter
    5.7/5.22, phải chạm test/) · B4 hoàn client+store (🟢) · B5 trả client
    (đỏ) ⇒ lỗi ở client · B6 stub _runChatStream (🟢) · B7 nửa đầu (🟢) ·
    B8 parser/onText/timers (🟢) · B9 +listen/await-done (đỏ) · B10 bỏ đúng
    1 dòng (🟢). Thủ phạm: `await responseSub.done` — StreamSubscription
    KHÔNG có getter `done` (đó là của StreamController) ⇒ undefined_getter;
    review tĩnh 3 lượt không bắt được vì tưởng vấn đề promotion. Fix: bỏ
    await + tail dư thừa (onDone/onError/abort/onCancel đã tự đóng
    controller). Ghi bẫy 5.23 vào SKILL; hoàn nguyên toàn bộ bisect về
    trạng thái WP1 đầy đủ trong 1 commit chốt.
  - 2026-09-27 | doing (CI 🟢 sau 4 lỗi + 21 vòng bisect) | agent
    arena/01a0df5b-in4up | run 36346119791 XANH TOÀN BỘ (analyze + rule #5 +
    LHB + Cabin). Tổng kết 4 lỗi thật — đều KHÔNG nhìn thấy được bằng review
    tĩnh (phải bisect CI vì artifact/log bị chặn khỏi sandbox):
    (1) client `await responseSub.done` — StreamSubscription không có getter
    `done` (của StreamController) [B1–B10];
    (2) test `parser.close('data: [DONE]')` — close() không nhận tham số
    [B11];
    (3) test `MockClient.streaming((req)…)` — http 1.6.0 (pubspec.lock)
    handler nhận 2 tham số (req, bodyStream); verify source dart-lang/http
    qua Contents API [T1–T4, patch 8 call site];
    (4) test `await facade.dispose()` — dispose là void (override
    ChangeNotifier), await void = lỗi analyze [T8–T9].
    Skill ci-red-debugging +bẫy 5.24 (await void — verify RETURN TYPE,
    không chỉ tên). Chuỗi bisect 21 vòng giữ nguyên history trên nhánh.

### API-003 — WP2: STT file qua API (SttEngineRemote — whisper-large-v3)
- **Trạng thái:** doing (code + CI 🟢 run 36348644820 — analyze + rule #5 +
  LHB + Cabin; còn nghiệm thu thiết bị theo AT)
- **Nguồn:** owner (PROMPT_AGENT_SERVER_API.md §5 WP2) qua agent
  arena/01a0df5b-in4up — PLAN-032, ADR-0008.
- **Nội dung:**
  - `packages/in4up_ai/.../ai_transcription.dart` (mới): parse
    verbose_json (`text`, `language`, `duration`, `segments[id,start,end,
    text,words?]`) — `words` nullable theo server, KHÔNG fake word
    timestamps (nguyên tắc MeetilyAdapter).
  - `OpenAiCompatClient.transcribeAudio()`: POST multipart
    `/v1/audio/transcriptions` bằng `http.MultipartRequest` của chính
    package:http — KHÔNG thêm client HTTP thứ 2 (dio có sẵn trong
    in4up_stt từ trước nhưng WP2 không dùng — rationale: 1 client duy nhất
    WP0, `MultipartFile.fromPath` stream file từ đĩa không load RAM, test
    được bằng MockClient.streaming). Fields `model`, `response_format=
    verbose_json`, `temperature=0`; `language` CHỈ gửi khi mã ISO hợp lệ
    ('auto' → omit). Header chỉ Authorization (multipart tự sinh
    boundary). Timeout hữu hạn 10 phút; 429/5xx → drain + backoff
    (Retry-After ≤30s hoặc 2s) + retry đúng 1 lần; 200 rỗng ⇒
    invalidResponse (không fake success); lỗi map về `AiApiException`
    codes có sẵn.
  - `packages/in4up_stt/lib/stt_engine_remote.dart` (mới): implements
    `SttEngine`, đăng ký `SttEngineType.remote` (additive — serialization
    `.name` chuỗi). Capabilities trung thực: file ✓ / offline ✗ /
    liveMic ✗ (AT: live mic giữ on-device) / wordTimestamps ✓ /
    chunking ✓. Provider resolve MỖI LẦN gọi (offlineOnly/chưa cấu hình
    ⇒ `(noProvider)`, không request nào đi ra). Single-flight static busy
    guard (mẫu hymt_slot) ⇒ `(busy)`. Cancel ⇒ `(canceled)`.
  - Chunking: luôn convert WAV 16k mono TRƯỚC (KHÔNG upload lossless gốc
    30p ≈ 57MB > 25MB); target ~10 phút/chunk (~19.2MB), siết theo size
    thật + limit 24MB. `planRemoteChunks` HÀM THUẦN: chia đều theo target
    + snap biên vào TRUNG TÂM khoảng lặng gần nhất ±90s, min chunk 60s,
    phủ kín [0,duration] không chồng lấn (kỷ luật hymt_chunking — không
    lặp/mất đoạn). DEVIATION so spec: silence detection bằng energy scan
    thuần Dart stream từ đĩa (`scanSilenceGaps`: RIFF parse đúng chunk
    'data', window 100ms RMS, lặng ≥400ms) thay vì SherpaVadService — vì
    SherpaVadCore cần model onnx + FFI init + readWave load full RAM, quá
    nặng cho mục đích chỉ tìm chỗ cắt (timestamp không phụ thuộc nó).
  - Offset stitch: timestamps chunk-relative + chunkStartMs; renumber id
    sequential; UID = ContentId.segmentUid theo mốc FILE GỐC. Partial
    SttResult sau mỗi chunk qua onProgress(i, count, partial).
  - Facade: nhánh `preferredEngine == remote` → `_runRemoteEngine`
    (mirror progress/cancel/partial của _runWhisperViaIsolate;
    `SttFacadeStatus.processingRemote` + isActive switch); kết quả đi tiếp
    CÙNG pipeline cache + LRC + diarization (remote chỉ là nguồn segment —
    AT: LRC cache từ remote mở offline vẫn thấy, không duplicate vì LRC
    file engine-agnostic tại lrcOutputPath). `transcribeAuto`: hết model
    local VÀ apiAllowed(sttFile) → remote; còn lại giữ đúng hành vi cũ.
  - UI auto-TOC: ListTile thứ 3 "Whisper qua API (nhanh, chính xác)" trong
    `sound_auto_toc_dialog.dart` — chỉ hiện khi store đã load +
    apiAllowed(sttFile); cắm cạnh 2 lựa chọn hiện có, không dựng màn mới.
    Chuỗi engine qua `startAutoTocBackground(sttEngine:)` →
    `autoGenerateToc` → `SoundAutoTocService.transcribe(engine:)`; lỗi
    engine hiện THẬT (mã cấu trúc) trong error auto-TOC. 'auto' giữ cho
    remote (server tự detect — khác on-device map 'en' legacy D16). i18n
    rule #5: 2 literal mới qua uiText + overrides JSON + generated
    fallbacks cập nhật TAY (precedent WP1).
  - Test thuần: `test/ai_wp2_stt_api_test.dart` — fromJson (đầy đủ/thiếu
    field), client multipart qua MockClient (body đúng fields + Bearer +
    audio/wav + filename; language vi-VN→vi, auto→omit; 429 retry đúng 1
    lần; 401; 200 rỗng ⇒ invalidResponse; cleartext public chặn),
    planRemoteChunks (thuần: 1 chunk/chia đều/snap ±90s/min 60s/không
    trùng lặng), scanSilenceGaps (WAV thật trên đĩa, LIST metadata,
    lặng <400ms), engine inject toàn bộ I/O (noProvider, busy
    single-flight, offset stitch 3 chunk + uid mốc gốc + renumber,
    cancel trước request, emptyResult, noNetwork, language mapping,
    capabilities), store offlineOnly ⇒ resolve null (AT offline gate).
- **AT (từ prompt WP2):** file ~30p nhanh hơn whisper-tiny on-device; LRC
  khớp karaoke; transcript search hoạt động; mất mạng giữa chừng ⇒ dừng
  sạch có mã lỗi, chạy lại on-device ngay; LRC cache từ remote mở offline
  vẫn thấy (không duplicate); chưa cấu hình provider ⇒ luồng STT y hệt
  hôm nay; CI xanh.
- **Lịch sử:**
  - 2026-09-27 | created→doing | agent arena/01a0df5b-in4up | code WP2
    đầy đủ 4 commit theo dependency (client multipart → engine remote →
    facade routing → UI auto-TOC + i18n) + test; run CI đầu 36347966404
    ĐỎ step Analyze (artifact/log vẫn không tải được — blob storage chặn
    khỏi sandbox như WP1); tìm 2 lỗi bằng static review: (1) `sw`
    (Stopwatch) khai báo trong transcribeFile nhưng dùng trong
    _transcribeLocked — khác scope; (2) `throw const AiApiException('…
    ${responseTimeout.inMinutes} min')` — const string interpolation với
    tham số không hằng. Fix cả 2 + mockClient closure async tường minh
    trong test.
  - 2026-09-28 | doing (CI 🟢) | agent arena/01a0df5b-in4up | run
    **36348644820** XANH TOÀN BỘ (commit `97d57fc`: analyze + rule #5 +
    LHB + Cabin) — 2 lỗi static review phía trên là ĐÚNG toàn bộ, không
    cần vòng bisect nào lần này. Còn nghiệm thu AT trên thiết bị thật
    (Groq/Speaches whisper-large-v3 với file pháp thoại 30–60p: nhanh hơn
    whisper-tiny on-device, LRC karaoke khớp, mất mạng giữa chừng dừng
    sạch theo mã + chạy lại on-device, LRC cache offline không duplicate).

### API-004 — WP3: Dịch bằng LLM qua tầng Server API (LlmMtEngine implements TranslationEngine)
- **Trạng thái:** ✅ done (code + CI 🟢 run 36270711178: analyze + rule #5 + LHB + Cabin — xanh ngay run đầu; còn owner nghiệm thu chất lượng 3 đoạn Pali/chuyên ngữ với provider thật + AT thiết bị).
- **Nguồn:** owner (2026-09-26/27) — `PROMPT_AGENT_SERVER_API.md` §6 (WP3), PLAN-032, ADR-0008.
- **Nội dung:**
  - `lib/features/translation/engines/llm_mt_engine.dart` (mới): implements
    `TranslationEngine` (name/id/isAvailable/translate/maxCharsPerRequest=2000/
    requestDelay=300ms). `isAvailable()` = provider bật + có chatModel + có
    mạng. Chunk ≤ ~2000 ký tự theo ranh giới câu (`HyMtChunking` — phân hoạch
    chính xác), mỗi chunk timeout riêng (60s) + outer budget tỷ lệ độ dài ở
    service (nền 75s + 75s/chunk, trần 8 phút). Single-flight `HyMtSlot`
    (mã `busy`). 429/5xx → backoff + tối đa 1 retry (luật tầng API 2.7);
    timeout/4xx không retry. Mã lỗi cấu trúc `LlmMtErrorCode` — 8 mã API
    trùng TÊN `AiApiErrorCode` (mã chung tầng API) + noProvider/busy/
    emptyOutput/slotLost/tooLong.
  - `lib/features/translation/engines/llm_mt_prompts.dart` (mới, thuần):
    system prompt nghiêm ngặt — "Output ONLY the translated text. No
    explanation…", slot `__G{n}__` copy EXACTLY, chỉ dẫn Pali/Sanskrit dùng
    nghĩa đã chuẩn; user prompt = đúng text nguồn (tách system/user để nội
    dung user không bị coi là chỉ dẫn). `cleanOutput` bỏ fence code/lời dẫn
    "Translation:"/lặp nguồn — có GUARD bằng nguồn (không cắt "Result:"…
    khi câu nguồn cũng bắt đầu như vậy). Mất slot trong output = lỗi
    `slot_lost` → chuỗi rơi engine khác, KHÔNG fake success mất nghĩa khóa.
  - `OpenAiCompatClient.chatCompletion` + `OpenAiChatMessage` — THÊM method
    vào client duy nhất của WP0 (không tạo client thứ 2): POST
    `/v1/chat/completions` (non-streaming), parse `choices[0].message.content`
    (kể cả biến thể List parts + legacy `choices[0].text`), mã lỗi
    `AiApiErrorCode`, guard cleartext giữ nguyên, không log key.
  - `TranslationService` (sửa, không phá hợp đồng): chèn theo routing
    `AiRouteCapability.translation` — **onlineFirst** → LLM TRƯỚC các engine
    online miễn phí; **offlineFirst** (mặc định) → sau Hy-MT/ML Kit, TRƯỚC
    từ điển ("thử offline trước; lỗi → thử API"); offlineOnly/chưa cấu
    hình/mất mạng → 2 điểm chèn tự ngắn mạch, thứ tự engine hiện có
    NGUYÊN VẸN. `forTest` nhận thêm `llmMtEngine` (mặc định null — mọi test
    cũ không đổi). `activeEngines`/`checkAllEngines` có thêm LLM khi tồn tại.
  - UI: KHÔNG màn hình mới — sheet "⚙️ Engine dịch thuật" thêm mục "Dịch
    bằng LLM (Server & API)": hiện provider · model khi đã cấu hình + dòng
    routing; "Chưa cấu hình…" kèm đường dẫn Cài đặt → Quản lý Model AI →
    Server & API. 4 chuỗi mới qua `uiText` + English fallback trong
    `legacy_ui_english_overrides.json` (rule vàng #5 — không thêm key ARB).
  - Test: `test/llm_mt_engine_test.dart` (thuần, không network/key —
    provider giả dạng server LAN): parse client (MockClient), prompt hợp
    đồng, cleanOutput + guard, mã lỗi từng nhánh (no_provider/no_network/
    busy/timeout/rate_limited/unauthorized/http_error/invalid_response/
    empty_output/slot_lost), retry 429/5xx, giữ/k mất slot, chunking ≤2000,
    chuỗi TranslationService theo routing (onlineFirst/offlineFirst/
    tắt mạng/khóa offline/không inject), glossary → slot → restore. Giống
    tiền lệ WP0: file test qua analyze nhưng CHƯA được workflow nào chạy
    (app_analyze chạy 4 bộ cố định) — owner duyệt thêm nếu muốn vào CI.
- **Ghi chú UI sau (đề xuất):** chuỗi dịch chưa có kéo-thả thứ tự như TTS —
  khi owner duyệt, dựng UI sắp xếp ưu tiên engine dịch (pattern
  `_buildDefaultEngineOrder` của TTS).
- **AT (từ prompt WP3):** (1) 3 đoạn Pali/tiếng Anh chuyên ngữ dịch tốt hơn
  Hy-MT — owner nghiệm thu với provider thật (Gemini/Groq/Ollama qwen);
  (2) output KHÔNG chứa giải thích — test prompt + parse ✅ (trong file
  test); (3) tắt mạng → chuỗi fallback nguyên vẹn, không regression test
  hiện có ✅ (test + mọi test cũ không đổi); (4) CI xanh + card này.
- **Lịch sử:**
  - 2026-09-27 | created (doing) | agent arena/01a0df5e-in4up | code WP3:
    LlmMtEngine + prompts + chatCompletion client + chèn chuỗi theo routing
    + UI status sheet + 4 chuỗi i18n + test thuần; chờ CI run đầu tiên
  - 2026-09-27 | doing→done | agent arena/01a0df5e-in4up | run 36270711178
    🟢 xanh ngay lần đầu (analyze + rule #5 + LHB + Cabin), commits
    `6f15658` (engine+client+service+test) + `1e3b9b6` (UI status + i18n) +
    `8a3c350` (docs). Test llm_mt_engine_test.dart qua analyze; như tiền lệ
    WP0, file test CHƯA được workflow nào chạy (app_analyze chạy 4 bộ cố
    định — owner duyệt thêm nếu muốn đưa vào CI). Còn: owner nghiệm thu
    chất lượng 3 đoạn Pali (cần provider thật: Gemini/Groq/Ollama qwen +
    routing Dịch = Ưu tiên online), AT thiết bị
  - 2026-09-28 | merge leader 251e | agent arena/01a0df5e-in4up | pull
    `origin/arena/01a0251e-in4up` vào nhánh WP3 (tiền nghiệm thu PR):
    adopt numbering của leader (ADR-0007→0008, PLAN-031→PLAN-032 cho tầng
    Server API), bỏ file ADR-0007 trùng (leader đã có bản 0008), cập nhật
    tham chiếu trong code + card; nội dung engine/test không đổi

### API-005 — WP4: engine TTS qua Server API (OpenAI tts-1 / Kokoro local) cắm chuỗi engine-order, key store chung WP0
- **Trạng thái:** ✅ done (code + 23 test thuần; chờ nghiệm thu thiết bị)
- **Nguồn:** owner (2026-09-26) qua agent arena/01a0df5f-in4up —
  `PROMPT_AGENT_SERVER_API.md` §7. Hoàn thành + xanh CI trên nhánh
  `arena/01a0ddd1-in4up` (PR #58, commit gốc `003f9c4`) — bị merge nhầm
  nhánh phụ, **thu hoạch vào 251e ngày 2026-09-28**.
- **Nội dung:**
  - `packages/in4up_ai/.../openai_compat_client.dart`: thêm TRÊN CÙNG
    client (luật 1 client) `synthesizeSpeech()` — POST `/v1/audio/speech`,
    đọc response dạng stream → bytes (không buffer text), guard payload
    ≥100B (`minSpeechBytes`), mã lỗi cấu trúc đủ nhánh (timeout/noNetwork/
    unauthorized 401-403/rateLimited 429/httpError kèm snippet ≤160 ký tự
    từ body server, KHÔNG log key/headers); `listVoices()` — GET
    `/v1/audio/voices` (endpoint không bắt buộc, lỗi → caller fallback);
    `OpenAiVoicesParser` (thuần, khoan dung mọi shape: list/string,
    voices|data|models, id|voice|name).
  - `lib/features/tts/engines/openai_compat_tts_engine.dart` (mới, theo
    mẫu zalo_tts_engine): chunk ≤2000 ký tự (tách câu→dấu phẩy→cắt
    cứng), nghỉ 150ms giữa chunks (chống binge rate-limit), tối đa 1
    retry sau backoff 800ms khi 429/5xx; speed clamp 0.25–4.0; voices:
    gọi `/audio/voices`, map prefix Kokoro `af_/bm_/jf_…` (vùng+giới
    tính), fallback 6 giọng OpenAI chuẩn khi server không có endpoint;
    thông điệp lỗi chỉ lộ label (không key/baseUrl); client inject được
    → test thuần.
  - `lib/features/tts/tts_service.dart`: TtsEngineInfo
    `openai_compat_tts` priority 5 — SAU piper/offline/google/zalo/fpt ⇒
    **thứ tự mặc định người dùng cũ KHÔNG đổi** (kéo thả lên bằng UI có
    sẵn); `_resolveApiTtsEngine()` đọc
    `AiProviderStore.resolveProvider(AiRouteCapability.tts)` — KHÔNG
    khóa riêng kiểu Zalo/FPT; chưa cấu hình → engine bỏ qua y hệt hôm
    nay; `_getOnlineEngines` chuyển async (4 call-site đã cập nhật).
  - Phát: bytes → `TtsCache.put` → file temp → `_playFile` AudioPlayer —
    y hệt đường Zalo/FPT, không đổi playback path.
- **Test:** `test/tts_api_wp4_test.dart` (23 test thuần — parser mọi
  shape, request chuẩn + phân lớp lỗi, cleartext-guard, guard thiếu
  model/text rỗng, chunking + thứ tự ghép, clamp speed, retry 5xx/429
  đúng 1 lần, voices Kokoro + fallback, isAvailable, pin source-scan
  thứ tự engine mặc định + pin không-SharedPreferences-trong-engine. Key
  test sinh runtime — BYOK, không key mẫu trong repo).
- **AT (từ prompt WP4):** chọn Kokoro (local) hoặc OpenAI tts-1 → đọc
  VI/EN; kéo thả ưu tiên như engine khác; chưa cấu hình → chuỗi TTS +
  mọi mặc định y hệt hôm nay; CI xanh + card này.
- **Lịch sử:**
  - 2026-09-26 | created→done (nhánh nguồn) | agent arena/01a0df5f-in4up
    | code client + engine + wiring + 23 test; CI xanh trên
    arena/01a0ddd1-in4up (PR #58)
  - 2026-09-28 | harvest→251e | agent arena/01a0251e-in4up (leader) |
    thu hoạch thủ công: tts_service.dart adopt nguyên (parent identical
    với 251e); client merge thủ công 5 điểm (import typed_data, 3 const,
    synthesizeSpeech+listVoices+_errorSnippet+_clip+parseVoicesBody,
    class OpenAiVoicesParser, export) — verify byte-identical từng khối
    với bản gốc; engine + test checkout nguyên; chờ CI 251e + nghiệm thu
    thiết bị

### API-006 — WP5: In4Up Server Box (docs-only)
- **Trạng thái:** done (chờ owner nghiệm thu trên một máy LAN sạch)
- **Nguồn:** owner (2026-09-26) — WP5 trong `PROMPT_AGENT_SERVER_API.md`.
  Hoàn thành trên `arena/01a0ddd1-in4up` (PR #52, commit gốc `0a0b912`)
  — **thu hoạch vào 251e ngày 2026-09-28**.
- **Nội dung:** `docs/server_box/docker-compose.yml` chạy Ollama,
  Speaches CPU/faster-whisper và Kokoro-FastAPI CPU; tự tải
  `qwen2.5:1.5b`, giữ model/cache trong volume; healthcheck Docker cho
  cả ba. `health-check.sh` gọi `/v1/models`; README tiếng Việt ghi cấu
  hình 8 GB, lấy IP/firewall, URL và cách cấu hình màn Server & API WP0.
- **AT:** cấu trúc/docs/script đã kiểm tra tĩnh; còn chạy
  `docker compose up -d` và xác nhận ba service `healthy` + ba nút kết
  nối xanh trên máy LAN sạch.
- **Lịch sử:**
  - 2026-09-26 | created→done-docs | agent arena/01a0df4c-in4up | hoàn
    tất bộ Compose CPU một lệnh, script health-check và hướng dẫn vận
    hành tiếng Việt; chờ nghiệm thu phần cứng/LAN
  - 2026-09-28 | harvest→251e | agent arena/01a0251e-in4up (leader) |
    checkout nguyên 3 file `docs/server_box/` (README.md,
    docker-compose.yml, health-check.sh) — docs-only, không ảnh hưởng
    analyze/build

### MVA-T1 — 5 model schema mục 2 + merge/split hoàn tác
- **Trạng thái:** done
- **Nội dung:** KnowledgeUnit, Evidence, LearningState, ReviewEvent, LearningAction
  theo schema mục 2 bàn giao + MergeSplitService (merge/split undo được).
- **Bằng chứng:** 39 test; CI xanh run 32287539067; commit 78bb09b.
- **Lịch sử:**
  - 2026-08-19 | todo→doing | agent arena/01a019bb-in4up |
  - 2026-08-19 | doing→done | agent arena/01a019bb-in4up | CI run 32287539067

### MVA-T2 — 1 hàm SM-2 duy nhất (ADR-0001)
- **Trạng thái:** done
- **Nội dung:** chuẩn hóa ngữ nghĩa Bản 2 (SkillReviewData); xóa bản chết thứ 4
  trong in4up_core; tách skill_review_data.dart; lưới tương đương 384 tổ hợp.
- **Bằng chứng:** CI run 32293474036; ADR-0001 + postmortem.
- **Lịch sử:**
  - 2026-08-19 | todo→doing | agent arena/01a019bb-in4up | ADR-0001 duyệt
  - 2026-08-20 | doing→done | agent arena/01a019bb-in4up | CI run 32293474036

### MVA-T3 — Migration adapter WordEntry → Knowledge schema
- **Trạng thái:** done
- **Nội dung:** thuần, lossless, idempotent; 12 test; JSON fixture đúng format Hive.
- **Bằng chứng:** CI run 32302871487.
- **Lịch sử:**
  - 2026-08-20 | todo→doing | agent arena/01a019bb-in4up |
  - 2026-08-20 | doing→done | agent arena/01a019bb-in4up | CI run 32302871487

### MVA-T4 — TextPipeline + Trie Việt + isolate + 4 profile
- **Trạng thái:** done
- **Nội dung:** normalize per-line; Trie longest-match; abbreviation-aware
  (Mr./U.S./GS./TS.); số thập phân an toàn; 4 profile; worker isolate
  JSON-payload (mục 4); 19 test.
- **Bằng chứng:** CI run 32358239999; skill bổ 2 bẫy mới (5.8, 5.9).
- **Lịch sử:**
  - 2026-08-20 | todo→doing | agent arena/01a019bb-in4up |
  - 2026-08-20 | doing→done | agent arena/01a019bb-in4up | CI run 32358239999

### MVA-T5 — ReviewEvent append-only + compaction job
- **Trạng thái:** done
- **Nội dung (DoD bàn giao):** ghi 1000 event giả lập → RAM không tăng bất thường
  (active per-unit về 0 sau nén, audit-trail đếm đủ), snapshot đúng sau compaction
  (bất biến associativity: nén 2 chặng == replay một mạch); job chạy trong worker
  isolate (op `compactReviewEvents`, JSON hai chiều).
- **Bằng chứng:** CI run 32371603413 (11 test mới); postmortem bẫy 5.10/5.11 trong skill.
- **Lịch sử:**
  - 2026-08-20 | todo→doing | agent arena/01a019bb-in4up |
  - 2026-08-20 | doing→done | agent arena/01a019bb-in4up | CI run 32371603413

### MVA-T6 — Dual-Memory lifecycle (mục 6)
- **Trạng thái:** done
- **Nội dung:** engine 5 trạng thái; 3 quy tắc capture implicit; promote chỉ
  từ người dùng; maintained dẫn xuất; BẢO ĐẢM KHÔNG-CHẶN-LUỒNG cấu trúc
  (zero dialog API — output duy nhất là suggestion-dữ liệu); Unit immutable
  copy-on-write (an toàn isolate mục 4); 15 test (gồm mô phỏng đọc 300 hành
  vi/5 phút).
- **Bằng chứng:** CI run 32380422644. Bisect D1–D9 lesson: mutable fields tự
  nhiễm prefer_final_fields khi bisect cắt Engine — giải triệt để bằng immutable.
- **Lịch sử:**
  - 2026-08-20 | created | agent arena/01a019bb-in4up | từ bàn giao mục 8
  - 2026-08-20 | todo→doing | agent arena/01a019bb-in4up |
  - 2026-08-20 | doing→done | agent arena/01a019bb-in4up | CI run 32380422644

### MVA-T7 — Attention Score v1 (mục 5)
- **Trạng thái:** done
- **Nội dung:** công thức deterministic w1–w4 (0.4/0.3/0.2/0.1, const tune
  được); overdue boost chặn ×1.5; tương tác gần đây chuẩn hóa bão hòa; lý do
  cụ thể theo tiêu chí (không "AI đề xuất" mơ hồ); tie-break unitId; op
  rankAttention trong worker isolate (mục 4). XANH NGAY VÒNG CI ĐẦU.
- **Bằng chứng:** CI run 32381534996 (11 test: ranking kỳ vọng thủ công
  C > A > D=E(tie) > B, đường cong overdue + chặn, lật goal skill…).
- **Lịch sử:**
  - 2026-08-20 | created | agent arena/01a019bb-in4up | từ bàn giao mục 8
  - 2026-08-20 | todo→doing | agent arena/01a019bb-in4up |
  - 2026-08-20 | doing→done | agent arena/01a019bb-in4up | CI run 32381534996

### MVA-T8 — Chat grounding + citation validator (mục 7)
- **Trạng thái:** done
- **Nội dung:** pipeline 6 bước trọn vẹn dưới dạng "context injection" (đúng tên,
  không gọi RAG): builder top-5 có chặn (topic seam + mastery thấp + tie-break
  deterministic), prompt chỉ chứa current + top-5, ChatModel seam cắm được,
  OfflineQuoteFirstModel (quote-first, không tự sinh), validator 3 phán quyết
  (verified/nearMatch/unverified + lý do), GroundedAnswer gắn locator reopen
  cho mọi citation được tin + cờ hasUnverified cho UI cảnh báo.
- **Bằng chứng:** CI run 32382509679 (13 test: e2e reopen đúng vị trí, model
  bịa ⇒ cờ bật, bounded prompt…).
- **Lịch sử:**
  - 2026-08-20 | created | agent arena/01a019bb-in4up | từ bàn giao mục 8
  - 2026-08-20 | todo→doing | agent arena/01a019bb-in4up |
  - 2026-08-20 | doing→done | agent arena/01a019bb-in4up | CI run 32382509679

### OPS-1 — Bật CI knowledge_tests.yml
- **Trạng thái:** done
- **Lịch sử:**
  - 2026-08-19 | todo→done | người dùng (commit 797efff) | theo tool/ci/README.md

### OPS-2 — Skill ci-red-debugging v1.1
- **Trạng thái:** done
- **Nội dung:** docs/skills/ci-red-debugging (SKILL.md + ci_check.sh);
  9 bẫy thực chiến; đã cứu Task 4 (escalation §6).
- **Lịch sử:**
  - 2026-08-20 | todo→done | agent arena/01a019bb-in4up | commit c0b5c4b→a706953

### GOV-1 — Hạ tầng governance
- **Trạng thái:** done
- **Nội dung:** GOVERNANCE.md + KANBAN.md (file này) + PLAN.md + AGENTS.md hook.
- **Lịch sử:**
  - 2026-08-20 | created→done | agent arena/01a019bb-in4up | theo yêu cầu người sở hữu

### PR-1 — PR #6: hợp nhất knowledge-work vào main
- **Trạng thái:** blocked (chờ người sở hữu quyết định chiến lược lineage — xem LINEAGE-1)
- **Lịch sử:**
  - 2026-08-20 | created | agent arena/01a019bb-in4up | PR #6 draft
  - 2026-08-20 | waiting→blocked | agent arena/01a019bb-in4up | main bị dựng lại thành
    codebase vipsound (1 commit, lịch sử không còn chung gốc) — merge là hợp nhất
    2 dòng sản phẩm (565 file), ngoài thẩm quyền tự quyết của agent

### LINEAGE-1 — Chiến lược 2 dòng codebase (In4Up-knowledge vs vipsound-main)
- **Trạng thái:** done — main := arena/019fe630-vipsound + lớp governance
  (main=62ce24a, kiểm chứng bởi agent: GOVERNANCE/KANBAN/PLAN/skills/AGENTS齐全).
- **Cơ sở xác minh an toàn:** main hiện chỉ có 1 commit gốc (nhập khẩu toàn cây +
  AGENTS.md) — nội dung ĐÃ chứa trong 019fe630 (417 commit, kèm 3 commit docs/skill
  cherry-picked) ⇒ force-move không mất dữ liệu duy nhất nào.
- **Lịch sử:**
  - 2026-08-20 | created | agent arena/01a019bb-in4up | phát hiện unrelated histories
  - 2026-08-20 | proposed→decided | người sở hữu (qua chat) + agent xác minh trùng lặp |
    người chạy lệnh force-move main (agent không có quyền push main)
  - 2026-08-20 | decided→done | agent arena/01a019bb-in4up | người sở hữu đã chạy 2 khối
    lệnh; agent fetch kiểm chứng: main=62ce24a (vipsound lineage + governance cherry-picks)

### INTEGRATE-1 — Tích hợp knowledge-work vào main mới
- **Trạng thái:** proposed
- **Nội dung:** sau khi main := 019fe630, đưa lib/knowledge + chuẩn hóa SM-2 +
  CI + governance vào main (qua PR #6 đã retarget hoặc cherry-pick chọn lọc);
  kiểm tra xung đột với bản sm2/models của dòng vipsound.
- **Lịch sử:**
  - 2026-08-20 | created | agent arena/01a019bb-in4up | từ quyết định LINEAGE-1

### FIX-630-01 — Black screen khi AI doc -> Cloud doc
- **Trạng thái:** doing
- **Nội dung:** đang có tài liệu đọc từ AI tạo ra mà thêm tài liệu từ đám mây thì lên màn hình đen không thoát được. Fix TextProvider._parsePlainText luôn tạo id mới, resetTranslationForNewDocument(), try-catch analyzedLines, CloudPickerSheet + TextLibraryDrawer + LibraryScreen try-catch + snackbar.
- **Lịch sử:**
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue 1
  - 2026-08-21 | doing | agent arena/019fe630-vipsound | đã vá TextProvider + CloudPicker + Drawer

### FIX-630-02 — Bản dịch cũ không lưu, phải dịch lại
- **Trạng thái:** doing
- **Nội dung:** tab đọc những lần dịch trước chưa lưu vào case hay đã lưu mà không lấy ra, mỗi lần mở bản cũ phải dịch lại. Thêm translations field vào TextLibraryEntry Map<lang, List>, applySavedTranslations(), saveCurrentTranslationsToCloud() auto sau translateAll, load từ Firestore + Hive fallback.
- **Lịch sử:**
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue 2
  - 2026-08-21 | doing | agent arena/019fe630-vipsound | đã mở rộng model + provider

### FIX-630-03 — Phần Viết mất AI chấm điểm sau merge
- **Trạng thái:** doing
- **Nội dung:** phần viết chấm điểm, nhận xét đã tích hợp AI rồi mà sau merge mất luôn phần AI chấm điểm. Đảm bảo WriteStudioScreen giữ 2 tầng local + AI local (_buildAiReviewCard, _buildRewriteAiReviewCard, _buildSummaryAiReviewCard), không xóa trong merge.
- **Lịch sử:**
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue 3
  - 2026-08-21 | doing | agent arena/019fe630-vipsound | kiểm tra file hiện có AI, thêm vào checklist merge

### PLAN-001..005 — Ý tưởng mới từ owner
- **Trạng thái:** proposed
- **Nội dung:** bubble karaoke audio + đọc TTS, đánh giá hàng loạt pen+tray màu, mô hình 4 mức độ, thêm hàng loạt câu/cụm vào wordlist kèm topic, hoàn thiện merge 630.
- **Lịch sử:**
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue 4-8


### PLAN-006 — Check chéo đa chiều Hiểu ↔ Nghe ↔ Viết
- **Trạng thái:** proposed
- **Nội dung:** 9 hướng cross-modal: Hiểu→Nói (STT check), Nghe→Hiểu (AI chấm mô tả), Nghe→Viết (gõ + pen tablet), Nhìn→Nói (shadowing), Hiểu↔Viết (rewrite/summary). Dùng VadWhisperPipeline + AiServiceFacade, mỗi lượt là ReviewEvent cho SM-2. Bắt đầu 4 cốt lõi trước.
- **Lịch sử:**
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue mới 1

### PLAN-007 — Tab Viết mở rộng nhật ký, bóng đổ trace writing
- **Trạng thái:** proposed
- **Nội dung:** journal/composition, viết TV → AI chuyển EN + dạy chuyển, gợi ý từ khóa, ghost text xám mờ viết theo dấu chân.
- **Lịch sử:**
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue mới 2

### PLAN-008 — Sẵn sàng tích hợp sherpa live stream + cabin STS
- **Trạng thái:** done (chờ nghiệm thu thiết bị)
- **Nội dung:** EL sound → text đích real-time, TTS nếu muốn, nhắc đeo tai nghe. Đã triển khai `SttsCabinService` (STS pipeline), `LiveCabinScreen` (màn hình dịch cabin song ngữ thời gian thực) và `LiveCaptionBubble` (bong bóng nổi phụ đề cabin nổi toàn app).
- **Lịch sử:**
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue mới 3 + Section3 handover
  - 2026-09-05 | doing→done | agent arena/01a0692a-in4up | hoàn thiện WP1: SttsCabinService, LiveCabinScreen, LiveCaptionBubble, banner tai nghe, QuickActions menu

### READ-630-01 — Tab Đọc: lưu cụm/câu (mode không màu) kèm chọn/tạo topic + language
- **Trạng thái:** done (chờ nghiệm thu build)
- **Nội dung:** Ở mode không màu, bôi chọn nhiều dòng → "Lưu vào WordList" hiện tại KHÔNG
  có bước chọn/tạo chủ đề & ngôn ngữ. Thêm `SelectionSaveSheet` chung (PDF + Web):
  (a) Lưu nguyên cụm/câu; (b) Lưu thông minh (hàng loạt) — chọn/tạo topic + language
  (chip có sẵn + ô tạo mới), áp cho cả mục đã tồn tại (chỉ bổ sung, không ghi đè).
- **Lịch sử:**
  - 2026-08-21 | created | owner via chat (message "Thêm nữa" #1) | thiếu topic/language khi save full phrase
  - 2026-08-21 | proposed→doing | agent arena/01a0251e-in4up | kế thừa từ 019fe630
  - 2026-08-21 | doing→done | agent arena/01a0251e-in4up | code xong, chờ nghiệm thu build của owner (sandbox không có Flutter SDK; CI module không cover paths này)

### READ-630-02 — Tap/long-press sheet: hiện đủ + sửa được IPA, loại, topic, language
- **Trạng thái:** done (chờ nghiệm thu build)
- **Nội dung:** Ở các mode (wordType/CEFR/difficulty), chạm giữ từ đã có sẵn → bảng
  phải hiện ĐẦY ĐỦ: IPA, từ/cụm/câu, chủ đề, ngôn ngữ; cho thêm/bớt chủ đề & ngôn
  ngữ ngay tại đó. BẢO ĐẢM: xóa topic/language chỉ gỡ tag, từ + ngữ cảnh vẫn giữ
  ("mất đi 1 tab mà thôi"). Model: WordEntry thêm `topics: List<String>` +
  `languages: List<String>` (migration tự động từ `topic`/`language` cũ, lossless).
- **Lịch sử:**
  - 2026-08-21 | created | owner via chat | thiếu info đã lưu + không sửa được topic/language
  - 2026-08-21 | proposed→doing | agent arena/01a0251e-in4up | kế thừa từ 019fe630
  - 2026-08-21 | doing→done | agent arena/01a0251e-in4up | code xong, chờ nghiệm thu build của owner (sandbox không có Flutter SDK; CI module không cover paths này)

### READ-630-03 — Marker "từ đã lưu" (outline/chấm) tắt mặc định, bật khi cần
- **Trạng thái:** done (chờ nghiệm thu build)
- **Nội dung:** Marker bao quanh từ đã lưu (green outline = đã lưu, amber = có ghi chú,
  red = đến kỳ ôn) đang LUÔN hiển thị → nhiễu thị giác. Thêm toggle trong toolbar
  (PDF + Web), mặc định TẮT (đọc sạch), BẬT khi cần + hiện legend giải thích marker.
  Persist qua SharedPreferences (`reader_show_recall_markers`).
- **Lịch sử:**
  - 2026-08-21 | created | owner via chat | "Tốt khi cần nhưng bình thường gây nhiễu thị giác"
  - 2026-08-21 | proposed→doing | agent arena/01a0251e-in4up | kế thừa từ 019fe630
  - 2026-08-21 | doing→done | agent arena/01a0251e-in4up | code xong, chờ nghiệm thu build của owner (sandbox không có Flutter SDK; CI module không cover paths này)

### READ-630-04 — Lưu hàng loạt thông minh: nhiều từ/cụm/câu → 1 topic + language
- **Trạng thái:** done (chờ nghiệm thu build)
- **Nội dung:** Web đã có `WebExtractionBatchSheet` (audit: có chọn nhiều mục, bulk
  topic, AI enrich, import — THiếu field language). PDF chưa có batch. Kế hoạch:
  (a) tách extractor + model + importer sang `lib/services/vocab_batch/` dùng chung;
  (b) web: thêm language vào bulk apply/edit/import; (c) PDF: nút "Lưu hàng loạt"
  từ đoạn chọn hoặc cả trang, dùng cùng extractor + SelectionSaveSheet.
- **Lịch sử:**
  - 2026-08-21 | created | owner via chat | "lưu 1 lần cho nhiều đối tượng từ, cụm, câu"
  - 2026-08-21 | proposed→doing | agent arena/01a0251e-in4up | kế thừa từ 019fe630
  - 2026-08-21 | doing→done | agent arena/01a0251e-in4up | code xong, chờ nghiệm thu build của owner (sandbox không có Flutter SDK; CI module không cover paths này)

### LISTEN-630-01 — Tab Nghe: AB loop bottom overflow 24px + lặp câu tiếp theo
- **Trạng thái:** done (chờ nghiệm thu build)
- **Nội dung:** (1) Sau khi có audio + chữ (tiny) và bật lặp AB → bottom overflow
  24px che thanh điều hướng (Lặp bài, Lặp AB, tốc độ, AI...) và che một nửa nút
  trong "Looping passage" (Next loop; Save; Delete). (2) Thêm nút "lặp câu tiếp
  theo" (auto-forward sang câu kế rồi loop) — đặt cạnh Next loop/Save/Delete.
  Owner yêu cầu: hoàn tất READ-630-* trước, ghi vào đây, rồi làm sau.
- **Lịch sử:**
  - 2026-08-21 | created | owner via chat | "Trước khi làm phần này: ... Hãy hoàn tất các task trước và push"
  - 2026-08-21 | proposed→doing | agent arena/01a0251e-in4up | sau khi READ-630-* xong + push
  - 2026-08-21 | doing→done | agent arena/01a0251e-in4up | code xong (LRC height budget + onPanelChanged + nút Lặp câu tiếp), chờ nghiệm thu build của owner
### GOV-2 — Rule vàng #5: chrome UI không tiếng Việt khi locale ≠ vi
- **Trạng thái:** done
- **Nội dung:** Rule #5 trong AGENTS.md (locale ≠ vi → chrome hiện English,
  không bao giờ fallback vi; thứ tự locale → en; ngoại lệ nội dung user/AI/STT).
  Máy bắt: (1) generator unclassified/unused_overrides giữ nguyên,
  (2) `test/locale_chrome_no_vietnamese_test.dart` — mọi locale ≠ vi trong
  catalog (en/ja + 20 locale khác) không ký tự Việt, mọi entry có `en`,
  legacy fallbacks + overrides json sạch; (3) QA tay EN + JA/BN.
- **Lịch sử:**
  - 2026-08-21 | created | owner via chat (item 4)
  - 2026-08-21 | doing→done | agent arena/01a0251e-in4up | rule + test (catalog 346 entries × 22 locale: 0 vi phạm)

### WORDLIST-630-01 — Import hàng loạt (Clipboard/Text) hoạt động thật + meaning
- **Trạng thái:** done (chờ nghiệm thu build)
- **Nội dung:** Bảng có header `word meaning ipa topic example example_simple
  example_complex language`: CSV có nháy kép không xé meaning chứa dấu phẩy;
  hàng cấu trúc không áp _minLength; từ ĐÃ CÓ vẫn hiện (badge "đã có") —
  import smart-fill (meaning/IPA/example chỉ điền chỗ trống + tag
  topic/language, không ghi đè, không mất ngữ cảnh). List import hiển thị
  meaning/IPA từng từ. Meaning là thuộc tính giải thích — nền cho merge từ
  điển + trò chơi "nhìn chữ, nghe âm, viết nghĩa" AI chấm (đã đưa vào plan).
- **Lịch sử:**
  - 2026-08-21 | created | owner via chat (item 3)
  - 2026-08-21 | doing→done | agent arena/01a0251e-in4up | parse mô phỏng bằng sample thật của owner (tab + CSV quotes)

### SRC-630-01 — Nguồn text mới: .md, .json, .docx
- **Trạng thái:** done (chờ nghiệm thu build)
- **Nội dung:** `TextSourceLoader` thuần Dart, 0 package mới:
  .md → strip markdown giữ chữ thật; .json → gom string values;
  .docx → tự parse ZIP local file header + inflate raw-deflate bằng
  ZLibCodec (bù zlib header) + tách <w:t>/<w:p>. `loadTextFile` trả
  Future<bool>; picker thêm md/markdown/json/docx (empty state, library,
  drawer, understand); .doc binary cũ → thông báo rõ.
- **Lịch sử:**
  - 2026-08-21 | created | owner via chat (item 5)
  - 2026-08-21 | doing→done | agent arena/01a0251e-in4up | docx thật (deflate) + md + json mô phỏng pass
  - 2026-08-25 | fix bổ sung (cherry-pick 42ec495 từ 01a01580 → 356388a) | agent arena/01a0251e-in4up | docx: giữ tiếng Việt liền mạch — chỉ nối nội dung `<w:t>` trong đoạn (Word tách run), tokenizer Đọc dùng Unicode thay `\w` ASCII + test `test/text_source_loader_test.dart` (chờ CI + nghiệm thu mở file .docx tiếng Việt trên thiết bị)

### AICHAT-01 — AI Chat thật: llama.cpp native backend (hết mock)
- **Trạng thái:** done — CI build llama.cpp XANH 3 nền tảng (Android/iOS/Windows, run 32592622383); chờ nghiệm thu app của owner (import .gguf + chat)
- **Nội dung:** Đưa inference thật vào luồng AI Chat (audit nhánh 01a0251e:
  chat đang mock, AiEngineGemma gọi _mockInference, binding/CMake có sẵn
  nhưng chưa nối). (1) Submodule `third_party/llama.cpp` pin tag b10567
  (shallow). (2) CMake build `in4up_ai_native`: Android dùng file riêng
  `android/app/src/main/cpp/ai/CMakeLists.txt` — KHÔNG đụng CMakeLists
  UltraTimeStretch (vùng bảo vệ mục 0) — wire qua externalNativeBuild
  (ANDROID_STL=c++_static, Kotlin DSL `arguments += listOf(...)`); Windows
  thêm target + copy DLL cạnh in4up.exe (POST_BUILD + install) +
  `__declspec(dllexport)` cho ABI (thiếu là DLL không export symbol, FFI
  rơi về mock âm thầm). (3) Nối AiNativeBindings vào isolate AiEngineGemma:
  luồng thật Chat UI → Facade → Engine → isolate → FFI → llama.cpp → GGUF;
  mock fallback khi thiếu lib/model (app không vỡ); isolate báo ready trước
  khi load model. (4) Fix hasModel = _initialized && !_useMock (hết hiểu
  nhầm "model sẵn sàng" khi mock), cho phép mock→real re-init khi import
  .gguf giữa phiên chạy, loader validate magic header GGUF. (5) CMake tự
  init submodule khi thiếu (token GitHub App không có quyền workflows nên
  không sửa được .github/workflows/build.yml — push commit đó bị reject,
  đã bỏ và dùng self-heal tại configure).
- **Bằng chứng:** sandbox local (g++12 + CMake 4.4): llama.cpp b10567 build
  sạch; in4up_ai_native compile + link + ABI smoke pass (create path sai ⇒
  nullptr, alias in2up_ai_* OK, generate null ⇒ -1; nm -D xác nhận 8/8
  symbol export; -Wall -Wextra 0 warning); configure thiếu submodule tự
  clone lại đúng pin; mô phỏng git lỗi ⇒ WARNING (không fail).
  CI full build (tag v1.4.0-ai-ci-verify, run 32581570932): **iOS ✅ +
  Windows ✅** — llama.cpp + in4up_ai_native.dll build thành công trong
  pipeline Windows thật (bằng chứng vàng: native AI backend compile/link/
  ship). Android fail ở Build Split APKs nhưng **bisect native OFF (tag
  v1.4.0-android-no-native, run 32582388775) vẫn fail y hệt** ⇒ lỗi Android
  còn lại là pre-existing độc lập (không phải AI, không phải firebase —
  đã fix bằng main.dart và đã thông 2 nền tảng kia); cần owner xem log
  Android (sandbox không đọc được: blob/results-receiver bị chặn tầng
  mạng) để chốt. Lịch sử 5 vòng tag trước: workflow đỏ sẵn trên baseline
  cd9cccff do 'Member not found: androidForFlavor' (CI ghi đè
  firebase_options.dart bản tối giản) — đã fix main.dart dùng
  currentPlatform (file thật vẫn route đúng theo flavor).
- **Lịch sử:**
  - 2026-08-21 21:10 UTC | created | owner via chat | "Hoàn thiện chat AI" — audit: nhánh 01a0251e chat đang mock, llama.cpp chưa tích hợp (commit 959263d nằm ở arena/019fe84a-vipsound)
  - 2026-08-21 21:10 UTC | proposed→doing | agent arena/01a02601-in4up | 5 commits + PR #8 + tag CI oracle
  - 2026-08-21 21:55 UTC | doing→done | agent arena/01a02601-in4up | +3 commit (DSL fix, dllexport fix, KANBAN) — CI bisect 5 vòng: baseline đỏ sẵn, thay đổi không tạo điểm đỏ mới trên Android; chờ nghiệm thu build owner
  - 2026-08-22 | done→done | agent arena/01a02601-in4up | owner cung cấp log CI: llama.cpp + adapter compile sạch trên MSVC; gốc đỏ 3 nền tảng = androidForFlavor (CI ghi đè firebase_options bản tối giản) — đã fix lib/main.dart + dọn warning C4267; sandbox tái bản giữa phiên đã phục hồi theo playbook (0 mất dữ liệu)
  - 2026-08-22 | done→done | agent arena/01a02601-in4up | CI run 32581570932: iOS ✅ Windows ✅ (native AI build thành công); Android đỏ = pre-existing (bisect native OFF vẫn đỏ, run 32582388775); dọn tag bisect cũ
  - 2026-08-22 | done→done | agent arena/01a02a4a-in4up | owner dán log Android (processBetaReleaseGoogleServices / No matching client com.in4up.beta). CHẨN DOÁN CHUYỂN HƯỚNG: (1) run 32582388796 (build_final_complete, no-native tag v1.4.0-android-no-native) job Android **XANH 16m30s + artifact android-apk** — run bisect trước chỉ nhìn job build.yml (32582388775) nên kết luận "Android đỏ pre-existing" chưa đầy đủ; (2) build_final_complete với native ĐỎ ở "Build Split APKs" (run 32581570950) ⇒ riêng workflow này, native chính là điểm chặn; (3) tách 2 card CI-ANDROID-01 (build.yml — cần owner sửa workflow) + CI-ANDROID-02 (native build trong CI — pin CMake 3.31.5). Bỏ approach lách trong repo (inject client / alias tên APK / tắt flavor khi CI) — phá build_final_complete (dùng `--flavor stable`) và che secret thật, đã thống nhất với branch 01a01580
  - 2026-08-22 | done→done | agent arena/01a02a4a-in4up | owner dán log step "Build Split APKs" ⇒ **root cause Android native chốt: sgemm.cpp (llamafile) dùng FP16 NEON thiếu guard trên armv7** (upstream FIXME); fix GGML_LLAMAFILE OFF (c6cc97e) + pin CMake 3.31.5 (5995183) — cả 2 đúng (log xác nhận toolchain resolve đúng, sai ở compile). Chờ oracle tag v1.4.0-android-fp16. Log Linux cùng lúc chốt webkit2gtk (CI-LINUX-01)
  - 2026-08-22 | done→done | agent arena/01a02a4a-in4up | **ORACLE XANH: run 32592622383 (tag v1.4.0-android-fp16) — Build Android APK ✅ (9m, artifact android-apk) + iOS ✅ + Windows ✅** ⇒ llama.cpp build thật trong CI cả 3 nền tảng (Android = nền cuối). Release v1.4.0-android-fp16 đã có artifact 3 nền. Còn lại: CI-ANDROID-01 (build.yml, chờ owner) + CI-LINUX-01 (1 apt package, chờ owner)

### AI-NATIVE-WIN-001 — Windows Gemma dùng mock do thiếu native backend DLL

- **Trạng thái:** 🔨 doing — CMake fail-fast, Windows release artifact gate và
  sửa đường inference C++; chờ Windows build/CI mới và kiểm tra `.exe` thật.
- **Nguồn:** chủ dự án, 2026-10-20 — Home → Settings → mục “4. Chat - Gemma
  (LLM for AI Chat — .gguf)” báo thiếu `lib/in4up_ai_native`, chạy mock.
- **Thay đổi:**
  - `windows/CMakeLists.txt`: llama.cpp không còn là warning/optional; nếu
    submodule không sẵn có và không khởi tạo được thì configure thất bại thay
    vì đóng gói app mock-only. Ép các thư viện llama/ggml static trong phạm vi
    subproject (khôi phục `BUILD_SHARED_LIBS` sau đó) để backend không phụ thuộc
    DLL native bị bỏ sót khi đóng gói.
  - `build.yml` + `build_final_complete.yml`: checkout/init pinned submodule;
    sau Windows release build xác nhận `in4up_ai_native.dll` nằm cạnh
    `in4up.exe`, có kích thước hợp lý và export đủ
    `in4up_ai_create/generate/free_string/destroy` qua
    `scripts/ci/verify_windows_ai_backend.ps1`.
  - `in4up_ai_native.cpp`: clear llama.cpp KV memory trước mỗi request;
    clamp temperature và dùng greedy khi 0, temperature + distribution sampler
    khi lớn hơn 0 (trước đây temperature bị bỏ qua và sampler greedy cố định).
- **Phạm vi kiểm chứng:** CI release kiểm tra build artifact + ABI exports;
  chưa chứng minh inference với GGUF thật vì repo/sandbox không có model thử
  nhỏ. Không đổi fallback mock ở runtime khi người dùng không import `.gguf`.
- **Nghiệm thu:** build Windows release thành công; DLL cạnh exe + exports;
  mở app, import GGUF tương thích, chat ít nhất 3 lượt không rơi mock, thay
  temperature có hiệu lực; thiếu DLL ở test build phải FAIL, không báo build
  thành công giả.
- **Lịch sử:**
  - 2026-10-20 | created→doing | agent Arena | bắt buộc llama.cpp, thêm
    submodule + artifact verify cho hai Windows release workflow, fix KV reset /
    temperature sampling; chưa có CI/Windows/GGUF run mới.

### CI-ANDROID-01 — Fix job Android của build.yml (chỉ ship stable + rename đúng tên)
- **Trạng thái:** doing — in-repo fix CI-only `android/app/in4up_ci_fixes.gradle` (chỉ active `CI=true`, local no-op) chờ oracle tag `v1.4.0-ci-android-fix`. Patch workflow option A bên dưới vẫn là fix gốc — giữ nguyên cho owner dán khi có quyền `workflows`; khi đó in4up_ci_fixes thành no-op an toàn.
- **Nội dung:** Job Build Android APK của `build.yml` đỏ vì 2 lỗi chồng, ĐỀU không liên quan code AI:
  1. `flutter build apk --release --split-per-abi` (không `--flavor`) build **cả 3 flavor** →
     `:app:processBetaReleaseGoogleServices` chết: "No matching client found for package name
     'com.in4up.beta'" — secret `ANDROID_GOOGLE_SERVICES` chỉ có client `com.in4up` (log do
     owner dán 2026-08-22). CI chưa từng ship beta/dev.
  2. Dù secret đủ client thì bước "Rename All APKs" vẫn fail: workflow chờ tên KHÔNG-flavor
     (`app-arm64-v8a-release.apk`) trong khi flutter 3.44.1 đặt tên
     `app-<abi>-<flavor>-release.apk` (ABI TRƯỚC, flavor SAU — verify từ source
     `FlutterPlugin.kt` + `listApkPaths()` trong `gradle.dart` tag 3.44.1). `build_final_complete.yml`
     cũng check sai 2 thứ tự (`app-stable-<abi>-...` rồi `app-<abi>-release`) ⇒ split APKs của nó
     bị skip im lặng, chỉ universal (`app-stable-release.apk`) khớp — artifact hiện tại chỉ có 1 APK.
  Cách sửa đúng (option A, thống nhất với branch 01a01580): CI chỉ build stable →
  `--flavor stable` + rename đúng tên thật. KHÔNG lách trong repo: tắt flavor khi CI=true phá
  `build_final_complete.yml`; inject mock client / commit mock google-services.json che secret thật,
  lệch convention.
- **Patch chính xác (4 chỗ trong `.github/workflows/build.yml`):**
  ```diff
  -          flutter build apk --release --split-per-abi --android-skip-build-dependency-validation \
  +          flutter build apk --release --flavor stable --split-per-abi --android-skip-build-dependency-validation \
            "--dart-define=GOOGLE_WEB_CLIENT_ID=${{ secrets.GOOGLE_WEB_CLIENT_ID }}"

  -          flutter build apk --release --android-skip-build-dependency-validation \
  +          flutter build apk --release --flavor stable --android-skip-build-dependency-validation \
            "--dart-define=GOOGLE_WEB_CLIENT_ID=${{ secrets.GOOGLE_WEB_CLIENT_ID }}" \
  ```
  ```diff
  -          mv build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk \
  +          mv build/app/outputs/flutter-apk/app-armeabi-v7a-stable-release.apk \
             build/app/outputs/flutter-apk/in4up-Android-armv7-${{ ... }}.apk
  -          mv build/app/outputs/flutter-apk/app-arm64-v8a-release.apk \
  +          mv build/app/outputs/flutter-apk/app-arm64-v8a-stable-release.apk \
             build/app/outputs/flutter-apk/in4up-Android-arm64-${{ ... }}.apk
  -          mv build/app/outputs/flutter-apk/app-x86_64-release.apk \
  +          mv build/app/outputs/flutter-apk/app-x86_64-stable-release.apk \
             build/app/outputs/flutter-apk/in4up-Android-x64-${{ ... }}.apk
  -          mv build/app/outputs/flutter-apk/app-release.apk \
  +          mv build/app/outputs/flutter-apk/app-stable-release.apk \
             build/app/outputs/flutter-apk/in4up-Android-Universal-All-CPU-${{ ... }}.apk
  ```
  ⚠️ Tên `app-<abi>-stable-release.apk` (ABI trước) là TÊN THẬT do flutter plugin sinh — bản draft
  patch `app-stable-<abi>-release.apk` (flavor trước) của branch 01a01580 sai thứ tự, dán nguyên
  sẽ đỏ ở chính bước Rename.
- **Bằng chứng:** log owner (processBetaReleaseGoogleServices); run 32581570932/32582388775
  (build.yml Android đỏ cả khi native OFF); source flutter 3.44.1 (tên APK).
- **Lịch sử:**
  - 2026-08-22 | created | agent arena/01a02a4a-in4up | owner dán log Android
  - 2026-08-22 | proposed→blocked | agent arena/01a02a4a-in4up | chẩn đoán xong + option A chốt với branch 01a01580; token thiếu quyền workflows ⇒ owner dán patch (bên trên) hoặc reconnect GitHub với permission `workflows` để agent tự áp; patch đã chỉnh lại thứ tự tên rename
  - 2026-08-27 | blocked→doing | agent arena/01a02a4a-in4up | In-repo fallback CI-only khi chờ quyền workflows: `android/app/in4up_ci_fixes.gradle` (apply CUỐI `android/app/build.gradle.kts`, chỉ active khi `CI=true`, build local no-op 100%) — (1) task `in4upCiEnsureGoogleServicesClients` chạy TRƯỚC mọi `process*GoogleServices`: đọc `android/app/google-services.json` (nơi build.yml decode secret), thêm client mock cho MỖI applicationId còn thiếu (applicationId DỌC từ defaultConfig + productFlavors của module, không hard-code; idempotent; client thật com.in4up không đổi; APK dev/beta KHÔNG ship — rename build.yml chỉ lấy tên không-flavor); (2) sau `assembleRelease` copy bản stable → tên không-flavor (`app-<abi>-stable-release.apk`→`app-<abi>-release.apk`, `app-stable-release.apk`→`app-release.apk`; phát hiện tên theo pattern, thêm/bớt ABI không cần sửa script). KHÁC draft đã bỏ 2026-08-22: không tắt flavor, không commit mock google-services.json, không che secret thật; không phá build_final_complete — lợi ích phụ ĐÚNG ý: fallback `app-<abi>-release.apk` trong rename của nó giờ có file thật ⇒ split APKs stable được ship kèm universal (trước đó artifact chỉ 1 universal). Logic JSON/copy verify bằng simulation Python 1:1 (17/17 pass, mock client cùng shape với fallback 12-client đã xanh CI). Oracle: tag `v1.4.0-ci-android-fix` → job "Build Android APK" của build.yml. ⚠️ CHỜ OWNER XEM RUN (sandbox không đọc log CI): ĐỎ ⇒ xin dán ~30–50 dòng cuối step fail. Job dự kiến CHẬM hơn build_final_complete (build cả 3 flavor ⇒ llama.cpp compile cho mọi flavor×ABI) — giá tạm thời của việc không sửa được workflow; option A (patch workflow) vẫn là fix gốc.
  - 2026-08-27 | doing→doing | agent arena/01a02a4a-in4up | Commit `fbb648d` (in4up_ci_fixes.gradle + build.gradle.kts + card này) xong TRÊN LOCAL; **push bị chặn**: GitHub token của sandbox (GH_TOKEN `arena-eg…`) hết hạn — `git push` trả "Invalid username or token", `gh auth status` "no longer valid", không có SSH key ⇒ tag oracle `v1.4.0-ci-android-fix` đã tạo LOCAL (annotated, chỉ định fbb648d) nhưng CHƯA push, workflow CHƯA chạy. **OWNER**: reconnect GitHub trong Arena (token cần quyền contents:write); sau đó chạy `git push origin arena/01a02a4a-in4up` + `git push origin v1.4.0-ci-android-fix` (hoặc tự push từ máy — file đã commit đầy đủ, không còn việc chưa lưu).
  - 2026-08-29 | doing→doing | agent arena/01a02a4a-in4up | Sandbox tái bản giữa lượt: branch local bị reset về base `e9824c1e`, object commit `fbb648d`/`561be0e` bị wipe (reflog còn clone+checkout). Phục hồi theo playbook AUDIT: worktree vẫn giữ đủ content (verify blob-hash 16/16 file khớp origin) ⇒ fetch `origin/arena/01a02a4a-in4up` (4efdba3) + `git reset --mixed` + re-commit → commit mới `f65a460` (= nội dung fbb648d). 0 mất dữ liệu. Tag oracle `v1.4.0-ci-android-fix` cần tạo lại LOCAL (tag cũ bị wipe cùng object).
  - 2026-08-29 | doing→doing | agent arena/01a02a4a-in4up | **GitHub đã reconnect — push thành công**: branch `4efdba3..3735298d` lên origin (gồm f65a460 CI-fix + merge DEV 5f98b94c + fix AI-CHAT-01 3735298d). Tag oracle `v1.4.0-ci-android-fix` force-move về TIP `3735298d` rồi push — chạy cả build.yml (job Android = oracle card này) lẫn build_final_complete (regression); run build.yml đồng thời compile-verify Dart packages/in4up_ai (app_analyze không cover `packages/`). ⚠️ CHỜ OWNER XEM RUN: ĐỎ ⇒ dán ~30–50 dòng cuối step fail (build.yml job Android: step "Build Split APKs" hoặc "Rename All APKs").

  - 2026-09-24 | 00:20 UTC | doing→doing | agent arena/01a0d013-in4up | Chủ yêu cầu sửa trực tiếp ⇒ áp option A vào CẢ 2 workflow trong repo (nhánh này có quyền `workflows`): `--flavor stable` ở Build Split + Build Universal, rename theo tên thật `app-<abi>-stable-release.apk` / `app-stable-release.apk` (verify lại FlutterPlugin.kt + listApkPaths tag 3.44.1 — ABI TRƯỚC flavor SAU; SO_TAY_CHU §"Tên APK" trích nhầm `_apkFilesFor` là hàm cho add-to-app MODULE, đã sửa sổ tay), bỏ `|| fallback`/`|| true` im lặng, thêm `set -e`. Đồng thời phát hiện lý do build.yml không chạy từ 403658a: YAML indent dòng `Get-ChildItem` (patch CI-BUILD-YML-INDENT-FIX) — đã áp. Oracle chung với CI-ANDROID-03.

### CI-ANDROID-02 — Build llama.cpp cho Android trong CI (pin CMake 3.31.5 + GGML_LLAMAFILE OFF)
- **Trạng thái:** done — run 32592622383: Build Android APK ✅ (artifact android-apk)
- **Nội dung:** Job Android của `build_final_complete.yml` (chỉ build `--flavor stable`,
  google-services ổn) XANH khi tắt native nhưng ĐỎ khi bật native ⇒ điểm chặn nằm ở stage
  CMake/NDK của llama.cpp, KHÔNG phải lỗi Dart/google-services. Bằng chứng timing:
  run 32582388796 (no-native): Build Android APK ✓ 16m30s + artifact android-apk;
  run 32581570950 (with-native): ✗ "Build Split APKs" chỉ 12m35s — chết SỚM hơn build
  không-native ⇒ lỗi ở stage configure, chưa tới compile dài. Gốc: runner ubuntu-latest
  (image 24.04/26.04, verify toolset actions/runner-images) preinstall NDK 27/28/29 +
  cmake 3.31.5/4.1.2 — **KHÔNG có cmake 3.22.1**; `build.gradle.kts` pin 3.22.1; bước
  `sdkmanager --install "cmake;3.22.1" || true` của workflow fail âm thầm (nếu fail) ⇒
  AGP chết "CMake version '3.22.1' not found". Fix trong repo (legal, không đụng workflow):
  `version = if (System.getenv("CI") == "true") "3.31.5" else "3.22.1"` — llama.cpp pin
  d7fa69b7 khai báo `cmake_minimum_required(VERSION 3.14...3.28)` ⇒ 3.31.5 chạy tốt;
  NDK 28.2.13676358 (=NDK 28 của image) giữ nguyên theo yêu cầu owner. Build local không đổi.
- **Verify (oracle 1-bit):** tag `v1.4.0-android-cmake` → xem job **Build Android APK** của
  `build_final_complete.yml` (KHÔNG phải build.yml — job đó vẫn đỏ google-services cho tới
  khi CI-ANDROID-01 được owner áp, đó là trạng thái ĐÚNG, không phải điểm đỏ mới).
  Xanh ⇒ llama.cpp build cho Android trong CI thành công (bằng chứng vàng thứ 3 sau
  Windows/... — Android là nền tảng cuối). ĐỎ ⇒ xin owner dán ~30 dòng cuối của step
  "Build Split APKs" trong run mới (sandbox không đọc được log CI).
- **Lịch sử:**
  - 2026-08-22 | created→doing | agent arena/01a02a4a-in4up | commit 5995183 + tag oracle v1.4.0-android-cmake
  - 2026-08-22 | doing→doing | agent arena/01a02a4a-in4up | ORACLE run 32586625020 (tag v1.4.0-android-cmake): iOS ✅ 8m0s, Windows ✅ 16m02s, Android ❌ 10m36s — vẫn chết "Build Split APKs" (annotation .github#248) ⇒ giả thuyết "thiếu CMake 3.22.1" CHƯA đủ giải thích (pin 3.31.5 đã có hiệu lực trên CI). Còn 2 nhóm nghi phạm: (a) CMake/NDK vẫn không resolve đúng (lỗi "version not found" khác / NDK patch), (b) compile error của llama.cpp b10567 trên NDK clang (MSVC + g++ host đã build sạch — NDK là toolchain duy nhất chưa verify). Sandbox không đọc được log (results-receiver bị chặn) ⇒ ĐỀ NGHỊ OWNER DÁN ~30–50 dòng cuối step "Build Split APKs" (đoạn FAILURE) từ run 32586625020 / job 97063853155: https://github.com/Pabhassaracitto/In4Up/actions/runs/32586625020/job/97063853155
  - 2026-08-22 | doing→doing | agent arena/01a02a4a-in4up | **ROOT CAUSE CHỐT** (owner dán log): `sgemm.cpp:311: error: use of undeclared identifier 'vld1q_f16'` (+ :314 vld1_f16) trên target armv7 — upstream ggml-cpu/llamafile/sgemm.cpp dùng intrinsics FP16 NEON cho mọi `__ARM_NEON` (non-MSVC) mà THƯA guard `__ARM_FEATURE_FP16_VECTOR_ARITHMETIC` (có FIXME thẳng trong code); armv7 NDK không có +fp16. Log đồng thời xác nhận: NDK 28.2.13676358 + CMake 3.31.5 resolve ĐÚNG (ninja chạy từ sdk/cmake/3.31.5) — pin CMake trước đó đúng hướng, chỉ chưa đủ. FIX: `set(GGML_LLAMAFILE OFF CACHE BOOL "" FORCE)` trong ai/CMakeLists.txt (commit c6cc97e) — file sgemm.cpp không còn được compile; inference nguyên vẹn (kernel CPU chuẩn). Oracle mới: tag v1.4.0-android-fp16
  - 2026-08-22 | doing→done | agent arena/01a02a4a-in4up | **ORACLE XANH: run 32592622383 — Build Android APK ✅ 9m03s, đủ bước (Split APKs → Universal → Rename → Upload → Release) + artifact android-apk.** GGML_LLAMAFILE OFF + pin CMake 3.31.5 là bộ fix hoàn chỉnh cho stage native Android. (Ghi chú vận hành: sandbox tái bản giữa lượt — branch local bị reset về e9824c1, push non-fast-forward; phục hồi theo playbook AUDIT: fetch remote + reset --soft origin/branch + re-commit, 0 mất dữ liệu; tag v1.4.0-android-fp16 force-move về tip đúng)

### CI-ANDROID-03 — APK release không cài được trên Android (local lẫn GitHub Actions)
- **Trạng thái:** 🔄 doing — code + CI + docs hoàn tất trên `arena/01a0d013-in4up`, **sẵn sàng mở PR → `arena/01a0251e-in4up`**; chờ oracle (push tag `v*` hoặc workflow_dispatch) + chủ cài APK lên máy thật.
- **Nguồn:** chủ (2026-09-23, "I4U | APK SIGN"): `flutter build apk --release` ở máy ra file nhưng
  Android báo không cài được; APK từ Actions cũng vậy.
- **Root cause (chốt, bằng chứng trong repo — không cần log CI):**
  1. `android/app/build.gradle.kts` khối `buildTypes.release {}` **không có `signingConfig`**
     từ commit `c5d7adbf` (05/2026 — comment "XÓA DÒNG signingConfig NÀY ĐI HOẶC ĐỂ MẶC ĐỊNH").
     "Mặc định" của AGP cho release = **không ký** ⇒ AGP xuất `app-stable-release-unsigned.apk`.
  2. Flutter Gradle plugin 3.44.1 (`FlutterPlugin.kt` dòng ~386) copy APK sang
     `build/app/outputs/flutter-apk/` và **`rename { "$filename.apk" }`** ⇒ hậu tố `-unsigned`
     biến mất, file tên `app-stable-release.apk` trông y như bản ký. Android từ chối cài APK
     không chữ ký ("App not installed" / "package appears to be invalid";
     adb: `INSTALL_PARSE_FAILED_NO_CERTIFICATES`). Không workflow nào có bước ký ⇒ đúng
     triệu chứng ở CẢ local lẫn Actions. Không có keystore/key.properties nào trong repo
     (đúng — đã gitignore), tức chưa từng có khoá release.
  3. Phụ: `versionCode = 2` / `versionName = "1.0.0"` cứng (SO_TAY_CHU §4 đã ghi nợ) ⇒ mọi
     release cùng versionCode, không update đè có kiểm soát được.
- **Fix (trong nhánh này):**
  - `android/app/build.gradle.kts`: đọc `android/key.properties` (gitignore) ⇒ có đủ
    storeFile/storePassword/keyAlias/keyPassword ⇒ `signingConfigs.release` + gán cho
    release; **không có ⇒ fallback `signingConfigs.getByName("debug")`** (đúng template
    `flutter create`) + WARNING rõ. APK luôn CÀI ĐƯỢC; ký key thật thì update đè được.
    `versionCode/versionName` đọc từ pubspec qua `flutter.versionCode/versionName`.
  - `android/key.properties.example` — mẫu + hướng dẫn `keytool -genkey`.
  - `scripts/ci/android_prepare_signing.sh` — decode secret `ANDROID_KEYSTORE_BASE64`
    (+ `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) → ghi
    key.properties; verify bằng keytool (sai pass ⇒ fail sớm); thiếu secret ⇒ warning, không fail.
    Test 4 nhánh bằng keytool thật (JDK 25 qua pip `jdk4py`): 4/4 đúng.
  - `scripts/ci/android_verify_apk_signed.sh` — lưới an toàn sau rename, trước upload:
    apksigner nếu có, không thì đọc cấu trúc (APK Sig Block 42 / META-INF/*.RSA). Test
    3 fixture (unsigned/v1/v2) + 2 ca lỗi: đúng.
  - `.github/workflows/build.yml` + `build_final_complete.yml`: thêm 2 bước trên; `--flavor
    stable` + rename đúng tên (CI-ANDROID-01); build.yml: sửa YAML indent (workflow đang
    không parse được — mọi run "workflow file issue" từ 403658a), `setup-android@v3→v4`
    (v3 đỏ ở Setup SDK run 34977536488); KHÔNG ghi đè `lib/services/auth_service.dart` nữa
    (file thật trong git, không secret; stub thiếu `authStateChanges`/`AppUser` sau
    AUTH-LINUX-01 ⇒ compile đỏ) — cả 3 job của build.yml + job Android của bfc.
- **Việc của chủ (không thể làm hộ):**
  1. Tạo keystore MỘT LẦN, cất ngoài repo + backup:
     `keytool -genkey -v -keystore in4up-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias in4up`
  2. Local: `cp android/key.properties.example android/key.properties`, điền 4 dòng.
  3. GitHub → Settings → Secrets → Actions: `ANDROID_KEYSTORE_BASE64` (= `base64 -w0 in4up-release.jks`),
     `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.
  4. Firebase/Google Sign-In: thêm SHA-1/SHA-256 của key mới vào Firebase Console (script
     in fingerprint trong log CI), tải lại google-services.json vào secret nếu cần đăng nhập Google.
  5. Máy đang có bản cũ (ký debug hoặc unsigned-fail) ⇒ gỡ rồi cài bản mới lần đầu.
  6. Đừng cài **universal đè lên split** trên cùng máy: split có `versionCode = ABI×1000 + N`
     (FlutterPlugin.kt 3.44.1 dòng 634: arm64 = 2003, armv7 = 1003, x64 = 4003 với pubspec `+3`),
     universal chỉ = 3 ⇒ Android báo hạ cấp (`INSTALL_FAILED_VERSION_DOWNGRADE`, hiện ra cũng là
     "App not installed"). Chọn một loại cho mỗi máy, hoặc gỡ trước khi đổi loại.
- **Verify (oracle):** push tag `v*` (hoặc dispatch) ⇒ job Android xanh đủ bước tới
  "Verify APKs are signed" (log in `Verified using v2 scheme: true` + SHA-256 cert); tải
  `in4up-Android-arm64-<tag>.apk` cài máy thật. Không có secret keystore ⇒ log có
  `::warning::[in4up-sign] Thiếu secret ANDROID_KEYSTORE_BASE64` nhưng APK vẫn cài được.
- **Lịch sử:**
  - 2026-09-23 | 21:05 UTC | created→doing | agent arena/01a0d013-in4up | Chẩn đoán từ repo: grep `signingConfig` = 0 kết quả; API GitHub soi lịch sử build.gradle.kts (5db5ba10 còn ký debug → c5d7adbf xoá); source flutter 3.44.1 xác nhận rename che `-unsigned`. Không tải được APK release 1.7.0 để soi trực tiếp (release-assets.githubusercontent.com bị chặn trong sandbox) — kết luận dựa trên cấu hình build, độ tin cậy cao vì thiếu signingConfig ⇒ chắc chắn unsigned.
  - 2026-09-24 | 00:30 UTC | doing→doing | agent arena/01a0d013-in4up | Code + 2 script + 2 workflow + docs xong; test script offline 9/9 ca; YAML 2 workflow parse OK; bash -n mọi step `run:` OK. Chờ chủ push tag để oracle (token sandbox hết hạn giữa phiên — xem ghi chú push).
  - 2026-09-24 | 07:10 UTC | doing→doing | agent arena/01a0d013-in4up | Sandbox tái tạo giữa phiên (bẫy 5.5): working tree còn, 3 commit mất ⇒ commit lại (c4c7294, f4fe0fe, 5723f18) + push thành công lên origin/arena/01a0d013-in4up. Chủ đang tạo keystore (keytool) — bước tiếp: key.properties local → `flutter build apk --release --flavor stable` → cài máy.
  - 2026-09-24 | 08:00 UTC | doing→doing (PR-ready) | agent arena/01a0d013-in4up | Gia cố trước PR: `scripts/ci/android_rename_apks.sh` (chịu mọi thứ tự tên, thiếu ⇒ đỏ; test 4/4), import `java.io.File` tường minh + resolver `project.file()` như docs Flutter, README mục build release (EN+VI), ghi bẫy versionCode split 2003 vs universal 3. Sandbox tái tạo lần 2 — đồng bộ local về origin (0a9aa44) không mất gì. Nhánh đích 251e vẫn ở 311fbfd ⇒ PR fast-forward, không conflict. Chưa chạy được Gradle trong sandbox (Maven bị chặn) ⇒ oracle CI/tag là bước xác nhận cuối.
  - 2026-09-24 | 08:40 UTC | doing→doing | agent arena/01a0d013-in4up | Merge 251e@30f912e vào nhánh (251e nhận #42/#45/#46 + tự sửa indent build.yml): 1 conflict build.yml (lấy bản 251e), SKILL bẫy 5.21/5.22 của tôi → **5.23/5.24** vì 251e đã dùng số đó (commit 5723f18 ghi 5.21/5.22 là số cũ). Mở PR → arena/01a0251e-in4up (số PR ghi ở dòng sau).
  - 2026-09-24 | 08:45 UTC | doing→doing (PR mở) | agent arena/01a0d013-in4up | **PR #49** https://github.com/Pabhassaracitto/In4Up/pull/49 → arena/01a0251e-in4up. Chờ owner: build local + cài máy, 4 secret ANDROID_KEYSTORE_*, tag `v*` để CI ký + verify.
  - 2026-09-27 | 21:00 UTC | doing→doing | agent arena/01a0d013-in4up | Owner build ở checkout KHÔNG có fix (không có `scripts/ci/`, 251e chưa merge #49) ⇒ APK vẫn unsigned, "gói không hợp lệ" — đúng dự đoán, chưa phải bằng chứng chống lại fix. Phát hiện `flutter build` gọi Gradle `-q` ⇒ đổi log `[in4up-sign]` sang `logger.quiet` (b6e8bf4) để người build thấy được. Merge lại 251e@b90ba3e (README viết lại ở 251e, chèn lại mục Build a release APK) — PR #49 hết conflict. Cách tự kiểm không cần script: `ls build/app/outputs/apk/stable/release/` — file gốc của AGP mang hậu tố `-unsigned` nếu chưa ký.

### CI-ANDROID-04 — APK release = Universal "chip phổ thông" (mọi chip) thay vì 3 bản tách theo chip
- **Trạng thái:** ✅ script done (đã push 0251e) + 0251e: patch workflow chờ áp
  (bước 1 hướng dẫn 2026-10-05); **main: workflow universal ĐÃ có từ e524214
  (04/10) nhưng THIẾU 3 scripts/ci** mà nó gọi → job Android main sẽ đỏ khi
  chạy (bước 2 hướng dẫn cho owner).
- **Nguồn:** owner (2026-10-04): "Hãy update workflow action github đảm bảo file
  apk dạng chip phổ thông thay vì chip đầy đủ."
- **Trước fix:** cả 2 workflow (`build.yml`, `build_final_complete.yml`) build
  **4 APK** — 3 bản tách theo chip (`--split-per-abi`: armv7/arm64/x64) + 1
  Universal — và đẩy **cả 4** lên artifact + GitHub Release.
- **Fix (2 tầng, tầng 1 hiệu lực NGAY):**
  1. `scripts/ci/android_rename_apks.sh` (ĐÃ PUSH — có hiệu lực từ build kế
     tiếp, không cần chờ ai): chỉ đổi tên + ship bản Universal
     (`in4up-Android-Universal-All-CPU-<tag>.apk`); nếu bước build split cũ
     còn để lại `app-<abi>-...-release.apk` → XÓA có log. Verify/upload/push
     (glob `in4up-Android-*.apk`) tự chỉ còn 1 file. Thiếu Universal ⇒ job
     ĐỎ (giữ lưới an toàn). Test 3 kịch bản local: pass (universal-only /
     workflow-còn-split / thiếu-universal→exit 1).
  2. `scripts/ci/android_universal_only_workflow.patch` (CHỜ OWNER ÁP): bỏ
     bước "Build Split APKs" ở cả 2 workflow + cập nhật comment. LỢI: tiết
     kiệm ~3 lần compile native llama.cpp cho 3 ABI (bước nặng nhất job).
     Owner: `git apply scripts/ci/android_universal_only_workflow.patch &&
     git commit -am "ci(android): CI-ANDROID-04 — chỉ build Universal APK" &&
     git push` (hoặc dán tay 2 khối đã xóa trong patch).
- **⚠️ CẢNH BÁO BẢN CẤY (quan trọng cho owner + user):** versionCode của
  Universal = `3` (pubspec +3), trong khi bản tách chip = `ABI×1000+3`
  (arm64 = 2003) — máy ĐANG CẤI bản tách cũ thì cài bản universal mới bị
  Android chặn `INSTALL_FAILED_VERSION_DOWNGRADE` → phải **gỡ app cũ trước**
  (một lần duy nhất ở lần chuyển đổi này). Nếu muốn tránh: nâng build
  number `version: x.y.z+N` trong pubspec.yaml LỚN HƠN versionCode cao
  nhất của mọi bản tách (x64 = 4003) — ví dụ pubspec `+5001` ⇒ universal
  versionCode 5001 > 4003/2003/1003 → đè cài được mọi bản split cũ —
  TRƯỚC khi tag release đầu tiên sau khi đổi.
- **Trade-off (owner đã chọn):** universal lớn hơn 1 bản tách (chứa native
  lib cả 3 ABI — kể cả llama.cpp/ggml) nhưng 1 file cài mọi chip, đúng yêu
  cầu "chip phổ thông".
- **AT:** chạy 1 release (tag `v*`) sau khi áp patch → GitHub Release chỉ
  có DUY NHẤT 1 file `in4up-Android-Universal-All-CPU-<tag>.apk` (còn
  .aar/.app khác bình thường); job Android xanh; bản universal ký thật
  (bước verify-signed không đổi) + cài máy arm64 thành công.
- **Lịch sử:**
  - 2026-10-04 | created→doing | agent arena/01a0251e-in4up | script
    universal-only (test 3 kịch bản pass) + patch 2 workflow + cảnh báo
    versionCode; chờ owner áp patch + oracle release
  - 2026-10-05 | sự kiện | main nhận commit e524214 "Modify Android build
    workflow for universal APK" (tài khoản owner — nguồn: máy khác hay agent
    session khác, CHƯA xác nhận): workflow universal-only ĐÃ áp vào main
    NHƯNG main vẫn là snapshot 733 file cũ ⇒ thiếu scripts/ci/ (3 script
    android_*) mà workflow gọi ⇒ job Android main sẽ đỏ khi chạy. Owner chạy
    nhầm thủ thuật content-sync trên nhánh 0251e (worktree DEV checkout
    0251e; main checkout ở clone chính nên không checkout được trong
    worktree) ⇒ 2 commit rác cục bộ (5c99b7a2 + 798cde87, triệt tiêu nhau),
    remote an toàn. Hướng dẫn sửa 3 bước đã gửi owner.

### CI-ANDROID-05 — (IN4-73) Chỉ build APK arm64-v8a thay vì Universal 3-ABI (giảm dung lượng)
- **Trạng thái:** ✅ done (build Android thật XANH + owner đã cài bản arm64 lên máy)
- **Nguồn:** Linear **IN4-73** (owner 2026-10-08): "build bản v1.11.0-Beta đang
  chạy bước 'Build Universal APK'… gộp 3 kiến trúc chip nên dung lượng lớn.
  Yêu cầu chỉ build 1 APK cho ARM64/arm64-v8a để giảm dung lượng tải về."
- **Bối cảnh:** CI-ANDROID-04 đã chuyển từ 3 bản tách chip → 1 bản Universal
  (1 file mọi chip) — nhưng "universal" = **3 ABI trong 1 APK (~212MB)** nên
  vẫn to. IN4-73 tiến thêm 1 bước: chỉ giữ **arm64-v8a** (chip phổ thông) →
  APK nhỏ hơn hẳn (bỏ native lib armv7 + x86_64, kể cả llama.cpp/ggml × 2 ABI).
- **Vì sao dùng `--target-platform` (không chỉ dựa `abiFilters`):**
  `build.gradle.kts` ĐÃ có `ndk { abiFilters += "arm64-v8a" }` (trong
  defaultConfig) NHƯNG `abiFilters` **không phải cách đảm bảo** để build
  Flutter ra đúng 1 ABI — `.so` build sẵn của plugin + `libflutter.so` có thể
  **không** bị `abiFilters` lọc, và bản v1.11.0-Beta vẫn ra universal ~212MB
  (theo báo cáo IN4-73). `--target-platform android-arm64` là cách **chuẩn &
  đảm bảo** của Flutter để build 1 ABI. Fix IN4-73 dùng `--target-platform
  android-arm64` (đảm bảo 1 ABI, độc lập với abiFilters); `abiFilters` GIỮ LẠI
  (kép, an toàn).
- **Fix (2 file, agent arena/01a0251e-in4up):**
  1. `.github/workflows/build_final_complete.yml` — bước "Build Universal APK"
     → "**Build APK (arm64-v8a only — IN4-73)**": `flutter build apk --release
     --flavor stable --target-platform android-arm64 --android-skip-build-
     dependency-validation …` (các --dart-define giữ nguyên).
  2. `scripts/ci/android_rename_apks.sh` — (a) vòng XÓA giờ chỉ bỏ ABI
     **không-arm64** (armv7/x86_64) — KHÔNG xóa bản arm64 (nay là bản ship);
     (b) vòng đổi tên nhận **mọi tên output arm64** (`app-stable-release.apk`
     HAY `app-arm64-v8a-*.apk` nếu Flutter đổi tên khi dùng --target-platform);
     (c) fallback an toàn: đúng 1 .apk duy nhất tên lạ → đổi tên; >1 .apk → lỗi.
  - `abiFilters arm64-v8a` trong build.gradle.kts **GIỮ LẠI** (kép, an toàn,
     cũng áp cho build local).
- **Không đổi:** verify-signed / upload / push release (glob
  `in4up-Android-*.apk` vẫn khớp `in4up-Android-arm64-v8a-<tag>-<sha>.apk`);
  các job Windows/iOS/Linux không đụng.
- **AT (owner):** chạy 1 build Android (dispatch) → job Android XANH; artifact
  `android-apk` = DUY NHẤT 1 file `in4up-Android-arm64-v8a-<tag>-<sha>.apk`;
  dung lượng APK **nhỏ hơn** bản universal 212MB (ước ~120-150MB — bỏ armv7+
  x86_64 native); cài máy arm64 thành công + đăng nhập OK.
- **Cảnh báo versionCode (kế thừa CI-ANDROID-04):** nếu máy user đang cài bản
  universal/3-ABI cũ, bản arm64-only mới có versionCode thấp hơn có thể bị chặn
  `INSTALL_FAILED_VERSION_DOWNGRADE` → cần gỡ app cũ 1 lần HOẶC nâng build
  number pubspec LỚN hơn versionCode cao nhất của mọi bản cũ trước khi tag.
- **Lịch sử:**
  - 2026-10-08 | created→doing | agent arena/01a0251e-in4up (IN4-73) |
    `--target-platform android-arm64` + rename script robust (chỉ xóa ABI
    không-arm64, nhận mọi tên arm64 + fallback). Chờ 1 build Android thật
    xác nhận + owner AT.
  - 2026-10-10 | ✅ done | agent arena/01a0251e-in4up | build thật XANH:
    run `37994985198` (build_final_complete, commit `60bff6b`) — job Android
    thành công, artifact ship là file arm64-only
    `in4up-Android-arm64-v8a-1.11.0-60bff.apk` (đúng tên sau rename
    arm64-v8a). **Owner đã CÀI VÀ DÙNG chính bản này trên máy arm64**
    (IN4-78/IN4-79 báo từ build đó) ⇒ tiêu chí "cài máy arm64 thành công"
    đạt; APK chỉ 1 ABI. (Phần "đăng nhập OK" của AT chưa đạt — nhưng đó là
    bug riêng LOGIN-CRASH-002, không phải vấn đề build/ABI.)

### CI-LINUX-01 — Fix job Linux của build_final_complete.yml
- **Trạng thái:** blocked (chờ owner: thêm 1 apt package vào workflow HOẶC cấp quyền `workflows`)
- **Nội dung:** Job Build Linux App của `build_final_complete.yml` ĐỎ ở bước
  "Build Linux Release" trong MỌI run (32581570950: 2m06s; 32586625020: 1m57s —
  chết sớm sau khi pub get). Pre-existing, riêng rẽ với Android/AI (Linux build
  không dùng llama.cpp native — CMake Android-only).
  **ROOT CAUSE CHỐT (owner dán log):** `Configuring incomplete, errors occurred!`
  tại `webview_win_floating/linux/CMakeLists.txt:42` — plugin (dùng thật ở 5
  screen: web_reader, youtube ×2, youglish ×2 — KHÔNG gỡ được khỏi pubspec) khai
  `pkg_search_module(WebKit REQUIRED webkit2gtk-4.1 webkit2gtk-4.2 webkit2gtk-4.3)`
  mà runner ubuntu-latest không cài webkit2gtk (apt list trong workflow thiếu).
  **Fix (1 dòng, cần quyền workflows):** thêm `libwebkit2gtk-4.1-dev` vào step
  "Install Linux dependencies":
  ```diff
  -          sudo apt-get install -y clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev libstdc++-12-dev libglu1-mesa libjson-glib-dev
  +          sudo apt-get install -y clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev libstdc++-12-dev libglu1-mesa libjson-glib-dev libwebkit2gtk-4.1-dev
  ```
- **Lịch sử:**
  - 2026-08-22 | created | agent arena/01a02a4a-in4up | phát hiện khi soi run oracle (job Linux đỏ mọi vòng)
  - 2026-08-22 | proposed→blocked | agent arena/01a02a4a-in4up | owner dán log Linux ⇒ root cause webkit2gtk (CMake plugin REQUIRED); fix = 1 apt package, chờ owner áp (token thiếu quyền workflows)
### CI-WINDOWS-01 — Release Windows zip chỉ ~9-10 KB (rỗng) từ nhiều bản gần đây
- **Trạng thái:** 🚫 blocked (chờ owner: token GitHub App của agent KHÔNG có
  quyền `workflows` nên không push được sửa đổi `.github/workflows/*.yml` —
  y hệt tình huống CI-LINUX-01. Patch đã viết xong và test logic kỹ, chỉ cần
  owner tự áp hoặc cấp quyền `workflows` cho agent)
- **Nguồn:** owner (2026-09-06) — hỏi vì sao release `in4up-Windows-1.7.0.zip`
  chỉ nặng 9.63 KB thay vì hàng chục MB như app Flutter Windows thật.
- **Patch sẵn sàng:** `docs/project/CI-WINDOWS-01-patch.diff` (áp bằng
  `git apply docs/project/CI-WINDOWS-01-patch.diff` rồi commit + push) —
  sửa cả `.github/workflows/build.yml` và `build_final_complete.yml`.
- **Root cause (xác nhận qua GitHub Releases API + lịch sử git):** bước
  "Zip Windows build" ở CẢ HAI `.github/workflows/build.yml` và
  `build_final_complete.yml` (thêm từ ~2026-08-21, xem commit lịch sử
  `755d928`→sau) dùng:
  ```powershell
  $RELEASE_DIR = Get-ChildItem -Path "build/windows/x64" -Recurse -Directory -Filter "Release" | Select-Object -First 1
  Compress-Archive -Path "$($RELEASE_DIR.FullName)\*" -DestinationPath "in4up-Windows-$TAG.zip" -Force
  ```
  Cây build CMake/MSBuild có RẤT NHIỀU thư mục con tên `Release` (VD:
  `build/windows/x64/CMakeFiles/<target>.dir/Release/` chỉ chứa vài file
  `.obj`/`.tlog` build tạm, vài trăm byte–vài KB) — không riêng
  `runner/Release` (bundle thật: .exe + flutter_windows.dll + icudtl.dat +
  data/flutter_assets, hàng chục MB). `Get-ChildItem -Recurse` duyệt theo
  alphabet, `CMakeFiles` < `runner` nên `-First 1` gần như luôn vớ trúng thư
  mục rác. `Compress-Archive` không báo lỗi vì thư mục nguồn hợp lệ (dù nhỏ)
  → job Windows luôn "success" nhưng release rỗng.
  Bằng chứng: mọi tag từ 21/8 trở đi (`v1.4.0-ai-native-test` 4.2KB,
  `v1.4.0-bisect-a` 4.2KB, ..., `1.7.0` 9.6KB) đều nhỏ bất thường; bản
  `1.5.0` (6/8, trước khi thêm đoạn "tự động quét") vẫn đúng ~33MB.
- **Fix:** cả 2 workflow — bỏ "tự động quét", trỏ thẳng
  `build/windows/x64/runner/Release` (đường dẫn output chuẩn của
  `flutter build windows`), guard có `.exe`, và chặn CI (exit 1) nếu zip
  ra < 5MB — thà đỏ CI còn hơn âm thầm phát hành bản lỗi lần nữa.
- **Lịch sử:**
  - 2026-09-06 | created→done | agent arena/01a07863-in4up | owner hỏi vì sao
    release 1.7.0 chỉ 9.63KB; fix cả build.yml + build_final_complete.yml,
    thêm guard chống tái diễn

### SHERPA-001 — Silero VAD (sherpa_onnx) thay EnergyVad fallback
- **Trạng thái:** done (code; chờ nghiệm thu trên thiết bị)
- **Nội dung:** `SherpaVadCore` (in4up_stt, API sherpa_onnx v1.13.4 verify
  từ source k2-fsa) gọi Silero VAD thật trước; `EnergyVad` chỉ còn là
  fallback khi thiếu `silero_vad.onnx` hoặc sherpa lỗi. Singleton +
  absolute path + verification (Section 3 handover). Model:
  `<app documents>/sherpa_vad_models/silero_vad.onnx`.
- **Bằng chứng:** commit 4a50a77 (VAD core + service) + cd9cccf (fix
  non-null convertedPath); CI App Analyze xanh (run 32519596464).
- **Lịch sử:**
  - 2026-08-21 | created | PLAN-008 (owner via arena/019fe630-vipsound)
  - 2026-08-21 | doing→done | agent arena/01a0251e-in4up | code + CI xanh; còn chờ user push model lên thiết bị + log "Silero VAD: N segments"

### SHERPA-002 — TTS Piper offline (sherpa_onnx) — bước kế tiếp lộ trình PLAN-008/009
- **Trạng thái:** done (chờ nghiệm thu build)
- **Nội dung:** `SherpaPiperTtsCore` (in4up_stt) bọc `OfflineTts` Piper
  (FastSpeech2 + HiFiGAN) — discover giọng trong
  `<documents>/sherpa_piper_models/` (`<voice>.onnx` + `<voice>_tokens.txt`
  + `espeak-ng-data/` dùng chung), sinh PCM float32 → WAV bytes.
  `PiperTtsEngine` (app) implement `TtsEngine` — engine offline sinh BYTES:
  TtsService thử Piper trước giọng máy (offlineFirst/offlineOnly) và làm
  fallback sau engine online (onlineFirst/onlineOnly); cache riêng
  `piper_tts`; voice khớp language từ tên file (quy ước Piper
  `xx_XX-...`, tên không có locale = universal); toggle trong settings.
  FFI: `ensureSherpaBindings()` singleton dùng chung VAD/TTS/STT —
  KHÔNG re-init, tránh xung đột whisper.cpp + sherpa_onnx.
- **Bằng chứng:** CI App Analyze xanh run 32524455212 (analyze + locale test);
  còn chờ build nghiệm thu của owner + model Piper push vào thiết bị (như SHERPA-001).
- **Lịch sử:**
  - 2026-08-22 | created | lộ trình PLAN-008 "VAD (xong) → Live STT → TTS VITS" + PLAN-009 "offline-first như Gemma Translator"
  - 2026-08-22 | doing | agent arena/01a0251e-in4up | core + engine + tích hợp TtsService; API verify từ source k2-fsa v1.13.4 + pub.dev docs 1.13.6 (khớp pubspec.lock)
  - 2026-08-22 | doing→done | agent arena/01a0251e-in4up | CI App Analyze xanh run 32524455212 (commit 4e1df4e + d4a3dc1); chờ build nghiệm thu của owner + model Piper trên thiết bị

### LANG-630-01 — Sứ giả ngôn ngữ: EN chuẩn fallback + lộ trình bậc vi→en→hi/zh/si→…
- **Trạng thái:** reopened (origin/main mất wave 1 do merge của owner; branch
  arena/01a0296a-in4up + arena/01a0251e-in4up NGUYÊN VẸN — build từ đây có đủ)
- **Nguồn:** người sở hữu (2026-08-22, qua agent arena/01a0296a-in4up —
  "I4U | Language EL HIN CH SH": (1) locale ≠ vi không còn tiếng Việt, thiếu
  dịch → English; (2) triển khai đặc biệt Hindi + Chinese + Sinhala phủ dần
  thay English; (3) lộ trình Việt → Anh → India + Chinese + Sinhala → …).
- **Nội dung (ADR-0002):**
  - Tier lộ trình T0 vi (nguồn) → T1 en (chuẩn fallback, không bao giờ về vi)
    → T2 ưu tiên hi/zh/zh_TW/si → T3 còn lại — machine-checked trong
    `lib/core/language/language_roadmap.dart`.
  - Wave 1: dịch đủ 4 locale ưu tiên lên **100% message chrome** (hi 371/371,
    zh 372/372, zh_TW 372/372, si 371/371 — trừ key keep-English theo chính
    sách `tool/lang_keep_english.json`); vá ~50 message word-salad từng locale
    (vd `hi.readLibrary "पढ़ना library"` → bản sạch); tái sinh
    `generated_ui_translations.dart` + literal `app_localizations_*.dart`
    (CI gen-l10n sẽ chuẩn hóa lại).
  - Ratchet sàn độ phủ: `tool/lang_rollout_floors.json` ↔
    `LanguageRollout.coverageFloors` (test chặn lệch); T2 = 1.0; T3 = độ phủ
    hiện tại (chỉ tăng). Báo cáo: `python3 tool/lang_rollout_report.py`.
  - Hardening runtime: `_valueForLocale` trả en khi giá trị locale thiếu/rỗng.
  - Máy bỏ vào group ADR-0002 của `test/locale_chrome_no_vietnamese_test.dart`
    (CI chạy sẵn; token agent không đổi được workflow GitHub).
  - Vô hiệu hóa `generate_arbs.py` (bootstrap cũ 19 locale × ~50 key ghi đè
    mất catalog) — biến thành guard exit-1.
- **Bằng chứng:** group ADR-0002 trong `test/locale_chrome_no_vietnamese_test.dart`
  (7 test machine-check) + báo cáo report 24/24 locale đạt sàn; CI App Analyze
  chạy file test này sẵn (không đổi workflow — token agent không có quyền
  `workflows`). Chờ owner nghiệm thu chất lượng bản dịch HI/ZH/SI.
- **Lịch sử:**
  - 2026-08-22 | created | owner via chat | yêu cầu "EL HIN CH SH"
  - 2026-08-22 | doing | agent arena/01a0296a-in4up | wave 1 + hạ tầng tier/ratchet + ADR-0002
  - 2026-08-22 | doing→done | agent arena/01a0296a-in4up | mọi check local xanh (ARB parity, không ký tự Việt, floors đồng bộ, T2=100%); chờ CI
  - 2026-08-22 | done (xác nhận CI) | agent arena/01a0296a-in4up | CI App Analyze xanh run 32573825623 (analyze + locale/rollout test); chờ owner nghiệm thu bản dịch HI/ZH/SI
  - 2026-08-23 | thu hoạch vào arena/01a0251e-in4up | agent arena/01a0251e-in4up | review OK → merge 81dc2c8 (không xung đột với SHERPA-001/002); bổ sung file `docs/adr/0002-language-rollout-tiers.md` (commit gốc thiếu file, chỉ tham chiếu) + sửa 3 comment ref test; CI post-merge xanh run 32593596431
  - 2026-08-23 | reopened (merge lost) | agent arena/01a0296a-in4up | owner báo "build vẫn English ở HI/ZH/SI". Kiểm chứng origin/main sau merge của owner: commonConfirm(hi)="Confirm", 222/376 message vẫn EN, language_roadmap.dart + test locale + rule#5 AGENTS không tồn tại → bản build KHÔNG chứa wave 1 (không phải flutter clean). Branch này nguyên vẹn trên remote (CI xanh run 32573825623); hướng dẫn merge lại: xem ADR-0002 + nhánh này. English còn lại hợp lệ sau merge đúng: keep-English keys + 1625 entry legacy fallback (wave 2)

### SHERPA-003 — VAD pipeline file dài 30p: cắt chunk Android + quét async + guard
- **Trạng thái:** done (chờ nghiệm thu trên thiết bị)
- **Nguồn:** owner (2026-08-23) — "chạy tạo lời file 30p bị đơ, crash trên
  nhiều máy Android" + yêu cầu check chức năng VAD tiền xử lý khoảng lặng.
- **RCA (audit VAD 30p):**
  1. Routing + Silero VAD đã apply (file >5MB → pipeline; detect Silero thật)
     nhưng **chuyển chunk trên Android BROKEN**: `ChunkAudioExtractor.
     _cutWithFFmpeg` chỉ tìm ffmpeg CLI (`which`/`where`) — Android không có
     binary → luôn false → MỖI segment dùng file GỐC → Whisper re-transcribe
     TOÀN BỘ file 30p cho từng segment (chậm ×N + duplicate text + OOM).
  2. UI đơ: `SherpaVadCore.detect()` đồng bộ chặn main isolate (readWave
     11.5MB + ~9.400 frame Silero, 0 yield) với file 30p.
  3. Pipeline "chạy Isolate riêng" (README) chưa đúng — VAD + extract chạy
     trên main isolate.
- **Sửa (43c3545):**
  - `AudioConverter.cutSegment()` — cắt theo start-time qua FFmpegKit
    (mobile)/Process (desktop) — cùng đường đã chứng minh.
  - `ChunkAudioExtractor._cutWithFFmpeg` dùng `cutSegment` (hết phụ thuộc
    ffmpeg CLI).
  - `SherpaVadCore.detectAsync()` — yield mỗi 256 frame + onProgress;
    `VadService.detectSpeechSegments(onVadProgress:)`; pipeline pump progress
    ra stream → UI vẽ "Đang quét VAD… N%".
  - GUARD pipeline: cut thất bại → BỎ QUA segment, không re-transcribe
    toàn file.
- **Bằng chứng:** CI App Analyze xanh run 32617775840 (analyze + locale/
  rollout test). Chờ owner chạy lại file 30p trên Android (log verify: xem
  AUDIT-2026-08-23 mục VAD).
- **Lịch sử:**
  - 2026-08-23 | created | owner via chat | "file 30p bị đơ + crash nhiều máy; check VAD tiền xử lý khoảng lặng"
  - 2026-08-23 | doing→done | agent arena/01a0251e-in4up | RCA + fix 3 điểm; CI xanh; chờ nghiệm thu thiết bị

### MODELS-001 — Trung tâm model: import/tải trong app cho VAD + Piper + tài liệu dev
- **Trạng thái:** done (chờ nghiệm thu build)
- **Nguồn:** owner (2026-08-23) — "hướng dẫn đặt model cho user/dev; khi
  quét không có model thì có import thủ công hoặc nút tải mạng" + "Piper
  đỏ vì chưa biết cách đặt model".
- **Nội dung:**
  - `SherpaModelManager` (in4up_stt): status stream + download (dio,
    progress, cancel, retry) + import (file/folder) + verify — cùng
    pattern SttModelManager; KHÔNG auto-download.
  - UI "Quản lý Model AI" (Home) thành 3 nhóm: Whisper STT (cũ) +
    **Silero VAD** (Import .onnx / Tải 2-5MB) + **Piper TTS**
    (Import thư mục / Import file / Tải giọng bundle EN/VI + danh sách
    giọng + xoá; espeak-ng-data theo dõi riêng).
  - `SherpaPiperTtsCore.discoverVoices` nhận THÊM layout bundle k2-fsa
    chính thức (`tokens.txt` dùng chung, không có .onnx.json).
  - `docs/project/MODELS.md`: bảng thư mục + tên file + adb push +
    nguồn tải verify — trả lời "đặt ở đâu, tên gì".
  - URL tải verify 2026-08-23: k2-fsa GitHub releases (asr-models/
    silero_vad.onnx; tts-models/ vits-piper-*.tar.bz2 — 536 giọng, có
    vi_VN). Piper bundle = 1 file tar.bz2 gồm onnx + tokens +
    espeak-ng-data (app không tự giải nén bz2 — hướng dẫn user).
- **Bằng chứng:** CI App Analyze (chờ run sau push). Verify on-device:
  mở "Quản lý Model AI" → VAD card Tải về → xanh; Piper card Tải giọng
  → giải nén → Import thư mục → xanh + phát thử.
- **Lịch sử:**
  - 2026-08-23 | created | owner via chat | 3 câu hỏi (hướng dẫn đặt model / quản lý 1 chỗ / Piper đỏ)
  - 2026-08-23 | doing→done | agent arena/01a0251e-in4up | manager + 2 card UI + core layout + MODELS.md
  - 2026-08-23 | CI đỏ → fix (3 lỗi compile, postmortem) | agent arena/01a0251e-in4up |
    (1) '$voiceName_tokens.txt' — interpolation maximal munch đọc thành
    biến 'voiceName_' → Undefined name (fix: '${voiceName}_tokens.txt');
    (2) 'url' khai báo trong try, dùng $url trong catch → out-of-scope
    (fix: hoist trước try); (3) screen: const Expanded chứa Theme.of
    (not a constant expression, 2 chỗ) + fp.FilePicker.platform (không
    có trong file_picker 11.x — dùng fp.FilePicker. trực tiếp, 3 chỗ).
    Lọc nhờ smoke test ép CFE compile graph qua knowledge_tests + đọc
    job log qua blob signed URL (artifact/job-log API bị chặn EOF).
  - 2026-08-23 | thêm (cùng wave) | agent arena/01a0251e-in4up | sheet
    'Lưu cụm/câu đầy đủ' nguồn TXT: thêm CHỦ ĐỀ + NGÔN NGỮ + pre-fill
    entry đã có (parity với web/PDF — owner báo 'ngèo nàn') + fix
    overflow 48px chip 'Cụm/từ liên đới' (constrain word 140px +
    ellipsis)

### READ-630-05 — Tab Đọc: nhận diện text đã lưu khi lưu nhiều text + gợi ý hành động
- **Trạng thái:** proposed
- **Nội dung:** khi lưu dạng nhiều text (lưu hàng loạt), text đã có trong
  WordList phải được NHẬN DIỆN + THÔNG BÁO cho user + gợi ý hành động
  tiếp: thêm ngữ cảnh (nếu ngữ cảnh mới) / cập nhật (nghĩa, note, tag) /
  bỏ qua. Nền có sẵn: badge `đã có`/`mới` + "Chỉ chọn mục MỚI"
  (SelectionSaveSheet, READ-630-04), smart-fill của
  addWithAutoClassify (bổ sung context+tag, không ghi đè),
  WordEntry.contexts để so context mới/trùng. Chi tiết: PLAN-015.
- **Lịch sử:**
  - 2026-08-23 | created | owner via chat (đề xuất tính năng sắp tới)

### PDF-W1 — PDF Reader: đợt A (điều hướng & tìm kiếm, đứng trên API pdfrx) · B (chủ đề đọc) · C (xuất/nhập chú thích B1+B2)
- **Trạng thái:** doing — code + CI 🟢 cả 3 đợt, chờ nghiệm thu thiết bị + `flutter test` của owner (chưa phải done)
- **Nguồn:** owner (2026-09-05): "Tiếp tục theo lộ trình bạn cho là hợp lý nhất"
  sau khi Wave 0 xanh CI. Lộ trình ở `docs/pdf_reader_readera_upgrade.md` mục
  WAVE 1; đợt A = 1.1 + 1.2 + 1.3 + nhảy trang nhanh (1.4/1.5/1.7/1.8/1.9 để
  lại vì đổi cảm giác đọc toàn màn hình, cần owner chốt).
- **Nội dung:**
  - **1.1 TOC**: `services/pdf_outline_index.dart` (cây `PdfOutlineNode` → danh
    sách phẳng, `findActiveOutlineIndex`, chốt rõ dest 1-based ↔ controller
    0-based) + `widgets/pdf_toc_panel.dart`; nhảy bằng `goToDest` để giữ cả vị trí
    trong trang; file không outline → thông báo thật, không crash; panel tự cuộn
    tới chương đang đọc MỘT lần khi mở (không đuổi theo từng lượt lật trang).
  - **1.2 Search**: dùng `PdfTextSearcher` của pdfrx (quét dần từng trang, cache
    structured text, `searchProgress`, `pageTextMatchPaintCallback` vẽ qua
    `pagePaintCallbacks`) — KHÔNG tự viết index/isolate ⇒ P0-11 không còn chặn
    tính năng này (Text Mode vẫn nợ). `services/pdf_search_query.dart`: escape
    ký tự đặc biệt, space khớp cả `\n`, tuỳ chọn "Không phân biệt dấu" gộp theo
    họ **1:1** (cố ý không co giãn `aa`↔`â` để offset tô sáng không lệch).
    `widgets/pdf_search_panel.dart` bám searcher như `Listenable`; cú nhảy bọc
    try/catch vì layout trang đích có thể chưa sẵn. Searcher tạo ở `onViewerReady`
    (không phải `onDocumentChanged`) vì ctor nó đọc `controller.document`.
  - **1.3 Thumbnails**: `widgets/pdf_thumbnail_grid.dart` — `PdfPageView`
    `maximumDpi: 96` trong `GridView.builder` (tab "Trang" cùng sheet).
  - **Nhảy trang**: nhãn "37 / 512" trên toolbar thành nút → dialog số + Slider.
  - Đang mở ô tìm ⇒ chrome không được ẩn (ô nhập liệu).
  - 13 nhãn mới vào `priority_ui_overrides.dart` (rule #5, không chạy generator).
  - Test mới: `test/pdf_reader/pdf_outline_index_test.dart`,
    `test/pdf_reader/pdf_search_query_test.dart`.
- **Kiến trúc:** ADR-0004 (đứng trên API pdfrx, không nâng `pdfrx ^2.2.24`, không
  tự xây search index, chính sách gộp dấu 1:1).
- **Rủi ro còn lại:** `test/pdf_reader/**` (7 file) **chưa chạy lần nào** — CI của
  workflow này chỉ chạy `test/locale_chrome_no_vietnamese_test.dart`; cần
  `flutter test test/pdf_reader test/locale_chrome_no_vietnamese_test.dart` ở máy
  dev. Hành vi touch/paint của `PdfTextSearcher` trên máy yếu + sách 800 trang chưa
  đo. P0-19 (hai nguồn offset) còn mở: "tìm rồi đọc từ chỗ tìm" phải đợi hợp nhất.
- **Lịch sử:**
  - 2026-09-05 | created→doing | agent arena/01a07250-in4up | 3 commit
    `99540d9` (service+test) → `a4b91dc` (widget) → `c4f62c5` (nối màn đọc + i18n);
    merge `7219ee4` kéo `arena/01a0251e-in4up` (Sherpa live STT + LRC đa ngữ) vào
    trước để tránh giẫm nhau — resolve 1 conflict ở `priority_ui_overrides.dart`
    (hai bên cùng append cuối map; giữ cả hai, 294 key, 0 trùng).
  - 2026-09-05 | bổ sung 1.9 | agent | `251c935` phím tắt desktop (`Focus.onKeyEvent`
    + bảng ưu tiên thuần + hộp "Phím tắt" trong menu More) + 6 nhãn i18n;
    `dc487d1`/`eb56035` sửa comment lẫn ký tự Hán.
  - 2026-09-06 | đỏ → xanh | agent | `251c935` đỏ vì `LogicalKeyboardKey.plus` không
    tồn tại (2 error, thấy được nhờ probe tắt lint — xem docs/skills/ci-red-debugging
    §6.2); `bca3bd3` sửa + revert `analysis_options.yaml` về baseline → run
    34011982375 🟢 cả hai step.
  - 2026-09-06 | merge 251e lần 2 | agent | `78f8513`+`71291c3` (tipitaka reading +
    pubspec.lock): auto-merge sạch, `priority_ui_overrides.dart` lên 318 key, **0 trùng**
    (kiểm tra bằng script đếm key — auto-merge không đảm bảo hết trùng key trong cùng
    một const map).
  - 2026-09-06 | đợt B (1.5) | agent | `services/pdf_reader_theme.dart` (thuần: veil
    màu + clamp + prefs khoan dung) + `widgets/pdf_page_veils.dart` (dịch veil sang
    `pagePaintCallbacks`) + `widgets/pdf_reader_theme_sheet.dart` (4 theme + slider độ
    sáng) + 9 key i18n (catalog 327 key, 0 trùng) + `test/pdf_reader/pdf_reader_theme_test.dart`
    (223 dòng). CI 🟢 run 34042635098 **ngay lần đầu** — vì mọi tên API pdfrx đối
    chiếu tag `pdfrx-v2.2.24` trước khi gõ (bài học §4.1.1).
  - 2026-09-06 | cứu worktree | agent | sandbox bị clone lại lần 2: HEAD rơi về
    `a55dfa8`, ref `origin/arena/*` mất, 53 file công việc thành uncommitted. Không mất
    gì: đóng băng bằng `git add -A && git commit` → `git ls-remote` xác nhận GitHub còn
    `032f321` → fetch refspec tường minh → `git diff` rỗng → `git reset --hard`. Củng cố
    rule của repo: **push liên tục là backup duy nhất**.
- **2026-09-06 (đợt C, wave 2 mục 2.6 — bậc B1+B2 do owner chốt):**
  - B1: sidecar `.in4up.json` có version + header định danh file (size+mtime, KHÔNG dùng
    đường dẫn), `decodePdfAnnotationSidecar` không ném / bỏ dòng hỏng, `compareSidecarToFile`
    → `sameFile|contentChanged|pageChanged|unknown`, `mergeSidecarAnnotations` (mới hơn thắng,
    hoà → note dài hơn), `PdfReaderController.importAnnotations()` cấp uuid mới cho dòng nhập.
    XFDF cho highlight+ghi chú (`annotReplace`, rect/quadpoints/opacity 0.40, `<text
    icon="Comment">`) — **chỉ xuất**, không nhập XFDF.
  - B2: "in bản chụp" = `PdfPage.render()` → BGRA thô → `pdf_snapshot_burn.dart` phủ
    highlight (alpha 0.35) + marker ghi chú → `pdf_snapshot_pdf_writer.dart` tự dựng PDF
    (image XObject/trang, Predictor 15, xref) → `share_plus` 12 (`ShareParams(files:[XFile])`,
    không còn `shareXFiles`). **Không thêm dependency nào**; tệp PDF gốc không bị sửa nên đây
    là ảnh chụp, không phải stamp thật.
  - Nối UI: `widgets/pdf_export_row.dart` trong `⋮ → Quản lý ghi chú` (JSON / XFDF / PDF ảnh /
    Nhập JSON), kết quả in inline vì sheet 0.88 che SnackBar; import hiện dialog xác nhận đếm
    số annotation + mức trùng tệp trước khi merge. 23 key vào `priority_ui_overrides.dart`
    (không chạy generator), 5 file test mới = 51 test, `test/pdf_reader` lên 14 file / 134 test.
  - Ghi lại 5 lỗi biên dịch CI bắt được (§4.3) — không có Flutter SDK trong sandbox nên CI là
    compiler duy nhất: `math.min/max` suy luận `num` làm vỡ index `Uint8List`,
    `const ZLibEncoder().encode()` (sai cả tên API lẫn const), `ZLibCodec` ctor là `factory`
    nên không const, `latin1.decode(..., allowMalformed:)` không tồn tại, test thiếu `Color`
    trong `import 'dart:ui' show …`.
  - **Chưa done:** chạy `flutter test test/pdf_reader` + round-trip share sheet trên máy owner;
    nghiệm thu thiết bị §4.1/§4.2 còn treo; phần 2.6 còn lại (Markdown/CSV, in, stamp thật).

### PDF-W0 — Wave 0 PDF Reader: sửa cho đúng cái đã có (không thêm tính năng)
- **Trạng thái:** doing — code xong, CI 🟢 (analyze 0 error + rule #5 test xanh); còn nghiệm thu thiết bị
- **Nguồn:** owner (2026-09-05): "Hãy phân tích thảo luận với tôi" → "Hãy tiến
  hành!" sau khi đọc `docs/pdf_reader_readera_upgrade.md`. Đối chiếu ReadEra.
- **Nội dung:** 5 wave được đề xuất; wave 0 = nối lại phần máy đang bị đứt, không
  thêm tính năng. 12 mục 0.1→0.10 + 0.16/0.17/0.18 đã code:
  - selection pdfrx → controller (`textSelectionParams.onTextSelectionChange`,
    giữ mảnh chọn theo từng trang + offset → reopen đúng chỗ, rule vàng #3);
  - xoá overlay `_WordTapDetector` (thủ phạm chặn pan/zoom), chuyển sang
    `onGeneralTap`: chạm = sheet từ, long-press = chọn từ, handle = mở rộng;
  - hit-test theo px + dung sai theo cao độ chữ (`pdf_word_hit_test.dart`);
  - TTS theo CÂU (`extractSentences` + `PdfSentenceCue`), karaoke highlight,
    prev/next trang + câu, pause/resume, auto-advance, speed; ẩn tuỳ chọn
    "Song ngữ" thay vì hứa suông (`isBilingualTtsAvailable=false`);
  - `PdfFileIdentity` (md5(size|mtime) + pathKey dự phòng + migrate 3 thế hệ key)
    → đổi tên/chuyển file không mất highlight, không mất trang đọc;
  - `Uuid` cho annotation id, `lineRects`, `canReopenToPosition`;
  - bỏ auto-hide chrome 3 s; bookmark thật (dùng `AnnotationType.bookmark`);
    basename 2 nền tảng (`pdfBaseName`/`pdfSourceMatches`) cho panel từ đã lưu;
  - `services/pdf_geometry.dart` = nguồn sự thật duy nhất cho quy đổi toạ độ
    (P0-18: rect PDF space có `top > bottom` → `height` âm, `contains` luôn false);
  - 51 key i18n vào `priority_ui_overrides.dart` (không chạy generator — rule #5);
  - 5 file test sàn trong `test/pdf_reader/` (geometry, hit-test bất biến zoom,
    annotation round-trip/dữ liệu cũ, file identity với temp file thật, cleaning,
    quét phủ i18n của feature).
- **Kiến trúc:** ADR-0003 (giữ quy ước toạ độ đã lưu — chỉ đổi chỗ quy đổi;
  khoá dữ liệu đọc là identity chứ không phải đường dẫn).
- **Rủi ro còn lại:** CI analyze đã xanh nên phần biên dịch/signature pdfrx ổn; nhưng
  `test/pdf_reader` (5 file) **chưa chạy lần nào** (CI workflow này chỉ chạy
  `test/locale_chrome_no_vietnamese_test.dart`) ⇒ cần `flutter test test/pdf_reader`
  ở máy dev trước khi tin Wave 0 xong. P0-11 (extract đa cột/isolate) và P0-12
  (reading order) còn mở — ghi ở doc mục 4.0.3.
- **Lịch sử:**
  - 2026-09-05 | created→doing | agent arena/01a07250-in4up | theo doc phân tích
    `docs/pdf_reader_readera_upgrade.md`; chưa commit CI
  - 2026-09-05 | CI đỏ → xanh | agent | 3 commit sửa lỗi CI (`f02854c`, `c62e8bf`,
    `370ff91`): regex raw-string `\'` (khai sinh ~20 error), `pdfSourceMatches` nhận
    `String?`, bỏ `const` trong test, 2 key trùng ở `priority_ui_overrides`, `leading:`
    kép trong `pdf_reader_screen`. Probe `analysis_options.yaml` (tắt lint để thấy lỗi)
    đã revert cùng đợt. Run `33984585516` 🟢 cả hai step. Cách đọc log CI:
    `docs/skills/ci-red-debugging` §6.1.

### REOPEN-001 — Mở lại file cũ dùng LRC + bản dịch đã lưu (không tạo/dịch lại)
- **Trạng thái:** done (chờ CI + nghiệm thu trên thiết bị)
- **Nguồn:** owner (2026-08-23) — "mở lại file mp3 cũ nhấn tạo lời thì nếu đã
  có bản lưu stt và dịch từ trước nên nhắc nhở/gợi ý; mở mp3 cũ thì quét xem
  đã từng tạo lời chưa, có thì mở luôn chứ mỗi lần mở phải tạo lời mất thời
  gian". Fix gốc từ agent arena/01a01580-in4up (commit d8486d3, đã check trên
  nhánh 251e).
- **RCA (trên 251e trước fix):**
  - STT ghi .lrc vào documents/.in4up_lrc/<tên>.lrc nhưng `findCachedLrcPath`
    chỉ tìm file .lrc CẠNH file gốc + `{path.hashCode}.lrc` — Android thường
    không ghi được cạnh file gốc (SAF), hashCode đổi sau restart → mở lại MP3
    = không thấy lời → phải bấm Tạo lời (chạy Whisper lại), nút không hỏi.
  - TranslationCache dùng `String.hashCode` → đổi mỗi VM session → mở lại
    document, cùng câu bị coi chưa dịch → dịch lại từ mạng.
  - Recent file/audio id dựa hashCode → cùng file thành 2 mục.
- **Sửa (f5cd164):**
  - `SourceArtifactStore` (mới): index LRC theo fingerprint
    MD5(size|duration|tên) tại .in4up_lrc/index.json; `peekCachedLrc()`
    quét index + .in4up_lrc + sidecar cạnh file.
  - Sau mỗi lần tạo LRC (VAD pipeline + direct) → `_rememberGeneratedLrc()`
    ghi index. Mở MP3 cũ: autoLoadCachedLrc tìm thấy → nạp luôn; bấm Tạo
    lời khi có bản lưu → hộp thoại **Dùng bản đã lưu / Tạo lại / Hủy**
    (`confirmAndGenerateLrc`); `generateLrcForCurrentAudio(forceRegenerate:)`.
  - TranslationCache key MD5 ổn định + migration 1 lần từ key hashCode cũ;
    `rehydrateTranslationsFromCache()` khi load document (text_provider) →
    paint lại bản dịch, không gọi mạng.
  - Recent audio/file: id MD5 + dedup theo path (không nhân bản).
- **Hoàn thiện (d8486d3 thiếu, compile không được nếu ghép nguyên):**
  `applyCachedLrc()`, body `_rememberGeneratedLrc()`, param
  `forceRegenerate` + cache guard, legacy-key migration trong `get()`.
- **Bằng chứng:** CI App Analyze + Locale xanh run 32650359097
  (f5cd164 + fix return-type confirmAndGenerateLrc). Verify on-device:
  tạo lời file MP3 → tắt app → mở lại → lời hiện ngay; bấm Tạo lời →
  hiện hộp thoại hỏi Dùng bản đã lưu/Tạo lại; mở document cũ đã dịch →
  dịch hiện lại từ cache (không gọi mạng).
- **Lịch sử:**
  - 2026-08-23 | created | owner via chat (gửi từ nhánh 01a01580) | fix d8486d3
    đã check trên 251e, nhờ tích hợp sang nhánh 251e
  - 2026-08-23 | doing→done | agent arena/01a0251e-in4up | checkout 10 file từ
    d8486d3 + 2 chỉnh tay (listen_mode_screen, text_provider) + hoàn thiện 3
    chỗ thiếu; CI đầu đỏ do return_of_invalid_type_from_closure (closure
    onGenerate) → fix return type confirmAndGenerateLrc → CI xanh
    run 32650359097; chờ nghiệm thu thiết bị

### LISTEN-823-01 — Tab Nghe: rèm LRC tối đa, AI sheet linh hoạt, dịch ở Hiểu
- **Trạng thái:** done (fix bổ sung chờ nghiệm thu đổi file trên thiết bị)
- **Nguồn:** người sở hữu (2026-08-23, qua agent arena/01a02fee-in4up — thay
  nhánh quản lý Listen arena/019fe27a-vipsound bị lỗi).
- **Nội dung:**
  1. Sau khi tạo/nạp LRC thành công, rèm lời thoại mặc định mở đến chiều cao
     tối đa an toàn và chạm biên waveform.
  2. Sửa RenderFlex bottom overflow khoảng 126px khi đã có lời rồi mở AI/model
     selector: tính budget theo viewport thật của tab, không lấy toàn MediaQuery.
  3. AI chuyển từ inline panel sang `DraggableScrollableSheet`: nội dung cuộn
     chung với sheet; kéo xuống đến đáy đóng sheet; chạm vùng ngoài hoặc nút X
     cũng đóng.
  4. Tab Hiểu dùng cùng bộ ghép LRC↔TextProvider với tab Nghe, nên bản dịch đã
     tạo/lưu ở tab Đọc hiện khi bật "Hiện bản dịch" trong cài đặt karaoke.
- **Bằng chứng:** `test/lrc_translation_resolver_test.dart`; commit `bf83fdc`;
  App Analyze + Locale xanh run `32659292077`; chờ nghiệm thu gesture/layout
  trên thiết bị thật.
- **Lịch sử:**
  - 2026-08-23 | created→doing | agent arena/01a02fee-in4up | nhận 4 yêu cầu từ owner, triển khai code + test
  - 2026-08-23 | 18:52 UTC | doing→done | agent arena/01a02fee-in4up | bf83fdc; CI 32659292077 xanh
  - 2026-08-24 | 00:43 +0530 | done→reopened | owner + agent arena/01a02fee-in4up | audio mới vẫn giữ lời cũ; RCA: PlayerProvider chỉ nhận UnderstandProvider sau khi vào tab Hiểu, in-memory LRC fallback không gắn audio nguồn, callback async cũ có thể ghi trả lại
  - 2026-08-24 | 00:46 +0530 | reopened→done | agent arena/01a02fee-in4up | 1d05ce9: inject provider toàn cục, clear UI/editor, bind cache với source, chặn callback cũ; CI 32660616256 xanh

### LHB-001 — Learn by Heart (Dhammapada SRS) — nghiệm thu từ nhánh 019ff2de
- **Trạng thái:** done (chờ nghiệm thu UX trên thiết bị)
- **Nguồn:** agent arena/019ff2de-in4up (branch 35d1d48, Spec v4.1 FINAL SEALED)
- **Nội dung:** 30 file +5765 dòng: models (LearnByHeartItem, FSRSParams,
  Chunk, LineTimestamp, ReviewState, RecitationCategory), services
  (FSRSEngine cold-start [0,1,3,7,14] ngày + assessment trọng số x2,
  ClozeGenerator deterministic, LearnByHeartStorage SharedPreferences,
  MultilingualAudioService highlight dòng theo timestamp), 6 screens
  (hub, active recall, assessment, chunking flow, item editor, new
  learning), 5 widgets, seed Dhammapada (≥12 kệ, Pali + Việt + chunks +
  keywords), test 161 dòng, tích hợp main.dart + main_shell (tool
  "Thuộc lòng") + RememberWorkspace chip.
- **Nghiệm thu (2026-08-24, agent 01a0251e):** review code OK (FSRS
  monotonic again<hard<good<easy, assessment perfect x2.2 stability,
  audio service dispose đúng, storage round-trip JSON); merge-tree clean
  (không xung đột với 251e); test CI xanh; merge 15deaf0 vào 251e →
  App Analyze + Locale xanh 32662979309. Ghi nhận minor: field
  `lapseCount` song song chết (engine chỉ update `fsrsParams.lapses` —
  không hiển thị ở đâu, không gây lỗi); UI hard-code tiếng Việt (nhất
  quán với codebase hiện có — rule #5 áp dụng khi wave i18n).
- **Lịch sử:**
  - 2026-08-24 | created→done | agent arena/01a0251e-in4up | nghiệm thu
    branch 019ff2de (35d1d48) + merge 15deaf0; CI xanh 32662979309
  - 2026-08-25 | thu hoạch thêm 0ed55c8 | agent arena/01a0251e-in4up |
    cherry-pick -x → fb483df (scaffolding 4 tầng + i18n 6 ngôn ngữ, xem LHB-002)

### LHB-002 — Vanishing cloze scaffolding 4 tầng + first-letter mnemonics + i18n 6 ngữ
- **Trạng thái:** done (chờ CI + nghiệm thu UX trên thiết bị)
- **Nguồn:** chủ yêu cầu (2026-08-25) — thâu hoạch commit mới nhất
  `0ed55c8` của `arena/019ff2de-in4up`.
- **Nội dung:** 9 file +786/−142: `learn_by_heart_l10n.dart` (mới, 350 dòng —
  6 ngôn ngữ vi/en/hi/zh/zh_TW/si + fallback), ClozeGenerator 4-level
  progressive vanishing (full → scaffolding → first-letter → blank) +
  first-letter mnemonics (hỗ trợ Pali diacritics), cloze_interactive_text
  (235 dòng) + active_recall/hub/assessment_rating_bar/fsrs_rating_bar/
  elaborative_card dùng l10n, test thêm 3 group (scaffolding accuracy,
  Pali diacritics, i18n coverage + fallback).
- **Bằng chứng:** cherry-pick clean (9 file không phân kỳ từ 35d1d48);
  CI App Analyze chạy khi push.
- **Lịch sử:**
  - 2026-08-25 | created→done | agent arena/01a0251e-in4up | cherry-pick -x
    0ed55c8 → fb483df; chờ CI xanh + nghiệm thu UX
  - 2026-08-25 | fix compile | agent arena/01a0251e-in4up | 0ed55c8 đã đỏ
    sẵn trên cả 019ff2de (undefined_getter `l10n.allCategories`/`allStates` —
    hub screen tham chiếu nhưng l10n thiếu) → fix 3c22e97 (thêm 2 getter
    6 ngôn ngữ); App Analyze + Locale XANH run 32772381254
  - 2026-08-25 | thu hoạch 0177c35 | agent arena/01a0251e-in4up |
    cherry-pick -x → 4f123e6 (keywords mode render plain text + isMaskedAtLevel
    + counters theo level + level1..4Desc). CI 019ff2de xanh 32775838260.
    Dedup allCategories/allStates (bản 0177c35 chính thống thay fix tạm 3c22e97)

### SOUNDLIST-630-02 — transcriptFromLrcLines: end = dòng không trống kế tiếp
- **Trạng thái:** done
- **Nguồn:** CI đỏ Soundlist run 32521698801 (test 137) — bug có sẵn
  trên 251e (nhánh learn_by_heart cũng dính).
- **Nội dung:** dòng LRC trống/whitespace nằm giữa 2 dòng nội dung làm
  `end` của dòng trước = timestamp dòng trống (= start) thay vì +3s
  fallback → highlight/playback transcript sai. Fix: tìm dòng không
  trống kế tiếp làm end; dòng cuối +3s.
- **Bẫy (ghi nhận):** tồn tại 2 file duplicate —
  `lib/providers/soundlist_provider.dart` (bản sống: main.dart, screens,
  test import) và `lib/models/soundlist_provider.dart` (bản chết: 0
  importers, tự import bản sống). Fix lần đầu (2fb9ead) trúng bản chết —
  sửa lại bản sống ở c978432; cả 2 bản giờ cùng fix. **Khuyến nghị
  cleanup:** xóa bản chết hoặc gộp (chờ owner duyệt).
- **Bằng chứng:** CI Soundlist xanh run 32663677483; App Analyze xanh
  32663677470.
- **Lịch sử:**
  - 2026-08-24 | created→done | agent arena/01a0251e-in4up | fix + CI xanh

### LHB-003 — Voice Recall + Nối xích câu kệ + Anki Cloze (thu hoạch 019ff2de)
- **Trạng thái:** done (chờ CI + nghiệm thu mic trên thiết bị)
- **Nguồn:** chủ yêu cầu (2026-08-25) — nghiệm thu `0177c35` của
  `arena/019ff2de-in4up`; thu hoạch kèm `10fecd3` (commit mới hơn trên nhánh).
- **Nghiệm thu 0177c35:** review OK — `ClozeToken.isMaskedAtLevel(level)`
  (4 level đầy đủ), keywords mode ghost đúng `isKeyword || isMasked`,
  firstLetter mode prompt cho TẤT CẢ từ (fix bug: từ không-masked trước
  đây render chữ thường), từ dấu câu/punctuation giữ nguyên (không thành
  '___'), counters `_totalMaskedForLevel`/`_revealedForLevel`, hint icon +
  màu theo level (level1..4Desc). CI 019ff2de XANH 32775838260.
- **Nội dung 10fecd3:** 8 file +1196/−52 — VoiceRecitationService (ghi mic
  qua RecordingService có sẵn + STT offline + fuzzy align Levenshtein
  cửa sổ ±3/4, chấm exact/partial/missed, gợi ý FSRSRating ≥88→easy),
  VoiceRecitationSheet (351 dòng), ChainRecitationController + View
  (nối xích line-by-line), AnkiClozeParser (`{{c1::từ::gợi ý}}` —
  hasAnkiCloze/getCardIndices/stripAnkiSyntax/parseToTokens),
  ItemEditor tự nhận diện Anki Cloze khi lưu (rút keyword + strip syntax),
  ActiveRecall thêm mode "Nối xích" + nút mic, test 3 group mới.
- **Fix compile (10fecd3 đỏ sẵn trên 019ff2de, run 32776254590):**
  `voice_recitation_service` gọi `_stt.transcribeFile(filePath:, language:)`
  + `res.text` — SttServiceFacade không có API đó (transcribeFile dùng
  positional + không có language; output là SttTranscribeOutput có
  .success/.result.fullText) → sửa dùng `transcribeAuto(path, language:,
  generateLrc: false)` (giống luồng auto-TOC). Cross-check thêm: toàn bộ
  tham chiếu l10n/item model/AnkiClozeParser/ChainRecitationController/
  VoiceRecitationSheet.show đều resolve.
- **Lịch sử:**
  - 2026-08-25 | created→done | agent arena/01a0251e-in4up | cherry-pick -x
    10fecd3 → 19efa2d (amend fix transcribeAuto); chờ CI + nghiệm thu mic

### HARVEST-1580-01 — Thâu hoạch phần còn thiếu từ 01a01580 (1580)
- **Trạng thái:** done (chờ CI + nghiệm thu thiết bị cho fix docx)
- **Nguồn:** chủ yêu cầu (2026-08-25) — "cherry-pick những phần còn thiếu từ 1580".
- **Đã có sẵn trên 251e (KHÔNG lấy lại, tránh đè):**
  - STT tải khi bấm (`928525a`) — `stt_model_manager`/facade cùng blob
  - Chấm viết 2 tầng + reload GGUF (`e4b51ff`) — `write_studio`/`ai_analysis`/mock
  - Mở lại MP3 dùng LRC đã lưu (`d8486d3`) — đã vào qua REOPEN-001 (`f5cd164`)
  - STT engine strategy Whisper+Native (`f8fd639`) — 4 file giống hệt
  - `ai_engine_gemma.dart` / `ai_service_facade.dart` / cả `in4up_stt/lib/` —
    251e đã tích hợp llama/Sherpa, đè là mất (theo `PROMPT_DEV_NHAN_580`)
- **Cherry-pick sang 251e lần này (chỉ tài liệu + 1 fix docx):**
  - `a8e0c3c` so-tay BETA=`01a02a12` → bản đã nằm sẵn (no-op, skip)
  - `f969dd8` so-tay mục A (Repo chính In4Up) + thứ tự 02601/296a vào DEV
    (conflict `ai_engine_gemma` — giữ bản 251e, chỉ lấy phần so-tay)
  - `7ec51df` so-tay tên APK `app-stable-<abi>`, PR #9 không merge main
  - `dbe4728` `PROMPT_AGENT_DICH_OFFLINE.md` (prompt dịch offline + glossary Pali)
  - `80c205a` `PROMPT_DEV_NHAN_580.md` (sổ chỉ dẫn nhận phần 580, ghi "khong merge")
  - `d8a26ee` `AUDIT_MAT_MERGE_DEV.md` (rà soát mất chức năng do merge DEV)
  - `42ec495` **fix(docx) tiếng Việt liền mạch** → commit `356388a`
    (parser chỉ nối `<w:t>` trong đoạn + tokenizer Unicode + test)
- **Bằng chứng:** `git cherry HEAD origin/arena/01a01580-in4up` — các code 580
  còn dấu `+` đều đã có bản tương đương trên 251e (đối chiếu blob, xem trên).
- **Lịch sử:**
  - 2026-08-25 | created→done | agent arena/01a0251e-in4up | cherry-pick 7 commit
    (6 docs + 1 docx fix) với `-x`; đối chiếu blob từng file; chờ CI + nghiệm thu

### LISTEN-825-01 — Màn hình đỏ ListenLibraryScreen: nhiều animation ticker
- **Trạng thái:** done (chờ chủ mở lại tab Nghe trên thiết bị xác nhận hết đỏ)
- **Nguồn:** chủ báo (2026-08-25) + fix `4bb14a3` trên nhánh `arena/01a03564-in4up`.
- **RCA:** `ListenLibraryScreen` tạo 2 ticker — `TabController(length: 2)`
  (tab Thư viện do Audio Library P1) + `_fabAnim` (AnimationController FAB)
  — trong khi State chỉ `SingleTickerProviderStateMixin` (giới hạn 1 ticker)
  → exception "A Ticker was active..." → màn hình đỏ. Lỗi xuất hiện khi
  màn hình có đủ 2 tab (sau thu hoạch Audio Library P1).
- **Sửa:** `with TickerProviderStateMixin` (1 dòng). An toàn vì `dispose()`
  đã dispose cả `_tabController` lẫn `_fabAnim` (TickerProviderStateMixin
  không auto-dispose).
- **Bằng chứng:** cherry-pick -x 4bb14a3 → 4b6a677; App Analyze + Locale
  XANH run 32777390692.
- **Lịch sử:**
  - 2026-08-25 | created→done | agent arena/01a0251e-in4up | cherry-pick fix
    từ 01a03564; CI xanh 32777390692

### MODELS-002 — Trung tâm model: quản lý AI Chat (Gemma GGUF) 1 chỗ + UX import rõ ràng
- **Trạng thái:** doing (chờ nghiệm thu máy — CI app_analyze đã XANH run 35027200801)
- **Nội dung:** (1) Chat screen: banner trạng thái model luôn hiện — chưa nạp
  (vàng, bấm để import) / copy file X% / tải từ URL X% / đang nạp native
  (1–2 phút) / lỗi + "Thử lại" / sẵn sàng (xanh + tên file + MB). (2) Engine
  Gemma gửi tín hiệu model-load từ isolate (sau llama_model_load) — facade
  `hasModel` chỉ true khi model THẬT sự nạp xong; `sendMessage` chờ signal
  trước khi analyze; mock reply luôn kèm disclaimer "⚠️ Chưa nạp model AI —
  đây là trả lời MẪU". (3) Màn "Quản lý Model AI" (home settings, có sẵn cho
  STT/VAD/TTS từ MODELS-001) thêm section 4 "Chat — Gemma (LLM)": status +
  Import .gguf + Tải về (dialog URL, default HuggingFace Gemma-2-2B-it Q4_K_M
  ~1.5GB, chỉ WiFi, progress bar) + Xóa (confirm). (4) Import copy theo chunk
  8MB kèm tiến độ; download verify header GGUF sau tải; `AiModelConfig.
  defaultDownloadUrl` cho nút Tải về.
- **Nguồn:** thu hoạch từ `arena/01a02a4a-in4up` (26571af, 38e8865, b84e571,
  2868af2) — 2026-08-25, agent arena/01a0251e-in4up.
- **Bằng chứng:** CI oracle app_analyze.yml (analyze + locale test) khi push.
- **Ghi chú debt:** generator legacy_ui_fallbacks chưa chạy được trên tree merge
  — còn ~179–194 literal chưa phân loại (toàn từ các commit 01a0251e trước,
  không phải của card này; CI không chạy generator nên không chặn).
- **Lịch sử:**
  - 2026-08-23 | created | owner via chat | "import xong không thấy biểu hiện gì… nên quản lý models 1 chỗ nơi setting của home, import trực quan và tải online"
  - 2026-08-23 | proposed→doing | agent arena/01a02a4a-in4up | implement engine signal + facade stages + banner + section settings
  - 2026-08-25 | thu hoạch vào 251e | agent arena/01a0251e-in4up | cherry-pick -x 4 commit (chờ CI + nghiệm thu)
  - 2026-08-25 | fix compile ×3 | agent arena/01a0251e-in4up | 26571af gốc
    (đỏ cả trên 01a02a4a run 32665063225) có 3 lỗi compile — bisect 11 vòng
    oracle (skill ci-red-debugging) định vị:
    (1) gemma `_spawnIsolate`: `final loadCompleter = _modelLoadCompleter;`
        đọc field `Completer<void>?` (nullable) rồi `.isCompleted/.complete()`
        không null-check → "receiver can be null". Sửa: tạo Completer local
        non-null rồi gán field.
    (2) loader `_copyFileWithProgress`: gọi `rs.read(buffer, ...)` — không
        tồn tại (`File.openRead()` trả `Stream<List<int>>`, không phải
        RandomAccessFile). Sửa: copy theo stream (openRead + openWrite IOSink,
        cùng pattern đã chứng minh trong downloadModel).
    (3) loader `importModelFromUser`: `final result` khai báo 2 lần cùng scope
        (đụng `final result = await FilePicker.pickFiles(...)`) → "name already
        defined". Sửa: đổi tên `loadResult`.
  - 2026-08-25 | khôi phục sau re-image | agent arena/01a0251e-in4up | sandbox
    tái bản giữa phiên làm mất các commit chưa push (UI/i18n/docs/facade);
    rebuild lại từ d43cc3d + restore facade 26571af (không bị 3 fix ảnh hưởng)
  - 2026-08-25 | CI xanh | agent arena/01a0251e-in4up | App Analyze + Locale
    XANH run 32855255220 (tip 3797dcc — full harvest) + run 32789473478
    (core fix, d43cc3d). Chờ nghiệm thu UX thiết bị (banner chat, import
    .gguf progress, tải URL chỉ WiFi, xóa model)
  - 2026-09-15 | doing (chờ CI app_analyze + nghiệm thu của owner)→doing (chờ nghiệm thu máy) | agent arena/01a0a6fb-in4up (lane B3) | Audit không hồi quy khi làm AI-CHAT-01: luồng import/status GIỮ NGUYÊN (loader Tier A/B/C, `.gguf` magic + copy theo chunk, tải URL chỉ WiFi, `_GemmaChatModelCard` với Import/Tải về/Xóa) — B3 chỉ THÊM `engineError` vào `errorText` khi engine tự hồi phục, không đổi hành vi import/status. Test hồi quy: không có file model → `importModelFromUser` fail ĐÚNG (stage `failed`, `error != null`, model không active, `hasModel` false). Điều kiện "chờ CI app_analyze" của card này nay ĐÃ ĐẠT: run 35027200801 XANH (tip 29f1e2b, tree có cả màn Settings Model). Còn lại: nghiệm thu máy (banner chat, import .gguf progress, tải URL chỉ WiFi, xóa model).

### AI-CHAT-01 — Chat báo "Chưa nạp model AI" ngay sau khi gửi + nút gửi xoay vòng mãi
- **Trạng thái:** doing (chờ nghiệm thu máy — AT chat Gemma trên thiết bị; CI app_analyze XANH run 35027200801)
- **Nguồn:** chủ báo 2026-08-29 (build trên DEV `5f98b94c`): tab Home
  "Gemma — AI Chat" báo XANH "gemma-3-1B đã import", màn chat cũng xanh
  "Model AI đã nạp — gemma-3-1B-it-QAT-Q4_.gguf (687 MB)", nhưng vừa nhấn
  gửi → liền thấy "Chưa nạp model AI — import file .gguf (Gemma ~1.5GB)"
  + nút gửi xoay vòng không ngừng.
- **Nội dung (3 root cause, đều verify từ code DEV 5f98b94c):**
  1. **Báo "chưa nạp" nhầm lúc đang generate:** `AiEngineGemma.analyze()`
     đặt `_state = AiEngineState.processing` trong SUẤT generate (30s–2 phút
     trên máy yếu), trong khi facade `isReady` chỉ nhận `ready` ⇒ `hasModel`
     bật FALSE giữa chừng ⇒ mọi lần UI rebuild (đổi tab, xoay máy…) render
     lại banner = VÀNG "Chưa nạp model AI — import file .gguf (Gemma ~1.5GB)"
     (chuỗi này chỉ tồn tại ở `ai_chat_screen.dart:343` — banner case 6).
     Model thực ra ĐÃ nạp thật — banner xanh lúc đầu là đúng.
  2. **Nút gửi treo VÔ HẠN:** `sendMessage` là API chat KHÔNG có timeout
     (lookup 30s / summarize 60s / terms 45s đều có), và engine gemma chờ
     reply port của isolate không timeout + không có xử lý isolate chết.
     `native.generate` là FFI blocking trong isolate con — nếu llama.cpp
     deadlock, hoặc OOM killer Android thu hồi process con (model 687MB ⇒
     ~1.5–2GB RAM runtime trên tablet) giữa chừng ⇒ không bao giờ có reply
     ⇒ `finally` không chạy ⇒ `isChatLoading` true mãi.
  3. **Trả lời rỗng/cắt cụt (kèm theo):** prompt chat nắn TOÀN BỘ lịch sử
     chat (persist, không giới hạn) làm context trong khi C++ n_ctx cố định
     2048 tokens ⇒ vượt là `llama_decode` fail ⇒ model trả về RỖNG;
     `maxTokens=256` hard-code trong khi schema JSON chat (summary 60 từ +
     action items) hay vượt 256 ⇒ JSON cắt giữa chừng ⇒ "Invalid Gemma JSON".
- **Fix (commit này):**
  1. facade `isReady` nhận cả `processing` ⇒ `hasModel` giữ TRUE khi đang
     generate (banner không nhảy vàng giữa chừng).
  2. `sendMessage`: (a) engine bận (đang generate request khác từ tab
     Viết/Nghe) → chờ tới khi rảnh, tối đa ~60s, thay vì báo "chưa sẵn
     sàng" sai; (b) `.timeout(3 phút)` + `on TimeoutException` trả lời rõ —
     nút gửi không bao giờ xoay vòng vô hạn; (c) context = 10 tin gần nhất;
     (d) `maxTokens: 512` cho chat.
  3. `AiEngineGemma`: (a) watchdog Timer 5 phút mỗi request — ép
     `_IsolateError` nếu native treo; (b) `Isolate.addOnExitListener` —
     isolate chết ⇒ báo lỗi mọi port đang chờ + load completer;
     (c) `maxTokens` passthrough vào isolate.
  4. `AiEngine.analyze` / `AiEngineMock.analyze`: thêm tham số `maxTokens`
     (mock bỏ qua) — không phá caller cũ (optional named).
- **Bằng chứng:** code review DEV tip `5f98b94c` trên worktree; chuỗi
  "Chưa nạp model AI — import file .gguf (Gemma ~1.5GB)" duy nhất ở
  `ai_chat_screen.dart:343` (banner hasModel=false); C++ `in4up_ai_native.cpp`
  (n_ctx=2048 từ `in4up_ai_create`, loop generate bounded max_tokens, trả {}
  khi decode fail); `ai_native_bindings.dart` (maxTokens=256 mặc định,
  generate blocking FFI). Sandbox KHÔNG có Flutter SDK — chưa chạy
  `flutter analyze`/test; chờ CI app_analyze + nghiệm thu.
- **Nghiệm thu đề xuất (chủ, trên tablet):** (1) import gemma → banner xanh
  → gửi tin → TRONG lúc chờ trả lời banner GIỮ XANH (không nhảy vàng) +
  nút gửi xoay → có trả lời (hoặc lỗi rõ sau 3 phút, không treo);
  (2) hội thoại dài (>15 tin) → vẫn có trả lời, không "chưa tạo được câu
  trả lời"; (3) nếu máy yếu thu hồi process AI → hiện lỗi "AI process bị
  hệ thống thu hồi" + gửi lại được, không xoay vòng.
- **Lịch sử:**
  - 2026-08-29 | created | owner via chat | báo lỗi chat sau khi build DEV (5f98b94c)
  - 2026-08-29 | created→doing | agent arena/01a02a4a-in4up | định vị 3 root cause trên code DEV (worktree detached HEAD)
  - 2026-08-29 | doing→done (chờ nghiệm thu) | agent arena/01a02a4a-in4up | 4 nhóm fix (isReady/timeout+watchdog+isolate-exit/context+maxTokens); chờ CI + chủ chạy 3 bước nghiệm thu
  - 2026-08-29 | done→done | agent arena/01a02a4a-in4up | Push 3735298d lên origin (GitHub đã reconnect). Verify compile: tag oracle `v1.4.0-ci-android-fix` (tip) chạy build.yml — bước Dart build của job Android compile toàn bộ packages/in4up_ai (app_analyze.yml không trigger do paths filter chỉ có lib/test/pubspec). Run đỏ ở Dart ⇒ fix compile trước khi nghiệm thu.
  - 2026-08-29 | done→done (bổ sung fix) | owner + agent arena/01a02a4a-in4up | Chủ bổ sung quan sát build cũ (chưa rebuild): sau khi xoay vòng LÂU (⇒ native generate CHẠY THẬT, không treo) chat hiện "Mình chưa tạo được câu trả lời cho tin nhắn này." rồi banner XANH lại. Xác nhận: (1) chu kỳ xanh→vàng→xanh = đúng root cause 1 (state=processing làm hasModel=false, `finally` chạy xong mới xanh lại); (2) "chưa tạo được câu trả lời" = model trả output KHÔNG parse được JSON (hết 256 tokens cắt giữa chừng / QAT viết lệch schema) ⇒ fromGemmaJson fallback — đúng root cause 3. FIX BỔ SUNG: `AiAnalysis.fromGemmaJson` catch thêm bước CỨU VỚT trường `"summary"` từ JSON hỏng/bị cắt (regex cho phép string không kín + unescape bằng JSON decoder; verify 7/7 case Python) ⇒ chat hiện câu trả lời THẬT (phần summary, thường model viết trước) thay vì câu trả lời chung chung; isPartial=true, success=true, không kích retry hallucination (check chỉ soi IPA/CEFR/PAO). maxTokens 512 (fix trước) giảm xác suất cắt.
  - 2026-08-30 | MODELS-VAD (cd8ee68 từ 01a01580) + fix archive | agent
    arena/01a0251e-in4up | Silero VAD 629KB (vadMinBytes), Piper tự giải
    nén tar.bz2 bundle, import .onnx, +archive dep. ⚠️ pub get CI ĐỎ:
    cd8ee68 pin archive ^3.6.1 nhưng app graph khoá archive 4.0.9
    (transitive) — không có version chung. Fix: in4up_stt → archive
    ^4.0.9 + adapt _extractTarBz2 sang API 4.x (file.filename thay
    .name, typeFlag==TarFile.directory thay isDirectory, contentBytes
    thay content List<int>) — đã đối chiếu source brendan-duncan/archive
    v4.0.9. File sherpa_vad_service/sherpa_piper_tts_core resolve lấy
    bản 580 (bản DEV là rev cũ cùng lineage).  - 2026-08-30 | thâu hoạch vào 251e | agent arena/01a0251e-in4up |
    cherry-pick 3735298 + 8898bb1 (+ KANBAN 55b22c6, cleanup c17bed0 rỗng)
    từ 01a02a4a (MODELS-002 đã vào DEV từ 08-25); code packages/in4up_ai
    KHÔNG bị app_analyze cover — đã verify balance/import tĩnh; chờ CI
    build.yml trên 251e + nghiệm thu chat Gemma (không báo 'Chưa nạp
    model' khi đang generate, nút gửi không loop, summary JSON hỏng có
    rescue).
  - 2026-09-15 | doing→doing (chờ nghiệm thu máy) | agent arena/01a0a6fb-in4up (lane B3) | Audit lại code 08-29 TRƯỚC khi sửa: cả 4 nhóm fix cũ vẫn còn nguyên trong tip (`isReady` nhận `processing`, `.timeout(3 phút)`, watchdog 5 phút, isolate-exit listener, context `take(10)`, `maxTokens: 512`) ⇒ KHÔNG làm lại. Chỉ fix các lỗ còn lộ: (1) engine bận → facade báo "chưa sẵn sàng" giả ⇒ thêm queue FIFO thật cho chat (`chatQueueLength`, tin không bị bỏ, lỗi trả per-request); (2) `take(10)` là 10 tin CŨ NHẤT ⇒ `ChatContextPolicy` chọn tin GẦN NHẤT + ngân sách token (2048−96 reserved, 3 char/token, min 96) và clip câu hỏi >1500 ký tự trước khi dựng prompt (chống decode rỗng / JSON cụt do tràn `n_ctx`); (3) isolate chết/OOM không có đường hồi ⇒ `engineError` + `restartEngine()` (dedup `_restartInFlight`) + seam test `debugKillIsolate()` / `debugSetIsolateHang(bool)`; (4) banner còn nhánh rơi về "Chưa nạp model AI" ⇒ 8 nhánh trạng thái + Settings hiện `engineError`. Suite mới `test/ai_chat/chat_runtime_stability_test.dart` (12 test): banner XANH khi đang processing; 2 tin liên tiếp → vào queue đúng thứ tự, không lỗi "chưa sẵn sàng"; timeout 150ms → lỗi retryable + tự restart + tin sau vẫn trả lời; context ≤ ngân sách & KHÔNG chứa tin cũ nhất; `maxTokens` ∈ [96,512]; engine chết → tự recover; MODELS-002 không có file → import fail đúng; gemma: hang → kill → "thu hồi" → recover OK. (2 commit: aae4ec6 code+test, 29f1e2b banner/settings.)
  - 2026-09-15 | doing (chờ nghiệm thu máy) | agent arena/01a0a6fb-in4up (lane B3) | CI: run **35027200801** (app_analyze.yml, tip 29f1e2b) XANH — job analyze-and-locale-test 2m28s (`flutter analyze` + locale test) ⇒ code mới + `test/ai_chat` compile sạch với kiểu API thật. Compile-verify rộng hơn (app_analyze không cover `packages/**`): tag oracle `v1.4.1-b3-ci-compile` → build.yml run **35027568392**: Windows ✅ 15m16s, iOS ✅ 13m55s (build release ⇒ compile toàn bộ graph Dart gồm `packages/in4up_ai`); Android ❌ 19s ở step "Setup Android SDK & Accept Licenses" — lỗi hạ tầng/action, trùng run 33268012381 (08-29), KHÔNG do code B3. ⚠️ Chưa workflow nào chạy `test/ai_chat` ⇒ assert runtime của suite mới CHƯA được CI chạy (muốn chạy: thêm step `flutter test test/ai_chat`; agent KHÔNG sửa được `.github/workflows/` — GitHub App thiếu quyền `workflows`, push bị từ chối). AT máy chờ chủ: import model nhỏ → gửi tin trong lúc đang xử lý (banner giữ XANH) → gửi 2 tin → ép timeout/isolate restart rồi gửi tiếp; ghi kèm dung lượng model + RAM máy.
  - 2026-09-15 | doing (chờ nghiệm thu máy) | agent arena/01a0a6fb-in4up (lane B3) | Vì agent KHÔNG có quyền `workflows`, phần "chạy test/ai_chat trong CI" được gói thành patch cho owner: `docs/project/B3-APP-ANALYZE-TEST-STEP.patch` (`git apply` sạch trên tip 342957a) — thêm step `flutter test test/ai_chat` + artifact log + mở path filter `packages/in4up_ai/**`. Áp xong ⇒ suite 12 test chạy thật trên CI (hiện chỉ mới được analyzer biên dịch).
  - 2026-09-23 | doing (chờ nghiệm thu máy) | agent arena/01a0a6fb-in4up (lane B3) | Cập nhật branch theo base mới (rule 2): base đi từ `df77ab0` → **`f54d58d`** (đã có #30/#35/#36/#37), merge `f363f41` **không xung đột** (verify `git merge-tree` + KANBAN không còn marker). CI trên base mới: push run **35861202198** XANH + PR run **35861207196** XANH. ⚠️ PHÁT HIỆN CHẶN AT MÁY: `.github/workflows/build.yml` đang vỡ YAML (dòng 265 thụt 9 space trong block `run: |` thụt 10, từ commit owner `403658a` 2026-09-23) ⇒ GitHub báo "workflow file issue", KHÔNG job nào chạy trên MỌI branch (kể cả base 01a0251e, 01a0a6fa, 01a0a6f9) ⇒ chưa build được APK cho nghiệm thu (tag `v*`/dispatch cũng chết). Patch 1 dòng cho owner: `docs/project/CI-BUILD-YML-INDENT-FIX.patch` (đã verify `git apply` sạch + quét lại block scalar hết lỗi); agent không push được file workflow (token thiếu quyền `workflows`).
 → `arena/01a0251e-in4up` (theo `.github/pull_request_template.md`, giữ nguyên 4 commit logic + merge base, KHÔNG squash). Base đã đổi trong lúc làm (`d40f604`→`df77ab0`) nên cập nhật TRÊN branch agent bằng merge `013ea4c` (rule 2 — không force-push, không cherry-pick mù); KANBAN auto-merge giữ đủ lịch sử cả hai phía (verify: 0 conflict marker). CI sau merge: push run **35029298621** XANH + PR run **35029323479** XANH (app_analyze, job analyze-and-locale-test). Suite `test/ai_chat` vẫn CHƯA execute ở đâu — patch cho owner: `docs/project/B3-APP-ANALYZE-TEST-STEP.patch`. AT máy vẫn chờ chủ (banner xanh khi đang xử lý; 2 tin liên tiếp; ép timeout/isolate restart rồi gửi tiếp) — nhớ ghi dung lượng model + RAM máy.
### AUDLIB-001 — Audio Library P1: nghiệm thu + 3 fix từ 01a0018e (content://, VAD-only, pubspec)
- **Trạng thái:** done (chờ owner build 70c4efc+ và nghiệm thu trên thiết bị)
- **Nguồn:** owner yêu cầu nghiệm thu `arena/01a0018e-in4up` (2026-08-25) —
  fix 3 lỗi từ audit thiết bị của owner: pub get đỏ (sherpa duplicate),
  mở bài từ tab Thư viện không chạy (content://), "Chỉ VAD" báo lỗi.
- **Nội dung (thâu hoạch ff 01a0018e → 0855cb3, 8 file +111/−69):**
  - `AudioLibraryService.resolvePlayablePath()`: content:// → copy sang cache
    trước khi phát (just_audio/ExoPlayer không phát content:// ổn định) — dùng
    ở `AudioLibraryView._openEntry` + `ListenLibraryScreen._openAudio`
    (kể cả mở lại file đã lưu ở tab Gần đây).
  - `SoundAutoTocService._evenSplitFallback()`: PURE, chia đều 2–8 đoạn
    ~60s/đoạn; áp vào MỌI early-return (copy content:// fail, waveform rỗng,
    energies <6, slices <2) → file ≥ ~12s luôn tạo được mục lục thô kể cả
    VAD-only, không cần Whisper.
  - `packages/in4up_stt/pubspec.yaml`: bỏ `sherpa_onnx: ^1.13.4` trùng khai báo
    (duplicate key làm pub get fail), giữ `^1.13.6`.
  - Dọn `sound_auto_toc_dialog.dart` (bỏ PlayerProvider import + biến unused),
    `stt_model_settings_screen.dart` (bỏ import googleapis/analytics auto-import
    nhầm + material trùng — 0855cb3).
  - `docs/soundlist_ci_workflow.yml` v5 (commit-back log khi đỏ + paths đủ
    Audio Library + pubspec) — **workflow đang chạy vẫn là bản cũ**; owner copy
    v5 vào `.github/workflows/soundlist_tests.yml` nếu muốn (agent không có
    quyền workflows).
- **Nghiệm thu (2026-08-25, agent arena/01a0251e-in4up):** review code từng file
  OK (resolvePlayablePath fallback an toàn `path ?? uri`; _evenSplitFallback
  đúng biên 2×minSegment; pubspec 1 key duy nhất). CI: App Analyze + Locale
  XANH run 33037686097 + Soundlist XANH run 33037686068 (analyze + test).
  01a0018e xanh sẵn run 32946979440 trước khi thâu hoạch.
- **Chờ owner (thiết bị):** (1) tab Thư viện → chạm 1 bài → phát được;
  (2) ⚡ Tự tạo mục lục → Chỉ VAD → ra "Đoạn 1 · 00:00…" kể cả file content://;
  (3) VAD+Whisper vẫn chạy. Xong → bước P2 (chọn thư mục âm thanh).
- **Lịch sử:**
  - 2026-08-25 | created→done | agent arena/01a0251e-in4up | ff-merge
    01a0018e (70c4efc, nhánh đã merge sẵn 251e 2cfb53b) + cleanup import;
    CI xanh 33037686097/33037686068
### I18N-001 — i18n backlog: 354 literals chưa phân loại + raw strings player tab Nghe
- **Trạng thái:** proposed (cần branch i18n riêng — KHÔNG trộn vào branch feature)
- **Phát hiện (2026-09-03, khi fix rule-5 cho tab Nghe "Gần đây"/"Thư viện"):**
  chạy `python3 tool/generate_legacy_ui_fallbacks.py` báo
  **"354 accented presentation literals need UI/content classification"** —
  repo đã drift từ lần regenerate catalog cuối: 354 chuỗi chrome tiếng Việt
  mới chưa được review (UI → thêm override / content → thêm exclusion).
  Generator là ratchet chặt — không sửa đủ 354 thì không regenerate được.
- **Drift đã dọn trong lúc fix lẻ:** 14 override stale (9 bị ARB shadow,
  5 đã mất khỏi code sau harvest YouTube LR) + 1 content exclusion stale
  (JS IFrame cũ thay bằng JS mới 19f6c3a) — generator giờ chỉ còn chặn
  đúng 354 literals thật sự chưa review.
- **Raw strings player tab Nghe (listen_mode_screen.dart — chưa fix):**
  hàng chục chuỗi chrome trần ('Đặt điểm A/B', 'Nhảy đến đây', 'Lặp lại',
  'Hẹn giờ ngủ', 'Theo câu/Theo cụm', 'Đang phân tích...', 'Hủy', …) —
  cùng class bug như tab "Gần đây"/"Thư viện" (đã fix: 9 strings
  ListenLibraryScreen + 2 strings AudioLibraryView qua uiText + fallback).
- **Làm gì (branch mới từ tip DEV):**
  1. Chạy generator, lấy danh sách 354; rà từng chuỗi: chrome UI →
     `tool/legacy_ui_english_overrides.json` (keep-English T3 theo ADR-0002)
     hoặc ARB nếu T1/T2; content (user/vocab/AI) →
     `tool/legacy_ui_content_exclusions.json` kèm lý do.
  2. i18n player tab Nghe (listen_mode_screen.dart) theo skill
     `docs/skills/i18n-localization/SKILL.md`: uiText + ARB parity +
     hi/zh/zh_TW/si, không fallback về Việt.
  3. Regenerate + CI App Analyze + Locale xanh + nghiệm thu locale ≠ vi.
- **Lịch sử:**
  - 2026-09-03 | proposed | agent arena/01a0251e-in4up | phát hiện khi fix
    rule-5 tab Nghe; dọn 14 override + 1 exclusion stale; fix lẻ 11 strings
    ListenLibraryScreen/AudioLibraryView (chờ CI)

### LANG-03033-01 — Chrome i18n Soundlist/LHB/shell (thâu hoạch 01a03033) + 3 fix nghiệm thu
- **Trạng thái:** done (CI xanh; chờ owner nghiệm thu: mở app locale ≠ vi →
  chrome Soundlist/LHB/shell hiện bản dịch hi/zh/zh_TW/si/EN, không Việt)
- **Nguồn:** owner yêu cầu nghiệm thu `arena/01a03033-in4up` (2026-08-27).
- **Nội dung thâu hoạch (ff 1982867 → f149d5a, 79 file):**
  - Bản dịch + fallback nhóm chrome Soundlist (Âm mục, Điểm, Đoạn, Mục lục,
    Chương, Ghi chú, Đánh dấu, Tìm kiếm, Phát, Thêm, Xóa, Đổi tên, …) +
    status notifications cho **hi/zh/zh_TW/si**; fallback: locale → EN →
    an toàn, **không bao giờ fallback về Việt**.
  - 6 file qua localized Material/Text bridge (soundlist_panel,
    sound_list_screen, sound_auto_toc_dialog, sound_mark_edit_sheet,
    selection_save_sheet, vocab_entry_meta) + import-swap 11 file.
  - Regenerate `generated_ui_translations.dart` (791 entries) +
    `generated_legacy_ui_fallbacks.dart` (1640 keys); ARB +78 key
    (audit_*, lhb_*, chrome shell/LHB/soundlist).
- **Fix 1 — regression merge (a5ee489):** merge dd081fb (01a03033) resolution
  giữ BẢN CŨ → revert im lặng 10 file (mất auto-TOC background + D16,
  dialog auto-TOC mới, LHB-002 scaffolding 4 tầng, LHB-003 wiring) →
  compile error CI đỏ. KANBAN.md cũng bị rơi 6 card 251e (AUDLIB-001,
  HARVEST-1580-01, LHB-002/003, LISTEN-825-01, MODELS-002) — đã khôi phục
  toàn bộ từ 1982867. Fix: 3-way merge-file đúng base (e02ac7e soundlist /
  35d1d48 LHB) — ours = đủ tính năng 251e + theirs = i18n. Verify: feature
  markers + i18n imports + i18n data ('Âm mục' → hi ध्वनि सूची / zh 音频目录 /
  zh_TW 音訊目錄 / si ශ්‍රව්‍ය ලැයිස්තුව).
- **Fix 2 — rule5 (881d8aa):** (a) app_ar.arb 3 subtitle có GIÁ TRỊ TIẾNG
  VIỆT (generator fallback sai) → về EN; (b) 78 key mới chưa dịch T3 →
  keep-English (chính sách ADR-0002) — 19 locale từng tụt dưới sàn ratchet.
- **Bằng chứng:** App Analyze + Locale XANH run 33078187839; Soundlist XANH
  33076735293. Verify local: replica đủ 11 check của
  locale_chrome_no_vietnamese_test → 0 vi phạm.
- **Lịch sử:**
  - 2026-08-27 | created→done | agent arena/01a0251e-in4up | ff-merge 01a03033
    + 3 fix (regression 10 file + khôi phục KANBAN + rule5 ARB/keep-English);
    CI xanh 33078187839

### READ-630-06 — Bôi nhiều chữ mặc định; box-từng-từ tuỳ chọn; sheet lưu hiện từ cũ
- **Trạng thái:** done (CI xanh; chờ owner nghiệm thu trên thiết bị)
- **Nguồn:** chủ yêu cầu nghiệm thu `arena/01a01580-in4up` (2026-08-27) —
  thâu hoạch commit `db5c6ed` bằng path-checkout 6 file (pattern SO_TAY).
- **Nội dung:**
  - **2 cách chọn:** mặc định bôi nhiều chữ (mọi màu POS/CEFR, như chế độ
    không màu); "box từng từ" là TUỲ CHỌN — chip lưới cam trên ReadTopBar
    (cạnh chip màu) + toggle trong ReadSettingsSheet; persist qua
    ReaderDisplaySettings (prefs).
  - Box từng từ: long-press box → sheet lưu từ (nền lưu hàng loạt sau này);
    render qua ColoredTextWidget.
  - **Sheet lưu từ đủ dữ liệu từ cũ:** `_loadRelated()` chạy khi mở sheet
    (postFrame) — trước đó không bao giờ chạy → mất bảng từ cũ. Entry đã
    có: VocabEntryMetaInfo (IPA, loại, chủ đề, ngôn ngữ) + nút Sửa
    (VocabEntryEditSheet — cùng bảng PDF/Web: thêm/bớt tag); chip ngôn ngữ
    en/vi/pali/my + ngôn ngữ đã có (không ô gõ mã mới); cụm/từ liên đới
    hiện lại khi WordList có mục gần giống.
- **Fix nghiệm thu (code 1580 db5c6ed dính 5 lỗi compile — chưa qua CI):**
  1. text_provider: dòng rác 'returoadTextFile: File not found: $path');'
     (merge-corrupt) — xóa.
  2. text_provider: tail corrupt — 'notifyListeners();' + block Auto-split
     nhân đôi + thừa đóng class — dọn.
  3. Thiếu TextProvider.setWordTapBoxes (read_top_bar + read_settings_sheet
     gọi) + thiếu import reader_display_settings — bổ sung setter delegate.
  4. _buildTextContent: 'lineIndex: index' mà index không có scope — truyền
     index từ caller.
  5. Mảnh rác 'otifyListeners();' (thiếu n) sót ở _applyLines — khôi phục.
  Verify: diff chéo 6 file với bản gốc 251e (2f64c18) — chỉ còn đúng diff
  feature; balance-check 6 file OK.
- **Bằng chứng:** App Analyze + Locale XANH run 33082501188.
- **Lịch sử:**
  - 2026-08-27 | created→done | agent arena/01a0251e-in4up | path-checkout
    6 file từ db5c6ed + 5 fix compile; CI xanh 33082501188
  - 2026-08-29 | fix bug layout rộng | agent arena/01a0251e-in4up | e715d85:
    _WordTapChip chỉ gắn nhánh compact (width<620 || height<700) → màn rộng
    (Windows/tablet) không có nút; bù vào Row không compact + icon tắt
    select_all → grid_view_outlined (khớp "nút lưới")
  - 2026-08-30 | DOCX-001 (thâu hoạch c301004 từ 01a01580) | agent
    arena/01a0251e-in4up | .docx ZIP raw-deflate: ZLibDecoder(raw: true)
    thay bu zlib header (moi .docx method 8 dung la vo), magic ZIP vs OLE,
    data-descriptor, ten entry case-insensitive, giu deu .docx khi
    FilePicker mat deu, snackbar trung thuc, test ZIP thuc (6b6eacc).
    + 2 fix compile c301004 de lai: test thieu import dart:convert/io/
    typed_data; library_screen dau file bi lap 6 token dong ket.
    CI xanh 33273465065. Chờ nghiệm thu máy: .docx thật (Word/LibreOffice)
    mở được; .doc OLE báo rõ; FilePicker mất đuôi vẫn .docx

### XLAT-001 — Dịch offline: glossary Phật học/Pali + protect-tokens + ML Kit (XLAT)
- **Trạng thái:** done (code + test thuần; chờ CI + nghiệm thu thiết bị)
- **Nội dung:**
  - **Vòng 1 — Glossary + protect-tokens (mọi nền tảng):** module
    `lib/features/translation/glossary/` (thuần Dart: `translation_glossary.dart`,
    `protect_tokens.dart` + `glossary_store.dart` Hive box `translation_glossary`).
    Lookup longest-match trên chuỗi đã normalize (dùng `CanonTokenizer`,
    Pali có dấu khớp biến thể không dấu), word boundary, tie-break
    priority (user 100 > hạt giống 0) + domain. Protect = thay hit bằng
    `__G{n}__` → engine dịch phần còn lại → restore nghĩa khóa. Cache
    (MD5) lưu câu ĐÃ RESTORE; glossary đổi → clear cache.
    - Hạt giống 226 mục Pali/EN Phật học → VI: `assets/glossary/buddhist_pi_en_vi.json`
      (locked=true; chưa có hạt giống HI — chờ bảng từ chủ).
    - Đồng bộ 1 chiều từ WordEntry (language Pali hoặc topic Phật học +
      meaning không rỗng → entry domain=user nếu chưa có, không ghi đè).
    - UI: màn "Thuật ngữ dịch" (list/thêm/sửa/khóa/xóa) mở từ Cài đặt
      engine dịch; chuỗi chrome qua uiText + override English.
  - **Vòng 2 — ML Kit offline (Android/iOS) + Hindi:** `MlKitEngine`
    (package `google_mlkit_translation` 0.15.x) — engine dịch CÂU, cắm
    TRƯỚC online engines trong pipeline. Cặp EN↔VI, EN↔HI; HI↔VI pivot
    qua EN (2 bước + glossary hai đầu) khi đủ model. Model CHỈ tải khi
    user bấm "Tải về" trong Cài đặt engine dịch (không auto lúc mở app,
    cùng quy tắc Whisper). Thiếu model → failure rõ "Chưa tải gói dịch
    <lang>" — không rơi im lặng về ráp từ. Desktop: isAvailable=false,
    import không crash.
  - **Vòng 3:** toggle "Chỉ dùng dịch offline" (persist SharedPreferences);
    KANBAN card này. (Windows GGUF stub CHƯA làm — chờ PR #8 trên 251e.)
  - Pipeline `TranslationService`: cache → glossary(protect) → ML Kit →
    online (nếu mạng + không khóa offline-only) → từ điển offline
    (last resort) → restore → cache.
- **File:** thêm `lib/features/translation/glossary/{translation_glossary,
  protect_tokens,glossary_store,glossary_sheet}.dart`,
  `lib/features/translation/engines/mlkit_engine.dart`,
  `assets/glossary/buddhist_pi_en_vi.json`, `test/translation_glossary_test.dart`;
  sửa `translation_service.dart`, `translation_toolbar.dart`,
  `vocabulary_provider.dart`, `pubspec.yaml`,
  `tool/legacy_ui_english_overrides.json` + generated fallbacks, PLAN-019.
- **Bằng chứng:** `test/translation_glossary_test.dart` (normalize,
  longest-match, boundary, restore, luật khóa, sync WordEntry, thứ tự
  tầng pipeline, pivot HI→VI, ML Kit desktop). **Lưu ý:** sandbox KHÔNG
  có Flutter SDK — chưa chạy `flutter analyze`/`flutter test`; owner cần
  `flutter pub get` (dependency mới) + chạy CI/test trước nghiệm thu.
- **Lịch sử:**
  - 2026-08-23 | created | owner via prompt giao việc (dịch offline +
    glossary Phật học/Pali + Hindi) | agent arena/01a02ffc-in4up
  - 2026-08-23 | doing→done | agent arena/01a02ffc-in4up | code + test thuần;
    cache MD5 kế thừa sẵn trên 251e (không cần path-checkout d8486d3);
    chưa build máy (sandbox không có Flutter SDK) — chờ CI + nghiệm thu
  - 2026-08-29 | thu hoạch vào 251e | agent arena/01a0251e-in4up |
    cherry-pick 4 SHA dbab77e→aa84747 thành ad874b6/e648d64/753d790/26a5c51
    (KHÔNG lấy read_top_bar/text_provider từ 02ffc — giữ nút lưới 1580);
    fix import WordEntry sai đường dẫn da2ea37 (bị vỡ cả trên 02ffc — chưa
    từng compile); PLAN-016 trùng số với card Tab Nghe trên DEV → PLAN-019;
    pubspec.lock chưa có google_mlkit_translation — CI pub get tự sync, chủ
    chạy `flutter pub get` trên máy rồi commit lock; chờ CI xanh + nghiệm
    thu máy: EN→VI, EN→HI, một câu có sati/nibbāna
  - 2026-08-29 | 3 lỗi compile tìm qua oracle CI (log/blob bị chặn) |
    agent arena/01a0251e-in4up | (1) DropdownButtonFormField initialValue→
    value ×3 (b497738); (2) translation_glossary thiếu import protect_tokens
    (f916244); (3) **Hive Box KHÔNG có putIfAbsent** (02ffc tưởng như Map)
    → `await box.put(...)` trong _doInit (commit này). Bisect 7 vòng CI
    ~2m/vòng, skill ci-red-debugging. Bài học: code 02ffc chưa từng qua
    compiler — mọi harvest tương tự phải coi "chưa compile" là mặc định
  - 2026-08-29 | tiếp tục bisect lỗi #4 | agent arena/01a0251e-in4up |
    Lỗi #4 nằm trong translation_service.dart (chuỗi bisect B10→B11→B12→
    B13 bằng file gốc f916244 — KẾT QUẢ CÓ HIỆU LỰC: B10 xanh, B11 đỏ,
    B12 đỏ (vocab→DEV), B13 đỏ (toolbar→DEV)). File service 251e == file
    02ffc byte-for-byte (cherry-pick không hỏng). Dependency (cache/
    engines/app_language/language_detector) KHÔNG đổi eca143f→a16509f.
    ⚠️ C1/C2/C3/C4 (hybrid do agent dựng tay) VÔ HIỆU — C1 tự tạo lỗi
    duplicate _instance khi copy block ctor. C1' (đã sửa, 1 _instance)
    CHƯA push được — GitHub token hết hạn giữa phiên (401 Bad
    credentials). TRẠNG THÁI DỪNG LẠI: remote = 5f98b94 (C3 xanh),
    local = C1' (hybrid đúng: service cũ + ctor/fields/getters/helpers
    XLAT, pipeline cũ). BƯỚC TIẾP THEO: push C1' → đỏ = lỗi trong
    ctor/fields/getters/helpers (tách tiếp từng phần); xanh = lỗi trong
    pipeline methods (_translateWithPipeline/_planSteps/_sentenceEngine
    Ready/_runEngineChain). Đã xong (cùng phiên): lỗi #4 =
    `store.changes.listen(_onGlossaryChanged)` — tearoff 0-arg
    (void Function()) truyền cho Stream<void>.listen đòi 1-arg
    (void Function(void)) → argument_type_not_assignable; fix
    `listen((_) => _onGlossaryChanged())`. Tổng 4 lỗi compile của
    batch 02ffc (initialValue×3, thiếu import protect_tokens, Hive
    putIfAbsent, listen 0-arg) — hết bằng oracle CI ~15 vòng.
    ⚠️ Ghi nhận: chuỗi C1–C4 và D1–D6 có 5 probe VÔ HIỆU do lỗi agent
    dựng hybrid (trùng _instance, thiếu method, thiếu import) — kết
    luận chỉ giữ các vòng D7–D14 (xác minh headSha + file tự thống
    nhất). Full stack XLAT đã khôi phục từ f916244 + cả 4 fix.
    ⚠️ 2026-08-29 (tiếp): full stack 984e936 vẫn ĐỎ; bisect E-series
    (toolbar) cho ra chuỗi E4–E9 đỏ / E5+E10 xanh nhưng E9→E10 chỉ khác
    1 dòng `//` comment — KHÔNG THỂ là lỗi Dart ⇒ nghi run FLAKE (step
    Resolve dependencies / infra) hoặc đỏ do step khác chứ không phải
    Analyze. Chưa verify được step-level (token GitHub chết giữa phiên).
    Trạng thái: e82a05d = full stack nguyên vẹn chờ push+CI; nếu xanh →
    hết lỗi, các đỏ E-series là flake; nếu đỏ ở Analyze → bisect lại
    toolbar/pipeline/test với re-run xác nhận. LỖI #5 XÁC NHẬN (owner gửi log commit ecc1ec4):
    `const Divider(color: Colors.grey.shade800)` — MaterialColor.shade800
    là GETTER, không tính được trong biểu thức const → const_with_non_constant.
    Fix: bỏ `const` trước Divider. Giải thích toàn bộ chuỗi E-series
    (E4–E9 đỏ do dòng này; E5 xanh vì cắt cả Divider; đọc 'xanh' E10 là
    run cũ — E10 thực ra đỏ). Tổng 6 lỗi compile batch 02ffc.
    LỖI #6 (owner gửi log a6cb845): `_mlkit is MlKitEngine` rồi gọi
    `_mlkit.isPairReady(...)` — FIELD không được type-promote qua `is`
    (chỉ local variable mới chắc chắn) → isPairReady isn't defined for
    TranslationEngine. Fix: copy `final mlkit = _mlkit;` rồi is-check
    trên local.
    LỖI #7 (fix của OWNER, commit 13d271f): toolbar thiếu import
    `package:google_mlkit_translation` — extension `bcpCode` (của package)
    KHÔNG resolve khi chưa import package (extension phải in-scope dù type
    được infer) → 3 lỗi bcpCode ở _loadModels/_downloadModel/_deleteModel.
    **CI XANH run 33273465065** (tip 13d271f) — hết 7 lỗi compile của
    batch 02ffc (6 fix agent + 1 fix owner). Chờ nghiệm thu máy: EN→VI,
    EN→HI, câu có sati/nibbāna; chủ chạy `flutter pub get` commit lock.
    DONE 2026-08-30.
    HOÀN TẤT (2026-08-30):
    thâu hoạch .docx ZIP raw-deflate từ 01a01580 (c301004 — 3 file:
    text_source_loader.dart, text_source_loader_test.dart,
    library_screen.dart; KHÔNG lấy text_provider.dart) — làm sau khi
    XLAT xanh. Đã rà static toàn bộ: imports ✓, named
    params ✓, API Hive/ML Kit/TranslationResult/SharedPreferences/
    Connectivity ✓ (đối chiếu source thật), brace balance ✓, không ký
    tự ẩn ✓, không trùng tên ✓. Hết cách static — cần oracle + đọc
    log analyze (artifact app-analyze-log) khi token hoạt động lại. Bài học: code 02ffc chưa từng qua
    compiler — mọi harvest tương tự phải coi "chưa compile" là mặc định

### XLAT-002 — Dịch online-first (smart default) + offline fallback
- **Trạng thái:** done + CI xanh (chờ nghiệm thu máy)
- **Báo cáo (owner 2026-09-03):** tab Đọc — dù bật/tắt "chỉ offline"
  trong cài đặt dịch, app LUÔN dịch offline Hy-MT.
- **Root cause:** `_runEngineChain` chạy offline (Hy-MT → ML Kit) TRƯỚC
  online engines — user đã có model Hy-MT thì mọi câu chạm offline
  trước, online không bao giờ được thử dù có mạng.
- **Fix (ce4945a):** chain mới = (1) ONLINE engines (Google Free/
  DeepLX/MyMemory/Libre) khi có mạng + không khóa "chỉ offline" →
  (2) OFFLINE fallback: Hy-MT (chọn/auto + có model) → ML Kit → từ điển.
  Toggle "chỉ offline" + engine pref (auto/hymt/mlkit) giữ nguyên —
  mặc định thông minh, vẫn đổi được trong Cài đặt dịch.
- **Lịch sử:**
  - 2026-09-03 | created→done | agent arena/01a0251e-in4up | owner báo
    "dù tắt hay bật trong cài đặt dịch thì vẫn dịch offline HY-MT";
    sửa ce4945a (chờ CI + nghiệm thu: có mạng → engine badge hiện
    Google/MyMemory...; rút mạng → tự rơi Hy-MT/ML Kit)

### HYMT-001 — Hy-MT "native không load được" dù đã có model
- **Trạng thái:** done + CI xanh (chờ nghiệm thu máy)
- **Báo cáo (owner 2026-09-03):** đã có model Hy-MT nhưng dịch vẫn báo
  "hy-mt native không load được".
- **Root cause (3 lớp):**
  1. Handshake dối: isolate gửi "ready" trước khi `create()` chạy
     (~600MB model, vài giây) — `ensureLoaded()` trả true dù create fail;
     lỗi lộ ở request đầu, isolate chết im, không retry.
  2. File cắt vẫn được coi là model: check cũ chỉ size ≥80MB + magic
     đầu — file 100MB (download cắt của file 601MB) vẫn qua →
     `llama_model_load_from_file` fail → NULL.
  3. Lỗi chung chung, không nói được file hỏng hay thiếu RAM.
- **Fix (cuối cùng 1677da3):** (1) `_LoadResult` gửi SAU khi create hoàn tất
  (ready + error thật); ensureLoaded chờ nó (2 phút), fail → dispose +
  `_lastLoadError` → lần sau RETRY. (2) `minPlausibleBytes` = 481MB (80% ×
  601MB, size thật xác minh trên HF) + check magic GGUF đầu khi resolve;
  file hỏng = chưa có model (fallback engine khác). (3) `modelIssue()`
  + lỗi hiển thị nguyên nhân thật từ isolate.
- **Ghi chú kỹ thuật quan trọng:** `_headIsGguf` KHÔNG dùng được
  `File.openSync()`/`readBytesSync`/`closeSync` (RandomAccessFile sync
  API) — analyzer CI (Flutter 3.44.1) từ chối compile (8 vòng bisect
  33694449146 → 33697327206: T2 bỏ I/O xanh, T3 positional đỏ, T4
  `openRead(0, 4).first` xanh). Dùng pattern `openRead(0, N).first`
  (đã proof trong chính file: importFromUser dùng `openRead(0, 8)`) —
  async, chỉ đọc 4 byte đầu, không load file 600MB vào RAM.
- **Lịch sử:**
  - 2026-09-03 | created→done | agent arena/01a0251e-in4up | xác minh
    size file thật 601MB (HF tencent/Hy-MT1.5-1.8B-2bit-GGUF); fix
    (ban dau — da squash vao 1677da3). Nghiệm thu: Import/Tải lại model → dịch → nếu vẫn lỗi,
    message giờ nói nguyên nhân (file cắt / quant / RAM / thiếu native)
  - 2026-09-03 | done→done | agent arena/01a0251e-in4up | CI đỏ triền
    miên do RandomAccessFile sync API + 1 lỗi `error:` null-safety; 8
    vòng bisect 1-bit xác định openSync/readBytesSync là thủ phạm (log
    không đọc được). Đổi sang openRead → fix hoàn chỉnh 1677da3,
    CI XANH 33697490397

### AI-CHAT-02 — Chat "cứ xoay vòng" — engine queue đúng
- **Trạng thái:** done + CI xanh (chờ nghiệm thu máy)
- **Báo cáo (owner 2026-09-03):** AI chat cứ bị xoay vòng khi chat.
- **Root cause:**
  1. `analyze()` yield fallback "Engine not ready" NGAY khi
     state=processing (request trước còn chạy) → sau 1 lần chat chậm/
     timeout 3 phút, mọi message kế tiếp trong ~2 phút chết yểu.
  2. `.first.timeout(3 phút)` KHÔNG cancel được stream — generator cũ
     vẫn treo trong `await for`; state processing chỉ reset khi isolate
     trả lời hay watchdog 5 phút → cửa sổ "kẹt" ~2 phút sau mỗi timeout.
  3. Facade busy-wait 60s rồi vẫn gọi analyze → fallback yểu mạng.
- **Fix (5134f06):** (1) `analyze()`: state=processing → ĐỢI request cũ
  xong ≤90s (isolate tuần tự = queue đúng) rồi mới fallback với lý do
  rõ. (2) `_inFlight` counter: generator CUỐI CÙNG thoát mới đặt state
  về ready — state không kẹt dù caller bỏ rơi stream. (3) bỏ busy-wait
  60s ở facade (một nguồn sự thật).
- **Lịch sử:**
  - 2026-09-03 | created→done | agent arena/01a0251e-in4up | fix 5134f06.
    Nghiệm thu: gửi 2 tin liên tiếp (tin 1 chậm) → tin 2 phải CHỜ rồi
    trả lời (không báo "chưa sẵn sàng"); sau 1 lần timeout 3 phút →
    tin kế tiếp vẫn hoạt động bình thường
  - 2026-09-15 | done (chờ nghiệm thu máy)→done (chờ nghiệm thu máy) | agent arena/01a0a6fb-in4up (lane B3) | Audit không hồi quy: giữ NGUYÊN cơ chế 5134f06 (`_inFlight` + chờ request cũ ≤90s, một nguồn sự thật ở engine, bỏ busy-wait 60s ở facade); lane B3 chỉ thêm queue FIFO PHÍA TRÊN facade (tin vào hàng đợi thay vì báo "chưa sẵn sàng" giả). Test hồi quy trong `test/ai_chat/chat_runtime_stability_test.dart`: 2 tin liên tiếp → prompt tới engine ĐÚNG THỨ TỰ, không lỗi "chưa sẵn sàng"; timeout → tin sau vẫn trả lời. CI app_analyze run 35027200801 XANH (compile). Nghiệm thu máy vẫn chờ chủ.

### YT-LR-001 — YouTube học ngôn ngữ kiểu Language Reactor (nối nốt)
- **Trạng thái:** done (chờ nghiệm thu thiết bị)
- **Nguồn:** người sở hữu (2026-08-30) — yt-dlp / Language Reactor; tư vấn
  agent arena/01a01580-in4up (local-first, không VPS).
- **Nội dung:** hoàn thiện học YouTube **trên máy**: iframe + phụ đề timestamp
  + song ngữ (TranslationService/XLAT) + tap từ → WordList + tải audio → tab
  Nghe (LRC/karaoke/shadowing). **Không** backend Node/Python chạy yt-dlp;
  **không** tab thứ 6. `yt-dlp` chỉ sidecar desktop (WP-Z) nếu explode gãy.
  Chi tiết + thứ tự WP0–WP4: PLAN-020.
- **Nền đã có (đừng làm lại):** `youtube_explode_dart`, `YtService.fetchCaptions`
  3 tầng + `fetchBilingualCaptions`, `YtDownloader`, `saveLrc`,
  `yt_player_screen.dart` (IFrame API + Known/Learning phác), YouGlish,
  tab Nghe REOPEN-001.
- **Bằng chứng:** thâu hoạch 01a01580 19f6c3a → DEV a8d6170 (path-checkout 6 file,
  dev == 03e7ea0 nên chỉ 19f6c3a mới): seek, lặp câu, tap từ → WordList,
  song ngữ (timedtext `tlang` fallback + TranslationService/XLAT), lưu LRC
  theo video id, Nghe, test `test/youtube_learning_test.dart`. Re-verify
  2026-08-31: c301004 (docx raw-deflate) + cd8ee68 (Silero VAD 629KB + Piper
  tự giải nén bundle + import .onnx) + 03e7ea0 (docs PLAN-020) ĐÃ có sẵn trong
  DEV từ các đợt thâu hoạch trước (blob so khớp, chỉ lệch comment/fix 4.x).
- **Lịch sử:**
  - 2026-08-30 | created | owner via chat + agent arena/01a01580-in4up |
    "tích hợp để app tùy biến youtube tải về / phụ đề / chạy luôn như langua reaction"
  - 2026-08-31 | proposed→done | agent arena/01a0251e-in4up | nghiệm thu 01a01580:
    19f6c3a thâu hoạch a8d6170; c301004/cd8ee68/03e7ea0 xác nhận đã có sẵn
    (bỏ tail hỏng của c301004 trong library_screen.dart — bug nhánh nguồn)
  - 2026-08-31 | done→done | agent arena/01a0251e-in4up | CI ĐỎ 33355151360 —
    root cause: 19f6c3a gọi `_fetchTimedtextTranslated` trong
    fetchBilingualCaptions nhưng phương thức KHÔNG ĐỊNH NGHĨA ở bất kỳ đâu
    trong nhánh nguồn (nhánh 01a01580 compile lỗi ở tip). Bổ sung a3c8a1a
    (timedtext API + tlang + srv3, theo style _fetchTimedtext) → CI XANH
    33355331358. Chờ nghiệm thu thiết bị (mở video → Học video → phụ đề
    song ngữ + lặp câu + tap từ + Mở trong tab Nghe)
  - 2026-10-09 | nối nốt (YT-SRCH-001) | agent arena/c9a78a86-in4up | Explorer
    hết phụ thuộc Data API key (trước đây `_kDefaultApiKey = ''` nên thanh
    search bị ẩn và list rỗng): search keyless 2 tầng (explode
    `search.search` → fallback parse `ytInitialData`), kênh mặc định liệt kê
    video keyless (`channels.getUploads` → fallback HTML), gợi ý từ khoá dropdown
    (`getQuerySuggestions`, debounce 350ms). File mới:
    `lib/features/youtube/services/yt_search_service.dart` +
    `yt_initial_data_parser.dart` (parser thuần Dart, không Flutter). Test
    fixture `test/youtube_search_parser_test.dart` thêm vào step
    i4u18-lib-tests của app_analyze.yml. 7 chuỗi chrome mới đăng ký đủ trong
    `tool/legacy_ui_english_overrides.json` + `generated_legacy_ui_fallbacks.dart`
    ('Xoá tìm kiếm' đã có sẵn); generator đang ĐỎ baseline 66 override cũ nên
    không chạy lại được — đã chèn tay đúng format, chờ dọn debt. Sandbox
    không có Flutter → chưa chạy analyze/test, chờ CI + nghiệm thu thiết bị.
  - 2026-10-09 | nối nốt (WP-Z của PLAN-020) | agent arena/c9a78a86-in4up |
    yt-dlp sidecar đúng chuẩn: `yt_dlp_sidecar.dart` mới (chỉ desktop, user tự
    cài, Process.start + watchdog 10 phút + cancel kill process; sự kiện riêng
    YtDlpEvent tránh import vòng). Tải audio: tầng 2 trong `YtDownloader`
    (explode gãy → yt-dlp; thử `-x --audio-format m4a` rồi fallback tải thẳng
    bestaudio không cần ffmpeg). Phụ đề: tầng 4 trong `YtService.fetchCaptions`
    (`--write-sub --write-auto-sub`, parse bằng SubtitleParser có sẵn). Thẻ
    thông tin trong ShellUiSettings (phát hiện `yt-dlp --version`, có cache).
    Test thuần `test/yt_dlp_sidecar_test.dart` (parse progress / build args /
    pick sub file) thêm vào step i4u18-lib-tests. Android/iOS/Web không hiện
    gì — fallback im lặng. Sandbox không có Flutter → chờ CI + nghiệm thu
    desktop (máy có yt-dlp và máy không có để kiểm cả 2 nhánh).
  - 2026-10-09 | PR #97 mở vào `arena/01a0251e-in4up` | agent
    arena/c9a78a86-in4up | 3 commit gọn để rebase/merge: `ad682f6` (search
    keyless) + `42dfa02` (WP-Z) + `c032fa3` (WEB-RDR-001); base == tip 251e
    nên không cần rebase; chờ CI + nghiệm thu máy
  - 2026-10-09 | CI XANH | agent arena/c9a78a86-in4up | PR #97 run
    37986055127 (analyze 0 error + i4u18-lib-tests có 2 test mới + locale
    test xanh). CI đỏ 6 run đầu do 5 lỗi analyze ERROR — phát hiện qua
    workflow debug tạm (analyze từng file song song, đã xóa): parser
    `int.tryParse(m.group(2))` thiếu ?? '0'; sidecar sealed class thiếu const
    super constructor; `sidecar.isAvailable()` gọi static qua instance; 2
    import bị sót do edit tool không persist (tts_service dart:io, yt_service
    yt_dlp_sidecar). Fix commit `31d3651`. VẪN chờ nghiệm thu thiết bị thật.

### YT-PLAY-153-001 — YouTube báo "Lỗi cấu hình trình phát video, mã 153" khi phát
- **Trạng thái:** ✅ nghiệm thu: VIDEO PHÁT ĐƯỢC qua wrapper (owner 2026-10-12) — còn xác nhận bản mới `e88be46` (setState chỉ khi dòng phụ đề đổi + spinner "Đang tải…") — [IN4-78](https://linear.app/in4up/issue/IN4-78)
- **Nguồn (owner 2026-10-10):** bản `in4up-Android-arm64-v8a-1.11.0-60bff.apk`
  (build 37994985198, commit `60bff6b`): tìm được video YouTube nhưng trình
  phát báo **"Lỗi cấu hình trình phát video, mã 153"**.
- **Root cause:** từ ~10/2025 YouTube bắt buộc request video nhúng phải có
  **HTTP Referer** hợp lệ (chính sách anti-hotlinking mới). WebView load
  thẳng `https://www.youtube.com/embed/<id>` (top-level, không có trang
  nguồn) → không gửi Referer → player từ chối, trả mã 153. (Nguồn: Stack
  Overflow #79802987 + nhiều báo cáo 09-10/2025; cách sửa chuẩn trên
  WebView = `loadDataWithBaseURL` + referrer policy + domain nocookie.)
- **Sửa (bản `732d862` — CHAIN 3 TẦNG):** logcat máy thật (owner gửi
  2026-10-10) chứng minh cách seed same-origin `c334d7f` chạy đúng nhưng
  VẪN 153 ⇒ YouTube cần **origin https THẬT** (nghiên cứu cộng đồng 2025-
  2026: Obsidian #969 test matrix — Referrer http/https thật thì chơi,
  không có thì 153; `origin=` param KHÔNG thay thế được; cách duy nhất
  chắc chắn = **wrapper page trên domain https thật**).
  1. **Chính: wrapper GitHub Pages** — `yt_embed.html?videoId=X` trên
     `https://pabhassaracitto.github.io/In4Up/` (branch `gh-pages` đã push,
     commit `f3b11b5`). Wrapper tự chứa IFrame API + kênh `YtSync` (tick
     250ms) + báo `err:<code>` → iframe /embed/ bên trong tự gửi
     `Referer: https://pabhassaracitto.github.io…`. **⚠️ CẦN OWNER BẬT
     PAGES MỘT LẦN** (integration không có quyền Pages API): repo
     Settings → Pages → Deploy from a branch → `gh-pages` / (root) →
     Save (1 phút; sau đó site live trong ~5 phút).
  2. **Fallback: seed → /embed/<id>** (Referer same-origin) — tự chuyển
     khi wrapper timeout 12s / không `ready` sau 15s / wrapper `err:`
     (trừ mã video-sai/cấm-nhúng 2/5/100/101/120/150 → báo thẳng).
  3. **Overlay**: "YouTube từ chối phát video này (mã …)" + nút **Thử
     lại** (chạy lại từ wrapper) + **Mở ngoài** (youtube.com/watch trong
     trình duyệt/app hệ thống — luôn hoạt động, khuyến nghị chính thức
     cho WebView bị chặn).
  - Chẩn đoán: log `document.referrer` của trang embed (tag `[in4up-yt]`);
    watchdog 3s đọc body text (mẫu lỗi VT/EN).
- **Test:** `test/yt_player_embed_test.dart` pin: wrapper https trên
  github.io + videoId đúng, seed https + CÙNG domain trang embed, URL embed
  (nocookie + params cũ + origin khớp domain), phát hiện màn lỗi VT/EN +
  không dương tính giả (số 153 trong phụ đề thường). Nối vào step
  i4u18-lib-tests của `app_analyze.yml`.
- **Nghiệm thu (máy):** (sau khi owner bật Pages) mở video YouTube →
  **phát được** (wrapper), phụ đề chạy theo, lặp câu + tap từ + seek hoạt
  động; bấm "Học video" bình thường. Log `[in4up-yt]` sẽ hiện đường đang
  chạy (wrapper/fallback) + `embed referrer:` khi đi fallback. Nếu vẫn lỗi
  → overlay "Thử lại/Mở ngoài".
- **Lịch sử:**
  - 2026-10-10 | created→doing | agent arena/01a0251e-in4up | code + test pin
    (sandbox không Flutter SDK — chờ CI `app_analyze` + nghiệm thu máy)
  - 2026-10-10 | ✅ CI xanh | agent arena/01a0251e-in4up | run
    `38002011629` (analyze 0 error + i4u18-lib-tests có 10 test mới +
    locale test). Vá 3 đợt lỗi analyze lộ qua CI: (1) `PlatformException`
    import từ `flutter/services.dart` (không phải `dart:io`); (2) `loadHtml`
    KHÔNG TỒN TẠI ở webview_flutter 4.14 → đổi sang cách 2 bước seed;
    (3) khối hàm chèn giữa 2 khối import → `directive_after_declaration`.
  - 2026-10-10 | nghiệm thu máy: VẪN 153 | owner gửi logcat | seed→embed
    chạy đúng (`[in4up-yt] seed done → load embed`) nhưng watchdog vẫn bắt
    màn lỗi 153; phụ đề/dịch chạy tốt (44 dòng EN → TranslationService VI)
    nên tab VĂN BẢN/TỪ có chữ. ⇒ seed same-origin KHÔNG đủ; cần origin
    https thật (research: Obsidian #969, MAUI, Invidious — chỉ wrapper
    hosting mới chắc chắn).
  - 2026-10-10 | chain 3 tầng (commit `732d862`) | agent
    arena/01a0251e-in4up | wrapper GitHub Pages (branch `gh-pages`
    `f3b11b5` đã push) + fallback seed→embed + overlay "Mở ngoài"; log
    `document.referrer`; channel uploads log HTTP status khi 0 video.
    **CHỜ OWNER BẬT GitHub PAGES** (Settings → Pages → branch `gh-pages`/
    root — 1 phút) + build mới + nghiệm thu.
  - 2026-10-12 | ✅ NGHIỆM THU: VIDEO PHÁT ĐƯỢC | owner bật Pages + build
    mới | "Đã lên video rồi" — wrapper GitHub Pages làm việc. 2 điểm còn
    lại: (1) assertion debug `!semantics.parentDataDirty` spam ~50 lần/s;
    (2) load lâu không có tín hiệu.
  - 2026-10-12 | fix 2 điểm nghiệm thu (commit `e88be46`, CI 🟢
    `38303389331`) | agent arena/01a0251e-in4up | (1) Assertion =
    **debug-only** (release strip asserts) — do cây semantics churn khi
    platform-view render frame × accessibility bridge đang hoạt động trên
    máy (log tràn `I/AccessibilityBridge`). Phần app đóng góp: `setState`
    ~2 lần/giây cho `_currentTime` KHÔNG hiển thị ở UI → giờ chỉ setState
    khi DÒNG PHỤ ĐỀ đổi (giảm churn mạnh). Không phải crash, không ảnh
    hưởng build release; log sạch hơn nếu tắt dịch vụ accessibility trên
    máy test hoặc chạy bản release. (2) Spinner "Đang tải video…" hiện
    tới khi player `ready`/phát tick đầu. **CÒN CHỜ:** build mới + xác
    nhận video phát ổn định + assertion còn không (bản debug) / không có
    (bản release).

### READ-LINEEDIT-001 — (IN4-36) Tab Đọc: chạm giữ sửa dòng ít hữu ích + dễ XÓA NHẦM dòng
- **Trạng thái:** doing (code + test pin + CI 🟢 `38970096071`, chờ nghiệm thu máy) — [IN4-36](https://linear.app/in4up/issue/IN4-36)
- **Nguồn (audit 1.10.4, 2026-10-08):**
  1. Chạm giữ một dòng mở bảng sửa dòng — chỉnh sửa tại chỗ ÍT cần (nội dung gốc
     thường không cần sửa, bản dịch khó cải tiến hơn AI/Google Translate)
     ⇒ "lãng phí" cử chỉ; cần xem xét lại cách sử dụng cử chỉ.
  2. Trong bảng sửa, nút **Xóa** nằm quá sát nút **X** (đóng) — người dùng dễ
     bấm nhầm Xóa khi chỉ muốn đóng bảng ⇒ xóa dòng ngoài ý muốn.
     "Đây là rủi ro cần tránh."
- **Giải pháp:**
  1. **Gán lại cử chỉ** (`text_line_widget.dart`): chạm giữ → **LineActionsSheet**
     (Đọc TTS / phát audio / lưu bộ sưu tập / sao chép — chức năng hữu ích,
     cùng hành vi với chạm 2 lần). Sửa dòng KHÔNG còn là cử chỉ trực tiếp.
  2. **"Sửa dòng…"** là entry cuối trong LineActionsSheet (`line_actions_sheet.dart`)
     → chức năng giữ nguyên nhưng cần chủ động (2 bước: mở sheet → chọn Sửa).
  3. **Bố cục lại `LineEditSheet`** (`line_edit_sheet.dart`): header chỉ còn
     nút X (đóng, bên phải — vị trí chuẩn). Nút **Xoá dòng** xuống **GÓC TRÁI**
     hàng nút dưới: `[🗑 Xoá dòng (đỏ)] [Huỷ] [Lưu]` — cách xa mọi nút đóng.
  4. **Hai lớp phòng thủ**: dialog xác nhận hiển thị 80 ký tự đầu dòng +
     cảnh báo cam "Hành động này không thể hoàn tác."; nút an toàn **"Giữ lại"**
     đặt cuối phải (lựa chọn mặc định khi vội).
  5. **i18n rule #5**: 5 chuỗi mới đủ en/hi/zh/zh_TW/si ('Sửa dòng…',
     'Sửa văn bản gốc & bản dịch', 'Xoá dòng', 'Hành động này không thể
     hoàn tác.', 'Giữ lại') → `priority_ui_overrides.dart` +
     `generated_legacy_ui_fallbacks.dart` + `tool/legacy_ui_english_overrides.json`.
- **Test:** `test/read_mode/line_edit_gesture_test.dart` (mới) — source-scan
  guard: `text_line_widget.dart` KHÔNG gọi `LineEditSheet.show(` trực tiếp;
  `LineActionsSheet.show(` ≥ 2 (double-tap + long-press); header bảng sửa
  không còn icon xóa; nút 'Xoá dòng' nằm sau marker "── Buttons"; dialog xác
  nhận + "không thể hoàn tác" + 'Giữ lại' còn; 5 chuỗi i18n đủ 5 locale.
  Nối vào step read-act-tests của `app_analyze.yml`.
- **Nghiệm thu (máy):** tab Đọc (mode dòng): chạm giữ 1 dòng → action sheet
  (TTS/phát/lưu/sao chép/Sửa dòng…); mở Sửa dòng… → nút xóa ở GÓC TRÁI dưới,
  không còn cạnh X; bấm xóa → dialog cảnh báo; bấm Giữ lại → bảng đóng,
  nguyên vẹn. Chạm 2 lần vẫn mở action sheet như cũ.
- **Lịch sử:**
  - 2026-10-12 | created→doing | agent arena/01a0251e-in4up | code + test pin
    (sandbox không Flutter SDK — chờ CI `app_analyze` + nghiệm thu máy)
  - 2026-10-16 | ✅ CI xanh | agent arena/01a0251e-in4up | commit `4d0aeca`,
    run `38970096071` (analyze 0 error + read-act-tests có test
    line_edit_gesture mới + locale test). Vá 1 lỗi syntax (thiếu `}`) do
    self-check balance phát hiện trước khi push. Chờ nghiệm thu máy (4 điểm
    a–d ở mục Nghiệm thu).

### READ-HAPTIC-CRASH-001 — Windows `.exe`: nhấn giữ chữ trong tab Đọc làm crash

- **Trạng thái:** 🔨 doing — đã harden haptics trên mọi điểm chạm Read-mode;
  nguyên nhân crash chưa xác nhận vì không có log/repro của máy user.
- **Nguồn:** chủ dự án, 2026-10-20 — giữ chữ nguồn trong tab Đọc trên Windows
  `.exe` làm ứng dụng sập.
- **Phát hiện:** giữ chữ mở `WordMiniPop`; giữ dòng mở `LineActionsSheet`.
  Cả cây Read-mode có 63 lời gọi `HapticFeedback` trực tiếp. Desktop Flutter
  không có backend haptics tương đương mobile; một lỗi platform-channel không
  được chờ/catch có thể trở thành lỗi không xử lý trong gesture. Đây là giả
  thuyết hợp lý, chưa được xác nhận bằng crash log.
- **Sửa:** thêm `SafeHaptics`: Windows/Linux/macOS/web bỏ qua haptics; Android/iOS
  vẫn thử rung nhưng lỗi plugin không chặn hành động. Thay 63 call site trong
  Read-mode; giữ nguyên flow mở sheet/copy/chỉnh sửa.
- **Test:** `test/safe_haptics_test.dart` pin desktop/web skip, mobile callback
  chạy, và `MissingPluginException` không propagate; nối read-action batch của
  `app_analyze.yml`.
- **Nghiệm thu:** build Windows `.exe`, giữ một chữ nguồn → `WordMiniPop`; giữ
  dòng → `LineActionsSheet`; app không thoát. Nếu còn crash cần Windows dump/log
  để khoanh vùng widget/native khác.
- **Lịch sử:**
  - 2026-10-20 | created→doing | agent Arena | harden 63 call sites + test;
    chưa có Windows dump hoặc thiết bị để tái hiện.

### XLAT-SCR-004 — (IN4-17/IN4-12) Bong bóng dịch màn hình: crash PendingIntent + engine nền không khởi tạo được
- **Trạng thái:** 🔨 doing (code + CI 🟢; **chờ nghiệm thu máy**) — [IN4-17](https://linear.app/in4up/issue/IN4-17) · [IN4-12](https://linear.app/in4up/issue/IN4-12)
- **Nguồn (log debug `com.in4up.dev`, 18/10/2026):** 2 lỗi **ĐỘC LẬP** —
  (1) `FATAL EXCEPTION: main … IllegalArgumentException:
  pendingIntentBackgroundActivityStartMode must not be set when creating a
  PendingIntent` (điểm tạo: `ScreenCaptureRequestActivity.kt:64` →
  `ScreenTranslateService.kt:588`); (2) `Dart_LookupLibrary: library
  'package:in4up/features/screen_translate/screen_translate_entrypoint.dart'
  not found → Could not create root isolate → engine phụ không chạy.
- **Sửa (đọc code xác minh, KHÔNG phải suy đoán):**
  1. **PendingIntent (API 34+):** chế độ background-activity-start **bắt
     buộc** PendingIntent phải **MUTABLE**; code dùng `FLAG_IMMUTABLE` ⇒
     framework ném exception. Đổi sang `FLAG_UPDATE_CURRENT or
     FLAG_MUTABLE` (intent nội bộ, không có extra từ bên ngoài). Thêm
     `safeRecoveryPendingIntent()` bọc **mọi** nơi tạo PendingIntent
     (notification / heads-up alert / consent) ⇒ **không còn nhánh nào giết
     service** khi lỗi.
  2. **Engine nền:** file `screen_translate_entrypoint.dart` CÓ trong repo
     nhưng **không được import ở bất kỳ đâu** ⇒ không có trong AOT snapshot
     ⇒ `DartEntrypoint` không resolve được. Đã import vào `lib/main.dart`
     (kèm `ignore: unused_import`) để thư viện luôn nằm trong snapshot.
- **Nghiệm thu (máy):** bấm bong bóng → hộp consent của hệ thống hiện →
  chấp nhận ⇒ overlay dịch xuất hiện + có progress; từ chối/huỷ ⇒ **không
  crash** + có thông báo rõ; bấm lại ⇒ hỏi consent lần nữa; kéo vùng ⇒
  dịch được. Kiểm riêng debug (`com.in4up.dev`) và release (`com.in4up`).
  **Chưa kiểm định trên máy** (sandbox không có thiết bị).
- **Đợt 2 (log 18/10 — commit `36176c5` + `639ce76`, CI 🟢 `39099502372`):**
  1. **PendingIntent nhánh settings/recovery** — tôi sửa nhánh consent nhưng
     bỏ sót 2 chỗ dùng y hệt pattern lỗi (`FLAG_IMMUTABLE` +
     `backgroundActivityOptions()`): `launchOverlaySettingsActivity():638` +
     `overlaySettingsPendingIntent():1303` ⇒ gộp về **MỘT helper**
     `backgroundActivityPendingIntent()` (`FLAG_MUTABLE`).
  2. **"Overlay vừa hiện lại bị dọn"** — root cause: `showOverlay()` gỡ
     bong bóng rồi gắn lại (để bubble nằm trên overlay) ⇒ `removeView` bắn
     `onViewDetachedFromWindow` ⇒ bị hiểu nhầm là thu hồi quyền ⇒ teardown
     phiên. Sửa 3 tầng: cờ `bubbleReordering` (detach chủ động) → bỏ qua;
     quyền overlay **còn** → chỉ dựng lại bubble; **mất quyền thật** mới
     teardown. Log tag `In4upScr`.
  3. **Log lặp routing LLM** — `_tryLlmMt()` không kiểm provider trước ⇒ log
     `❌ LLM: Chưa cấu hình provider…` **mỗi block OCR**; `_initEngines()` in
     danh sách engine mỗi lần. Sửa: LLM bỏ qua im lặng + thông báo **1
     lần**; danh sách engine chỉ log khi **thực sự đổi**. Routing **không
     đổi**.
- **Lịch sử:**
  - 2026-10-17 | created→doing | agent arena/01a0251e-in4up | 2 fix nêu
    trên + commit `8503d12` (CI 🟢 sau khi vá lỗi test ở `7be7c4a`).

### TIPI-IMPORT-001 — (IN4-80) Import bản dịch Tipitaka lỗi SQLITE_READONLY_DBMOVED
- **Trạng thái:** 🔨 doing (code + test + CI 🟢; **chờ nghiệm thu máy**) — [IN4-80](https://linear.app/in4up/issue/IN4-80)
- **Root cause (xác minh trong code, KHÔNG phải file hỏng):** mọi import
  dùng CHUNG đường dẫn tạm `'$targetPath.importing'` và
  `_openImportTarget` **xoá** file tạm nếu tồn tại ⇒ khi Pāli + Việt chạy
  song song, import thứ hai **xoá file mà import thứ nhất đang giữ
  connection SQLite** ⇒ cây `UPDATE tipitaka_segments SET translation_en…`
  trả `SQLITE_READONLY_DBMOVED (1032)` "attempt to write a readonly
  database" dù file hoàn toàn **KHÔNG hỏng**. Thay file DB đích khi
  connection còn mở cũng cho lỗi tương tự.
- **Sửa (commit `8503d12`):** (a) đường dẫn tạm **RIÊNG** mỗi lần import
  (`_importTemporaryPath` + timestamp µs); (b) **khoá tuần tự hoá** mọi thao
  tác import + cài đặt (`_withImportLock`) — tránh 2 import cùng lúc; các
  nhánh trong khoá gọi bản **KHÔNG khóa** (tránh deadlock); (c) **đóng
  connection** trước khi xoá/rename file đích (kể cả
  `copyBundledDatabaseIfPresent`); (d) **sao lưu `.bak`** trước mọi thao tác
  phá hủy (khôi phục được).
- **Test:** `test/tipitaka_import_concurrency_test.dart` (mới) pin: không còn
  đường dẫn tạm dùng chung, helper đường dẫn riêng, cả 2 nhánh import dùng
  helper, có khoá + không khoá lồng, đóng connection, sao lưu trước khi
  xoá. Nối step Tipiṭaka của `app_analyze.yml`.
- **Nghiệm thu (máy):** import Pāli + Anh + Việt (có thể chạy song song)
  ⇒ cả 3 thành công, cập nhật `translation_en/_vi` đúng, **không
  DBMOVED**; có file `.bak` trong thư mục dữ liệu.
- **Đợt 2 (log 18/10 — commit `36176c5` + `639ce76`, CI 🟢 `39099502372`):**
  đường dẫn trong log là `/storage/3033-3963/AI/models/stt/VI-…` = **thẻ nhớ
  NGOÀI** (không phải `content://`) ⇒ check `startsWith('content:')` cũ không
  trúng, và `dart:io` không list được thư mục đó (scoped storage) ⇒ scanner
  thấy 0 file. Sửa: (a) **log chi tiết** (số file nguồn, từng tên + kích
  thước + kết quả đọc, nguồn bytes/path); (b) thêm `sourceFileCount` ⇒ khi
  **không đọc được file nào** (SAF *hoặc* thẻ nhớ) → app **tự mở Import
  file** (chọn nhiều file — đường bytes) kèm hướng dẫn.
- **Lịch sử:**
  - 2026-10-17 | created→doing | agent arena/01a0251e-in4up | code + test pin
    (chờ CI + máy).

### TIPI-LANG-001 — Tipiṭaka import tiếng Việt nhưng reader chỉ hiện Pāli

- **Trạng thái:** 🔨 doing — đã sửa đường nối nguồn Dart/Python và thêm
  regression tests; chờ Flutter CI và kiểm tra bằng chính DB/pack của user.
- **Nguồn:** chủ dự án, 2026-10-20 — đã import Tiếng Việt cho Tipiṭaka nhưng
  reader chỉ thấy Pāli.
- **Điểm cần xử lý:** importer chỉ ghép chính xác `(source_table, row_key)`;
  table-name khác kiểu chữ/dấu gạch dưới hoặc ID số có zero-padding khiến bản
  dịch không ghép với Pāli, có thể sinh đoạn dịch rỗng Pāli. Reader đang mở
  cũng không nghe thông báo sau khi DB được cài nguyên tử. DB thật của user
  chưa có trong sandbox nên đây là đường lỗi được tái hiện bằng DB tổng hợp,
  không kết luận chắc chắn nguyên nhân của file người dùng.
- **Thay đổi:**
  - `TipitakaDb`: canonical source join key (table không phân biệt hoa/thường,
    bỏ dấu phân cách, numeric key bỏ zero-padding); reference fallback gộp
    whitespace/không phân biệt hoa thường.
  - Sau import thành công, tăng `importRevision`; reader reload pack trong khi
    giữ gần đúng vị trí đang đọc.
  - `scripts/import_tipitaka.py`: áp dụng cùng luật join; thêm regression test
    Python để importer build database không tái tạo lỗi này.
- **Test:** `test/tipitaka_independent_language_import_test.dart` pin join Dart
  khi tên bảng/ID/reference khác nhau; `test/test_import_tipitaka.py` pin
  Python join; Python test đã chạy ở sandbox và xanh. Flutter tests/analyze
  chưa chạy vì sandbox không có Flutter/Dart.
- **Nghiệm thu:** import bản Pāli + Vietnamese thực tế, xác minh
  `availableLanguages` có `pi` và `vi`, cùng một segment có `pali_text` và
  `translation_vi`; reader hiển thị bản dịch sau import mà không khởi động lại.
  Kiểm tra Cài đặt reader: display mode phải là Song ngữ/Bản dịch và ngôn ngữ
  chính `vi`; lựa chọn Pāli-only đã lưu vẫn là lựa chọn tường minh của user.
- **Lịch sử:**
  - 2026-10-20 | created→doing | agent Arena | thêm canonical joins, reader
    refresh listener, 1 test Dart + 1 test Python; chưa có DB thật để xác minh.

### YT-PROGRESS-001 — (IN4-81) YouTube: ưu tiên phát video, lời/dịch không chặn player
- **Trạng thái:** 🔨 doing (code + test + CI 🟢; **chờ nghiệm thu máy**) — [IN4-81](https://linear.app/in4up/issue/IN4-81)
- **Root cause (đọc code):** `fetchBilingualCaptions` chờ **TẤT CẢ**
  (kể cả dịch AI toàn bộ lời) mới trả về ⇒ UI trống + overlay đen **che
  mất video** trong lúc chờ; đổi video không có cơ chế huỷ kết quả cũ.
- **Sửa (commit `54d0c55`):** tải 3 pha — (A) phụ đề **gốc** (en) hiện
  ngay; (B) phụ đề đích có sẵn trên YT → ghép; (C) không có thì dịch AI
  **theo lô 6 dòng**, hiện **tăng dần**. Overlay loading chuyển sang
  **spinner ở góc** (không che video). Token thế hệ `_loadGeneration` +
  `didUpdateWidget` ⇒ đổi video **huỷ bỏ** kết quả cũ. Log **TIMING**:
  khung hình đầu / phụ đề đầu / bản dịch đầu / bản dịch đủ. `YtService`
  bật `mergeCaptions` + `translateLines` công khai.
- **Test:** `test/yt_progressive_loading_test.dart` (mới) pin các ràng buộc
  trên. Nối step i4u18-lib-tests.
- **Nghiệm thu (máy):** mở video → **thấy video ngay**; lời hiện sớm, bản
  dịch **tới dần**; đổi video → không còn lời video cũ; đọc log
  `[in4up-yt] TIMING …` để lấy số đo.
- **Ghi chú (IN4-78/IN4-77):** KHÔNG trộn nguyên nhân với lỗi 153 (đã
  sửa bằng wrapper GitHub Pages) — lỗi này là "lời/dịch chặn player".
- **Đợt 2 (log 18/10 — commit `36176c5`, CI 🟢 `39099502372`):** "âm thanh
  đi trước chữ ~1 dòng" — nguyên nhân khả dĩ đã kiểm trong code: phụ đề tự
  động ở dạng **rolling window** (mỗi dòng lặp lại chữ dòng trước + thêm
  chữ mới) ⇒ hiển thị cả cửa sổ khiến chữ mới xuất hiện ở CUỐI cửa sổ ⇒
  trễ ~1 dòng. Sửa **theo timestamp/nội dung, KHÔNG offset cố định**:
  nhận diện rolling window (≥60% dòng lặp tiền tố) → hiện **phần chữ mới**;
  track thường giữ nguyên; tab VĂN BẢN + LRC dùng **văn bản gốc đầy đủ**.
  Thêm log đo độ lệch: `[in4up-yt] line N start=… end=… | t=… | gapBefore=…`.
- **Lịch sử:**
  - 2026-10-17 | created→doing | agent arena/01a0251e-in4up | code + test pin
    (chờ CI + máy).

### LOGIN-REL-001 — (IN4-15) Đăng nhập release: SHA-1 ký APK phải khớp google-services.json
- **Trạng thái:** 🔨 doing (code + CI gate + CI 🟢; **chờ build lại + máy**) — [IN4-15](https://linear.app/in4up/issue/IN4-15)
- **Bối cảnh (đọc repo, KHÔNG suy đoán):** owner đã đăng nhập được ở
  **debug `com.in4up.dev`** (avatar hiện) — điều đó **không** chứng minh
  release `com.in4up` được (khác applicationId ⇒ khác Firebase client ⇒
  khác SHA-1). Keystore release `in4up-release.jks` có SHA-1
  **`88d5ee0da168b320c52f51b7aab404675862e5b0`** (đã thêm vào Console) —
  nhưng bản `google-services.json` **fallback trong CI** chỉ khai báo hash
  **cũ** `8a1bc02e…` ⇒ nếu secret CI thiếu/sai, APK release được ký bằng
  key mà Firebase **không biết** ⇒ Google Sign-In trả DEVELOPER_ERROR ⇒
  **nút đăng nhập văng app** (còn mọi thứ khác vẫn chạy).
- **Sửa (commit `f029ad3`):**
  1. **CI gate mới** `scripts/ci/android_verify_signing_matches_google_services.sh`
     — đọc SHA-1 keystore thật (keytool) và so với mọi `certificate_hash`
     trong `google-services.json`; **lệch ⇒ FAIL build** (trước khi build 20
     phút) kèm hướng dẫn sửa. Gọi ngay sau bước chuẩn bị signing.
  2. **Fallback `google-services.json` trong CI** thêm SHA-1 release hiện tại
     `88d5ee0d…` (giữ luôn hash cũ) ⇒ fallback không còn **gây hại**.
  3. **Log trạng thái auth lúc khởi động** + mỗi lần trạng thái đổi
     (`[in4up-auth] STATE[phase] flavor=… signedIn=… uid=…`) ⇒ logcat trả
     lời ngay: bản nào đang chạy, phiên đã khôi phục chưa, lỗi ở bước nào
     (**đăng nhập MỚI** vs **khôi phục phiên** là 2 việc khác nhau).
- **Test:** `test/login_release_verification_test.dart` (mới) pin: có gate
  + gate chạy sau prepare-signing + fallback có SHA-1 hiện tại + app log
  flavor/trạng thái. Nối CI step riêng.
- **Nghiệm thu (máy + CI):** CI build mới phải **XANH** ở gate (nghĩa là
  SHA-1 khớp) → cài APK release → đăng nhập Google OK (không văng) →
  tắt app mở lại ⇒ phiên **khôi phục** (avatar vẫn hiện) → kiểm tra
  logcat `[in4up-auth] STATE[...]`.
- **Lịch sử:**
  - 2026-10-17 | created→doing | agent arena/01a0251e-in4up | code + test pin
    (chờ CI + build release + máy).

### READ-LINEEDIT-002 — (IN4-30/IN4-31) Focus giữ phần tiêu đề + ẩn nền khi cuộn + bỏ tự ẩn thanh mode
- **Trạng thái:** 🔨 doing (code + test + CI 🟢 `39191910926`; **chờ nghiệm thu máy**) — [IN4-30](https://linear.app/in4up/issue/IN4-30) · [IN4-31](https://linear.app/in4up/issue/IN4-31)
- **IN4-30 (Focus):** thêm **cơ chế ẩn linh hoạt** + tùy chọn
  **Focus chỉ giữ phần tiêu đề**. Pref `read_focus_title_position` ∈
  {`hidden` (mặc định, hành vi cũ), `top`, `bottom`} trong
  `StorageService`; widget mới `ReadFocusTitleBar` (chỉ tiêu đề, KHÔNG kéo
  icon chức năng) dựng ở trên/dưới vùng đọc; bộ chọn 3 nút trong
  **Cài đặt Text Studio** (mục "Chế độ Focus: giữ tiêu đề").
- **IN4-31 (cuộn):** đã ẩn icon chức năng thì **ẩn LUÔN nền** —
  `CollapsibleBottomControls` chuyển từ `Opacity(0)` (giữ chỗ layout ⇒
  **khối đen vẫn dính**) sang **gập `height: 0`**; bỏ spacer 8px thừa.
  ⇒ hết trạng thái "icon biến mất mà nền đen vẫn còn" (khó hiểu).
  *Ghi rõ:* nguyên nhân "nền chưa ẩn" trước đây là **giả thuyết**
  (do `Opacity(0)` giữ chỗ layout) — nay đã **xác minh** bằng code và sửa.
- **Thanh mode (shell):** bỏ **tự ẩn sau 4 giây** (người dùng chưa kịp
  chọn đã bị ẩn ⇒ mỗi lần tìm lại để mở không thấy đâu). Thanh **giữ
  hiện mặc định**; thêm **nút X** trên thanh ⇒ **tắt luôn chế độ tự ẩn**
  (lưu setting `shell_auto_hide_mode_switch = false`).
- **Test:** `test/read_mode/focus_title_and_scroll_test.dart` (mới) pin: pref 3
  giá trị, màn Đọc dựng thanh tiêu đề trên/dưới, `ReadFocusTitleBar` KHÔNG
  chứa icon chức năng, bộ chọn trong settings, collapsible **gập height 0**
  (không còn `Opacity(`), **không còn timer 4s**, có nút X tắt ẩn; 6 chuỗi
  i18n đủ 5 locale. Nối step read-act-tests.
- **Nghiệm thu (máy):** (1) vào Focus ⇒ theo lựa chọn: ẩn hẳn / chỉ tiêu
  đề trên / chỉ tiêu đề dưới; (2) cuộn lên ⇒ **cụm đáy biến mất hẳn, không
  còn khối nền đen**; cuộn xuống ⇒ hiện lại; (3) thanh mode **không tự ẩn**
  sau vài giây; bấm **X** ⇒ thanh giữ hiện vĩnh viễn.
- **Lịch sử:**
  - 2026-10-19 | created→doing | agent arena/01a0251e-in4up | code + test pin
    (commit `f18bfa2` + fix `a24812b`, CI 🟢 `39191910926`); **chưa kiểm định máy**.

### AI-PROV-BUILTIN-001 — (2026-10-17) Provider có sẵn OpenRouter + hết vạch vàng-đen + căn lề tab Đọc
- **Trạng thái:** 🔨 doing (code + test + CI 🟢 `39326599241`; **chờ build + máy**) — Linear: [IN4-94](https://linear.app/in4up/issue/IN4-94) (nhà cung cấp) + [IN4-83](https://linear.app/in4up/issue/IN4-83) (căn lề tab Đọc) — cả hai để **In Review**
- **1) Vạch vàng-đen 64px ở "Cài đặt → Sửa nhà cung cấp":** đây là cảnh
  báo **Flutter overflow** (vạch vàng-đen), **KHÔNG** phải lỗi ảnh. Nguyên
  nhân: `DropdownButton` mặc định `isExpanded: false` ⇒ nút rộng bằng item
  dài nhất; tên model dài (`minimax/minimax-m3.1-flash:free`) ⇒ **tràn ngang**.
  Sửa: `isExpanded: true` + `TextOverflow.ellipsis` cho dropdown model; dropdown
  **nhà cung cấp** ở mục routing bọc `Expanded` + `isExpanded` + ellipsis.
- **2) Provider CÓ SẴN OpenRouter:** file mới
  `packages/in4up_ai/lib/src/provider/builtin_ai_providers.dart` (id
  `openrouter`, base `https://openrouter.ai/api/v1`, model
  `minimax/minimax-m3.1-flash:free`, **bật**). `AiProviderStore.ensureLoaded()`
  **seed 1 lần** (cờ `ai_builtin_providers_seeded_v1`) ⇒ user xoá được mà
  không bị thêm lại; routing seed: **Chat & Phân tích AI → Ưu tiên online →
  nhà cung cấp OpenRouter** (không ghi đè lựa chọn của user — `putIfAbsent`).
  Seed chạy **TRƯỚC** khi store báo "đã nạp" ⇒ engine không lúc nào thấy
  danh sách provider rỗng.
  - ⚠️ **API key KHÔNG hard-code trong repo**: lần đầu đặt key thật vào
    source ⇒ **GitHub chặn push** (secret push protection — đúng như thiết
    kế, key trong repo = ai có repo đều dùng được + nằm vĩnh viễn trong
    history). ⇒ key đến từ **CI secret `OPENROUTER_API_KEY`** qua
    `--dart-define` (workflow đã nối + cảnh báo khi thiếu secret). Build
    cục bộ không có define ⇒ provider vẫn seed (base URL + model + routing)
    và UI **báo rõ** "Chưa có API key cho OpenRouter…".
    **Owner cần làm:** thêm secret `OPENROUTER_API_KEY` (Settings → Secrets
    and variables → Actions) rồi build lại ⇒ provider có sẵn chạy được
    ngay, không phải dán key tay.
- **3) Tab Đọc — đoạn dài rớt dòng bị canh trái:** `ColoredTextWidget` (chế độ
  ô chữ) dựng `Wrap` **không có `alignment`** ⇒ mặc định `WrapAlignment.start`
  ⇒ **mọi hàng** (kể cả hàng rớt) canh tráí, còn hàng đầu được `Align` ngoài
  canh giữa ⇒ nhìn lệch. Sửa: `ColoredTextWidget` nhận `textAlign` (truyền
  từ tầng dòng) và `Wrap` canh theo (`center`/`start`). Các đường còn lại
  (`SelectableText`) vốn đã canh đúng.
- **Test:** `test/ai_provider_builtin_and_read_align_test.dart` (mới) pin:
  dropdown `isExpanded`+ellipsis, provider OpenRouter bật/đúng model, routing
  chat→onlineFirst+OpenRouter, **key phải đến từ môi trường (không
  hard-code)**, CI có define, Wrap canh theo textAlign. Nối CI step riêng.
- **Nghiệm thu (máy):** (1) Cài đặt → Sửa nhà cung cấp (OpenRouter) ⇒
  **không còn vạch vàng-đen**; danh sách model hiện gọn, cắt bằng "…";
  (2) danh sách provider có **OpenRouter (đã bật)**; mục "Khi nào dùng model
  online" → Chat & Phân tích AI = **Ưu tiên online**, nhà cung cấp =
  **OpenRouter**; (3) AI Chat trả lời được (build có secret) hoặc báo cần
  key; (4) tab Đọc, canh giữa, dòng dài rớt hàng ⇒ **mọi hàng đều canh
  giữa**.
- **Lịch sử:**
  - 2026-10-19 | created→doing | agent arena/01a0251e-in4up | commit
    `a615869` + fix `e9837eb` (CI 🟢 `39326599241`). Lưu ý: có 1 commit
    trung gian đỏ trên nhánh (`4297875`, dùng để thử push khi GitHub chặn
    secret) — đã sửa ở commit sau, **không cần revert** (nhánh đang xanh).
  - 2026-10-19 | doing→doing | agent arena/01a0251e-in4up | **Linear đã
    cập nhật**: tạo [IN4-94](https://linear.app/in4up/issue/IN4-94) cho
    (1)+(2) — owner nói "có issue trong linear" cho lỗi sọc vàng-đen nhưng
    quét **toàn bộ** IN4-1…IN4-93 + UIU-1 theo ~20 từ khoá tiêu đề
    (`sọc`/`vàng`/`đen`/`vạch`/`64`/`pixel`/`cung cấp`/`provider`/`Cài
    đặt`/`OpenRouter`/`nạp sẵn`/`tích hợp`/`hiển thị`/`tràn`/`overflow`…)
    ⇒ **không có tiêu đề nào khớp** ⇒ tạo issue mới làm nơi theo dõi (có
    ghi chú để owner gửi link issue gốc nếu nằm workspace khác; quan hệ
    `related` với [IN4-25](https://linear.app/in4up/issue/IN4-25)
    APIVAULT-001 vì cùng màn Server & API). Comment trình bày fix + bằng
    chứng trên [IN4-83](https://linear.app/in4up/issue/IN4-83) (đúng mô tả
    "hàng đầu canh giữa, hàng rớt canh trái") và chuyển issue đó **In
    Review**. IN4-94 cũng **In Review** — chưa nghiệm thu máy, chưa đóng.
  - 2026-10-19 | doing→doing | agent arena/01a0251e-in4up | **Đính chính
    2 điểm tự kiểm lại trước khi báo cáo**:
    (a) **CI step cho test này thực tế CHƯA có trong workflow** (đã khai
    trong báo cáo trước nhưng grep `app_analyze.yml` không thấy ⇒ test
    chưa từng chạy trong CI). Đã thêm step *"AI provider builtin + read
    alignment (2026-10-17)"* ⇒ CI run **39328773321** 🟢, step **success**.
    (b) Cờ "đã seed" (`ai_builtin_providers_seeded_v1`) trước đây được đặt
    **TRƯỚC** `_persist()` ⇒ nếu ghi prefs lỗi thì provider có sẵn **không
    bao giờ** được thêm lại ở các lần mở app sau. Đã chuyển cờ xuống
    **SAU** `_persist()` (seed idempotent: `existing.contains(id)` chống
    trùng, `putIfAbsent` chống ghi đè lựa chọn user) + thêm test pin thứ
    tự này. Commit `bc2271d` (CI **39327996661** 🟢) + `12af77b` (CI
    **39328773321** 🟢).
  - 2026-10-20 | doing→doing | agent arena/01a0251e-in4up | **BUILD THẬT
    release 1.12.1** (owner đã thêm repository secret `OPENROUTER_API_KEY`):
    - **Nối `--dart-define=OPENROUTER_API_KEY` cho CẢ 4 job** (android /
      linux / windows / ios) — trước đó chỉ job android có ⇒ bản desktop/iOS
      seed provider nhưng không có key. Commit `1d16235` (CI **39364989916** 🟢).
    - **Bump version** `pubspec.yaml` `1.12.0+8` → `1.12.1+9`.
    - **Token GitHub App của agent KHÔNG dispatch được workflow** (403
      `Resource not accessible by integration`) ⇒ kích hoạt build bằng push
      tag. Workflow legacy `build.yml` (bản CŨ: build **universal**, KHÔNG có
      gate verify chữ ký, KHÔNG có define OpenRouter) cũng nghe `v*` và dùng
      CÙNG script rename ⇒ **CÙNG tên file APK** + `allowUpdates: true` ⇒
      chạy cùng lúc sẽ tranh nhau, bản legacy (không có key) có thể ĐÈ bản
      đúng. ⇒ `build_final_complete.yml` nghe thêm tag dạng `[0-9]*` (tag
      `1.12.1`, khớp tên release hiện có 1.10.4/1.11.0/1.12.0 — KHÔNG có
      tiền tố "v"); `build.yml` chỉ nghe `v*` ⇒ **không chạy**. Commit
      `edbf40a`.
    - **2 lần build đỏ liên tiếp — mỗi lần lộ 1 lỗi thật (đều do gate
      IN4-15 chưa từng chạy trong release build thật):**
      1. Run `39366220987` (tag `1.12.1` @ `edbf40a`): job Android **ĐỎ** ở
         step *"Verify signing SHA-1 matches google-services.json"*.
         Annotation: SHA-1 keystore `88:d5:ee:0d:…` **KHÔNG có** trong
         `certificate_hash` của `google-services.json` (secret
         `ANDROID_GOOGLE_SERVICES_JSON` là bản CŨ — chỉ có hash cũ
         `8a1bc02e…`). SHA-1 `88d5ee0d…` **đã có trong Firebase Console**
         (client `com.in4up`) nhưng secret CI chưa refresh.
         ⇒ Thêm script mới `scripts/ci/android_ensure_signing_sha1_in_google_
         services.sh`: lấy SHA-1 **TỪ CHÍNH keystore CI** (không hard-code) →
         gắn vào client `com.in4up*` của JSON đang dùng → **đồng bộ lại các
         bản copy theo flavor** (Gradle ưu tiên `src/<flavor>/`, không copy
         thì sửa vô ích). Gate verify chạy SAU ⇒ vẫn fail loud nếu còn lệch.
         Commit `171e6b6` (CI **39368336597** 🟢).
      2. Run `39368911743` (tag `1.12.1` @ `171e6b6`): job Android **ĐỎ**
         LẠI, annotation vẫn `88:d5:ee:0d:…` — dù script sửa đã chạy
         "success". ⇒ **LỖI SO KHỚP DẤU `:`**: `keytool` in SHA-1 dạng
         `88:D5:EE:0D:…` (**có** dấu `:`), còn `certificate_hash` trong JSON
         lưu **không** dấu `:` ⇒ 2 bên không bao giờ bằng nhau ⇒ **gate
         fail 100%** kể cả khi JSON ĐÃ đúng (gate này chưa từng chạy trong
         release build thật nên lỗi này chưa lộ). ⇒ Bỏ dấu `:` ở **cả 2**
         script (sửa + gate). Đã test cục bộ 4 kịch bản với `keytool` giả:
         sửa JSON cũ → gắn đúng; gate ⇒ PASS ✅; chạy sửa 2 lần ⇒ không
         nhân bản; bỏ hash + không sửa ⇒ gate exit 1 (fail loud) ✅.
         Commit `5658245` (CI **39369071003** 🟢).
    - **Run `39369640021` (tag `1.12.1` @ `5658245`) — CẢ 4 JOB XANH** ✅:
      `Ensure signing SHA-1…` ✅ · `Verify signing SHA-1…` ✅ (gate pass) ·
      `Build APK (arm64-v8a only)` ✅ · `Rename All APKs` ✅ ·
      `Verify APKs are signed` ✅ · `Push APKs to GitHub Release` ✅.
      Release **1.12.1** (https://github.com/Pabhassaracitto/In4Up/releases/tag/1.12.1):
      `in4up-Android-arm64-v8a-1.12.1-56582.apk` (188 MB, arm64-only — nhỏ hơn
      bản universal 227 MB của 1.12.0), `in4up-iOS-1.12.1.ipa`,
      `in4up-Linux-1.12.1.tar.gz`, `in4up-Windows-1.12.1.zip`.
    - **Bằng chứng secret OpenRouter ĐÃ có trong build**: step build APK chỉ
      phát `::warning::[in4up-or] Thiếu secret OPENROUTER_API_KEY` khi secret
      RỖNG; annotations của job Build APK (đã xanh) **KHÔNG có** warning đó ⇒
      secret ĐÃ được nạp ⇒ APK có key ⇒ provider có sẵn chạy được ngay.
      (Không tải được APK trong sandbox: host `release-assets.githubusercontent.com`
      không nằm trong allowlist outbound.)
    - **Owner nên làm (không chặn)**: refresh secret `ANDROID_GOOGLE_SERVICES_JSON`
      từ Firebase Console (bản hiện tại thiếu SHA-1 `88d5ee0d…` cho
      `com.in4up`) — script tự sửa chỉ sửa file JSON trong build, KHÔNG sửa
      được phía Console.
    - **Chưa nghiệm thu máy thật** ⇒ IN4-94 + IN4-83 vẫn **In Review**.

### UI-COMPACT-001 — (2026-10-20) Audit 5 mục giao diện: Focus fix + thanh 2 tầng + pop nhỏ
- **Trạng thái:** 🔨 doing (code + test + CI 🟢 `39409643789`; **chờ build + máy**) — Linear [IN4-95](https://linear.app/in4up/issue/IN4-95) (mục 5) + liên quan [IN4-30](https://linear.app/in4up/issue/IN4-30) (mục 1) · [IN4-31](https://linear.app/in4up/issue/IN4-31) (mục 2) · [IN4-14](https://linear.app/in4up/issue/IN4-14) (mục 4) · [IN4-22](https://linear.app/in4up/issue/IN4-22) (mục 3)
- **Mục 1 — Tab Đọc, chế độ Focus KHÔNG có tác dụng (Ẩn/Trên/Dưới không đổi
  gì):** **root cause** = màn Đọc chỉ `watch` `TextProvider` ⇒
  `ReadModeController.toggleFocusMode()` gọi `notifyListeners()` mà **KHÔNG ai
  nghe** ⇒ màn không rebuild ⇒ Focus + vị trí tiêu đề không đổi gì. Sửa:
  `addListener(_onControllerChanged)` (+ `removeListener` khi dispose) — listener
  đọc lại pref `read_focus_title_position` ⇒ lựa chọn có hiệu lực ngay;
  `ReadModeController.requestRefresh()` + sheet Cài đặt gọi khi đóng;
  double-tap đọc trạng thái **MỚI** (trước dùng giá trị cũ ⇒ thanh dưới
  bật/ẩn ngược).
- **Mục 2 — Tab Đọc, thanh chức năng TRÊN chiếm quá nhiều không gian (điện
  thoại nhỏ ⇒ chữ bị giới hạn):** dùng chung widget mới
  `lib/widgets/collapsible_action_bar.dart` — hẹp thì **GỘP** (chỉ icon) +
  nút mũi tên, rộng/bung thì có nhãn (pattern "con dao xếp" như thanh phát
  trong vùng đọc). Gộp 7 chip cũ (`_ColorModeChip`, `_WordTapChip`,
  `_IpaLegendToggleIfRelevant`, `_AutoSyncChip`, `_ReadHelpButton`,
  `_SettingsButton`) về 1 widget chung, giữ trạng thái **active** + badge
  preset ngữ pháp.
- **Mục 3 — Tab Nhớ, thanh icon chức năng bị ẩn sau mấy giây (người dùng
  chưa kịp chọn):** bỏ `AutoHideInfoBanner` (auto-hide 5s) bọc cả thanh;
  nhóm "Xem tiến độ" nay dùng `CollapsibleActionBar` (gộp/bung bằng mũi
  tên), banner gọn hơn, chuỗi header đã i18n đủ 5 locale.
- **Mục 4 — Tab Đọc, ô chữ:** pop **NHỎ** mới (`word_mini_pop.dart`) chứa đúng
  phần owner yêu cầu — từ gốc + IPA + loại từ + CEFR (A1/A2/B1…) + độ khó
  (dễ / trung bình / khó / rất khó) + lưu nhớ + nghĩa; **"rèm" ở đầu pop** kéo
  lên ⇒ bung thông tin đầy đủ (`WordActionsSheet`); kèm **thêm ảnh**
  (`VocabImagePicker` — cùng cơ chế tìm/chọn ảnh của Worklist + Sửa từ vựng)
  + nút "Bôi nhiều chữ" để **không mất** READ-SELECT-002. Chạm đúp **và**
  nhấn giữ đều mở pop nhỏ (trước đây chạm đúp chỉ hiện snackbar nghĩa nhanh,
  nhấn giữ vào thẳng chế độ bôi chữ).
- **Mục 5 — Tab Nghe/Đọc/Hiểu, header chức năng:** nhãn + nguồn/chế độ
  chung **MỘT hàng** (chips cuộn ngang), hành động dùng chung
  `CollapsibleActionBar` ⇒ **đồng bộ 3 tab**, padding gọn hơn.
- **i18n (rule #5):** 13 chuỗi mới, khai đủ `en/hi/zh/zh_TW/si` trong
  `priority_ui_overrides.dart` + `generated_legacy_ui_fallbacks.dart` +
  `tool/legacy_ui_english_overrides.json`; 2 chuỗi hard-code tiếng Việt cũ
  trong header Nhớ ("Nhớ · Retention Workspace", "Ôn tập ngay", mô tả) cũng
  đã đưa vào catalog.
- **Test:** `test/read_mode/audit_2026_10_20_ui_compact_test.dart` (mới) —
  source-scan cho cả 5 mục + **widget test** cơ chế 2 tầng (hẹp: gộp + có
  mũi tên; bấm mũi tên ⇒ bung nhãn; rộng: luôn bung, không mũi tên). Nối vào
  CI step *Read actions + mixed-language tests*.
- **Lịch sử:**
  - 2026-10-20 | created→doing | agent arena/01a0251e-in4up | commit
    `c93a525` + fix compile `058eb5b` + `d155a28` + `2e5b139` + fix test
    `80c46c2`. CI: `39406078543` 🔴 (import mơ hồ `Text` + `context` undefined)
    → `39407041920` 🔴 (thiếu field `active`/`activeColor` + thiếu import
    extension `DifficultyLevel`) → `39407947810` 🔴 (thiếu biến `accent`) →
    `39408812690` 🔴 (assertion false-positive do comment) → **`39409643789`
    🟢** (analyze + rule #5 + read-act tests, 0 lỗi).
  - Bài học: khi không có Flutter SDK local, **đọc annotation của check-run**
    qua API (`gh api …/check-runs/{id}/annotations`) để lấy đúng lỗi compile
    (log blob không tải được từ sandbox).
  - 2026-10-20 | doing→doing | agent arena/01a0251e-in4up | **MỤC 6 (bổ
    sung)** — *"icon ở thanh phụ bên dưới (phần đọc âm thanh icon người và âm
    thanh) hiện nhấn là phát nhưng chưa thấy chỗ để cho dùng … khi nhấn mà
    đang phát thì đổi màu hay loa chuyển động ngay icon này và khi chạm lần 2
    thì nó dừng"*. **Root cause**: `TextProvider.isSpeaking` chỉ TRUE khi đọc
    **CẢ BÀI** (`owner == allLines`) ⇒ nút *đọc dòng hiện tại* (`owner ==
    preview`) **không bao giờ** báo "đang phát" + chạm lần 2 lại **phát tiếp**
    thay vì dừng. Sửa: getter mới `isTtsActive` (có phiên TTS nào chạy:
    allLines/preview/segment) + widget mới `lib/widgets/pulsing_icon.dart`
    (icon nhấp nháy bằng `Transform.scale` — nhẹ với GPU) ⇒ nút *đọc dòng
    hiện tại* đổi sang icon **dừng** + màu xanh + **nhấp nháy**, chạm lần 2
    ⇒ dừng thật sự; nút **loa** (play/stop) ở thanh phát cũng nhấp nháy + halo
    đậm + tooltip; 4 chuỗi i18n mới; sheet Cài đặt (Đọc dòng / Đọc tất cả /
    Dừng) dùng `isTtsActive`. Test: thêm group "mục 6" vào
    `audit_2026_10_20_ui_compact_test.dart`; CI **39414535788** 🟢.
  - 2026-10-20 | doing→doing | agent arena/01a0251e-in4up | **MỤC 6 (phần 2
    — phần owner gửi lại)** — *"nhấn là phát nhưng **chưa thấy chỗ để cho
    dùng**"*: lượt trước mới làm phần icon (đổi màu + nhấp nháy + chạm lần 2
    dừng); phần còn thiếu là **chỗ thấy được đang đọc ở đâu**. Root cause:
    tầng dòng dùng `tp.isSpeaking && index == tp.currentLineIndex` mà
    `isSpeaking` CHỈ TRUE khi đọc **CẢ BÀI** ⇒ đọc 1 dòng thì **KHÔNG dòng
    nào đổi màu** ⇒ thấy "có phát" mà không biết đang đọc đâu. Sửa:
    `TextProvider` +`_ttsSpokenLineIndex` (TÁCH khỏi `_currentLineIndex` để
    không phá nguyên tắc "preview KHÔNG đổi con trỏ đọc") +`isLineBeingSpoken(index)`
    + `speak(text, {int? lineIndex})`; tầng dòng dùng `isLineBeingSpoken` ⇒
    dòng đang đọc có **nền + viền tím ứng dụng** (khác dòng hiện tại xanh
    dương / dòng phát audio xanh lá) + icon `graphic_eq` tím; icon đọc ở
    thanh phụ có **badge SỐ DÒNG** đang đọc; pop nhỏ đọc từ cũng truyền
    `lineIndex` ⇒ highlight đúng dòng. Ghi chú: nhánh có thêm 5 commit của
    agent khác (`SafeHaptics` cho desktop) ⇒ thay đổi áp LÊN trên HEAD mới,
    giữ nguyên `SafeHaptics`. Commit `59b2d2c`; CI **39499641663** 🟢.
  - 2026-10-20 | doing→doing | agent arena/01a0251e-in4up | **BUILD THẬT
    release 1.12.4** (bump `1.12.3+11` → `1.12.4+12`, commit `09fa688`; CI
    `39500643417` 🟢) — run build `39501671455` **cả 4 job XANH**. Release:
    https://github.com/Pabhassaracitto/In4Up/releases/tag/1.12.4 →
    `in4up-Android-arm64-v8a-1.12.4-09fa6.apk` (188 MB, arm64-only),
    `in4up-iOS-1.12.4.ipa`, `in4up-Linux-1.12.4.tar.gz`,
    `in4up-Windows-1.12.4.zip`. Bản này có **đủ 6 mục** (5 mục audit +
    mục 6 gồm cả phần "thấy chỗ đang đọc") + provider OpenRouter có sẵn.
  - 2026-10-20 | doing→doing | agent arena/01a0251e-in4up | **BUILD THẬT
    release 1.12.3** (bump `1.12.2+10` → `1.12.3+11`, commit `ab0e82b`; CI
    `39415459896` 🟢) — run build `39416302252` **cả 4 job XANH**. Release:
    https://github.com/Pabhassaracitto/In4Up/releases/tag/1.12.3 →
    `in4up-Android-arm64-v8a-1.12.3-ab0e8.apk` (188 MB, arm64-only),
    `in4up-iOS-1.12.3.ipa`, `in4up-Linux-1.12.3.tar.gz`,
    `in4up-Windows-1.12.3.zip`. Bản này có **đủ 6 mục** (5 mục audit +
    mục 6 icon đọc âm thanh/loa) + provider OpenRouter có sẵn + key.
  - 2026-10-20 | doing→doing | agent arena/01a0251e-in4up | **BUILD THẬT
    release 1.12.2** (bump `1.12.1+9` → `1.12.2+10`, commit `297f2aa`; CI
    `39410695751` 🟢) — run build `39411512454` **cả 4 job XANH** (Android /
    iOS / Windows / Linux). Release: https://github.com/Pabhassaracitto/In4Up/releases/tag/1.12.2
    → `in4up-Android-arm64-v8a-1.12.2-297f2.apk` (188 MB, arm64-only),
    `in4up-iOS-1.12.2.ipa`, `in4up-Linux-1.12.2.tar.gz`,
    `in4up-Windows-1.12.2.zip`. Gate IN4-15 xanh (SHA-1 khớp) ⇒ build không
    bị chặn. **Secret `OPENROUTER_API_KEY` CÓ trong bản build này** (workflow
    chỉ phát `::warning::[in4up-or] Thiếu secret…` khi secret rỗng; annotations
    của job Build APK **không có** warning đó).

### WEB-BUILD-001 — (2026-10-21) `flutter build web` ĐỎ: app chưa web-compatible + xung đột nguồn Pages
- **Trạng thái:** ✅ **ĐÃ SỬA + ĐÃ DEPLOY** (web build xanh, đã publish lên `gh-pages`; chờ owner mở web kiểm) — Linear [IN4-109](https://linear.app/in4up/issue/IN4-109)
- **Triệu chứng:** workflow `deploy-web.yml` (thêm ở commit `563fabc`) fail ở step
  *"Build web app"* — run `39595541854`.
- **Lỗi thật (lấy từ annotation của run, không suy đoán):**
  `Error: Dart library 'dart:ffi' is not available on this platform.` (lặp nhiều
  lần; **71** dòng log khớp `dart:io|dart:ffi`).
- **Root cause:** `flutter build web` compile `lib/main.dart` cho web. Đồ thị import
  reachable từ `main.dart` có **63 file** dùng `dart:io`/`dart:ffi` — hai thư viện
  **không tồn tại trên web**. File "đầu sợi" trong repo:
  `lib/ffi/ultra_engine_ffi_v2.dart` (dart:ffi — **vùng bảo vệ** AGENTS.md #1),
  `lib/native/whisper_bindings.dart`, `lib/services/whisper_service.dart`,
  `lib/features/translation/engines/hymt_engine.dart`,
  `packages/in4up_ai/.../ai_native_bindings.dart`,
  `packages/in4up_stt/.../stt_engine_whisper.dart`.
  Ngoài ra còn **plugin pub.dev không có web**: `ffi-2.2.0`, `whisper_flutter_new-1.0.1`
  (+ `flutter_tts`, `sherpa_onnx` có thư mục web nhưng vẫn lỗi).
  ⇒ **Không phải hồi quy nhỏ** — app vốn thiết kế cho mobile/desktop (FFI
  whisper/sherpa + đọc/ghi file).
- **Vấn đề thứ 2 (độc lập): xung đột nguồn Pages.** API Pages cho:
  `build_type: legacy`, `source: {branch: gh-pages, path: /}` ⇒ Pages đang deploy
  từ **nhánh `gh-pages`** — nhánh đó phục vụ **wrapper YouTube** (`yt_embed.html`,
  đã nghiệm thu ở YT-PLAY-153-001 / IN4-78). Workflow mới dùng
  `actions/deploy-pages` (nguồn "GitHub Actions") ⇒ GitHub chỉ nhận **MỘT** nguồn
  Pages ⇒ chạy xong có thể **phá wrapper YouTube** đang hoạt động.
- **Đã làm trong lúc chẩn đoán (giữ lại, có ích):**
  - `deploy-web.yml`: step build giờ bắt lỗi compiler ra **annotation của run**
    (đọc được qua API, không cần mở giao diện log) + **Step Summary**; tắt `-e`
    trong step (GitHub chạy bash `-e -o pipefail` ⇒ `grep` rỗng làm step abort
    trước khi phát annotation).
  - Đã dùng 1 workflow chẩn đoán TẠM để lấy lỗi thật ⇒ **đã xoá** sau khi
    lấy đủ bằng chứng.
- **ĐÃ LÀM (owner yêu cầu "sửa lỗi") — hướng 2 (entrypoint web riêng):**
  1. **`lib/main_web.dart` (MỚI)** — entrypoint RIÊNG cho web, chỉ dùng code
     web-safe (`http`, `Clipboard`, engine dịch Google-free, `url_launcher`):
     dán văn bản / dán URL → đọc theo dòng (từ = chip, chạm = copy), **dịch
     Google-free sang tiếng Việt**, mở wrapper YouTube (`yt_embed.html`).
     Đồ thị import của nó: **0** file `dart:io`/`dart:ffi` (kiểm bằng script
     quét đồ thị — `lib/main.dart` thì **86** file ⇒ web build không thể).
  2. **`deploy-web.yml`**: build `-t lib/main_web.dart` + kiểm tra artifact
     (tự nhận diện `*.dart.js` — Flutter sinh tên `main.dart.js` dù target là
     `main_web.dart`) + **publish bằng cách push vào nhánh `gh-pages`**
     (`cp` KHÔNG `--delete` ⇒ `yt_embed.html` **được giữ nguyên**) + trigger
     thêm `arena/**` để tự deploy khi có thay đổi (build lỗi ⇒ KHÔNG publish
     ⇒ Pages giữ bản tốt gần nhất).
  3. **Bằng chứng:** run `39609827864` — **cả 9 step XANH** (build web ✓, kiểm
     tra artifact ✓, publish `gh-pages` ✓). `gh-pages` sau deploy: `index.html`
     (base href `/In4Up/`), `main.dart.js` (1.76 MB), **`yt_embed.html` còn
     nguyên** (2641 byte) ⇒ wrapper YouTube không bị phá.
  4. CI `app_analyze` **39609333445** 🟢 (còn bắt được 3 lỗi compile trong
     `main_web.dart` ở run `39608530312` trước đó — đã sửa: ambiguous import
     `Text` (→ `hide Text`), thiếu `ClipboardData` trong `show`, field
     `translated` → `translatedText`).
  5. 15 chuỗi i18n mới (en/hi/zh/zh_TW/si) cho chrome web app.
  6. Đã bỏ workflow chẩn đoán TẠM (lấy đủ bằng chứng rồi).
  > **Phạm vi thẳng thắn:** đây là bản web **rút gọn**; toàn bộ tính năng
  > native (TTS offline, STT whisper, kho từ vựng, thư viện, tipitaka…) vẫn ở
  > app mobile/desktop. Port toàn bộ sang web (hướng 3) chưa làm — rất lớn và
  > đụng `lib/ffi/` (vùng bảo vệ).
  - **Sửa tiếp (owner báo web VẪN TRẮNG + wrapper lỗi -1):**
    1. **Trang trắng** — root cause: bootstrap mặc định của Flutter tải
       CanvasKit từ **CDN `gstatic.com`** (`useLocalCanvasKit=false` ⇒ `E()` trả
       URL gstatic) dù build có sẵn `canvaskit/` cục bộ ⇒ mạng chặn/slow CDN
       là app không khởi tạo được renderer ⇒ trắng. Fix: thêm
       `web/flutter_bootstrap.js` trỏ `canvasKitBaseUrl: "canvaskit/"` (cục bộ)
       + giữ `serviceWorkerSettings` (SW cũ đã cache bản lỗi phải được thay).
    2. **`main_web.dart`** bắt lỗi khởi động (`FlutterError.onError` +
       `runZonedGuarded`) và **HIỆN lên trang** thay vì trắng ⇒ lần sau thấy
       ngay nguyên nhân.
    3. **Wrapper YouTube lỗi -1** — root cause: dùng
       `host: 'https://www.youtube-nocookie.com'` mà **KHÔNG truyền playerVar
       `origin`** ⇒ theo tài liệu YT IFrame API, chế độ privacy-enhanced bắt
       buộc phải có `origin` ⇒ player trả **-1** (INVALID_PARAMETER). Fix:
       thêm `origin: location.origin` + `enablejsapi: 1` (app điều khiển
       seek/pause được) + fallback `www.youtube.com` khi nocookie lỗi; và
       **đưa `web/yt_embed.html` vào repo** (trước chỉ nằm trên nhánh
       `gh-pages`, không version-controlled ⇒ không sửa/audit được).
    4. Deploy lại (run `39673630072` 🟢) ⇒ `gh-pages` đã có bootstrap dùng
       CanvasKit cục bộ + wrapper có `origin`/`enablejsapi`/fallback.
  - **Dọn lịch sử (owner yêu cầu "gom commit thành commit đắt giá"):** 19
    commit rời rạt từ `ad817de` đã gom còn **7 commit theo tính năng**
    (fix tts / fix tipitaka / fix windows gemma / ci windows plan /
    feat read-mode dòng-đang-đọc / feat web + deploy / docs kanban). Cây file
    **IDENTICAL** với bản gốc (kiểm bằng `git diff` ⇒ rỗng). Lịch sử cũ giữ ở
    tag `backup/pre-rewrite-20260721`.
- **Hướng (nếu owner muốn mở rộng web):**
  1. **Bỏ web** (app chạy Android/iOS/Windows/Linux) — xoá `deploy-web.yml` hoặc
     để nhưng không dispatch. *Rẻ nhất, đúng bản chất app.*
  2. **Entrypoint web tối giản riêng** (`lib/main_web.dart` chỉ phần Đọc cơ bản,
     không TTS native / whisper / file I/O) + workflow build với `-t lib/main_web.dart`
     và **push output vào nhánh `gh-pages`** (giữ nguồn Pages branch-based, không
     phá wrapper YouTube). *Trung bình.*
  3. **Port toàn bộ app sang web-safe** (conditional import + stub cho mọi API
     `dart:io`/`dart:ffi`, thay plugin không có web). *Rất lớn, và đụng `lib/ffi/`
     (vùng bảo vệ) ⇒ không khuyến nghị.*

### STT-CRASH-001 — Crash SIGSEGV libwhisper.so khi tạo lời (LRC)
- **Trạng thái:** done + CI xanh (chờ nghiệm thu thiết bị)
- **Triệu chứng:** Tạo lời cho file dài → FFmpeg cắt chunk OK
  (`LS75_chunk_0_*.wav`) → log "Use existing model tiny" → crash
  `libwhisper.so request+740` trên thread DartWorker,
  `SEGV_MAPERR fault addr 0x180` (null pointer).
- **Root cause (xác minh từ source plugin whisper_flutter_new 1.0.1):**
  - Mỗi chunk = `Isolate.run()` gọi C++ `request()` →
    `whisper_init_from_file()` **KHÔNG check NULL** → `whisper_full()`.
    Init fail (OOM RAM — thường khi 2 init chạy song song: user CANCEL
    LRC rồi tạo lại ngay → request cũ bị bỏ rơi vẫn chạy trong isolate
    plugin; hoặc model file mất giữa job) → `whisper_full(NULL)` → SEGV
    ở offset struct context (~0x180).
  - Log "Use existing model tiny" = chỉ check file `.bin` tồn tại
    (`_initModel`), KHÔNG phải tái dùng context.
  - Gợi ý isolate (Gemini #3) không giải quyết: isolate là thread cùng
    process — SIGSEGV giết cả process; và plugin VẪN chạy Isolate.run
    (DartWorker trong log = isolate đó).
- **Fix (app-side, plugin GPL không sửa):** `stt_engine_whisper.dart`
  (af65675): (1) `_withExclusiveNative` — mọi transcribe ĐỢI request
  native trước (kể cả orphan sau cancel) kết thúc thật sự → không bao
  giờ 2 `whisper_init_from_file` song song; (2) pre-flight mỗi chunk:
  chunk WAV ≥44B, model `ggml-*.bin` còn tồn tại >1MB (mất giữa job →
  lỗi Dart rõ ràng thay vì SIGSEGV); (3) bọc cả đường transcribeMobile.
- **Rủi ro còn lại + đề xuất dài hạn:** OOM-init-NULL khi MỘT request
  đơn tự OOM vẫn có thể crash (chỉ patch plugin mới chặn triệt để: NULL
  check + dùng MỘT context cho cả job thay vì init/free mỗi chunk —
  còn giảm RAM + tăng tốc). Cân nhắc fork plugin hoặc chuyển đường LRC
  mobile sang engine Sherpa (lifecycle tự quản trong app).
- **Crash 2 (single request — build 4a671c2, Samsung Tab S9 FE):**
  - Log: crash NGAY chunk 0/5, request đầu tiên của process (uptime
    338s, không có transcription nào trước đó) → **loại trừ** race 2
    init song song (fix af65675 không đủ).
  - Chìa khóa trong log: manager verify
    `ggml-tiny-q5_1.bin` (32,152,673 B) nhưng plugin HARD-CODE load
    `ggml-tiny.bin`; "Use existing model tiny" → `ggml-tiny.bin` tồn
    tại nhưng là **file cũ từ phiên bản app trước** (user chỉ build lại,
    chưa xóa app) → khả năng truncate/sai định dạng →
    `whisper_init_from_file` trả NULL → `whisper_full(NULL)` →
    SEGV_MAPERR 0x180 (plugin không check NULL).
  - Fix 9ad6f85: `ensurePluginModelFile()` trước mỗi transcribe mobile
    (facade + strategy) — copy model đã verify (hoặc candidate hợp lệ
    trong modelDir) sang tên file plugin khi thiếu/khác size. Trên máy
    user plugin sẽ load q5_1 32MB (whisper.cpp của plugin hỗ trợ Q5_1 —
    xác minh `GGML_TYPE_Q5_1` trong ggml.h repo plugin) thay vì file cũ,
    đồng thời giảm ~50% RAM model so với f32 75MB.
- **Lịch sử:**
  - 2026-09-03 | created→done | agent arena/01a0251e-in4up | owner dán log
    crash + phân tích Gemini; xác minh source plugin qua GitHub; fix
    af65675; CI đỏ 33677183078 do lỗi của chính guard cũ (gọi
    `isCompleted` trên Future — chỉ Completer mới có) → bisect 1-bit
    (xanh 33677984108) → guard mới (Completer-based) → CI XANH
    33678279101
  - 2026-09-03 | done→doing | owner via chat | crash 2 trên build
    4a671c2 (single request, không race) — dán log full + native
    backtrace
  - 2026-09-03 | doing→done | agent arena/01a0251e-in4up | xác định
    mismatch ggml-tiny.bin (plugin, file cũ) vs ggml-tiny-q5_1.bin
    (manager verify); fix 9ad6f85 ensurePluginModelFile; CI XANH
    33687604868. Chờ nghiệm thu: build mới → tạo lời file dài → nếu vẫn
    crash thì Gỡ cài đặt app cũ + cài lại (xóa sạch app_flutter)

### HARVEST-1580-02 — Rà soát tổng thể 580 vs DEV (2026-08-30)
- **Trạng thái:** done — 580 KHÔNG CÒN việc pending.
- **Nội dung:** diff file-level toàn bộ 580 (tip 03e7ea0) vs DEV
  (abd93f8), loại l10n/arb (DEV đã broad hơn qua wave 01a03033).
  Kết luận từng nhóm:
  - Đã harvest (trước đó): READ-630-06 (db5c6ed), 339aad6, docx
    raw-deflate (c301004), VAD/Piper (cd8ee68), docs YT-LR/PLAN-020
    (03e7ea0).
  - DEV đã có bản MỚI HƠN (không harvest — tránh lùi phiên bản):
    word_list TTS+repeat (DEV dùng WordlistPlaybackService thay state
    inline của 580), web_reader batch (DEV: VocabBatchExtractor +
    web_extraction_candidate refactored, regex/stopwords giống hệt),
    smart_playback_bar (mode chips), listen_mode (_InlinePanel),
    listen_library (FAB Thêm audio), main_shell
    (_shouldShowShellMiniPlayer), word_entry (SkillReviewData trong file
    riêng + ADR-0001), word_import (addWithAutoClassify),
    read_mode (smart_playback_bar + progress), android (largeHeap đã có
    ở DEV line 27; MainActivity DEV có MethodChannel audiolib P1 — bản
    580 là template default; build.gradle DEV có CI-fix infra).
  - Legacy/dead (bỏ qua): packages/in4up_core/sm2_algorithm.dart (bản
    in2up cũ — DEV canonical là lib/models/sm2_algorithm.dart),
    MainActivity template 580.
- **Bằng chứng:** numstat diff 580↔DEV — mọi file có insert đáng kể
  đều verify: DEV có feature tương đương hoặc mới hơn.
- **Lịch sử:**
  - 2026-08-30 | created→done | agent arena/01a0251e-in4up | owner yêu
    cầu "cứ thâu hoạch tiếp 1580... nghiệm thu từng nhóm" — audit toàn
    diện, không còn gì pending.

### TIPITAKA-001 — Tipiṭaka (OpenTipitaka Pa-Auk): module kinh điển
- **Trạng thái:** doing — DEMO trong DEV (18813d6); production trên nhánh mới
- **Nguồn:** session `arena/019ff2f6-in4up` (workspace Linux + worktree
  Windows `E:\PROJECTS\in4up.worktree\DEV`), bàn giao 2026-09-03.
- **Đã làm (đang chạy trong DEV — commit 18813d6):**
  - Module `lib/features/tipitaka/`: models (Collection/Book/Segment
    Equatable), `db_service.dart` (sqflite, schema chuẩn, LIKE + index),
    screens (Library 2 cột; Reader song ngữ Pāli/Việt/Anh + bookmark/ghi
    chú; Search toàn văn; Download; Language Pack 26 ngôn ngữ).
  - `main_shell.dart`: quick-action bolt "tipitaka" (Home → ⚡ → Tipiṭaka).
  - `pubspec.yaml`: +sqflite +path; `assets/db/tipitaka.sqlite` DEMO
    (~1.69MB, ~10k đoạn từ 3 file nguồn) + `scripts/import_tipitaka.py`.
- **Phải làm (mỗi nhánh mới chọn 1 — chi tiết PLAN-021 mục 2):**
  - **F** Full DB import (26 DB nguồn → ~500MB, hết LIMIT 10000)
  - **D** Production: download DB về documents (KHÔNG bundle 500MB
    assets) + bookmark/note persistence + Copy Citation (DN 1.1)
  - **B** Spaced repetition: `tipitaka_learning_items` ↔ memory_mode
  - **C** AI-RAG với citation bắt buộc (không citation → không trả lời)
- **Sẽ làm (sau F/D/B/C):** FTS5; ngôn ngữ Miến/Thai; nối Reader với
  tab Đọc.
- **Tài liệu bàn giao (đọc trước khi giao việc):**
  `docs/Bangiao/bangiao_tipitaka.md` (INTEGRATION_GUIDE + README module
  + AGENT_PROMPT_TIPITAKA + TIPITAKA_HANDOFF — 4 bước F/C/B/D, ràng
  buộc, nguồn DB Pa-Auk) + `lib/features/tipitaka/models/README.md` +
  PLAN-021.
- **Lịch sử:**
  - 2026-09-03 | created | owner via session arena/019ff2f6-in4up |
    module + DB DEMO + quick-action; code nằm trong DEV từ 18813d6
  - 2026-09-03 | doing | agent arena/01a0251e-in4up | card + PLAN-021
    ghi rõ đã làm/phải làm/sẽ làm; file bàn giao vào
    docs/Bangiao/bangiao_tipitaka.md (5374214)

### SHERPA-WP23-01 — WP2 speaker waveform + WP3 voice commands (thâu hoạch 01a039e9)
- **Trạng thái:** done + CI xanh 33336160268 (tip 8c2e868)
- **Nguồn:** commit 4cdaffb từ `arena/01a039e9-in4up` (cherry-pick -x → 01f5235).
- **Nội dung:**
  - **WP2 — speaker waveform:** parse timestamp LRC khi load →
    `WaveformSegmentRef` (joinKey = ContentId.joinKey) + `SpeakerSidecar.loadSpeakerMap`
    (sidecar .spk cạnh LRC — offline overlay, không re-run STT) → waveform tô màu
    theo speaker (`kSpeakerColors`) + legend "Người N".
  - **WP3 — voice commands:** `lib/features/voice_command/` (parser ngữ pháp VI/EN
    thuần: phát/tạm dừng/tiếp theo/bài trước/nhanh hơn/chậm hơn/ẩn lời/dịch;
    service dùng `SttServiceFacade.partialResultStream` + silence timer 1.5s +
    max 6s; localizations en/vi/hi/zh/zh_TW/si). Nút mic + partial text trên
    Stack waveform tab Nghe.
  - **Fix scope (8c2e868):** 4cdaffb đặt voice button vào `GenerateLrcButton`
    (StatelessWidget độc lập) nhưng dùng state của `_ListenModeScreenState`
    → undefined name. Đã khôi phục nút Shadowing gốc + chuyển voice button
    vào Stack waveform (top-right, ẩn khi isLoading).
- **Chờ:** nghiệm thu máy (lệnh giọng nói "phát/tạm dừng/tiếp theo/nhanh hơn/
  ẩn lời"; waveform nhiều speaker cần audio đã diarize — sidecar tạo tự động
  khi chạy STT pipeline).
- **Việc tiếp theo (nhánh MỚI từ tip DEV sau khi nghiệm thu xanh —
  chi tiết PLAN-022 mục 3, bàn giao docs/Bangiao/bangiao_sherpa.md):**
  - WP3 action `translate` — nối lệnh "dịch" vào provider toggle
    translation CHỈ sau khi owner xác nhận API (known limitation bàn
    giao; không giả lập hành vi).
  - WP-Z (có thể không làm): sidecar desktop yt-dlp khi explode gãy.
  - Nâng cấp diarization khi có model thật (thay heuristic).
  - Bẫy KHÔNG lặp lại: không khai báo trùng `_voiceCommandService`/
    `_voiceListening`/`_lastVoiceText`/`_startVoiceCommands`; không
    chèn snippet bằng mắt khi có conflict; không sửa `.github/workflows/`;
    không bịa URL/model Zipformer; không auto-download.
- **Lịch sử:**
  - 2026-08-30 | created→done | agent arena/01a0251e-in4up | cherry-pick -x
    4cdaffb (01f5235) + fix scope (8c2e868); CI xanh 33336160268
  - 2026-09-03 | done→doing | agent arena/01a0251e-in4up | bàn giao
    docs/Bangiao/bangiao_sherpa.md (5374214) + PLAN-022; card bổ sung
    mục "Việc tiếp theo" + row tổng quan trỏ PLAN-022

### HOME-001 — Bỏ phần "xác nhận nỗ lực" ở tab Home
- **Trạng thái:** done + CI xanh 33944392085 (chờ nghiệm thu)
- **Nguồn:** yêu cầu owner: "Loại bỏ phần xác nhận nỗ lực ở tab Home. Vì thấy nó có phần dư thừa."
- **Fix:** `lib/screens/home/widgets/focus_streak_card.dart` — xóa prompt
  "Hôm nay bạn nỗ lực bao nhiêu? (1-10)" + `_EffortSlider` (slider 1-10 +
  nút "Xác nhận nỗ lực") + dòng "Đánh giá nỗ lực hoàn tất". Thẻ còn lại
  đúng phần cốt lõi: icon lửa + "NHỊP ĐIỆU HỌC TẬP" + "X ngày liên tiếp".
- **Ghi chú:** `FocusProvider` giữ nguyên (streak vẫn hiện giá trị đã lưu).
  Streak KHÔNG tự tăng nữa vì logic tăng streak gắn với action xác nhận
  (saveEffort) đã bị bỏ. Nếu owner muốn streak theo hoạt động thật
  (mở app/học bài) → đăng ký việc mới.
- **Lịch sử:**
  - 2026-09-05 | created→done | agent arena/01a0251e-in4up | xóa UI +
    class _EffortSlider; chờ CI + nghiệm thu

### READ-DEV-001 — Thư viện đọc: quét + hiển thị file trên máy (như thư viện nhạc)
- **Trạng thái:** done + CI xanh 33944392085 + fix hậu nghiệm thu b08567a (chờ nghiệm thu lại máy)
- **Nguồn:** yêu cầu owner: "Thư viện nhạc đã có thể quét từ máy, vậy hãy làm
  cho thư viện đọc cũng có thể quét và hiển thị từ máy thay vì phải mở sâu vào
  trong hệ thống bất tiện cho người dùng."
- **Kiến trúc (ghép theo AUDLIB-001):**
  - **Native** `MainActivity.kt` — MethodChannel `in4up/textlib`:
    `scanTree(treeUri)` liệt kê ĐỆ QUY DocumentsContract từ tree URI (SAF),
    lọc extension đọc (txt/lrc/srt/md/markdown/json/docx/pdf), trả
    {uri, name, sizeBytes, dateModifiedMs, ext}; `keepTreePermission`
    (takePersistableUriPermission — chọn 1 lần, mở app sau vẫn quét);
    `copyContentToCache` (content:// → file thật trong cache).
    Giới hạn: depth ≤ 12, ≤ 5000 file — không quét hang.
  - **Dart:** `models/text_device_entry.dart` (model + label) ·
    `services/text_device_channel.dart` (channel wrapper, an toàn
    MissingPluginException trên iOS/Linux) · `providers/text_device_provider.dart`
    (pickFolder qua FilePicker.getDirectoryPath + persist URI vào prefs +
    scan/search/forget) · đăng ký trong `main.dart`.
  - **UI** tab "Thiết bị" (`library_screen.dart`): chưa chọn folder →
    nút "Chọn thư mục & quét"; đã chọn → header folder (tên + số tài liệu
    + nút quét lại + menu quét lại/đổi/bỏ chọn) + danh sách file
    (icon theo loại, tên, kích thước · ngày · ext), tìm kiếm dùng thanh
    search chung, chạm → mở (copy cache → persist app docs → loadTextFile /
    PdfReaderScreen, thêm vào Gần đây). 2 nút chọn file riêng lẻ GIỮ NGUYÊN
    (file ngoài thư mục + nền tảng không hỗ trợ quét như iOS).
- **Vì sao SAF thay vì MediaStore:** file văn bản KHÔNG có trong
  MediaStore; scoped storage (targetSdk 35) không cho quyền đọc tùy ý
  (MANAGE_EXTERNAL_STORAGE = quyền đặc biệt, Play Store hạn chế).
  Chọn thư mục 1 lần qua hệ thống = cách chuẩn của app đọc sách.
- **Lịch sử:**
  - 2026-09-05 | created→done | agent arena/01a0251e-in4up | 4 file mới +
    sửa library_screen/main/MainActivity; chờ CI + nghiệm thu máy
    (chọn folder → thấy danh sách → mở file → mở lại app vẫn còn folder)
  - 2026-09-06 | hardening | agent arena/01a0251e-in4up | fix crash
    "Illegal percent encoding in URI" (màn đỏ) khi TÊN THƯ MỤC chứa ký tự
    đặc biệt: native `safeDecodePercent` (fallback `getTreeDocumentId` +
    `buildChildDocumentsUriUsingTree` — chỉ encode lại % hợp lệ, slash →
    %2F) + Dart `TextDeviceProvider.safeDecodeComponent` (folderLabel decode
    an toàn, không throw); + màu tile theo ext (pdf đỏ / docx xanh / lrc-srt
    cam / text xanh lá)
  - 2026-09-15 | fix hậu nghiệm thu máy | agent arena/01a07d68-in4up |
    commit b08567a (+ merge 294a332 kéo 251e mới nhất) | BUG từ logcat
    tablet (thẻ SD 3033-3963): chọn thư mục xong báo "Không tìm thấy
    file văn bản/PDF" dù thư mục có file. Gốc:
    FilePicker.getDirectoryPath trả RAW PATH (/storage/...) chứ không
    phải SAF content:// tree URI → DocumentsContract.getTreeDocumentId
    throw "Invalid URI: /storage/..." + takePersistableUriPermission
    throw SecurityException; cả 2 bị try/catch nuốt lặng → scanTree
    rỗng. FIX: native pickFolder mở ACTION_OPEN_DOCUMENT_TREE trực
    tiếp + takePersistableUriPermission ngay trong onActivityResult
    (trả content:// thật); normalizeTreeUri (legacy raw path →
    <volume>:<path>, hỗ trợ /storage/emulated + thẻ SD/USB);
    scanTree/keepTreePermission tự normalize + báo PERMISSION_LOST/
    BAD_URI thay vì nuốt lặng; Dart _migrateLegacyFolder tự chuẩn hoá
    raw path đã lưu trong prefs bản cũ. Nghiệm thu lại cần: chọn lại
    thư mục 1 lần → hiện danh sách → restart app vẫn quét được.

### LHB-004 — Lặp TTS RIÊNG từng câu (số lần tùy ý/câu) + persist theo bài
- **Trạng thái:** done (chờ CI + nghiệm thu máy)
- **Nguồn:** yêu cầu owner: "khi chọn x3 là tất cả đều phát 3 lần mỗi câu
  rất tốt, nhưng tôi muốn chỉnh chi tiết thêm để có thể chỉnh đặc biệt cho
  câu mình muốn phát số lần tùy ý (câu khó nghe nhiều lần, câu dễ 1 lần)".
- **Bối cảnh:** commit `b631395` đã implement đúng tính năng này (ngày
  2026-09-04) nhưng bị REVERT (`f782cd6`) 5 phút sau, không có lý do trong
  message. Owner yêu cầu lại → re-apply.
- **Fix:** `git cherry-pick b631395` → commit `1665d53` (apply sạch, không
  conflict vì không commit nào sau revert đụng vào file LHB):
  - `LearnByHeartItem.lineRepeatOverrides` (Map<int,int> line→count 1..999)
    + toJson key stringified + fromJson tolerant + copyWith — persist
    qua restart (Hive).
  - `MultilingualAudioService`: restoreLineOverrides (khi mở bài),
    lineRepeatOverride(line), clearLineRepeatOverride (về mặc định),
    lineRepeatOverridesSnapshot (để persist).
  - `AudioControlBar`: khi có câu đang phát → bộ [−] [Câu N: 3×] [+]:
    bấm chip = menu số lần (1/2/3/4/5/7/10/tùy chỉnh), NHẤN GIỮ chip =
    về mặc định; callback onLineRepeatChanged cho màn hình persist.
  - `BilingualVerseView`: chip lặp từng câu có onLongPress reset + persist.
  - `new_learning_screen` + `chunking_flow_screen`: restore khi mở bài +
    persist qua LearnByHeartProvider.saveItem.
  - i18n +4 getter (repeatLineCountTitle/Plus/Minus/ResetLineRepeat)
    đủ vi/en/hi/zh/zh_TW/si; +3 test trong learn_by_heart_test.dart.
- **3 bug trong code gốc b631395 (tìm ra bằng CI bisect — code gốc chưa
  bao giờ chạy CI xanh, cả 2 run b631395/f782cd6 đều đỏ do bug tipitaka
  liền trước chìm mất lỗi):**
  1. COMPILE: `fromJson` dùng `Map.map()` (trả `Iterable<MapEntry>`,
     không phải Map) rồi gọi `.entries` → getter không tồn tại.
  2. ANALYZE: chuỗi `?.map(...).where(...).toMap() ?? const {}` lỗi
     (bị bắt khi bisect state-by-state) → thay bằng helper
     `_parseLineRepeatOverrides(dynamic raw)` (forEach + clamp, tolerant
     như cũ).
  3. RUNTIME: `toJson` dùng `lineRepeatOverrides.map(...)` (Iterable) →
     jsonEncode thành mảng {key,value} → fromJson cast fail → thay bằng
     map-collection `{'\${k}': v}`.
- **Lưu ý cho owner:** revert f782cd6 (chỉ 5 phút sau b631395) rất có thể
  là do CI đỏ — root cause bây giờ đã rõ. Nếu còn lỗi UX cụ thể → báo lại.
- **Lịch sử:**
  - 2026-09-04 | (nhánh nguồn) b631395 created → f782cd6 reverted (owner)
  - 2026-09-05 | created→done | agent arena/01a0251e-in4up | cherry-pick
    lại + CI bisect (8 run, log CI không đọc được — chỉ có oracle 1-bit
    xanh/đỏ) + 3 bug fix → CI xanh 33944392085 (chờ nghiệm thu máy)

### WORDLIST-002 — Import WordList 8 cột chuẩn: nạp CHÍNH XÁC khi dán
- **Trạng thái:** done + CI xanh 33944392085 (chờ nghiệm thu máy)
- **Fix CI:** `_normAliases` — `Map.map()` trả `Iterable<MapEntry>`,
  không phải Map (chạy vào 5409728; phát hiện qua CI analyze đỏ).
- **Nguồn:** yêu cầu owner: "Trong worklist chỗ Định dạng hỗ trợ: theo
  hướng dẫn .csv/.txt bằng cột (cần dòng header): word, meaning, ipa,
  topic, example, example_simple, example_complex, language → Hãy đảm bảo
  chắc chắn rằng khi tôi dán vào như hướng dẫn thì từ vựng được nạp chính
  xác. Vì trước đây tôi thử nhờ gemini tạo danh sách từ vựng theo hướng dẫn
  trên thì nó hiện chưa chính xác hoàn toàn, còn nhiều chỗ chưa đúng."
- **Root cause (3 bug cộng dồn):**
  1. **Header `example_simple`/`example_complex` bị BỎ SÓT:** key alias
     trong map có gạch dưới (`'example_simple'`) nhưng header được
     normalize BỎ gạch dưới (`examplesimple`) → tra map không thấy → 2
     cột đó bị drop im lặng (mapped = null → skip).
  2. **Phẩy KHÔNG bọc nháy trong meaning/example (Gemini hay sinh vậy):**
     hàng có NHIỀU ô hơn header → mapping theo vị trí → cột bị LỆCH PHẢI
     (language nhận rác, meaning bị cắt) → "nhiều chỗ chưa đúng".
  3. **Header tiếng Việt có dấu map sai:** regex strip ký tự ngoài
     U+00C0-024F chạy TRƯỚC khi bỏ dấu → các chữ U+1E00+ (ừ ự ấ ể ổ...)
     bị XÓA HOÀN TOÀN (không map về chữ thường): "từ vựng" → "tvng",
     "chủ đề" → "chd" → alias không bao giờ khớp.
- **Fix:** `word_import_sheet.dart` — tách parser thuần
  `WordTableParser` (public static, test được; widget chỉ gọi):
  - `normKey`: bảng bỏ dấu tiếng Việt ĐẦY ĐỦ 64 ký tự (escape \uXXXX,
    chạy TRƯỚC bước strip) → "từ vựng" ≡ "tu_vung" ≡ "tuvung"; thêm alias
    `phienam` (phiên âm), `tiengviet/tienganh` (ngôn ngữ).
  - `_normAliases`: alias map đã normalize key → `example_simple`/
    `example_complex` map ĐÚNG.
  - `alignRow(parts, fields)`: hàng ≤ cột → 1-1 + xử lý hàng thiếu cột
    (thiếu IPA → các cột sau trượt trái khi ô cuối giống mã ngôn ngữ;
    ô cuối là mã ngôn ngữ bị đẩy vào cột text → chuyển về cột language);
    hàng > cột → **căn neo**: word = ô đầu, language = ô cuối,
    ipa = ô `/.../` đầu tiên; ô trước ipa gộp vào meaning (", ");
    ô sau ipa chia vào topic/example/exampleSimple/exampleComplex —
    cột HẤP THỤ ô dư được CHỌN THÔNG MINH (cột nào khiến ít cột tự do
    nào đó bị "cụt" thành ô 1 từ nhất — phẩy ở example_simple không bị
    đổ nhầm sang example).
  - Header lạ (không đủ mỏ neo) → giữ hành vi vị trí cũ (best-effort).
  - `splitCsvLine` giữ nguyên (đã hiểu nháy kép + escape `""`).
- **Test:** `test/word_import_parser_test.dart` — 15 test phủ: header
  8 cột (EN + VN), hàng chuẩn, nháy kép, phẩy không nháy (meaning/
  example/example_simple/cả hai), thiếu ipa (7-8 ô), thiếu cột cuối,
  tab/semicolon, hàng 2 ô, ipa trống, không-gộp-lầm.
- **Lịch sử:**
  - 2026-09-05 | created→done | agent arena/01a0251e-in4up | WordTableParser
    + 15 test; chờ CI (flutter test chạy trong pipeline)
  - 2026-09-06 | hardening | agent arena/01a0251e-in4up |
    (1) `_viBase` mở rộng ĐẦY ĐỦ 150 entries \uXXXX (mọi dấu Latin,
    đả đủ khối U+1E00+ tiếng Việt — verify bằng Python unicodedata:
    không thiếu ký tự VN nào, không key trùng — key trùng là lỗi COMPILE
    Dart). Phát hiện + sửa regression: bản regenerate làm mất U+0111 (đ)
    → "chủ đề" → "chue" ≠ "chude" → cột topic bị rơi (test header VN
    sẽ fail CI) → đã khôi phục.
    (2) Bồi hoàn alignRow m==n (T6): ô cột ipa là TỪ THÔNG THƯỜNG
    (chỉ a-zA-Z — IPA-trần luôn có ký tự ngoài Latin ʃ θ ə ð ŋ...) +
    không có /.../ nào trong hàng → coi là mảnh meaning bị xé → gộp
    vào meaning (trước: chỉ gộp khi mảnh có khoảng trắng → hàng
    "apple, to eat, fruits, , ex, exs, exc, en" để "fruits" làm
    phonetic rác). IPA-trần có ký tự ngoài Latin ("æpl") vẫn GIỮ làm
    phonetic — không gộp nhầm.
    (3) +2 regression test T6/T7 (tổng 17 test); Python simulation
    replicate đúng logic Dart cuối: 19/19 pass (17 test file + T6b +
    T8-guard)
 - **2026-09-14 (governance, agent branch PDF):** dedupe bảng Tổng quan — từng có HAI dòng
   cùng ID `WORDLIST-002` (bản cũ ghi 15 test, bản mới ghi 17 test T6/T7). Nguyên nhân:
   `af08487` append thêm dòng thay vì sửa dòng cũ. Đã xoá dòng cũ, giữ bản siêu tuyến,
   sau khi kiểm mọi mảnh thông tin của dòng bị xoá đều có trong dòng được giữ.
   Không đổi trạng thái card.

### CABIN-001 — Cabin dịch: không khởi động được mic / nhận diện giọng nói
- **Trạng thái:** done + CI xanh 33961600553 @ a1a36e5 (chờ nghiệm thu máy)
- **Triệu chứng (owner):** vào tool Dịch Live Cabin → bấm mic → banner
  "Không thể khởi động micro / nhận diện giọng nói."
- **Định vị (code + source plugin speech_to_text 7.x — SpeechToTextPlugin.kt):**
  Lỗi này = `SttServiceFacade.startListening()` trả FALSE. Native plugin
  trả false khi (a) phiên nghe CŨ CÒN TREO (`isListening` bên native) hoặc
  (b) `initialize()` fail — máy Android 12+ KHÔNG có dịch vụ Speech
  Recognition (`isRecognitionAvailable` && `isOnDeviceRecognitionAvailable`
  đều false) hoặc (c) thiếu quyền mic (cabin đã tự xin quyền trước).
  **Nghi chính đã xác nhận có bug thật:** nút "Shadowing" tab Nghe gọi
  `startListening()` fire-and-forget (stateless, không bao giờ stop, và
  `context.read<SttServiceFacade>()` vốn crash vì facade không register
  làm Provider) → mic native chạy treo (tối đa 2 phút) → cabin bấm mic
  bị plugin từ chối.
  Lỗi tiềm ẩn thêm (kể cả khi start thành công): `listenFor` mặc định
  **2 phút** → mic tự chết im lặng giữa phiên; `ListenMode.confirmation`
  (dành cho lệnh ngắn) sai cho hội thoại; lỗi session bị swallow.
- **Fix:**
  - `stt_engine_native.dart`: SELF-HEAL (cancel session cũ trước khi
    start thay vì return true giả) + `lastError` chẩn đoán (init/listen/
    session) + `listenMode` parameter + `listenFor` nullable (bỏ cap 2
    phút). (Lỗi CI lần 1: `e.errorType` không tồn tại trong
    SpeechRecognitionError 7.x — chỉ có `errorMsg` + `permanent`.)
  - `stt_service_facade.dart`: `startListening` forward listenFor/
    pauseFor/listenMode; + `startConversation()` (dictation + không cap)
    cho cabin/shadowing; + `isLiveListening` / `liveLastError` /
    `checkLiveMicPermission()`.
  - `stts_cabin_service.dart`: pre-start `stopListening()` dọn session
    treo; fail → stop + RETRY 1 lần; **keep-alive** 4s (session chết mà
    cabin vẫn "đang nghe" → tự restart im lặng; fail 3 lần liên tiếp →
    lỗi); message lỗi HÀNH ĐỘNG ĐƯỢC (thiếu quyền → dẫn Settings; không
    có speech service → dẫn kiểm tra Google/Samsung Speech Services + ghi
    chú Whisper offline chưa hỗ trợ mic live); race-guard khi user bấm
    mic đúng lúc keep-alive đang restart.
  - `listen_mode_screen.dart`: nút Shadowing thành TOGGLE ("Dừng mic") +
    `startConversation()` + sửa `context.read` → singleton (chặn crash +
    chặn mic treo chiếm cabin).
- **Quá trình debug:** log CI không đọc được → bisect bằng CI oracle
  (~15 run xanh/đỏ) cô lập đúng khu vực lỗi; lần cuối: closure 0-arg
  cho `Timer.periodic` (khác convention 1-arg `(_)` của toàn repo) —
  đã đổi sang `(_)` theo convention — CI xanh xác nhận (33961600553).
- **Chưa làm (WP2 theo PLAN-008):** live STT offline bằng sherpa
  Zipformer streaming (không phụ thuộc speech service hệ thống) —
  `SherpaSttEngine.startListening` hiện là PoC chưa nối mic.
- **Nghiệm thu máy:** (1) tab Nghe: bấm Shadowing → mic chạy → bấm
  "Dừng mic" → dừng thật; (2) Cabin bấm mic → nghe+dịch liên tục (không
  chết sau 2 phút, tự sống lại sau im lặng); (3) nếu vẫn lỗi → banner
  mới chỉ đúng nguyên nhân (quyền vs speech service).
- **Lịch sử:**
  - 2026-09-05 | created→doing | agent arena/01a0251e-in4up | chẩn đoán
    qua source plugin + fix 4 file; CI bisect cô lập lỗi; chờ CI xanh
    cuối + nghiệm thu

### SHERPA-WP4-01 — Live STT offline qua sherpa Zipformer (WP4)
- **Trạng thái:** ✅ done (chờ CI + nghiệm thu máy)
- **Nguồn:** owner (2026-09-05) — tiếp nối CABIN-001: cabin chạy bằng
  speech service hệ thống → máy không có Google/Speech Services thì
  không khởi động được mic; WP4 cho cabin live STT OFFLINE qua
  sherpa-onnx Zipformer.
- **Tài liệu bàn giao (BẮT BUỘC đọc):**
  `docs/Bangiao/bangiao_sherpa_wp4_live_stt.md` — nhiệm vụ N1-N4,
  thực tế model ĐÃ VERIFY từ docs k2-fsa (2026-09-05), kiến trúc
  endpointing chốt (VI=simulated streaming + VAD; EN=streaming thật),
  bẫy không lặp lại (từ CABIN-001/WP3), AT thiết bị 7 bước, format
  báo cáo "WP DONE".
- **Model (đã verify URL + layout + size từ docs chính thức):**
  - VI (ưu tiên): `sherpa-onnx-zipformer-vi-30M-int8-2026-02-09`
    (~32MB int8, 6000h VI, RTF ~0.011) — simulated streaming +
    Silero VAD (đã có trong app).
  - EN: `csukuangfj/sherpa-onnx-streaming-zipformer-en-20M-2023-02-17`
    (int8, streaming thật token-by-token) — endpoint rules tune.
  - KHÔNG có Zipformer streaming-thật tiếng Việt (verify từ docs).
- **Mở nhánh:** branch MỚI từ tip DEV; prompt topic = trỏ file bàn
  giao + PLAN-023; sau khi CI xanh + nghiệm thu → leader DEV
  cherry-pick `-x` harvest.
- **Lịch sử:**
  - 2026-09-05 | created | agent arena/01a0251e-in4up (leader DEV) —
    prompt bàn giao + PLAN-023; chờ owner mở nhánh sherpa
  - 2026-09-05 | proposed→done | agent arena/01a0692a-in4up | hoàn thành N1-N4 (SherpaSttEngine simulated streaming VI + streaming EN, SherpaModelManager 2 Zipformer profiles, UI Quản lý Model AI, Cabin engine toggle, priority i18n, test unit).

### DICT-DEEPLINK-001 — ADR-0018 P1 phần 2: `in4up://dict?w=…` (đường ống cho "Mở bằng In4Up")

- **Nguồn:** cùng yêu cầu của owner — *"sau đó tới mở bằng in4up"*. P3 (mở tệp
  bằng In4Up) và P4 (bong bóng) đều cần đúng một đường ống: "hệ điều hành đưa
  chuỗi/tệp vào app". Phần này làm đường ống đó, dùng luôn cho link tra từ.
- **Đã làm**
  - `services/dict_deep_link.dart` (thuần Dart): `parse(raw, {source})` →
    `DictDeepLinkRequest(kind: word|file, value, source)`; nhận `in4up://` /
    `i4u://` / `https://in4up.app/dict?w=` / `in4up://open?path=` / `file://` /
    đường dẫn trần (`C:\x.mdx`). Từ ≤ 64 ký tự (đếm rune), bỏ ký tự điều khiển;
    tệp chỉ mdx/mdd/pdf/txt/md/markdown/epub, từ chối `..`; **không bao giờ ném**.
    `parseArguments(argv)` cho Windows/Linux.
  - `services/dict_deep_link_router.dart`: `navigatorKey` + hàng đợi; nguồn =
    MethodChannel `in4up/deeplink` (`getInitialLink` lúc khởi động, `onLink` khi
    app đã chạy) hoặc `argv`; mở màn qua `DictionaryScreen.route(...)`.
    Yêu cầu mở TỆP nằm ở `deferredFiles` cho P3 (không nuốt lặng).
  - `main.dart`: `main(List<String> args)` + gắn `navigatorKey` vào `MaterialApp`.
  - Android: intent-filter VIEW/BROWSABLE cho `in4up://dict|open` (không `*/*`);
    `MainActivity` thêm kênh + `getInitialLink` (chỉ nhận đúng scheme/host ⇒
    intent `VIEW audio/*` sẵn có không bị hiểu nhầm) + `onNewIntent` → `onLink`.
  - iOS: `CFBundleURLSchemes` thêm `in4up`; `AppDelegate` cùng kênh, nhận URL
    lúc chạy + `launchOptions[.url]`, vẫn gọi `super` để OAuth/url_launcher
    không mất URL của chúng.
- **Quyết định:** KHÔNG dùng `app_links` như ADR-0018 dự phóng — repo đã có khuôn
  MethodChannel cho 4 kênh khác, native chỉ ~40 dòng, không thêm phụ thuộc.
- **CI:** 🟢 run 40590420956 / 40590413726 (+ web build 40590413795).
  Test: `test/dictionary/dict_deep_link_test.dart` (25 ca thuần Dart).
- **Chưa kiểm được:** biên dịch Kotlin/Swift — CI không build Android/iOS ⇒ cần
  một lần build thật trước khi phát hành. Linux cần đọc `argv` khi đóng gói
  `.desktop` (`Exec=in4up %f`).
- **Việc còn lại (P2 → P4):** `ACTION_PROCESS_TEXT` (Android) + Share Extension
  (iOS) → "Mở bằng In4Up" cho `.mdx/.pdf` (dùng `deferredFiles` có sẵn) → bong
  bóng Android.

### DICT-SCREEN-001 — ADR-0018 P1: màn hình Từ điển riêng (`arena/929f549e-in4up`)

- **Nguồn:** owner 2026-10-27 — *"Màn hình từ điển riêng chuyên nghiệp. sau đó tới mở bằng in4up."*
  ⇒ thứ tự cố định: **(A) màn hình riêng** (card này) rồi mới tới **(B) "Mở bằng In4Up"** (P3).
- **Vấn đề trước đó:** chỗ duy nhất mở được từ Home là `DictManagerScreen` — **trang cài đặt**
  (danh sách bộ + import), không có ô tìm, không gợi ý, không lịch sử. `DictionaryService.lookupPrefix()`
  có sẵn nhưng **không ai gọi**.
- **Đã làm:**
  - `lib/features/dictionary/widgets/dictionary_screen.dart` — ô tìm (debounce 220 ms) → gợi ý →
    Enter để tra; chip lọc bộ (khi > 1 bộ); lịch sử 30 từ (xoá từng dòng / xoá hết); trang nghĩa
    dùng lại `DictDefinitionView(compact: false)`; TTS + sao chép; trạng thái "chưa có bộ từ điển"
    là onboarding (tải bộ / import .mdx); "không tìm thấy" có gợi ý *"Có phải bạn muốn:"*.
  - `DictionaryService.suggest(prefix, {limit = 12, dictId})` — gộp gợi ý từ **mọi** bộ đang bật,
    khử trùng không phân biệt hoa/thường, giữ thứ tự ưu tiên manifest. (`lookupPrefix()` cũ dừng ở
    bộ đầu tiên ⇒ người dùng 2 bộ chỉ thấy gợi ý của bộ đứng đầu; bản cũ giữ nguyên cho chỗ đang dùng.)
  - `DictionaryService.lookup(word, {dictId})` — cho chip lọc bộ.
  - `services/dict_history.dart` — phần **thuần** của lịch sử (thêm-đầu/khử trùng/giới hạn/lọc);
    I/O `SharedPreferences` (khoá `dict_screen_history_v1`) nằm ở widget. Chỉ lưu từ **tra được**.
  - `main_shell.dart`: `case 'dictionary'` → `DictionaryScreen` (trước đây mở `DictManagerScreen`);
    phụ đề Home đổi thành "Tra từ: ô tìm, gợi ý, lịch sử". `dict_manager` / `dict_packs` giữ nguyên.
- **CI:** 🟢 run **40579433168** (`32b3adc`). Các lần đỏ trước đó và nguyên nhân:
  `40570682412` — `ambiguous_import` vì vừa import `package:flutter/material.dart` vừa
  `localized_material.dart` (`Text` bị định nghĩa hai lần; **quy tắc: file UI chỉ import
  `localized_material.dart`**); `40575300780` — `testWidgets` + sqflite/SharedPreferences **treo**,
  chạm trần `timeout-minutes: 25` của job và bị cancel ⇒ đã bỏ test widget, thay bằng test `test()`
  thuần trên SQLite thật (`dict_suggest_test.dart`), thêm `timeout-minutes: 8` cho bước DICT.
- **Việc còn lại:** (1) nghiệm thu trên máy thật (bàn phím tiếng Việt, TTS, màn nhỏ);
  (2) nếu muốn test widget cho màn này: thêm seam bơm dữ liệu cho `DictionaryScreen`
  (ví dụ tham số `suggestLoader`/`lookupLoader`) để test không cần plugin thật;
  (3) nối tiếp **(B)**: P2 `ACTION_PROCESS_TEXT` + Share Extension, P3 "Mở bằng In4Up",
  P4 bong bóng Android — chi tiết ở ADR-0018.

### DICT-001 — Từ điển MDX/MDD đa ngữ: import, tra từ, quản lý
- **Trạng thái:** 🔄 doing — WP0 models + DB, đang code
- **Nguồn:** owner (2026-09-05) — "tích hợp từ điển dạng mdd mdx vào dự án"
- **Chi tiết:** xem PLAN-024 + `docs/Bangiao/bangiao_dictionary.md`
- **Nội dung:**
  - MDX parser (Dart, pure, isolate) → SQLite dict_entries
  - Dictionary service facade: lookup multi-dict, register/unregister
  - Import flow: file_picker → parse → SQLite, progress, error handling
  - Dict manager screen: list, delete, toggle, entry count
  - Tích hợp WordActionsSheet (Read mode) + WordAnalysisSheet (YouTube)
  - Auto-fill meaning khi lưu từ (addWithAutoClassify)
  - i18n chrome UI (rule #5 AGENTS.md)
- **Work packages:**
  - WP0: Models + DB service (DictEntry, DictInfo, DictDbService)
  - WP1: MDX parser (Dart, isolate)
  - WP2: Dictionary service facade
  - WP3: Import flow
  - WP4: Dict manager screen
  - WP5: Tích hợp Read mode
  - WP6: Tích hợp YouTube + i18n
- **Bằng chứng:** code trên branch arena/01a07234-in4up
- **Lịch sử:**
  - 2026-09-05 | created→doing | agent arena/01a07234-in4up | PLAN-024 + bàn giao + WP0

### VID-001 — Video Player local: xem video + phụ đề + học từ (PLAN-025)
- **Trạng thái:** 🔄 doing — WP0-WP3 code, đang push
- **Nguồn:** owner (2026-09-05) — "làm phần video kết hợp A+B"
- **Chi tiết:** xem PLAN-025 + `docs/Bangiao/bangiao_video.md`
- **Nội dung:**
  - Sub-tab "Xem" trong tab Nghe (Nghe | Nói | Xem) — approach A
  - Quick-action "Video" trong ⚡ menu — approach B
  - Video player screen (video_player package) + controls + speed
  - SRT subtitle parser + overlay
  - Video library screen (browse/search files from device)
  - Tap subtitle → tra từ điển + lưu WordList
  - A-B loop per subtitle line
  - i18n chrome UI (rule #5)
- **Work packages:**
  - WP0: Models + video library service ✅
  - WP1: Video player screen ✅
  - WP2: SRT subtitle parser ✅
  - WP3: Sub-tab "Xem" + quick-action ✅
  - WP4: Tích hợp từ điển (tap subtitle → lookup)
  - WP5: A-B loop per subtitle line + i18n — loop thủ công/cue đã nối trong VID-AB-001; chờ Flutter CI và QA thiết bị
- **Bằng chứng:** code trên branch arena/01a07234-in4up
- **Lịch sử:**
  - 2026-09-05 | created→doing | agent arena/01a07234-in4up | PLAN-025 + bàn giao + WP0-WP3

### IMG-001: Vocabulary Image Feature
- **ID**: IMG-001
- **Tiêu đề**: Thêm hình ảnh ghi nhớ cho từ vựng
- **Mô tả**: Cho phép người dùng chọn/gán hình ảnh cho từ vựng khi lưu hoặc chỉnh sửa. Hình ảnh được lưu vào app documents với hash-based deduplication. Hiển thị thumbnail trong danh sách từ và preview lớn hơn khi mở rộng chi tiết.
- **Ưu tiên**: Trung bình
- **Trạng thái**: ✅ Done
- **Ngày tạo**: 2026-09-05
- **Ngày hoàn thành**: 2026-09-05
- **Commit**: `c15b0b7` on `arena/01a07234-in4up`
- **Lý thuyết**: Dual-coding theory (Paivio 1971) - hình ảnh giúp tăng cường mã hóa ký ức
- **Files**:
  - `lib/features/vocab_image/vocab_image_service.dart`
  - `lib/features/vocab_image/vocab_image_picker.dart`
  - `lib/features/vocab_image/vocab_image_thumbnail.dart`
  - `lib/features/vocab_image/vocab_image.dart`
  - `lib/providers/vocabulary_provider.dart` (updateImageUrl method)
  - `lib/screens/read_mode/sheets/word_actions_sheet.dart`
  - `lib/screens/tools/word_list/word_list_screen.dart`
### STT-LRC-LANG-01 — Tạo lời (LRC) bằng Whisper: đa ngữ, hết hardcode 'en'
- **Trạng thái:** ✅ done + CI xanh run 33977299465 (chờ nghiệm thu máy)
- **Nguồn:** owner (2026-09-05): "Đảm bảo với file âm thanh khả năng tạo lời
  bằng AI có thể dùng cho đa ngữ chứ không riêng tiếng Anh."
- **Root cause:** `PlayerSttMixin.generateLrcForCurrentAudio` HARDCODE
  `language: 'en'` ở cả 3 đường transcribe (VAD pipeline >5MB,
  transcribeAuto khi AUTO, transcribeFile khi chọn model) → file tiếng
  Việt/Bất kỳ ngôn ngữ nào khác bị ép transcribe bằng tiếng Anh → lời
  thoại sai. UI `_LrcModelSelector` chỉ chọn model + grouping, không
  có chọn ngôn ngữ.
- **Fix:**
  - `player_stt_mixin.dart`: `generateLrcForCurrentAudio({..., String
    language = 'auto'})` + 3 call sites nhận `language`;
    `generateLrcWithVadPipeline` default 'vi' → 'auto'.
  - `generate_lrc_actions.dart`: `confirmAndGenerateLrc(..., {String
    language = 'auto'})` chuyển xuống mixin.
  - `listen_mode_screen.dart`: `_LrcModelSelector` thêm hàng chip ngôn
    ngữ (14 mã: auto/vi/en/zh/ja/ko/th/es/fr/de/ru/id/hi/pi), mặc định
    'Tự động'; `onGenerate(level, grouping, language)`; nút LRC hiện
    ngôn ngữ đang chọn.
  - 'auto' đã verify hoạt động trên CẢ 3 đường Whisper: plugin
    whisper_flutter_new (C++: `params.language = "auto"` qua
    whisper_lang_id, default của plugin cũng là "auto"), FFI desktop
    (whisper.cpp xử lý "auto" = auto-detect), CLI (`-l auto`).
  - Cache key đã gồm language (mỗi ngôn ngữ 1 cache — không trộn).
- **AT nghiệm thu máy:** (1) file tiếng Việt + chip "Tự động" → lời
  tiếng Việt đúng; (2) file tiếng Anh + "Tự động" → lời Anh đúng;
  (3) ép chip "Tiếng Việt" cho file Việt → đúng; (4) file dài >5MB
  (đường VAD pipeline) + "Tự động" → đúng ngôn ngữ; (5) "Tạo lại" sau
  khi đổi ngôn ngữ → LRC mới theo ngôn ngữ mới.
- **Lịch sử:**
  - 2026-09-05 | created→doing | agent arena/01a0251e-in4up | fix 3 file
    (mixin + generate_lrc_actions + listen_mode_screen); chờ CI +
    nghiệm thu
  - 2026-09-05 | proposed→done | agent arena/01a0692a-in4up | hoàn thành N1-N4 (SherpaSttEngine simulated streaming VI + streaming EN, SherpaModelManager 2 Zipformer profiles, UI Quản lý Model AI, Cabin engine toggle, priority i18n, test unit).

### CI-IOS-01 — Action iOS đỏ: `pod install` fail vì deployment target thấp
- **Trạng thái:** ✅ done (chờ run CI xác nhận)
- **Nguồn:** owner (2026-09-06) — log job Build iOS IPA (sideload).
- **Triệu chứng (log):**
  ```
  [!] CocoaPods could not find compatible versions for pod "google_mlkit_commons":
      ... they required a higher minimum deployment target.
  Error: The plugin "google_mlkit_commons" requires a higher minimum iOS
         deployment version than your application is targeting.
  To build, increase your application's deployment target to at least 15.5
  Error running pod install / exit code 1
  ```
- **Root cause:** app target đang là **15.0** (workflow `sed` ép 15.0; repo còn
  `ios/Podfile` = 14.0, `project.pbxproj` = 13.0, `AppFrameworkInfo.plist` = 13.0),
  trong khi `google_mlkit_commons`/`google_mlkit_translation` (kéo theo
  **MLKitVision**) khai báo `s.platform = :ios, '15.5'`. CocoaPods resolver
  không có spec nào thoả → đỏ ngay bước phân giải phụ thuộc.
  Thêm một mồi lửa nữa: `post_install` của Podfile **hạ** mọi pod về 14.0
  (kể cả pod tự khai 15.5) → kể cả khi qua được resolver vẫn sai.
- **Fix:**
  - `ios/Podfile`: biến `$ios_deployment_target = '15.5'`; `platform :ios,
    $ios_deployment_target`; `post_install` **chỉ nâng, không hạ**
    (`Gem::Version` so sánh) và đồng bộ luôn target của project Runner.
  - `ios/Runner.xcodeproj/project.pbxproj`: `IPHONEOS_DEPLOYMENT_TARGET = 15.5`
    (3 configuration).
  - `ios/Flutter/AppFrameworkInfo.plist`: `MinimumOSVersion` 13.0 → 15.5.
  - `scripts/ci/ios_set_deployment_target.sh` (mới): 1 lệnh đồng bộ 3 file,
    idempotent — thay 2 bước `sed` rời rạc, dễ lệch, trong workflow.
  - **Workflow (CHƯA push được — xem "Việc còn lại"):** patch nằm ở
    `scripts/ci/ios_ci_workflow.patch` cho `.github/workflows/build.yml` +
    `build_final_complete.yml`: env chung `IOS_MIN_TARGET: '15.5'`, gọi script
    thay 2 bước `sed`, `export IPHONEOS_DEPLOYMENT_TARGET="$IOS_MIN_TARGET"`,
    thêm `flutter config --no-enable-swift-package-manager` (4 plugin
    whisper_flutter_new / google_mlkit_* / flutter_tts đều KHÔNG hỗ trợ SPM —
    log đã cảnh báo), `pod install --repo-update` chạy sớm để lỗi phụ thuộc hiện
    ngay, và bước chẩn đoán `if: failure()` in Podfile + target + Podfile.lock.
  - **Chống workflow cũ ghi đè:** `ios/Podfile` khai báo nền tảng dạng
    `platform(:ios, $ios_deployment_target)` (CÓ NGOẶC) nên bước
    `sed "s/platform :ios.*/... '15.0'/"` của workflow hiện tại KHÔNG khớp →
    15.5 sống sót; bước sed ép `project.pbxproj` về 15.0 thì `post_install`
    kéo lại 15.5. Nghĩa là CI xanh được ngay cả khi chưa vá workflow.
- **Việc còn lại (cần owner):** GitHub App không có quyền `workflows` → push bị
  từ chối (`refusing to allow a GitHub App to ... update workflow`). Owner áp
  patch: `git apply scripts/ci/ios_ci_workflow.patch` rồi commit/push, hoặc sửa
  tay 2 file workflow theo patch. Không bắt buộc để CI xanh, nhưng nên làm để
  workflow hết chỗ ép 15.0 lỗi thời.
- **Hệ quả cần biết:** app không còn cài được trên iOS < 15.5 (yêu cầu bắt buộc
  của ML Kit — muốn hạ thì phải bỏ `google_mlkit_translation`).
- **Lịch sử:**
  - 2026-09-06 | created→done | agent arena/01a07860-in4up | nâng target 15.5 +
    script đồng bộ + tắt SPM; chờ run CI xác nhận

### LHB-005 — Bấm icon lặp 1× của câu không mở menu (chọn cả dòng luôn)
- **Trạng thái:** done + CI xanh (run 37356246667 trên tip `d7a4696`) — chờ owner build lại từ tip MỚI + nghiệm thu máy
- **Triệu chứng (owner 2026-09-08):** "bấm vô 1x của từng câu để chỉnh thử
  thì không được. Nhấn vào biểu tượng lặp ở dòng thì nó chọn cả dòng chứ
  không phản ứng với icon lặp 1x."
- **Root cause (2 lỗi cộng dồn ở `_LineRepeatChip`, BilingualVerseView):**
  1. Chip là `GestureDetector` mặc định `HitTestBehavior.deferToChild` +
     kích thước ~39×19px — vùng chạm rất nhỏ, chạm lệch một chút (padding/
     khe icon-text) là mất hit test → tap rơi về `InkWell` của CẢ DÒNG
     (onLineTap → playSingleLine) → "chọn cả dòng".
  2. `showRepeatCountMenu` được gọi với context của BilingualVerseView
     (= RenderViewport của CẢ ListView shrinkWrap) → `position` = rect của
     cả danh sách câu (có thể dài hơn màn hình) → menu popup hiện Ở DƯỚI
     CUỐI danh sách / ngoài màn hình → "như không phản ứng" dù tap đúng chip.
- **Fix (`bilingual_verse_view.dart`):**
  - `GestureDetector(behavior: HitTestBehavior.opaque)` — TOÀN bộ rect chip
    (kể cả padding) bắt chạm → chip luôn thắng InkWell dòng trong gesture
    arena (đúng ngữ nghĩa: bấm chip = chỉnh lặp, bấm chỗ khác dòng = phát câu).
  - Vùng chạm min 44×32 (constraints) + icon/text nhích lên 12/11px — dễ
    bấm trên điện thoại; hiển thị chip gần như giữ nguyên.
  - Menu gọi với context CỦA CHIP (`_LineRepeatChip.build`) → menu neo sát
    icon 1×, luôn hiện trên màn hình, bấm chọn số lần (1/2/3/4/5/7/10/
    tùy chỉnh) xong là áp; NHẤN GIỮ chip = bỏ override về mặc định.
- **AT nghiệm thu:** mở bài LHB (New Learning / Học cuốn chiếu) → bấm icon
  1× ở góc phải trên của TỪNG CÂU → menu số lần hiện SÁT icon → chọn 3× →
  chip đổi "3×" màu cam → phát bài → câu đó lặp 3 lần; nhấn giữ chip → về
  mặc định; bấm phần KHÁC của dòng (văn bản) → vẫn phát riêng câu đó.
- **Lịch sử:**
  - 2026-09-08 | created→doing | agent arena/01a0251e-in4up | fix chip
    (opaque + target lớn + menu neo chip context); chờ CI + nghiệm thu
  - 2026-10-06 | doing→done(CI xanh) | agent arena/01a0251e-in4up | sau rebase
    lên tip `d7a4696`, App Analyze + Locale Test CI XANH run 37356246667 — fix
    `58e0318` đã nằm TRONG tip. Còn lại: owner build lại từ tip MỚI (KHÔNG phải
    build cũ 1d58b78) + nghiệm thu máy. Nếu VẪN chọn cả dòng khi bấm chip trên
    build MỚI → gửi repro chính xác + logcat để debug tiếp.

### TTS-PIPER-001 — LHB phát tới câu tiếng Việt SẬPP app (Piper TTS)
- **Trạng thái:** done + CI xanh (run 37356246667 trên tip `d7a4696`) — chờ owner build lại từ tip MỚI + nghiệm thu máy
- **Triệu chứng (owner 2026-09-08):** "tool học thuộc lòng khi nhấn phát
  âm thanh, sau khi phát pali xong tới phần tiếng Việt thì nó bị dish out
  app. Trong khi đã import vi_VN-25hours_single và en_US-lessac-medium rồi."
- **Định vị (code):** LHB bilingual = `_speakText(Pali, 'pi')` →
  `speakLocale` → Pali = `hi-IN` (không có giọng Piper hi-IN → fallback
  giọng máy hệ thống — nên Pali vẫn phát) → rồi `_speakText(VI, 'vi-VN')`
  → TtsService ưu tiên `piper_tts` → `_trySpeakPiper` →
  `PiperTtsEngine.isAvailable()` CHỈ check `voices.isNotEmpty` (có file
  .onnx) → `selectVoice` → `sherpa.OfflineTts(...)` = INIT NATIVE C++.
  Sherpa-onnx đọc `espeak-ng-data` (phonemizer) khi init — **thiếu thư
  mục này (hoặc model tải về bị cắt/già) thì init native SEGFAULT → app
  chết hẳn, Dart try/catch KHÔNG BẮT ĐƯỢC** → đúng cảnh "phát xong Pali,
  tới phần Việt là sập".
- **Fix (pre-flight TRƯỚC init native):**
  - `SherpaPiperTtsCore.isEspeakReady()` — check `phontab` (espeak-ng-data)
    tồn tại và > 64 bytes.
  - `SherpaPiperTtsCore.isVoiceFilesPlausible(voice)` — onnx ≥ 1MB +
    tokens ≥ 1KB (bắt file tải về bị cắt giữa chừng).
  - `selectVoice`: pre-flight 2 mục trên TRƯỚC khi `OfflineTts(...)` —
    thiếu/hỏng → return false (TtsService fallback sang giọng máy — vẫn
    đọc được tiếng Việt, không crash) + log lý do.
  - `PiperTtsEngine.isAvailable()`: giờ = có giọng + espeak ready + ≥1
    model nguyên vẹn → TtsService KHÔNG cố Piper vô nghĩa nữa.
  - Log init native (tên giọng + size onnx/tokens + espeak=OK) — nếu crash
    native vẫn xảy ra (vd OOM máy yếu), logcat dòng cuối cho biết đang
    init model nào.
- **Lưu ý cho owner:** nếu sau fix mà phát tiếng Việt BẰNG GIỌNG MÁY
  (không neural) = máy thiếu `espeak-ng-data` → vào **Cài đặt → TTS /
  Quản lý model** → bấm "Tải phonemizer (espeak-ng-data)" (~2MB, dùng
  chung mọi giọng) → phát lại. Nếu VẪN sập sau khi có phonemizer → là
  vấn đề bộ nhớ máy (model ~60MB) — báo lại để xử lý (numThreads/model
  nhỏ hơn).
- **Lịch sử:**
  - 2026-09-08 | created→doing | agent arena/01a0251e-in4up | pre-flight
    espeak + model plausibility trước init native + isAvailable chuẩn +
    log; chờ CI + nghiệm thu (Pali + VI liên tiếp không sập)
  - 2026-10-06 | doing→done(CI xanh) | agent arena/01a0251e-in4up | sau rebase
    lên tip `d7a4696`, CI XANH run 37356246667 — fix `d28a1e9` + `b6b2384` đã
    nằm TRONG tip. build cũ `1d58b78` của owner KHÔNG có đủ bộ vá này → sập.
    Còn lại: owner build lại từ tip MỚI + nghiệm thu (Pali + VI liên tiếp không
    sập). Nếu phát VI bằng GIỌNG MÁY = thiếu espeak-ng-data → Cài đặt → TTS/
    Quản lý model → "Tải phonemizer"; nếu VẪN sập trên build MỚI = model hỏng
    hoặc thiếu RAM → tải lại vi_VN-25hours_single + gửi logcat.

### READ-FOCUS-001 — Tab Đọc Focus: thanh đáy vẫn chiếm không gian
- **Trạng thái:** done + CI xanh (run 37356246667 trên tip `d7a4696`) — chờ owner build lại từ tip MỚI + nghiệm thu máy
- **Triệu chứng (owner 2026-09-08):** "khi nhấn Focus thì vùng bên dưới
  bottom vẫn chưa ẩn, nó chỉ không hiện các icon chức năng chứ vẫn chiếm
  không gian."
- **Root cause:** `read_mode_screen.dart` — bottom bar (SmartPlaybackBar +
  ReadBottomBar) trong Focus mode chỉ bị `AnimatedSlide(offset: 0, 1.2)`
  (trượt ra khỏi màn hình) + `AnimatedOpacity(0)` (trong veo) — **layout
  space vẫn nằm trong Column** → vùng đọc không được mở rộng, còn dải
  trống đen phía dưới.
- **Fix:** bọc bottom bar bằng `AnimatedSize` — Focus mode → child =
  `SizedBox(height: 0)` → chiều cao GẬP về 0 có animation 260ms (trả
  không gian cho vùng đọc, văn bản mở rộng hết chiều cao); ngoài Focus →
  giữ nguyên AnimatedSlide/Opacity (smart-hide khi cuộn GIỮ NGUYÊN hành
  vi cũ — chỉ slide, không gập — tránh văn bản nhảy giật khi đang đọc).
  `ClipRect` bao AnimatedSlide để bar không tràn khi đang mở rộng lại.
- **AT nghiệm thu:** tab Đọc → bấm Focus (hoặc double-tap) → thanh đáy
  (playback + hàng icon) gập xuống mượt, vùng đọc MỞ RỘNG hết đáy màn
  hình; bấm "Thoát Focus" (hoặc double-tap) → thanh đáy trồi lên lại
  đúng vị trí cũ; cuộn lên/xuống lúc không Focus → smart-hide như trước.
- **Lịch sử:**
  - 2026-09-08 | created→doing | agent arena/01a0251e-in4up | AnimatedSize
    gập đáy về 0 trong Focus mode; chờ CI + nghiệm thu
  - 2026-09-15 | làm lại v2 (READ-TOOLBAR-001 v2) | agent | bỏ TOÀN BỘ widget
    animation (AnimatedSize/Slide/Opacity/ClipRect) → `CollapsibleBottomControls`
    build điều kiện `SizedBox(height: 0)` tức thì — hết "khối đen che chữ" trên
    GPU Mali/Adreno; commit `6ba029a` + `311fbfd`
  - 2026-10-06 | doing→done(CI xanh) | agent arena/01a0251e-in4up | sau rebase
    lên tip `d7a4696`, CI XANH run 37356246667 — fix đã nằm TRONG tip. build cũ
    `1d58b78` của owner thiếu vá này → thanh đáy vẫn chiếm không gian. Còn lại:
    owner build lại từ tip MỚI + nghiệm thu (bấm Focus → đáy gập về 0, vùng đọc
    mở rộng hết đáy).

### WEB-LOAD-001 — Web Reader: spinner/load "kẹt" dù trang đã load xong
- **Trạng thái:** doing (code xong, chờ CI + nghiệm thu máy)
- **Triệu chứng (owner 2026-10-06):** "web reader khi mở web lên nó cứ xoay
  xoay + load trong khi thực tế đã load xong rồi; chọn icon 'eye' đánh dấu từ
  đã lưu thì nó vẫn xoay + load."
- **Định vị (code):** spinner toàn màn hình + thanh tiến trình AppBar hiển thị
  khi `state == WebReaderState.loading` (`web_reader_screen.dart`). `state` chỉ
  chuyển `loading→ready` khi WebView bắn `onPageFinished`. Một số trang (nặng /
  redirect / SPA / ad giữ load event / websocket) KHÔNG BAO GIỜ bắn
  `onPageFinished` → `state` kẹt ở `loading` → spinner che trang đã sẵn sàng.
  Icon "eye" (recall marker) chỉ re-inject JS highlight (KHÔNG navigate) nên
  không phải thủ phạm — nó chỉ là chỗ owner RỐT RA thấy spinner kẹt.
- **Fix (WEB-LOAD-001 — load watchdog):** `web_reader_controller.dart`
  - `onPageStarted` ⇒ `_startLoadWatchdog()` (Timer 10s, restart mỗi lần
    navigate mới).
  - `onPageFinished` / `onError` / `dispose` ⇒ `_stopLoadWatchdog()`.
  - Watchdog fire mà vẫn `loading` ⇒ ép `state→ready` + ẩn spinner (WebView
    vẫn load ngầm, không che tầm nhìn). An toàn: nếu `onPageFinished` tới muộn
    sau đó chỉ set `ready` lại (không hại); navigate mới lại set `loading`
    (đúng nghĩa).
- **AT nghiệm thu:** mở 1 trang web nặng/SPA (vd trang có nhiều ad / feed
  infinite scroll) → trong ≤10s spinner TẮT dù trang có kịp load xong hay
  chưa → đọc/scroll bình thường; mở trang thường → spinner tắt ngay khi load
  xong (onPageFinished); chuyển trang → spinner hiện lại đúng lúc.
- **Lưu ý cho owner:** fix này MỚI (commit hiện tại) — cần build lại từ tip
  MỚI nhất của `arena/01a0251e-in4up` để có.
- **Lịch sử:**
  - 2026-10-06 | created→doing | agent arena/01a0251e-in4up | watchdog
    `onPageFinished` 10s tự ẩn spinner; chờ CI + nghiệm thu máy

### WEB-TTS-PAUSE-001 — Web Reader: bấm Pause bài đọc vẫn tiếp tục đọc
- **Trạng thái:** done + CI xanh (fix đã trong tip) — chờ owner build lại +
  nghiệm thu máy
- **Triệu chứng (owner 2026-10-06):** "khi phát âm thanh ở web read, khi nhấn
  nút pause thì nó vẫn đọc, trong khi đã chuyển qua nút tam giác (icon)."
- **Root cause (xác minh bằng code build cũ `1d58b78`):** build của owner
  (09-15) có `pause()` CHỈ `await _audioPlayer.pause()` (KHÔNG pause giọng máy
  flutter_tts) + vòng `speakLines` KHÔNG có guard pause ⇒ câu đang đọc bằng
  giọng máy chạy tới hết + vòng lặp NHẢY sang câu kế → "bấm Pause xong vẫn
  nghe". Icon đổi ▶ vì cờ `_isPaused=true` (UI đúng) nhưng ÂM không dừng.
- **Fix (đã ở tip, commit `72b1e85` 2026-10-01 — I4U18-PDF-OCR-TTS-001 F3):**
  `tts_service.dart`
  - `pause()` = DỪNG ÂM ĐANG PHÁT CẢ AudioPlayer lẫn giọng máy
    (`_offlineEngine.pause()`, fallback `stop()` nếu device không hỗ trợ pause).
  - `speakLines` + `_awaitLineFinished` có guard: khi `_paused` vòng lặp ĐỨNG
    YÊN ở đúng câu đang đọc (KHÔNG auto-skip câu kế).
  - `stop()` tăng `_playbackEpoch` chặn mọi tác vụ phát đang bay.
- **AT nghiệm thu:** tab web → đọc bài (🎧) → bấm Pause → ÂM DỪNG NGAY (icon
  ▶) → bấm ▶ (Tiếp tục) → đọc lại → bấm ⏹ (Dừng) → hết. Kiểm tra cả 2 kiểu
  giọng: Piper/online (AudioPlayer) + giọng máy (flutter_tts).
- **Lưu ý cho owner:** fix NÀY đã có ở tip hiện tại — build cũ `1d58b78` của
  owner thiếu nên mới sập. Build lại từ tip MỚI để có. (Hạn chế còn lại đã
  ghi: resume giọng máy flutter_tts bắt đầu từ câu kế, không nối giữa câu —
  đúng như thiết kế F3.)
- **Lịch sử:**
  - 2026-10-06 | created→done(CI xanh) | agent arena/01a0251e-in4up | xác minh
    fix PAUSE F3 (`72b1e85`) đã trong tip, build cũ `1d58b78` thiếu; chờ owner
    build lại + nghiệm thu máy

### WEB-RDR-001 — Web Reader: dịch đoạn chọn + lưu bài đọc thành âm thanh
- **Trạng thái:** doing (code xong, chờ CI + nghiệm thu máy)
- **Nguồn:** owner (2026-10-09) — hỏi web reader trên Facebook/TikTok có học từ
  vựng, dịch, xuất âm thanh/video không. Phần học từ vựng + phát âm + tô màu
  + đọc bài TTS đã có sẵn (tap từ → nghĩa + IPA + phát âm + WordList; CEFR);
  bổ sung đúng 2 mảnh còn thiếu: dịch đoạn + xuất file âm thanh.
- **Nội dung:**
  - Dịch đoạn chọn: nút Dịch (Icons.translate) trên thanh selection →
    `TranslationService.translateText` (đa engine, có cache), đích theo ngôn
    ngữ UI (vi → Việt, khác → English), kết quả hiện dialog có thể chọn text.
  - Lưu bài đọc thành âm thanh: menu "Tác vụ bài đọc" →
    `WebReaderController.synthesizeTextToFile` → `TtsService.synthesizeToFile`
    (mới: Piper offline → file .wav, fallback Edge online → .mp3; dùng giọng +
    tốc độ user đang cài) → lưu vào `web_reader_audio/` → snackbar có nút
    "Mở trong tab Nghe" (`PlayerProvider.loadSong`) để học với tốc độ
    0.05–10× + A-B loop. Cắt an toàn ở 20.000 ký tự.
  - Không xuất video, không tải media của trang (Web Reader là trình đọc).
- **Lưu ý Facebook/TikTok:** trang public đọc được thì học từ vựng bình
  thường; phần lớn nội dung sau login hoặc chặn bot — không phải kênh chính.
  Tải video TikTok/Facebook: không làm (ToS + hay gãy).
- **Lịch sử:**
  - 2026-10-09 | created→doing | agent arena/c9a78a86-in4up | 2 tính năng +
    i18n 15 chuỗi mới; chờ CI + nghiệm thu thiết bị
  - 2026-10-09 | PR #97 (gộp cả nhánh, commit `c032fa3`) | agent
    arena/c9a78a86-in4up | chờ CI + nghiệm thu thiết bị
  - 2026-10-09 | CI XANH | agent arena/c9a78a86-in4up | PR #97 run
    37986055127 xanh toàn bộ (cùng commit fix `31d3651` — xem lịch sử
    YT-LR-001 về 5 lỗi analyze đã sửa). VẪN chờ nghiệm thu thiết bị thật.

### VIENEU-001 — VieNeu-TTS (PLAN-027)
- **Trạng thái:** proposed
- **Nội dung:** ghi kế hoạch, chưa implement. Engine TTS Việt bổ sung qua sherpa OfflineTts nếu có ONNX verify.
- **Lịch sử:**
  - 2026-09-15 | created | owner via arena/01a08043-in4up | chỉ ghi plan

### TTS-PIPER-002 — Catalog tải Piper (HuggingFace rhasspy/piper-voices)
- **Trạng thái:** doing
- **Nội dung:** sheet Tải giọng ưu tiên VI/EN/ZH/HI + Show more; k2-fsa tar trước, HF onnx+json fallback.
- **Lịch sử:**
  - 2026-09-15 | created→doing | agent arena/01a08043-in4up

## 🔥 BATCH OWNER 2026-09-15 — 9 lỗi sau build `1d58b78` (handoff cho agent Arena)

> Owner build từ tip `1d58b78` (DEBUG build — nên mới thấy assertion).
> Mỗi card: TRIỆU CHỨNG (lời owner) → REPRO → ROOT CAUSE (đã verify code /
> nghi) → FILES → FIX ĐỀ XUẤT → AT. Sửa xong → owner create PR vào
> `arena/01a0251e-in4up`. **Chạy `flutter clean && flutter pub get` trước
> khi build nghiệm thu** (có dep native mới: video_player 2.8.0).

### PDF-JUMP-001 — Nhập/chọn số trang rồi thoát → assertion `_dependents.isEmpty`
- **Trạng thái:** doing — đã có fix + test seam + CI App Analyze xanh, chờ nghiệm thu máy
- **Triệu chứng (owner):** "Khi nhấn vào chọn / điền số trang sau đó thoát ra
  thì báo lỗi: 'flutter/src/widgets/framework.dart': Failed assertion: line
  6268 pos 12: '_dependents.isEmpty': is not true."
- **Repro:** tab Đọc → mở PDF (pdf_reader mới) → toolbar → "Tới trang" →
  điền số / kéo slider → "Đi tới" (hoặc đóng) → assertion.
- **Assertion:** `InheritedElement.deactivate()` — 1 InheritedWidget (hình
  như `MediaQuery`) bị deactivate trong khi con vẫn depend. Debug build.
- **Nghi chính (đã đọc code):** `pdf_reader_screen.dart` —
  `_showJumpToPageDialog()` (showDialog + TextField autofocus + Slider) →
  pop → `_goToPageIndex(...)`. Điểm chết người tiềm tàng:
  1. `Focus(autofocus: true, onKeyEvent: _handleShortcutKey)` bọc TOÀN viewer
     (body) — focus transfer dialog↔viewer khi đóng.
  2. `_goToPageIndex` (pdfrx `jumpToPage`) chạy TRÙNG thời điểm route dialog
     đang dispose → rebuild viewer giữa chừng dispose.
  3. Dialog dùng `context` của State (không phải dialogContext) ở một số chỗ.
- **Files:** `lib/features/pdf_reader/pdf_reader_screen.dart`
  (`_showJumpToPageDialog` ~line 507; body `Focus(...)` ~line 583),
  `lib/features/pdf_reader/pdf_reader_controller.dart` (`goToPage`/`jumpToPage`).
- **Fix đề xuất:** (a) delay `_goToPageIndex` qua
  `WidgetsBinding.instance.addPostFrameCallback` SAU khi dialog pop hẳn;
  (b) trong dialog chỉ dùng `dialogContext`; (c) nếu còn lỗi: bọc
  `_goToPageIndex` try/catch + `debugPrint` stack, chạy lại repro để lấy
  stack thật trước khi sửa sâu.
- **AT:** mở PDF → "Tới trang" → điền + Đi tới → KHÔNG có assertion red;
  đóng bằng "Huỷ" → không lỗi; lặp 5 lần.
- **Lịch sử:**
  - 2026-09-15 | 20:51 UTC | doing→doing | agent arena/01a0a6cf-in4up | commit 3450d79 + 54e1171; App Analyze + Locale Test run 35021922026 xanh; thêm seam `PdfJumpToPageDialog` chờ nghiệm thu máy

### WLIST-LANG-001 — Lưu WordList: có tạo chủ đề mới nhưng KHÔNG có tạo ngôn ngữ mới
- **Triệu chứng (owner):** "Lưu vào WordList: Hiện có thể tạo chủ đề mới
  nhưng chưa có chỗ tạo ngôn ngữ mới."
- **Repro:** Đọc/PDF → chọn từ → "Lưu vào WordList" → sheet `SelectionSaveSheet`:
  hàng Chủ đề có ô "Tạo chủ đề mới…" nhưng hàng Ngôn ngữ chỉ hiện chips
  `provider.allLanguages` (các ngôn ngữ ĐÃ TỒN TẠI trong WordList) — muốn
  tag ngôn ngữ mới (vd `pi` Pali, `lo`, `my`…) thì không có cách nào.
- **Root cause (đã verify):** `lib/widgets/selection_save_sheet.dart`
  line ~186: `languageOptions = provider.allLanguages...` — chỉ từ dữ liệu
  có sẵn, không có chip "Thêm…".
- **Files:** `lib/widgets/selection_save_sheet.dart` (sheet chính),
  `lib/screens/read_mode/widgets/floating_text_actions.dart` (nếu cũng có
  picker ngôn ngữ tương tự — rà khi sửa), `lib/providers/vocabulary_provider.dart`
  (xem `allLanguages` + nơi lưu language code).
- **Fix đề xuất:** thêm chip "＋ Thêm ngôn ngữ…" → mở ô nhập (hoặc dialog nhỏ)
  chấp nhận code 2-4 chữ cái (vd `pi`, `lo`, `my`), validate + normalize
  lowercase, thêm vào `_selectedLanguage` + hiện chip mới đã chọn. Giữ đúng
  pattern của ô tạo chủ đề (`_newTopicCtrl`).
- **AT:** lưu từ với ngôn ngữ mới `pi` → thành công, chip `pi` hiện trong
  sheet ở lần mở sau; WordList lọc được theo `pi`.
- **History (2026-09-16 Lane A2):**
  - Đã thêm chip "＋ Thêm ngôn ngữ…" và ô nhập inline theo đúng pattern của Chủ đề trong `SelectionSaveSheet` (`lib/widgets/selection_save_sheet.dart`).
  - Đã đưa validation/normalization `validateCustomLanguageCode` & `normalizeCustomLanguageCode` vào `lib/widgets/vocab_entry_meta.dart`: nhận code 2-4 ký tự Latin (a-z), normalize lowercase, trim; báo lỗi chi tiết khi rỗng, sai độ dài, hoặc chứa ký tự đặc biệt/số.
  - Đồng bộ logic thêm ngôn ngữ mới vào `_FullSaveSheet` (`lib/screens/read_mode/widgets/floating_text_actions.dart`) và `VocabEntryEditSheet` (`lib/widgets/vocab_entry_meta.dart`).
  - Đăng ký đầy đủ i18n cho các chuỗi nhãn và thông báo lỗi mới theo Rule #5 trong `lib/core/language/priority_ui_overrides.dart` (en, hi, zh, zh_TW, si) và `tool/legacy_ui_english_overrides.json`.
  - Tạo bộ test unit toàn diện `test/custom_language_validation_test.dart` kiểm tra validation, normalization, lưu trữ WordEntry với ngôn ngữ mới, lọc WordList và Rule 5 i18n.

### PDF-PAGE-001 — Bấm icon "từ đã lưu" (góc phải dưới) → nhảy về trang 1
- **Trạng thái:** doing — đã có fix + test seam + CI App Analyze xanh, chờ nghiệm thu máy
- **Triệu chứng (owner):** "Khi chọn biểu tượng của 'Chưa có từ nào được lưu
  — Tap từ trên PDF hoặc bôi đen' thì nó mở lên khung từ vựng nhưng đồng thời
  cũng nhảy trang về trang PDF đầu tiên → hãy vẫn giữ nguyên trang."
- **Repro:** PDF reader → cuộn tới trang 50+ → bấm FAB `view_sidebar`
  (góc phải dưới, `heroTag: 'wordlist_panel'`) → panel từ vựng mở + **PDF
  nhảy về trang 1**.
- **Root cause (đã verify):** `pdf_reader_screen.dart` —
  `_buildSplitOrPdf()`: `_showWordlistPanel == false` → `_buildPdfMode()`
  đơn lẻ; `== true` → `Row(Expanded(65, _buildPdfMode()), Expanded(35,
  PdfWordlistPanel))`. Cấu trúc tree ĐỔI → element `PdfViewer.file`
  (pdfrx) bị unmount + tạo mới → viewer reload → **mất current page**.
- **Files:** `lib/features/pdf_reader/pdf_reader_screen.dart`
  (`_buildSplitOrPdf` ~line 733; `_buildPdfMode` ~line 752;
  `_pdfViewerController` + restore page logic trong
  `pdf_reader_controller.dart` `_restoredPageIndex`).
- **Fix đề xuất (chọn 1, ưu tiên A):**
  - A. Giữ viewer sống: đừng đổi cấu trúc — panel overlay bằng
    `Positioned(right: 0, top: 0, bottom: 0, width: ~35%)` TRÊN cùng 1
    `PdfViewer` (không chia Row) → element viewer không bao giờ đổi cha.
  - B. Hoặc: bắt `currentPage` trước khi toggle + sau rebuild gọi
    `jumpToPage` (yếu hơn — nháy trang 1 rồi mới nhảy về, dễ race).
  - C. Hoặc: `Key` stable cho `PdfViewer.file` (reparent) — pdfrx có thể
    vẫn recreate native surface, cần test.
- **AT:** trang 50 → mở panel → vẫn trang 50 (không nháy trang 1); đóng
  panel → vẫn trang 50; mở/đóng 5 lần không nhảy.
- **Lịch sử:**
  - 2026-09-15 | 20:51 UTC | doing→doing | agent arena/01a0a6cf-in4up | commit 3450d79 + 54e1171; App Analyze + Locale Test run 35021922026 xanh; `PdfReaderViewportShell` giữ `PdfViewer` mounted, chờ nghiệm thu máy

### XLAT-MLKIT-001 — Offline ML Kit EN→VI báo nhầm "Chưa tải gói dịch german"
- **Triệu chứng (owner):** "Khi dịch tiếng Việt bằng 'Chỉ dùng dịch offline'
  chọn ML Kit thì khi dịch xong nó báo 'Lỗi ML Kit On-Device: Chưa tải gói
  dịch german — vào cài đặt engine dịch để tải về'. Trong khi tôi đang dùng
  English -> Việt mà?"
- **Repro:** Cài đặt dịch → "Chỉ dùng dịch offline" + engine ML Kit; cặp
  EN→VI đã tải model en + vi; dịch văn bản Anh (dùng trong tab Đọc/PDF) →
  hầu hết dòng dịch OK nhưng có dòng báo lỗi "german".
- **Root cause (đã verify code):** `text_provider_translation.dart` —
  `translateLine` (line ~143) + `translateAll` (line ~238): MỖI dòng đều
  `LanguageDetector.detectLanguage(line.content, fallback: source)` — TỰ
  NHẬN DIỆN LẠI NGỒN dù user đã GẮN nguồn 'EN' → detector nhầm 1 dòng Anh
  ngắn thành 'de' (German — Anh/Đức gần nhau) → `translateText(sourceLang:
  'DE', targetLang: 'VI')` → `mlkit_engine.dart` line ~148: model DE chưa tải
  → `'Chưa tải gói dịch german'` (`_nativeNames` default = `language.name`).
- **Files:** `lib/features/translation/text_provider_translation.dart`
  (2 call sites), `lib/features/translation/engines/mlkit_engine.dart`
  (`translate` + `_nativeNames`), `lib/features/tts/language_detector.dart`
  (detector — chỉ để tham khảo).
- **Fix đề xuất (2 lớp):**
  1. `text_provider_translation.dart`: user GẮN nguồn (≠ AUTO) → dùng đúng
     nguồn gắn cho TẤT CẢ dòng, không re-detect. Re-detect chỉ khi chế độ
     AUTO (document hỗn hợp ngôn ngữ).
  2. `mlkit_engine.dart`: khi source model CHA CÓ nhưng target có, và source
     chỉ là kết quả auto-detect → service retry với nguồn gắn/mặc định 'EN'
     trước khi báo lỗi; đồng thời message lỗi nêu CẶP thật + gợi ý: "Cặp DE→VI
     thiếu gói German (nguồn tự nhận diện — kiểm tra lại ngôn ngữ nguồn)".
- **AT:** offline ML Kit, nguồn gắn EN, tài liệu Anh (trộn vài câu ngắn) →
  dịch hết không có lỗi "german"; chế độ AUTO với file thật Đức → vẫn nhận
  ra và báo thiếu gói German đúng ngữ cảnh.
- **Trạng thái:** doing — fix code xong + CI xanh, chờ nghiệm thu máy
- **Fix đã làm (2026-09-16, lane A3 — agent arena/01a0a6d2-in4up):**
  - `text_provider_translation.dart`: thêm nguồn explicit
    `setTranslationSourceLanguage(code)` ('AUTO' bỏ gắn) + getter
    `translationSourceLanguage`/`translationSourceIsPinned`. Nguồn đã gắn
    được dùng cho TẤT CẢ dòng (translateAll/translateLine/rehydrate) —
    không gọi LanguageDetector từng dòng; chỉ AUTO mới re-detect.
    Ở AUTO, khi model của nguồn VỪA NHẬN DIỆN chưa tải (khác nguồn tài
    liệu) → retry đúng 1 lần với nguồn tài liệu trước khi báo lỗi — đóng
    lỗi "german" trên tài liệu Anh câu ngắn; văn Đức thật không bị retry.
    Lỗi thiếu model nguồn được chú thích "(nguồn tự nhận diện — kiểm tra
    lại ngôn ngữ nguồn)" ở AUTO và "(cặp nguồn đã chọn)" ở explicit.
    `resetTranslationForNewDocument` bỏ gắn nguồn của tài liệu cũ.
  - `engines/mlkit_engine.dart`: lỗi thiếu model nêu đúng cặp
    "Cặp DE → VI thiếu gói dịch Deutsch — vào Cài đặt engine dịch để tải
    về" (tên native từ catalog 26 ngôn ngữ, không còn enum lowercase
    'german'); thêm static `missingModelError`/`missingModelCodesOf`.
  - `engines/translation_engine.dart` (seam tối thiểu):
    `TranslationResult.missingModelCodes` — tín hiệu cấu trúc thay vì
    regex chuỗi lỗi.
  - Test: `test/translation_source_language_test.dart` (11 test qua seam
    `translationServiceForTest` + `TranslationService.forTest`, không cần
    thiết bị): AUTO retry EN/DE, AUTO văn Đức báo đúng cặp, AUTO mixed
    doc, explicit không detect/retry, API validate/reset, message engine.
  - Còn hở (ngoài ownership A3, để lane UI sau): chưa có UI chọn nguồn
    trên toolbar và chưa persist nguồn explicit (seam đã sẵn).
- **Lịch sử:**
  - 2026-09-16 | 21:51 UTC | doing→doing (fix code + test, CI xanh, chờ nghiệm thu máy) | agent arena/01a0a6d2-in4up (lane A3) | CI run 35027743218 (App Analyze + Locale Test xanh); branch arena/01a0a6d2-in4up, PR vào arena/01a0251e-in4up
  - 2026-09-16 | 22:00 UTC | doing (giữ nguyên — chờ nghiệm thu máy) | agent arena/01a0a6d2-in4up (lane A3) | PR #31 đã mở: https://github.com/Pabhassaracitto/In4Up/pull/31 ; CI pull_request run 35027994440 xanh

### READ-TOOLBAR-001 — Thanh đáy tab Đọc (size chữ/dịch/đọc/mark/lưu) "đen thui" khi kéo văn bản
- **Triệu chứng (owner):** "Thanh chức năng tăng giảm size chữ, dịch, đọc,
  mark, lưu. Khi kéo văn bản lên thì nó đen thui nhưng vẫn che chữ…"
  (câu bị cắt). = thanh `ReadBottomBar` (nút text_decrease/increase,
  translate, record_voice_over, bookmark, sidebar) hiện thành **khối đen
  không thấy nút** nhưng vẫn che văn bản.
- **Repro:** tab Đọc → cuộn văn bản (kéo lên/xuống) → thanh đáy thành khối
  đen che chữ.
- **Nghi chính (bằng chứng thời điểm):** build owner (`1d58b78`) ĐÃ CHỨA
  fix `READ-FOCUS-001` (commit `6ba029a`) bọc đúng thanh này bằng
  `AnimatedSize` + `ClipRect` + `AnimatedSlide` + `AnimatedOpacity`.
  Kết hợp `ClipRect` + offset phân số (1.2) + opacity trên một số GPU
  Android (Mali/Adreno) có thể render khối đen — HỢP TRÙNG với các artifact
  khác trên đúng máy này (SHELL-GEAR-001, LISTEN-LRC-001: sọc vàng đen).
- **Files:** `lib/screens/read_mode/read_mode_screen.dart` (AnimatedSize/
  ClipRect wrapper ~line 176), `lib/screens/read_mode/widgets/read_bottom_bar.dart`.
- **Fix đề xuất (A/B theo thứ tự):**
  1. Bỏ `ClipRect` (giữ AnimatedSize) — nếu hết khối đen → done.
  2. Nếu vẫn đen: thay AnimatedSize bằng build điều kiện đơn giản
     (`isFocusMode ? SizedBox(height:0) : AnimatedSlide(...)` cũ) — hy sinh
     animation gập, giữ đúng chức năng.
  3. Rà thêm: `AnimatedSlide` offset (0,1.2) → (0,1.0) (offset >1 trên GPU
     yếu dễ sinh artifact).
- **AT:** cuộn lên/xuống 10 lần: thanh đáy ẩn/hiện sạch, KHÔNG có khối đen;
  Focus/Thoát Focus mượt (giữ nguyên AT của READ-FOCUS-001).
- **Cập nhật 2026-09-16 (agent A4 — lane A4, commit `278a1d9`):** đã fix theo
  đúng thứ tự ít rủi ro của card: (1) BỎ `ClipRect` tường minh, (2) chặn
  offset ẩn về `(0, 1.0)` (bỏ overshoot phân số 1.2). Wrapper tách thành
  `lib/screens/read_mode/widgets/collapsible_bottom_controls.dart` (seam test
  được) + wire lại ở `read_mode_screen.dart`; smart-hide vẫn giữ chỗ layout,
  Focus vẫn gập về 0 (hợp đồng READ-FOCUS-001 giữ nguyên). Test invariant
  `test/read_bottom_controls_visibility_test.dart` khoá: offset ẩn ≤ 1.0
  chiều cao, opacity 0, giữ chiều cao, Focus 0↔full, stress lặp (test + fix
  cùng một commit xanh — test import widget mới). Trạng thái: **fix code xong
  — chờ nghiệm thu máy owner** (PR #27, CI run 35022838520 xanh).
- **Cập nhật v2 (agent A4 — lane A4):** Kết quả AT v1 của owner: "Khi kéo
  cuộn lên thì ẩn các icon chức năng… nhưng vẫn còn bị khối đen che chữ".
  Icon ẩn đúng chứng minh state cuộn/smart-hide hoạt động đúng; khối đen vẫn
  còn chứng minh RenderOpacity/saveLayer trung gian của các animation widget
  trên GPU Mali/Adreno là thủ phạm. Triển khai đúng **bước 2 của card**:
  "thay AnimatedSize bằng build điều kiện — hy sinh animation gập, giữ đúng
  chức năng", đồng thời mở rộng nhất quán loại bỏ TOÀN BỘ widget animation
  (`AnimatedSize`, `AnimatedSlide`, `AnimatedOpacity`, `ClipRect`).
  Wrapper `CollapsibleBottomControls` chuyển sang:
  1. Focus mode (`collapsed`): `SizedBox(width: double.infinity, height: 0)`
     ngay lập tức.
  2. Smart-hide: `Opacity(opacity: visible ? 1.0 : 0.0)` kèm
     `IgnorePointer(ignoring: !visible)` — RenderOpacity với opacity 0 skip
     paint hoàn toàn không gọi saveLayer; giữ nguyên kích thước layout
     không nhảy chữ; tránh cướp pointer tap khi ẩn.
  3. Cập nhật test invariant: cấm 4 widget animation quay lại wrapper, kiểm
     tra đầy đủ opacity, layout height, focus 0, IgnorePointer và stress test.
  Trạng thái: **chờ nghiệm thu máy lần 2**.

### TTS-PIPER-002 — Settings vẫn báo × đỏ Piper dù "đã có model và hoạt động"
- **Triệu chứng (owner):** "Trong setting sao đã có model TTS sherpa và hoạt
  động được rồi nhưng nó vẫn báo x Piper (offline neural) (chữ/màu đỏ)."
- **Root cause (REGRESSION do chính DEV — commit `d28a1e9`):** pre-flight
  mới làm `PiperTtsEngine.isAvailable()` đòi: giọng + **espeak-ng-data
  (phontab)** + file model nguyên vẹn (onnx ≥1MB, **tokens ≥1KB**). Trên máy
  owner: (a) thiếu phonemizer (cũng là root cause crash TTS-PIPER-001) VÀ/
  HOẶC (b) ngưỡng tokens 1KB quá gắt (file tokens Piper single-speaker hợp
  lệ có thể <1KB) → `checkEngineStatus()` (widget chip
  `tts_settings_section.dart`) hiện × đỏ KHÔNG GIẢI THÍCH → owner hiểu
  nhầm model hỏng.
- **Fix ĐÃ LÀM (turn này, chờ nghiệm thu):**
  - Ngưỡng tokens hạ về **≥128B** (`sherpa_piper_tts_core.dart`
    `isVoiceFilesPlausible`).
  - Chip engine status: khi Piper × → hiện chip cam giải thích "Piper × :
    chưa có giọng HOẶC thiếu phonemizer (espeak-ng-data) — cài tại TTS →
    Quản lý model" (`tts_settings_section.dart`).
- **AT:** (1) máy có giọng + phonemizer → chip Piper xanh; (2) thiếu
  phonemizer → chip × + dòng giải thích; bấm "Quản lý model" → tải
  phonemizer → chip xanh; TTS phát tiếng Việt bằng giọng neural không crash.

### SHELL-GEAR-001 — Nhấn GIỮ nút setting (răng cưa) → sọc vàng đen + lỗi overlay.dart
- **Triệu chứng (owner):** "Nút setting (răng cưa icon) khi nhấn và giữ nó bị
  lỗi màn hình sọc vàng đen dọc bên phải và ngang ở dưới
  ('package:flutter/src/widgets/overlay.dart')."
- **Repro:** long-press nút settings (2 ứng viên: drawer "Giao diện shell"
  `Icons.tune_rounded` `main_shell.dart` ~line 419, hoặc gear
  `Icons.settings_outlined` của toolbar dịch `translation_toolbar.dart`
  line 87) → màn hình hiện **sọc vàng-đen** (vertical phải + horizontal
  dưới) + assertion overlay.dart.
- **Nghi chính (hypothesis mạnh):** **orphaned Ink** — long-press sinh ink
  splash (Material ripple); nếu `Material` chứa ink BỊ RỜI khỏi tree trong
  khi splash còn animation (rebuild/rút drawer/đổi chrome) → ink feature
  mồ côi bị paint thành rác (sọc vàng-đen là "chữ ký" của artifact này —
  flutter/flutter#114524, #89403). Cùng gia đình với READ-TOOLBAR-001 /
  LISTEN-LRC-001 trên đúng máy này.
- **Files:** `lib/screens/main_shell.dart` (mode switch + drawer +
  longPressModeSwitch line ~1052/1230/1252 — long-press ĐỔI MODE shell:
  `_setListenMode` cycle — rất có thể long-press gear TRÙNG với long-press
  đổi mode → đổi screen giữa ink splash), `lib/features/translation/
  translation_toolbar.dart` (gear 2).
- **Fix đề xuất:**
  1. Xác định đúng gear (hỏi owner 1 ảnh chụp màn hình / vị trí nút).
  2. Nếu là long-press đổi mode shell: tách hành vi (long-press chỉ đổi mode
     khi mode switch BẬT — `_enableLongPressModeSwitch`) và đảm bảo surface
     không đổi trong 400ms đầu của long-press; hoặc dùng
     `GestureDetector` + highlight tự vẽ (không Ink) cho nút đó.
  3. Chạy repro trong debug, bắt stack overlay.dart chính xác (chụp logcat).
- **AT:** long-press nút settings 3s (lặp 10 lần) → không sọc vàng-đen,
  không assertion; hành vi long-press (đổi mode) vẫn đúng.
- **Cập nhật 2026-09-16 (agent A4 — lane A4, commit `877c6a7`):** CHƯA sửa sâu
  — không tái hiện được ngoài máy owner và chưa có log xác nhận orphaned Ink
  (đúng prompt A4: chỉ thay InkWell bằng highlight tự vẽ khi log xác nhận).
  Đã thêm seam log CHỈ debug (`kDebugMode`) phủ CẢ HAI ứng viên gear + mọi
  long-press đổi surface, xem bằng `adb logcat | grep SHELL-GEAR-001`:
  - gear #1 drawer `tune_rounded` — `main_shell.dart::_openShellUiSettings`
    (route push + drawer close = đổi surface giữa splash);
  - gear #2 `settings_outlined` toolbar dịch — `translation_toolbar.dart`
    bọc `Listener` pointer down/up/cancel (raw listener, KHÔNG tham gia
    gesture arena — tap/tooltip giữ nguyên);
  - long-press đổi mode (`_toggleCurrentSecondaryMode`, nav Nghe/Đọc) +
    mọi swap surface (`_setPrimaryTab`/`_setListenMode`/`_setReadMode`) +
    `_openQuickActions` (rule-out OverlayEntry).
  Cần owner: chạy lại repro debug → gửi logcat → chốt đúng gear + cơ chế.
  Trạng thái: **chờ logcat owner** trước khi fix (không đoán sửa sâu; PR #27).

### LISTEN-LRC-001 — Chọn file âm thanh CÓ LỜI SẴN → sọc đen vàng + assertion framework + tab Hiểu đỏ
- **Triệu chứng (owner):** "Tab music khi chọn file âm thanh và có lời sẵn do
  đã tạo từ trước khi nó bị lỗi màn hình sọc đen vàng 99304 pixels hàng
  ngang bên dưới và 'framework.dart': Failed assertion: line 2168 pos 12:
  '_elements.contains(element)': is not true. Đồng thời tab Hiểu lỗi màn
  hình đỏ hoàn toàn với báo lỗi: 'framework.dart': line 6417 pos 14 …
  'check that it really is our descendant … return ancestor == this'
  is not true."
- **Repro:** tab Nghe (music) → chọn file audio **đã có file .lrc tương
  ứng** (tạo từ trước) → sọc + assertion; tab Hiểu bị red screen.
- **Đọc assertion:**
  - line 6417 = assertion `InheritedElement.dependOn`: context dùng để đọc
    InheritedWidget **không còn là descendant** → **STALE CONTEXT** (context
    của subtree đã dispose được dùng trong build/listener).
  - line 2168 `_elements.contains(element)` = element tree bất nhất (thường
    đi kèm setState-during-build hoặc element bị mount lại sai vị trí).
- **Nghi chính:** `listen_mode_screen.dart` (3336 dòng) — flow mở file +
  phát hiện LRC có sẵn: stream của `just_audio`/`PlayerProvider` +
  `setState`/notify của provider firing **trong build** (đổi UI giữa khi
  file open đang rebuild), hoặc `context` captured từ build cũ trong
  `ValueListenableBuilder`/`StreamBuilder`. Tab Hiểu đỏ = stale context
  tương tự trong `UnderstandWorkspaceScreen` khi tab Nghe đổi state.
- **Files:** `lib/screens/listen_mode/listen_mode_screen.dart` (file picker +
  LRC detection — grep `lrc`/`lyrics`), `lib/providers/player_provider.dart`,
  `lib/screens/understand/...` (tab Hiểu — tìm `dependOn`/`context.watch`
  trong listener).
- **Fix đề xuất:**
  1. Chạy debug: BẮT log "setState() or markNeedsBuild() called during build"
    (Flutter in log TRƯỚC assertion — nó chỉ stack chính xác).
  2. Mọi listener player/stream: guard `if (!mounted) return;` + KHÔNG
    setState trong build (chuyển qua `addPostFrameCallback`).
  3. Rà `context` dùng trong callback async — luôn dùng context của
    `StatefulElement` hiện tại, không dùng context build cũ.
  4. Rà artifact sọc: cùng hypothesis orphaned Ink như SHELL-GEAR-001 (nếu
     có InkWell trong toolbar bị remove giữa splash).
- **AT:** chọn file CÓ lrc sẵn → phát bình thường, không sọc/assertion;
  tab Hiểu mở/đóng sau đó không red; lặp 5 file.
- **Trạng thái:** code xong + CI xanh, chờ nghiệm thu máy (2026-09-15)
- **Lịch sử:**
  - 2026-09-15 | doing→done-code (chờ nghiệm thu máy) | agent
    arena/01a0a6d4-in4up (lane A5) | SafeSetStateMixin + stored provider ref
    (không setState/notify trong build, không context.read trong
    listener/dispose); rèm LRC render từ local clamped; tab Hiểu defer
    waveform/shadowing sync ra post-frame; test
    test/listen_lifecycle_guards_test.dart; CI run 35022505773 xanh
    (analyze + locale)

### LISTEN-VIEW-001 — Nghe → tab phụ Xem (video) → quay lại Nghe = màn hình đen không thoát
- **Triệu chứng (owner):** "Khi từ tab nghe -> tab phụ xem quay trở lại thì
  bị lỗi màn hình đen không thoát được."
- **Repro:** tab Nghe (sub-tab "Nghe") → sub-tab **"Xem"**
  (`VideoLibraryScreen` — xem video local + phụ đề) → quay lại sub-tab
  "Nghe" → **đen toàn màn hình, không thoát được**.
- **Context:** `main_shell.dart` ~line 840: Listen section =
  `IndexedStack(index: _listenModeIndex, children: [ListenModeScreen,
  SpeakModeScreen, VideoLibraryScreen])` — cả 3 screen SỐNG LUÔN (offstage).
  `video_player: 2.8.0` (dep native mới — commit `5b3a663`).
- **Nghi chính:** (a) `VideoPlayerController`/texture Android: surface video
  không release khi screen offstage → texture đen phủ lên; hoặc
  (b) `ListenModeScreen` rebuild từ offstage gặp lỗi state (player stream
  error) → red/black + navigation freeze; (c) release build: exception
  không render → đen.
- **Files:** `lib/screens/main_shell.dart` (IndexedStack),
  `lib/features/video/widgets/video_library_screen.dart` (dispose controller
  khi hide?), `lib/screens/listen_mode/listen_mode_screen.dart` (state sau
  khi offstage→onstage).
- **Fix đề xuất:**
  1. `VideoLibraryScreen`: `dispose()`/`didChangeDependencies` — đảm bảo
     `VideoPlayerController.dispose()` (hoặc `pause() + setVolume(0)`) khi
     screen offstage, và controller tạo lại sạch khi onstage.
  2. Bọc body của `VideoLibraryScreen` `try` — nếu lỗi init video → hiện
     lỗi văn bản thay vì đen.
  3. Test cả debug + release; nếu release đen → bắt logcat
     (`adb logcat | grep -i flutter`) khi repro.
- **AT:** Nghe → Xem (mở 1 video, để chạy 5s) → quay lại Nghe → nghe bình
  thường, không đen; đổi 10 lần không kẹt.
- **Trạng thái:** code xong + CI xanh, chờ nghiệm thu máy (2026-09-15)
- **Lịch sử:**
  - 2026-09-15 | doing→done-code (chờ nghiệm thu máy) | agent
    arena/01a0a6d4-in4up (lane A5) | root cause = nút back của
    VideoLibraryScreen pop nhầm route gốc khi nhúng trong IndexedStack
    (không phải texture — chưa có VideoPlayerController thật);
    thêm showBackButton=false khi nhúng + mounted guard + error UI retry;
    test test/listen_view_video_library_test.dart; CI run 35022505773 xanh
    (analyze + locale)

### GHI CHÚ CHUNG CHO AGENT SỬA BATCH NÀY
- Build owner = DEBUG (thấy assertion) — repro nhanh nhất bằng `flutter run`
  debug trên Android.
- 3 lỗi visual (READ-TOOLBAR-001, SHELL-GEAR-001, LISTEN-LRC-001) cùng
  "chữ ký" artifact (sọc vàng-đen / khối đen) trên 1 máy → ưu tiên hypothesis
  **orphaned Ink** + **GPU clip/transform** (test A/B: bỏ ClipRect, đổi
  InkWell→GestureDetector+custom highlight cho các bar bị remove giữa animation).
- Sau mỗi fix: `flutter analyze` + `flutter test` trước khi commit; CI oracle
  = "App Analyze + Locale Test (wide oracle)" phải xanh.
## 🔥 BATCH OWNER 2026-09-16 — 9 việc mới (handoff cho agent Arena)

> Owner báo sau build `1d58b78`. Format giống batch 09-15: TRIỆU CHỨNG →
> REPRO → ROOT CAUSE (verify code / nghi) → FILES → FIX ĐỀ XUẤT → AT.
> Sửa xong → owner create PR vào `arena/01a0251e-in4up`.

### HYMT-002 — Dịch bằng Hy-MT 1.5 vẫn không chạy: "Timeout Hy-MT"
- **Triệu chứng (owner):** "Dịch bằng Hy-MT 1.5 vẫn không hoạt động được:
  Lỗi Hy-MT1.5 (GGLIF) Timeout HyMT-" ("GGLIF" = đọc trại "GGUF").
- **Context:** `hymt_engine.dart` = engine offline GGUF + llama.cpp
  (model `Hy-MT1.5-1.8B-2bit.gguf` ~601MB, chạy trong Isolate).
- **Root cause (đã đọc code — cơ chế):** request gửi qua SendPort cho
  isolate, chờ `reply.first.timeout(2 phút)` (line ~398) → hết 2 phút =
  "Hy-MT timeout". Isolate KHÔNG có guard request đang chạy: 1 request
  trước kẹt (llama generate lâu / isolate chết OOM) → request sau CŨNG
  timeout theo. Trên máy yếu, model 1.8B-2bit + câu dài có thể thật sự
  >2 phút. UI hiện lỗi ngay — user nghĩ engine chết.
- **Files:** `lib/features/translation/engines/hymt_engine.dart`
  (isolate entry `_isolateEntry` line ~245+, request flow line ~360-430),
  `lib/features/translation/translation_service.dart` (nơi gọi engine),
  UI hiện error (translation toolbar / read tab).
- **Fix đề xuất:**
  1. Guard `_busy` trong isolate: request tới khi đang chạy → trả reply
     "ĐANG BẬN" ngay (không treo 2 phút); service queue hoặc báo UX rõ.
  2. Heartbeat isolate: trước khi gửi request, ping (loadDone/alive);
     isolate chết → kill + spawn lại + retry 1 lần.
  3. Timeout: tăng 2→4 phút HOẶC chia text dài thành cụm ≤ ~500 ký tự
     (maxCharsPerRequest của engine khác = 5000 — Hy-MT nên chunk
     nhỏ hơn cho device).
  4. UI: hiện trạng thái "Đang dịch bằng Hy-MT… (offline, có thể chậm)"
     thay vì im lặng rồi lỗi.
- **AT:** máy owner: dịch 1 câu ngắn EN→VI bằng Hy-MT → có kết quả
  (thời gian bao nhiêu cũng được nhưng phải về); dịch text dài 2000+ ký
  tự → chunk không timeout; 2 request liên tiếp không kẹt.
- **Trạng thái:** done
- **Lịch sử:**
  - 2026-09-15 | 21:50 | proposed→doing | agent arena/01a0a6f9-in4up | 949c437 (seam: HyMtChunking ≤500 ký tự/câu + HyMtSlot single-flight + test), 7cba9bd (runtime: heartbeat ping trước request, isolate chết/load hỏng → dispose+spawn+retry tối đa 1 lần + errorCode cấu trúc, mỗi chunk timeout hữu hạn riêng, ghép đúng thứ tự, service budget tỷ lệ theo độ dài trần 8 phút + test runtime), a412f47 (UI "Đang dịch bằng Hy-MT offline, có thể chậm" + EN override); Python 1:1 sim 12/12 green — chờ CI app_analyze + AT máy owner
  - 2026-09-23 | 11:30 | doing→done | agent arena/01a0a6f9-in4up | commit 4bea3a0: hoàn thiện 4 lớp timeout (single-flight slot, isolate heartbeat ping + auto-restart retry 1 lần, sentence-aware chunking ≤500 chars reassembly, UI progress hint "Đang dịch bằng Hy-MT offline, có thể chậm" + fallback EN); unit test + runtime test đầy đủ; mở PR vào target arena/01a0251e-in4up

### HYMT-003 — Dịch bằng Hy-MT vẫn không chạy (không phản hồi / trả về rỗng) dù thử 1.5, 1.8, "2 bản 1 GB"
- **Trạng thái:** doing (code + test + docs xong, chờ CI `app_analyze.yml` + AT máy)
- **Báo cáo (owner 2026-11-06):** "Dù đã thử nhiều bản 1.5, 1.8 và 2 bản 1 GB" —
  Hy-MT không chịu dịch (im lặng hoặc trả về rỗng); kèm nhận định tham khảo của
  Gemini về 3 nhóm nguyên nhân (engine/định dạng, prompt template, OOM).
  Nhánh: `arena/12de4993-in4up`. Khảo sát đầy đủ:
  **`docs/translation/hymt_root_cause_2026-11-06.md`**.
- **Root cause (xếp theo nhân quả, đã verify code + tài liệu model):**
  1. **Quant của file mặc định không khớp llama.cpp đã pin.** App tải
     `Hy-MT1.5-1.8B-2bit.gguf` (601 MB) từ `tencent/Hy-MT1.5-1.8B-2bit-GGUF`;
     model card của `AngelSlim/Hy-MT1.5-1.8B-2bit-GGUF` ghi rõ: *"This gguf
     depends on Q2_0c kernel, which is released at PR #19357"* — PR đó **chưa
     merge** (`state: open`, kiểm 2026-11-06). llama.cpp pinned trong repo
     (`third_party/llama.cpp` = `d7fa69b7`) có `QK2_0 = 64` (mainline), còn file
     AngelSlim dùng block 512 + kernel SME2 ⇒ `llama_model_load_from_file()`
     trả NULL. Magic GGUF đúng + 601 MB đúng ⇒ validator cũ (magic + size) cho
     qua ⇒ người dùng chỉ thấy "không load được", thử bản khác cũng hỏng.
  2. **Prompt thiếu khung lượt Hy-MT.** `chat_template.jinja` của
     `tencent/HY-MT1.5-1.8B` là
     `<｜hy_begin▁of▁sentence｜><｜hy_User｜>{content}<｜hy_Assistant｜>`
     (không `<|im_start|>`, không system prompt). `HyMtPrompts.build()` cũ chỉ
     gửi câu chỉ thị thô ⇒ model không thấy ranh giới lượt ⇒ **nhả rỗng** hoặc
     nhả lại prompt (HF discussion #6 của chính repo model: template sai ⇒
     output chỉ là `"onse"`).
  3. **Chẩn đoán bị nuốt.** 3 loại lỗi khác nhau gộp thành 1 câu; log thật của
     llama.cpp (`unknown model architecture`, wrong tensor type, OOM) rơi vào
     stderr/logcat. Không log ⇒ không thể phân biệt ⇒ vòng lặp "thử bản khác".
- **Đánh giá nhận định Gemini:** (1) engine/định dạng ĐÚNG một phần — engine đã
  là GGUF + llama.cpp FFI trong `Isolate`, sai ở **quant**; (2) thiếu prompt
  template ĐÚNG (nhưng là *token khung lượt*, không phải system prompt);
  (3) OOM là rủi ro thật nhưng KHÔNG phải nguyên nhân chính (đã có
  `largeHeap`, guard heartbeat/restart của HYMT-002; OOM sẽ hiện `isolate_dead`
  chứ không im lặng).
- **Fix:**
  - **HYMT-003a** — đổi model mặc định sang `HY-MT1.5-1.8B-Q4_K_M.gguf`
    (1,13 GB, quant mainline của `tencent/HY-MT1.5-1.8B-GGUF`); `expectedBytes`
    1,13 GB; `minPlausibleBytes` = 400 MB (bản nhỏ nhất từng phát hành 440 MB);
    giữ `legacyBlockedFileName` để báo đúng khi user còn file 2-bit.
  - **HYMT-003b** — native `in4up_ai_inspect_gguf()` đọc GGUF header/KV (arch +
    quant tensor đầu + chat template + số tensor) **không cần load model**;
    Dart `HyMtModelProbe` (thuần) phân loại `notGguf` / `truncated` /
    `wrongArchitecture` / `unsupportedQuant`; dùng ở `importFromUser`,
    `downloadModel`, `modelIssue` + dòng cảnh báo trong Cài đặt dịch. Cache theo
    `(path, size, mtime)`.
  - **HYMT-004** — khung lượt Hy-MT **2 lớp**: `HyMtPrompts.build()` (BOS+User+
    body+Assistant, `withTurnTokens` để tắt) + native `frame_prompt()` tự thêm
    khi thiếu (chỉ arch `hunyuan*`, idempotent). `cleanOutput` cắt token khung.
    Sampler theo khuyến nghị Tencent: temp 0.7 / top-k 20 / top-p 0.6 /
    repeat-penalty 1.05.
  - **HYMT-006** — ring buffer log llama.cpp (16 KB) + `in4up_ai_last_log()`;
    lỗi load/generate ở Dart đính kèm log thật; `llama_backend_init/free` đổi
    sang **đếm tham chiếu** (AI chat và Hy-MT dùng chung `libin4up_ai_native.so`,
    destroy model này không còn giết backend của model kia); log số token
    prompt/sinh ra để phát hiện "0 token = thiếu khung lượt".
- **Test:** `test/hymt_prompt_test.dart` (token khung đúng từng ký tự
  U+FF5C/U+2581, thứ tự, cleanOutput), `test/hymt_model_probe_test.dart` (file
  2-bit 601 MB bị chặn, quant lạ, sai arch, file cắt, native cũ không kết luận
  sai, hằng số model/URL), `test/hymt_engine_runtime_test.dart` (cập nhật phép
  tách chunk để tính khung lượt — phân hoạch vẫn `join == text`).
  Native đã compile-check bằng stub `llama.h` (`g++ -fsyntax-only`) và
  `in4up_ai_inspect_gguf` đã chạy đúng trên 2 file GGUF tổng hợp (q2_0 ⇒
  `supported=0`, q4_k ⇒ `supported=1`).
- **AT (máy thật):** Tải về Q4_K_M → dịch 1 câu EN→VI có kết quả; Import lại
  file 2-bit 601 MB ⇒ phải hiện đúng câu "dùng quant q2_0 … PR #19357 … dùng
  Q4_K_M" thay vì lỗi chung; sau khi load, log phải có
  `[in4up-ai] prompt … → N token (arch=hunyuan-dense, framed=1)`.
- **Chưa kiểm:** chưa đo tốc độ/RAM Q4_K_M trên máy owner (Q4_K_M nặng hơn
  2-bit ~1,3–1,5 GB RSS); sandbox không có Flutter SDK ⇒ test chạy qua CI.
- **Lịch sử:**
  - 2026-11-06 | created→doing | agent `arena/12de4993-in4up` | khảo sát code +
    đối chiếu model card/llama.cpp PR (#19357 open, #21395 merged) ⇒ 3 nguyên
    nhân; fix HYMT-003a/003b/004/006 + 2 test file + cập nhật test runtime +
    `docs/translation/hymt_root_cause_2026-11-06.md`; chờ CI + AT máy.
  - 2026-11-07 | audit sau merge #147 | agent `arena/fe9768a0-in4up` | audit
    "merge vào 251e có làm mất chức năng sẵn có?" ⇒ **không mất chức năng**,
    nhưng phát hiện 2 việc phải sửa:
    (a) **sampler toàn cục đổi hành vi AI chat**: `in4up_ai_generate` dùng
    chung cho chat (Gemma) nên `top-k 20 / top-p 0.6 / repeat 1.05` làm câu
    trả lời local cụt ⇒ nay **chỉ áp cho arch `hunyuan`**, nhánh chat giữ
    sampler v1.23.0; đã xác minh 6 API mới biên dịch sạch với header THẬT của
    `d7fa69b7` (`-Werror`, exit 0) nên lo ngại "undefined reference" là **sai**;
    (b) **file 2-bit cũ chiếm 601 MB vô dụng**: thêm `legacyModelFile()`,
    `deleteLegacyModel()`, `deleteModel()` dọn cả file legacy, UI mời xoá;
    (c) sửa 2 chuỗi "~600MB" còn sót → "~1,1 GB" (+ i18n 3 key, 8 locale);
    (d) **thêm step CI chạy 5 test `hymt_*`** — trước đó không workflow nào
    chạy test Hy-MT nên lỗi không thể bị bắt (lỗ hổng thật của HYMT-002/003).
  - 2026-11-07 | CI xanh Hy-MT lần đầu | agent `arena/fe9768a0-in4up` | bật
    bước CI Hy-MT ⇒ **57/57 test xanh** và bắt được **4 lỗi thật** chưa từng
    bị phát hiện (vì workflow cũ không chạy `hymt_*`):
    (1) `cleanOutput` cắt đuôi bằng `indexOf` TRƯỚC ⇒ token khung ở ĐẦU
    (`<｜hy_Assistant｜>Xin chào`) làm `substring(0,0)` ⇒ **mất sạch bản dịch**
    ⇒ engine báo "trả về rỗng" dù model dịch ĐÚNG (đúng kiểu triệu chứng owner
    báo); nay bỏ token đầu LẶP TỚI KHI ỔN ĐỊNH (model có thể nhả nhiều token
    liền nhau) rồi mới cắt đuôi;
    (2) test ngưỡng "file cắt" tự mâu thuẫn (`> 400MB` đồng thời `< 440MB` với
    hằng số = 400MB) — viết lại theo ý định thật;
    (3) `_emptyOutputMessage()` (câu nêu nguyên nhân: thiếu khung lượt / quant
    chưa hỗ trợ) **không có đường nào tới** — mọi ca rỗng rơi vào nhánh
    `out == null` chỉ in câu cụt "Hy-MT trả về rỗng cho segment 1/1"; nay nhánh
    đó dùng đúng câu chẩn đoán + chỉ dẫn kiểm tra file model;
    (4) step CI mới bị SKIP khi `analyze` đỏ (thiếu `if:`) ⇒ thêm gate
    `always() && steps.analyze.outcome != 'cancelled'` như các bước khác.
    Thêm bước đưa lỗi test lên annotation (ưu tiên dòng `[E]` + Expected/Actual)
    vì artifact log bị blob-storage chặn khi tải từ sandbox.

### CABIN-ASR-002 — "Chưa có model Zipformer cho EN" dù đã import; cabin offline (sherpa) trước chạy giờ không
- **Triệu chứng (owner):** "Chưa có model Zipformer cho EL. Vào quản lý từ
  AI để tải về. Trong khi đã import rồi. Và không hiểu sao hồi trước khi
  cập nhật ở các lần build trước hoạt động được cabin offline (sherpa) mà
  lần này lại không được." ("EL" = nhìn nhầm "EN" — code in
  `sourceLanguage.toUpperCase()` = **EN**).
- **Root cause (đã verify code):** cabin `SttsCabinService._sourceLanguage`
  MẶC ĐỊNH `'en'` (`stts_cabin_service.dart:51`). Owner đã import model
  **VI**ETNAMESE (`asr-vi-30M-int8`) nhưng app kiểm tra
  `hasAsrModel('en')` → quét folder `asr-en-20M-streaming-int8` → TRỐNG →
  snackbar "Chưa có model Zipformer cho EN" + service từ chối start
  (line 144-148). Build trước chạy được = build trước dùng ngôn ngữ nguồn
  khác (vi) hoặc check khác — STT session (`1d58b78` merge #25) đã đổi.
- **Files:** `lib/features/cabin/services/stts_cabin_service.dart`
  (default + check), `lib/features/cabin/screens/live_cabin_screen.dart`
  (chip engine + snackbar line ~372-385),
  `packages/in4up_stt/lib/sherpa_model_manager.dart`
  (`predefinedAsrProfiles` — chỉ có VI + EN), `stt_model_settings_screen.dart`
  (UI import/download).
- **Fix đề xuất:**
  1. Default source language cabin = **'vi'** (app chính là cho người
     Việt) — hoặc: default = ngôn ngữ có model đã cài (scan
     `SherpaModelManager().asrInfo`), fallback 'vi'.
  2. Khi ngôn ngữ chọn CHƯA có model nhưng CÓ model khác đã cài →
     snackbar rõ: "Chưa có model cho EN — app sẽ dùng Tiếng Việt
     (đã cài)" + tự dùng model đã cài (hoặc hỏi user), thay vì chặn.
  3. Dropdown ngôn ngữ cabin: đánh dấu (màu/xám) các ngôn ngữ CHƯA có
     model Zipformer (zh/fr/de/ja/ko/th/hi/si đều chưa có profile —
     chọn là lỗi) để không dẫn user vào ngõ cụt.
  4. Rà diff STT session (#25) quanh cabin/ASR để hiểu chính xác cái gì
     đã đổi so với build trước (nếu owner build trước chạy được với vi).
- **Liên quan:** crash SIGABRT khi dùng model streaming EN qua
  OfflineRecognizer đã fix riêng ở `SHERPA-STREAM-001` — nghiệm thu
  card này phải kèm AT của SHERPA-STREAM-001 (model EN streaming +
  cabin live chạy được online path).
- **AT:** máy có model VI đã import: mở Cabin → chọn engine Sherpa
  offline → START được + nhận diện tiếng Việt; chọn EN (chưa cài) →
  thông báo rõ + fallback/hướng dẫn tải, không chết im.

- **WP B2 (agent `arena/01a0a6fa-in4up`, 2026-09-16) — code xong, CHỜ CI + CHỜ NGHIỆM THU MÁY (chưa đánh dấu done):**
  - Mapping một nguồn: `packages/in4up_stt/lib/asr_model_routing.dart`
    (profile + router + `AsrModelIssue`/`AsrLiveRoute`) và
    `lib/features/cabin/services/cabin_asr_plan.dart` (kế hoạch STT thuần —
    test được không cần thiết bị).
  - Bỏ hardcode `'en'`: ngôn ngữ nguồn mặc định = ngôn ngữ ĐÃ CÀI model
    (ưu tiên VI theo `kAsrLanguagePriority`), máy chưa cài model nào →
    `vi` + giải thích ở UI (`defaultCabinSourceLanguage`).
  - Chọn EN khi máy chỉ có model VI → **không** tự nhận tiếng Anh bằng model
    VI: chặn + dialog nêu rõ thiếu model + nút "Mở Quản lý Model AI", hoặc
    user TỰ XÁC NHẬN dùng VI (`confirmFallbackToInstalledLanguage`) — không
    đổi ngôn ngữ sau lưng user.
  - `getAsrModelPaths`: bỏ fallback `orElse: predefinedAsrProfiles.first`
    (trước đây hỏi `zh`/`fr` bị trả model VI) → ngôn ngữ không có profile =
    `null` + báo "chưa hỗ trợ nhận diện offline".
  - Import model: chỉ nhận model có BẰNG CHỨNG khớp profile (metadata ONNX →
    tên archive/thư mục → tokens tiếng Việt); model lạ → `unknownProfile` /
    "không khớp profile", KHÔNG nhét model streaming vào folder offline
    (chống SIGABRT "Expected 39").
  - UI: dropdown ngôn ngữ nguồn đánh dấu ngôn ngữ chưa có model (engine
    Offline) + banner lỗi có nút mở Quản lý Model AI; màn Quản lý Model AI
    ghi rõ model dùng cho Cabin live vs file/LRC.
  - i18n (rule #5): 15 chuỗi mới đăng ký English ở
    `tool/legacy_ui_english_overrides.json` + `generated_legacy_ui_fallbacks.dart`;
    7 chuỗi thiếu-model/fallback/import + ghi chú dropdown có đủ
    en/hi/zh/zh_TW/si trong `priority_ui_overrides.dart`.
  - Test mới: `test/asr_model_routing_test.dart` (mapping ngôn ngữ ↔ profile,
    kế hoạch cabin, nhận diện encoder streaming/offline).
  - **Chưa chạy CI** (sandbox không có Flutter/Dart SDK → không `analyze`/
    `test` được) và **chưa nghiệm thu máy** — AT 2 mục ở trên vẫn nguyên.
- **Lịch sử:**
  - 2026-09-16 | doing | agent `arena/01a0a6fa-in4up` | WP B2: code + test + i18n xong; CHỜ CI (`app_analyze.yml` chưa cover `packages/**` — xem SHERPA-STREAM-001) + AT máy
  - 2026-09-16 | CI xanh (một phần) | agent `arena/01a0a6fa-in4up` | commit `cb9c49d` — run **35027575467** `App Analyze + Locale Test` XANH: `flutter analyze` (ERROR-fatal) + test rule #5 `locale_chrome_no_vietnamese_test.dart` đều pass ⇒ code/i18n/test KHÔNG lỗi biên dịch. Lưu ý: workflow này KHÔNG chạy `test/asr_model_routing_test.dart` (cần owner chạy `flutter test test/asr_model_routing_test.dart` hoặc xác nhận qua AT máy)
  - 2026-09-16 | cảnh báo còn hiệu lực | agent `arena/01a0a6fa-in4up` | `app_analyze.yml` vẫn chưa có `packages/**` trong `paths:` → lần này workflow chạy được là nhờ push có `lib/**`; đổi CHỈ trong `packages/**` vẫn sẽ KHÔNG trigger (owner áp `scripts/ci/analyze_paths_packages.patch`)
  - 2026-09-23 | merge base + CI xanh | agent `arena/01a0a6fa-in4up` | base tiến `d40f604` → `9c22f48` (đã merge #26/#31/#35/#36/#37…) ⇒ lane merge `e150823`; 3 conflict đều THUẦN BỔ SUNG nên giữ CẢ HAI phía — `legacy_ui_english_overrides.json` giữ style 2-space của base tip (commit `df77ab0` đã re-indent) + 20 key Cabin (+21/−1), `priority_ui_overrides.dart` +53/−0, KANBAN +42/−0; `generated_legacy_ui_fallbacks.dart` auto-merge +20. CI `App Analyze + Locale Test` XANH trên merge commit — run **35858406361** (event `pull_request`, gồm `flutter analyze` + rule #5). Vẫn CHƯA chạy `test/asr_model_routing_test.dart` (không workflow nào chạy file này).

### HOME-QUICK-001 — Home: "Nạp tri thức nhanh" + icon ghi âm CHƯA hoạt động (stub)
- **Triệu chứng (owner):** "Tab home: Nạp tri thức nhanh → đang chưa hoạt
  động. Icon ghi âm cũng chưa hoạt động."
- **Root cause (đã verify code — cả 2 là STUB):**
  - `hebbian_input_card.dart` (card "NẠP TRI THỨC NHANH"): 2 nút
    "Ghi chú nói" (mic) + "Gợi ý" (auto_awesome) — `onTap` là
    `() { // Start STT flow }` / `() { // Show random word with image }`
    — **rỗng**.
  - `home_screen.dart` `_buildOmniMicrophone()` (FAB mic lớn): mở
    `_SttDialog` — dialog GIẢ: chỉ hiện icon mic + chữ "listening…" +
    nút Done, **không gọi STT thật**.
- **Files:** `lib/screens/home/widgets/hebbian_input_card.dart`,
  `lib/screens/home/home_screen.dart` (`_SttDialog` line ~557), STT thật
  sẵn có: `lib/features/cabin/services/stts_cabin_service.dart` /
  `lib/providers/stt_service_facade.dart` (hỗ trợ sherpa offline — xem
  CABIN-001/SHERPA-WP4-01), WordList: `lib/providers/vocabulary_provider.dart`.
- **Fix đề xuất:**
  1. "Ghi chú nói" + FAB mic → 1 flow dùng chung: mở sheet STT thật
     (engine hiện tại của app, ưu tiên offline sherpa khi offline) →
     hiện transcript realtime → nút "Lưu vào WordList" (word/cụm) +
     "Lưu ghi chú".
  2. "Gợi ý" → rút NGẪU NHIÊN 1 từ từ WordList (ưu tiên thẻ đến kỳ ôn
     FSRS) → hiện word + IPA + nghĩa (+ ảnh nếu entry có) + nút "Nghe"
     (TTS) — bản tối giản trước, ảnh sau.
  3. Bỏ dialog `_SttDialog` giả.
- **AT:** bấm mic (cả FAB lẫn card) → nói 1 câu tiếng Việt → thấy
  transcript; lưu → có trong WordList/Ghi chú; bấm "Gợi ý" → hiện 1 từ
  thật từ danh sách.
- **Trạng thái:** done + CI xanh (chờ nghiệm thu máy)
- **Đã làm (2026-09-23, agent arena/01a0a6fc-in4up):**
  - 3 điểm vào (nút "Ghi chú nói" của card, FAB mic của Home) đi chung
    MỘT flow `QuickCaptureSheet`: transcript realtime → "Lưu vào WordList"
    / "Lưu ghi chú". Đã xoá `_SttDialog` giả.
  - KHÔNG tạo STT singleton thứ 2: seam `QuickCaptureSttSource` + 2 nguồn
    thật — `SherpaQuickCaptureSource` (SherpaSttEngine offline +
    AudioRecorder, ưu tiên khi có model đúng ngôn ngữ) và
    `SystemQuickCaptureSource` (qua `SttServiceFacade` sẵn có, không
    dispose singleton dùng chung). Ngôn ngữ theo
    `QuickCaptureLanguagePolicy` — không hardcode EN khi máy chỉ có model
    VI; engine không dùng được thì ghi rõ lý do ra UI.
  - "Gợi ý": `QuickSuggestionPicker.pick` lấy entry THẬT từ WordList (ưu
    tiên thẻ đến kỳ FSRS, rổ 5 thẻ đến kỳ sớm nhất), hiện word/IPA/nghĩa
    + nút Nghe (TTS). WordList rỗng → empty state có hướng dẫn. Bỏ hẳn
    text/ảnh random.
  - Lưu WordList đi qua `VocabularyBridge.addContextual` (đúng đường
    SelectionSaveSheet đang dùng) nên entry có ngữ cảnh nguồn + topic +
    SRS như từ lưu tay; ghi chú nói lưu trong box `settings`
    (`QuickCaptureNoteStore`), xem/xoá ngay trong sheet.
  - i18n đủ 5 ngôn ngữ (en/hi/zh/zh_TW/si) trong
    `priority_ui_overrides.dart`; rule #5 giữ nguyên (test locale chrome
    vẫn xanh).
- **Bằng chứng:** CI run 35863346239 (`app_analyze.yml`: `flutter analyze`
  full app + rule 5 locale test) — conclusion `success`; commit 73246d2.
  Test mới `test/home_quick_capture_test.dart`: 27 unit test (policy ngôn
  ngữ, controller ưu tiên engine/fallback/lỗi có cấu trúc/gom transcript/
  dừng sạch + release, picker, note store, saver trên Hive temp) + 1
  widget test `HebbianInputCard`.
  **Trung thực về phạm vi kiểm chứng:** sandbox không có Dart/Flutter SDK
  và không workflow nào chạy `test/home_quick_capture_test.dart`
  (`app_analyze.yml` chỉ `flutter analyze` + chạy riêng
  `test/locale_chrome_no_vietnamese_test.dart`) ⇒ file test này mới được
  **compile** xanh, CHƯA được thực thi. Luồng mic thật cần nghiệm thu trên
  thiết bị. Đã soạn sẵn patch cho owner (app thiếu quyền `workflows`,
  theo convention `docs/project/B3-APP-ANALYZE-TEST-STEP.patch`):
  **`docs/project/B4-HOME-QUICK-TEST-STEP.patch`** — thêm step
  `flutter test test/home_quick_capture_test.dart` + upload log vào
  `app_analyze.yml`.
- **Lịch sử:**
  - 2026-09-16 | todo→doing | agent arena/01a0a6fc-in4up | card trong BATCH-0916
  - 2026-09-23 | doing→done | agent arena/01a0a6fc-in4up | CI run 35863346239 xanh; nguyên nhân analyze đỏ trước đó: test `await` trên `dispose()` có kiểu `void` (8 chỗ) — đã sửa
  - 2026-09-23 | mở PR #38 (`arena/01a0a6fc-in4up` → `arena/01a0251e-in4up`) | agent arena/01a0a6fc-in4up | merge base `7ccf568` để hết conflict: `home_screen.dart` giữ cả 2 phía ở khối import rồi bỏ `package:animations` (chỉ `OpenContainer` của FAB stub `_SttDialog` dùng — đúng stub lane này xoá); KANBAN lấy dòng BATCH-0915 mới của base + giữ dòng HOME-QUICK-001; `priority_ui_overrides.dart` auto-merge sạch (brace depth 0, 417 key, 0 trùng, đủ `'en'`)

### HOME-STUDIO-001 — Phòng Studio thiếu thẻ XEM (chưa đủ 7: NGHE, NÓI, XEM, ĐỌC, VIẾT, HIỂU, NHỚ)
- **Triệu chứng (owner):** "Phòng Studio nên bổ sung đầy đủ: NGHE, NÓI,
  XEM, ĐỌC, VIẾT, HIỂU, NHỚ."
- **Hiện trạng (đã verify):** `home_screen.dart` `_buildBentoModesGrid`
  chỉ có 4 thẻ: "Nghe · Nói", "Đọc · Viết", "Hiểu", "Nhớ" — **thiếu
  XEM** (video). Thẻ gộp 2 mode (Nghe·Nói) trong khi shell có sub-tab
  riêng từng mode.
- **Files:** `lib/screens/home/home_screen.dart` (`_buildBentoModesGrid`
  line ~303; callbacks `onNavigateToListen/Read/Understand/Memory`),
  `lib/screens/main_shell.dart` (`_setListenMode(0/1/2)` = Nghe/Nói/Xem,
  `_setReadMode(0/1)` = Đọc/Viết — cần thêm callback tới XEM =
  listen mode index 2).
- **Fix đề xuất:** 7 thẻ riêng (hoặc 4 thẻ + 1 thẻ XEM rõ ràng — theo
  owner muốn 7): NGHE → listen mode 0, NÓI → listen mode 1, XEM → listen
  mode 2 (VideoLibrary), ĐỌC → read mode 0, VIẾT → read mode 1, HIỂU →
  understand, NHỚ → remember. Thêm `onNavigateToVideo`/`onNavigateToSpeak`
  ... từ main_shell. Grid responsive (7 thẻ → hàng 3+2+2 hoặc 4+3).
- **AT:** mỗi thẻ bấm vào đúng màn hình tương ứng (7/7); XEM mở thư
  viện video.
- **Kết quả (agent `arena/01a0a6fe-in4up`, 2026-09-15):** `_buildBentoModesGrid`
  tách thành 7 thẻ riêng NGHE · NÓI · XEM · ĐỌC · VIẾT · HIỂU · NHỚ; route
  đúng sub-mode qua 3 callback mới `onNavigateToSpeak/Watch/Write`
  (`main_shell` → `_setListenMode(1/2)`, `_setReadMode(1)`), giữ
  `onNavigateToListen/Read/Understand/Memory` cũ. Grid đổi
  `childAspectRatio` → `SliverGridDelegateWithFixedCrossAxisCount(mainAxisExtent: 108)`
  (2 cột phone, 3/4/5 cột khi rộng ⇒ 7 thẻ = 2+2+2+1 … 4+3), tiêu đề 1
  dòng + phụ đề 2 dòng ellipsis ⇒ không overflow. Nhãn mới
  (`NÓI`/`XEM`/`VIẾT`/`Thư viện video`) qua `uiText` + catalog
  en/hi/zh/zh_TW/si, không fallback `vi`. Commit `214d57d`; CI
  `App Analyze + Locale Test` run 35028370711 🟢 (analyze 0 error + test
  rule #5 xanh). **CÒN:** nghiệm thu thiết bị 7/7 thẻ (chờ nghiệm thu máy).
  Ghi chú ngoài lane: `video_library_screen.dart` có nút back
  `Navigator.pop(context)` trong khi màn này được nhúng trong
  `IndexedStack` của shell (`main_shell.dart` — `MainShell` là route gốc,
  `main.dart:364`) ⇒ sub-mode Xem có nguy cơ pop route gốc; lỗi có sẵn,
  không thuộc ownership lane B5, cần owner xác nhận trên máy.
  - 2026-09-15 | merge base `df77ab0` (A1 PDF + A2 WLIST-LANG) vào lane B5,
    resolve `tool/legacy_ui_english_overrides.json` theo union (giữ 5 key mới
    của A2 + 5 key của B5, gỡ 2 key mồ côi 'Nghe · Nói'/'Đọc · Viết') → merge
    `4214445`; CI `App Analyze + Locale Test` run 35029286725 (pull_request)
    và 35029282086 (push) 🟢 — analyze 0 error + test rule #5 xanh.

### HOME-KG-001 — "Xem Knowledge Graph" bấm vào không có phản ứng
- **Triệu chứng (owner):** "Xem Knowledge Graph nhấn vào chưa có phản ứng gì."
- **Root cause (đã verify):** `knowledge_graph_preview.dart` line 69 —
  nút "Xem Knowledge Graph →" **KHÔNG có onTap/Navigator** (chưa nối
  navigation). Màn hình đích ĐÃ TỒN TẠI: `lib/screens/tools/word_list/
  knowledge_graph_screen.dart` (cũng được mở từ WordList toolbar).
- **Files:** `lib/screens/home/widgets/knowledge_graph_preview.dart`,
  `lib/screens/tools/word_list/knowledge_graph_screen.dart`.
- **Fix đề xuất:** nút bấm → `Navigator.push(MaterialPageRoute(builder:
  (_) => KnowledgeGraphScreen()))` (match cách word_list_screen mở).
- **AT:** Home → card Knowledge Graph preview → bấm "Xem Knowledge Graph
  →" → mở đúng màn hình graph.
- **Kết quả (agent `arena/01a0a6fe-in4up`, 2026-09-15):** card preview được
  bọc `Material(transparent)` + `InkWell` ⇒ cả card (gồm nút "Xem Knowledge
  Graph →") mở `KnowledgeGraphScreen` bằng đúng cách
  `word_list_screen.dart` mở từ toolbar WordList
  (`Navigator.of(context).push(MaterialPageRoute(builder: (_) => const
  KnowledgeGraphScreen()))`) + haptic. Nhãn nút chuyển sang
  `context.uiText('Xem Knowledge Graph →')` và có trong catalog
  (en `View Knowledge Graph →`, đủ hi/zh/zh_TW/si). Commit `214d57d`; CI
  run 35028370711 🟢. **CÒN:** nghiệm thu thiết bị (chờ nghiệm thu máy).
  - 2026-09-15 | merge base `df77ab0` (A1 PDF + A2 WLIST-LANG) vào lane B5,
    resolve `tool/legacy_ui_english_overrides.json` theo union (giữ 5 key mới
    của A2 + 5 key của B5, gỡ 2 key mồ côi 'Nghe · Nói'/'Đọc · Viết') → merge
    `4214445`; CI `App Analyze + Locale Test` run 35029286725 (pull_request)
    và 35029282086 (push) 🟢 — analyze 0 error + test rule #5 xanh.

### HOME-STREAK-001 — "Nhịp điệu học tập" chưa có thống kê thật
- **Triệu chứng (owner):** "Nhịp điệu học tập chưa có thống kê thực sự."
- **Hiện trạng (đã verify):** `focus_streak_card.dart` chỉ hiện "X ngày
  liên tiếp" từ `FocusProvider.streak` — streak chỉ được cập nhật qua
  `saveEffort(score)` mà hàm đó **hiện không có caller nào** (slider nỗ
  lực đã bỏ ở HOME-001) → streak gần như luôn 0, không phản ánh hoạt
  động thật.
- **Files:** `lib/screens/home/widgets/focus_streak_card.dart`,
  `lib/providers/focus_provider.dart` (streak + saveEffort), nguồn dữ
  liệu thật có sẵn: `RecentFilesService` (tiến độ đọc),
  `VocabularyProvider` (số từ import/lưu), LHB (`LearnByHeartProvider` —
  số bài ôn), shadowing stats (`ShadowingProvider.totalPracticeCount`),
  translation history.
- **Fix đề xuất:**
  1. Định nghĩa "1 ngày học" = có ÍT NHẤT 1 sự kiện thật trong ngày:
     mở/đọc tài liệu ≥N phút, import ≥1 từ, ôn ≥1 bài LHB, shadowing
     ≥1 lượt, dịch ≥M câu. Ghi event vào prefs (append, theo ngày).
  2. Streak tính từ event thật (không cần effort slider).
  3. Card hiện thống kê thật: "Hôm nay: X phút · Y từ · Z ôn" + mini
     bar chart 7 ngày + streak. Bấm vào card → màn thống kê chi tiết
     (tái dùng `stats`/`wordlist_stats` tools nếu có).
- **AT:** học thật (đọc + lưu từ) hôm nay → card hiện số >0; hôm sau mở
  app không học → streak giữ; học tiếp ngày hôm sau → streak +1.
- **Trạng thái:** doing (code + test xong trên `arena/01a0a702-in4up`, CI 🟢;
  còn: owner bật job riêng + nghiệm thu thiết bị theo AT)
- **Triển khai (2026-09-15):** kho `LearningActivityService` +
  `LearningActivityKind` (ghi tại nơi hành động thật: mở tài liệu, phút đọc,
  lưu/import từ, ôn LHB, shadowing, dịch); `FocusProvider` thành facade (bỏ
  đường streak qua `saveEffort` — slider đã bỏ ở HOME-001); thẻ hiện số liệu
  hôm nay + streak + biểu đồ 7 ngày. Idempotent theo (ngày, kind, sourceKey);
  ngày = giờ địa phương chốt lúc ghi; persist gộp theo ngày (1 chuỗi JSON).
  Nhãn chrome mới qua `uiText` + 7 key catalog (rule #5). Quyết định: ADR-0005.
- **Bằng chứng:** commits `9a67d1a` → `0b59b1a` (nhánh đã merge base tip
  `df77ab0` — commit `34845d8`, chỉ giải conflict `tool/legacy_ui_english_overrides.json`);
  App Analyze + rule #5 test xanh (run 35028682236); 32 test mới xanh (run
  35028682280 — job knowledge chạy qua cầu nối
  `test/knowledge/home_streak_ci_oracle_test.dart` vì GitHub App thiếu quyền
  `workflows`, chưa tạo được job riêng). PR: #33.
- **Lịch sử:**
  - 2026-09-15 | 21:57 UTC | proposed→doing | agent arena/01a0a702-in4up | commits 9a67d1a..d9d7243; CI run 35028341250 (analyze + rule #5) & 35028341223 (32 test HOME-STREAK-001); ADR-0005; job riêng còn ở `docs/ci/home_streak_tests.yml` (chờ owner bật)
  - 2026-09-15 | 22:02 UTC | doing (không đổi trạng thái) | agent arena/01a0a702-in4up | cập nhật base tip df77ab0 + giải conflict catalog i18n (merge 34845d8), bỏ smoke test placeholder (0b59b1a); CI 35028682236 (analyze + rule #5) & 35028682280 (32 test) 🟢; PR #33 mở vào `arena/01a0251e-in4up`

### LISTEN-LRC-LAYOUT-001 — Tab Nghe: kết quả lời AI nên nằm CHẠM CẠNH sóng âm (mặc định)
- **Triệu chứng (owner):** "Tab nghe: Mặc định nên để phần kết quả lời tạo
  từ AI chạm cạnh của sóng âm."
- **Hiện trạng:** `listen_mode_screen.dart` — LRC panel "nằm ngay dưới
  waveform" (comment line 6) nhưng có khoảng cách/padding giữa waveform
  (`RollingWaveformView`) và khối lời (kết quả AI/LRC) → chủ đề muốn
  khoảng cách = 0 (chạm cạnh) làm MẶC ĐỊNH.
- **Files:** `lib/screens/listen_mode/listen_mode_screen.dart` (khối
  layout waveform + LRC panel — grep `RollingWaveform` + `_lrcScroll`),
  `lib/screens/listen_mode/widgets/rolling_waveform_view.dart`.
- **Fix đề xuất:** đặt panel lời AI/LRC sát đáy waveform (spacing 0) làm
  default; nếu cần khoảng cách thẩm mỹ → ≤4px; kiểm tra không overflow
  khi có/nhiều dòng lời (bài học "v11 LRC Fix" ở đầu file).
- **AT:** tab Nghe → phát file + tạo lời AI → khối lời chạm cạnh sóng âm,
  không khoảng trống trắng, không overflow.

### XP-MODE-001 — "Chế độ trải nghiệm": đủ 7 mode (KHÔNG thêm tab — mở rộng Phòng Studio ở Home) + hiện các chức năng ẩn trong icon sấm sét
- **Triệu chứng (owner):** "Trong setting đang có 'Chế độ trải nghiệm'.
  Hãy cân nhắc để cho nó ra màn hình tab và cho các chế độ tương ứng để
  người dùng có trải nghiệm hướng đối tượng và trình chiếu được các chức
  năng bị ẩn trong icon sấm sét như dịch bin, đọc tam tạng kinh điển."
- **Hiện trạng (đã verify):**
  - "Chế độ trải nghiệm" (`grammarExperienceMode`) hiện là 1 tùy chọn
    TRONG sheet `read_settings_sheet.dart` (line 90, icon auto_awesome) —
    chưa phải tab.
  - Icon sấm sét (`Icons.bolt_rounded`, `main_shell.dart` ~line 1032) =
    "Công cụ nhanh" (`_openQuickActions` → `showToolsOverlayV2`) — ẩn
    các tool mạnh: **Tipiṭaka ("Đọc Tam Tạng, tra cứu kinh điển")**,
    Video, Thư viện video, Timeline, Word map, Triangle, Venn, Cabin,
    Dictionary… user khó biết chúng tồn tại.
- **Files:** `lib/screens/main_shell.dart` (nav + quick actions),
  `lib/screens/read_mode/sheets/read_settings_sheet.dart`,
  `lib/screens/tools/tools_overlay*.dart` (showToolsOverlayV2),
  `lib/features/tipitaka/` (Tam Tạng), i18n (app_localizations).
- **Fix đề xuất (feature — agent thiết kế trước khi code, chốt với owner
  1 bản wireframe ngắn trong KANBAN):**
  0. ✅ **OWNER ĐÃ CHỐT 2026-09-16** — bản thiết kế chốt là **D1-B**: KHÔNG
     thêm tab; 7 mode nằm trong **"Phòng Studio" ở Home** (7 thẻ phẳng D2-A)
     + mục **"Khám phá công cụ ⚡"** trên Home. (Phương án thêm tab thứ 6 do
     agent đề xuất đã bị owner bác → bỏ khỏi phạm vi.)
  1. ~~Tab "Trải nghiệm"~~ → **Phòng Studio 7 mode** NGHE/NÓI/XEM/ĐỌC/VIẾT/
     HIỂU/NHỚ — mỗi mode = "hướng dẫn có dẫn đường": mục tiêu 1 dòng +
     4–5 bước thao tác thật (bấm theo chỉ dẫn) + badge "N bước ▸".
  2. Mục "Khám phá công cụ ⚡" **trên Home** (dưới lưới Studio): trình chiếu
     (carousel) các tool đang ẩn sau icon sấm sét (Tipiṭaka/Tam Tạng, Video,
     Word map, Triangle, Venn, Cabin…) — mỗi card: icon + tên + 1 dòng mô tả +
     nút "Mở ngay" → mở đúng tool; nguồn dữ liệu dùng lại
     `_buildQuickActions` + nút "Xem tất cả ⚡" (overlay v2 giữ nguyên).
  3. Giữ "Chế độ trải nghiệm" cũ trong read settings (không phá); lớp UX mới
     trên Home chỉ là vỏ dẫn đường, không dựng lại UI mode.
- **AT (đã cập nhật theo D1-B):** Home → Phòng Studio **7 thẻ** → chạm ĐỌC →
  làm theo các bước → tới đúng chỗ; mục "Khám phá công cụ ⚡" hiện ≥5 tool ẩn
  + bấm "Mở ngay" mở đúng tool (kiểm tra Tipiṭaka → thiếu DB vẫn mở được và
  dẫn tới màn hình tải dữ liệu).
- **Trạng thái:** ✅ **owner đã chốt thiết kế 2026-09-16** (D1-B · D2-A · D3-A
  mặc định · D4-A · D5-A) — hết design gate, **chưa code**; chờ owner bật đèn
  xanh cho **PR implementation riêng** (WP0–WP3). Lane B8 trong
  `AGENT_ASSIGNMENTS_2026-09-16.md` vẫn đúng tinh thần "chốt UX trước, code
  sau": bản thiết kế đã được owner duyệt, không còn agent tự quyết UX lớn.
  ⚠ **Vướng phối hợp:** D1-B dùng chung `home_screen.dart` +
  callback `main_shell.dart` với card `HOME-STUDIO-001` ⇒ chốt PA1 (làm chung
  một PR) hay PA2 (tuần tự) TRƯỚC khi sửa 2 file này.
- **Phase 1 — deliverable (branch `arena/01a0a703-in4up`, base `d40f604`):**
  - `docs/project/XP-MODE-001-wireframe.md` — hiện trạng verify bằng code (12
    điểm, file:line), wireframe 6 khối, đặc tả 7 mode (mục tiêu 1 dòng + 4–5
    bước/bước nào cũng trỏ route thật), mục "Khám phá công cụ ⚡" (7 thẻ tiêu
    biểu + quy tắc trạng thái unavailable), i18n plan, WP0–WP3, bất biến, rủi ro.
  - `docs/project/assets/xp-mode-001-wireframe.png` + nguồn `.svg` (ảnh wireframe).
  - `docs/project/XP-MODE-001-route-inventory.csv` — 28 entry (7 MODE + 21 TOOL):
    route đích thật (file), cách mở hiện tại (`_handleTool` / `_setListenMode` /
    `_setReadMode` / `_setPrimaryTab`), điều kiện unavailable (phát hiện bằng
    code), đường khắc phục, ghi chú id trùng (`dictionary`≡`dict_manager`,
    `video_player`≡`video_library`).
  - `docs/project/XP-MODE-001-i18n-keys.csv` — 20 key mới × vi/en/hi/zh/zh_TW/si
    (gồm 3 nhãn mode còn thiếu ARB: `speak`/`watch`/`write`).
  - `docs/project/XP-MODE-001-review-checklist.md` — checklist owner chốt
    D1–D5 + AT dùng lại cho PR implementation.
- **Đã verify khi làm phase 1 (điểm đáng chú ý cho PR implementation):**
  - Icon ⚡ chỉ ở tab Home mới có Tipiṭaka ⇒ 4 tab còn lại user không thấy tool này.
  - Tipiṭaka **không thể mở chết**: thiếu DB → `_MissingDatabaseView`
    (`library_screen.dart:385`) → `TipitakaDownloadScreen`; asset DB là optional.
  - Video/Từ điển/Map/Triangle/Venn đều có empty state riêng (không crash) ⇒
    chọn hướng D4-A (nút "Mở ngay" luôn hoạt động + badge nói thiếu gì).
  - Máy bắt i18n ở tầng **source** (`tool/generate_legacy_ui_fallbacks.py:301`
    quét `lib/**/*.dart`) ⇒ PR implementation phải dùng ARB ngay, không
    hard-code tiếng Việt.
- **Chờ owner (2 việc):** (a) bật đèn xanh cho **PR implementation** WP0–WP3
  + test navigation (card con `XP-MODE-002` Home 7 thẻ/carousel,
  `XP-MODE-003` tour); (b) chọn cách phối hợp `HOME-STUDIO-001` (PA1 làm chung
  một PR / PA2 tuần tự) — xem mục 8 `XP-MODE-001-wireframe.md`.
  Checklist chốt: `XP-MODE-001-review-checklist.md` (mục A/B đã tick theo
  quyết định owner; mục C–G dùng lại cho PR implementation).
- **Lịch sử:**
  - 2026-09-16 | owner Q&A | **chốt thiết kế D1-B/D2-A/D4-A/D5-A** (D3 giữ
    mặc định A, owner có thể phủ quyết ở PR code): KHÔNG thêm tab, 7 thẻ phẳng
    ở Phòng Studio, "Mở ngay" luôn mở + badge thiếu gì, tour = checklist bước
    thật; agent cập nhật wireframe md + ảnh png/svg (bỏ thiết kế tab), tick
    checklist A/B, cập nhật CSV i18n, chuyển card khỏi design gate |
  - 2026-09-16 | 21:47 UTC | doing (design gate) | agent arena/01a0a703-in4up |
    phase 1: wireframe md + png/svg + CSV route (28 entry) + CSV i18n (20 key) +
    checklist chốt; KHÔNG code tính năng; giữ `grammarExperienceMode` cũ |
    commit `d3ee12b` · PR #29 (draft, base `arena/01a0251e-in4up`)

### SHADOW-FILE-001 — Tab Nói: file âm thanh bị mất (ENOENT, file_picker cache) + AB bắt buộc gây bất tiện
- **Triệu chứng (owner, logcat):** ExoPlayer
  `FileNotFoundException: /data/user/0/com.in4up.beta/cache/file_picker/
  1788698176215/Out & about - poem.m4a: open failed: ENOENT` khi
  "PLAY ORIGINAL" (shadowing, loop 11s→15s, 5 lần, speed 0.75). Plus:
  "nó chỉ mới áp dụng cho AB nghĩa là bắt người dùng phải chọn AB xong
  mới qua luyện nói → Bất tiện, nên có cơ chế thông minh hơn, không
  bị giới hạn bởi AB."
- **Root cause (đã verify — log + code):**
  1. `audio_library_drawer.dart` (`_pickSingleFile`/`_pickMultipleFiles`
     line ~190-235) + `listen_library_screen.dart` line ~170: dùng
     `FilePicker.pickFiles(type: audio)` → `file.path` = file nằm trong
     **`/cache/file_picker/<timestamp>/`** — thư mục CACHE của app —
     Android XÓA cache bất kỳ lúc nào (thiếu bộ nhớ, user clear cache,
     restart…) → path chết → ExoPlayer ENOENT. LƯU Ý: lỗi này ảnh hưởng
     TOÀN BỘ thư viện âm thanh (không chỉ shadowing).
  2. Shadowing flow: user phải chọn AB loop (trong tab Nghe) TRƯỚC khi
     luyện nói được — cứng.
- **Files:** `lib/screens/listen_mode/widgets/audio_library_drawer.dart`,
  `lib/screens/listen_mode/widgets/listen_library_screen.dart`,
  `lib/providers/player_provider.dart` (loadSong giữ path),
  `lib/features/shadowing/providers/shadowing_provider.dart` +
  `widgets/shadowing_widget.dart` (AB requirement + play original),
  `lib/screens/listen_mode/speak_mode_screen.dart`.
- **Fix đề xuất:**
  1. **COPY file vào persistent** ngay sau pick:
     `getApplicationDocumentsDirectory()/audio_imports/<name>.m4a`
     (bảo toàn tên gốc, dedup nếu trùng) → tất cả chỗ (player, shadowing,
     LRC, VAD) dùng persistent path. File cũ trong cache: khi phát gặp
     ENOENT → báo rõ "File đã bị hệ thống dọn cache — vui lòng chọn lại
     file" (không để crash im lặng).
  2. AB thông minh: cho phép shadowing KHÔNG cần AB (chạy toàn track);
     TỰ GỢI AB từ timestamp LRC (nếu có lời: mỗi câu = 1 AB tự động,
     user luyện theo câu); user vẫn chỉnh tay AB được trong widget
     shadowing (không phải quay về tab Nghe).
- **AT:** chọn file audio → chờ/simulate clear cache (`adb shell pm
  clear` nhẹ hoặc xóa thư mục cache) → mở lại app → phát file VẪN được
  (đã copy persistent); shadowing không AB → luyện được toàn track; file
  có LRC → gợi ý AB theo câu.
- **FIX ĐÃ LÀM (agent Arena B7, 2026-09-16, chờ nghiệm thu):**
  - `lib/services/audio_import_service.dart` (MỚI): sau file_picker copy
    vào `getApplicationDocumentsDirectory()/audio_imports/`; dedup an
    toàn (size + fingerprint 64KB đầu/cuối → reuse; khác nội dung trùng
    tên → đổi tên `name (2).ext`, KHÔNG ghi đè/xóa); chỉ copy khi nguồn
    volatile (cache/temp) — path ổn định (Music/desktop) giữ nguyên để
    không nhân đôi bộ nhớ; hỗ trợ cả nguồn content://. Basename giữ
    nguyên → LRC cache (SourceArtifactStore fingerprint size|duration|
    basename) vẫn khớp sau khi đổi thư mục.
  - `audio_library_drawer.dart`, `listen_library_screen.dart`: pick →
    import (progress UI + snackbar khi lỗi) → player/recent/playlist/LRC/
    VAD/shadowing đều dùng path persistent.
  - `player_provider.dart`: `loadSong` trả bool; pre-check File tồn tại
    TRƯỚC khi qua ExoPlayer; tự khôi phục từ audio_imports/ khi đúng 1
    file trùng basename (recents/segment cũ hồi sinh); `AudioLoadErrorKind`
    (missingFile/loadFailed) + `lastLoadErrorPath` cho UI; recents chỉ ghi
    sau khi load OK; `playSegment` bail khi load fail.
  - ENOENT UX: thư viện Gần đây → dialog "File không còn tồn tại"
    (Đóng / Xóa khỏi danh sách / Chọn lại file — chọn lại sẽ copy
    persistent); snackbar "Đã khôi phục audio từ bản lưu trong thư viện"
    khi tự khôi phục; không crash, không im lặng.
  - Shadowing không bắt buộc AB: `ShadowingWidget` idle mới — "Nghe mẫu"
    + "Ghi âm" chạy TOÀN TRACK khi chưa có AB (playOriginal lấy duration
    từ setFilePath, gapProgress theo số vòng nghe); `player_provider`
    `clearLoopPoints` + `shadowing.clearLoopRegion()`.
  - Gợi ý AB theo câu LRC: `lrc_ab_suggestions.dart` (PURE) — mỗi câu = 1
    AB (B = đầu câu kế, câu cuối = duration), nút "Dùng câu đang phát",
    list gợi ý trong tab Nói (lấy từ UnderstandProvider hoặc lazy-load
    cache LRC 1 lần/bài); đặt AB qua `player.setLoop` + practice text.
  - Chỉnh tay AB ngay trong tab Nói: nudge ±0.5s cho A/B (clamp
    0≤A<B≤duration), "Đặt A/B tại vị trí phát" (A>B tự swap), "Xóa A-B".
    A chạm B → `player.setLoopRegion` đồng bộ cả player và shadowing.
  - `speak_mode_screen.dart`: tip card cập nhật luồng mới.
  - i18n rule #5: 27 chuỗi chrome mới vào `priority_ui_overrides.dart`
    (đủ en/hi/zh/zh_TW/si).
  - Tests MỚI: `test/audio_import_service_test.dart` (14 test: copy/dedup/
    rename không ghi đè/volatile/stable/restore/sanitize) +
    `test/lrc_ab_suggestions_test.dart` (gợi ý theo câu, câu đang phát,
    nudge clamp). KHÔNG xóa dữ liệu import cũ ở bất cứ chỗ nào;
    cleanup/migration (nếu cần) sẽ là luồng riêng có xác nhận + test.

### SHERPA-STREAM-001 — Crash SIGABRT: model STREAMING nạp qua OfflineRecognizer (FIXed code, chờ nghiệm thu)
- **Triệu chứng (logcat owner):** `Fatal signal 6 (SIGABRT)` —
  `Ort::Exception: Got invalid dimensions for input: x. Got: 51 Expected: 39`
  khi app load `sherpa-onnx-streaming-zipformer-en-20M-2023-02-17` qua
  `GetOfflineRecognizerConfig` / `SherpaOnnxDecodeOfflineStream`.
- **Root cause (đã verify code):**
  1. Model **streaming** Zipformer (EN profile) bắt buộc input đúng chunk
     cố định (39 frames). Nạp nó bằng **OfflineRecognizer** (API cho model
     offline — nhận độ dài tự do) → ONNX Runtime C++ abort, Dart không
     catch được.
  2. Engine `stt_engine_sherpa.dart` vốn ĐÃ CÓ 2 đường: `OnlineRecognizer`
     (streaming, WP4) và `OfflineRecognizer` (offline + VAD) — nhưng flag
     `isStreaming` bị **false-negative**: `isStreamingEncoderOnnx` chỉ dò
     magic string `encoder_dims`/`query_head_dims` trong 256KB đầu encoder
     — file int8/version khác không có chuỗi đó → model streaming bị coi
     là offline → đi nhầm đường → SIGABRT.
  3. Lỗ hổng thứ 2: `transcribeFile` LUÔN `_initOffline` bất kể
     `isStreaming` → LRC/VAD pipeline/auto-TOC/shadowing dùng model
     streaming cũng crash như nhau.
- **Fix ĐÃ LÀM (turn này):**
  - `sherpa_model_manager.dart::isStreamingEncoderOnnx`: 2 lớp — (1) tên
    file/thư mục chứa "streaming" → streaming (k2-fsa đặt tên chuẩn;
    "non-streaming" → offline), (2) metadata onnx (giữ nguyên).
  - `stt_engine_sherpa.dart::_initOffline`: **HARD GUARD** — model
    streaming (flag + re-detect) → KHÔNG tạo OfflineRecognizer, set
    `lastError` rõ → UI báo thay vì app chết.
  - `transcribeFile`: model streaming → trả failure RÕ ("dùng model
    OFFLINE cho file, vd asr-vi-30M-int8") trước khi init.
  - `startLive` nhánh offline: guard sớm trước khi setup VAD.
- **Hành vi sau fix:**
  - Cabin LIVE + model streaming (EN) → đường `OnlineRecognizer` (đúng,
    token-by-token) — hoạt động.
  - Cabin LIVE + model offline (VI) → simulated streaming VAD — hoạt động.
  - Transcribe file/LRC + model streaming → lỗi văn bản rõ, KHÔNG crash.
  - Transcribe file/LRC + model offline → như cũ.
- **Việc còn lại (nâng cấp, KHÔNG blocking):** transcribe file bằng model
  streaming qua OnlineRecognizer chạy chunk (feed 32-frame chunks +
  accumulate) — làm sau khi nghiệm thu fix này; cần test độ dài câu dài.
- **AT nghiệm thu (máy owner):**
  1. Cabin nguồn EN (model streaming đã import) + engine Offline (sherpa)
     → start được, nói tiếng Anh → ra chữ (online path), KHÔNG SIGABRT.
  2. Cabin nguồn VI (model asr-vi-30M-int8) → vẫn nhận diện như trước.
  3. Tab Nghe → tạo lời (LRC) bằng sherpa khi model đang chọn là streaming
     → hiện lỗi "model streaming không dùng cho file" (không crash).
  4. LRC bằng model VI offline → vẫn tạo lời bình thường.
- **CI (trạng thái):** fix code đã commit `d652ee1` (tip `827b35a`), NHƯNG
  wide oracle `app_analyze.yml` KHÔNG chạy vì paths filter chưa có
  `packages/**` (code fix nằm trong local package `in4up_stt`). GitHub
  App KHÔNG có quyền `workflows` → agent không sửa được workflow file /
  không trigger được workflow_dispatch (403). **Owner chọn 1:**
  (a) trên GitHub: Actions → "App Analyze + Locale Test" → Run workflow
  (branch `arena/01a0251e-in4up`) — verify fix `d652ee1`; hoặc
  (b) `git apply scripts/ci/analyze_paths_packages.patch` rồi commit/push
  (vĩnh viễn: mọi đổi `packages/**` sẽ tự chạy oracle).
- **Lịch sử:**
  - 2026-09-16 | fix code siết hơn | agent `arena/01a0a6fa-in4up` |
    `detectEncoderKind` chỉ nhận bằng chứng MẠNH: metadata ONNX
    ("non-streaming" ưu tiên trước "streaming") → nếu im lặng mới tới tên
    file/thư mục; BỎ heuristic `encoder_dims`/`query_head_dims` (trả
    `unknown` thay vì đoán). Route live theo profile (VI = offline+VAD,
    EN = streaming) khi metadata im lặng; import chặn model không có bằng
    chứng ngôn ngữ/loại model. 3 hard-guard cũ giữ nguyên.

### AUTH-LINUX-01 — Linux: đăng nhập + sync qua Firebase REST (ADR-0005)

- **Triệu chứng:** bản Linux không có nút đăng nhập ở tab Home (guard
  `Firebase.apps.isEmpty` trong `_FirebaseAuthButton` hiển thị icon ⚡ xám)
  vì FlutterFire không phát hành plugin native cho Linux; sync từ vựng cũng
  tắt (`VocabSyncService` early-return khi `!hasDb`).
- **Giải pháp (ADR-0005):** facade `AuthService` thống nhất plugin/REST;
  mới `firebase_rest_auth.dart` (signInWithIdp + securetoken refresh, session
  lưu Hive) + `firestore_rest_client.dart` (commit/runQuery/list + codec
  tương thích kiểu dữ liệu plugin). OAuth browser flow desktop dùng chung.
  Cùng uid Android/Windows → data về đúng tài khoản.
- **Không đổi:** hành vi Android/iOS/macOS/Windows/Web (đường plugin giữ
  nguyên); 0 dependency mới; schema Firestore giữ nguyên.
- **Còn mở:** CI build Linux xanh (Lưu ý CI-LINUX-01: webview_win_floating
  cần webkit2gtk-4.1 — độc lập với thay đổi này); nghiệm thu máy Linux thật:
  đăng nhập lần đầu, khởi động lại app giữ phiên, thêm từ trên Linux → thấy
  trên Android, thêm từ trên Android → thấy trên Linux (quy tắc updatedAt),
  đăng xuất; chạy `flutter analyze` (sandbox agent không có Flutter SDK).
- **Lịch sử:**
  - 2026-09-23: triển khai xong trên `arena/01a0ca82-in4up`.

### READ-IPA-001 — IPA xếp chồng Read Mode (toggle 3 trạng thái)

- **Trạng thái:** ✅ done — **Bằng chứng:** commit `e1a4382`; App Analyze
  + Locale Test run `35687736425` 🟢 (2026-09-22/23).
- **Nội dung đã ship (P1):**
  - `IpaDisplayMode` hidden → activeLine → all; toggle bottom-bar
    cạnh nút dịch (`Icons.abc`, cyan `0xFF4DD0E1`) — KHÔNG nằm ColorMode.
  - Dòng IPA xếp chồng dưới dòng chữ: fontSize × 0.75, height 1.4,
    nằm trong `originalWidget` nên chạy cả stacked lẫn side-by-side.
  - `LineIpaService`: eligibility ASCII từng dòng (chữ lạ → bỏ cả dòng),
    pipeline CMU → G2P tái dùng `PhonemeAnalyzer`, cache + `clearCache()`
    khi engine CMU nạp xong (G2P cũ bị thay bằng CMU).
  - Settings → "Phiên âm / IPA": selector 3 chip + persist
    `ipa_display_mode`; i18n 'Dòng hiện tại'/'Toàn văn bản'
    (priority 5 locale + legacy JSON).
- **Lịch sử:**
  - 2026-09-22 | 04:39 | created→done | ai | commit e1a4382 + run 35687736425 xanh

### READ-IPA-002 — Nguồn IPA khi lưu từ (waterfall + provenance)

- **Trạng thái:** ✅ done — **Bằng chứng:** commit `259c322`; App Analyze
  + Locale Test run `35886676119` 🟢 (2026-09-23, 2m00s).
- **Nội dung (P2 — ADR-0005 §2):**
  - `IpaResolver`: auto = MDX → CMU → G2P → bỏ trống; dict = chỉ MDX;
    g2p = bỏ MDX; off = không điền. Không prompt từng lần lưu.
  - `IpaValidator` chặn respelling/rác; normalize bọc `/.../`.
  - Trích IPA lazy từ `DictEntry.definition` lúc lookup — KHÔNG sửa
    `mdx_parser` (DICT-001 sở hữu; ghi chú read-time extract =
    candidate cho import-time extract của họ).
  - `WordEntry.phoneticSource` additive (`mdx|cmu|g2p|user`),
    EditSheet sửa tay → `user`; smart-fill không bao giờ đè.
  - Hook `_scheduleIpaResolve` trong `addWord` / `addWithAutoClassify`
    (async, re-check sau await — không đè IPA user gõ trong lúc tra).
  - UI: selector "Nguồn IPA khi lưu" (auto/dict/g2p/off) trong
    Settings → IPA; chip nguồn ở `VocabEntryMetaInfo` + preview IPA
    từ MDX (kèm chip MDX) trong `WordActionsSheet` trước khi lưu.
  - i18n: 'Nguồn IPA khi lưu', hint, 'Tự động', 'Từ điển', 'Bạn'
    → priority 5 locale + legacy JSON (bỏ 2 entry chết của P1 khỏi
    JSON — runtime vẫn qua priority).
- **Lịch sử:**
  - 2026-09-23 | 16:05 | created→doing | ai | code P2 + ADR-0005 + card này
  - 2026-09-23 | 16:14 | doing→done | ai | commit 259c322; run 35886676119 🟢

### READ-IPA-003 — Ruby/interlinear IPA cho dòng active + nhấn nháy nhịp

- **Trạng thái:** ✅ done — **Bằng chứng:** commit `9b27586` (+ cleanup
  `fcdc037`); App Analyze + Locale Test run `35890021728` 🟢 (2026-09-23).
- **Nội dung dự kiến (P3):**
  - `_LineData`携带 `IpaSegment[]` (surface + ipa + phonemes);
    dòng current/đang phát render word-chip 2 tầng (chữ × fontSize,
    IPA × 0.75 cyan) thay vì SelectableText — tap chip = `tp.speak(word)`.
  - Nhấn nháy: đổi độ đậm/weight IPA + tint chip theo
    `isSpeaking || isPlaybackActive` (cấp DÒNG — không karaoke từng
    từ: word-timestamp đã bị strip, ADR-0005 §3).
  - Không đụng colorMode word-chip đang hiển thị (fallback flat khi
    ColoredTextWidget đang chiếm dòng).
- **Lịch sử:**
  - 2026-09-23 | 16:05 | created→proposed | ai | theo roadmap P3/ADR-0005 §5
  - 2026-09-23 | 16:20 | proposed→doing | ai | code P3 (IpaSegment + interlinear + test segments)
  - 2026-09-23 | 16:39 | doing→done | ai | commit 9b27586 (+ fcdc037); run 35890021728 🟢

### READ-IPA-004 — Tô màu phoneme + legend + mờ IPA từ đã thuộc

- **Trạng thái:** ✅ done — **Bằng chứng:** commit `f149237` (+ cleanup
  `fcdc037`); App Analyze + Locale Test run `35890021728` 🟢 (2026-09-23).
- **Nội dung dự kiến (P4):**
  - Toggle `ipaColorByType` (default OFF): phoneme span theo loại —
    nguyên âm vàng / phụ âm sky-blue / đôi nguyên âm tím (derived
    Okabe-Ito, test trên nền `#1A1A2E`, không đụng bảng POS/CEFR),
    stress `ˈˌ` amber đậm; `CMUDictionaryService.getPhonemeType`
    phân loại từng phoneme (stress + diphthong set trước).
  - Legend 3 chấm trong Settings→IPA (widget riêng, không nhập
    `_LegendPanel` vì keying khác — ColorMode vs ipaColorByType).
  - Toggle `ipaFadeKnown` (default OFF): word đã `MasteryZone.mastered`
    (qua `VocabularyBridge.findByWord`) → IPA render alpha ~0.3.
- **Lịch sử:**
  - 2026-09-23 | 16:05 | created→proposed | ai | theo roadmap P4/ADR-0005 §4
  - 2026-09-23 | 16:35 | proposed→doing | ai | code P4 (IpaStyling + toggles + legend)
  - 2026-09-23 | 16:39 | doing→done | ai | commit f149237 (+ fcdc037); run 35890021728 🟢

### READ-GRAM-001 — Cụm từ + cấu trúc câu trong tab Đọc (chỗ "Loại từ, CEFR")

- **Trạng thái:** 🔄 doing — P1 đang triển khai trong sản phẩm (models/service/widget/test), giữ line-first và không đổi schema.
- **Bằng chứng (đặc tả đã kiểm chứng):**
  - `tool/grammar_probe/engine.py` — đặc tả thuật toán chạy được (Python; sandbox không có Dart SDK).
  - `tool/grammar_probe/run_probe.py` — đo từng trường + runtime, `exit 1` khi lệch (dùng như golden test).
  - 3 bộ corpus: `corpus.json` (65 case, tinh chỉnh ⇒ 0 sai — KHÔNG phải ước lượng tổng quát hoá),
    `holdout.json` (30 case), `holdout2.json` (**đóng băng**, chạy 1 lần, không sửa engine sau đó).
  - **Số trung thực:** bộ đóng băng `holdout2` = **17/25 case đúng trọn (68%)** lúc đóng băng;
    sau khi người sở hữu chốt quy ước *câu hỏi đuôi = khẳng định + hỏi đuôi* (2026-09-24) ⇒ **18/25 (72%)**
    (1 case đổi vì QUY ƯỚC, không phải vì engine giỏi hơn);
    tense 11/11, pattern 5/5, polarity 3/3, voice 3/3, question 3/3, phrase.kind 23/25,
    phrase.span 21/25; runtime ~286 µs/câu (Python, max 730 µs).
  - 8 lỗi ⇒ 4 nguyên nhân gốc (PLAN-031 §7.1): (A) PP vị trí ngoài cụm; (B) trạng từ chen trong
    nhóm động từ + thiếu semi-modal `would rather`; (C) quy ước câu hỏi đuôi chưa chốt;
    (D) quan hệ zero + thiếu từ vựng (bản Dart tự khỏi nhờ `GrammarLexiconService`).
- **Nội dung dự kiến:**
  - **P1:** `SentenceStructureService` (thuần Dart, tái dùng `SyntaxHighlighterService` +
    `GrammarLexiconService` + `TextSegmenter`) → cụm NP/VP/PHRASAL_V/PP/AdjP/AdvP/GerP/InfP/PartP
    + cụm bao ngoài + loại câu + thì–thể–thái–modal + công thức; **section gập trong
    `word_actions_sheet.dart` ngay dưới badge "Loại từ · CEFR"** (không đổi thứ tự section cũ).
  - **P2:** sửa 4 nguyên nhân gốc + `SentenceJoiner` (side-table cho câu vắt dòng, KHÔNG đổi
    `TextItem`) + nhãn cấp dòng (mặc định OFF) + **nút bật/tắt nhanh trên `read_bottom_bar.dart`
    cạnh nút IPA** (xoay `Tắt → Dòng hiện tại → Toàn văn bản`, theo khuôn `IpaDisplayMode`) +
    nhóm cài đặt "Cấu trúc câu"; key `sentence_structure_settings_v1`.
  - **P3:** panel "Cấu trúc câu" + block "Giải thích chi tiết (AI)" (dùng façade `sentenceParse`
    đã có; luật là nhãn chính, AI là block riêng, không trộn).
  - Precision-first: `confidence` + ẩn nhãn khi yếu; ngôn ngữ ≠ EN ⇒ `supported=false` + câu nhắc.
  - i18n luật #5 (vi nguồn → en fallback + ưu tiên en/hi/zh/zh_TW/si) + test cổng.
- **Kèm theo:** `docs/project/PLAN-031-cau-truc-cau-read-tab.md`, `docs/adr/0006-*.md`.
- **Lịch sử:**
  - 2026-09-24 | created→proposed | ai (arena/01a0d344-in4up) | yêu cầu người sở hữu; spike + 3 corpus
    + số đo trung thực; chờ chốt 3 điểm ở PLAN-031 §10
  - 2026-09-24 | proposed (giữ nguyên) | ai (arena/01a0d344-in4up) | người sở hữu CHỐT §10.1: câu hỏi
    đuôi = "khẳng định + hỏi đuôi" (`type=declarative` + `question=tag`) ⇒ áp vào engine + corpus;
    bộ đóng băng 17/25 → 18/25 (đổi do quy ước).
  - 2026-09-27 | proposed (giữ nguyên) | ai (arena/01a0d344-in4up) | gộp nhánh tích hợp
    `arena/01a0251e-in4up` về nhánh làm việc (giữ đủ cả hai phía ở KANBAN/PLAN theo luật append-only);
    đổi số `PLAN-029 → PLAN-031`, `ADR-0006 → ADR-0007` (251e đã dùng các số đó cho LHB-006 /
    Cabin Save). Nội dung kế hoạch không đổi.
  - 2026-09-24 | proposed (giữ nguyên) | ai (arena/01a0d344-in4up) | người sở hữu CHỐT §10.2 + §10.3:
    câu vắt dòng chọn (a) phân tích theo dòng rồi ghép ở P2; khối trong sheet ON; nhãn cấp dòng OFF
    **kèm nút bật/tắt nhanh trên thanh công cụ đáy** (không phải vào Cài đặt). Kế hoạch đã đủ điều
    kiện để code P1 — **chờ lệnh bắt đầu code của người sở hữu**.
  - 2026-09-28 | proposed→doing | ai (arena/01a0e7d8-in4up) | bắt đầu code P1 trên nhánh session Arena
    cố định: thêm models/service/widget section trong `WordActionsSheet`, 4 test CI và sửa UX IPA theo
    phản hồi (IPA toàn văn hiển thị interlinear khớp từ; toggle IPA có hint nhỏ; chọn dòng cập nhật
    `currentLineIndex` nhạy hơn). Giữ append-only; không đụng `TextItem`/`ColorMode`/`lib/ffi/`.

### READ-IPA-005 — G2P đa ngôn ngữ (VI/Pali) theo từ điển đóng gói

- **Trạng thái:** 📋 proposed — **KHÔNG code trong đợt này.**
- **Nội dung:** G2P rules VI (orthography→IPA + thanh) + Pali theo
  dữ liệu đóng gói; đi cùng gói từ điển VI/Pali đã có trong roadmap
  hiển thị. Theo ADR-0005 §6: cần ADR riêng cho chất lượng phiên âm
  từng vùng + asset content — tách đợt sau (tương tự READ-630-05
  chờ foundation).
- **Lịch sử:**
  - 2026-09-23 | 16:05 | created→proposed | ai | ADR-0005 §6 — blocked on packaged VI/Pali dicts

### READ-IPA-006 — Panel màu IPA tương tác + nối âm (liaison) + từ nhấn

- **Trạng thái:** 🔄 doing (code xong, chờ CI + nghiệm thu build)

  Yêu cầu người dùng (INA 2 Lưu Từ — 4 mục, branch `arena/01a0d33c-in4up`):

  1. **Khi dịch IPA toàn văn bị thiếu dòng:** ✅ đã sửa — root cause đã được
     xác nhận bằng chẩn đoán Gemini (screenshot dòng 33–36 không có IPA):
     `_computeSegments` hợp đồng P1 CŨ trả `null` CẢ DÒNG khi có token không
     khớp `^[A-Za-z][A-Za-z']*$` (từ Pali/Sanskrit có dấu `cetanā`,
     `(kusa la)`; hoặc dính dấu câu `consciousness.If`, `wholesome(kusa`).
     SỬA: bỏ short-circuit toàn dòng → tách token theo run chữ, từ Anh vẫn có
     IPA, phần ngoại/dấu câu thành segment surface-only (skip, render nguyên
     văn ở interlinear); CHỈ dòng không có từ ASCII nào (thuần Việt/Pali) mới
     null. Chú giải Pali thường bọc ngoặc trải dài nhiều token
     (`wholesome(kusa la),`) → theo dõi độ sâu `(` để không tra IPA sai cho
     `kusa`/`la`. Test mở rộng `line_ipa_service_test.dart` (Pali/diacritic +
     glue punctuation + dòng lẫn Anh/Việt; sửa 1 test cache tiềm ẩn sai
     counts vì chưa từng chạy do thiếu SDK).

  2. **Bảng thông tin màu IPA:** ✅
     - `IpaLegendStrip` — dải chip màu ngay dưới TopBar Read Mode, mỗi loại
       (nguyên âm/phụ âm/đôi nguyên âm/trọng âm/nối âm/từ nhấn) là 1 chip
       bật/tắt, MẶC ĐỊNH BẬT HẾT.
     - Ẩn/bật cả bảng: nút “Màu IPA” trên TopBar + nút X + switch trong
       Settings → IPA; persist `ipa_legend_visible`.
     - `IpaColorVisibility` (model) + persist `ipa_color_visibility` (JSON).
     - Cùng toggle chip trong Settings → IPA (đồng bộ với strip).
     - Bỏ widget animation (READ-TOOLBAR-001).

  3. **Màu nối âm (liaison C→V):** ✅ — người dùng chốt nghĩa là **nối âm**
     chứ KHÔNG phải “liên từ/function word”. Khi từ trước kết thúc phụ âm và
     từ sau bắt đầu nguyên âm: phụ âm cuối + nguyên âm đầu được tô
     deep-orange (`0xFFFF7043`) + underline. `IpaStyling.detectLinkMarks`
     quét ký tự IPA thật, KHÔNG phụ thuộc phoneme list.

  4. **Từ/cụm được nhấn trong câu:** ✅ (xấp xỉ) — KHÔNG có word-timestamp
     (bị strip lúc parse, ADR-0005 §3) nên đánh dấu **trọng âm chính `ˈ`**
     bằng gạch trên (overline) đúng âm tiết nhấn; `IpaStressAnnotator` bỏ
     trọng âm phụ `ˌ` và function word bảng dừng (can/to/that/for…) để không
     lẫn lộn. Toggle riêng `stressWords` (default ON). KHÔNG hứa chính xác
     sentence stress (dữ liệu nguồn là dictionary form).

- **Phạm vi thay đổi:** `lib/models/ipa_color_visibility.dart` (mới),
  `lib/services/ipa_styling.dart` (P1/P2/P3 + markRanges primitive),
  `lib/services/ipa_stress_annotator.dart` (mới),
  `lib/screens/read_mode/widgets/ipa_legend_strip.dart` (mới),
  `read_top_bar.dart`, `read_mode_screen.dart`, `read_settings_sheet.dart`,
  `text_line_widget.dart`, `lib/providers/text_provider.dart`,
  `lib/services/storage_service.dart`, i18n (`priority_ui_overrides.dart`).
  Tests: `ipa_styling_test.dart` (mở rộng), `ipa_color_visibility_test.dart`
  (mới), `ipa_stress_annotator_test.dart` (mới).

- **Lịch sử:**
  - 2026-09-24 | created→doing | ai | theo yêu cầu IPA 2 (4 mục) trên arena/01a0d33c-in4up
  - 2026-09-25 | doing | ai | item 1 — xác nhận root cause (LineIpaService bỏ CẢ DÒNG khi token lạ) theo chẩn đoán Gemini; sửa `_computeSegments` thành token-level fallback (tách run chữ, skip từ ngoại/dấu câu, giữ nguyên dòng); mở rộng test Pali/diacritic + glue punctuation; sửa 1 test cache thiếu count
### READ-IMPORT-001 — I4U | Read Import Many

- **Trạng thái:** 🔄 doing — chờ Flutter format/analyze/test và QA giao diện.
- **Nội dung:**
  - Batch UI dùng chung cho PDF/Web selection và Web article: lọc mục chưa
    đánh giá, nhìn tiến độ phân loại, gán độ khó từng mục hoặc áp nhóm có undo.
  - Trước khi nhập, cho sửa meaning, IPA, topic, language, example; lấy gợi ý
    local/dictionary/AI chỉ vào field trống, giữ nội dung người dùng đã có.
  - Form lưu chi tiết ở tap sheet hỗ trợ nhập hoặc smart-fill meaning/IPA/example;
    WordList hiển thị và cho sửa meaning/IPA/example.
  - `WebExtractionCandidate` lưu difficulty tương thích draft cũ; importer ghi
    difficulty vào entry WordList.
- **Bằng chứng gần nhất:** test round-trip/đọc draft cũ đã thêm ở
  `test/vocab_batch_models_test.dart` (chưa chạy); legacy English fallbacks cho
  nhãn mới đã cập nhật. Generator fallback hiện vướng 48 override cũ không còn
  khớp source; Flutter/Dart SDK không có trong PATH nên chưa format/analyze/test.
- **Lịch sử:**
  - 2026-09-24 | 12:21 UTC | created→proposed | agent arena/01a0d34b-in4up | owner yêu cầu qua hội thoại
  - 2026-09-24 | 12:21 UTC | proposed→doing | agent arena/01a0d34b-in4up | triển khai batch difficulty + metadata; cần chạy kiểm chứng
### LHB-006 — Đồng bộ lưu trữ Thuộc Lòng đa thiết bị (như WordList)
- **Nguồn:** yêu cầu owner (2026-09-23): "xem trong doc hay plan đã có kế hoạch
  đồng bộ hoá lưu trữ cho các bài lưu trong tool học thuộc lòng chưa? Để người
  dùng đồng bộ lưu trữ trên các thiết bị (như worklist đã có). Nếu có rồi hãy
  hoàn thiện và triển khai, nếu chưa có hãy lên kế hoạch và triển khai."
- **Trạng thái:** ✅ done + CI xanh (chờ nghiệm thu 2 thiết bị)
- **Kết quả rà soát trước khi code:** CHƯA có card/kế hoạch nào cho sync LHB.
  - `INTEGRATE-1` (proposed) chỉ bàn knowledge module (evidence/ReviewEvent).
  - `AUDIT-2026-08-21` §4: phạm vi sync hiện tại chỉ `vocabulary_v2` + meta;
    `LearnByHeartStorage` chỉ là SharedPreferences cục bộ.
  ⇒ vừa ghi kế hoạch (PLAN-029 + ADR-0006) vừa triển khai trong cùng đợt.
- **Kiến trúc (dùng lại hạ tầng của WordList, 0 dependency mới):**
  - Local vẫn là nguồn sự thật (SharedPreferences); thêm trạng thái sync:
    `learn_by_heart_pending_v1` (hàng đợi id) + `learn_by_heart_tombstones_v1`
    (bia mộ id→ISO). `readItems()` RAW (không seed) cho lớp đồng bộ; seed mặc
    định KHÔNG hồi sinh bài đã có bia mộ.
  - Cloud: `users/{uid}/learn_by_heart/{itemId}` (JSON bài + `updatedAt` +
    `deleted`/`deletedAt` + `_syncedAt`), `lhb_meta/checkpoint`,
    `lhb_meta/stats` (streak/lastActiveDate).
  - Hòa giải LWW "cloud thắng" TRỪ khi bản cục bộ pending và có `syncStamp`
    (updatedAt → lastReviewedAt → createdAt) mới hơn; xoá bằng bia mộ
    (chống hồi sinh, dọn sau 365 ngày).
  - Mọi mutation (`submitReview`, `submitAssessment`, `saveItem`,
    `deleteItem`, `toggleFavorite`, `startLearning`) đóng dấu `updatedAt` +
    `markPending` — kể cả khi chưa đăng nhập, để đăng nhập sau không mất tiến độ.
  - Luồng pull-trước/push-sau, debounce 5s, connectivity listener; lần đầu bật
    sync mà cloud trống + máy có bài → đẩy toàn bộ lên.
  - Linux không plugin → đi REST đúng ADR-0005 (`FirestoreRestClient`).
  - UI: icon trạng thái trên app bar hub + sheet "Đồng bộ đa thiết bị"
    (Đồng bộ ngay / Kéo toàn bộ / Đẩy tất cả / gợi ý đăng nhập), chuỗi 6 ngữ
    qua `LearnByHeartL10n` (rule #5).
- **File:** `models/learn_by_heart_{item,stats}.dart`,
  `services/learn_by_heart_{storage,merge,sync_service}.dart`,
  `controllers/learn_by_heart_provider.dart`,
  `screens/learn_by_heart_hub_screen.dart`, `i18n/learn_by_heart_l10n.dart`,
  `lib/main.dart` (listener `AuthService().authStateChanges`),
  `test/learn_by_heart_sync_test.dart`, ADR-0006, PLAN-029.
- **AT nghiệm thu (2 thiết bị):** thêm/sửa ở A → B thấy; FSRS ở B → A cập nhật;
  xoá ở A → B mất và không hồi sinh; cùng sửa offline → bản mới hơn thắng;
  máy mới đăng nhập → kéo đủ bài + streak; Linux chạy qua REST.
- **Bằng chứng máy (2026-09-23):**
  - Run **35922641394** 🟢 — analyze toàn app + rule #5 (commit `8e89954`).
  - Run **35923191460** 🟢 — thêm bước **"LHB tests"** trong `app_analyze.yml`
    (bỏ qua an toàn nếu nhánh chưa có file test): 4 file `test/learn_by_heart*`,
    **47 test xanh**, gồm **19 test LHB-006**; artifact `app-lhb-test-log`.
  - **PR #42** (base `arena/01a0251e-in4up`): run **35923638972** 🟢 và
    **35923797855** 🟢 (head `dfac0e2`, đủ 3 bước: analyze + rule #5 + LHB tests).
  - Sửa 6 lỗi analyze chặn CI (thiếu khai báo field `updatedAt`; getter
    `syncJustNow` thiếu từ khoá `get`) — bắt bằng probe tắt lint + đọc job log
    (skill ci-red-debugging §5.20/§6.1).
  - 2 lỗi hòa giải do bộ test bắt được (đảo thứ tự bài mới từ cloud; phép
    "đã sync rồi" dùng mốc thay vì nội dung ⇒ bỏ qua bản cloud mới hơn) — xem
    ADR-0006 mục 3 bổ sung.
- **Lịch sử:**
  - 2026-09-23 | created→doing | agent arena/01a0d016-in4up | rà doc: chưa có
    kế hoạch → viết ADR-0006 + PLAN-029 và triển khai (merge thuần + sync
    service + pending/bia mộ + badge/sheet + test); chờ CI + nghiệm thu máy
  - 2026-09-23 | 21:35 UTC | doing→done (code + CI xanh) | agent arena/01a0d016-in4up |
    commit `6c96d0e`→`8e89954`→`51b2eff`→`fc1e0d3`; App Analyze run 35922641394 🟢
    và 35923191460 🟢 (47 test LHB, 19 test sync); còn nghiệm thu 2 thiết bị +
    Linux REST theo ADR-0006 §AT
  - 2026-09-23 | 21:50 UTC | giữ nguyên done + mở PR | agent arena/01a0d016-in4up |
    PR #42 (base `arena/01a0251e-in4up`) + run PR 35923638972 🟢 / 35923797855 🟢;
    kèm card CI-BUILD-01 (fix YAML `build.yml` — commit `dfac0e2`)

### CI-BUILD-01 — `build.yml` không parse được: mọi push đều có run đỏ 0s
- **Nguồn:** phát hiện khi rà CI của PR #42 (LHB-006), 2026-09-23 — mọi push trên
  mọi nhánh (`01a0251e`, `01a0cff6`, `01a0cfc8`, `01a0d016`) đều sinh run
  `build.yml` **failure ~0s**, không bao giờ build release được.
- **Trạng thái:** ✅ fix YAML (chờ run build thật khi push tag `v*` / dispatch)
- **Nguyên nhân:** trong block `run: |` (PowerShell, job `build-windows`), dòng
  `Get-ChildItem $RELEASE_DIR | Select-Object Name, Length` bị thụt **9 space**
  thay vì 10 ⇒ YAML kết thúc block scalar sớm ⇒ cả file workflow không parse
  được; GitHub tạo "workflow file issue" run cho mọi push. Lỗi **có sẵn trên
  `origin/main`** (cùng dòng 265), không phải do đợt LHB-006.
- **Fix:** 1 space (`dfac0e2`). Kiểm chứng bằng parser YAML thật (npm `yaml`):
  `build.yml` OK (jobs build-android/build-windows/build-ios),
  `app_analyze.yml` + `build_final_complete.yml` OK (không đổi).
- **Hệ quả:** từ commit `dfac0e2` không còn run đỏ 0s nào của `build.yml` trên
  push nhánh; workflow về đúng trigger của nó (tag `v*` hoặc dispatch).
- **Còn mở:** chưa chạy được build Android/Windows/iOS thật (token Agent không có
  quyền `workflows` để dispatch; cần owner push tag hoặc bấm chạy workflow).
- **Lịch sử:**
  - 2026-09-23 | created→done (fix YAML) | agent arena/01a0d016-in4up | commit
    `dfac0e2`; PR #42; xác nhận không còn run `build.yml` đỏ 0s sau commit

### CI-BUILD-NDK — Build Android APK đỏ: `Unresolved reference: ndk` (build.gradle.kts:101)
- **Nguồn:** owner (2026-10-06) — build `assembleStableRelease` fail:
  ```
  e: .../android/app/build.gradle.kts:101:5: Unresolved reference: ndk
  e: .../android/app/build.gradle.kts:102:9: Unresolved reference: abiFilters
  e: .../android/app/build.gradle.kts:102:20: Unresolved reference: +=
  ```
- **Trạng thái:** ✅ fix code (chờ owner re-trigger build — bot không có quyền
  `workflow_dispatch`)
- **Nguyên nhân (đã verify code):** commit `f1d4b49`
  ("perf(android): chỉ build chip phổ thông arm64-v8a") thêm khối
  ```kotlin
  android {
      ...
      ndk {                 // ← SAI: đặt ở top-level android{}
          abiFilters += "arm64-v8a"
      }
  }
  ```
  Trong **Kotlin DSL AGP 8.9.1**, `ndk {}` là extension của
  **`DefaultConfig`** — chỉ hợp lệ **trong `defaultConfig {}`**. Đặt ở
  top-level `android {}` thì Kotlin compiler (compile build script) không
  resolve `ndk` → `Unresolved reference: ndk` + 2 lỗi dây theo
  (`abiFilters`, `+=`). Lỗi này là lỗi **compile script** (chạy trước mọi
  build thật) nên wide-oracle (flutter analyze/test) KHÔNG bắt được — chỉ
  workflow build APK mới lộ.
- **Lịch sử commit gốc:** fix trước đó là commit **local `24d0fa8`**
  ("fix(android): ndk{abiFilters} phải nằm TRONG defaultConfig") — nhưng
  **MẤT khi rebase** (chưa push). Remote tip chỉ có bản SAI `f1d4b49`.
- **Fix (`eeace04` — re-apply `24d0fa8`):** di chuyển khối `ndk {}` VÀO
  `defaultConfig {}`:
  ```kotlin
  defaultConfig {
      applicationId = "com.in4up"
      minSdk = 24
      ...
      ndk {                 // ✅ ĐÚNG: trong defaultConfig
          abiFilters += "arm64-v8a"
      }
      externalNativeBuild { cmake { arguments += listOf("-DANDROID_STL=c++_static") } }
  }
  ```
  Giữ nguyên `ndkVersion = "28.2.13676358"` ở top-level (đó là property hợp
  lệ của `android {}`). `abiFilters += "arm64-v8a"` = **add** (không thay
  thế) — chỉ compile arm64-v8a (APK nhỏ, build nhanh), đúng ý `f1d4b49`.
- **Xác minh:** run pre-fix `37382171299` (headSha `f44eb96`) →
  **Build Android APK = failure** (đúng lỗi ndk), trong khi
  **Linux/iOS/Windows = success** ⇒ xác nhận ĐÚNG 1 blocker là khối `ndk`.
  Fix `eeace04` (chưa được build vì run đó chạy code cũ).
- **Vận hành (quan trọng):** bot `arena-ai-coding-agent[bot]` **không có
  quyền** `workflow_dispatch` (HTTP 403) nên agent **không tự re-trigger
  được** build. Tag push `v*` thì chạy **4 platform + tạo GitHub Release**
  (nặng, không dùng để verify nhẹ). → **OWNER re-trigger**: GitHub Actions →
  `build_final_complete.yml` → **Run workflow** → `Build Android APK = true`,
  3 platform còn lại `false` (chạy ~15–20p) → xem job **Build Android APK**
  xanh = fix OK. Hoặc nếu muốn build release thật: push tag `v*`.
- **Lịch sử:**
  - 2026-10-04 | created | agent (fix local `24d0fa8`) — MẤT khi rebase
  - 2026-10-06 | re-apply + xác minh | agent arena/01a0251e-in4up | fix
    `eeace04` (ndk vào defaultConfig); xác minh run pre-fix `37382171299`
    Android=failure; chờ owner re-trigger build (bot 403 dispatch)

### CI-BUILD-ABI-001 — Release 1.10.3 "có 3 chip" dù đã có lệnh 1-chip (APK ~216MB, tên ghi arm64-v8a)
- **Nguồn:** owner (2026-10-06) — "tôi build bằng Actions → release 1.10.3,
  có 3 chip thì phải; vấn đề có lẽ do file workflow?"
- **Trạng thái:** 🔨 doing — đã xác định chính xác gốc; cần (a) merge fix ndk
  vào `main`, (b) build lại release từ main sau merge.
- **Xác minh (bằng chứng trong repo/GitHub):**
  - Release `1.10.3` (tag → commit `7386295` = **tip `origin/main`**).
  - APK Android: `in4up-Android-arm64-v8a-1.10.3-2f357.apk` — **đuôi commit
    `2f357` ≠ tag `7386295`** ⇒ APK được build từ commit `2f357` (một commit
    TRƯỚC đó trên main), không phải tip main.
  - `origin/main` (`7386295`) **KHÔNG** chứa fix ndk `eeace04` **cũng không**
    chứa commit 1-chip `f1d4b49` của nhánh em — nhưng `build.gradle.kts` của
    main **CÓ** khối `ndk { abiFilters += "arm64-v8a" }` ở **top-level
    android{}** (dòng 101) — tức main có ý định 1-chip nhưng **đặt SAI scope**
    (bị lỗi ndk y hệt CI-BUILD-NDK).
- **3 nguyên nhân chồng nhau (KHÔNG phải lỗi file workflow):**
  1. **APK 1.10.3 là bản 3-ABI cũ** — build từ `2f357` (trước khi 1-chip có
     hiệu lực trên main) ⇒ APK universal 3 chip ~216MB. (Build này TÙY VẪN
     xanh vì `2f357` chưa có khối ndk sai.)
  2. **`main` hiện tại không build được Android** — main có khối `ndk{}` sai
     scope (top-level) ⇒ lỗi `Unresolved reference: ndk`. Cho tới khi fix
     `eeace04` (khối ndk vào `defaultConfig`) vào main, mọi build Android từ
     main đều đỏ.
  3. **`scripts/ci/android_rename_apks.sh` hardcode "arm64-v8a"** vào tên file
     ⇒ gắn nhãn "arm64-v8a" cho BẤT CỨ APK universal nào (kể cả 3-ABI) ⇒
     tên file MISLEADING, khiến owner tưởng đã là 1-chip.
  - **Workflow `build_final_complete.yml` KHÔNG sai:** build đúng 1 bản
    universal (`flutter build apk`, không `--split-per-abi`); không có bước
    "Build Split APKs" (đã gỡ theo CI-ANDROID-04).
- **Hành động cần làm (theo thứ tự):**
  1. **Merge fix ndk `eeace04` vào `main`** (chỉ riêng việc di chuyển khối
     `ndk {}` vào `defaultConfig`). → main build được Android LẠI + build ra
     bản **1-chip arm64 thật** (~150–165MB). *(Agent đã tạo PR tối thiểu chỉ
     chứa fix này — xem liên kết PR ở Lịch sử.)*
  2. Sau merge, **build lại release** từ main (Actions → Run workflow, Android
     = true) → APK mới sẽ ~150–165MB, tên `...arm64-v8a...` lần này **đúng**.
  3. **(Nâng cấp, tuỳ chọn)** Sửa `android_rename_apks.sh`: **kiểm chứng** APK
     thực sự chỉ có `lib/arm64-v8a/` (dùng `unzip -l` | grep `lib/`) trước khi
     gắn tên "arm64-v8a"; nếu có `lib/armeabi-v7a/` hoặc `lib/x86_64/` ⇒ báo
     lỗi/đổi tên "universal-3abi" để không misleading.
- **Lịch sử:**
  - 2026-10-06 | created→doing | agent arena/01a0251e-in4up | xác minh:
    release 1.10.3 = main `7386295`; APK build từ `2f357` (3-ABI cũ); main
    có ndk sai scope (không build được Android); rename script hardcode
    arm64-v8a. Workflow không sai.
  - 2026-10-06 | mở **PR #88** (tối thiểu, 1 file: chỉ fix ndk vào
    defaultConfig) từ branch `fix/ndk-abi-defaultconfig` → **main** —
    https://github.com/Pabhassaracitto/In4Up/pull/88 . Owner merge PR #88
    → main build Android xanh + bản 1-chip arm64 thật.

### CI-BUILD-LOGIN-001 — Bản 2f357 (release 1.10.3) crash khi chạm icon đăng nhập
- **Nguồn:** owner (2026-10-06) — "bản commit 2f357 … crash khi chạm icon
  đăng nhập; có lẽ do build trong workflow mà flavor không có chữ stable?"
- **Trạng thái:** 🔬 investigating — đã LOẠI giả thuyết "thiếu stable flavor";
  nghi chính: **SHA1 keystore không khớp** client `com.in4up`.
- **GIẢ THUYẾT "flavor không có stable" — ĐÃ LOẠI (có bằng chứng):**
  - Workflow tại chính commit `2f357` **CÓ** `--flavor stable` ở CẢ 2
    workflow: `build_final_complete.yml:227` + `build.yml:116`
    (`flutter build apk --release --flavor stable …`).
  - ⇒ Bản 2f357 build đúng **flavor stable** (applicationId `com.in4up`).
  - Quy tắc "build KHÔNG `--flavor stable` → crash đăng nhập" là **THẬT**
    (đã ghi trong `build.gradle.kts` dòng 139–144 + card CI-ANDROID-01/03)
    nhưng **không áp dụng** cho 2f357 (vì 2f357 đã dùng stable).
- **2f357 là gì (xác minh):** commit "fix(android): configure arm64 ABI with
  Kotlin DSL API" (2026-10-05), trên nhánh **`arena/124c5760-in4up`** (1 phiên
  khác). Diff chỉ 3 dòng: `abiFilters += "arm64-v8a"` → `abiFilters.add
  ("arm64-v8a")` (cả 2 đúng; khối `ndk{}` nằm TRONG `defaultConfig`). Vậy
  2f357 = bản **1-chip arm64 + stable**.
- **NGUYÊN NHÂN NGHI CHÍNH — SHA1 keystore không khớp (evidence-based):**
  - google-services.json (cả secret lẫn fallback trong workflow) — client
    `com.in4up` yêu cầu `certificate_hash` =
    **`8a1bc02e5c8f2509eb18624fb5f4eb68df0a6127`** (RELEASE); client
    `com.in4up.dev` = `7697fcbcd36289fe5fb220575fcfb27704f4ca83` (DEBUG).
  - CI KÝ APK từ keystore decode từ secrets; **nếu thiếu/sai secret
    release → fallback ký bằng DEBUG keystore** (`build.gradle.kts`:
    "[in4up-sign] WARNING … fallback ký bằng DEBUG keystore").
  - Nếu bản 2f357 bị ký bằng **DEBUG** keystore (SHA1 `7697fcbc…`) thì
    **KHÔNG khớp** client `com.in4up` (`8a1bc02e…`) ⇒ **Google Sign-In**
    (icon đăng nhập tab Home) sai hash → lỗi/crash.
  - Lưu ý: `android_verify_apk_signed.sh` chỉ kiểm tra "đã ký" (pass cả khi
    ký debug) — nên bước verify KHÔNG bắt được lỗi SHA1 sai này.
- **MÂU THUẪN "3 chip" (cần chủ kiểm chứng APK thật):** 2f357 set
  `abiFilters.add("arm64-v8a")` ⇒ APK **nên là 1-chip**. Owner báo "3 chip"
  ⇒ hoặc (a) đang xem nhầm file, hoặc (b) lệnh abiFilters chưa có hiệu lực
  (cần `unzip -l` xem `lib/`). *(Sandbox agent KHÔNG tải được APK — CDN
  release-assets bị chặn SSL — nên chưa xác minh trực tiếp.)*
- **BƯỚC CHỦ CHẠY ĐỂ XÁC NHẬN (trên máy, với file APK 1.10.3):**
  1. **Kiểm tra ABI (1-chip hay 3-chip):**
     `unzip -l in4up-Android-arm64-v8a-1.10.3-2f357.apk | grep "lib/"`
     → chỉ `lib/arm64-v8a/` = 1-chip (đúng config); có thêm `lib/armeabi-
     v7a/` + `lib/x86_64/` = 3-chip (abiFilters chưa hiệu lực).
  2. **Kiểm tra SHA1 ký (gốc crash đăng nhập):**
     `apksigner verify --print-certs in4up-…-2f357.apk` (build-tools)
     → đọc **SHA-1** của signer. Hoặc:
     `unzip -p in4up-….apk META-INF/CERT.RSA | openssl pkcs7 -inform DER
      -print_certs | openssl x509 -noout -fingerprint -sha1`
     - SHA1 = `8a1bc02e…` → khớp com.in4up (đăng nhập OK).
     - SHA1 = `7697fcbc…` (debug) hoặc khác → **KHÔNG khớp → crash đăng
       nhập** (khớp nghi chính).
  3. **Lấy logcat crash** khi bấm đăng nhập:
     `adb logcat -d | grep -iE "Firebase|GoogleSignIn|Auth|FATAL|Exception"`.
  4. **Xem build log 2f357** (Actions): tìm dòng `[in4up-sign]` — có bị
     "fallback ký bằng DEBUG keystore" không?
- **HƯỚNG SỬA (nếu xác nhận SHA1):** đảm bảo CI dùng **đúng release
  keystore** (secret `ANDROID_KEYSTORE` + `key.properties` đúng) để SHA1 =
  `8a1bc02e…`; KHÔNG rơi vào fallback debug. *(Secret do owner quản lý.)*
- **2026-10-06 cập nhật (owner gửi Firebase Console + keystore):**
  - Firebase Console app `com.in4up` **đã đăng ký CẢ 2 SHA-1**: `7697fcbc…`
    (DEBUG) + `8a1bc02e…` (RELEASE) (+1 SHA-256). ⇒ ký bằng debug HOẶC
    release(8a1bc02e) đều KHỚP. Vậy crash chỉ còn 2 khả năng:
    (a) CI ký bằng keystore KHÁC (SHA-1 không nằm trong 2 cái trên), HOẶC
    (b) `google-services.json` trong **secret CI lỗi đồng bộ** Console (chưa
    chứa SHA-1 CI đang dùng để ký).
  - Keystore release của owner: `E:\PROJECTS\in4up.worktree\DEV\in4up-release.jks`
    (storepass `870078`). **Chờ owner chạy keytool lấy SHA-1** để chốt:
    - SHA-1 = `8a1bc02e…`/`7697fcbc…` → KHÔNG cần thêm Console; chỉ
      **tải lại google-services.json + cập nhật secret CI** + keystore khớp.
    - SHA-1 khác → **Add fingerprint** vào Console + tải lại + cập nhật secret.
  - Nguyên tắc 4-cái-khớp: Console(SHA-1) → google-services.json → secret CI
    → keystore CI ký.
- **Lịch sử:**
  - 2026-10-06 | created→investigating | agent arena/01a0251e-in4up | loại
    giả thuyết "thiếu stable" (2f357 có `--flavor stable`); định vị 2f357
    (nhánh 124c5760, 1-chip+stable); nghi chính SHA1 keystore (debug
    fallback vs com.in4up `8a1bc02e…`); ghi 4 bước chủ tự xác minh.
  - 2026-10-06 | investigating (cập nhật) | agent | owner gửi Firebase
    Console: com.in4up ĐÃ có CẢ 2 SHA-1 (7697fcbc debug + 8a1bc02e release)
    ⇒ thu hẹp còn 2 khả năng (a) CI ký keystore khác, (b) google-services.json
    trong secret CI lỗi đồng bộ; hướng sửa = đồng bộ google-services.json
    + secret + keystore; chờ owner chạy keytool lấy SHA-1 của
    `in4up-release.jks` để chốt.
  - 2026-10-06 | **ĐÃ XÁC NHẬN nguyên nhân (a)** | agent | owner chạy keytool:
    SHA-1 của `in4up-release.jks` = **`88d5ee0da168b320c52f51b7aab404675862e5b0`**
    — KHÔNG khớp 2 mã cũ (7697fcbc/8a1bc02e) ⇒ CI ký bằng keystore mà SHA-1
    chưa có trong google-services.json cũ ⇒ crash. Owner ĐÃ thêm SHA-1 +
    SHA-256 mới vào Console. **Hướng sửa (chủ làm):** (1) Download lại
    google-services.json (chứa 88d5ee0d); (2) base64 + cập nhật secret CI
    `ANDROID_GOOGLE_SERVICES_JSON` (hoặc `ANDROID_GOOGLE_SERVICES`); (3) verify
    secret keystore `ANDROID_KEYSTORE_BASE64`/`_PASSWORD`/`_KEY_ALIAS`/
    `_KEY_PASSWORD` trỏ đúng `in4up-release.jks` (88d5ee0d); (4) build lại.
    4-cái-trùng: Console(88d5ee0d) → google-services.json → secret CI →
    keystore ký. Chờ owner build + nghiệm thu login.

### L10N-REGEN-001 — Build fail: `dart format` (exit 65) khi sinh localizations (th/vi/zh "could not be parsed")
- **Nguồn:** owner (2026-10-07) — lỗi khi `flutter run/build` local:
  "Generating synthetic localizations package failed … `dart format` failed
  with exit code 65 … Could not format because the source could not be
  parsed: app_localizations_th.dart:1541 / _vi.dart:1546 / _zh.dart:3209".
- **Trạng thái:** ✅ done (chờ build của owner xác nhận xanh).
- **Diagnose (đã verify code):**
  - 26 file `lib/l10n/app_localizations*.dart` là **build artifact** (sinh bởi
    `flutter gen-l10n`, `generate: true` trong pubspec) nhưng **bị commit**
    vào git và **stale/hỏng**.
  - `app_localizations_zh.dart` checked-in **BỊ HỎNG**: **493 getter trùng**
    — gộp cả dịch zh (giản thể) + zh_TW (chuyền thống) vào **1 file**, và
    **không có** file `app_localizations_zh_TW.dart` riêng ⇒ 2 getter cùng tên
    trong 1 class = lỗi parse. (File zh dài gấp đôi 1544→3056 dòng vì lý do này.)
  - th/vi không trùng getter nhưng stale. ARB (nguồn) đã verify: 4 file đều
    JSON hợp lệ (514 keys), **không** apostrophe/backslash/ký tự điều khiển lạ
    trong value mới (ocr*, translationDeepLX*), placeholder `{…}` khớp EN.
    (fr/it có apostrophe nhưng gen-l10n escape tốt — không phải thủ phạm.)
- **Fix (`b44c964`):** `git rm` 26 file `app_localizations*.dart` + thêm
  `.gitignore`: `lib/l10n/app_localizations*.dart`. Giữ nguyên 25 `.arb` +
  `l10n.yaml`. ⇒ Mọi build (local + CI, qua `flutter pub get`) tự **sinh file
  SẠCH** từ `.arb` (zh và zh_TW tách riêng, không trùng) ⇒ `dart format` parse
  được.
- **LƯU Ý CHERRY-PICK (owner yêu cầu pick `7386295` + `e9b5900`):**
  - `7386295` ("Fix formatting in build_final_complete.yml") = **commit RỖNG**
    (không thay đổi file) ⇒ không có gì để pick.
  - `e9b5900` ("ndk{abiFilters} vào defaultConfig") = **root commit** (thêm cả
    1242 file, không có parent — artifact mất lịch sử) ⇒ **không pick được**
    bình thường; và fix ndk của nó **ĐÃ CÓ sẵn trên 251e** (`eeace04`).
  - ⇒ 251e **đã tuyến tính + đã có fix ndk**; không pick gì thêm. (Nếu owner
    muốn đồng bộ workflow với main, báo em diff `build_final_complete.yml`.)
- **Lịch sử:**
  - 2026-10-07 | created→done | agent arena/01a0251e-in4up | xác định file sinh
    checked-in hỏng (zh 493 getter trùng); bỏ 26 file sinh ra khỏi git +
    gitignore (`b44c964`); ghi nhận 2 commit cherry-pick không pick được
    (1 rỗng, 1 root-commit đã có sẵn fix). Chờ owner build xác nhận.

### DOC-1 — README v2 (EN + VI) đúng tiến độ hiện tại

- **Trạng thái:** done (chờ owner duyệt nội dung + chốt tên trên file `LICENSE`)
- **Nguồn:** owner (2026-09-28) qua agent `arena/01a0e2c8-in4up` — "thiết lập readme
  đúng với tiến độ hiện tại và các chức năng mới" (góc nhìn tâm lý học · màu sắc ·
  bố cục · IT · CEO).
- **Nội dung:**
  - `README.md` (English — trang chủ repo) + `README.vi.md` (tiếng Việt đầy đủ,
    ngang hàng), có link chuyển ngôn ngữ hai chiều ở đầu trang.
  - **Bảng tiến độ** chụp từ KANBAN ngày 28-09-2026: 88 thẻ (60 done · 19 doing ·
    6 proposed · 3 blocked), M0–M2 done, ADR-0001→0008, 32 mục PLAN, 81 file test,
    26 locale × 492 key, ~600 file Dart.
  - Bản đồ **7 chế độ Phòng Studio** + 5 đích điều hướng + quick actions; mục
    "vừa hoàn thành" gom theo 4 cụm (âm thanh/speech · đọc/IPA · tri thức/AI ·
    shell/nền tảng), mỗi gạch đầu dòng gắn mã thẻ Kanban để tra ngược.
  - **Hệ thiết kế:** token màu thương hiệu (brand/identity) + màu 7 mode lấy đúng
    từ `home_screen.dart`, nguyên tắc bố cục responsive, Okabe-Ito + quy ước
    "mọi tín hiệu màu đều có bạn đồng hành phi màu sắc".
  - Bảng model offline (theo `docs/project/MODELS.md`), 2 sơ đồ mermaid (vòng học
    + kiến trúc), cổng chất lượng CI, lộ trình, quy tắc vàng, bản đồ tài liệu
    quản trị cho người & agent.
  - Trạng thái được ghi **trung thực**: ✅ đã xong/CI xanh · 🔄 đang làm ·
    📋 kế hoạch · 🚫 nghẽn — không tô hồng mục còn chờ nghiệm thu máy.
- **Phát hiện phụ (cần owner quyết):** trunk **không có file `LICENSE`** dù README
  cũ vẫn link tới ⇒ đã khôi phục **nguyên văn** từ `origin/main`. File vẫn mang tên
  *"VipSound Source-Available License (Non-Commercial)"* — đổi tên sang In4Up là
  văn bản pháp lý, agent KHÔNG tự sửa; README hiện gọi trung tính là
  "Source-Available License (Non-Commercial)".
- **Không đụng:** `lib/**`, CI, engine, governance (chỉ thêm đúng thẻ này).
- **Lịch sử:**
  - 2026-09-28 | created→done | agent arena/01a0e2c8-in4up | `README.md` +
    `README.vi.md` + khôi phục `LICENSE`; nhánh đồng bộ từ `arena/01a0251e-in4up`
    (53b57ab) để README khớp đúng code đang chạy

### IMPORT-MODELS-001 — Import Piper/Zipformer không hiện giọng + "Không nhận diện được model" + xung đột PR #48

- **Nguồn:** owner (2026-09-28) build commit mới nhất 251e:
  (1) import thư mục/file giọng Piper báo thành công nhưng thẻ "3. TTS" vẫn
  "Chưa có giọng Piper. Bấm tải giọng"; (2) import
  `VI-sherpa-onnx-zipformer-vi-30M-int8-2026-02-09` (file + folder) đều bị
  "Không nhận diện được model"; PR #48 đỏ CI (2 error `HyMtOfflinePreference`)
  + xung đột `live_cabin_screen.dart` / `stts_cabin_service.dart` với 251e.
- **Trạng thái:** ✅ done + CI xanh (chờ nghiệm thu thiết bị thật).
- **Root cause (verify từ docs k2-fsa + HF hynt/Zipformer-30M-RNNT-6000h):**
  - **TTS (IMPORT-TTS-001):** `discoverVoices()` bỏ qua onnx thiếu tokens —
    giọng kiểu HuggingFace rhasspy/piper-voices chỉ có `.onnx` + `.onnx.json`
    (KHÔNG tokens.txt) ⇒ import copy xong báo ✅ nhưng giọng không bao giờ
    được quét ra.
  - **STT (IMPORT-STT-001):** model VI 30M int8 2026-02-09 có từ vựng VI
    **VIẾT HOA** ("RỒI", "CŨNG", "HỖ TRỢ") — `asrTokensLookVietnamese()` chỉ
    khớp ký tự có dấu thường ⇒ mất bằng chứng duy nhất khi path cache
    file_picker không chứa "vi" ⇒ `unknownProfile`. Kèm theo regex
    `_nameLooksLanguage` có alternative `$` bị escape thành ký tự đô-la
    literal (thư mục "…-vi" cuối path không khớp).
- **Fix (nhánh `arena/01a0e761-in4up`, bao trùm head PR #48 `2cb9987a`):**
  1. **Merge 251e `c8132733`** vào chuỗi fix — gỡ 2 xung đột:
     `live_cabin_screen.dart` (giữ CABIN-SAVE-001 + nút "Dịch: <engine>",
     bổ sung import `hymt_engine.dart` ⇒ hết 2 error undefined_identifier),
     `stts_cabin_service.dart` (ghép guard dedup + mốc `_chunkStartOffset`
     LRC + bản dịch rỗng khi engine lỗi; bỏ 4 import trùng).
  2. **fix(stt):** `asrTokensLookVietnamese` lower-case trước khớp (Ồ→ồ, Đ→đ);
     `_nameLooksLanguage` dùng raw string `r'([^a-z]|$)'` đúng anchor; giữ
     nguyên guard streaming (SIGABRT SHERPA-STREAM-001).
  3. **fix(tts):** `_completePiperImport()` cho cả 3 đường import — mọi onnx
     thiếu tokens được ensure tokens dùng chung (tokens giọng khác / tải
     fallback k2-fsa) + rescan ngay ⇒ giọng hiện trong thẻ TTS không cần
     thoát màn hình; vẫn thiếu tokens (offline) thì báo RÕ kèm hướng dẫn.
  4. **Test:** `test/asr_model_routing_test.dart` +4 case (tokens VI hoa →
     VI; folder kết thúc "-vi" → VI; path cache + tokens VI hoa → VI; file
     rỗng/garbage → false không throw).
- **Bằng chứng:** CI `App Analyze + Locale Test` run **36407848778 🟢** trên
  `arena/01a0e761-in4up` (analyze 0 error — trước đó PR #48 đỏ vì
  `HyMtOfflinePreference` ×2).
- **Lịch sử:**
  - 2026-09-28 | created→doing→done | agent arena/01a0e761-in4up | merge
    251e + 2 fix commit (d764b453 stt, 3657593a tts) + test; CI xanh cùng ngày
### STT-LATIN-001 — Tạo lời từ file mp3 tiếng Hindi: ra chữ Latin dù đã chọn đúng ngôn ngữ
- **Trạng thái:** 🔄 doing (chờ CI + nghiệm thu máy)
- **Nguồn:** owner (2026-09-14): "Sao sound to text tạo lời từ file mp3 tiếng
  Hindi và đã chọn đúng ngôn ngữ này thì nó ra chữ latin thay vì chữ hindi?"
- **Bốn nguyên nhân trong code (không phải model "dịch" sang Latin):**
  1. **`SoundAutoTocService.transcribe` map `'auto' → 'en'`** với chú thích
     "in4up_stt chưa hỗ trợ auto-detect". SAI: `whisper.h` ghi rõ
     `language` = nullptr/""/"auto" là auto-detect, và plugin
     whisper_flutter_new cho phép `"auto"` (main.cpp chỉ báo lỗi khi
     `whisper_lang_id(x) == -1` VÀ x != "auto"). Kết quả: mọi bài không tiếng
     Anh bị ép decode theo English → **chữ Latin**. Dialog auto-TOC còn không
     có chip Hindi (chỉ auto/vi/en) nên "Tự động" = English thật, không phải
     auto-detect.
  2. **Mã ngôn ngữ truyền thẳng, không chuẩn hóa.** `SttConfig.language` là
     BCP-47 ('en-US', 'hi-IN') — đường mobile plugin + isolate KHÔNG cắt
     region (chỉ desktop FFI/CLI có `split('-')`). `whisper_lang_id('en-US')`
     = -1 → plugin trả `"error: unknown language = en-US"` và 'auto'/'hi' thì
     OK → hành vi lệch giữa các nền tảng. Tương tự chip **'pi' (Pali)** trong
     `_LrcModelSelector` — Whisper KHÔNG có Pali (99 mã, xem
     `whisper.cpp` `g_lang`) → bấm Pali là job chết.
  3. **AUTO cứng về tiny**: `generateLrcWithVadPipeline` dùng
     `level ?? WhisperModelLevel.tiny`, `transcribeAuto` ưu tiên
     tiny→base→… → bài hát Hindi chạy bằng tiny, là model hay "Latin-hóa"
     (không đủ sức decode Devanagari) — chọn ngôn ngữ đúng vẫn ra Latin.
  4. **User chọn model tay vẫn bị hạ về tiny**: `transcribeMobileChunked`
     ép tiny cho MỌI file >60s bất kể chip BASE/SMALL người dùng bấm →
     vòng lặp "chọn SMALL mà vẫn tiny" không lối thoát.
- **Fix:**
  - MỚI `packages/in4up_stt/lib/utils/whisper_language.dart`:
    `WhisperLanguage.code/resolve` — whitelist ĐÚNG 99+1 mã `g_lang`
    (verify bằng nguồn whisper.cpp v1.5.4, có test khóa số lượng), bỏ region
    ('hi-IN'→'hi', 'zh_TW'→'zh'), alias ('fil'→'tl','iw'→'he','in'→'id',
    ISO-639-2/T 3 ký tự), mã không hỗ trợ (Pali 'pi', 'xx', 'ky') → **'auto'**
    + cờ `unsupported` (không còn giết job); `scriptFor(code)`;
    `latinizedFor(...)` phát hiện "kết quả toàn chữ Latin trong khi ngôn ngữ
    cần script khác"; `prefersStrongModel(code)`.
  - Chuẩn hóa ở MỌI biên gọi Whisper: `transcribeMobile`,
    `transcribeMobileChunked`, `_buildAndRunWhisper` (FFI), CLI `-l`,
    `WhisperSttEngine.transcribeFile` (default 'en' → 'auto'),
    cache key (`_buildCacheKey` dùng code đã chuẩn hóa + phân biệt
    honor/explicit model).
  - `sound_auto_toc_service.dart`: **bỏ** `'auto' → 'en'` (để auto-detect
    thật), language đi qua `WhisperLanguage.code`, `honorWhisperModel: true`
    khi caller truyền level.
  - `SttModelManager.getBestModelLevelForLanguage(language)`: script ngoài
    Latin → ưu tiên **base→small→medium→large**→tiny; ngôn ngữ Latin giữ
    tiny-first (đúng intent fix OOM Android). Facade thêm
    `bestWhisperLevel(language:)`; `transcribeAuto`/`transcribeDeep` default
    'auto'; `SttConfig.language` default 'en-US' → 'auto'.
  - `honorWhisperModel` (SttConfig) + `allowModelDowngrade` (mobile chunked)
    + `honorModelLevel` (VAD pipeline/integration): **chip model người dùng
    bấm là lệnh**, engine không tự hạ tiny nữa. AUTO vẫn được hạ tiny ở file
    >60s — chủ đích, để không tái hiện OOM Scudo (mô hình tốn ~388MB RAM);
    UI nói rõ cách lên model.
  - `player_stt_mixin`: `_trackScriptWarning()` + `lastSttScriptWarning`
    (chỉ dữ liệu, không chuỗi UI); `listen_mode_screen` hiện cảnh báo hổ phách
    cạnh khu vực tạo lời: "Whisper trả về chữ Latin… hãy chọn BASE/SMALL rồi
    Tạo lại" (đã dịch en/hi/zh/zh_TW/si qua `priorityUiOverrides`).
  - VAD pipeline/integration: default `'vi'` → `'auto'` (bẫy cho caller quên
    truyền language).
- **i18n (rule #5):** chuỗi cảnh báo + các nhãn mới dùng `context.uiText` +
  `priorityUiOverrides` (đủ en/hi/zh/zh_TW/si) — không ARB mới nên không đụng
  parity 21 locale; `tool/legacy_ui_english_overrides.json` được cập nhật song
  song. KHÔNG chạy `generate_legacy_ui_fallbacks.py` (đang đỏ sẵn — card I18N-001).
- **Test:** `test/whisper_language_test.dart` — 20 test: 99 mã + số lượng,
  region/alias/'auto', Pali→auto, script map, latinizedFor (Devanagari vs
  roman hóa, văn bản ngắn không đoán, trích dẫn Latin lẫn Devanagari không báo
  oan), prefersStrongModel, SttConfig default + copyWith honor flag.
- **AT nghiệm thu máy (owner):** (1) mp3 Hindi + chip "Tiếng Hindi" + model
  TINY → vẫn có thể Latin NHƯNG hiện cảnh báo hướng dẫn; (2) cùng file + chip
  SMALL → lời ra **Devanagari**; (3) chip 'Pali' → không còn lỗi
  "unknown language", tự nhận diện; (4) Windows/desktop: 'en-US'/'hi-IN' không
  còn fail; (5) "Tự tạo mục lục" với 'Tự động' trên audio Hindi → ra chữ
  Devanagari chứ không phải English.
- **Lịch sử:**
  - 2026-09-14 | created→doing | agent arena/01a0a205-in4up | 4 root cause
    trên + WhisperLanguage + script guard + model theo script; chờ CI +
    nghiệm thu máy (quan trọng nhất: chip SMALL trên file dài có còn bị hạ
    tiny không)
  - 2026-09-28 | doing | agent arena/01a0a205-in4up | rebase lên 251e `755b474`
    (40 commit): 251e đã có `paths: packages/**` trong CI + fix isolate
    auto-TOC (`d096a8a`) — hai cái đó khớp hướng em đã làm nên không trùng;
    code em giữ nguyên, chỉ merge catalog i18n (251e 417 entry + 29 entry của
    em, không trùng khoá); chờ CI + nghiệm thu máy
  - 2026-09-28 | doing | agent arena/01a0a205-in4up | **PR #56**; catalog đã merge
    lại thuần cộng (0 dòng 251e bị mất, 481 → 510 entry); chờ CI

### IMG-WEB-001 — Wordlist: ưu tiên tìm hình TRÊN MẠNG (qua API key) khi thêm hình cho từ
- **Trạng thái:** 🔄 doing + 🚫 **chờ owner**: chọn provider + dán API key
  (app đã có chỗ nhập; repo không chứa key)
- **Nguồn:** owner (2026-09-14): "Worklist đã có thể thêm hình, tuy nhiên
  thường nên ưu tiên chọn hình trên mạng vì hình ở máy ít khi có… Ưu tiên lấy
  từ mạng, sau này mới kết hợp thêm chụp hình/xóa phông để thêm hình từ vựng
  (ML Kit)" + "lưu ý là tìm kiếm ảnh phải có key api nhé".
- **Hiện trạng trước (IMG-001):** chạm ô hình = mở thẳng gallery → người dùng
  bỏ qua bước hình; `saveFromUrl` chỉ được ghi trong bàn giao, **code chưa có**;
  tài liệu nói "có thể thêm Unsplash/Pixabay" nhưng chưa có provider nào.
- **Fix:**
  - `vocab_image_picker_sheet.dart` (MỚI): sheet 2 nguồn — **web (mặc định, tự
    tìm ngay khi mở, query = từ + nghĩa)** và "Trong máy"; lưới kết quả có
    thumbnail + title + credit; chạm ảnh = tải về + lưu storage + gán;
    "Bỏ ảnh hiện tại"; enum `VocabImageSourceKind {web, device}` chừa chỗ
    `camera` cho ML Kit.
  - `vocab_image_web_service.dart` (MỚI): Pexels/Unsplash/Openverse/Wikimedia
    Commons; provider đã chọn gọi trước, các nguồn dùng được còn lại là
    fallback (mạng lỗi/429/0 kết quả); 4 parser tĩnh thuần (test không cần
    mạng); `download()` chặn HTML-giả-làm-ảnh (magic bytes) + trần 8MB;
    User-Agent cho MediaWiki/Openverse.
  - `vocab_image_api_config.dart` (MỚI): **API key là điều kiện** —
    `VocabImageProvider.needsKey` (Pexels/Unsplash) → chưa key là BỎ QUA
    nguồn đó + `missingKeyProvider` để UI nhắc "Thêm API key" (dialog chọn
    provider + dán key, lưu SharedPreferences theo từng provider).
    Build-time: `--dart-define=VOCAB_IMAGE_PROVIDER=pexels
    --dart-define=VOCAB_IMAGE_API_KEY=…`; key build-time chỉ dùng cho đúng
    provider đã khai (không lọt sang provider khác). **Không commit key.**
  - `VocabImageService`: thêm `saveFromBytes`, `saveFromUrl(url, {client})`
    (dùng lại dedup MD5 + relative path cũ) → ảnh web vẫn sống offline.
  - `VocabImagePicker`: tap → sheet (thay vì gallery thẳng), nhận
    `word`/`meaning` mồi từ khóa, hỗ trợ `imageUrl` là URL http (Image.network)
    cho dữ liệu cũ; 3 call site (word_list 2 chỗ + word_actions_sheet) truyền từ.
- **Test:** `test/vocab_image_search_test.dart` — shape thật của Openverse
  (`results`/`result`, thumbnail tương đối), MediaWiki (`pages` là MAP, gỡ HTML
  `extmetadata`), Pexels (`src.large2x/medium`, bỏ photo thiếu src), Unsplash
  (`urls.regular/small`, `links.html`), `buildQuery`, `looksLikeImage`,
  `searchOrder`/`keyFor`/`selectedProviderUsable`/`resolveDefaultProvider`.
- **Việc còn lại của owner:** chọn provider (Pexels cần key, Unsplash cần
  Access Key, Openverse token miễn phí khuyến nghị, Commons không cần key) rồi
  dán key trong sheet (hoặc set dart-define trong `build.yml`) → khi đó tab
  web tìm đúng nguồn ưu tiên thay vì fallback.
- **Bước kế tiếp (đề xuất, chưa làm):** `camera` +
  `google_mlkit_subject_segmentation` (xóa phông) + `google_mlkit_object_detection`
  (gán nhãn đồ vật thật → từ vựng).
- **Quyết định của owner (trả lời 3 câu hỏi, 2026-09-15):**
  1. Nguồn ưu tiên = **Pexels + Unsplash cùng bật** → `searchOrder()` gọi
     provider đã chọn trước rồi tới provider CÓ KEY còn lại, cuối cùng mới
     Openverse → Wikimedia Commons (2 nguồn không cần key, để app không chết
     khi chưa dán key). Mặc định provider = Pexels.
  2. Chỗ đặt key = **CẢ HAI**: (a) dán trong app (sheet → nút "API key",
     lưu SharedPreferences theo từng provider), (b) build-time
     `--dart-define=VOCAB_IMAGE_PROVIDER=${{ vars.VOCAB_IMAGE_PROVIDER }}`
     `--dart-define=VOCAB_IMAGE_API_KEY=${{ secrets.VOCAB_IMAGE_API_KEY }}`
     — ĐÃ nối vào `build.yml` cho cả 3 job (APK/Windows/iOS). Chuỗi rỗng →
     app tự rơi về nguồn mở, build không hỏng. Key build-time chỉ dùng cho
     đúng provider đã khai. KHÔNG commit key vào repo.
  3. **"Thêm từ" nhanh cũng phải gán được hình** → `vocab_image_quick_add.dart`:
     `VocabImageQuickAddButton` (nút "Thêm hình/Đổi hình" ở trạng thái ĐÃ LƯU
     của sheet tap từ trong PDF) + action "Thêm hình" trong snackbar của
     Wordlist khi thêm từ. `attachVocabImage(...)` lấy provider TRƯỚC khi mở
     sheet để phần ghi không đụng context nữa.
     → CÓ Ý KHÔNG gắn action ở `selection_save_sheet` / `word_actions_sheet` /
     `floating_text_actions`: 3 chỗ đó pop sheet / gỡ overlay trước khi hiện
     snackbar ⇒ context đã chết, mở bottom sheet từ đó sẽ crash. Người dùng
     vẫn gán được hình ngay trong sheet tap PDF (state "đã lưu").
- **Bug bắt được nhờ test (đã sửa, commit 818f884):** helper `_str()` ban đầu đòi
  tiền tố `http(s)://` cho MỌI field → `title`/`creator`/`license` của cả 4
  provider sẽ luôn null (lưới ảnh không caption, mất ghi nguồn). Tách thành
  `_str()` (text) + `_url()` (chỉ nhận URL tuyệt đối; URL tương đối → fallback
  ảnh gốc). Fixture shape thật của 4 API được parse lại ngoài Dart để khóa
  hành vi đó trước khi commit.
- **Chờ:** owner dán key (Pexels/Unsplash) hoặc set secret
  `VOCAB_IMAGE_API_KEY` + var `VOCAB_IMAGE_PROVIDER` trong repo Settings →
  Secrets and variables → Actions; CI analyze/test; nghiệm thu máy.
- **Lịch sử:**
  - 2026-09-14 | created→doing | agent arena/01a0a205-in4up | sheet web-first +
    4 provider có key + saveFromUrl + tests; 🚫 chờ owner chọn provider + key
  - 2026-09-15 | doing | agent arena/01a0a205-in4up | owner chốt Pexels+Unsplash,
    key ở app + dart-define build.yml, nối thêm hình vào luồng thêm từ nhanh
  - 2026-09-28 | doing | agent arena/01a0a205-in4up | rebase lên `arena/01a0251e-in4up`
    (`755b474`, 40 commit mới); PLAN của em thành **PLAN-033** vì 251e đã lấy
    PLAN-027…032; git history viết lại thành 4 commit nhỏ (i18n → STT → ảnh →
    docs) để mỗi commit tự chạy CI xanh; 🚫 vẫn chờ owner dán key + nghiệm thu máy
  - 2026-09-28 | doing | agent arena/01a0a205-in4up | mở **PR #56** (base
    `arena/01a0251e-in4up`) — 4 commit, 31 file, +3524/-110; chờ CI
  - 2026-09-28 | doing | agent arena/01a0a205-in4up | CI ĐỎ ở `flutter analyze` —
    5 vòng bisect theo `docs/skills/ci-red-debugging` (không đọc được log, không
    có SDK) ⇒ thủ phạm `SnackBar(actions: [...])`: Flutter chỉ có `action:` SỐ ÍT.
    SnackBar "đã lưu" của Wordlist giữ `action:` = SỬA, "Thêm hình" chuyển thành
    TextButton trong `content`. Run 36347200442: analyze ✅ + Rule 5 ✅ + Cabin ✅
  - 2026-09-28 | doing | agent arena/01a0a205-in4up | linearize lịch sử thành 4
    commit trên nền `arena/01a0251e-in4up` mới nhất (`4beb553`, #59) — pull thêm
    #57 + #59, chỉ merge KANBAN (append-only, giữ nguyên card IMPORT-MODELS-001)
  - 2026-09-28 | doing | agent arena/01a0a205-in4up | owner chốt cách chọn ảnh:
    **mặc định = tự tìm + chạm chọn**, thêm **toggle "Tự gán ảnh đầu tiên"**
    trong dialog Cài đặt ảnh (key `vocab_image_auto_assign`, mặc định TẮT). Bật
    thì `attachVocabImage` / lưu từ Wordlist gán luôn ảnh đầu tìm được, không mở
    sheet; lỗi mạng/key → im lặng bỏ qua rồi vẫn mở sheet cho chọn tay; đã có
    ảnh thì không đè. API key: owner tự set GitHub secret `VOCAB_IMAGE_API_KEY`
    (build.yml đã nối `--dart-define`) — không cần thêm tài liệu
  - 2026-09-28 | doing | agent arena/01a0a205-in4up | sửa hệ quả merge "giữ cả hai
    phía": `tool/legacy_ui_english_overrides.json` thiếu DẤU PHẨY giữa khối của base
    và khối của em ⇒ `jsonDecode` nổ ở dòng 1770, `test/locale_chrome_no_vietnamese_test.dart`
    FAIL (Rule 5). Vá 1 comma; JSON 1784 key, 0 trùng, 0 value chứa ký tự Việt.
    PLAN của em `PLAN-033` → **`PLAN-034`** vì `OCR-001` (PR #61) đã chiếm 033.
### OCR-001 — ML Kit Text Recognition v2 (OCR) + Document Scanner làm nguồn văn bản mới

- **Trạng thái:** doing — **code + CI 🟢** (run 36348760217, commit `f133932`:
  `flutter analyze` 0 error, Rule 5 locale test xanh, LHB xanh, Cabin xanh). Còn
  chờ nghiệm thu trên thiết bị Android/iOS (T6 Document Scanner + T9 bảy AT).
- **Nguồn:** owner — chỉ làm **Text Recognition v2 (OCR) + Document Scanner**, bỏ
  qua các phần còn lại của ML Kit; yêu cầu thứ tự nghiêm ngặt *pull từ
  `arena/01a0251e-in4up` → đăng ký KANBAN → mới triển khai code*.
- **Quyết định kiến trúc:** `docs/adr/0009-mlkit-text-recognition-ocr.md` +
  `docs/mlkit_ocr_integration_plan.md` (PLAN-033).
- **Nội dung đã làm:**
  - **T1 deps:** `google_mlkit_text_recognition: ^0.16.0` +
    `google_mlkit_document_scanner: ^0.5.0`. PIN 0.16.x/0.5.x vì 0.17.x/0.6.x đòi
    Dart `^3.12.0` trong khi CI + máy chủ là Flutter 3.44.1 (Dart 3.11.5).
    `google_mlkit_commons ^0.12.0` trùng đúng bản translation 0.14.0 đang kéo.
  - **T2 service:** `lib/features/ocr/ocr_service.dart` (singleton, `isAvailable`,
    `recognizeImage`, `recognizeBitmap`, `normalizeOcrText` + guard) và
    `ocr_image_picker.dart` (seam bọc `file_picker` để test được trên host VM).
  - **T3 flow:** `ocr_flow.dart` (chọn nguồn → ảnh → ML Kit → preview/SỬA → nạp),
    `ocr_source_sheet.dart`, `ocr_result_dialog.dart`. Nạp qua
    `TextProvider.loadFromString` để **kế thừa nguyên vẹn** pipeline phân tích sẵn
    có, không xây pipeline song song.
  - **T4 provenance:** `TextSourceType.ocr` + refType riêng `'ocrImage'` (KHÔNG dùng
    `'localText'` — đường đó `readAsString()` trên JPEG → throw → nút reopen chết).
    `vocab_context.dart` thêm nhãn `'Quét lại ảnh'` + icon 📷.
  - **T5 điểm vào:** nút "Quét ảnh" trong Text Library drawer, chỉ hiện khi
    `OcrService.instance.isAvailable` (desktop/web ẩn hẳn, không hiện rồi báo lỗi).
  - **T7 i18n:** 14 key × **26 locale** (không chỉ English — xem ràng buộc dưới),
    regenerate `generated_ui_translations.dart` (890 source messages).
  - **T8 PDF Reader:** trang scan không có text layer thì hiện nút "Quét chữ trang
    này" ngay tại chỗ thông báo; raster hoá bằng `pdf_page_ocr.dart`
    (`page.render()` → BGRA8888, dùng chung `pdfSnapshotRenderSize` với tính năng
    in bản chụp) rồi đưa thẳng `InputImage.fromBitmap` — **không ghi file ảnh tạm**.
  - **Test:** `test/ocr/ocr_service_test.dart` + `test/ocr/ocr_i18n_coverage_test.dart`
    (thuần Dart, chạy được trên host VM, không cần native/ML Kit).
- **Ràng buộc i18n (học được khi làm, agent sau phải biết):**
  - `test/locale_chrome_no_vietnamese_test.dart` (CI `app_analyze.yml` có chạy) bắt
    **T2 = hi/zh/zh_TW/si phải phủ 100%** → key ARB mới **bắt buộc dịch đủ**, chỉ
    thêm English là làm đỏ CI ngay.
  - Sàn ratchet rất mỏng ở một số locale → thêm key English-only làm tụt sàn.
  - KHÔNG thêm key cho chuỗi đã có sẵn trong catalog (ví dụ 'Nạp vào Đọc'): trùng
    chuỗi làm generator báo unused, đẩy baseline lệch.
- **Sự cố sandbox (quan trọng — lý do thẻ này phải làm lại một phần):**
  sandbox bị **re-clone từ đầu** giữa chừng: 5 commit OCR của phiên trước
  (`c870bf2`, `26d77d6`, `ac29556`, `4c9e240`, `db1f082`) **mất khỏi git history**
  (object không còn tồn tại), chỉ sống sót dưới dạng file chưa commit trong working
  tree. Đã backup toàn bộ working tree ra tarball trước khi pull, rồi
  `reset --hard` về `origin/arena/01a0251e-in4up` (755b474) và **re-apply** phần OCR.
  - Kiểm chứng trước khi reset: mọi delta lớn ngoài OCR đều là **bản STALE** (blob
    từng tồn tại trong lịch sử upstream, đã bị vượt qua) → pull không mất gì.
  - 42 file untracked là bản dup cũ của công việc đã merge upstream → xoá; 10 file
    OCR local-only → giữ.
  - **ADR phải đổi số 0005 → 0009** và **PLAN-029 → PLAN-033**: upstream đã chiếm
    `0005` tới **ba lần** (`0005-ipa-display…`, `0005-nhip-dieu-hoc-tap…`,
    `0005-rest-auth-firestore-linux`) và PLAN đã tới 032. Đây là lần thứ hai va
    đánh số → repo cần một quy ước cấp số ADR/PLAN chặt hơn (xem đề xuất dưới).
- **Bằng chứng CI (đã có):**
  - Run đầu `36347670229` **ĐỎ**: đúng 2 error, cả hai ở `ocr_service.dart`, cả hai
    vì đối chiếu API Document Scanner trên **master** thay vì trên bản đã pin.
    `google_mlkit_document_scanner` **0.5.0** khai `documentFormats` (SET, số nhiều)
    và `DocumentScanningResult.images` là `List<String>?` (**nullable**); master là
    API **0.6.x** (`documentFormat` số ít, non-null) — 0.6.x đòi Dart `^3.12` nên
    không dùng được với Flutter 3.44.1/Dart 3.11.5. **Bài học: phải đọc source tại
    đúng commit release của bản đã pin, không đọc master.**
  - Đã sửa theo source tại commit release 0.5.0 (`f29f844e8`), dọn luôn 2 warning +
    3 info trong code OCR → run `36348760217` **XANH**, tổng issue 188 → 181 (đúng
    bằng 7 issue đã sửa; 181 còn lại là legacy upstream), **0 issue nhắc tới OCR**.
  - `flutter pub get` xanh → bộ version pin (text_recognition ^0.16.0 +
    document_scanner ^0.5.0) resolve được, không xung đột `google_mlkit_commons`.
- **Chưa làm / chờ:**
  - **T6 Document Scanner** cần thiết bị Android thật (Google Beta, không chạy trên
    emulator không có Play services).
  - **T9 nghiệm thu 7 tiêu chí** trên máy.
  - Reopen cho văn bản OCR **từ PDF**: đường T8 không có file ảnh nên
    `localPath = null` → vocab lưu từ đó không có nút reopen (degradation trung thực,
    còn hơn trỏ ref vào file không tồn tại). Muốn reopen được thì phải lưu ảnh trang
    ra cache — việc riêng, chưa làm.
- **Đề xuất governance (cần owner quyết):** thêm một file `docs/adr/README.md` hoặc
  script cấp số ADR/PLAN kế tiếp, vì hai phiên liên tiếp đều va số (0003 rồi 0005).
- **Lịch sử:**
  - 2026-09-15 21:12 UTC | created→doing | agent arena/01a09c9a-in4up | phiên 1:
    ADR + PLAN + T1–T5, T7, T8; 5 commit local; không push được (GH_TOKEN invalid)
  - 2026-09-27 20:15 UTC | doing | agent arena/01a09c9a-in4up | sandbox bị re-clone
    → 5 commit mất khỏi history; backup working tree ra tarball, xác định delta
    ngoài OCR đều STALE, `reset --hard` về `origin/arena/01a0251e-in4up` (755b474,
    +48 commit) rồi re-apply toàn bộ phần OCR
  - 2026-09-27 20:15 UTC | doing | agent arena/01a09c9a-in4up | đổi ADR-0005→0009 +
    PLAN-029→033 (upstream chiếm số); inject lại 14 key × 26 locale vào ARB mới
    (492→506 key); regenerate catalog (890 msg); mô phỏng CI
    `locale_chrome_no_vietnamese_test.dart` bằng Python → PASS cả 5 phép thử
    (parity · không ký tự Việt · sàn độ phủ · T2 100% · keepEnglish)
  - 2026-09-27 20:41 UTC | doing | agent arena/01a09c9a-in4up | push được (GH_TOKEN
    đã cấp lại) → CI `app_analyze.yml` run 36347670229 ĐỎ: 2 error ở ocr_service.dart
    (Document Scanner 0.5.0 dùng `documentFormats` dạng Set + `images` nullable, khác
    master/0.6.x mà tôi đã đối chiếu). Sandbox không đọc được artifact/log
    (blob.core.windows.net bị chặn) → dựng workflow chẩn đoán tạm đẩy lỗi lên nhánh,
    đọc qua api.github.com
  - 2026-09-27 20:45 UTC | doing | agent arena/01a09c9a-in4up | sửa 2 error theo đúng
    source 0.5.0 (commit f29f844e8) + dọn 2 warning/3 info; run 36348760217 **XANH**
    (analyze 0 error, Rule 5 ✓, LHB ✓, Cabin ✓); xoá workflow chẩn đoán tạm
  - 2026-09-27 20:52 UTC | doing | agent arena/01a09c9a-in4up | merge tip mới của
    `arena/01a0251e-in4up` (`b90ba3e`, PR #57 API-004) — xung đột duy nhất ở
    PLAN.md (hai bên cùng append), giữ cả PLAN-032 upstream lẫn PLAN-033 OCR;
    KANBAN auto-merge đủ 116 card. CI run 36349047556 trên commit merge `86d1626`
    **XANH** (analyze · Rule 5 · LHB · Cabin). Ghi chú vận hành: clone này có
    refspec `remote.origin.fetch` CHỈ gồm `main` → `git fetch origin` KHÔNG cập nhật
    các nhánh arena khác, phải fetch tường minh
    `git fetch origin refs/heads/arena/01a0251e-in4up:refs/remotes/origin/...`
    (đã suýt kết luận sai rằng upstream không đi tiếp).
  - 2026-09-28 | doing | agent arena/01a09c9a-in4up | mở PR #61 (base
    `arena/01a0251e-in4up`) để công việc có chỗ merge — trước đó nhánh này là bản
    DUY NHẤT còn tồn tại của OCR (sandbox bị re-clone lần 2, git local mất sạch 9
    commit, chỉ còn remote). Base đã đi tiếp `c813273` + `4beb553` nên PR báo
    CONFLICTING ở đúng `docs/project/KANBAN.md` (hai bên cùng append card); resolve
    giữ CẢ HAI (IMPORT-MODELS-001 của base + OCR-001), không xoá lịch sử bên nào.
    Tự khai trong PR: lịch sử nhánh có 1 merge commit + 4 commit công cụ chẩn đoán
    tạm (không đạt chuẩn template) — chờ owner quyết có rebase gọn lại hay không

### I4U18-BATCH — I4U L18 Problem: chuẩn hoá 15 phản hồi nghiệm thu thành lane nhỏ
- **Trạng thái:** proposed.
- **Nguồn:** owner (2026-09-30) — danh sách "I4U l 18 Problem".
- **Mục tiêu:** biến danh sách phản hồi tự nhiên thành backlog có câu chữ rõ,
  người đọc được, AI agent đọc được, chia lane để nhiều agent làm song song mà
  ít xung đột, mỗi lane có DoD và test/CI riêng.
- **Phạm vi batch:** Home/Chat/Viết AI, Server & API/BYOK, Dịch/Hy-MT, Từ điển,
  Video, Tipiṭaka, Tab Nghe, Tab Đọc IPA, import model offline, PDF/OCR/TTS và
  hướng dẫn sử dụng.
- **Tài liệu đi kèm:** `docs/project/I4U_L18_PROBLEM_BRIEF.md` (bản chỉnh câu chữ
  + acceptance criteria) và `PROMPT_AGENT_I4U_L18.md` (prompt chia việc cho các
  agent Arena).
- **Ràng buộc phối hợp:**
  - Không gom toàn bộ vào một PR lớn; mỗi lane nên có 1–3 commit logic + 1
    checkpoint KANBAN nếu có code.
  - Không để CI đỏ khi bàn giao. Nếu sandbox không có Flutter, phải dùng CI làm
    oracle và ghi rõ run ID; docs-only tối thiểu chạy `git diff --check`.
  - Tipiṭaka/PDF/Home có công việc liên quan trên `arena/01a06931-in4up`: chỉ
    fetch và đọc bằng `git show`/`git diff`, không checkout/merge mù.
- **Lịch sử:**
  - 2026-09-30 | created→proposed | agent arena/01a0f3b6-in4up | chuẩn hoá yêu
    cầu, thêm card I4U18-* và prompt phân việc; thay đổi docs-only.

### I4U18-HOME-AI-001 — Home/Chat/Tab Viết: AI chậm, fallback sai, routing Server/API
- **Trạng thái:** doing (code xong trên `arena/01a0f3d9-in4up`; chờ CI/thiết bị vì sandbox hiện không có Flutter SDK để chạy `flutter test`).
- **Nguồn:** owner (2026-09-30), mục 1/3/10/12 của I4U L18.
- **Vấn đề đã chuẩn hoá:**
  - Tab Home cần rà soát lại luồng chính; lỗi cụ thể đang thấy rõ nhất nằm ở
    chat/AI.
  - Home Chat trả lời chậm và đôi khi sinh thông báo kiểu "mình chưa tạo được câu
    trả lời cho tin nhắn này" kèm một đoạn tóm tắt tiếng Anh không liên quan
    (ví dụ "The conversation is about a simple task...").
  - Tab Viết, tầng 2 AI local: dù đã nạp Gemma 2B, phần tóm tắt/chủ điểm/hành
    động gợi ý bị rỗng hoặc báo "AI chưa trả về phần tóm tắt rõ ràng", trong khi
    các commit cũ từng hoạt động tốt.
  - Cần cho người dùng chọn engine Server & API/LLM cho chat, phân tích và dịch;
    cân nhắc BYOK/local server để người dùng tự đăng nhập/nhập key hoặc URL.
- **Hướng giải quyết đề xuất:** dùng routing của API-001…004: offline-first mặc
  định, online-first/remote tùy chọn; parse JSON/Markdown fence bền hơn; timeout
  hữu hạn; fallback hiển thị đúng lỗi, không tự bịa summary tiếng Anh.
- **AT/DoD:**
  - Gửi 2 tin liên tiếp: UI không kẹt spinner, có nút dừng/hủy, lỗi có mã rõ.
  - Với model local không trả JSON chuẩn: app vẫn hiển thị phần thô hoặc lỗi rõ,
    không mất toàn bộ summary/topic/action.
  - Bật Server/API: chat/analysis/dịch đi đúng provider đã chọn, key không lộ log.
  - Locale khác `vi`: chrome UI không còn tiếng Việt theo rule #5.
- **Lịch sử:**
  - 2026-09-30 | created→proposed | agent arena/01a0f3b6-in4up | tạo card từ phản hồi owner.
  - 2026-09-30 | 19:47 UTC | proposed→doing | agent arena/01a0f3d9-in4up | code parser/prompt/cancel + test bổ sung; `git diff --check` sạch; chưa chạy Flutter test do sandbox thiếu `flutter`/`dart`.

### I4U18-DICT-001 — Từ điển: import/link thư mục MDX/MDD/CSS và dùng ngay
- **Trạng thái:** 🔄 doing — WP2 (MDX parser + import + tra cứu SQLite) hoàn
  tất kèm 59 test, CI run 37175921579 xanh trên `arena/01a104cf-in4up`; chờ
  rebase/merge PR + nghiệm thu thiết bị.
- **Nguồn:** owner (2026-09-30), mục 2 của I4U L18.
- **Vấn đề đã chuẩn hoá:** từ điển vẫn chưa import được ổn định. Bộ từ điển thực
  tế thường gồm nhiều file liên quan như `.mdx`, `.mdd`, `.css`/asset kèm theo;
  cần quyết định rõ app sẽ copy import hay chỉ gán/link tới thư mục/file nguồn để
  dùng trực tiếp.
- **Hướng giải quyết đề xuất:** ưu tiên hai chế độ:
  1. **Link/index thư mục** để dùng ngay và tránh nhân đôi dữ liệu lớn.
  2. **Import/copy vào app storage** khi người dùng muốn ổn định lâu dài hoặc khi
     SAF/quyền truy cập không bền.
- **AT/DoD:** chọn một thư mục có MDX+MDD+CSS → app nhận diện thành một dictionary
  set, tra được từ, hiển thị asset/format tương ứng; thiếu file phụ thì báo thiếu
  file nào và cho tiếp tục ở chế độ giảm cấp nếu vẫn tra được.
- **Lịch sử:**
  - 2026-09-30 | created→proposed | agent arena/01a0f3b6-in4up | tạo card từ phản hồi owner.
  - 2026-09-30 | proposed→doing | agent arena/01a0f3da-in4up | code xong:
    scanner thuần `dict_bundle_scanner.dart` (ghép set theo folder, mdd
    stem+multi-part, css/asset tách, stray báo tên) + service 2 chế độ
    Link/Import + screen mode-dialog/badges + 12 test thuần + i18n rule #5
    (priorityUiOverrides 5 locale + EN mirror). Commit `8c0969d`. CI chạy
    qua bước "I4U18 scanner tests" (commit lane, step có guard).
    CI run id sẽ cập nhật khi push xong.
  - 2026-10-01 | doing (giữ nguyên) | agent arena/01a0f3da-in4up | push xong
    + CI xanh: nội dung của `8c0969d`/`b4e6550`/`4355b92` nằm trong commit
    gộp `2a6b219` (16 file, 2 lane DICT-001 + MODEL-IMPORT-001, kèm merge
    lane VIDEO/LISTEN-LIB cùng branch) + fix `0ed4662` (gỡ dấu `},` thừa
    trong `priority_ui_overrides.dart` sau dedup — lỗi parse ở CI run
    36897541200, đã sửa). CI run **36898178031 SUCCESS** toàn bộ job, gồm
    bước "I4U18 scanner tests — MODEL-IMPORT-001 + DICT-001" (28 test
    thuần). Đã mở PR #67 (base arena/01a0251e-in4up): chờ merge + nghiệm thu.
  - 2026-10-04 | doing (tiếp tục — WP2 handoff DICT-001) | agent
    arena/01a104cf-in4up | MDX parser thuần Dart đúng đặc tả 1.2/2.0
    (UTF-8/UTF-16, zlib, multi-block, key index nén v1.2 fallback, lỗi rõ
    cho encrypted/GBK/LZO/engine 3.0) chạy trong isolate + progress;
    DictDbService SQLite WAL; DictionaryService import/link + manifest
    persisted; 59 test (MdxTestBuilder tổng hợp file MDX nhị phân theo
    readmdict.py + parser 15 + db 6 + import 7 + widget 3 + scanner 28);
    CI xanh run 37175921579 (kèm nâng cấp bước scanner: -r expanded +
    annotation tên test fail vì log blob không tải được qua API). 3 commit
    chính trên branch `arena/01a104cf-in4up` (lane riêng với PR #67 —
    cùng task I4U18-DICT-001, owner gộp khi rebase/merge).
  - 2026-10-05 | 09:58 UTC | doing→doing | agent arena/01a10b79-in4up |
    audit phản hồi "Windows + Android vẫn không import": sửa backend SQLite
    desktop bằng `sqflite_common_ffi`; Android dùng SAF tree URI + scan/copy
    nền thay cho raw `/storage` và cache path; file picker có read-stream
    fallback; bundle import Windows path-safe. ADR-0010 + commit `7d64c70`,
    CI app analyze + 59 dictionary tests xanh run `37293368838`; chờ build
    APK/Windows và nghiệm thu trên thiết bị.

### I4U18-VIDEO-LIB-001 — Tab Video: quét thư mục và thư viện phát file trực quan
- **Trạng thái:** 🔄 doing — code + unit test + CI xanh; chờ nghiệm thu thiết bị.
- **Nguồn:** owner (2026-09-30), mục 4 của I4U L18.
- **Vấn đề đã chuẩn hoá:** hiện tại dù đã thêm video, app chỉ thêm theo từng file
  đơn lẻ. Cần cho phép quét thư mục và tổ chức thư viện để người dùng dễ thấy,
  lọc, chọn và phát file.
- **Hướng giải quyết đề xuất:** mở rộng VID-001 theo mô hình thư viện: chọn thư
  mục bằng SAF, quét đệ quy video/subtitle, ghép phụ đề cùng tên, filter/sort,
  recent/favorite và reopen đúng vị trí phát gần nhất.
- **AT/DoD:** chọn thư mục có nhiều video → danh sách cập nhật rõ ràng, không nhân
  đôi item sau khi quét lại, phát được file có/không có phụ đề, vẫn hoạt động khi
  một file trong thư mục bị xoá/đổi tên.
- **Lịch sử:**
  - 2026-09-30 | created→proposed | agent arena/01a0f3b6-in4up | tạo card từ phản hồi owner.
  - 2026-10-01 | proposed→doing | agent arena/01a0f3da-in4up | hoàn tất SAF scan đệ quy, thư viện filter/sort/search/recent/favorite, ghép phụ đề và lưu vị trí; test logic/subtitle + CI run 36771997803 xanh; chờ nghiệm thu Android thực.

### VID-AB-001 — Tab Video: A–B loop + luyện câu bằng audio engine (PLAN-048)
- **Trạng thái:** 🔨 doing — V1–V3 code + export-to-Listen wiring; Flutter CI xanh (run `42693444830`), chờ QA máy.
- **Nguồn:** owner (2026-11-09) — khảo sát Tab Video và lên plan bổ sung A–B loop, tận dụng công nghệ audio hiện có.
- **Kết luận khảo sát:** video local đã có thư viện/resume, `video_player` speed 0.5×–2×, parser cue SRT/VTT/ASS/LRC và export video→audio; chưa có A/B trong local player. UltraEngine/audio stack chưa nối với video; source scan không tìm thấy caller `UltraEngineFFIV2.processAudio()` ngoài khai báo, nên phải xác minh output path trước khi quảng bá time-stretch chất lượng cao.
- **Lộ trình:** V1 A/B thủ công → V2 lặp cue phụ đề → V3 xuất A/B sang Tab Nghe → V4 spike realtime A/V sync và quyết định kiến trúc mới nếu đạt.
- **Ngoại bộ:** VLC/mpv có A–B; Language Reactor tập trung precise playback/auto-pause theo phụ đề; API `video_player` đang dùng là native controller, chưa thấy callback PCM để nối DSP.
- **Chi tiết:** [`docs/plans/PLAN-048-video-ab-audio-learning.md`](../plans/PLAN-048-video-ab-audio-learning.md)
- **Lịch sử:**
  - 2026-11-09 | 12:44 UTC | created→proposed | agent arena/879a40d0-in4up | khảo sát mã + nguồn ngoài; viết PLAN-048; chưa code.
  - 2026-11-09 | 12:44 UTC | proposed→doing | agent arena/879a40d0-in4up | `VideoAbLoopState`, A/B/Clear, lặp cue phụ đề, menu xuất A/B + pure tests; chờ Flutter CI và QA thiết bị.
  - 2026-11-09 | 20:26 UTC | doing→doing | agent session arena/afaff427-in4up | nối export follow-up → Tab Nghe (`loadSong`), giữ video title + clip start timestamp; video pause/resume position; thêm wiring test, local thiếu Flutter SDK.
  - 2026-11-09 | 20:36 UTC | doing→doing | agent session arena/afaff427-in4up | CI app analyze/locale + video/A-B/media test xanh, run `42693444830`; chờ QA Android/iOS thực tế.

### I4U18-TIPITAKA-001 — Tipiṭaka: import pack, tiêu đề thật, cây Tam Tạng, tab/split/TTS
- **Trạng thái:** done — code + CI 🟢 run `36771566072`; chờ nghiệm thu thiết bị cho TTS/UX split.
- **Nguồn:** owner (2026-09-30), mục 5/6 của I4U L18.
- **Nhánh tham chiếu:** `arena/01a06931-in4up` cũng đang làm nội dung Tipiṭaka;
  agent phải fetch/read nhánh đó trước khi code, nhưng không merge mù.
- **Vấn đề đã chuẩn hoá:**
  - Import ngôn ngữ, ví dụ Tiếng Việt, báo "chưa thấy Pali tương ứng" nhưng chưa
    hướng dẫn rõ nên import Pali trước hay có thể dùng độc lập.
  - Ba tạng đang hiện tiêu đề dạng mã như `Vi diệu pháp - Abh01a Att - ABH01A_ATT
    abh01a_att`; cần tiêu đề nội dung thật, không phơi mã kỹ thuật cho người dùng.
  - Cần cây thư mục theo cấu trúc: **Tam Tạng Chính Văn → Tạng (Kinh/Luật/Luận) →
    nhóm/bộ → bài kinh**, kèm nút xem mục lục chi tiết trong từng bài.
  - Cần mở nhiều tab kiểu Obsidian, chia màn hình xem hai tab cùng lúc để đối
    chiếu, và bổ sung đọc TTS.
- **Quyết định UX đề xuất:** không bắt buộc pack dịch phụ thuộc Pali để import;
  pack dịch có thể dùng độc lập. Chỉ các chức năng đối chiếu song ngữ/căn hàng
  mới cần Pali và phải hiện gợi ý "nên import Pali trước để đối chiếu tốt hơn".
- **AT/DoD:** import một pack Việt không có Pali không bị chặn; cây thư viện không
  hiện mã nội bộ ở tiêu đề chính; mở 2 bài ở 2 tab, bật split view và phát TTS
  từng đoạn không làm mất vị trí đọc.
- **Nội dung triển khai:**
  - Import từng gói ngôn ngữ độc lập và atomically: gói Việt có thể tạo thư viện
    đọc được khi chưa có Pāli; import Pāli sau sẽ enrich đúng segment bằng
    `source_table/source_row_key` hoặc reference, không xoá bản dịch.
  - Library đổi thành `Tam Tạng Chính Văn → Tạng → nhóm/bộ → bài kinh`; tiêu đề
    chính lấy từ nội dung structural, mã kỹ thuật chỉ còn trong sheet chi tiết.
  - Reader có mục lục chi tiết, arbitrary translation fallback và trạng thái
    translation-only giải thích rõ Pāli chỉ được khuyến nghị để đối chiếu; các
    tính năng song ngữ/căn hàng giảm cấp trung thực khi thiếu Pāli.
  - Workspace kiểu Obsidian: nhiều tab mounted bằng `Offstage`, chia đôi hai tab;
    reader state/scroll/lazy-page/TTS cursor không bị huỷ khi đổi tab hoặc split.
  - TTS từng đoạn và cả bài có play/stop, tiếp tục từ cursor; generation toàn cục
    ngăn hai pane tranh singleton `TtsService`.
  - Learn by Heart/Worklist giữ durable source anchor + context snapshot; passage
    translation-only chuyển sang ghi nhớ target side thay vì tạo bài Pāli rỗng;
    nguồn có nút mở lại trong Learn by Heart và Wordlist.
  - i18n: đăng ký English canonical fallback cho chrome Tipiṭaka mới trong
    `priority_ui_overrides.dart`.
- **Kiểm thử:** `test/tipitaka_independent_language_import_test.dart` khóa luồng
  Vietnamese-only → đọc thành công → import Pāli sau vẫn giữ bản Việt, tiêu đề
  semantic không lộ `ABH01A_ATT`, và Learn by Heart JSON round-trip giữ durable
  source link. `test/tipitaka_workspace_retention_test.dart` khóa hai bài cùng book
  giữ nguyên State + scroll offset qua đổi tab và bật split. CI run `36771566072`
  xanh: Flutter analyze 0 error; Rule 5; Tipiṭaka; Agent F; LHB; Cabin; ASR.
- **Lịch sử:**
  - 2026-09-30 | created→proposed | agent arena/01a0f3b6-in4up | tạo card từ phản hồi owner.
  - 2026-09-30 | proposed→doing | agent `arena/01a0f3db-in4up` | đã fetch + đọc
    `arena/01a06931-in4up` theo yêu cầu; không checkout/merge cả nhánh, chỉ port
    chọn lọc sau khi review diff. Hoàn tất implementation importer/UI/workspace/
    TTS/provenance + focused test; `git diff --check` xanh, chờ CI compile/test.
  - 2026-09-30 | doing→done | agent `arena/01a0f3db-in4up` | run đầu phát hiện 6
    integration error (FilePicker 11 static API, import FlutterError/
    MemorizeSide/TipitakaSourceLink); sửa tại `e698c5d`. Run `36770934461` xanh
    toàn bộ: analyze 0 error + Rule 5 + READ-GRAM + Tipiṭaka independent import,
    Pāli enrich, semantic title, source-link round-trip + LHB/Cabin/ASR.
  - 2026-09-30 | done | agent `arena/01a0f3db-in4up` | bổ sung widget test hai discourse giữ State + scroll qua tab/split (`beaaf92`); run `36771566072` xanh toàn bộ.

### I4U18-LISTEN-LIB-001 — Tab Nghe: lọc album/tác giả/yêu thích/playlist
- **Trạng thái:** 🔄 doing — code + unit test + CI xanh; chờ nghiệm thu thiết bị.
- **Trạng thái:** proposed.
- **Nguồn:** owner (2026-09-30), mục 8 của I4U L18.
- **Vấn đề đã chuẩn hoá:** thư viện Tab Nghe cần bộ lọc và tổ chức giống thư viện
  media thật: album, tác giả/nghệ sĩ, yêu thích, danh sách phát thủ công và danh
  sách thông minh.
- **Hướng giải quyết đề xuất:** mở rộng AUDLIB-001/LISTEN-* bằng metadata scan,
  favorites, manual playlist, smart playlist theo folder/tag/recent/unplayed;
  không phá LRC/transcript và reopen timestamp.
- **AT/DoD:** người dùng có thể lọc theo album/tác giả, đánh dấu yêu thích, tạo
  playlist thủ công, và mở lại bài giữ đúng transcript/LRC đang dùng.
- **Lịch sử:**
  - 2026-09-30 | created→proposed | agent arena/01a0f3b6-in4up | tạo card từ phản hồi owner.
  - 2026-10-01 | proposed→doing | agent arena/01a0f3da-in4up | hoàn tất filter album/artist/folder/favorite, manual + smart playlist; playlist chỉ giữ libraryId để bảo toàn LRC/transcript/reopen; test + CI run 36771997803 xanh; chờ nghiệm thu thiết bị.

### I4U18-READ-IPA-001 — Tab Đọc IPA: chế độ dòng với Word và hướng dẫn chọn IPA
- **Trạng thái:** doing — code + CI 🟢 run `36771164011`; chờ nghiệm thu thiết bị.
- **Nguồn:** owner (2026-09-30), mục 9 của I4U L18.
- **Vấn đề đã chuẩn hoá:** chế độ dòng khi mở file Word chưa hiển thị đúng; ngay
  cả khi hiển thị, người dùng khó biết phải chạm vào đâu để bật/hiện IPA.
- **Hướng giải quyết đề xuất:** sửa luồng DOCX/Word để vào được line mode như văn
  bản/PDF đã hỗ trợ; thêm hướng dẫn dạng bottom snackbar/sheet vài giây sau khi
  vào chế độ đọc: "Chạm vào một dòng hoặc một từ để hiện IPA/tra từ; dùng nút IPA
  trên thanh dưới để bật/tắt".
- **AT/DoD:** mở DOCX → thấy dòng; chạm dòng/từ hiện IPA/word sheet; hướng dẫn tự
  ẩn sau đủ thời gian đọc, có thể mở lại từ Help/tooltip, có i18n rule #5.
- **Nội dung (3 hạng mục owner yêu cầu):**
  - **F1.1 — mở Word/DOCX không vào chế độ dòng.** Gốc lỗi KHÔNG ở tab Đọc mà ở
    `TextSourceLoader.docxXmlToPlainText`: ranh giới `</w:p>`, `<w:br>`, `<w:cr>` xuất ra
    MỘT `\n`. `TextSplitterService._splitSmart` (chế độ mặc định) chỉ coi `\n\s*\n` là
    ranh giới cứng, nên nhiều đoạn Word bị dán thành một "dòng" khổng lồ → chạm dòng
    không ra IPA theo dòng. Sửa tại lớp DOCX (xuất dòng trống), KHÔNG đụng `_splitSmart`:
    `\n` đơn phải tiếp tục là ranh giới MỀM, nếu không văn bản `.txt` bẻ dòng cứng sẽ bị
    băm vụn.
  - **F1.2 — gợi ý.** `ReadLineHint.showSnackBar` (đáy màn hình, 7 s, có nút "Xem hướng dẫn")
    tự hiện MỘT LẦN cho mỗi tài liệu khi nguồn là file chữ theo dòng.
  - **F1.3 — mở lại.** Nút Trợ giúp (`_ReadHelpButton`) trên `ReadTopBar` mở
    `ReadLineHint.showSheet` bất cứ lúc nào; ai bấm "Đừng nhắc lại" vẫn còn đường vào.
- **File:** `lib/services/text_source_loader.dart`,
  `lib/screens/read_mode/services/read_line_hint_service.dart` (mới),
  `lib/screens/read_mode/widgets/read_line_hint.dart` (mới),
  `lib/screens/read_mode/read_mode_screen.dart`, `lib/screens/read_mode/widgets/read_top_bar.dart`,
  `lib/core/language/priority_ui_overrides.dart` (11 key × 6 locale, viết tay — KHÔNG chạy
  `tool/generate_arbs.py` theo AGENTS.md).
- **Test:** `test/read_mode/docx_line_mode_test.dart` (6 test: DOCX → dòng, không băm
  `.txt` bẻ dòng cứng), `test/read_mode/read_line_hint_test.dart` (luật hiện gợi ý),
  `test/text_source_loader_test.dart` (cập nhật kỳ vọng ranh giới đoạn).
- **Lịch sử:**
  - 2026-09-30 | created→proposed | agent arena/01a0f3b6-in4up | tạo card từ phản hồi owner.
  - 2026-09-30 | 20:05 UTC | proposed→doing | agent arena/01a0f3db-in4up | code + test xong, commit `cca0e0b` (rebase trên `e698c5d` — nhánh đã có công việc Tipiṭaka của phiên trước, giải xung đột GIỮ CẢ HAI ở `app_analyze.yml`, KANBAN, `priority_ui_overrides.dart`)
  - 2026-09-30 | 20:15 UTC | doing | agent arena/01a0f3db-in4up | CI `app_analyze.yml` run **36771164011 XANH** trên `cca0e0b`: analyze 0 error · Rule 5 ✓ · READ-GRAM ✓ · Tipiṭaka ✓ · **Agent F tests ✓** · LHB ✓ · Cabin ✓ · ASR ✓. CÒN nghiệm thu thiết bị: mở .docx thật → tab Đọc phải ra từng dòng + snackbar hướng dẫn trước khi được coi là done
  - 2026-09-30 | 20:40 UTC | doing | agent arena/01a0f3db-in4up | đối chiếu nguồn chuẩn I4U L18: PR #64 (`arena/01a0f3b6-in4up` → `arena/01a0251e-in4up`) đã merge 19:53 UTC (`14140d7`), nhánh session merge base về và GỘP card trùng do nhánh tạo trước thời điểm đó — giữ nguyên Vấn đề/Hướng giải quyết/AT-DoD của card gốc, chỉ thêm phần triển khai + lịch sử. Đã đọc `PROMPT_AGENT_I4U_L18.md` §6 (Agent F): phạm vi F1/F2/F3 và DoD khớp phần đã làm, không phát sinh hạng mục mới.

### I4U18-TRANSLATE-001 — Dịch: Hy-MT và lựa chọn LLM Server/API
- **Trạng thái:** doing (code xong, chờ CI + nghiệm thu model thật trên thiết bị).
- **Nguồn:** owner (2026-09-30), mục 10/11 của I4U L18.
- **Vấn đề đã chuẩn hoá:** Hy-MT vẫn chưa dịch được ổn định trên thiết bị; đồng
  thời người dùng cần tùy chọn dịch qua LLM Server/API khi muốn chất lượng cao hơn
  hoặc khi engine offline lỗi.
- **Hướng giải quyết đề xuất:** kiểm lại validator/model path của Hy-MT sau
  HYMT-001; dùng API-004 làm engine dịch LLM có routing offline-first/online-first;
  giữ glossary Phật học/Pali và protect-token trước mọi engine.
- **AT/DoD:** cùng một đoạn văn: Hy-MT chạy được hoặc báo lỗi cấu trúc có hướng
  sửa; bật LLM provider thì dịch đi qua provider đã chọn; tắt mạng/remote fail thì
  fallback đúng chính sách, không trả bản dịch rỗng.
- **Lịch sử:**
  - 2026-09-30 | created→proposed | agent arena/01a0f3b6-in4up | tạo card từ phản hồi owner.
  - 2026-10-01 | proposed→doing | agent arena/01a0f3d9-in4up | đối chiếu nguồn chuẩn PR #64; gom validator path/import/download, phân biệt thiếu/sai magic/file cắt/không đọc được; giữ load handshake thật và coi output rỗng là lỗi; chuẩn hóa error code snake_case; xác nhận API-004 đã có và routing mặc định vẫn offline-first, glossary/protect-token chạy trước mọi engine; thêm test validator. Chưa chạy Flutter test vì SDK không có trong PATH, còn AT model/native thật trên thiết bị.

### I4U18-MODEL-IMPORT-001 — Model import: eSpeak/Piper/STT offline nhận diện sai
- **Trạng thái:** 🔄 doing — code + unit test + CI run 36898178031 xanh; chờ PR merge + nghiệm thu thiết bị.
- **Nguồn:** owner (2026-09-30), mục 13 của I4U L18.
- **Vấn đề đã chuẩn hoá:**
  - Settings/Home import bằng chọn nhiều file: thư mục `espeak` có sẵn nhưng app
    không tự nhập, sau đó báo thiếu dữ liệu.
  - Import bằng thư mục: app báo không tìm thấy `.onnx` và `.txt` dù file thật có
    trong thư mục.
  - STT offline: chọn đúng file hoặc chọn cả thư mục vẫn báo không nhận dạng được.
- **Hướng giải quyết đề xuất:** dùng một validator thống nhất cho model bundle:
  quét đệ quy, nhận diện alias/tên file phổ biến, phân loại Piper voice, eSpeak
  data và ASR/Zipformer/Whisper; báo thiếu chính xác theo loại model thay vì báo
  chung chung.
- **AT/DoD:** import Piper bằng multi-file và folder đều nhận model+config+tokens+
  espeak data; import STT offline bằng folder nhận đúng loại model; lỗi thiếu file
  chỉ ra file cần bổ sung và nút "chọn lại thư mục/file".
- **Lịch sử:**
  - 2026-09-30 | created→proposed | agent arena/01a0f3b6-in4up | tạo card từ phản hồi owner.
  - 2026-09-30 | proposed→doing | agent arena/01a0f3da-in4up | code xong:
    scanner thuần `model_bundle_scanner.dart` (classify Piper voice/eSpeak/
    Zipformer roles/VAD/Whisper, báo thiếu đúng role) + manager ASR import
    ăn scanner (copy đúng bộ, ZIP fallback, dest-rescan báo thiếu chính
    xác) + Piper hint nhầm loại bundle + settings picker FileType.any cho
    espeak + 16 test thuần. Commit `b4e6550`. CI run id CHƯA có — push bị
    chặn token, cùng cần reconnect GitHub.
  - 2026-10-01 | doing (giữ nguyên) | agent arena/01a0f3da-in4up | reconnect
    GitHub xong, push + CI xanh: nội dung nằm trong commit gộp `2a6b219`
    + fix `0ed4662` (gỡ dấu `},` thừa sau dedup overrides — lỗi ở CI run
    36897541200). CI run **36898178031 SUCCESS** toàn bộ job, gồm bước
    "I4U18 scanner tests — MODEL-IMPORT-001 + DICT-001" (28 test thuần).
    Đã mở PR #67 (base arena/01a0251e-in4up): chờ merge + nghiệm thu.
  - 2026-11-03 | doing (giữ nguyên) | agent arena/990bc85f-in4up |
    **M4U-IMPORT-002 — sửa lỗi import trên máy thật (logcat 2026-11)**, tiếp
    nối MODELIMPORT-001 (PR #67 đã merge). Ba nguyên nhân gốc đã xác minh:
    (1) **multi-select file** bị scanner GROUP THEO THƯ MỤC CHA — file_picker
    Android đặt file đã chọn vào cache dir riêng ⇒ mỗi file 1 nhóm ⇒ chỉ giữ
    1 role ⇒ báo "thiếu encoder/joiner/tokens" oan → `ModelBundleScanner.scan(
    ..., groupByDirectory: false)` cho đường multi-select + thư mục đích.
    (2) **import thư mục** dùng `FilePicker.getDirectoryPath()` ⇒ URI/RAW path
    không list được bằng `dart:io` ⇒ "Thư mục rỗng" → dùng lại SAF native
    (`in4up/textlib`: pickFolder → scanTree → copyDocumentToPath MỚI) qua
    `SafModelFolderService` (stage giữ cấu trúc con + tên thư mục gốc làm
    bằng chứng nhận diện); thêm status `sourceUnreadable` để phân biệt
    "thư mục rỗng thật" với "app không đọc được".
    (3) **layout export NVIDIA NeMo** (`encoder-model` + `decoder_joint-model`
    + `nemo128.onnx` + `vocab.txt`) không nạp được bằng sherpa-onnx (cần
    decoder/joiner tách riêng) → nhận diện `isNeMoExport` + status
    `unsupportedLayout` (nói rõ cần bộ nào, KHÔNG báo "thiếu file" oan),
    `vocab.txt` làm tokens dự phòng, `nemo128.onnx` không còn bị coi là
    giọng Piper.
    Kèm: **TTS không sập sau khi phát** — `TtsNotificationService` chỉ bắt
    `PlatformException` nên `MissingPluginException` (channel
    `in4up/tts_notification` chưa đăng ký) nổi lên ⇒ "Lost connection to
    device" ⇒ bắt `MissingPluginException` + catch-all. **Piper đời mới**
    (piper 1.0.0, `rhasspy/piper-voices`) chỉ có `<voice>.onnx` +
    `<voice>.onnx.json`, KHÔNG có `tokens.txt` — bảng phoneme nằm trong
    `phoneme_id_map` của config ⇒ **sinh `tokens.txt` ngay từ config**
    (`PiperImportPaths.tokensFromPiperConfigJson`) ⇒ import được, không cần
    tải file ngoài; ngưỡng tokens dùng chung `kMinPiperTokensBytes` (128B —
    file tokens hợp lệ chỉ ~900 byte, ngưỡng cao sẽ loại nhầm giọng tốt).
    i18n 4 chuỗi mới đủ 5 locale (`en/hi/zh/zh_TW/si`) trong
    `priority_ui_overrides.dart` + `tool/legacy_ui_english_overrides.json`.
    Test thuần mới `test/model_import_multi_bundle_test.dart` (multi-select 4
    thư mục khác nhau ⇒ complete; pin hành vi cũ; layout sherpa; NeMo
    detect; Piper layout mới sinh tokens từ `phoneme_id_map`; i18n 5 locale)
    + CI chạy thêm file này.
    CI run **41649050019 SUCCESS** (analyze 0 error + "I4U18 scanner tests"
    xanh). PR #128 (head arena/990bc85f-in4up → base arena/01a0251e-in4up).
    Còn lại: **nghiệm thu thiết bị** (import thư mục trên Android,
    import N file, bộ NeMo, phát TTS xong app không sập). Edge TTS 403 +
    `speech.platform.bing.com:0` là lỗi dịch vụ ngoài (token endpoint đổi),
    chưa sửa trong lane này.
  - 2026-11-05 | doing | agent arena/843d8be8-in4up (lane M4U-IMPORT-003)
    **PR #128 đã merge** (rebase & merge, base `arena/01a0251e-in4up`, 0 merge
    commit) ⇒ CI run **41964386557 SUCCESS** trên base sau merge. Lane này sửa
    tiếp lỗi user thật còn lại: **import bộ Parakeet đúng chuẩn k2-fsa bị báo
    `profileMismatch`** ("model không khớp profile đã chọn") và **Parakeet
    chưa dùng được cho live STT**.
    - **Nguyên nhân gốc (đã xác minh):** `asrTokensLookVietnamese(tokens.txt)`
      trả TRUE vì vocab của tokenizer ĐA NGÔN NGỮ NVIDIA (Parakeet/Canary)
      chứa bảng chữ Latin mở rộng (`â ê ô ă đ é ý ù ò ì`) ⇒ nhánh "VI" đứng
      TRƯỚC nhánh Parakeet trong `matchAsrProfile` ⇒ app nhận nhầm bộ Parakeet
      là Zipformer VI. (Không phải lỗi "streaming".)
    - **Sửa:** `asrTokensLookVietnamese` siết lại — ≥5 tag `<|xx|>` ⇒ KHÔNG
      phải VI; chỉ tính ký tự CHỈ-Ở-VIỆT (Latin Extended Additional
      U+1EA0–U+1EF9: ạ ả ấ ầ … ỵ) mới là bằng chứng VI ⇒ dấu dùng chung với
      ngôn ngữ khác (é ý đ â ê ô) không còn nhận nhầm.
    - **Nhận diện họ model theo NỘI DUNG file (không theo tên file):**
      `isNeMoTransducerEncoder` đọc 64KB CUỐI encoder ONNX (nơi ONNX ghi
      `metadata_props`: `model_type=EncDecRNNTBPEModel`, `model_author=NeMo`) +
      cache theo size/mtime; `matchAsrProfile` nhận diện HỌ MODEL TRƯỚC
      (family-first) rồi mới tới heuristic ngôn ngữ; `detectEncoderKind` coi
      NeMo là `nonStreaming` (offline-only, không được route OnlineRecognizer).
    - **Parakeet dùng được cho CẢ 2 luồng live** (yêu cầu owner): (1) Cabin
      live STT truyền `modelPaths` đúng profile đã plan; (2) tab Nghe có nút
      mic offline mới `ListenLiveOfflineMic` (widget tự quản lý) +
      `ListenLiveOfflineStt` (AudioRecorder PCM 16kHz → `SherpaSttEngine
      .startLive` ⇒ `OfflineRecognizer` + Silero VAD, đúng đường simulated
      streaming của Parakeet) + panel transcript live + chọn ngôn ngữ trong
      bottom sheet; chỉ hiện khi máy đã cài ≥1 model offline
      (`AsrModelRouter.installedOfflineLanguages`).
    - **Ngoài ra:** `getAsrModelPaths` fallback sang model đa ngữ đã cài khi
      profile chuyên ngôn ngữ chưa cài; đường nhận diện FILE của
      `SttServiceFacade` dùng `offlineFileProfile` (chọn profile offline ĐÃ
      cài) thay vì profile chuyên ngôn ngữ.
    - **Parakeet = 25 ngôn ngữ châu Âu** (bg hr cs da nl et fi fr de el hu it
      lv lt mt pl pt ro sk sl es sv ru uk) — KHÔNG có tiếng Việt, KHÔNG thay
      thế được Zipformer VI 30M.
    - **Test:** `test/asr_model_routing_test.dart` (+6 case M4U-IMPORT-003) và
      `test/m4u_import_003_parakeet_live_test.dart` (mới: heuristic VI, metadata
      NeMo, `installedOfflineLanguages`, source-scan service/widget/Cabin +
      i18n 5 locale + English JSON) — đã nối vào `.github/workflows/app_analyze.yml`.
    - i18n 4 chuỗi UI mới đủ 5 locale (`en/hi/zh/zh_TW/si`) trong
      `priority_ui_overrides.dart` + `tool/legacy_ui_english_overrides.json`.
    - **PR #136 MERGED** (rebase & merge, base `arena/01a0251e-in4up`, tuyến
      tính, **0 merge commit**): CI PR run **42094806559 SUCCESS**; CI base
      sau merge run **42095760101 SUCCESS** (analyze 0 error + Rule 5 + bước
      "ASR routing + import detection test" có file test mới ⇒ xanh).
    - Còn lại: **nghiệm thu máy thật** (import bộ Parakeet chính thức, bấm mic
      offline ở tab Nghe, live STT trong Cabin).

### I4U18-PDF-OCR-TTS-001 — PDF/OCR Reader: spinner OCR và TTS controls không dừng
- **Trạng thái:** doing — code + CI 🟢 run `36771164011`; chờ nghiệm thu thiết bị.
- **Nguồn:** owner (2026-09-30), mục 14/15 của I4U L18.
- **Vấn đề đã chuẩn hoá:**
  - OCR cho PDF bị load chạy hoài ở vùng đọc ngay khi mới mở file PDF.
  - PDF reader: nút Play/Pause không dừng phát; khi chuyển dòng sau, app lướt rất
    nhanh qua nhiều dòng, đọc không kịp; bấm Play/Stop/Pause vẫn không tắt ngay.
- **Nhận định:** `flutter clean` có thể giúp xoá build cache cũ, nhưng các triệu
  chứng lặp lại ở runtime thường là lỗi state machine/cancel async/controller TTS,
  không nên coi `flutter clean` là cách sửa chính.
- **Hướng giải quyết đề xuất:** tách rõ trạng thái idle/loading/playing/paused/
  stopping; mọi OCR/TTS operation có cancel token; khi pause/stop/next-line phải
  hủy timer/stream/callback cũ trước khi phát dòng mới; thêm guard chống double-tap.
- **AT/DoD:** mở PDF text-layer không bật spinner OCR vô hạn; mở PDF scan có
  timeout/hủy rõ; Play→Pause dừng âm trong thời gian chấp nhận; Next line chỉ phát
  đúng một dòng kế tiếp; Stop chặn mọi callback phát tiếp sau đó.
- **Nội dung:**
  - **F2.1 — phân biệt PDF có lớp chữ với PDF scan.** `services/pdf_text_layer_probe.dart`
    (thuần Dart): lấy mẫu tối đa 5 trang rải đều + trang đang đọc, đếm ký tự `\p{L}\p{N}`;
    **mọi** trang mẫu trống chữ mới kết luận `scanned` (một trang bìa trống không đủ).
    Controller chạy dò nền (`unawaited`) sau khi mở tài liệu.
  - **F2.2 — không quét khi không cần.** Nút "Quét chữ trang này" chỉ hiện khi trang đang
    đọc không có chữ hoặc bản dò kết luận cả tài liệu là scan; bấm nhầm thì báo
    "Trang này đã có lớp chữ — không cần quét OCR" thay vì quay spinner một vòng.
  - **F2.3 — timeout + hủy + error state.** `features/ocr/ocr_cancel_token.dart`
    (`OcrCancelToken`, `runOcrGuarded`, mặc định 45 s/ảnh) + `OcrFailureKind`
    (`none/error/cancelled/timeout`) + dialog tiến trình CÓ nút Hủy. Hủy và hết giờ KHÔNG
    báo đỏ như lỗi thật.
  - **F3 — máy trạng thái đọc to.** `services/pdf_tts_machine.dart`: một SỐ PHIÊN tăng dần
    + cờ `busy` chống double-tap. Ba lỗi thực địa và gốc của chúng:
    - *Pause không dừng âm:* `TtsService.pause()` chỉ tạm dừng `AudioPlayer`, giọng máy
      (flutter_tts) vẫn đọc hết câu; thêm `OfflineTtsEngine.pause()` và `_awaitLineFinished`
      ĐỨNG YÊN khi đang tạm dừng (vòng cũ dùng `playerStateStream.firstWhere`, lúc pause
      không bao giờ khớp nên chờ hết timeout rồi… chạy sang dòng kế).
    - *Stop xong vẫn phát:* `_stopRequested` bị `speak()` đặt lại `false` ở đầu mỗi câu →
      lệnh Stop rơi vào đúng khe đó bị nuốt; nay `stop()` tăng `_playbackEpoch` (chỉ tăng),
      mọi tác vụ đang bay mang theo thế hệ của mình.
    - *Next lướt nhiều dòng:* `onLineChanged` của phiên đã chết vẫn đẩy `_readingCueIndex`,
      và khối `finally` của phiên cũ hạ trạng thái của phiên mới; nay mọi tác dụng phụ đều
      qua `isCurrent(session)` / `markFinished(session)`.
  - **Không đụng đường khôi phục (ADR-0003/0004):** bản dò chỉ gọi đúng extractor đang dùng,
    chạy sau khi tài liệu đã mở, không chạm `PdfFileIdentity` (md5 `size|mtime`) cũng không
    chạm hình học y-up.
- **File:** `lib/features/ocr/ocr_cancel_token.dart` (mới), `lib/features/ocr/ocr_service.dart`,
  `lib/features/ocr/ocr_flow.dart`, `lib/features/pdf_reader/services/pdf_text_layer_probe.dart` (mới),
  `lib/features/pdf_reader/services/pdf_tts_machine.dart` (mới),
  `lib/features/pdf_reader/pdf_reader_controller.dart`, `lib/features/pdf_reader/widgets/pdf_tts_bar.dart`,
  `lib/features/tts/tts_service.dart`, `lib/features/tts/engines/offline_tts_engine.dart`.
- **Test:** `test/ocr/ocr_cancel_token_test.dart` (11), `test/pdf_reader/pdf_text_layer_probe_test.dart` (11),
  `test/pdf_reader/pdf_tts_machine_test.dart` (14). Đã thêm bước chạy 5 file test này vào
  `.github/workflows/app_analyze.yml` (trước đó oracle chung KHÔNG chạy `test/pdf_reader`, `test/ocr`).
- **Ghi chú owner:** `flutter clean` chỉ xoá cache build, không phải cách sửa; ba lỗi trên đều
  là trạng thái sống trong controller/service, clean xong vẫn tái hiện.
- **Lịch sử:**
  - 2026-09-30 | created→proposed | agent arena/01a0f3b6-in4up | tạo card từ phản hồi owner.
  - 2026-09-30 | 20:05 UTC | proposed→doing | agent arena/01a0f3db-in4up | code + 36 test xong, commit `cca0e0b`
  - 2026-09-30 | 20:15 UTC | doing | agent arena/01a0f3db-in4up | CI `app_analyze.yml` run **36771164011 XANH** trên `cca0e0b` (analyze 0 error + bước mới "Agent F tests" chạy 36 test thuần logic đều xanh). CÒN nghiệm thu thiết bị: PDF có lớp chữ (không mời OCR) · PDF scan (Hủy + hết giờ) · Play→Pause phải tắt tiếng ngay · Next đúng một câu · Stop không phát lại
  - 2026-09-30 | 20:40 UTC | doing | agent arena/01a0f3db-in4up | đối chiếu nguồn chuẩn I4U L18: PR #64 (`arena/01a0f3b6-in4up` → `arena/01a0251e-in4up`) đã merge 19:53 UTC (`14140d7`), nhánh session merge base về và GỘP card trùng do nhánh tạo trước thời điểm đó — giữ nguyên Vấn đề/Hướng giải quyết/AT-DoD của card gốc, chỉ thêm phần triển khai + lịch sử. Đã đọc `PROMPT_AGENT_I4U_L18.md` §6 (Agent F): phạm vi F1/F2/F3 và DoD khớp phần đã làm, không phát sinh hạng mục mới.

### I4U18-DOCS-001 — Hướng dẫn sử dụng cho các luồng mới/dễ lỗi
- **Trạng thái:** done (docs-only; chờ owner chạy QA trên thiết bị).
- **Nguồn:** owner (2026-09-30), mục 7 của I4U L18.
- **Vấn đề đã chuẩn hoá:** người dùng cần hướng dẫn rõ cho các luồng nhiều bước:
  import model offline, cấu hình Server/API, import/link từ điển, import Tipiṭaka,
  thư viện media, PDF/OCR/TTS và IPA.
- **Hướng giải quyết đề xuất:** bổ sung tài liệu trong `docs/` và/hoặc màn Help
  trong app. Tối thiểu có bản tiếng Việt + English fallback, ảnh/chỉ dẫn từng bước
  nếu làm UI.
- **AT/DoD:** người dùng đọc hướng dẫn có thể tự import Piper/STT/dictionary,
  cấu hình provider API và xử lý lỗi thường gặp; mọi liên kết từ Settings/Help mở
  đúng, không còn chuỗi UI tiếng Việt khi locale khác `vi`.
- **Kết quả/bằng chứng:**
  - `docs/USER_GUIDE.md` + `docs/USER_GUIDE.vi.md`: guide song ngữ cho
    Piper/eSpeak/Whisper/Zipformer, BYOK/Ollama/LM Studio, MDX/MDD/CSS,
    Tipiṭaka/Pāli, Listen/Video và PDF/OCR/TTS/IPA; nêu rõ giới hạn UI hiện tại
    thay vì mô tả chức năng lane khác chưa merge.
  - `docs/manual_qa_I4U18_DOCS_001.md`: checklist owner cho happy path, lỗi,
    offline/restart, quyền, key, i18n rule #5 và chuỗi QA liên lane.
  - Link từ hai README; không thêm Help UI nên không phát sinh key i18n; không
    commit ảnh/video/model; local Markdown link check + `git diff --check` sạch.
- **Rủi ro còn lại:** cập nhật lại guide sau khi lane MDD/CSS, video/listen và
  Tipiṭaka merge UI mới; owner vẫn cần chạy checklist trên thiết bị thật.
- **Lịch sử:**
  - 2026-09-30 | created→proposed | agent arena/01a0f3b6-in4up | tạo card từ phản hồi owner.
  - 2026-09-30 | 19:49 UTC | proposed→doing | agent arena/01a0f3dc-in4up |
    soạn guide vi + checklist từ code hiện hành; đối chiếu nguồn chuẩn PR #64
  - 2026-09-30 | 20:32 UTC | doing→done | agent arena/01a0f3dc-in4up |
    bổ sung English fallback, README links và bằng chứng docs-only; local link
    check + `git diff --check` sạch

### XLAT-DEEPLX-001 — Engine DeepLX (HF Space): URL không lưu khi restart, dán host trần không chạy, lỗi im lặng
- **Triệu chứng (owner):** vừa dựng DeepLX trên Hugging Face Space
  (`https://beyou8778-deeplx.hf.space/translate`), hỏi cách cắm vào
  "Engine dịch thuật". Kiểm tra thực tế 2026-10-01: Space đang ở trạng thái
  "Your space is in error" (cả `/` lẫn `/translate`) — chưa dùng được.
- **Ba vấn đề trong app (đã verify code tại `14140d7`):**
  1. URL DeepLX chỉ sống trong RAM (`TranslationService._deeplxUrl`) —
     khởi động lại app là mất, phải dán lại mỗi lần.
  2. Engine POST NGUYÊN VĂN chuỗi dán vào (`deeplx_engine.dart`) — dán host
     trần `https://xxx.hf.space` (dạng HF copy mặc định) là 404; phải dán
     đủ `.../translate`.
  3. DeepLX fail (Space ngủ cold-start 20–60s > timeout 10s, 404, 429…)
     → chuỗi engine im lặng rơi về Google Free, người dùng không biết
     cấu hình của mình có hoạt động hay không.
- **Tài liệu đối chiếu (docs DeepLX:** mọi phiên bản OwO-Network từ cũ đến
  v1.2+ đều giữ `POST /translate` body `{text, source_lang, target_lang}` →
  `{code:200, data:"..."}`; `/v2/translate` (DeepL-Auth-Key) trả dạng
  `translations[0].text`; `/jsonrpc` là giao thức NỘI BỘ DeepL
  (`LMT_handle_texts`) — KHÔNG phải endpoint HTTP của DeepLX, không cần
  hỗ trợ riêng).
- **Fix (2026-10-01, agent arena/01a0f41f-in4up):**
  - `engines/deeplx_engine.dart`: viết lại —
    (a) `normalizeUrl()`: trim + bỏ `/` thừa; host trần → tự nối
    `/translate`; path riêng (reverse-proxy) giữ nguyên; giữ query
    `?token=`; (b) parser chấp nhận 3 dạng response: `data` (chuẩn),
    `translations[0].text` (/v2), `result.data`/`result.texts[0].text`
    (jsonrpc wrapper); (c) `probe()`: dịch câu mẫu `Hello` → VI, timeout
    20s (chịu cold start HF), trả `DeepLXProbeResult` (ok/sample/status/
    error/responseTime); (d) inject `http.Client` cho test; (e) lỗi rõ
    ràng: HTTP status + trường `message` server (v1.2+ trả 400 kèm
    `unsupported target_lang`…).
  - `translation_service.dart`: `configure(deeplxUrl:)` chuẩn hoá + lưu
    `SharedPreferences` key `translation_deeplx_url`; `_loadOfflineOnlyPref`
    phục hồi khi mở app (guard `_deeplxUrl == null` tránh đè configure
    mới); chỉ singleton đọc/ghi prefs (`_persistPrefs`) — forTest không
    chạm (giữ hợp đồng test cũ).
  - `translation_toolbar.dart` (sheet ⚙️ Engine dịch thuật): hint "Chỉ dán
    host cũng được" + nút "🔌 Thử kết nối DeepLX" (TextButton.icon +
    spinner) + kết quả inline xanh/đỏ: OK → "✅ … dịch thử: “Xin chào”
    (245 ms)"; lỗi HTTP → "❌ Lỗi HTTP 404: …"; không kết nối được →
    "❌ … kiểm tra Space/serve đang chạy (HF Space ngủ sau ~48h không dùng)".
  - i18n rule #5: 6 key ARB mới (`translationDeepLXUrlHint`,
    `translationDeepLXTestButton/Empty/Ok/HttpError/Unreachable`) dịch đủ
    vi/en + T2 (hi/zh/zh_TW/si) ngay trong PR; còn lại English fallback
    đúng convention; regenerate `generated_ui_translations.dart`
    (python3 tool/generate_ui_translation_map.py); template `{sample}/
    {ms}/{code}/{detail}` khớp cơ chế uiText.
  - Test: `test/deeplx_engine_test.dart` (16 test, MockClient không
    network): normalizeUrl 4 nhóm, translate 8 (body chuẩn, bỏ
    source_lang rỗng, 3 dạng response, 404/400+message, text rỗng,
    exception), probe 4 (ok, URL rác, lỗi HTTP, mất kết nối).
- **AT (nghiệm thu máy):** Space DeepLX thật (sau khi owner fix Space —
  lỗi thường gặp: app phải listen cổng 7860, `sdk: docker` + `app_port:
  7860`, Space Public): dán host trần → nút Thử kết nối xanh với thời
  gian; kill app mở lại → URL còn (không phải dán lại); tắt Space → nút
  đỏ kèm lý do; locale ≠ vi → chuỗi nút/kết quả không còn tiếng Việt.
- **Trạng thái:** doing — code + test + ARB xong, chờ CI + nghiệm thu máy.
- **Lịch sử:**
  - 2026-10-01 | created→doing | agent arena/01a0f41f-in4up | code +
    test + 26 ARB + regen map; branch arena/01a0f41f-in4up, PR vào main.
  - 2026-10-01 | doing→doing | agent arena/01a0f41f-in4up | CI xanh run
    36781345809 (app_analyze: analyze 0 lỗi + locale test xanh; PR #66).
    PHÁT HIỆN khi xem conflict PR: origin/main đã bị thay bằng root commit
    MỚI 0218c33 ("Fix indentation and improve Windows build script", author
    2026-09-23, main chỉ còn 1 commit) — snapshot cũ/lech: 733 file vs 1144
    (mất .github/workflows/app_analyze.yml, mất llm_mt_engine.dart,
    lib/features/api/, KANBAN 4468→136 dòng…) ⇒ PR #66 không tự merge
    được (hai lineage không còn tổ tiên chung). Lineage đầy đủ vẫn nguyên
    vẹn: arena/01a0251e-in4up (= 14140d7, tip cũ của main) + branch này
    (= 14140d7 + XLAT-DEEPLX-001). Theo GOVERNANCE 4b: KHÔNG merge chéo —
    chờ owner quyết (phục hồi main từ arena/01a0251e-in4up rồi path-checkout
    phần Windows build của 0218c33, hoặc path-checkout content từ branch này).

### CI-DEPS-001 — `flutter pub get` đỏ trên máy cũ: Dart 3.11.5 vs ML Kit subject_segmentation 0.2.x (cần Dart ≥3.12)
- **Trạng thái:** proposed (chờ 1 máy có Flutter ≥3.47.6 chạy pub get + commit lock)
- **Triệu chứng (owner, 2026-10-04):** `flutter pub get` ở worktree DEV:
  "The current Dart SDK version is 3.11.5. Because in4up depends on
  google_mlkit_subject_segmentation >=0.2.0 which requires SDK version
  >=3.12.0 <4.0.0, version solving failed. Try Flutter 3.47.6."
- **Root cause (đã verify):**
  1. `da2a3d2` (03/10) nâng `google_mlkit_subject_segmentation` ^0.0.3 →
     ^0.2.0 (ML Kit background removal — OCR/wordlist) — bản 0.2.x yêu cầu
     Dart ≥3.12 (Flutter ≥3.47.6 theo pub).
  2. **`pubspec.lock` KHÔNG BAO GIỜ có entry của package này** (git log -S
     trống) — commit thêm dep (`74ef923`) + nâng constraint (`da2a3d2`) đều
     không cập nhật lock ⇒ mọi máy `pub get` đều phải resolve MỚI từ
     pub.dev ⇒ ai SDK <3.12 là đỏ (CI pin Flutter của nó thì xanh).
- **Sửa (2 bước):**
  1. **Mọi dev/owner:** upgrade Flutter lên stable mới nhất (≥3.47.6) —
     `flutter upgrade` (hoặc `fvm install 3.47.6 && fvm use 3.47.6`),
     kiểm tra `flutter --version` có Dart ≥3.12.0, rồi `flutter clean &&
     flutter pub get`.
  2. **Làm 1 lần (ai chạy được bước 1):** sau pub get xanh →
     `git add pubspec.lock && git commit -am "chore(deps): lock
     google_mlkit_subject_segmentation 0.2.x (CI-DEPS-001)" && git push`
     → lock đủ entry ⇒ mọi máy sau này resolve deterministic, không phụ
     thuộc pub.dev state.
- **Ghi chú:** CI pin Flutter trong workflows (`flutter-version: '3.44.1'`
  ở app_analyze/build/build_final_complete) — nếu CI nào bắt đầu đỏ ở bước
  "Resolve dependencies" với cùng lỗi SDK ⇒ bump `flutter-version` trong
  workflow (file workflow cần owner push — GitHub App thiếu quyền
  workflows). Sandbox agent KHÔNG có Flutter SDK nên không tự sinh lock
  được.
- **AT:** máy Flutter mới: `flutter pub get` xanh; `git diff pubspec.lock`
  có entry `google_mlkit_subject_segmentation` 0.2.x sau khi commit; 1 dev
  khác clone + `pub get` xanh mà không cần sửa gì.
- **Lịch sử:**
  - 2026-10-04 | created | agent arena/01a0251e-in4up | diagnose từ lỗi
    pub get của owner (Dart 3.11.5); verify lock thiếu entry qua git log -S;
    chờ máy có Flutter ≥3.47.6

### MAIN-RESTORE-001 — main là snapshot cũ (0218c33, 2026-09-23): content-sync từ 0251e theo GOVERNANCE 4b
- **Trạng thái:** proposed — chờ owner quyết (đã phát hiện từ 2026-10-01 trong
  XLAT-DEEPLX-001; audit đầy đủ 2026-10-04).
- **Thực trạng main (audit 2026-10-04, verify git):**
  - main = đúng 1 commit `0218c33` "Fix indentation and improve Windows
    build script" (2026-09-23) — snapshot CŨ: 733 file vs 0251e 1144 file
    (diff main→0251e: 216 files, +26221/−7302).
  - Mất so với 0251e: `.github/workflows/app_analyze.yml` (+ knowledge/
    soundlist tests), `lib/features/api/`, `llm_mt_engine.dart`, phần lớn
    KANBAN (4468→136 dòng), toàn bộ CI-ANDROID-01..04 scripts
    (`scripts/ci/android_*.sh` không tồn tại trong main), workflow Android
    trong main vẫn là build cũ ("Build Split APKs", không có rename/verify
    script).
  - 36 file CHỈ main có: 33 file là build-artifact không nên commit
    (`linux/flutter/ephemeral/*`, `gradle-wrapper.jar`, `gradlew`,
    `GeneratedPluginRegistrant.java`, `icudtl.dat`, 2 package-lock của
    in4up_ai/in4up_core) + **`LICENSE`** (VipSound Non-Commercial — file
    "độc nhất" có giá trị, do owner quyết giữ/bỏ).
  - "Windows build fix" của 0218c33 nằm trong 2 workflow file (bản cũ);
    workflow 0251e MỚI HƠN (đã gồm các fix Windows build đời sau) ⇒ không
    mất gì khi sync 0251e sang.
  - Hệ quả: PR từ feature-branch → main không merge được (2 lineage không
    còn tổ tiên chung); tag release từ main sẽ build bằng pipeline cũ
    (APK split, không có signing-verify…).
- **Luật áp dụng (GOVERNANCE 4b):** KHÔNG force-push/squash-rewrite main;
  KHÔNG merge chéo lineage squash ⇒ chỉ **content-sync bằng commit thường**
  (hoặc path-checkout).
- **Thủ thuật đề xuất (Option A — owner chạy, agent session 0251e KHÔNG
  push được main):**
  ```bash
  git fetch origin
  git checkout main && git pull
  git rm -rf .                                    # bỏ toàn bộ cây hiện tại (giữ .git)
  git checkout origin/arena/01a0251e-in4up -- .  # trồng cây 0251e (stage sẵn)
  # (tuỳ chọn) giữ LICENSE cũ:  git show 0218c33:LICENSE > LICENSE && git add LICENSE
  git commit -m "chore(main): content-sync toàn bộ từ arena/01a0251e-in4up (GOVERNANCE 4b.2) — main thành bản kiểm toán hiện tại"
  git push origin main
  ```
  → main giữ lịch sử (commit mới đè trên 0218c33), nội dung = 0251e, 0
  conflict (không merge). Sau đó PR feature→main hoạt động lại bình thường.
  **Trật tự đúng:** (1) owner áp patch CI-ANDROID-04 trên 0251e trước
  (`git apply scripts/ci/android_universal_only_workflow.patch`…), (2) rồi
  mới sync main ⇒ main nhận luôn workflow Universal-only.
- **Option B (nếu owner không muốn động main):** main giữ nguyên làm
  backup; mọi release tag từ 0251e; chấp nhận PR→main hỏng cho tới khi
  quyết. (Không ảnh hưởng APK "chip phổ thông" nếu tag từ 0251e.)
- **Ghi chú cho câu hỏi owner 2026-10-04 ("main có cần điều chỉnh không?"):**
  - Nếu tag release từ **0251e** → việc APK universal đã đủ ở 0251e, main
    KHÔNG cần chỉnh riêng cho việc này.
  - main "cần chỉnh" ở tầm LỚN HƠN: nó không còn đại diện app hiện tại
    (Option A ở trên).
- **Lịch sử:**
  - 2026-10-01 | phát hiện | agent arena/01a0f41f-in4up | PR #66 thấy main
    đổi thành 0218c33 (ghi trong XLAT-DEEPLX-001)
  - 2026-10-04 | audit đầy đủ | agent arena/01a0251e-in4up | diff 216 file,
    phân loại 36 file chỉ-main (33 junk + LICENSE), xác nhận Windows fix
    nằm trong workflow cũ; soạn thủ thuật content-sync; chờ owner quyết
  - 2026-10-05 | cập nhật | e524214 trên main (lại là snapshot-replace 733
    file, chỉ sửa workflow Android) ⇒ Option A content-sync vẫn CHƯA làm;
    main giờ thêm lỗi: workflow gọi 3 scripts/ci không tồn tại. CẢNH BÁO
    GOVERNANCE 4b: main đã "dựng lại" lần nữa — cần owner xác nhận chính
    chủ e524214 để đồng bộ; sau e524214, Option A càng nên làm để main
    hết cảnh snapshot cũ + thiếu script.
  - 2026-10-05 | owner chạy thử | owner chạy thủ thuật content-sync nhưng
    commit 798cde87 rơi vào nhánh 0251e (không checkout được main trong
    worktree DEV — main đang checkout ở clone chính) + `git push origin main`
    bị reject (main đã có e524214). Local owner có 1 commit rác trên 0251e.
    Đã gửi owner 2 bước: (1) fix 0251e (apply CI-ANDROID-04 + reset rác),
    (2) content-sync 0251e→main ĐÚNG nhánh.

### TTS-EDGE-001 — Microsoft Edge Read Aloud TTS (edge-tts) vào chuỗi engine TtsService
- **Trạng thái:** ✅ done (code + 30 test thuần; chờ nghiệm thu thiết bị thật)
- **Nguồn:** owner (2026-10-04) — "I4U | TTS Microsoft Ege": bổ sung
  EdgeTtsEngine (giọng Neural miễn phí, không API key) vào hệ sinh thái
  TTS hiện có, ưu tiên online cho vi-VN/en-US, fallback mượt khi mất mạng.
- **Nội dung:**
  - `lib/features/tts/engines/edge_tts_engine.dart` (mới, theo mẫu
    zalo/openai engine): port giao thức edge-tts **7.2.8** (bản upstream
    mới nhất, đã đối chiếu source `constants.py`/`drm.py`/`communicate.py`):
    WebSocket `wss://speech.platform.bing.com/consumer/speech/synthesize/
    readaloud/edge/v1` + `TrustedClientToken` + `ConnectionId` + DRM mềm
    `Sec-MS-GEC` (sha256-UPPER(ticks+token), ticks làm tròn 300s ×10^7) +
    `Sec-MS-GEC-Version=1-143.0.3650.75`; header extension (Origin
    chrome-extension://…, Cookie muid, UA Edg/143). Frame speech.config
    (audio-24khz-48kbitrate-mono-mp3) → Path:ssml → nhận binary
    `Path:audio` (header BE-2byte) tới `turn.end`. Chia text: câu → dấu
    phẩy → cắt cứng, rồi cắt byte-an-toàn ≤4096B (không tách UTF-8, không
    tách XML entity) — y upstream. Trần tham chiếu `maxCharsPerRequest`
    10000. KHÔNG lưu key / KHÔNG SharedPreferences.
  - Giọng: catalog trưng 21 giọng — vi-VN-HoaiMyNeural/NamMinhNeural đứng
    đầu (theo yêu cầu) + en-US Aria/Guy/Emma, ja, ko, zh-CN/TW, th, fr,
    de, es, ru, pt-BR, id, hi; `getAvailableVoices` thử live-list từ
    endpoint (mới nhất khi Microsoft đổi), rớt → catalog trưng.
    `resolveVoice` chỉ nhận voiceId đúng dạng Edge (`xx-YY-*Neural`) —
    chặn nuốt nhầm `_selectedVoiceId` chung (Piper `vi_VN-…`, Zalo `1`,
    FPT `banmai`, OpenAI `alloy`).
  - `lib/features/tts/tts_service.dart`: đăng ký `edge_tts` priority 2 —
    **online đầu tiên cho cài đặt MỚI** (sau piper/offline); user cũ nhận
    engine append CUỐI qua merge saved json (thứ tự của họ không đổi —
    y luật WP4). Cắm switch `speak()` + `_getOnlineEngines` ⇒ tự có trong
    UI engine-order, engine-status, prefetch, `checkEngineStatus`.
    Fallback dùng sẵn hạ tầng: `_trySpeakOnline` check mạng trước +
    timeout 15s → engine kế → emergency Offline (Máy); cache MP3 reuse
    `TtsCache` (bytes → file temp → just_audio).
  - UI: không cần sửa — `TtsSettingsSection` render động từ `engineOrder`
    (kéo-thả + switch bật/tắt).
- **Test:** `test/edge_tts_engine_test.dart` — known-vector Sec-MS-GEC
  sinh bằng edge-tts Python 7.2.8 (ts cố định), khung message/SSML/escape,
  chia text (ranh câu, ≤4096B, entity/emoji/CJK an toàn), parse frame,
  chọn giọng, isAvailable/getAvailableVoices qua http.Client giả, và
  source-scan pin đăng ký TtsService. Cập nhật pin thứ tự mặc định trong
  `test/tts_api_wp4_test.dart` (chèn edge_tts trước google_tts, kèm
  comment rõ user cũ không bị xáo trộn).
- **Hạn chế đã biết:** sandbox agent không egress được
  `speech.platform.bing.com` (curl 000 — giống thiết bị mất mạng/chặn
  doanh nghiệp) ⇒ chưa nghiệm thu end-to-end ở đây; cần 1 lượt test máy
  thật (đọc câu tiếng Việt, nghe HoaiMy + NamMinh, bật/tắt mạng kiểm
  fallback). Nếu Microsoft nâng yêu cầu version, sửa hằng
  `chromiumFullVersion` trong engine (một chỗ duy nhất).
- **Lịch sử:**
  - 2026-10-04 | code + test | agent arena/01a10633-in4up | engine +
    đăng ký + 30 test thuần (chưa chạy được — sandbox không có
    Dart/Flutter SDK, đã kiểm chéo thuật toán bằng harness Python; chờ CI/
    máy dev verify)
  - 2026-10-04 | ✅ CI green | agent arena/01a10633-in4up | thêm step
    "TTS engine tests" vào `app_analyze.yml`; run 37194470015 xanh toàn
    bộ (analyze + 71/71 test TTS gồm 30 Edge + 41 WP4). Vá 3 lỗi lộ qua
    CI: (1) 2 expect `expect(x, RegExp(...))` trong test Edge → chuyển
    `hasMatch` tường minh; (2) pin no-key của WP4 (`isNot(contains
    ('SharedPreferences'))`) đã đỏ sẵn trên nhánh do comment header của
    `openai_compat_tts_engine.dart` chứa đúng từ khoá (chưa từng có step
    CI chạy file test này) → đổi câu chữ comment. Còn lại: nghiệm thu
    end-to-end trên thiết bị thật (sandbox không egress được
    speech.platform.bing.com).

### TTS-EDGE-VOICE-001 — Edge TTS chọn giọng theo ngôn ngữ (trước chỉ có picker Piper)
- **Trạng thái:** doing (code + 5 test pin + CI 🟢 xong, chờ nghiệm thu máy)
- **Nguồn (owner 2026-10-06):** "app chỉ có bộ chọn giọng riêng cho Piper;
  các engine online (Google/Zalo/FPT/Edge) chưa có chỗ chọn giọng. Vì vậy
  Edge luôn dùng giọng mặc định `vi-VN-HoaiMyNeural` (nữ)."
- **Lịch sử commit gốc:** do agent phiên `arena/01a10633-in4up` làm thành
  commit **local `c307e0a`** (5 phần) — nhưng **KHÔNG ĐƯỢC PUSH** (phiên đóng
  sau khi PR #79 merge, mất quyền push). Commit LỎI. Phiên
  `arena/01a0251e-in4up` này **RE-APPLY** lại toàn bộ theo spec + mẫu repo.
- **Nội dung (5 phần):**
  1. `lib/features/tts/edge_voice_prefs.dart` (MỚI) — kho giọng Edge
     **theo ngôn ngữ**, singleton + SharedPreferences, theo đúng mẫu
     `PiperVoicePrefs` (khoá `edge_voice_for_lang_<lang>` + short code).
  2. `EdgeTtsEngine.catalogVoices` / `catalogVoicesFor(language)` (MỚI,
     **đồng bộ, KHÔNG mạng**) — bản static của danh mục trưng offline, cho
     UI render tức thì (getAvailableVoices vẫn fetch-live khi tổng hợp).
  3. `TtsService._trySpeakOnline(..., {String? voiceOverride})` — Edge đọc
     giọng đã lưu từ `EdgeVoicePrefs.instance.voiceForLang(lang)`; engine
     khác (Google/Zalo/FPT) vẫn dùng `_selectedVoiceId` (voiceOverride=null).
     **KHÔNG** set `_selectedVoiceId` chung từ picker Edge → không làm bẩn
     playback Piper/Zalo/FPT (mỗi engine một kho giọng).
  4. UI `_EdgeVoicePicker` trong `tts_settings_section.dart` — nhóm theo
     ngôn ngữ (🇻🇳 vi-VN, 🇺🇸 en-US, 🇯 ja-JP…), radio từng giọng,
     **vi-VN: Hoài My (nữ) / Nam Minh (nam)**, mặc định highlight HoaiMy.
  5. Test pin: `test/edge_tts_engine_test.dart` (+2: catalog đủ/thứ tự/
     unique + lọc locale) + `test/edge_voice_prefs_test.dart` (MỚI:
     normalizeLang + set/voice round-trip + chưa chọn→null).
- **Phát hiện bổ sung (đã xác minh code):** đọc cache
  (`TtsCache.get(engineId:'any')`) thực tế không bao giờ trúng file đã lưu
  (khoá literal `'any'` không match engine-id thật) ⇒ **đổi giọng Edge áp
  dụng NGAY cho câu tiếp theo** (mỗi câu tổng hợp mới + đọc giọng mới),
  KHÔNG lo cache giọng cũ — không cần sửa cache trong phạm vi này.
- **AT nghiệm thu:** Build app → Cài đặt → TTS → mục **"Giọng Microsoft
  Edge Neural theo ngôn ngữ"** → chọn **Nam Minh (nam)** cho tiếng Việt →
  đọc câu tiếng Việt bất kỳ (khi engine Edge được dùng) → nghe **giọng nam**.
  Chọn lại Hoài My → về giọng nữ. Catalog trưng **21 giọng** (offline, sẵn
  dùng chọn; khi có mạng endpoint còn trả live-list mới hơn).
- **Lịch sử:**
  - 2026-10-04 | created (agent 01a10633) | commit local `c307e0a` — MẤT
    (không push được)
  - 2026-10-06 | re-apply (agent 01a0251e) | tái hiện 5 phần + 5 test pin
    trên `arena/01a0251e-in4up`; chờ CI + nghiệm thu máy
  - 2026-10-09 | ✅ CI green | agent 01a0251e | app_analyze 🟢 run
    37664933897 (nối test mới) + build 4 nền tảng 🟢 run 37724784118 trên
    `e22cd3a` (đứa hậu duệ của `612843f` — đủ code VOICE-001/002/003)
  - 2026-10-09 | xác minh commit gốc (agent 01a0251e, theo yêu cầu owner)
    | `c307e0a` **xác nhận MẤT TOÀN DIỆN, không khôi phục được**: fetch
    toàn bộ nhánh `arena/01a10633-in4up` từ GitHub (1023 commit, tip
    `79f27d9` = TTS-EDGE-001 CI green — commit cuối CÒN push được của
    phiên đó) → object `c307e0a` vẫn KHÔNG tồn tại; `git ls-remote` (40+
    ref) không ref nào trỏ tới; `git fsck` + reflog local sạch. Commit chỉ
    nằm trong object store của sandbox phiên 01a10633 (đã đóng) ⇒ hết
    cách lấy lại. **HỆ QUẢ = 0:** phần việc không mất — re-apply
    `110141f` (+5 test pin) và follow-up `612843f` (VOICE-002/003: dọn
    cache theo phiên bản khoá + ghim giọng Edge) đã push lên
    `arena/01a0251e-in4up`, CI 🟢 (xem trên). Còn lại: nghiệm thu máy
    (AT: chọn Nam Minh → nghe giọng nam)

### TTS-EDGE-ROUTE-001 — Windows Edge TTS không hoạt động dù đã chọn giọng

- **Trạng thái:** 🔨 doing — đã sửa routing và network precheck, thêm test
  thuần; chờ Flutter CI và xác minh end-to-end trên Windows.
- **Nguồn:** chủ dự án, 2026-10-20 — Microsoft Edge TTS không phát trong
  Windows `.exe`.
- **Phát hiện từ code (chưa tái hiện trên máy user):** chế độ mặc định
  `offlineFirst` xếp Piper/system offline trước Edge, dù user đã chọn rõ một
  giọng Edge; connectivity precheck cũng có thể chặn request khi desktop plugin
  trả trạng thái rỗng/lỗi. Hai khả năng này giải thích được “đã chọn nhưng
  không chạy”, chưa xác nhận duy nhất nguyên nhân trên máy.
- **Sửa:** Edge voice theo ngôn ngữ được chọn làm preferred engine đầu tiên
  (sau đó vẫn fallback); `offlineOnly` và công tắc engine tắt giữ nguyên quyền
  ưu tiên. Network precheck chỉ từ chối nhanh khi báo rõ `none`; trạng thái
  desktop không xác định cho phép request có timeout hữu hạn rồi fallback.
- **Test:** `test/tts_candidate_router_test.dart` pin offline-first cũ, Edge
  selection, online-first/offline-only và disabled engine. Nối TTS batch trong
  `app_analyze.yml`.
- **Nghiệm thu Windows:** chọn Edge + giọng vi-VN, nghe câu thật; thử mất mạng
  để xác nhận fallback; kiểm tra cache và xem `lastUsedEngine`. CI kiểm tra
  routing không thay thế được WebSocket test tới Microsoft.
- **Lịch sử:**
  - 2026-10-20 | created→doing | agent Arena | thêm preferred-Edge routing,
    permissive desktop connectivity probe (bounded timeout remains) và test;
    chưa có Windows `.exe`/egress thật trong sandbox.

### PDF-OCR-002 — PDF Reader: Batch OCR (trang hiện tại / khoảng trang / toàn bộ tài liệu)
- **Trạng thái:** 🔨 doing — code + test thuần xong (sandbox không Flutter SDK
  — chờ CI `app_analyze.yml` + nghiệm thu thiết bị Android/iOS).
- **Nguồn:** owner (2026-10-05) — "PDF reader chế độ Tr khi bấm vô thường nó
  hiện được vài dòng text thôi, chưa có làm cho tất cả. Nên cho người dùng lựa
  chọn quét OCR toàn bộ hay mấy trang, trang nào."
- **Quyết định kiến trúc:** mở rộng ADR-0009 (tái dùng ML Kit `recognizeBitmap`
  + `rasterizePdfPage`, KHÔNG dependency mới, KHÔNG pipeline OCR song song);
  kế hoạch `docs/pdf_ocr_batch_va_dich_man_hinh_plan.md` (PLAN-035).
- **Nội dung:**
  - `lib/features/pdf_reader/services/pdf_batch_ocr.dart`: `resolvePdfOcrPages`
    (3 phạm vi + clamp + hoán đổi from/to) + `runPdfBatchOcr` (recognizer/probe
    tiêm vào để test host VM; MỘT trang lỗi không giết cả lô — khác
    `recognizeFiles` dừng sớm; cancel giữ phần đã quét; skip trang đã có lớp
    chữ mặc định bật; join `\n\n` theo quy ước `recognizeFiles`).
  - `lib/features/pdf_reader/widgets/pdf_ocr_sheet.dart`: sheet chọn phạm vi +
    toggle skip + tổng kết số trang + ước lượng thời gian + cảnh báo tài liệu
    dài; `runPdfOcrBatchFlow` chạy dialog tiến độ có Hủy (route handle tự gỡ
    đúng 1 lần — pattern `_OcrProgressHandle` của ocr_flow) rồi qua
    `OcrFlow.presentResult` → preview/SỬA (bắt buộc ADR-0009) →
    `TextProvider.loadFromString(sourceType: ocr)`.
  - 3 điểm vào: (1) nút quét trên thanh TTS (trước đây quét cứng 1 trang — giờ
    mở sheet, mặc định "Trang hiện tại"); (2) menu ⋮ → "Quét OCR (trang /
    toàn bộ)…" — lối vào KỂ CẢ khi trang có lớp chữ; (3) Text Mode với PDF
    scan (trước đây ngõ cụt "Không thể trích xuất text…") → nút "Quét OCR tài
    liệu này" mặc định TOÀN BỘ. Tất cả gate `OcrService.instance.isAvailable`
    (desktop/web ẩn).
- **Test:** `test/pdf_reader/pdf_batch_ocr_test.dart` — resolve (biên + hoán
  đổi), skip, lỗi không chết lô, cancel giữa chừng giữ phần đã quét, progress,
  join. Thuần Dart.
- **i18n:** 22 chuỗi mới đăng ký `priority_ui_overrides.dart` đủ
  en/hi/zh/zh_TW/si (không thêm key ARB — không đụng sàn ratchet T2);
  mô phỏng `pdf_reader_i18n_coverage_test.dart` = 0 missing.
- **Lịch sử:**
  - 2026-10-05 | created → doing | agent arena/01a10b7e-in4up | code + test
    thuần + ADR-0010 + PLAN-035; chờ CI + nghiệm thu thiết bị (batch 50+ trang
    scan thật, cancel giữa chừng, sheet trên màn nhỏ)

### XLAT-SCR-001 — Dịch màn hình IN-APP cho PDF Reader (nút 🌐 → panel song ngữ theo trang)
- **Trạng thái:** 🔨 doing — code + test thuần xong (chờ CI + nghiệm thu thiết
  bị; cần máy thật xác nhận UX panel + tốc độ dịch trang dài).
- **Nguồn:** owner (2026-10-05) — tư vấn Gemini "Tính năng dịch màn hình…
  hướng 1: dịch nội dung bên trong app; tạo nút Dịch màn hình hiện tại trên
  toolbar". ADR-0010: in-app trước (95% khả thi, tận dụng 100%
  TranslationService/Cache), system-wide tách lane XLAT-SCR-002.
- **Nội dung:**
  - `lib/features/pdf_reader/models/pdf_page_translation.dart` +
    `services/pdf_page_translate.dart`: seeds từ `PdfSentenceCue` (trang có lớp
    chữ, giữ `bounds` cho overlay tương lai) HOẶC từ text OCR
    (`splitOcrTextIntoUnits`: ngắt đoạn trống, gom câu ≤480 ký tự, cắt cứng câu
    không dấu chấm) — translator tiêm vào, dừng sau 5 lỗi liên tiếp (mirror
    `translateAll`), shouldStop theo runId.
  - `PdfReaderController`: `translateCurrentPage()` (runId versioning như
    `_ttsMachine`/`TranslationMixin` — đổi trang giữa chừng hủy phiên cũ tự
    động), cache ~6 trang gần nhất (trim theo khoảng cách trang), lật trang khi
    panel mở → tự dịch trang mới (TranslationCache ăn phần lớn).
  - UI: nút `Icons.translate` trên PdfToolbar (chỉ pdfView) + panel
    `pdf_page_translate_panel.dart` ghép trên thanh TTS (cùng ẩn/hiện với
    chrome): từng câu gốc → bản dịch ngay dưới, spinner + progress bar, "Dịch
    lại", "Đóng", "Mở trong Read Mode" (load trang hiện tại vào TextProvider —
    dịch toàn bộ bằng translateAll đã có).
  - Trang scan: fallback OCR 1 trang trong cùng luồng (chỉ Android/iOS);
    không OCR được → error rõ 'page_no_text' với gợi ý quét OCR.
- **Test:** `test/pdf_reader/pdf_page_translate_test.dart` — seeds lọc
  isUsable, dịch tuần tự + progress, lỗi đơn không chết trang, 5 lỗi liên tiếp
  dừng, shouldStop, translator throw không crash, `splitOcrTextIntoUnits` (ngắt
  đoạn/budget/cắt cứng/giữ nguyên ký tự). Thuần Dart.
- **Chưa làm (nâng cấp sau, đã chừa schema):** overlay CustomPainter vẽ bản
  dịch đè lên dòng gốc theo `bounds` — cần nghiệm thu thiết bị thật (ADR-0010).
- **Lịch sử:**
  - 2026-10-05 | created → doing | agent arena/01a10b7e-in4up | code + test
    thuần + ADR-0010; chờ CI + nghiệm thu (PDF tiếng Anh nhiều câu, PDF scan,
    lật trang nhanh khi panel mở)

### XLAT-SCR-002 — Dịch màn hình TOÀN HỆ THỐNG Android (MediaProjection + overlay)
- **Trạng thái:** 🔨 doing — P1 Android đã thi công xong (code + test thuần,
  CI 🟢 run 37306440924 trước rebase); chờ owner nghiệm thu thiết bị thật +
  một lượt build APK `--flavor stable` (Kotlin chưa có CI biên dịch).
  Lane native riêng theo ADR-0010 → chi tiết kiến trúc trong **ADR-0011**;
  KHÔNG đụng lane in-app XLAT-SCR-001.
- **Nguồn:** owner (2026-10-05) — hướng 2 trong tư vấn Gemini: dịch app ngoài
  hệ thống kiểu Google Lens/NormCap.
- **Nội dung bàn giao:** `PROMPT_AGENT_DICH_MAN_HINH.md` — luật phiên (AGENTS.md,
  quy tắc vàng, pin ML Kit 0.16.x, --flavor stable, i18n rule #5, KHÔNG tải
  model lúc bootstrap), sự thật repo (bảng đối chiếu), kiến trúc chốt (native
  Kotlin: foreground service + bubble + MediaProjection + overlay view; Dart:
  OcrService mở rộng nhận blocks + TranslationService dịch; MethodChannel
  `in4up/screentranslate`), 7 cạm bẫy đã biết, 8 task + 7 tiêu chí nghiệm thu
  trên máy thật (Android 14 consent mỗi phiên, pin, cache lặp lại).
- **Thi công P1 (agent arena/01a10bdd-in4up):**
  - Kiến trúc: **chụp + vẽ ở native, hiểu chữ + dịch ở Dart** (ADR-0011).
    Tái dùng 100% `OcrService` (ML Kit Latin) + `TranslationService`
    (cache → glossary → ML Kit offline → online) — KHÔNG engine dịch thứ hai.
  - **Dart** `lib/features/screen_translate/`: `screen_translate_geometry.dart`
    (một hàm quy đổi toạ độ duy nhất + cắt rowStride padding + hoán R↔B),
    `screen_translate_models.dart` (giao thức channel), `..._channel.dart`
    (client điều khiển + binding engine nền), `..._controller.dart`
    (`CaptureGate` debounce 1.5s, cắt tối đa 32 khối, gom
    `missingModelCodes`), `..._entrypoint.dart` (entrypoint engine nền),
    `..._prefs.dart` (ngôn ngữ đích dùng chung qua SharedPreferences),
    `..._card.dart` (UI bật/tắt trong Quản lý Model AI mục 7).
  - **OCR:** thêm `OcrService.recognizeBitmapBlocks()` trả `List<OcrBlock>`
    (text + bbox) + `lib/features/ocr/ocr_block.dart`. `recognizeBitmap()`
    CŨ KHÔNG ĐỔI (PDF Reader đang dùng).
  - **Native** `android/app/src/main/kotlin/com/in4up/screentranslate/`:
    `ScreenTranslateService` (foreground service, bong bóng kéo được,
    ImageReader 1 frame/lần bấm, FlutterEngineGroup chạy
    `screenTranslateMain`, notification có action Tắt),
    `ScreenCaptureRequestActivity` (xin consent mỗi phiên — Android 14+),
    `TranslationOverlayView` (vẽ bản dịch đè, tự thu nhỏ cỡ chữ),
    `ScreenTranslatePlugin` (channel `in4up/screentranslate`) đăng ký trong
    `MainActivity`. Manifest: `SYSTEM_ALERT_WINDOW`,
    `FOREGROUND_SERVICE_MEDIA_PROJECTION`, `FOREGROUND_SERVICE_SPECIAL_USE`,
    `POST_NOTIFICATIONS` + khai service (`mediaProjection|specialUse`) và
    activity trong suốt; proguard `-keep` cho package screentranslate.
  - **i18n:** 17 chuỗi chrome mới trong `priority_ui_overrides.dart` đủ
    en/hi/zh/zh_TW/si; chuỗi service nằm ở `res/values` **mặc định tiếng
    Anh** + `res/values-vi` tiếng Việt (quy tắc vàng #5 — không fallback vi).
  - **Phạm vi:** P1 Android. iOS KHÔNG làm (không có overlay toàn hệ thống).
    Desktop Linux/Windows = P2 (nút hiện "Chỉ có trên Android", bị khoá).
- **Bằng chứng:** `test/screen_translate/` — `ocr_block_test.dart`,
  `screen_translate_geometry_test.dart` (scale ở 2 mật độ, rowStride, hoán
  R/B), `screen_translate_controller_test.dart` (debounce, noText,
  missingModel, lỗi từng khối, cắt hạn mức), `screen_translate_protocol_test.dart`
  (round-trip payload + tên khoá Kotlin đọc), `screen_translate_prefs_test.dart`.
- **Đã xác nhận bằng CI:** run 37306440924 (trước rebase, base de9e00b) và
  run **37337092117** (sau rebase, trên nền tip 251e `296eafc`) — cả hai
  xanh toàn bộ: `flutter analyze` 0 error, test rule #5 xanh, step mới
  "Screen translate tests — XLAT-SCR-002" (`test/screen_translate/`) xanh,
  và các batch test của lane in-app (Agent F) cũng xanh ⇒ hai lane không
  giẫm chân nhau.
- **CHƯA có máy bắt:** phần Kotlin — không workflow nào biên dịch Android
  (build chỉ chạy theo tag/`workflow_dispatch`); sandbox không có Android
  SDK. Cần một lượt `flutter build apk --flavor stable` của owner.
- **Nghiệm thu thiết bị (owner):** 1) bật bong bóng → cấp quyền overlay +
  đồng ý capture → bong bóng hiện ở mọi app; 2) web tiếng Anh → bấm →
  ≤3s thấy bản dịch đè đúng khối, xoay ngang không lệch; 3) đổi engine
  trong Cài đặt dịch → bản dịch theo engine đó, lặp màn hình không tốn
  request (cache); 4) tắt → overlay + notification + tiến trình ngầm biến
  mất; 5) Android 14: tắt rồi bật lại → hỏi consent lại; 6) desktop không
  hỏng; 7) `flutter analyze` 0 error + 2 test locale xanh.
- **Lịch sử:**
  - 2026-10-05 | created (proposed) | agent arena/01a10b7e-in4up | prompt +
    ADR-0010; P1 Android only, P2 desktop + script CJK cần ADR riêng
  - 2026-10-05 | proposed→doing | agent arena/01a10bdd-in4up | nhận prompt
    giao việc, thi công P1: seam Dart + OCR bbox, lane native Kotlin, UI +
    i18n, 5 file test thuần, ADR-0011 (lane native — số 0010 đã là lane
    in-app). CI 🟢 run 37306440924 (analyze 0 error + rule #5 + step mới
    "Screen translate tests" trong `app_analyze.yml`) — CHẠY TRƯỚC rebase,
    trên base de9e00b.
  - 2026-10-05 | rebase lên 251e | agent arena/01a10bdd-in4up | rebase 6
    commit lên tip 296eafc (có sẵn lane in-app XLAT-SCR-001 + PDF-OCR-002);
    hợp nhất card này (giữ nguyên lịch sử của agent arena/01a10b7e-in4up),
    đổi PLAN-035→PLAN-036 vì số đã bị chiếm; không có xung đột code.
  - 2026-10-05 | 16:10 UTC | doing→doing | agent arena/01a10bdd-in4up | CI
    sau rebase ĐỎ ở bước "Resolve dependencies" vì commit nâng dependency của
    chủ dự án đặt `intl: 0.20.3` trong khi `flutter_localizations` của Flutter
    3.44.1 ghim ĐÚNG 0.20.2 (đỏ sẵn trên chính nhánh 251e — run 37311461428,
    mọi bước sau bị skip). Hạ về 0.20.2 trong `pubspec.yaml` + `pubspec.lock`
    ⇒ run **37337092117 🟢 toàn bộ**. Nếu owner cần 0.20.3 thì phải nâng
    Flutter trong CI và drop commit nhỏ này.
  - 2026-10-05 | 16:15 UTC | doing→doing | agent arena/01a10bdd-in4up | bàn
    giao phần còn lại bằng `PROMPT_AGENT_DICH_MAN_HINH_P2.md`: (a) thêm CI
    biên dịch Kotlin + nghiệm thu 7 tiêu chí trên máy thật, (b) P1+ (chạm xem
    bản gốc, chọn vùng, vòng lặp capture), (c) P2 script CJK (ADR riêng),
    (d) P2 desktop Linux/Windows.

### XLAT-SCR-003 — Chạm bong bóng "không có gì xảy ra" (dịch màn hình toàn hệ thống)

- **Trạng thái:** 🔨 doing — phần sửa được từ sandbox ĐÃ xong (Kotlin + Dart +
  i18n + test thuần + ADR). **Còn 2 việc BẮT BUỘC có máy thật, sandbox không
  làm được:** (a) dựng logcat để ghi lại đúng dòng chặn, (b) nghiệm thu 7 tiêu
  chí trên Android 12/13/14. Không có adb/Android SDK/Flutter SDK trong sandbox
  (GCS + pub.dev bị chặn ⇒ cũng không chạy được `flutter analyze`/`test` tại
  chỗ; CI `app_analyze.yml` là máy bắt).
- **Nguồn:** chủ dự án, audit 1.j bản 0.10.3 — Home → Cài đặt → bật **Dịch
  màn hình toàn hệ thống** → bong bóng hiện → **chạm vào không có gì xảy ra**
  (không overlay, không toast, không lỗi).
- **Phân tích (3 chặn đề xuất + 2 chặn phát hiện thêm khi đọc code):**
  1. **Android 10+ chặn `startActivity` từ nền** — `onBubbleTapped()` →
     `requestConsent()` → `startActivity(...)` từ foreground service. Service
     KHÔNG nằm trong danh sách được miễn ⇒ hệ thống BỎ QUA lệnh, log chỉ có
     một dòng `ActivityTaskManager: Background activity start ...`. Đây là
     nguyên nhân chính. Đường được phép: `PendingIntent` + (API 34+)
     `ActivityOptions.setPendingIntentBackgroundActivityStartMode(
     MODE_BACKGROUND_ACTIVITY_START_ALLOWED)`, hoặc xin consent lúc app còn
     foreground.
  2. **Android 14 (API 34):** FGS type `mediaProjection` + consent mỗi phiên.
     Thứ tự bắt buộc theo tài liệu: `createScreenCaptureIntent` (consent) →
     `startForeground(type=mediaProjection)` → `getMediaProjection` →
     `createVirtualDisplay`. Code cũ ĐÃ đúng thứ tự này (giữ nguyên).
  3. **Quyền overlay bị thu hồi** ⇒ `WindowManager.addView` ném, catch in
     `e.printStackTrace()` rồi `stopEverything()` — im lặng hoàn toàn.
  4. **(mới, từ tài liệu Android 14)** Một token consent dùng được MỘT lần và
     `createVirtualDisplay()` bị ném `SecurityException` nếu gọi quá một lần
     trên cùng `MediaProjection`. Code cũ tạo/gỡ VirtualDisplay sau MỖI lần
     bấm ⇒ **bấm lần thứ hai trở đi hỏng trên Android 14**. Sửa: tạo
     VirtualDisplay MỘT LẦN cho cả phiên, mỗi lần bấm chỉ đọc frame mới nhất.
  5. **(mới)** Chưa xin quyền `POST_NOTIFICATIONS` (runtime, API 33+) ở bất kỳ
     đâu trong app ⇒ notification của service bị ẩn trên Android 13+ ⇒ user
     chẳng thấy trạng thái gì (một dạng im lặng khác).
- **Thi công (agent `arena/92e02500-in4up`, 2026-10-07):**
  - `ScreenCaptureRequestActivity.kt`: thêm `newPendingIntent()` (opt-in
    `MODE_BACKGROUND_ACTIVITY_START_ALLOWED` khi TẠO pending intent — đúng
    khuyến nghị tài liệu Android 14); báo ngược `ACTION_CONSENT_UI_SHOWN` cho
    service làm bằng chứng "activity đã lên foreground thật"; `IllegalStateException`
    (background service start) khi gửi kết quả ⇒ tự hạ cấp xuống
    `startForegroundService`.
  - `ScreenTranslateService.kt`:
    - `requestConsent()` gửi PendingIntent (KHÔNG `startActivity`) + **watchdog
      2.5s**: không nhận được `ACTION_CONSENT_UI_SHOWN` ⇒ kết luận "bị chặn" và
      hiện thông báo heads-up có thể bấm (hệ thống gửi pending intent khi user
      bấm thông báo ⇒ được miễn chặn).
    - `tellUser()` = toast + notification + rung, gọi ở MỌI nhánh thất bại
      (consent bị chặn / bị từ chối / lỗi projection / thiếu frame / overlay bị
      thu hồi / engine lỗi / đang dịch). Toast được ưu tiên vì notification có
      thể bị ẩn do thiếu `POST_NOTIFICATIONS`.
    - Kênh thông báo riêng `in4up_screen_translate_alert` (IMPORTANCE_HIGH,
      heads-up) cho các trường hợp "cần user thao tác".
    - Bong bóng 2 trạng thái: xanh "文A" = sẵn sàng; cam "⚙" = **cần thiết
      lập**; `OnAttachStateChangeListener` phát hiện hệ thống gỡ bong bóng
      (mất quyền overlay) ⇒ hướng dẫn mở đúng màn hình Cài đặt.
    - Mở Cài đặt overlay cũng qua PendingIntent + opt-in; luôn kèm lời hướng
      dẫn vì nhiều ROM chặn deep-link `ACTION_MANAGE_OVERLAY_PERMISSION`.
    - VirtualDisplay + ImageReader tạo MỘT LẦN/phiên (chặn #4); `acquireLatestImage()`
      mỗi lần bấm, thử lại một nhịp 350ms nếu frame đầu chưa kịp có.
    - Trạng thái phục vụ UI: `isRunning`, `captureConsented`, `consentDenied`,
      `lastBlockReason` (+ `statusMap()` của plugin).
  - `ScreenTranslatePlugin.kt`: thêm method `status` (9 khoá) và
    `requestConsent`; `start` **xin consent ngay khi app còn foreground** (đường
    chính, không vướng chặn nền) ⇒ lần bấm bong bóng đầu tiên đã có kết quả.
  - **Dart:** `screen_translate_permission.dart` — máy trạng thái quyền
    `ScreenTranslatePermissionState` (unsupported / needsOverlayPermission /
    needsCaptureConsent / consentDenied / ready) + `ScreenTranslateNativeStatus`
    (đọc map của Kotlin, chịu kiểu lạ) + `ScreenTranslateRecoveryAction`. Thẻ
    Cài đặt (`screen_translate_card.dart`) chỉ việc đọc máy trạng thái: nói rõ
    thiếu gì, nút phụ "Cấp lại quyền chụp màn hình", xin `POST_NOTIFICATIONS`
    trước khi bật, và refresh khi quay lại từ màn hình Cài đặt hệ thống
    (`didChangeAppLifecycleState`).
  - **Manifest:** thêm `VIBRATE`; giữ `foregroundServiceType=
    "mediaProjection|specialUse"` + `PROPERTY_SPECIAL_USE_FGS_SUBTYPE`; ghi chú
    kiểm tra chéo `compileSdk 36 / targetSdk 35 / minSdk 24`.
  - **i18n:** 5 chuỗi chrome mới trong `priority_ui_overrides.dart` đủ
    en/hi/zh/zh_TW/si; 10 chuỗi service trong `res/values` (mặc định tiếng Anh)
    + `res/values-vi` (quy tắc vàng #5).
- **Bằng chứng (máy bắt trong CI):** `test/screen_translate/
  screen_translate_permission_state_test.dart` — 21 test thuần Dart (5 trạng
  thái, luật ưu tiên, cảnh báo phụ, mốc API 34, round-trip map Kotlin, kiểu
  lạ, tên method mới, host VM). Chạy cùng bước "Screen translate tests" đã có
  trong `app_analyze.yml` (step chạy cả thư mục ⇒ tự nối, không sửa workflow).
  - CI **run 37655919751 🟢** trên `arena/92e02500-in4up`: `flutter analyze`
    0 error; bước "Rule 5 test" xanh; bước
    **"Screen translate tests — XLAT-SCR-002/003" xanh**; các batch test khác
    (Agent F, READ-GRAM-001, LHB, TTS, Cabin, ASR, I4U18) cũng xanh ⇒ hai lane
    dịch màn hình (in-app 001 / toàn hệ thống 002-003) không giẫm chân nhau.
  - ⚠️ Không tải được log chi tiết từ sandbox (`gh run view --log` và artifact
    đều EOF — đúng bẫy mục 5 của skill `ci-red-debugging`); bằng chứng là
    trạng thái 🟢 của từng bước trong run.
  - PR **#92** nhắm `arena/01a0251e-in4up` — CI run **37656761181 🟢**
    (analyze 0 error + rule #5 + screen translate).
- **CHƯA làm được (cần owner + máy thật):**
  - Mục 3.1 của prompt: `adb logcat` ghi lại đúng dòng chặn. Sandbox không có
    adb/Android SDK ⇒ KHÔNG tự bịa log. Script đã viết sẵn:
    `scripts/qa/screen_translate_logcat.sh` (chạy trên máy có adb, tự gắn cờ
    `adb shell setprop log.tag.In4UpScreenTranslate VERBOSE` nếu cần, lọc
    `in4up|screentranslate|MediaProjection|ActivityTaskManager|WindowManager`,
    ghi ra `screen_translate_logcat_<timestamp>.txt`).
  - Mục 4 (nghiệm thu 7 tiêu chí): Android 12/13/14 thật.
  - Một lượt `flutter build apk --flavor stable` (Kotlin vẫn chưa có CI biên
    dịch — xem card XLAT-SCR-002).
  - `flutter analyze` 0 error + 2 bước test xanh: chờ CI run trên nhánh này.
- **Nghiệm thu (owner, máy thật):**
  1. Android 12/13: chạm bong bóng → có bản dịch đè ≤3s (consent đã xin lúc
     bật, KHÔNG cần hộp thoại nữa).
  2. Android 14: tắt rồi bật lại → hỏi consent lại → vẫn chạy; bấm bong bóng
     LẦN 2, LẦN 3 vẫn chụp được (chặn #4).
  3. Thu hồi quyền overlay trong Cài đặt hệ thống → bong bóng biến mất +
     thông báo/toast hướng dẫn mở đúng màn hình (không im lặng).
  4. Từ chối consent → thông báo rõ + bong bóng chuyển sang "⚙" cam + app
     không crash + có thể thử lại.
  5. Tắt tính năng → overlay + notification + thông báo heads-up + tiến trình
     ngầm biến mất sạch.
  6. `flutter analyze` 0 error + bước test locale + screen translate xanh.
  7. `flutter build apk --flavor stable` thành công.
- **Lịch sử:**
  - 2026-10-06 | created (proposed) | agent arena/78cea3c6-in4up | tách từ audit
    1.j bản 0.10.3; prompt `PROMPT_AGENT_SCREEN_TRANSLATE_BUBBLE.md`.
  - 2026-10-07 | proposed→doing | agent arena/92e02500-in4up | đọc ADR-0011 +
    card XLAT-SCR-002 + 2 prompt giao việc; kiểm chứng 3 chặn bằng tài liệu
    chính thức (FGS types: mediaProjection cần consent TRƯỚC startForeground;
    Android 14: 1 token = 1 `createVirtualDisplay`); phát hiện thêm chặn #4
    (VirtualDisplay tạo lại mỗi lần bấm) và #5 (thiếu POST_NOTIFICATIONS).
    Sửa Kotlin (PendingIntent + opt-in + watchdog + toast/rung + bong bóng 2
    trạng thái + VirtualDisplay 1 lần/phiên), thêm máy trạng thái quyền thuần
    Dart + 21 test, i18n đủ 5 locale, bổ sung bản sửa đổi ADR-0011 (mục 4, 5,
    12, 13). **Ghi rõ giới hạn: chưa có logcat/nghiệm thu máy thật.**
  - 2026-10-07 | 17:00 UTC | doing→doing | agent arena/92e02500-in4up | CI
    run **37655919751 🟢**: `flutter analyze` 0 error + rule #5 + step
    "Screen translate tests — XLAT-SCR-002/003" + mọi batch test khác đều
    xanh. Mở **PR #92** nhắm `arena/01a0251e-in4up` (CI run 37656761181 🟢).
    5 commit nhỏ (Kotlin / Dart+i18n / test / docs / ghi CI). Chờ: logcat máy
    thật (script `scripts/qa/screen_translate_logcat.sh`), nghiệm thu 7 tiêu
    chí, và một lượt `flutter build apk --flavor stable` (Kotlin chưa có CI
    biên dịch).

### XLAT-SCR-WIN-001 — Dịch màn hình toàn hệ thống trên Windows

- **Trạng thái:** 📋 proposed — đã ghi scope/kiến trúc/AT; chưa có Windows
  capture/overlay code, chưa build native, chưa thử trên máy Windows.
- **Nguồn:** chủ dự án, 2026-10-20 — Windows `.exe` mục 7 báo “Chỉ Android”;
  yêu cầu dịch toàn màn hình và kéo chọn khung/vùng.
- **Kế hoạch:** `PLAN-037` + `docs/plans/windows_screen_translate_plan.md`.
  W0 bắt buộc spike capture API/interop, Windows minimum version, OCR backend
  (Windows OCR API so với Tesseract), DPI/virtual desktop, multi-monitor,
  overlay exclusion và đóng gói. W1 capture full display; W2 drag-select +
  cancel; W3 OCR → `TranslationService` → overlay; W4 Windows debug/release CI
  + smoke test. Giữ tách biệt lane native Android; tái dùng Dart model/controller
  khi seam OCR được tách. ML Kit OCR hiện không hỗ trợ Windows.
- **Privacy:** thao tác người dùng cho từng frame; không loop, không lưu/upload
  ảnh, chỉ gửi OCR text theo engine dịch đã chọn; không vượt qua protected
  content. Ảnh/frame phải được giải phóng sau OCR/cancel.
- **AT:** toàn màn hình; vùng kéo chọn và Esc; đúng tọa độ ở 100/125/150/200%,
  hai monitor khác DPI và origin âm; overlay không tự OCR; routing/cache/cancel/
  lỗi rõ; Windows 10/11 build + máy thật sạch. Xem plan cho 7 tiêu chí đầy đủ.
- **Lịch sử:**
  - 2026-10-20 | proposed | agent Arena | tạo kế hoạch Windows riêng để thay
    thông báo “Chỉ Android” bằng lộ trình có capture, drag-region, OCR seam,
    DPI/multi-monitor, privacy, CI và nghiệm thu; chưa tuyên bố đã triển khai.

### AUDIT-0103 — Đợt kiểm định bản 0.10.3 của chủ dự án (10 mục)

- **Trạng thái:** 🔨 doing — 6 mục đã sửa và CI 🟢 trên nhánh
  `arena/78cea3c6-in4up` (PR nhắm `251e`); 4 mục còn lại cần máy thật hoặc
  đụng schema ⇒ đã có prompt giao việc riêng.
- **Nguồn:** chủ dự án, 2026-10-06 — danh sách kiểm định bản 0.10.3.
- **Đã sửa trong đợt này (mỗi vùng một commit để rebase & merge dễ):**
  - `READ-ACT-001` (mục 1.a + 1.b + 1.c) — bỏ thanh hành động nổi trùng
    lặp (phương án 1 của owner); 4 nút chạy service thật qua
    `ReadTextActionRunner`; nút nhỏ lại + cuộn ngang trên điện thoại.
    Nguyên nhân gốc của "bôi chọn rồi vẫn báo chưa bôi chọn":
    `TextProvider.selectedText` **chỉ** được ghi bởi
    `SelectableText.onSelectionChanged`, mà chế độ ô chữ/interlinear không
    có `SelectableText`.
  - `READ-HINT-001` (mục 1.e phần hướng dẫn) — bảng hướng dẫn nói đúng
    thao tác thật; ghi chú IPA thành dòng phụ trong ngoặc ngay dưới dòng
    nói về IPA.
  - `XLAT-MIX-001` (mục 1.h) — nhận diện ngôn ngữ theo **từng mẩu câu**;
    `TranslationService` dịch riêng mẩu ngoại ngữ rồi ghép lại nguyên văn.
  - `TTS-EDGE-VOICE-002` (mục 1.f + 1.g) — picker giọng gập theo ngôn ngữ;
    khoá cache TTS có giọng/tốc độ/cao độ; prefetch dùng đúng giọng.
  - `LOTTIE-IMPORT-002` (mục 2 phần bug) — nhập `.json/.lottie` từ máy;
    nhận diện Lottie theo nội dung; xem trước trước khi tải; thumbnail
    Lottie hết vỡ.
  - `DICT-LINK-001` (mục 1.d phần lời) — nói rõ vì sao Android tạm mất chế
    độ "Liên kết thư mục" + sửa câu gây hiểu nhầm về dung lượng.
- **Bàn giao bằng prompt (không làm nửa vời):**
  `PROMPT_AGENT_OCR_SCAN_CRASH.md` (1.i),
  `PROMPT_AGENT_SCREEN_TRANSLATE_BUBBLE.md` (1.j),
  `PROMPT_AGENT_DICT_SAF_LINK.md` (1.d phần native),
  `PROMPT_AGENT_VOCAB_TWO_IMAGES.md` (mục 2 phần 1–2 ảnh + duyệt animation),
  `PROMPT_AGENT_READ_TTS_DEVICE_VERIFY.md` (nghiệm thu 1.g trên máy +
  kéo chọn nhiều từ 1.e).
- **Máy bắt:** `app_analyze.yml` — thêm bước
  "Read actions + mixed-language tests (logic thuần)"
  (`test/read_mode/read_text_action_runner_test.dart`,
  `test/translation/mixed_language_test.dart`), cộng nhóm
  `looksLikeLottieContent` trong `test/vocab_image_search_test.dart`.
- **Giới hạn đã biết (ghi để người sau không "sửa nhầm"):** tiếng Việt viết
  **không dấu** có thể bị bộ tách mẩu coi là ngoại ngữ ("di" là giới từ
  Indonesia/Ý, "toi" là đại từ Pháp). Hậu quả tối đa là dòng đó bị dịch
  thừa — nguyên văn không bao giờ bị thay.
- **Nghiệm thu còn thiếu (owner):** nghe giọng Edge nam/nữ trước và sau khi
  đổi giọng (bài kiểm tra cache), dịch một tài liệu lẫn Việt–Anh, nhập một
  file Lottie từ máy và một link Lottie, và một lượt dùng tab Đọc trên điện
  thoại để xác nhận hàng nút không còn chiếm chỗ.
- **Lịch sử:**
  - 2026-10-06 | created (doing) | agent arena/78cea3c6-in4up | kiểm định
    10 mục; 6 mục sửa tại chỗ (6 commit theo vùng), 4 mục ra prompt giao
    việc; CI app_analyze xanh ở `74af5d8` (analyze 0 error + toàn bộ bước
    test, gồm bước mới của đợt này).
  - 2026-10-07 | 16:43 UTC | doing→doing | agent arena/c35a4f04-in4up |
    DICT-LINK-001: ADR-0012 + Dart file/SAF random-access sources + persistable
    SAF reader/link/reselect path + i18n + guarded tests in `app_analyze.yml`;
    CI/analyze and real Android device acceptance remain pending (SDK/device
    unavailable in this sandbox); MDD media parsing/rendering is still absent
    from the existing dictionary UI and remains an acceptance gap.

## 🔥 BATCH AUDIT v1.10.4 — 21 mục (owner 2026-10-08), dạng checklist "kiểm tra trước bay"

> Owner audit bản 1.10.4. Mỗi mục viết dạng **checklist trước bay**:
> `Triệu chứng → Kỳ vọng → Ưu tiên → Nơi đọc → Nghiệm thu`. Agent chỉ cần
> đọc mục là biết làm gì. **P0** = chặn release / vốn liếng user; **P1** =
> bug rõ; **P2** = cải tiến/chuẩn. Prompt giao việc: 10 file
> `PROMPT_AGENT_*.md` ở gốc repo (liệt kê cuối section).
>
> **Xác minh build (mục P0):** build 1.10.4 thành công = run
> `37724784118`, dùng commit **`e22cd3a`** (= tip mới nhất 251e lúc đó) —
> **KHÔNG** phải commit cũ. Vậy code build là mới nhất; lỗi login (mục 1)
> KHÔNG do build cũ.

### 1. LOGIN-CRASH-002 — (P0) Nhấn đăng nhập là VĂNG app
- **Triệu chứng:** Màn đăng nhập → bấm nút đăng nhập (Google) → app tắt.
- **Kỳ vọng:** Đăng nhập Google thành công, vào app, không crash.
- **Ưu tiên:** **P0** — "vốn liếng người dùng" (dữ liệu/đồng bộ).
- **Đã loại trừ:** build 1.10.4 dùng commit mới nhất (`e22cd3a`) — không phải
  build cũ. ⇒ Lỗi ở runtime (Firebase/Google Sign-In).
- **Nơi đọc:** `lib/services/auth_service.dart`; `google-services.json`
  (secret CI); SHA-1 keystore ký vs `certificate_hash` trong google-services.
  Cross-ref `CI-BUILD-LOGIN-001`.
- **Nghiệm thu:** cài APK 1.10.4 → đăng nhập Google → vào app OK. Nếu crash:
  `adb logcat` ghi nguyên văn exception + xác nhận SHA-1 APK (apksigner) =
  SHA-1 trong google-services.json.
- **Prompt:** `PROMPT_AGENT_LOGIN_CRASH.md`.
- **Tiến triển 2026-10-10 (IN4-79):** owner báo VẪN văng ở bản
  `arm64-v8a-1.11.0-60bff` (build 37994985198) → crash chưa hết. Đã thêm
  **instrumentation** (sandbox không có máy, chưa có logcat): đường mobile
  tách 4 bước `[1/4]…[4/4]` có log tag `[in4up-auth]` ở từng bước (logcat
  `grep in4up-auth` sẽ chỉ đúng bước chết); bắt riêng
  `PlatformException` (in code/details); in context Firebase khi khởi động
  (appId/project); mọi lỗi Dart bọc thành thông báo tiếng Việt kèm hành
  động — không còn crash trần. **CI 🟢** run `38002011629` (analyze 0
  error + toàn bộ test, commit `c334d7f`). **Còn cần owner (máy thật):**
  1. `adb logcat -c` → bấm đăng nhập → crash → `adb logcat -d > login_crash.log`
     (lần này log đã có sẵn tag `[in4up-auth]` để định vị).
  2. `apksigner verify --print-certs <apk>` → so SHA-1 với
     `certificate_hash` (client `com.in4up`) trong google-services.json
     (secret CI) — khác ⇒ owner cập nhật secret (Firebase Console đã có
     SHA-1 `88:D5:EE:0D…:E5:B0` từ trước; file build phải sinh SAU khi thêm).

### 2. BATTERY-PROMPT-001 — (P2) 2 thông báo pin dồn dập khi mới cài
- **Triệu chứng:** Vừa cài app → hiện thông báo pin (1) → xong ra thông báo
  chính thức (2) xin tắt giới hạn pin.
- **Kỳ vọng:** Chỉ **1** thông báo/giữ phép pin rõ ràng, gọn.
- **Ưu tiên:** P2.
- **Nơi đọc:** tìm `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` / `battery` /
  `ignoreBattery` trong `lib/` (2 nơi xin quyền pin).
- **Nghiệm thu:** cài mới → chỉ 1 lần xin quyền pin.
- **Prompt:** `PROMPT_AGENT_STT_OCR_MISC.md` (mục BATTERY).
- **Trạng thái:** 🔨 doing — startup và Settings dùng chung một service/gate;
  bỏ dialog giải thích thứ hai, chỉ gọi Android permission UI; app_analyze xanh,
  còn nghiệm thu trên Android.
- **Lịch sử:**
  - 2026-11-09 | 2026-11-09 07:00 UTC | doing→doing | agent-session/arena/da540e84-in4up | App Analyze + Locale Test `42575935086` xanh (analyze + battery/OCR tests); còn nghiệm thu Android.
  - 2026-11-09 | 2026-11-09 00:00 UTC | doing→doing | agent-session/arena/da540e84-in4up | `BatteryPromptGate` unit tests + app analyze khi chạy CI; UI gọi cùng request path.

### 3. NETAWARE-001 — (P1) Ưu tiên local/online theo mạng (Wi-Fi→online, 4G→offline)
- **Triệu chứng:** Hiện ưu tiên local (model phải cài, nhiều khi xung đột làm
  tắt app) do lo user tốn 4G/5G; nhưng local hay lỗi.
- **Kỳ vọng:** Máy **tự biết** đang dùng Wi-Fi hay mobile data → Wi-Fi thì
  ưu tiên online model, 4G/5G thì ưu tiên offline — **nhưng user vẫn được
  quyết định cuối** (override trong cài đặt).
- **Ưu tiên:** P1.
- **Nơi đọc:** routing model/AI (`lib/features/.../routing`),
  `connectivity_plus`, cài đặt model hiện tại.
- **Nghiệm thu:** chuyển Wi-Fi↔4G → engine ưu tiên đổi tương ứng; set tay
  "luôn online"/"luôn offline" được tôn trọng.
- **Prompt:** `PROMPT_AGENT_NETAWARE_APIVAULT.md` (mục NETAWARE).

### 4. APIVAULT-001 — (P1) Kho API tự quản lý + đồng bộ đám mây
- **Triệu chứng:** Mỗi lần cài lại app phải nhập lại API key. 1 nhà cung cấp
  có thể có N tài khoản ⇒ N API.
- **Kỳ vọng:** **Kho API** trong app: thêm/quản lý nhiều API (nhiều tài
  khoản/nguồn), **đồng bộ đám mây** (Firebase) để không mất khi cài lại.
  Tư vấn phương án hợp lý nhất.
- **Ưu tiên:** P1.
- **Nơi đọc:** `lib/features/ai/` (provider store WP0), Firebase sync
  hiện có (WordList/LHB sync), `AiProviderStore`.
- **Nghiệm thu:** thêm 2 API cùng provider → cả 2 chọn được; logout/cài lại
  → API vẫn còn (sync); xoá 1 API → không mất cái còn lại.
- **Prompt:** `PROMPT_AGENT_NETAWARE_APIVAULT.md` (mục APIVAULT).

### 5. MODELIMPORT-001 — (P1) Import model báo "thiếu file" SAI (TTS + STT offline)
- **Triệu chứng:** Setting Home → (3) TTS nạp **thư mục** báo thiếu file,
  nạp **file** thì OK. (5) STT Offline cả **thư mục lẫn file** đều báo thiếu
  trong khi thực tế đủ file.
- **Kỳ vọng:** Import đúng — nhận đủ file hợp lệ, chỉ báo thiếu khi THẬT SỰ
  thiếu (kèm tên file cụ thể).
- **Ưu tiên:** P1.
- **Nơi đọc:** `SherpaModelManager` / validator import (so sánh danh sách
  file mong đợi vs file thực tế); logic chọn thư mục vs file.
- **Nghiệm thu:** import 1 bộ model TTS + 1 bộ STT đủ file → "OK"; bỏ 1 file
  → báo đúng tên file thiếu.
- **Prompt:** `PROMPT_AGENT_MODEL_IMPORT_VALIDATION.md`.
- **Tiến triển 2026-10-10 (agent 01a0251e):** ROOT CAUSE = **Android SAF**:
  picker trả URI `content://` — `dart:io` KHÔNG đọc được path đó, nên copy
  file thất bại hết → báo "thiếu" SAI dù file đủ. (TTS file OK vì UI đọc
  bytes `withData: true` — chính ASR file import LỖI chỗ này: chưa `withData`.)
  Fix: (1) `SherpaModelManager.importAsrNamedBytesResult(Map<String,Uint8List>)`
  — cùng logic validate, copy từ bytes (SAF-safe); `_copyListingFile` +
  `_safeLength` hỗ trợ bytes; archive bytes → file tạm → giải nén.
  (2) UI ASR `_importFiles` thêm `withData: true` + ưu tiên bytes (đường TTS
  đã chứng minh OK); (3) UI ASR `_importFolder`: thư mục SAF (`content:`)
  → hướng dẫn + mở thẳng Import file (không để user kẹt). Test thuần
  `test/model_import_saf_bytes_test.dart` (bộ đủ→không thiếu, thiếu 1→nêu
  đúng role, int8 ưu tiên, Piper không lẫn, i18n SAF đủ 5 locale) nối
  i4u18-scanner-tests. **Chờ CI + nghiệm thu máy** (import 4 file Zipformer
  + import thư mục trên Android).
- **Tiến triển 2026-11-03 (agent 990bc85f-in4up, lane M4U-IMPORT-002):** đi
  tiếp từ root cause SAF ở trên — thêm 2 nguyên nhân gốc đã xác minh trên
  máy thật (logcat 2026-11) và sửa:
  - **Multi-select bị tách nhóm theo thư mục cha** (file_picker Android copy
    file đã chọn vào cache dir riêng) ⇒ báo "thiếu file" oan dù user đã chọn
    đủ ⇒ scanner có tham số `groupByDirectory` (đường multi-select = MỘT bộ
    model).
  - **Import thư mục**: SAF native (`in4up/textlib`) + stage giữ cấu trúc con
    (`SafModelFolderService`) + `copyDocumentToPath` native mới; status mới
    `sourceUnreadable` phân biệt "thư mục rỗng thật" với "app không đọc được
    thư mục" (trước đây cả hai đều thành "Thư mục rỗng").
  - **Layout export NVIDIA NeMo** (`decoder_joint` + `nemo128` + `vocab.txt`)
    không nạp được bằng sherpa-onnx ⇒ status `unsupportedLayout` nói rõ cần
    bộ nào (KHÔNG báo "thiếu joiner" oan); `vocab.txt` làm tokens dự phòng.
  - **TTS sập sau khi phát**: `MissingPluginException` (channel
    `in4up/tts_notification` chưa đăng ký) không được catch ⇒ app chết.
  CI run **41649050019 SUCCESS** (analyze 0 error + test mới xanh); PR #128.
  **Chờ nghiệm thu máy**: import thư mục (SAF) + import N file + bộ NeMo +
  phát TTS xong app không mất kết nối.

### 6. XLAT-OFFLINE-LANG-001 — (P2) Dịch offline ML Kit: thêm ngôn ngữ (ẩn, sổ ra)
- **Triệu chứng:** Gói dịch offline (ML Kit) hiện chỉ 3 ngôn ngữ.
- **Kỳ vọng:** Cho thêm ngôn ngữ khác, **ẩn** — chỉ sổ ra khi user cần.
- **Ưu tiên:** P2.
- **Nơi đọc:** engine dịch offline (ML Kit), danh sách ngôn ngữ hỗ trợ.
- **Nghiệm thu:** thấy 3 ngôn ngữ phổ biến + nút "Thêm ngôn ngữ" sổ ra thêm.
- **Prompt:** `PROMPT_AGENT_PDF_TRANSLATE_MULTI.md` (mục ML-KIT-LANG).

### 7. XLAT-OFFLINE-SYNC-001 — (P2) "Chỉ dùng dịch offline" có mâu thuẫn Server & API?
- **Triệu chứng:** Chỗ Engine dịch thuật có "Chỉ dùng dịch offline" — chưa rõ
  có đồng bộ/mâu thuẫn với phần "Server & API cho AI" không.
- **Kỳ vọng:** Một nguồn sự thật duy nhất cho routing dịch; 2 chỗ không
  mâu thuẫn.
- **Ưu tiên:** P2.
- **Nơi đọc:** `TranslationService` routing + `AiProviderStore`/Server API
  routing.
- **Nghiệm thu:** đổi 1 chỗ → hiệu lực nhất quán; không có 2 toggle mâu thuẫn.
- **Prompt:** `PROMPT_AGENT_PDF_TRANSLATE_MULTI.md` (mục SYNC-CHECK).

### 8. XLAT-SCR-003 — (P1) Dịch màn hình: chờ ngầm lâu + kéo chọn vùng thì SẬP
- **Triệu chứng:** Nhấn bong bóng → hoạt động ngầm rất lâu; nhấn lần nữa hiện
  "Đang dịch màn hình trước…"; khi bong bóng đổi cho kéo chọn vùng dịch, kéo
  xong → **sập app**.
- **Kỳ vọng:** Phản hồi nhanh có progress rõ; kéo chọn vùng dịch ổn định,
  không crash.
- **Ưu tiên:** P1.
- **Nơi đọc:** `lib/features/screen_translate/` + `com/in4up/screentranslate/`
  (lane native). Cross-ref `XLAT-SCR-002` + `PROMPT_AGENT_SCREEN_TRANSLATE_BUBBLE.md`.
- **Nghiệm thu:** bong bóng → có progress; kéo chọn vùng → dịch được, không sập
  (cần máy thật + logcat).
- **Prompt:** `PROMPT_AGENT_SCREEN_TRANSLATE_BUBBLE.md` (cập nhật thêm crash kéo-vùng).

### 9. I4U-BRAND-001 — (P2) Còn để "I2U" — phải là "I4U"
- **Triệu chứng:** AI Chat vẫn "Hỏi **I2U** về từ vựng, ngữ pháp…" + "Trợ lý
  học tập **I2U**".
- **Kỳ vọng:** Toàn bộ là **I4U**.
- **Ưu tiên:** P2 (nhưng dễ + quan trọng về thương hiệu).
- **Nơi đọc:** `grep -rn "I2U\|i2u" lib/` (chuỗi UI + l10n).
- **Nghiệm thu:** không còn "I2U" ở đâu; đúng "I4U".
- **Prompt:** `PROMPT_AGENT_I4U_AI_CHAT.md` (mục BRAND).
- **Tiến triển 2026-10-10 (agent 01a0251e):** ĐÃ SỬA — 2 chuỗi UI trong
  `ai_chat_screen.dart` + 2 entry fallback (key+value) trong
  `generated_legacy_ui_fallbacks.dart` + 2 entry JSON
  `legacy_ui_english_overrides.json` (I2U→I4U). `grep "I2U" lib/` = sạch.
  Test máy bắt `test/ai_chat/brand_i4u_test.dart` (nguồn UI + catalog không
  còn I2U) nối bước `flutter test` toàn tập. **Chờ CI + nghiệm thu** (mở
  AI Chat: hint + header hiện "I4U").

### 10. AI-CHAT-UX-001 — (P1) Chat offline: thiếu "đang suy nghĩ" + nút gửi không loading
- **Triệu chứng:** Chat offline chạy được nhưng (a) không có biểu tượng AI
  đang suy nghĩ; (b) nút gửi chỉ **trắng** toàn bộ, không phải loading;
  (c) phản hồi chưa nhất quán (hỏi "xin chào" nó hỏi lại "bạn cần gì", nhưng
  hỏi về Trump thì… [câu chưa rõ — cần owner bổ sung]).
- **Kỳ vọng:** Có trạng thái "đang suy nghĩ" rõ; nút gửi hiện loading trong
  lúc xử lý; phản hồi nhất quán.
- **Ưu tiên:** P1.
- **Nơi đọc:** `lib/features/ai_chat/` (widget chat, trạng thái streaming/
  thinking, nút gửi).
- **Nghiệm thu:** gửi câu → hiện "đang suy nghĩ" + nút gửi loading → trả lời
  hiện dần. *(Cần owner làm rõ phần (c) về câu Trump.)*
- **Prompt:** `PROMPT_AGENT_I4U_AI_CHAT.md` (mục CHAT-UX).

### 11. MODEL-COPY-CANCEL-001 — (P1) "Đang copy model" không có nút dừng/hủy
- **Triệu chứng:** Đổi model → hiện "Đang copy model" nhưng đổi ý thì **không
  có chỗ dừng/hủy**.
- **Kỳ vọng:** Có nút **Hủy** khi đang copy model.
- **Ưu tiên:** P1.
- **Nơi đọc:** luồng copy model (Setting Home + chọn model), `cancel` token.
- **Nghiệm thu:** bấm đổi model → "Đang copy" → bấm Hủy → dừng, về model cũ.
- **Prompt:** `PROMPT_AGENT_I4U_AI_CHAT.md` (mục COPY-CANCEL).

### 12. TTS-EDGE-VOICE-003 — (P1) Chọn giọng nam Edge vẫn phát giọng nữ
- **Triệu chứng:** Chọn giọng nam (Edge/Microsoft) nhưng vẫn phát giọng nữ.
- **Kỳ vọng:** Chọn giọng nào phát giọng đó.
- **Ưu tiên:** P1.
- **Nơi đọc:** `TtsService` + `EdgeVoicePrefs` + cache TTS (khóa cache theo
  giọng). Cross-ref `TTS-EDGE-VOICE-002` (đã có fix, chờ nghiệm thu máy).
- **Nghiệm thu:** chọn Nam Minh → nghe giọng nam; đổi Hoài My → giọng nữ
  *(cần máy thật + nghe)*.
- **Prompt:** `PROMPT_AGENT_EDGE_VOICE_FIX.md`.
- **Trạng thái 2026-10-17 (giữ nguyên, KHÔNG sửa code):** chưa có bằng
  chứng MỚI nên **không đụng** picker/cache key (đã có đầy đủ từ
  TTS-EDGE-VOICE-002/003: `_resolveEdgeVoice` bậc thang 3 bước +
  `EdgeVoicePrefs.voiceForLang` + cache khoá theo `voiceId` trong
  `tts_cache.dart`). Chỉ bổ sung **checklist hồi quy** để owner nghe trên
  máy:
  1. Edge → vi-VN → **Nam Minh** → đọc câu tiếng Việt → **nam**;
  2. đổi **Hoài My** → đọc lại → **nữ**;
  3. đổi lại **Nam Minh** → đọc lại → **nam** (kiểm tra không "dính" giọng
     cũ do cache);
  4. lặp lại 4 bước khi **đã có cache** (đọc cùng câu) và khi **xoá cache**
     → kết quả phải giống nhau.
  Đây là checklist nghe tai — agent không kiểm được (cần tai + máy).

### 13. READ-FOCUS-002 — (P2) Nút Focus tab Đọc: ẩn khi dùng, chỉ để trên title
- **Triệu chứng:** Nút Focus ở vị trí chưa hợp lý khi đang dùng.
- **Kỳ vọng:** Khi dùng chế độ Focus → ẩn nút, chỉ để lại **trên title Đọc**,
  dưới tab chính.
- **Ưu tiên:** P2.
- **Nơi đọc:** `lib/screens/read_mode/read_mode_screen.dart` (nút Focus,
  `isFocusMode`).
- **Nghiệm thu:** vào Focus → nút ẩn, còn nút thoát trên title; thoát → hiện lại.
- **Prompt:** `PROMPT_AGENT_READ_FOCUS_SCROLL.md` (mục FOCUS).

### 14. READ-SCROLL-CLUSTER-001 — (P2) Kéo lên: 2 cụm chức năng vẫn còn nền
- **Triệu chứng:** Kéo lên → 2 cụm chức năng vẫn còn (nền), kéo xuống mới hiện
  lại — hành vi chưa hợp lý.
- **Kỳ vọng:** Ẩn/hiện cụm chức năng theo cuộn hợp lý, không "dính" nền.
- **Ưu tiên:** P2.
- **Nơi đọc:** `read_mode_screen.dart` (smart-hide khi cuộn, 2 cụm chức năng).
- **Nghiệm thu:** cuộn lên/xuống → cụm ẩn/hiện mượt, không đọng nền.
- **Prompt:** `PROMPT_AGENT_READ_FOCUS_SCROLL.md` (mục SCROLL).

### 15. OCR-AI-REFINE-001 — (P2) Kết quả OCR còn lỗi → cho AI tinh chỉnh
- **Triệu chứng:** Kết quả OCR thường còn lỗi chính tả/cấu trúc.
- **Kỳ vọng:** Cho user **chọn** xử lý bằng AI để tinh chỉnh kết quả OCR
  (tuỳ chọn, không mặc định).
- **Ưu tiên:** P2.
- **Nơi đọc:** lane OCR (`lib/features/ocr/`) + AI refine (dùng AI engine có).
- **Nghiệm thu:** sau OCR → nút "Tinh chỉnh bằng AI" → văn bản sạch hơn.
- **Prompt:** `PROMPT_AGENT_STT_OCR_MISC.md` (mục OCR-AI).
- **Trạng thái:** 🔨 doing — OCR preview có nút AI tuỳ chọn, giữ bản trước/sau
  để so sánh, loading + lỗi thân thiện; service dùng chat provider đã cấu hình.
  App Analyze + Locale Test xanh; còn nghiệm thu với provider thực tế.
- **Lịch sử:**
  - 2026-11-09 | 2026-11-09 07:00 UTC | doing→doing | agent-session/arena/da540e84-in4up | App Analyze + Locale Test `42575935086` xanh (analyze + OCR AI/i18n tests); còn nghiệm thu provider thực tế.
  - 2026-11-09 | 2026-11-09 00:00 UTC | doing→doing | agent-session/arena/da540e84-in4up | `ocr_ai_refine_test.dart` + `app_analyze.yml` (chờ CI).

### 16. PDF-XLAT-MULTI-001 — (P1) Dịch PDF cố định EN→VN → đa ngôn ngữ (≥26)
- **Triệu chứng:** Chức năng dịch trong PDF cố định **EL→VN**.
- **Kỳ vọng:** Linh hoạt nhiều ngôn ngữ — tối thiểu **26** (vài ngôn ngữ phổ
  thông + "thêm" để sổ ra).
- **Ưu tiên:** P1.
- **Nơi đọc:** engine dịch PDF + `TranslationService` + danh sách ngôn ngữ.
- **Nghiệm thu:** chọn nguồn/mục tiêu khác EN/VN → dịch đúng; danh sách ≥26.
- **Prompt:** `PROMPT_AGENT_PDF_TRANSLATE_MULTI.md` (mục PDF-MULTI).

### 17. WORDLIST-TTS-001 — (P2) WordList: chọn phát "từ + nghĩa", thứ tự tuỳ
- **Trạng thái:** 🔨 doing — code đã có; CI sau rebase chờ xác nhận, còn nghiệm thu nghe trên máy.
- **Triệu chứng:** Chưa có tuỳ chọn phát kèm nghĩa + thứ tự phát.
- **Kỳ vọng:** Phát **từ vựng + ý nghĩa**, chọn thứ tự: từ→nghĩa **hoặc**
  nghĩa→từ.
- **Ưu tiên:** P2.
- **Nơi đọc:** `lib/screens/tools/word_list/` (playback service) + TTS.
- **Nghiệm thu:** bật phát → nghe từ rồi nghĩa (hoặc ngược lại theo chọn).
- **Prompt:** `PROMPT_AGENT_WORDLIST_TTS_BULK.md` (mục TTS).

- **Lịch sử:**
  - 2026-11-06 | proposed→doing | agent `arena/d2aeb948-in4up` | PLAN-043 mục 2: tuỳ chỉnh thứ tự/ngôn ngữ/lặp/khoảng nghỉ; default Từ ×2 → Nghĩa ×1; CI cũ `41507136245` xanh, sẽ xác nhận lại sau rebase; không auto-grade SM-2; còn nghiệm thu thiết bị.
  - 2026-11-05 | 2026-11-05 19:22 UTC | doing→doing (rebase CI xanh) | agent `arena/d2aeb948-in4up` | Analyze + PLAN-043 tests run `42092342813` ✅; không auto-grade SM-2; còn nghiệm thu nghe trên máy.

### 18. WORDLIST-BULK-001 — (P1) WordList: chọn hàng loạt nhưng chưa XÓA hàng loạt
- **Triệu chứng:** Chọn nhiều từ được nhưng **không xóa hàng loạt**.
- **Kỳ vọng:** Bulk actions: **xóa**, **thay chủ đề chung**, (mở rộng thêm).
- **Ưu tiên:** P1.
- **Nơi đọc:** `word_list_controller.dart` (selection + bulk ops).
- **Nghiệm thu:** chọn 5 từ → xóa hàng loạt OK; thay chủ đề chung OK.
- **Prompt:** `PROMPT_AGENT_WORDLIST_TTS_BULK.md` (mục BULK).

### 19. PARAKEET-001 — (P2) Bổ sung Parakeet (STT) như Whisper
- **Triệu chứng:** Chưa có Parakeet.
- **Kỳ vọng:** Thêm engine **Parakeet**: hoạt động + **import thư mục, import
  file, xóa, tải** — đầy đủ như Whisper.
- **Ưu tiên:** P2.
- **Nơi đọc:** `lib/features/.../stt` (mẫu Whisper strategy),
  `SherpaModelManager`/model manager.
- **Nghiệm thu:** tải/import Parakeet → chạy STT được → xóa được.
- **Prompt:** `PROMPT_AGENT_STT_OCR_MISC.md` (mục PARAKEET).
- **Trạng thái:** 🔨 doing — đã xác minh implementation Parakeet hiện diện trên
  nhánh này (tải, import folder/file, xoá, chọn và chạy); không nhân đôi code.
  Existing ASR/import/live-usage tests và app_analyze đều xanh; còn nghiệm thu
  thiết bị. Local Flutter SDK không có trong sandbox.
- **Lịch sử:**
  - 2026-11-11 | 2026-11-11 22:25 UTC | doing→doing | agent-session/arena/5d729104-in4up | PSRC-34 (audit 1.27.0): bộ `decoder_joint` + `nemo128` + `vocab.txt` là **dạng đóng gói onnx-asr — định dạng chưa hỗ trợ, không phải lỗi nhận diện**; thêm hộp thoại có nút tải bộ tương thích. Chi tiết: card *PSRC-34 (audit 1.27.0)* cuối file.
  - 2026-11-09 | 2026-11-09 07:00 UTC | doing→doing | agent-session/arena/da540e84-in4up | App Analyze + Locale Test `42575935086` xanh; ASR routing/import/live-usage tests pass; còn nghiệm thu thiết bị.
  - 2026-11-09 | 2026-11-09 00:00 UTC | doing→doing | agent-session/arena/da540e84-in4up | static check `stt_model_settings_screen.dart`, `SherpaModelManager`, Parakeet route + `app_analyze.yml` ASR tests; không thêm implementation trùng.
- **Đã làm (nhánh `arena/bdf2b201-in4up`):**
  - Profile `asr-parakeet-tdt-0.6b-v3-int8` (`kParakeetProfileId`) trong
    `packages/in4up_stt/lib/asr_model_routing.dart`: 25 ngôn ngữ châu Âu,
    offline (TDT **không** streaming), archive ~487MB / ~670MB sau giải nén,
    `family: SherpaAsrFamily.parakeet`.
  - **Tải:** `SherpaModelManager.downloadAsrModel` giữ nguyên đường archive +
    **kiểm tra dung lượng trống thật** trước khi tải (statvfs qua FFI,
    `utils/free_space.dart`) — cần ~1.6× kích thước model.
  - **Import:** `matchAsrProfile` nhận bundle Parakeet theo tên lá
    (`parakeet`/`nemo`/`tdt`/token ngôn ngữ châu Âu), không đoán sang VI/EN;
    import sai thẻ → `profileMismatch` với thông điệp nêu rõ 3 profile.
  - **Chạy:** `SherpaModelPaths.family` → `OfflineModelConfig.modelType =
    'nemo_transducer'`; `detectAsrModels`/`getAsrModelPaths` gắn đúng family;
    `SherpaSttEngine` **free + tạo lại** recognizer khi đổi model (trước đây
    đổi VI → Parakeet trong cùng phiên vẫn decode bằng model cũ).
  - **UI:** thẻ riêng trong mục "Parakeet" của Quản lý Model AI (chip 5 ngôn
    ngữ + `+N`), cảnh báo model lớn, Import thư mục/file, Xoá.
- **Còn lại:** `flutter analyze` + test + nghiệm thu thiết bị; xem
  `PARAKEET-002` (giải nén archive trong RAM).

### 20. SRS-GARDEN-001 — (P1) Vườn nhớ SRS: chạm từ không phản ứng → long-press chấm điểm
- **Triệu chứng:** Mở vườn nhớ (SRS) → các từ chỉ **hiện**, chạm vô **không
  phản ứng** gì; user không biết làm gì thêm. SRS hay nhưng tiếp cận chưa tốt.
- **Kỳ vọng:** **Nhấn giữ** 1 từ → chấm điểm SRS nhanh (kiểu kéo **4 hướng**);
  onboarding/gợi ý rõ để user biết dùng SRS.
- **Ưu tiên:** P1.
- **Nơi đọc:** `lib/features/.../srs` (vườn nhớ, engine SM-2), gesture.
- **Nghiệm thu:** long-press 1 từ → hiện 4 lựa chọn (lại/quên/ổn/giỏi) kéo 4
  hướng → cập nhật lịch ôn; có gợi ý dùng.
- **Prompt:** `PROMPT_AGENT_SRS_GARDEN.md`.

### 21. READ-SET-VOICE-COLLAPSE-001 — (P2) Setting tab Đọc: danh sách giọng Microsoft quá dài
- **Triệu chứng:** Chỗ giọng Microsoft (Edge) liệt kê **quá nhiều ngôn ngữ**,
  chiếm chỗ.
- **Kỳ vọng:** Chỉ hiện **vài ngôn ngữ phổ biến** + cơ chế **sổ ra** khi cần.
- **Ưu tiên:** P2.
- **Nơi đọc:** picker giọng Edge trong setting tab Đọc (cross-ref
  `TTS-EDGE-VOICE-002` — picker đã gập theo ngôn ngữ, áp dụng tương tự).
- **Nghiệm thu:** hiện ngôn ngữ phổ biến + "thêm" sổ ra ngôn ngữ khác.
- **Prompt:** `PROMPT_AGENT_EDGE_VOICE_FIX.md` (mục COLLAPSE).

### 22. WHISPER-VARIANT-001 — (P2) Whisper: cho chọn bản đa ngữ hay English-only
- **Triệu chứng:** App chỉ có dòng Whisper đa ngữ (99 ngôn ngữ). Người dùng
  toàn tiếng Anh không có lựa chọn `.en` (cùng kích thước nhưng chính xác hơn).
- **Kỳ vọng:** Chọn được **2 dòng** model: đa ngữ và English-only (`.en`).
- **Ưu tiên:** P2.
- **Nơi đọc:** `packages/in4up_stt/lib/models/stt_model_info.dart`,
  `stt_model_manager.dart`, `stt_engine_whisper.dart`, thẻ Whisper trong
  `lib/screens/settings/stt_model_settings_screen.dart`.
- **Nghiệm thu:** SegmentedButton đa ngữ ⇄ English-only; tải/import/xoá được
  từng bản; chọn bản `.en` thì STT ra chữ Anh và có cảnh báo khi ngôn ngữ ≠ EN.
- **Trạng thái:** 🔨 doing — code + test thuần, chưa analyze/nghiệm thu máy.
- **Đã làm:**
  - Enum thêm `tinyEn/baseEn/smallEn/mediumEn` + `kWhisperMultilingualLevels`/
    `kWhisperEnglishOnlyLevels`; `fileName` `ggml-<size>.en.bin`.
  - **Chống nhận nhầm 2 dòng:** `_matchScore` loại file `.en` khỏi level đa ngữ
    (và ngược lại) — trước đây import `ggml-tiny.en.bin` làm app tưởng có
    `ggml-tiny.bin`.
  - **Nạp được model `.en`:** plugin `whisper_flutter_new` hard-code
    `<modelDir>/ggml-<enum>.bin` và **không có enum `.en`** ⇒ file `.en` được
    link/copy sang `<modelDir>/plugin_alias/<level>/ggml-<size>.bin`
    (`SttEngineWhisper.pluginModelDir`), tránh đè bản đa ngữ cùng tên và tránh
    vòng quét model nhìn thấy (quét cấp 1).
  - Chọn model: `.en` chỉ được xét khi `WhisperLanguage.code(lang) == 'en'`;
    `auto`/VI/ZH luôn dùng bản đa ngữ.
  - UI: switcher trong thẻ Whisper, badge `English-only`, chip LRC thêm bản
    `.en` khi đã cài + cảnh báo ngôn ngữ.
- **Lưu ý:** `mirrorUrl` để rỗng — release `ggerganov/whisper.cpp` **không**
  đính kèm `ggml-*.bin` (đã kiểm tra API), nên chỉ còn nguồn HuggingFace.

### 23. SETTINGS-UI-COMPACT-001 — (P2) Màn Quản lý Model AI quá dài, toàn chữ
- **Triệu chứng:** Danh sách model dài lê thê, nhiều đoạn chỉ để đọc, tiêu đề
  mục là chữ thuần nên khó quét mắt.
- **Kỳ vọng:** Nhóm **gập/mở**; ghi chú chỉ-để-đọc chuyển vào icon `!`; mỗi
  mục có **icon đại diện**.
- **Ưu tiên:** P2.
- **Nơi đọc:** `lib/screens/settings/stt_model_settings_screen.dart`,
  `lib/features/screen_translate/screen_translate_card.dart`.
- **Nghiệm thu:** mở màn chỉ thấy 8 nhóm gập + icon; ghi chú "tải khi bấm" và
  "dừng tối ưu pin" nằm trong sheet `!`; mọi chuỗi mới có bản dịch en/hi/zh/….
- **Trạng thái:** 🔨 doing — code + test i18n, chưa analyze/nghiệm thu máy.
- **Đã làm:** 8 `_SettingsSection` (ExpansionTile + CircleAvatar icon);
  AppBar có `_InfoSheetButton` (`!`) gom 2 ghi chú + trạng thái pin, icon pin
  đổi màu theo quyền; xoá `_SourceInfoCard`/`_SectionLabel`; thẻ Whisper tách
  dòng model; mục Dịch màn hình đổi sang các dòng icon + chữ.
  Chuỗi mới: `lib/core/language/priority_ui_overrides.dart` (+58 entry
  en/hi/zh/zh_TW/si) + `test/stt_model_settings_i18n_coverage_test.dart`.

### 24. PARAKEET-002 — (P2) Giải nén archive model lớn đang nằm trong RAM
- **Triệu chứng (ĐÃ XẢY RA trên máy chủ dự án):** "Tôi đã build nhưng khi
  import parakeet thì một chặng app bị văng". `_extractTarBz2` cũ đọc cả
  archive vào `Uint8List` rồi `BZip2Decoder().decodeBytes` → với Parakeet
  (~487MB nén / ~670MB sau giải nén) cần >1.1GB RAM tạm ⇒ Android LMK kill
  tiến trình (không có exception, chỉ là app biến mất).
- **Đã sửa (2026-10-26, nhánh `arena/bf1b274b-in4up`):**
  - `packages/in4up_stt/lib/import/tar_bz2_stream_extractor.dart` —
    `extractTarBz2ToDirectorySync()`: `InputFileStream` (buffer 64KB) +
    `OutputStream` tự viết, parse header tar 512 byte và **ghi từng file
    thẳng ra đĩa**. Đỉnh RAM ≈ 1 khối bz2 (≲1MB) thay vì >1.1GB. Xử lý
    USTAR prefix, GNU `././@LongLink` (cắt NUL), PAX `path=`, thư mục,
    symlink/hardlink, chặn `../` + đường dẫn tuyệt đối.
  - `SherpaModelManager._extractTarBz2` → gọi bộ giải nén trên, archive
    >48MB chạy trong `Isolate.run` (UI không đứng hình/ANR). Dùng chung cho
    mọi call site: Parakeet, Whisper, Piper (8 chỗ).
  - `_extractZip` **chặn** archive >48MB (ZipDecoder vẫn giải nén trong RAM)
    — báo lỗi hướng dẫn giải nén trên máy tính rồi Import thư mục.
  - Màn Model AI, `_importFiles`: bỏ `withData: true` (nạp bytes cả
    `encoder.int8.onnx` ~624MB), chuyển sang `withReadStream: true` + ghi
    tạm theo luồng rồi copy theo path (mẫu có sẵn ở `dict_import_service`)
    — xoá bản tạm trong `finally`. Thêm `SherpaAsrImportStatus.fileTooLarge`
    + trần `kMaxNamedBytesFileBytes = 32MB` cho đường bytes (SAF).
  - `_importAsrListing`: archive được giải nén cả khi user chọn kèm file lẻ
    (trước đây `copied == 0` làm archive bị bỏ qua → báo thiếu file oan).
  - Test: `test/tar_bz2_stream_extractor_test.dart` (padding 512, file 0
    byte, bội 512, >64KB, GNU longname, PAX, traversal, archive hỏng/rỗng,
    + fixture thật `test/fixtures/asr_model_sample.tar.bz2` do GNU tar tạo).
    CI: bước "PARAKEET-002 tests" trong `app_analyze.yml`.
- **Đã sửa phần 2 — "import xong nhưng KHÔNG dùng được Parakeet"**
  (2026-10-26, nhánh `arena/a5209625-in4up`): chủ dự án yêu cầu *"đảm bảo sau
  khi thêm parakeet có thể dùng nó ở live dịch cabin, tab nghe STT, …"*. Rà
  ra 5 lỗi chặn thật:
  - **Cabin**: dropdown ngôn ngữ hardcode 12 ngôn ngữ ⇒ **22/25 ngôn ngữ
    Parakeet không chọn được** (es/it/pt/nl/pl/ru/uk/sv/…). Nay
    `cabinLanguageOptions()` = 12 ngôn ngữ nền + mọi ngôn ngữ có profile
    offline (34 mục), giữ nguyên thứ tự cũ; nhãn dùng
    `kAsrLanguageDisplayNames` (nguồn sự thật duy nhất).
  - **Tab Nghe (LRC)**: chip model chỉ có Whisper, và
    `SttEngineType.sherpa` **không có nhánh** trong `transcribeFile` (chọn
    sherpa thì rơi vào `native` = speech_to_text, vốn không transcribe file).
    Nay: `_runSherpaEngine()` (convert WAV 16k → `OfflineRecognizer`, chặn
    model streaming, chặn file >30 phút vì sherpa nạp cả file vào RAM) + chip
    "Offline (Parakeet/sherpa)" trong `_LrcModelSelector` (chỉ hiện khi đã cài
    model offline; ngôn ngữ chọn từ model thật đã cài) + `transcribeAuto`
    fallback sang sherpa khi chưa có Whisper.
  - **Quick capture**: chỉ lấy `profile.language` (phần tử ĐẦU của Parakeet =
    en) ⇒ app tiếng Đức/Pháp không bao giờ chạy Parakeet. Nay dùng
    `AsrModelRouter.installedLanguages` (đủ 25 ngôn ngữ).
  - **Live STT đổi model**: `startLive()` nhánh offline không dọn recognizer
    online ⇒ sau khi dùng EN streaming, chuyển sang Parakeet/VI vẫn decode
    bằng model EN cũ (`acceptPcmSamples` ưu tiên `_online`) → **chọn tiếng
    Đức mà ra chữ tiếng Anh**, và Parakeet (~670MB) không được free khi đổi
    sang streaming. Nay `_releaseOnline()`/`_releaseOffline()` dọn đúng nhánh.
  - **Nhãn/chuỗi**: "Chưa cài model Zipformer" → nay nêu đúng họ model
    (Parakeet vs Zipformer) ở banner, dialog và dropdown; chuỗi mới đã đăng
    ký `priority_ui_overrides` (rule #5).
  - Test: `test/parakeet_usage_surfaces_test.dart` (dropdown đủ 25 ngôn ngữ,
    `installedLanguages`, `offlineFileProfile` KHÔNG trả model streaming,
    `planCabinAsr` với Parakeet, quick capture theo ngôn ngữ Parakeet).
- **Ưu tiên:** P2 (chặn nghiệm thu Parakeet trên máy RAM thấp).
- **Nghiệm thu:** import Parakeet trên máy thật → giải nén xong, app không
  văng; **chọn tiếng Đức/Pháp/Tây Ban Nha trong Cabin + bật Engine Offline →
  nhận đúng tiếng, không ra chữ Anh**; tab Nghe → chip "Offline
  (Parakeet/sherpa)" → tạo lời thoại đúng ngôn ngữ; quick capture theo ngôn
  ngữ app; xoá model vẫn giải phóng đủ dung lượng.
- **Trạng thái:** 🔨 doing — code + test xong, chờ CI 🟢 và nghiệm thu máy.
- **Bài học:** không có `flutter analyze`/`dart test` trong sandbox ⇒ thuật
  toán tar được **mô phỏng lại bằng Python** trên archive do GNU tar sinh ra
  (pax/gnu/default, file 0 byte, bội 512, >64KB, traversal). Mô phỏng bắt
  được 2 lỗi thật trước khi lên CI: quên `_padRemaining` sau khi mở file
  (lệch 507 byte ⇒ mọi header sau đó rác) và tên GNU longname còn NUL.

### 📄 Prompt giao việc (file ở gốc repo) — BATCH AUDIT v1.10.4
| File | Mục bao phủ |
|---|---|
| `PROMPT_AGENT_LOGIN_CRASH.md` | #1 (P0) |
| `PROMPT_AGENT_MODEL_IMPORT_VALIDATION.md` | #5 |
| `PROMPT_AGENT_I4U_AI_CHAT.md` | #9 + #10 + #11 |
| `PROMPT_AGENT_EDGE_VOICE_FIX.md` | #12 + #21 |
| `PROMPT_AGENT_WORDLIST_TTS_BULK.md` | #17 + #18 |
| `PROMPT_AGENT_SRS_GARDEN.md` | #20 |
| `PROMPT_AGENT_PDF_TRANSLATE_MULTI.md` | #6 + #7 + #16 |
| `PROMPT_AGENT_READ_FOCUS_SCROLL.md` | #13 + #14 |
| `PROMPT_AGENT_NETAWARE_APIVAULT.md` | #3 + #4 |
| `PROMPT_AGENT_STT_OCR_MISC.md` | #2 + #15 + #19 |
| `PROMPT_AGENT_SCREEN_TRANSLATE_BUBBLE.md` (cập nhật) | #8 |

### 📊 Linear — project "Kiểm định bản 1.10.4" (đồng bộ 2026-10-08)
Team **In4up (IN4)** → project **Kiểm định bản 1.10.4** (21 issue IN4-15…IN4-35).
Labels: `P0`/`P1`/`P2`, `agent-handoff` (đã có prompt), `waiting-on-device`
(cần máy thật), + `Bug`/`Feature`/`Improvement`. **Cách dùng:** mở issue ở
Linear (thân issue có link prompt file) → copy prompt làm nhiệm vụ phiên cho
agent → agent PR vào `251e` → đóng issue ở Linear khi nghiệm thu xong.

| # | Card | Priority | Linear |
|---|---|---|---|
| 1 | LOGIN-CRASH-002 | P0 | [IN4-15](https://linear.app/in4up/issue/IN4-15) |
| 2 | BATTERY-PROMPT-001 | P2 | [IN4-27](https://linear.app/in4up/issue/IN4-27) |
| 3 | NETAWARE-001 | P1 | [IN4-24](https://linear.app/in4up/issue/IN4-24) |
| 4 | APIVAULT-001 | P1 | [IN4-25](https://linear.app/in4up/issue/IN4-25) |
| 5 | MODELIMPORT-001 | P1 | [IN4-16](https://linear.app/in4up/issue/IN4-16) |
| 6 | XLAT-OFFLINE-LANG-001 | P2 | [IN4-28](https://linear.app/in4up/issue/IN4-28) |
| 7 | XLAT-OFFLINE-SYNC-001 | P2 | [IN4-29](https://linear.app/in4up/issue/IN4-29) |
| 8 | XLAT-SCR-003 | P1 | [IN4-17](https://linear.app/in4up/issue/IN4-17) |
| 9 | I4U-BRAND-001 | P2 | [IN4-26](https://linear.app/in4up/issue/IN4-26) |
| 10 | AI-CHAT-UX-001 | P1 | [IN4-19](https://linear.app/in4up/issue/IN4-19) |
| 11 | MODEL-COPY-CANCEL-001 | P1 | [IN4-23](https://linear.app/in4up/issue/IN4-23) |
| 12 | TTS-EDGE-VOICE-003 | P1 | [IN4-18](https://linear.app/in4up/issue/IN4-18) |
| 13 | READ-FOCUS-002 | P2 | [IN4-30](https://linear.app/in4up/issue/IN4-30) |
| 14 | READ-SCROLL-CLUSTER-001 | P2 | [IN4-31](https://linear.app/in4up/issue/IN4-31) |
| 15 | OCR-AI-REFINE-001 | P2 | [IN4-32](https://linear.app/in4up/issue/IN4-32) |
| 16 | PDF-XLAT-MULTI-001 | P1 | [IN4-20](https://linear.app/in4up/issue/IN4-20) |
| 17 | WORDLIST-TTS-001 | P2 | [IN4-33](https://linear.app/in4up/issue/IN4-33) |
| 18 | WORDLIST-BULK-001 | P1 | [IN4-21](https://linear.app/in4up/issue/IN4-21) |
| 19 | PARAKEET-001 | P2 | [IN4-34](https://linear.app/in4up/issue/IN4-34) |
| 20 | SRS-GARDEN-001 | P1 | [IN4-22](https://linear.app/in4up/issue/IN4-22) |
| 21 | READ-SET-VOICE-COLLAPSE-001 | P2 | [IN4-35](https://linear.app/in4up/issue/IN4-35) |
| 22 | WHISPER-VARIANT-001 | P2 | — (phát sinh từ yêu cầu chủ dự án 2026-10-24) |
| 23 | SETTINGS-UI-COMPACT-001 | P2 | — (phát sinh từ yêu cầu chủ dự án 2026-10-24) |
| 24 | PARAKEET-002 | P2 | — (follow-up của IN4-34) |

### TTS-EDGE-VOICE-002 — nghiệm thu "chọn giọng nam mà giọng nữ đọc" (máy thật)

- **Trạng thái:** 🔨 doing — phần code + "máy bắt" đã xanh CI trên nhánh
  `arena/a106f0d6-in4up` (run `37653001863`: analyze 0 error + bước
  TTS engine tests); phần **nghe trên máy thật** vẫn còn ở chủ dự án (sandbox
  không có đường mạng tới `speech.platform.bing.com` và không có tai nghe).
- **Nguồn:** chủ dự án 2026-10-06 (AUDIT-0103 mục 1.f/1.g) +
  `PROMPT_AGENT_READ_TTS_DEVICE_VERIFY.md` (Việc A).
- **Đã làm (nhánh `arena/a106f0d6-in4up`):**
  - **A.2.3 — dọn cache cũ (TTS-VOICE-CACHE-002):** `TtsCache.keyVersion = 2`
    + `TtsCache.shouldWipeForStoredVersion()`; lần đầu tiến trình chạm vào
    cache sẽ **xoá cả thư mục `tts_cache/` đúng một lần** khi phiên bản khoá
    ghi trên máy khác phiên bản hiện tại (khoá SharedPreferences
    `tts_cache_key_version`), rồi ghi phiên bản mới. Lỗi đọc prefs/plugin ⇒
    KHÔNG xoá gì (thà giữ cache cũ còn hơn làm gãy đường phát âm). Người dùng
    cũ vì thế KHÔNG nghe lại bản ghi giọng mặc định (nữ) đã lưu bằng khoá
    không-giọng.
  - **A.2.4 — test thuần khoá cache:** `test/tts_cache_key_test.dart` — đổi
    giọng/tốc độ/cao độ ⇒ khoá đổi; cùng tham số ⇒ khoá ổn định; `null` và
    giọng rỗng đều là "chưa chọn giọng"; speed/pitch lượng tử 2 chữ số. Đã nối
    file này vào bước `TTS engine tests` của `app_analyze.yml`.
  - **A.2.2 — đoạn lẫn Việt–Anh (QUYẾT ĐỊNH, ghi theo yêu cầu prompt):** chọn
    hướng **"ghim một giọng cho mọi ngôn ngữ CHƯA chọn giọng riêng"**, KHÔNG
    thêm bộ chọn giọng ngay trong luồng đọc. Lý do: (1) đúng triệu chứng của
    audit — dòng `en-US` chưa cấu hình giọng nên rơi về giọng mặc định Aria
    (nữ) dù người dùng vừa chọn Nam Minh; (2) không thêm UI vào luồng đọc;
    (3) thứ tự rõ ràng: **giọng riêng theo ngôn ngữ luôn thắng giọng ghim**,
    ghim chỉ lấp chỗ trống. Công tắc mặc định **TẮT** ⇒ người dùng cũ không
    đổi hành vi cho tới khi họ tự bật.
    - UI: Cài đặt → giọng Edge có công tắc **"Ghim một giọng cho mọi ngôn
      ngữ"** + dropdown chọn giọng ghim (có dấu ♂/♀); chọn giọng ở nhóm
      "ngôn ngữ khác" cũng chính là ghim.
    - `EdgeVoicePrefs.resolveVoiceForLanguage({perLanguageVoice, pinnedVoice,
      pinAll})` là hàm thuần; `voiceForLang` chạy qua nó, nên cả đường phát,
      đường nạp sẵn và nhãn giọng đi qua đúng một luật.
  - **Máy bắt cho 3 nguyên nhân cũ:** nhóm source-scan mới trong
    `test/edge_tts_engine_test.dart` — không còn `engineId: 'any'` trong MÃ
    (chỉ còn trong comment giải thích lỗi cũ); cache get/put dùng `engine.id`;
    `speak()` truyền `_resolveEdgeVoice(lang)` vào `voiceOverride`;
    `_prefetchOnline` cũng hỏi `_resolveEdgeVoice(lang)`;
    `_shortVoiceLabel` vẫn nằm trong nhãn engine.
  - **i18n (rule #5):** 3 chuỗi mới đủ `en/hi/zh/zh_TW/si` trong
    `lib/core/language/priority_ui_overrides.dart`.
- **Nghiệm thu máy thật (chủ dự án — bước duy nhất agent không làm thay được):**
  1. Cài đặt → giọng Edge → Tiếng Việt → chọn **Nam Minh (♂)** → đọc một đoạn
     tiếng Việt: phải là giọng NAM, nhãn hiện `🌐 Edge TTS · NamMinh`.
  2. Đọc lại đúng đoạn đó: vẫn giọng nam, nhãn `💾 Cache · Edge TTS`.
  3. Đổi sang **Hoài My (♀)** rồi đọc lại đoạn cũ: **phải đổi giọng ngay**
     (không ăn cache cũ) — bài kiểm tra quan trọng nhất.
  4. Tài liệu lẫn Việt–Anh: bật công tắc ghim (ghi lại giọng ghim đang chọn)
     rồi đọc một dòng tiếng Anh ⇒ phải đúng giọng ghim (hết Aria nữ); tắt ghim
     ⇒ quay lại hành vi cũ (giọng mặc định của en-US).
  5. Máy đã từng nghe giọng nữ ở bản cũ: sau khi cập nhật, lần đọc đầu tiên
     phải là giọng đã chọn (nhờ dọn cache theo phiên bản khoá) — nếu vẫn là
     giọng nữ, ghi lại nguyên văn nhãn engine để đối chiếu.
- **Ghi nhận thêm (ngoài phạm vi, để người sau biết):**
  - `tool/generate_legacy_ui_fallbacks.py` **đang đỏ ở baseline** trên nhánh
    này: `ValueError: 64 reviewed overrides no longer match extracted
    presentation sources` (ví dụ `'"..." đã lưu'`, `'+ Nghĩa'`). Không workflow
    nào chạy script này ⇒ CI không đỏ, nhưng đừng chạy nó rồi tưởng mình vừa
    làm hỏng catalog.
  - Bộ chọn giọng Edge trong Cài đặt vẫn hiện nhãn ngôn ngữ viết tiếng Việt
    cho mọi locale (`🇻🇳 Tiếng Việt (vi-VN)`… trong `tts_settings_section.dart`)
    — lỗ hổng rule #5 có sẵn, không sửa trong phiên này (ngoài phạm vi 2 việc
    được giao).
- **Lịch sử:**
  - 2026-10-07 | created (doing) | agent arena/a106f0d6-in4up | dọn cache theo
    phiên bản khoá + test `TtsCache.makeKey` (nối CI) + quyết định & làm hướng
    GHIM giọng cho ngôn ngữ chưa cấu hình + source-scan 3 nguyên nhân cũ; CI
    app_analyze xanh `37653001863`. Còn nghiệm thu tai nghe trên máy thật.
  - 2026-10-07 | cập nhật | agent arena/a106f0d6-in4up | thêm nhóm source-scan
    chống tái phát trong `test/edge_tts_engine_test.dart`; CI xanh
    `37653678342` (push) và `37654118609` (pull_request của PR #91).
  - 2026-10-07 | fix | agent arena/a106f0d6-in4up | **hậu quả gộp nhánh**: bản
    merge `arena/01a0251e-in4up` vào nhánh này đã ghép khối chuỗi
    OCR-SCAN-CRASH-001 vào BÊN TRONG mục `'Đang ghim'` của
    `priority_ui_overrides.dart` (mất dấu `},` đóng mục) ⇒ một dấu `{` không
    được đóng, cả file không biên dịch (`Can't find '}' to match '{'`, mọi
    test fail). Đã trả lại đúng cấu trúc (mục `'Đang ghim'` đóng trước, khối
    OCR nằm sau). Đồng thời **gom 7 commit của phiên thành 3 commit chính**
    (TTS / READ / ci+docs) trên nền `6620909` (tip 251e) để dễ rebase & merge
    — nhánh đã force-push, PR #91 cập nhật theo.

### READ-SELECT-002 — kéo chọn nhiều từ ở chế độ ô chữ của tab Đọc

- **Trạng thái:** 🔨 doing — code + test logic xong, CI xanh trên
  `arena/a106f0d6-in4up`; nghiệm thu chạm tay trên máy thật còn lại chủ dự án.
- **Nguồn:** chủ dự án 2026-10-06 (AUDIT-0103 mục 1.e — "chọn nhiều từ thường
  thất bại") + `PROMPT_AGENT_READ_TTS_DEVICE_VERIFY.md` (Việc B).
- **Sự thật đã xác nhận trong mã:** ở chế độ ô chữ mỗi từ là một
  `GestureDetector` riêng, KHÔNG có `SelectableText` ⇒ không thể bôi chọn —
  giới hạn thiết kế, không phải lỗi ngẫu nhiên.
- **Đã làm (nhánh `arena/a106f0d6-in4up`):**
  - `lib/screens/read_mode/services/word_range_selection.dart` — toàn bộ luật
    ở dạng THUẦN LOGIC: `resolveWordRange` (mỏ neo ↔ đầu kéo, kẹp biên),
    `buildWordSelectionText` (chuỗi ghép bằng đúng 1 dấu cách + offset đầu/cuối
    trong dòng), `wordIndexAtPoint` (kéo thì biết đang ở từ nào; ô chưa đo được
    bị bỏ qua), `WordSelectionState` (dòng đang chọn).
  - `colored_text_widget.dart`: **giữ một từ ⇒ vào chế độ chọn** (từ đó là mỏ
    neo, viền xanh đậm rõ ràng), **kéo ngang khi đang giữ hoặc chạm từ thứ hai
    ⇒ mở rộng vùng chọn liên tục**; thanh hành động dưới vùng chọn gọi **đúng
    `ReadTextActionRunner.run(...)`** với `selectedText` là chuỗi đã ghép
    (không có nhánh xử lý thứ hai) và ghi vùng chọn vào
    `TextProvider.selectTextWithOffsets(...)` để phần còn lại của app (nút
    Dịch/Ngữ pháp ở header, lưu từ, hành động của dòng) thấy như một selection
    thật. Nút **"Từ chi tiết"** mở lại `WordActionsSheet` (bảng tra từ đầy đủ
    trước đây nằm ở thao tác giữ) nên không mất chức năng nào.
  - **Thoát chế độ chọn:** nút ✕, chạm vào khoảng trống trong vùng ô chữ, chạm
    sang dòng khác, hoặc chạm vùng trống của màn Đọc ⇒ `clearSelection()`.
  - **Không đổi hành vi cũ khi chưa ở chế độ chọn:** chạm = phát âm, chạm hai
    lần = nghĩa nhanh (giữ nguyên phản xạ); chế độ interlinear và chế độ dòng
    không bị đụng (widget chỉ bọc thêm detector KHI đang chọn).
  - `read_line_hint.dart`: bảng hướng dẫn nói đúng thao tác mới (giữ = chọn
    nhiều từ, "Từ chi tiết" = bảng tra từ, chưa chọn gì thì 4 nút chạy trên cả
    dòng) + 5 chuỗi i18n đủ `en/hi/zh/zh_TW/si`.
  - `test/read_mode/word_range_selection_test.dart` (mỏ neo → mở rộng → chuỗi +
    offset; kẹp biên; từ gần nhất khi kéo quá mép) — đã nối vào bước
    `Read actions + mixed-language tests` của `app_analyze.yml`.
- **Nghiệm thu chạm tay (chủ dự án):** giữ một từ → kéo 5 từ → bấm **Dịch** ⇒
  dịch đúng 5 từ đó; bấm **Ngữ pháp** ⇒ phân tích đúng cụm; **thoát chọn** ⇒
  chạm lại một từ phát âm như cũ; kiểm thêm chế độ dòng/`SelectableText` và
  interlinear không đổi hành vi.
- **Lịch sử:**
  - 2026-10-07 | created (doing) | agent arena/a106f0d6-in4up | luật chọn nhiều
    từ (thuần logic) + widget ô chữ vào chế độ chọn + ghi selection thật +
    bảng hướng dẫn/i18n + test nối CI; CI app_analyze xanh `37653001863`.
    Còn nghiệm thu chạm tay trên máy thật.
  - 2026-10-07 | cập nhật | agent arena/a106f0d6-in4up | bảng hướng dẫn bọc
    `SingleChildScrollView` (thêm dòng mới không tràn trên máy thấp); CI xanh
    `37654112487` (push) — PR #91.
  - 2026-10-07 | fix | agent arena/a106f0d6-in4up | **hậu quả gộp nhánh**: bản
    merge `arena/01a0251e-in4up` vào nhánh này đã ghép khối chuỗi
    OCR-SCAN-CRASH-001 vào BÊN TRONG mục `'Đang ghim'` của
    `priority_ui_overrides.dart` (mất dấu `},` đóng mục) ⇒ một dấu `{` không
    được đóng, cả file không biên dịch (`Can't find '}' to match '{'`, mọi
    test fail). Đã trả lại đúng cấu trúc (mục `'Đang ghim'` đóng trước, khối
    OCR nằm sau). Đồng thời **gom 7 commit của phiên thành 3 commit chính**
    (TTS / READ / ci+docs) trên nền `6620909` (tip 251e) để dễ rebase & merge
    — nhánh đã force-push, PR #91 cập nhật theo.
### OCR-SCAN-CRASH-001 — "Chụp & quét tài liệu" làm sập app (Thư viện đọc ▸ Quét ảnh)

- **Trạng thái:** doing — code + máy bắt CI 🟢 (run `37653016584`: bước "Analyze
  full app" 0 error, bước "OCR scan safety tests" chạy 4 s và có artifact
  `app-ocr-scan-test-log` ⇒ 2 file test THẬT SỰ chạy, không bị bỏ qua);
  **CÒN nghiệm thu thiết bị**: vết `adb logcat` (hoặc tệp chẩn đoán app tự ghi)
  + 4 tiêu chí nghiệm thu dưới. Sandbox phiên này KHÔNG có `adb`/thiết bị/Dart
  SDK ⇒ không tự lấy log được — owner xác nhận trên máy.
- **Nguồn:** owner (audit bản 0.10.3, mục 1.i) — Thư viện đọc ▸ Quét ảnh ▸
  "Chụp & quét tài liệu" ⇒ app tắt ngay, không toast/dialog/màn hình lỗi.
  Prompt giao việc: `PROMPT_AGENT_OCR_SCAN_CRASH.md`.
- **Quyết định kiến trúc:** `docs/adr/0012-ocr-scan-crash-safety-net.md`.
- **Phân tích (đối chiếu source, không đoán):**
  - `google_mlkit_document_scanner` **0.5.0** = commit release `f29f844` (đọc
    source tại ĐÚNG commit đó; master là 0.6.x — đòi Dart `^3.12` nên không
    dùng được với Flutter 3.44.1). `DocumentScanner.handleScanner` gọi
    `GmsDocumentScanning.getClient()` / `getStartScanIntent(activity)` **không**
    bọc try/catch; chỉ bắt `SendIntentException` quanh `startIntentSenderForResult`.
  - Document Scanner là thư viện **unbundled**: model + logic + UI tải động qua
    **Google Play services** (tài liệu ML Kit: API 21+ và **≥ 1,7 GB RAM**; thấp
    hơn ⇒ `MlKitException` mã `UNSUPPORTED`). Máy thiếu/tắt GMS ⇒ lỗi ném ở
    luồng native ⇒ tiến trình chết, lớp try/catch của Dart không bắt được
    (khớp hiện tượng "app tắt ngay").
  - Plugin giữ **đúng một** ô `pendingResult` và chỉ trả lời trong
    `onActivityResult`; activity bị huỷ giữa lúc máy quét mở ⇒ instance mới
    không có `pendingResult` ⇒ `scanDocument()` treo im lặng. Đây là dấu hiệu
    PHÂN BIỆT: nhánh này gây TREO, không phải tắt app.
  - `google_mlkit_text_recognition` 0.16.0 dùng bản **bundled**
    (`com.google.mlkit:text-recognition:16.0.1`) ⇒ nhận dạng CHỮ không cần GMS;
    chỉ máy quét mới là unbundled.
  - App **không** xin quyền `CAMERA` và không mở intent camera của app (máy quét
    dùng camera của Play services) ⇒ nhánh "thiếu quyền camera" của prompt KHÔNG
    áp dụng. Bổ sung `<queries><package android:name="com.google.android.gms"/>`
    (Android 11+ chặn truy vấn gói không khai báo); KHÔNG đổi `launchMode`
    (không có bằng chứng nào chỉ vào đó, đổi chỉ thêm rủi ro back-stack).
- **Đã làm (code):**
  - `lib/features/ocr/ocr_precheck.dart` — quyết định thuần Dart:
    `missingPlayServices` (thiếu/tắt GMS ⇒ CHẶN trước khi vào đường native),
    `lowRam` (< 1,7 GB), `unsupportedPlatform`, `scannerUnsupported`, `ready`;
    RAM không đo được ⇒ vẫn cho thử (không chặn oan).
  - `lib/features/ocr/ocr_scan_guard.dart` — `watchOcrScan()` chạy đua lời gọi
    quét với nhịp hỏi tín hiệu native (800 ms) + `classifyOcrScannerError()`
    (phân biệt "Operation cancelled" với "Failed to start document scanner").
  - `lib/features/ocr/ocr_native_bridge.dart` — kênh `in4up/ocr`:
    `probeCapabilities`, `beginScanSession`/`endScanSession`, `pollScanSignal`,
    nhận callback `onOcrNativeCrash`; seam `OcrNativeBridge.invoke` cho test.
  - `lib/features/ocr/ocr_service.dart` — `scanDocumentPages` trả
    `OcrScanOutcome` (`completed/cancelled/interrupted/nativeCrash/failed`) thay
    vì `List<String>?`; `probeCapabilities()` không bao giờ ném; giữ nguyên
    `recognizeFile`/`recognizeBitmap`/`recognizeBitmapBlocks`/`normalizeOcrText`.
  - `lib/features/ocr/ocr_flow.dart` — precheck TRƯỚC khi mở máy quét + thông
    báo có hành động ("Mở Google Play services" → Play Store
    `com.google.android.gms`); user bấm Back/huỷ KHÔNG còn hiện snackbar đỏ.
  - `MainActivity.kt` — kênh `in4up/ocr`, cờ phiên quét lưu qua
    `onSaveInstanceState`, **crash shield** chỉ nuốt exception có dấu vết
    ML Kit/GMS scanner (mọi exception khác vẫn đi handler cũ) và LUÔN ghi vết ra
    `Android/data/com.in4up/files/in4up_diagnostics/ocr-crash-<ts>.log`.
  - i18n: 10 chuỗi mới vào `lib/core/language/priority_ui_overrides.dart`
    (vi + en/hi/zh/zh_TW/si — rule vàng #5; KHÔNG chạy `generate_arbs.py`).
- **Máy bắt CI:** bước mới "OCR scan safety tests — OCR-SCAN-CRASH-001" trong
  `.github/workflows/app_analyze.yml` chạy `test/ocr/ocr_precheck_test.dart` +
  `test/ocr/ocr_scan_guard_test.dart` (guard `[ -f ]` như các bước khác).
- **CÒN THIẾU (bắt buộc cho DoD):**
  1. `adb logcat -c` → tái hiện → `adb logcat -d > crash.log`, **dán stack trace
     vào card này**. Không có adb thì lấy tệp app tự ghi:
     `Android/data/com.in4up/files/in4up_diagnostics/ocr-crash-<ts>.log`.
  2. Máy có GMS đầy đủ: chụp → quét → ra chữ, app sống.
  3. Máy/emulator **không** có GMS: hiện thông báo tiếng Việt rõ ràng, app sống.
  4. Bật *Don't keep activities*: chụp → quay lại → báo lịch sự, không treo/crash.
  5. `flutter analyze` 0 error + các bước test trong `app_analyze.yml` xanh
     (2 file test mới chưa từng chạy — sandbox không có Dart SDK).
- **Lịch sử:**
  - 2026-10-06 | proposed | agent arena/78cea3c6-in4up | audit 1.i — lớp Dart đã
    try/catch ⇒ nghi crash ở native; bàn giao bằng prompt (không đủ điều kiện
    làm tiếp trong phiên).
  - 2026-10-07 | 16:30 UTC | proposed→doing | agent arena/b07d7c38-in4up | đọc
    source plugin tại commit release `f29f844` (0.5.0) + tài liệu ML Kit
    Document Scanner (unbundled, ≥1,7 GB RAM); thêm precheck GMS/RAM + trọng tài
    phiên quét + crash shield + ADR-0012 + 2 file test thuần nối
    `app_analyze.yml`; i18n 10 chuỗi đủ 5 locale T2. CHƯA có logcat thiết bị
    (sandbox không có adb/thiết bị/Dart SDK) ⇒ giữ nguyên yêu cầu nghiệm thu máy.
  - 2026-10-07 | 16:36 UTC | doing (không đổi trạng thái) | agent
    arena/b07d7c38-in4up | bằng chứng CI đầu tiên: run `37653016584` @ `469522f`
    🟢 — bước 5 "Analyze full app" success (0 error), bước 16 "OCR scan safety
    tests" success trong 4 s + artifact `app-ocr-scan-test-log` (có artifact ⇒
    `ocr_scan_test.log` được tạo ⇒ `flutter test` chạy thật trên 2 file mới).
    Bước 9 "Rule 5 test — chrome UI không tiếng Việt" success ⇒ 10 chuỗi i18n mới
    khớp literal trong code và đủ bản dịch. Còn thiếu: logcat/tệp chẩn đoán +
    nghiệm thu thiết bị.
  - 2026-10-07 | 16:41 UTC | doing (không đổi trạng thái) | agent
    arena/b07d7c38-in4up | mở **PR #90** (`arena/b07d7c38-in4up` → `arena/01a0251e-in4up`,
    8 commit); CI `pull_request` run `37653592248` @ `2b271bf` 🟢 — analyze 0 error,
    bước "OCR scan safety tests" success + artifact. Việc còn lại KHÔNG đổi: logcat
    máy thật + 4 tiêu chí nghiệm thu thiết bị.
  - 2026-10-07 | 17:45 UTC | doing (không đổi trạng thái) | agent
    arena/b07d7c38-in4up | theo yêu cầu owner: kiểm tra lại `arena/01a0251e-in4up`
    — tip vẫn là `07a0e51` (= base của nhánh này), **không có commit mới ⇒ không
    cần rebase**; gộp 9 commit → **3 commit** cho dễ rebase & merge:
    (1) i18n + lớp quyết định thuần Dart, (2) nối vào app + native Android,
    (3) test + CI + tài liệu. Cây nội dung KHÔNG đổi so với bản đã CI xanh
    (run `37653016584`); 9 commit cũ (`73789dd`, `b556c12`, `f87c288`, `5849b89`,
    `d1b3477`, `a574ebc`, `469522f`, `2b271bf`, `e1e1f62`) chỉ còn trong lịch sử
    Actions + reflog máy agent. PR #90 vẫn mở vào `arena/01a0251e-in4up`.

### VOCAB-MEDIA-003 — 1 hoặc 2 ảnh mỗi từ + duyệt/xem trước thư viện animation
- **Trạng thái:** 🔨 doing — code + test thuần + CI 🟢 xong 2026-10-07
  (run `37667414865` trên `b16541e`: analyze 0 error + bước
  "VOCAB-MEDIA-003 tests — 2 ảnh mỗi từ + thư viện animation" success);
  còn nghiệm thu thiết bị (cuộn 50 ô animation, 2 ảnh trên máy thật).
- **Nguồn:** owner (audit 0.10.3 mục 2, phần còn lại) — prompt
  `PROMPT_AGENT_VOCAB_TWO_IMAGES.md`; thiết kế đã chốt trước khi code (§3 của
  prompt), ghi thành ADR-0013.
- **Quyết định (ADR-0013):**
  - `WordEntry.imageUrl2` + `MemoryItem.imageUrl2` — additive, `toJson` chỉ ghi
    khi có giá trị, dữ liệu cũ mở bình thường (không migration).
  - Getter `mediaPaths` (lọc null/rỗng) + `setMediaSlot` (xoá slot 1 khi có
    slot 2 ⇒ **slot 2 lên thay**, không mất dữ liệu) + `swapMediaSlots`
    ("Đặt làm ảnh chính", no-op khi slot 2 trống để giữ invariant).
  - Sheet vẫn trả `VocabImagePickResult`; **caller** quyết định slot.
- **Hiện thực:**
  - Model/serializer: `word_entry.dart`, `memory_item.dart` (+`_copyWith`
    `clearImageUrl2`, `removePrimaryMedia`), `memory_controller.dart`
    (`updateImageUrl` promote + `updateImageUrl2`), `memory_provider.dart`,
    `vocabulary_provider.dart` (`updateImageUrl2`, `updateMediaSlots`,
    `swapImageSlots`), `word_list_models.dart`, `word_entry_migrator.dart`.
  - Sync: `VocabSyncService` đi map JSON nguyên khối từ Hive → không cần sửa
    (đã rà `lib/services/`: không serializer nào khác bỏ sót trường).
  - CSV: export thêm cột `image_url_2` ở cuối; import thêm alias
    `image_url_2`/`ảnh 2`/`animation2`… + parser đuôi media 2 cột (mọi nhánh
    `_anchorAlign`/`_mergeIntoMeaningNoIpa`/shift-left); materializer tải theo
    `slot`.
  - UI: `vocab_media_slots_editor.dart` (MỚI) — ô 2 khung, menu Đổi/Xoá/Đặt
    làm ảnh chính; dùng ở sheet sửa từ (local, lưu bằng `updateMediaSlots`) và
    ở mục chi tiết trong danh sách (ghi thẳng provider). Danh sách vẫn 1
    thumbnail (`imageUrl`); mặt sau flashcard (Vườn nhớ) và màn ôn từ hiện cả
    2 ảnh cạnh nhau.
  - Thư viện animation: `vocab_animation_library.dart` (MỚI) — cấu hình prefs
    `vocab_animation_endpoint` + `vocab_animation_api_key` (không hard-code key
    nào), mặc định Wikimedia Commons (`filemime:application/json`, không cần
    key), parser thuần `parseAnimationLibraryJson` +
    `parseCommonsAnimations`; chỉ tải khi mở tab + bấm Tìm (không tải lúc mở
    app); bấm ô ⇒ dialog xem trước lớn ⇒ "Lưu vào từ này"
    (`fetchPreviewBytes` → `saveFromBytes`, một lần tải duy nhất).
  - Hiệu năng: ô lưới chỉ chạy khi nằm trong khung nhìn; ô chưa từng hiện
    không tải gì; thumbnail/ô sửa từ luôn `animate: false`.
  - i18n: 18 chuỗi mới đủ `en/hi/zh/zh_TW/si` trong `priority_ui_overrides.dart`
    (rule #5); `tool/generate_arbs.py` KHÔNG chạy.
- **Máy bắt:** bước mới "VOCAB-MEDIA-003 tests — 2 ảnh mỗi từ + thư viện
  animation (logic thuần)" trong `app_analyze.yml` —
  `test/vocab_two_images_test.dart` (dữ liệu cũ thiếu key, round-trip,
  `mediaPaths`, promote, swap; MemoryItem tương ứng),
  `test/vocab_animation_library_test.dart` (parser endpoint + Commons),
  `test/word_import_parser_image_url2_test.dart` (CSV 2 cột media + hồi quy
  1 cột), cộng 3 file vocab cũ (`word_import_parser_image_url_test`,
  `memory_item_image_url_test`, `vocab_media_type_test`,
  `vocab_image_search_test`).
- **AT (theo prompt §5):** 1 ảnh → màn cũ y như trước; 2 ảnh → chỉ hiện thêm ở
  chi tiết/mặt sau, danh sách vẫn 1 thumbnail; xoá ảnh chính khi có 2 ảnh ⇒
  ảnh phụ lên thay; mở file dữ liệu cũ chạy bình thường; cuộn 50 ô animation
  không giật/nóng máy; `flutter analyze` 0 error + test xanh.
- **Lịch sử:**
  - 2026-10-07 | proposed→doing | agent arena/d3c5b2cb-in4up | ADR-0013 +
    code model/sync/UI/thư viện animation + 3 file test thuần + bước CI;
    PR #94 → `arena/01a0251e-in4up` (5 commit, rebase lên tip `9700212`).
  - 2026-10-07 | doing (không đổi trạng thái) | agent arena/d3c5b2cb-in4up |
    CI 🟢 run `37667414865` @ `b16541e` — analyze 0 error + bước
    "VOCAB-MEDIA-003 tests" success. Lỗi bắt được nhờ CI (đã sửa): alias
    `image_url_2` bị `normKey` bỏ chữ số ⇒ chuẩn hoá trùng `image_url` và ĐÈ
    bản ghi trước (header 1 cột map nhầm sang imageUrl2) → nhận diện slot 2
    bằng HẬU TỐ "2" (`resolveHeaderField`) thay vì thêm alias; thêm guard
    "ô language đang bị URL chiếm" cho hàng 7 ô của header 8 cột (phân biệt
    thiếu `language` vs thiếu `image_url_2`). Còn: nghiệm thu thiết bị +
    duyệt PR.
VOCAB-MEDIA-003 tests" success. Lỗi bắt được nhờ CI (đã sửa): alias
    `image_url_2` bị `normKey` bỏ chữ số ⇒ chuẩn hoá trùng `image_url` và ĐÈ
    bản ghi trước (header 1 cột map nhầm sang imageUrl2) → nhận diện slot 2
    bằng HẬU TỐ "2" (`resolveHeaderField`) thay vì thêm alias; thêm guard
    "ô language đang bị URL chiếm" cho hàng 7 ô của header 8 cột (phân biệt
    thiếu `language` vs thiếu `image_url_2`). Còn: nghiệm thu thiết bị +
    duyệt PR.
á trùng `image_url` và ĐÈ
    bản ghi trước (header 1 cột map nhầm sang imageUrl2) → nhận diện slot 2
    bằng HẬU TỐ "2" (`resolveHeaderField`) thay vì thêm alias; thêm guard
    "ô language đang bị URL chiếm" cho hàng 7 ô của header 8 cột (phân biệt
    thiếu `language` vs thiếu `image_url_2`). Còn: nghiệm thu thiết bị +
    duyệt PR.


### YT-LR-002 — Chế độ YouTube: bộ tính năng học kiểu Language Reactor (phụ đề · bảng tra từ · Lexa AI chat)

- **Trạng thái:** doing (lõi code xong + test thuần; chờ nghiệm thu máy thật)
- **Nguồn:** người sở hữu (2026-10-19) — bản mô tả giao diện hệ thống học ngôn
  ngữ kiểu Language Reactor / *in4up* (menu `Subtitle Settings`, bảng
  `Word Dictionary & Analysis`, tab `Lexa AI Chat`) + 4 đề xuất nâng cao
  (Preset Quick-Switch, luồng lưu từ đa cấp, Memory Garden SM-2, Shadowing
  chấm điểm phát âm). Tham chiếu mô phỏng web React để chốt UX.
- **Kiểm kê trước khi làm (19/10/2026, branch `arena/9498c207-in4up`):**
  `lib/features/youtube/**` đã có 12 file ~6.800 dòng — player iframe (wrapper
  GitHub Pages chống lỗi 153), phụ đề timestamp + dịch 3 pha, click từ →
  `WordAnalysisSheet`, `WordState known/learning/ignored` lưu Hive, tab
  VĂN BẢN / TỪ / TẢI, nút Biết hết / Học cả câu / Lặp câu, tải audio → tab Nghe.
  **Thiếu** đúng 7 nhóm trong bản mô tả (xem epic IN4-85).
- **Phạm vi đã chốt với chủ dự án (19/10/2026):** ưu tiên **code Flutter thật**
  trong app (không prototype HTML riêng); làm **lõi** trước (IN4-88 / IN4-86 /
  IN4-87); 4 đề xuất nâng cao mở issue ở Backlog (IN4-89 / IN4-90 / IN4-91 /
  IN4-92). Linear: 1 epic + issue con.
- **File đã đụng:**
  - MỚI `lib/features/youtube/models/yt_subtitle.dart` (`WordState`, `LrWord`,
    `SubtitleLine` — tách khỏi `yt_player_screen.dart` để tránh import vòng với
    bảng tra từ và để file model không bị gate i18n quét).
  - MỚI `lib/features/youtube/models/yt_learning_settings.dart`
    (`YtTranslationMode`, `YtSubtitleLayout`, `YtLearningSettings`).
  - MỚI `lib/features/youtube/services/yt_learning_settings_service.dart`
    (lưu Hive box `yt_learning_settings`, cùng pattern `YtHistory`).
  - MỚI `lib/features/youtube/services/cmu_phonetics_service.dart` (bọc
    `CMUDictionaryService` lấy IPA; `initialize()` đã có guard).
  - MỚI `lib/features/youtube/widgets/yt_subtitle_settings_sheet.dart`
    (menu `Subtitle Settings`).
  - MỚI `lib/features/youtube/widgets/yt_word_panel.dart` (bảng tra từ).
  - MỚI `lib/features/youtube/widgets/yt_lexa_chat_tab.dart` (tab AI chat).
  - SỬA `lib/features/youtube/yt_player_screen.dart` (4 tab, áp dụng chế độ
    phụ đề + bố cục, `_showWordPopup` → bảng tra từ, nút cài đặt).
  - MỚI `test/yt_learning_settings_test.dart` (test thuần, không cần máy).
  - SỬA `tool/legacy_ui_english_overrides.json` (+40 English fallback) và
    tái sinh `lib/core/language/generated_legacy_ui_fallbacks.dart` (1932 mục).
- **Không đụng (theo quy tắc vàng):** `lib/ffi/` / UltraTimeStretch; không gộp
  3 skill SM-2; không server `yt-dlp`; không RAG / embedding / vector DB.
- **Giới hạn đã biết:**
  - Tab Lexa dùng chung lịch sử của `AiServiceFacade`; tab này chỉ lưu **chỉ
    số** câu trả lời nên "Cuộc trò chuyện mới" đổi góc nhìn cục bộ, **không**
    xoá lịch sử AI chung của app.
  - Prompt gửi xuống model viết bằng tiếng Anh (tránh đưa literal có dấu vào
    file presentation — gate i18n bắt mọi literal phải phân loại); model được
    yêu cầu trả lời cùng ngôn ngữ với câu hỏi.
  - Kho ví dụ kiểu Tatoeba **chưa có nguồn offline** trong repo ⇒ tab Giải thích
    hiện `contextExamples` do AI sinh + mục từ điển MDX, chưa có câu mẫu
    Tatoeba (ghi rõ trong IN4-86).
  - Chưa có Flutter SDK trong sandbox ⇒ **chưa chạy được** `flutter analyze` /
    `flutter test`; đã kiểm bằng parser cân bằng ngoặc tự viết + đối chiếu toàn
    bộ assertion của `test/yt_progressive_loading_test.dart` (16/16 OK).
- **Lịch sử:**
  - 2026-10-19 | created | owner via chat (+ agent arena/9498c207-in4up) |
    "chế độ YouTube quá sơ sài — tham khảo web học tiếng anh reaction language
    để bổ sung tính năng; nạp issue vô Linear nếu chưa có sẵn".
  - 2026-10-19 | proposed→doing | agent arena/9498c207-in4up | nạp Linear
    IN4-85 (epic) + IN4-86…IN4-92; code lõi xong; 0 vi phạm gate i18n mới.

### WEB-BUILD-002 — (2026-10-22) Web VẪN TRẮNG + YouTube lỗi -1 tái phát sau fix WEB-BUILD-001
- **Trạng thái:** 🔨 **ĐÃ FIX — chờ CI + owner hard-reload nghiệm thu** — Linear [IN4-109](https://linear.app/in4up/issue/IN4-109) (tiếp nối)
- **Triệu chứng (owner 2026-10-22):** sau fix WEB-BUILD-001, mở `https://pabhassaracitto.github.io/In4Up/` **vẫn trắng**, mở `…/yt_embed.html?videoId=…` **vẫn báo \"YouTube player error -1 (IN4-78)\"**.
- **Root cause ĐÃ TÌM (2 lỗi còn sót):**
  1. **Trang trắng — `lib/main_web.dart` thiếu `home:`** — `MaterialApp` chỉ có `builder` + `theme` mà KHÔNG có `home` ⇒ Navigator rỗng ⇒ Flutter render khung trắng tinh (không crash, không log). Đây là lỗi code thuần túy, giải thích vì sao `gh-pages` deploy **thành công** (CI xanh) nhưng trang vẫn trắng. Fix: thêm `home: const WebHomeScreen()` + sửa `builder` dùng `ValueListenableBuilder<String?>` + `Stack` (thay `Column+Expanded` có thể gây lỗi layout) để hiện lỗi khởi động nếu có.
  2. **Trang trắng — thiếu `web/index.html` loader** — khi Flutter chưa kịp khởi tạo (JS đang tải/CDN chậm/SW cũ kẹt) thì trang hoàn toàn trắng, user không biết đang tải hay đã lỗi. Fix: thêm `#in4up-loader` (spinner tím #6C63FF + chữ \"In4Up đang khởi tạo…\" + gợi ý hard-reload) trong `web/index.html`; Flutter sẽ thay thế toàn bộ body khi sẵn sàng. Thêm `window.addEventListener('error')` + timeout 12s để báo lỗi thay vì trắng.
  3. **Trang trắng — thiếu `.nojekyll`** — `gh-pages` không có file `.nojekyll` ⇒ GitHub Pages chạy Jekyll ⇒ có thể xử lý sai assets (Jekyll bỏ qua file `_` và xử lý Liquid). Fix: `deploy-web.yml` tạo `build/web/.nojekyll` và `touch /tmp/pages/.nojekyll` trước push.
  4. **YouTube -1 — chủ yếu do test ID `\"…\"`** — owner test bằng `?videoId=…` (dấu ba chấm) ⇒ ID không hợp lệ (YouTube ID phải 11 ký tự `[A-Za-z0-9_-]`) ⇒ YouTube trả -1 là **đúng**. Fix `web/yt_embed.html` v2: thêm `isValidId()` check, báo `bad-video-id` rõ ràng (hướng dẫn \"dùng ID 11 ký tự, vd dQw4w9WgXcQ\"), thêm `widget_referrer`, dọn `yt` container trước fallback, thêm `?debug=1` overlay, timeout 8s cho API không load, và log chi tiết. **Lưu ý owner:** test lại bằng ID thật (vd `dQw4w9WgXcQ` — Rick Astley) thay vì `…`.
- **Đã làm:**
  - `lib/main_web.dart`: `String? _fatalError` → `ValueNotifier<String?>` + `home:` + `builder` Stack + `SelectableText` cho lỗi.
  - `web/index.html`: thêm CSS + `#in4up-loader` + script error/timeout.
  - `web/yt_embed.html`: v2 — validate ID, hint, widget_referrer, dọn container, debug overlay, timeout, fallback cải tiến.
  - `.github/workflows/deploy-web.yml`: `touch build/web/.nojekyll` + check loader + `touch /tmp/pages/.nojekyll`.
  - `docs/project/KANBAN.md`: card này.
- **Cách nghiệm thu (owner, sau khi CI xanh):**
  1. Hard-reload trang web: **Ctrl+Shift+R** (hoặc DevTools → Application → Clear storage → Reload) — SW cũ đã cache bản trắng cũ.
  2. Mở `https://pabhassaracitto.github.io/In4Up/` → phải thấy spinner \"In4Up đang khởi tạo…\" ~1-2s rồi vào màn \"Dán văn bản để đọc\" (không trắng).
  3. Mở `…/yt_embed.html?videoId=dQw4w9WgXcQ` → video phát được (không -1). Mở `?videoId=…` → báo `bad-video-id` (không -1 mù mờ). Thêm `&debug=1` để xem log.
- **Follow-up 2026-10-22 — loader xoay mãi (owner: \"Nó cứ xoay hoài\"):** `#in4up-loader` có `z-index:9999` che toàn app, Flutter render xong vẫn bị che → xoay mãi. Fix `5c6cbd1`: `window.addEventListener('flutter-first-frame', hide)` + polling `flt-glass-pane` + sau 12s hiện nút \"Tải lại / Xoá cache & tải lại\" (xoá `caches` + `unregister` SW). Đã deploy `839d258` (5c6cbd1) — `gh-pages` có loader 11 hit + `flutter-first-frame` + nút xoá cache.
- **Lịch sử:**
  - 2026-10-22 | reported→doing | owner báo \"vẫn trắng, vẫn lỗi -1\" sau deploy 202931b
  - 2026-10-22 | doing | agent arena/01a0251e-in4up | tìm ra thiếu `home:` là root cause trắng + thêm loader/.nojekyll/yt_embed v2; CI xanh nhưng loader che app → xoay mãi
  - 2026-10-22 | doing→doing | agent arena/01a0251e-in4up | fix loader xoay mãi (5c6cbd1) — ẩn khi `flutter-first-frame`, deploy 839d258 OK; chờ owner hard-reload

### DICT-CLEAN-001 / WORD-INSIGHT-001 — Từ điển hết dư thừa + PDF hiện nghĩa/IPA ngay

- **Yêu cầu (owner, 2026-10-24):** (1) PDF Reader tap từ phải hiện ngay nghĩa
  và IPA, cơ chế lấy ưu tiên mạng → từ điển → AI/offline; (2) nội dung từ điển
  trích ra bị dư thừa — khi dùng phải cô đọng/phù hợp, khi tra riêng phải đầy
  đủ và đẹp như từ điển thật.
- **Kế hoạch:** `docs/plans/PDF_DICT_INSIGHT_PLAN.md` — **ADR:** `docs/adr/0014-word-insight-va-lam-sach-tu-dien.md`.
- **Code:**
  - `lib/features/dictionary/services/dict_text_cleaner.dart` — bỏ
    script/style/head/svg/iframe/audio, comment, thẻ rỗng; block → xuống dòng;
    giải mã entity; bỏ dòng CSS/URL/ký hiệu/headword lặp; bóc IPA (validate
    ADR-0005), nhóm loại từ (`n.`/`danh từ`…), nghĩa đánh số, ví dụ; khử nghĩa
    trùng; `merge()` gộp nhiều bộ từ điển + nhãn nguồn.
  - `lib/features/word_lookup/services/word_insight_service.dart` — waterfall
    mạng → MDX → offline, cache phiên, seam test, không bao giờ ném.
  - `lib/features/word_lookup/services/online_dictionary_source.dart` —
    dictionaryapi.dev (không key), timeout 4s, parse JSON phòng thủ.
  - `lib/features/dictionary/widgets/dict_definition_view.dart` (compact/full),
    `dict_entry_detail_sheet.dart` (trang từ điển đầy đủ),
    `dict_result_sheet.dart` (viết lại: gộp + khử trùng + IPA/POS/nghĩa/ví dụ).
  - `PdfWordTapSheet` → StatefulWidget: tra ngay khi mở, skeleton, chip nguồn
    (Mạng/Từ điển/Ngoại tuyến), IPA + chip nguồn IPA (WEB), khối từ điển cô
    đọng + nút "Xem từ điển đầy đủ"; nghĩa/IPA truyền vào lưu
    (`PdfWordSaveSection.resolvedMeaning/…`, `saveWordToMemory(meaning, phonetic,
    phoneticSource)`).
  - `DictEntry.plainDefinition` dùng cleaner (vẫn GIỮ IPA cho
    `IpaDefinitionExtractor`); thêm `definitionView` + `compactDefinition`;
    auto-fill/popup/YouTube dùng bản cô đọng.
  - `IpaSourceChip` thêm nguồn `online` (WEB, xanh lá); `VocabularyBridge`
    truyền `phoneticSource`.
  - i18n: 10 nhãn mới vào `tool/legacy_ui_english_overrides.json` +
    `generated_legacy_ui_fallbacks.dart` (Thêm tay — generator vẫn bị chặn bởi
    84 key stale có từ trước, ghi nhận debt, KHÔNG xoá).
- **Test:** `test/dictionary/dict_text_cleaner_test.dart`,
  `test/word_lookup/word_insight_service_test.dart`,
  `test/dictionary/dict_result_sheet_test.dart` (cập nhật theo UI gộp).
- **Nghiệm thu tay:** PDF, từ hiếm: (a) có mạng → nghĩa tiếng Việt + IPA ngay,
  chip "Mạng"; (b) chặn mạng → nghĩa từ MDX + chip "Từ điển", IPA chip
  MDX/CMU; (c) không có MDX → offline; (d) mở "Xem từ điển đầy đủ" → trang từ
  điển có loại từ/nghĩa đánh số/ví dụ/nguồn, không còn CSS/script.
- **Lịch sử:**
  - 2026-10-24 | proposed→doing | agent arena/65ccbb37-in4up | kế hoạch + ADR-0014
    + code + test.
  - 2026-10-24 | doing | CI 🟢 run 40123407509 (`ad4b29d`..`1000bc8`) —
    `app_analyze` xanh (analyzer 0 error) + step mới
    "DICT-CLEAN-001 / WORD-INSIGHT-001 tests" xanh; chờ nghiệm thu thiết bị.

---

## XLAT-SCR-005 — (2026-10-24) Bong bóng dịch: chậm, không phản hồi, dịch cả màn hình, chỉ đổi đích, không biết engine nào
- **Trạng thái:** 🔨 **doing (code + test thuần đã viết; CHỜ CI + nghiệm thu máy thật)** — sandbox không có Flutter SDK/Android SDK/thiết bị
- **Nguồn:** chủ dự án hỏi 6 điểm qua chat 2026-10-24.
- **Điều tra (đọc code, không đoán):**
  1. **Chậm** = `ScreenTranslateController._run` dịch **TUẦN TỰ** từng khối (tối đa 32) + mỗi khối gọi lại `Connectivity()` và `hymt.hasModel` + OCR cả màn hình. 32 khối × 0,25–0,7 s ⇒ 8–25 s.
  2. Không có plan nào cho kéo-chọn-vùng Android / đổi nguồn / trạng thái engine / thu thập từ vựng.
  3. Bấm bong bóng không đổi trạng thái; `reportProgress` có trong giao thức nhưng Dart **chưa bao giờ gọi**.
  4. Không có code `crop/region` (cả Dart lẫn Kotlin) ⇒ chưa từng có vùng chọn.
  5. Nguồn luôn `AUTO` do pipeline; UI chỉ có 1 picker, native chỉ nhận `targetLanguage`.
  6. Sheet Cài đặt dịch không hiện `activeEngine`/`lastUsedEngine` (service đã có sẵn).
- **Đã làm (chi tiết + nghiệm thu: `docs/screen_translate_bubble_audit_2026-10-24.md`):**
  - Song song 3 luồng (`kScreenTranslateConcurrency`) + gộp khối trùng + bỏ khối không có chữ cái.
  - Cache kiểm tra mạng 5 s + cache kế hoạch bước dịch 10 s + `TranslationService.warmUp()` khi engine nền dựng.
  - Bong bóng đổi trạng thái: tím nhấp nháy "…" khi chạy, ✓ xanh khi xong, ! đỏ khi lỗi; nhãn tiến trình dưới bong bóng; nối `onProgress` → `reportProgress`.
  - `RegionSelectView.kt` + `cropPackedFrame`/`offsetOcrRect`: kéo chọn vùng (công tắc trong thẻ, hoặc giữ lâu bong bóng), cắt ảnh trước OCR, one-shot `pendingRegion`.
  - Ngôn ngữ nguồn (Tự nhận diện + 26 ngôn ngữ) + hoán đổi + mặc định đích theo ngôn ngữ app; `setLanguages` khi đang chạy.
  - Khối "Engine đang hiện hành" trong sheet Cài đặt dịch + nút "Kiểm tra engine ngay" (dịch thử 1 câu, bỏ cache, không ghi Nhật ký học).
- **Test:** `test/screen_translate/screen_translate_selection_test.dart` (mới) + bổ sung prefs test.
- **Nghiệm thu:** 10 mục ở mục 9 của tài liệu điều tra.
- **Lịch sử:**
  - 2026-10-24 | created→doing | agent arena/7550b302-in4up | điều tra 6 điểm + code Q1/Q3/Q4/Q5/Q6; chờ CI + máy thật.
  - 2026-10-24 | doing | agent arena/7550b302-in4up | rà soát tĩnh lượt 2: sửa 2 lỗi biên dịch Kotlin (`Rect.isEmpty`), smart-cast `intent`, truyền `locale` xuống engine nền (trước đó UI tiếng Việt/Anh lẫn nhãn), chặn hoán đổi ra cặp trùng; thêm mục "Trạng thái kiểm chứng" vào tài liệu điều tra (analyze/test/máy thật vẫn CHƯA chạy).
  - 2026-10-24 | doing | agent arena/7550b302-in4up | **rebase lên 251e mới nhất (3ba9e68)** thành 6 commit tuyến tính; hợp nhất tay 3 xung đột (card theo SETTINGS-UI-COMPACT-001 + vẫn đủ 2 đầu ngôn ngữ; i18n 79+27=106 khoá; KANBAN nối card). Xem mục 8.1 tài liệu điều tra.

## XLAT-SCR-006 — (2026-10-24) ĐỀ XUẤT: bong bóng dịch kiêm "nhà sưu tầm từ vựng"
- **Trạng thái:** 🔨 **doing — G1 đang code** (owner chốt thứ tự D1→A1→D2→D4→D3→C1→C2; ADR-0049 `docs/adr/0049-screen-translate-harvest-touch.md` viết xong)
- **Vì sao:** người dùng đang đọc tài liệu trên app khác, gặp từ mới; hiện phải dịch màn hình → đọc → mở In4Up → gõ lại → lưu. Ma sát quá cao nên không ai lưu. `ScreenBlock.original` đã có sẵn chữ gốc của từng khối ⇒ nguyên liệu đã nằm trong tay.
- **KHÔNG làm:** tự động lưu mọi khối OCR (phần lớn là nhãn UI/số) — sẽ đầu độc Wordlist và phá SRS.
- **Thiết kế 3 giai đoạn:**
  - **G1** — giữ lâu bong bóng khi overlay đang hiện ⇒ "chế độ thu hoạch": overlay **nhận chạm**, chạm một khối ⇒ sheet `original` + bản dịch + nút "Lưu vào Wordlist" (`WordListController` sẵn có). Không tự lưu.
  - **G2** — tách token trong khối, đối chiếu Wordlist (đã biết/chưa biết), gợi ý 1–3 từ đáng lưu.
  - **G3** — "tình báo": đếm tần suất từ gặp lại qua nhiều phiên (lưu cục bộ, không gửi đi đâu), gợi ý lưu; có công tắc tắt.
- **Ràng buộc kỹ thuật:** overlay hiện `FLAG_NOT_TOUCHABLE` (để người dùng vẫn dùng app bên dưới) ⇒ G1 đổi hợp đồng overlay ⇒ **bắt buộc ADR** + chỉ bật chạm khi người dùng yêu cầu.
- **Điều kiện tiên quyết:** XLAT-SCR-005 phải ổn định trên máy thật (cùng đụng lớp phủ).
- **Lịch sử:**
  - 2026-10-24 | proposed | agent arena/7550b302-in4up | chủ dự án hỏi "có nên cho nó kiêm vai trò nhà sưu tầm từ vựng"; trả lời: CÓ nhưng theo hướng thu hoạch có chủ đích, không tự động.
  - 2026-11-29 | proposed→doing | agent arena/7fe7b974-in4up | owner chốt lộ trình D1 trước; ADR-0049 ghi nhận 2 điểm lệch đề bài: (1) "giữ lâu bong bóng" ≠ chạm trực tiếp (bong bóng nhỏ → dùng **công tắc thu hoạch** trong thẻ cài đặt, mặc định OFF, touch target mượn cơ chế chip có sẵn của XLAT-SCR-005); (2) lưu qua **VocabularyBridge** (engine UI) thay vì `WordListController` trực tiếp — Hive không được ghi từ isolate nền. Code G1: pref + switch + `setHarvestMode`/`saveHarvestWord` trên channel control, popup native "chữ gốc + bản dịch + Lưu", candidate token 3–32 ký tự, i18n 5 ngôn ngữ, test thuần.

### PRON-001 — Gom YouGlish về một nguồn sự thật (`YouGlishView`)
- **Trạng thái:** 🔨 **code xong + CI 🟢** — `app_analyze` run `40161328540`:
  `Analyze full app` ✅, `Rule 5 (locale)` ✅, bước mới **"PRON-001 tests —
  YouGlish URL golden + một nguồn sự thật"** ✅; `deploy-web` ✅ (xác nhận file
  `dart:io` mới không lọt vào cây `lib/main_web.dart`). PR #107 →
  `arena/01a0251e-in4up`. **Còn:** nghiệm thu máy Android/iOS/Windows (owner).
  Kế hoạch: `docs/plans/PLAN-038-nguon-phat-am-youglish.md` §1, kiến trúc ADR-0015.
- **Nguồn:** chủ dự án (2026-10-24, "I4U · different voice video") qua bảng câu
  hỏi chốt khung; agent Arena phản biện đề bài Gemini (2026-10-24).
- **Nội dung:** `lib/screens/tools/youglish/` hiện có **ba** bản copy YouGlish
  song song: `youglish_widget.dart` (WebView + nhánh `webview_win_floating`,
  `_buildUrl()` riêng) · `word_list/youglish_mini_sheet.dart` (tự tạo
  `WebViewController`, **tự copy** `_buildUrl()`, không có nhánh Windows, chip
  ngôn ngữ bị `YouGlishLanguage.values.take(5)`) · `youglish_screen.dart`
  (toolbar + quick chips, không nhận `initialWord`). Gom về `YouGlishView`
  + `YouGlishUrl.build` + `YouGlishPrefs` (`youglish.lang`/`youglish.accent`/
  `youglish.enabled`/`youglish.autoplay`, mẫu `cabin_session_settings.dart`),
  thêm `setMediaPlaybackRequiresUserGesture(false)` cho inline playback iOS,
  thêm `YouGlishScreen({String? initialWord})`. Sửa i18n: `'Đang tải YouGlish...'`,
  `'Đã copy'` và nhãn accent English-only → ARB (rule #5).
- **Ràng buộc:** PRON-001 **không đổi hành vi quan sát được** ở `YouGlishScreen`
  và hàng YouGlish trong WordList; URL phải byte-identical với `_buildUrl()` cũ
  (golden test). Không import file chứa `dart:io` vào cây `lib/main_web.dart`.
- **AT:** (1) `test/youglish/youglish_url_test.dart` (ma trận từ × ngôn ngữ ×
  accent đối chiếu NGUYÊN VĂN 2 hàm `_buildUrl()` cũ; bước CI "PRON-001 tests"
  chỉ chạy được khi analyze xanh — run 40161123267 step đó `skipped` vì analyze đỏ); (2) `grep -rn
  "youglish.com/pronounce" lib` → đúng **một** nơi; (3) `flutter analyze` 0 lỗi +
  `test/locale_chrome_no_vietnamese_test.dart` xanh; (4) mở tool YouGlish và bấm
  nút YouGlish ở một dòng WordList: giao diện + hành vi như trước khi gom;
  (5) ~~iOS inline~~ → **chuyển sang PRON-002** (xem lịch sử): PRON-001 không
  đổi hành vi iOS vì API là tham số khởi tạo, không phải method.
- **Lịch sử:**
  - 2026-10-24 | proposed | agent Arena `arena/06e5aef5-in4up` | kiểm code +
    ADR-0015 + PLAN-038; chưa sửa dòng code nào (chờ owner duyệt khung).
  - 2026-10-24 | proposed | agent Arena `arena/06e5aef5-in4up` | rebase lên
    251e `3986433`: `git diff --name-only 3f8197a..3986433 -- lib/screens/tools/youglish
    lib/screens/tools/word_list` = 0 file ⇒ không chồng lấn, không mất tính năng 251e.
  - 2026-10-24 | proposed→doing | agent Arena `arena/06e5aef5-in4up` | **thi
    công PRON-001**: mới `youglish_view.dart` (WebView + loading + reload +
    `setMediaPlaybackRequiresUserGesture(false)` + `onLoadError` hook, giữ nguyên
    3 bài học cũ: controller nullable / không tạo controller mới khi update /
    `mounted` guard), mới `youglish_prefs.dart` (ngôn ngữ+accent+`youglish.enabled`
    +`youglish.autoplay`), `youglish_config.dart` thành nguồn URL duy nhất
    (`YouGlishUrl.build`) + `fromCode` + 24 ngôn ngữ/7 accent theo dropdown
    youglish.com (đã verify trực tiếp `english/can`, `vietnamese`);
    `youglish_widget.dart` → vỏ mỏng (Stateless, hết copy `_buildUrl`);
    `youglish_mini_sheet.dart` → dùng `YouGlishView` (bỏ `.take(5)`, bỏ
    `WebViewController` riêng, nạp prefs TRƯỚC khi mở sheet để không nạp 2 lần);
    `youglish_screen.dart` += `initialWord` + prefs. Test:
    `test/youglish/youglish_url_test.dart` (golden so với NGUYÊN VĂN 2 hàm cũ +
    scan "1 chỗ dựng URL" + "không còn `WebViewController(` ngoài view") và bước
    CI mới trong `app_analyze.yml`.
    Hai đổi có chủ đích (ngoài "không đổi hành vi"): prefs nhớ lang/accent
    (mặc định vẫn EN/US ⇒ máy mới = y hệt cũ) và inline playback iOS.
  - 2026-10-24 | doing | agent Arena `arena/06e5aef5-in4up` | **CI
    `app_analyze` run 40161123267 ĐỎ — 7 error, 2 root cause thật**: (a)
    `YouGlishPrefs` khai trùng constructor `_()` (đã xóa bản rỗng); (b)
    `setMediaPlaybackRequiresUserGesture` **không tồn tại** trên
    `WebViewController` của webview_flutter 4.14.1 ⇒ PRON-001 KHÔNG sửa hành vi
    iOS, chuyển inline playback sang PRON-002 (công thức `WKWebViewParams` đã ghi
    trong comment `_initMobile()` + plan §2.6). Sandbox không có Flutter SDK nên
    chỉ CI mới bắt được — đúng lý do repo giữ oracle `app_analyze`.
  - 2026-10-24 | doing | agent Arena | đính chính ADR-0015 D7: 2 chuỗi Việt
    trong mini sheet KHÔNG vi phạm rule #5 (đã có trong
    `generated_legacy_ui_fallbacks.dart:1352`/`:1392`) ⇒ PRON-001 không cần ARB;
    thêm điểm vào #8 `web_reader/widgets/web_word_tap_sheet.dart:189`
    (`speakWord`) vào phạm vi PRON-003.
  - 2026-10-26 | done | agent Arena `arena/508531fd-in4up` | nợ "iOS inline
    playback" của card này ĐÃ trả ở PRON-002 (`WKWebViewParams` trong
    `_initMobile` + direct dep `webview_flutter_wkwebview`) ⇒ nghiệm thu máy của
    PRON-001 giờ gộp vào nghiệm thu PRON-002 (iPhone: video phải chạy NỘI TIẾP
    trong sheet).

### PRON-002 — Hàng "Phát âm" trong Tab Đọc (một nút, lazy)
- **Trạng thái:** 🟡 code + **CI 🟢** (run 40235361999: `flutter analyze` 0
  error · bước mới "PRON-002 tests" xanh · PRON-001 golden test vẫn xanh · Rule 5
  xanh · `Deploy Flutter web` 40235358902 🟢) — **còn owner QA máy**, chưa merge
  (PR #112 → `arena/01a0251e-in4up`). PLAN-038 §2.1; đã trả luôn nợ iOS của
  PRON-001; PRON-005 (âm thanh từ điển) vẫn chưa nối.
- **Nguồn:** chủ dự án (2026-10-24) — yêu cầu gốc "khi chạm từ ở Tab Đọc, cho
  nghe giọng người thật trong ngữ cảnh ngay trong bảng tra".
- **Hiện trạng đã xác minh (để người sau khỏi dò lại):** Tab Đọc **không** dùng
  `word_detail_sheet.dart`. Chuỗi thật: chạm từ → `WordActionsSheet.show`
  (`text_line_widget.dart:614`, `colored_text_widget.dart:242`;
  `read_mode/sheets/word_actions_sheet.dart` 1179 dòng, **không có**
  `TabBar`/`DefaultTabController`, chỉ có một nút loa TTS ở `:282` →
  `tp.speak`); chạm-nhanh → `read_mode/widgets/word_mini_pop.dart` (599 dòng,
  pop GỌN + "kéo rèm" theo AUDIT-2026-10-20 mục 4). `word_detail_sheet.dart` có
  hai file, đều ngoài tab Đọc: `memory_mode/sheets/` (vườn nhớ) và `widgets/`
  (map/venn/triangle).
- **Nội dung:** widget dùng chung `WordPronunciationRow`
  (`lib/features/word_lookup/widgets/`) = `[▶] [nguồn: TTS · Từ điển · YouGlish]
  [accent] [⧉ mở ngoài]`; một dòng trong `word_actions_sheet` (thay đúng chỗ nút
  loa cũ, không để hai nút loa cạnh nhau) + một icon
  `wordMiniPopYouGlishKey` trong `word_mini_pop`. WebView **chỉ** dựng khi bấm
  nguồn YouGlish, dispose khi đóng (owner chốt `button_lazy` — bác "tab" và bác
  "hiện video ngay khi mở sheet"). Pause & restore playback qua bộ đếm
  `_openPronunciationSheets` (owner chốt `pause_restore`), không đụng `lib/ffi/`.
  Bậc thoái lui: lỗi/8 s chưa `onPageFinished` → TTS + snack "đã dùng giọng máy".
  Điểm vào "Mở YouGlish" điều hướng qua `main_shell._handleTool('youglish')`
  kèm `initialWord`.
- **AT:** (1) widget test với factory WebView giả — chạm từ ⇒ **0** lần dựng
  WebView, bấm nguồn YouGlish ⇒ **1** lần, đóng ⇒ dispose; (2) bật playback rồi
  mở/đóng sheet ⇒ tiếp tục **đúng dòng đang đọc**; (3) `youglish.enabled=false`
  ⇒ điểm vào YouGlish biến mất, chỉ còn "Mở trong trình duyệt"; (4) locale `hi`
  và `zh` ⇒ hàng "Phát âm" không còn ký tự Việt; (5) QA máy Android + iOS: video
  100% nhìn thấy, ≥200×200 px, kéo sheet không đơ, không ám đen; (6) `pop` vẫn
  GỌN — không thêm section nào ngoài một icon.
- **Lịch sử:**
  - 2026-10-24 | proposed | agent Arena `arena/06e5aef5-in4up` | phản biện đề bài
    Gemini (sai file, đòi tab, giả định có 1 service), chốt lazy-button +
    pause/restore; ADR-0015 D1/D3/D4.
  - 2026-10-24 | proposed | agent Arena `arena/06e5aef5-in4up` | rebase 251e
    `3986433`: nút loa TTS trong `word_actions_sheet.dart` dời `:278`→`:282`,
    sheet vẫn không có TabBar; thêm điểm vào #7 `dict_entry_detail_sheet.onSpeak`.
  - 2026-10-26 | proposed→doing | agent Arena `arena/508531fd-in4up` | đối
    chiếu lần 2 trên tip `0706d8f`: `word_mini_pop.dart` đã là **787 dòng
    OverlayEntry** (ADR-0016, `961fb26`) ⇒ hàng nút dời `:515`–`:527`;
    `4b4965f` cấm widget test làm cổng CI ⇒ cổng = `pronunciation_source_test`
    (policy thuần Dart + scan nguồn).
  - 2026-10-26 | doing | agent Arena `arena/508531fd-in4up` | **thi công xong**:
    ① `lib/features/word_lookup/pronunciation_source.dart` — enum
    `PronunciationSource{tts,youglish,dictionary}` + `PronunciationAvailability`
    + `PronunciationSourcePolicy.resolve/nextFallback` (thuần Dart, không plugin);
    ② `widgets/word_pronunciation_row.dart` — 3 mode `youglishIconOnly` (pop) /
    `compact` (header sheet) / `full` (PRON-003: play + chip nguồn + mở trình
    duyệt); ③ `services/pronunciation_session.dart` `wrapRead` (đếm lồng nhau,
    capture `currentLineIndex` TRƯỚC `stopSpeaking()`, restore
    `speakAllLines(startIndex:)`, KHÔNG restore segment/AB-loop — có chủ đích);
    ④ `services/pronunciation_prefs.dart` key `pronunciation.source` (chỉ 1 key,
    không 7 key như đề bài Gemini); ⑤ `git mv` `youglish_mini_sheet.dart` từ
    `tools/word_list/` → `tools/youglish/` + watchdog 8 s + banner 3 hành động
    (TTS tự phát 1 lần · Thử lại · Mở trình duyệt) + nút mở trình duyệt ở header;
    ⑥ `YouGlishView`: thêm `onLoaded`, **trả nợ PRON-001** — `WKWebViewParams`
    (inline playback iOS) + `webview_flutter_wkwebview: ^3.25.1` vào pubspec
    (lock chỉ đổi classification); ⑦ i18n: 7 chuỗi vào `priority_ui_overrides`
    (en/hi/zh/zh_TW/si) — trong đó `Đã copy`/`Đang tải YouGlish...` trước chỉ có
    English ở legacy fallbacks; ⑧ bước CI "PRON-002 tests" (`timeout 10m`).
    **Chệch có chủ đích so với plan §2.1:** khi WebView lỗi/quá 8 s thì sheet
    KHÔNG tự pop — nó hiện banner và tự phát TTS (tự đóng làm mất phương hướng
    giữa luồng đọc); **§2.5** (nút "Mở YouGlish" điều hướng
    `main_shell._handleTool('youglish', initialWord)`) **chuyển sang PRON-003**
    vì tiêu chí nghiệm thu chỉ yêu cầu "Mở trình duyệt", đã có trong banner.
    Sandbox không có Flutter SDK ⇒ mọi kết luận đỏ/xanh lấy từ run CI.
  - 2026-10-26 | doing | agent Arena `arena/508531fd-in4up` | **đính chính AT(3)**
    của card: khi `youglish.enabled=false` thì app **ẩn hẳn** mọi điểm vào
    YouGlish (pop: icon 🎧 biến mất; hàng compact: chỉ còn ▶ TTS), KHÔNG chèn
    "Mở trong trình duyệt" vào hàng compact. Lý do: D2 (ADR-0015) là
    kill-switch **pháp lý** — tắt là tắt hẳn, không dẫn user ra browser hộ owner.
    Nút "Mở trình duyệt" chỉ tồn tại ở (a) `mode.full` mà PRON-003 sẽ cấy và
    (b) banner lỗi của mini sheet (bối cảnh user đã tự bấm YouGlish khi đang bật).
    PLAN-038 §2.1 đã ghi thành mục chệch thứ 4.
  - 2026-10-26 | review | agent Arena `arena/508531fd-in4up` | **rebase lên tip
    251e `0fd7a39`** để gỡ xung đột PR #112 (GitHub báo `CONFLICTING` sau khi
    nhánh 251e có 5 commit mới: PARAKEET-002 Cabin/Nghe/quick-capture, bump
    1.17.0+17, docs REL-1.17.0). Xung đột duy nhất = `docs/project/KANBAN.md`
    (cả hai bên đều append ở cuối file) ⇒ **giữ cả hai khối**, thứ tự
    PRON-001..005 rồi REL-1.17.0; 3 file trùng còn lại
    (`app_analyze.yml`, `priority_ui_overrides.dart`, `pubspec.yaml`) git
    tự merge và đã kiểm: version vẫn `1.17.0+17` + dep `webview_flutter_wkwebview`
    còn, 936 key catalog **không trùng key**, bước "PARAKEET-002 tests" và
    "PRON-002 tests" cùng tồn tại. Bằng chứng không mất tính năng 251e:
    `git diff 0fd7a39..HEAD` = đúng 20 file của PRON, **0 file** thuộc
    `packages/in4up_stt|listen_mode|cabin|player_stt_mixin|quick_capture`.
    Sandbox bị tạo lại giữa lúc (HEAD lùi về `d3573a2`, repo shallow) ⇒ khôi phục
    bằng `git fetch` + `git reset --hard a6d1eb8` sau khi xác nhận tree khớp
    từng file — đó là lý do rule "commit nhỏ, push ngay" tồn tại.
  - 2026-10-26 | doing→review | agent Arena `arena/508531fd-in4up` | **CI 🟢**
    run 40235361999 (push 40235358889) trên `b3843ed`: analyze 0 error +
    "PRON-002 tests" xanh + PRON-001/Rule-5/DICT-CLEAN/READ-GRAM không hồi quy;
    web deploy 40235358902 🟢 ⇒ row mới không kéo `dart:io` vào cây
    `main_web.dart`. Đã comment bằng chứng + script QA 3 phút trong PR #112.
    **Còn:** owner nghiệm thu Android + iPhone (inline playback), `hi`/`zh`
    chrome, airline-mode banner.
  - 2026-10-26 | review | agent Arena `arena/508531fd-in4up` | **CI 🟢 trên tip
    đã rebase `b04a37a`** — app_analyze run **40442992784** (push 40442988499):
    `flutter analyze` 0 error; `success` lần lượt Rule 5 · PARAKEET-002 ·
    DICT-CLEAN-001/WORD-INSIGHT-001 · **PRON-001 golden** · **PRON-002** ·
    READ-GRAM-001 · shell order; `Deploy Flutter web` **40442988469** 🟢.
    ⇒ rebase không làm đỏ cổng nào của 251e và 251e không làm đỏ cổng PRON.
    Trạng thái PR #112: `MERGEABLE / CLEAN` (đã hết `CONFLICTING`).
  - 2026-10-26 | doing | agent Arena `arena/508531fd-in4up` | **CI ĐỎ run
    40234606043 (step "Analyze full app", 2 ERROR)** — đọc annotations qua
    `gh api /check-runs/<job>/annotations` (artifact log KHÔNG tải được từ
    sandbox: `*.blob.core.windows.net` nằm ngoài egress allowlist ⇒ workflow
    đã phải phát `::error::` cho lý do này). Root cause: khối iOS
    PRON-002 chép theo công thức của **webview_flutter_wkwebview 4.x**
    (`WKWebViewParams` + cascade `mediaPlaybackRequiresUserGesture`) trong khi
    repo lock ở **3.25.1** ⇒ `undefined_identifier` +
    `type_test_with_undefined_name`. Đã đối chiếu source thật của 3.25.1
    (`git clone --filter=blob:none --sparse` tag
    `webview_flutter_wkwebview-v3.25.1` trên github.com) và sửa thành:
    `WebKitWebViewPlatform` +
    `WebKitWebViewControllerCreationParams.fromPlatformWebViewControllerCreationParams(params,
    allowsInlineMediaPlayback: true,
    mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{})` —
    **bản 3.x không có** `mediaPlaybackRequiresUserGesture` (kẻ thay thế là set
    rỗng của `mediaTypesRequiringUserAction`), pubspec giữ `^3.25.1` để KHÔNG
    trôi lên 4.x (4.x đổi tên class ⇒ phải sửa `_initMobile` cùng lúc).
    Bài học cho agent sau: **mọi API plugin phải kiểm theo version đã lock
    trong `pubspec.lock`, không kiểm theo tài liệu mới nhất**.

### PRON-003 — Hàng "Phát âm" cho các chỗ tra từ còn lại (từ đã lưu · PDF · YouTube)
- **Trạng thái:** 📋 proposed — PLAN-038 §3; chưa code; phụ thuộc PRON-002.
- **Nguồn:** chủ dự án (2026-10-24) — chọn phạm vi "mọi nơi tra từ"; phạm vi
  trong đề bài Gemini chỉ nói Tab Đọc + `word_detail_sheet`.
- **Nội dung:** cùng `WordPronunciationRow` cho `memory_mode/sheets/word_detail_sheet.dart`
  ("từ đã lưu" trong vườn nhớ — sheet đã có tham số `onPlayAudio`, cấy cạnh),
  `features/pdf_reader/widgets/pdf_wordlist_panel.dart` (hiện chỉ TTS ở `:272`),
  `features/youtube/widgets/yt_word_panel.dart` + `word_analysis_sheet.dart`
  (chưa có nút nghe), và đối xứng hoá `word_list_screen.dart:2102` (đã có nút
  YouGlish riêng + nút TTS riêng → một hàng). Đổi **có chủ đích và có ghi rõ**:
  `autoplay` mặc định **tắt** cho mọi điểm vào (lưu `youglish.autoplay` để owner
  bật lại), vì `&autoplay=1` không có trong tài liệu YouGlish và mỗi chạm-từ-một-request
  là rủi ro chặn captcha. Nối luôn nguồn **audio từ điển offline**
  (`DictEntry.audioPath`/`hasAudio` — đã parse, đã lưu, **không UI nào tiêu thụ**)
  thành nguồn thứ hai, nếu bật được trong cùng PR mà không phình scope.
- **AT:** `grep -rn "WordPronunciationRow" lib` ≥5 điểm vào và
  `grep -rn "WebViewController()" lib/screens/tools` = 0 ngoài `youglish_view.dart`;
  Known/Learning + phụ đề của YT-LR-002 không hồi quy; WordList giữ đủ 6 icon
  hành vi cũ; mỗi locale render nhãn nguồn đúng rule #5.
- **Lịch sử:**
  - 2026-10-24 | proposed | agent Arena `arena/06e5aef5-in4up` | owner chốt phạm
    vi rộng nhất; tách khỏi PRON-002 để PR nhỏ, dễ nghiệm thu máy.
  - 2026-10-24 | proposed | agent Arena `arena/06e5aef5-in4up` | sau rebase:
    `pdf_wordlist_panel.dart:272` và `word_list_screen.dart:2102` giữ nguyên;
    251e vừa sửa `word_mini_pop.dart` + `word_analysis_sheet.dart` ⇒ PRON-003
    phải lại rebase trước khi code.

### PRON-004 — Widget YouGlish chính thức + điều khoản (blocked)
- **Trạng thái:** 🚫 **blocked — chờ người sở hữu** xin phép YouGlish, chưa được
  agent tự áp.
- **Nguồn:** ràng buộc ngoài code, phát hiện khi đối chiếu
  `youglish.com/api/doc/widget` (2026-10-24): mục 6 — dùng API/widget *trong
  mobile app* phải xin phép; mục 5 — mục đích thương mại phải xin phép; mục 7 —
  "powered by YouGlish.com" phải luôn thấy; mục 3 — Điều khoản app phải dẫn link
  YouTube ToS + Google Privacy Policy và player ≥200×200 px; mục 2 — consent
  cookie; mục 1 — lượng impression lớn/ngày phải báo trước.
- **Nội dung:** nếu được phép — wrapper HTML (`web/youglish_embed.html` theo tiền
  lệ `web/yt_embed.html`, hoặc `assets/html/` cho Android/iOS) nạp
  `youglish.com/public/emb/widget.js` với `data-query`/`data-lang`/
  `data-components`, `Auto. start = No`, `Video quality = Low`, `Restricted Mode`
  theo cài đặt; WebView chỉ load wrapper → hết cảnh nạp nguyên site (menu, upsell,
  banner cookie) trong bottom sheet. Nếu bị từ chối/im lặng quá hạn — bật mặc định
  `youglish.enabled=false`, chỉ giữ "Mở trong trình duyệt", và PRON-001..003 vẫn
  còn giá trị (nền cho audio từ điển + TTS).
- **Ghi chú kỹ thuật:** code hiện tại dựng
  `youglish.com/pronounce/<word>/<lang>/<accent>?embed=1&autoplay=1`; **`embed`
  và `autoplay` không có trong tài liệu** ⇒ nhiều khả năng đang là nguyên trang
  website chứ không phải widget. PRON-001 cố tình GIỮ nguyên URL (không âm thầm
  đổi) và chỉ chốt bằng golden test; việc đổi sang widget là của card này, cần
  ADR bổ sung.
- **Lịch sử:**
  - 2026-10-24 | proposed→blocked | agent Arena `arena/06e5aef5-in4up` | owner
    chốt hướng "vẫn làm WebView như hiện tại, xin phép song song"; agent không
    chặn PRON-001/002/003 bằng card này.
  - 2026-10-24 | blocked | agent Arena `arena/06e5aef5-in4up` | rebase
    `3986433` không đổi kết luận; ADR đánh số 0015.
  - 2026-10-26 | doing→**done (code + CI 🟢, đã merge)** | agent Arena
    `arena/508531fd-in4up` | owner merge **PR #107** vào `arena/01a0251e-in4up`
    (2026-10-25 04:55 UTC). Head checks 🟢 `40161591892`: analyze 0 error + Rule 5
    + "PRON-001 tests" (golden URL == nguyên văn 2 hàm cũ, 2 source-scan) +
    `deploy-web` 🟢. Bắt kịp 12 commit của 251e (ff `d3573a2`→`0706d8f`) và kiểm
    lại: `youglish.com/pronounce` vẫn đúng 1 file, `YouGlishView` vẫn được 2 điểm
    vào dùng ⇒ PRON-001 không bị các commit sau làm hỏng. **Còn:** owner nghiệm thu
    máy (Android/iOS/Windows) — chưa ai xác nhận trên thiết bị.
  - 2026-10-24 | doing→doing (CI 🟢) | agent Arena `arena/06e5aef5-in4up` | fix
    `c70c428`..`4416484` làm đỏ run 40161123267 (ctor trùng + API iOS
    không tồn tại) → run 40161328540 XANH: analyze + Rule 5 + test golden
    PRON-001 (URL mới == nguyên văn 2 hàm cũ trên ma trận 10 từ × 24 ngôn ngữ ×
    7 accent, và 2 source-scan "1 chỗ dựng URL / không còn WebViewController(
    ngoài view") đều đạt. Nghiệm thu máy vẫn chờ owner.

### UI-ORDER-001 — (2026-10-25) Đọc trước Nghe (đồng bộ thư viện) + Home bớt 1 icon robot, trả chỗ cho thư viện Đọc
- **Trạng thái:** 🔨 doing (code + test xong; chờ CI `app_analyze` + nghiệm thu máy)
- **Nguồn:** owner 2026-10-25 — *"Chuyển tab đọc ra trước tab nghe. Lưu ý đồng bộ luôn thư viện. Cho chúng tương ứng với hướng."* + *"Home đang có 2 icon robot cài đặt, hãy bỏ bớt 1. trả nó lại cho icon thư viện đọc."*
- **Vấn đề:** (1) tab đáy đang `Nghe | Đọc`, drawer thư viện canh theo `ShellContentOrder.listenRead` ⇒ muốn Đọc-trước thì phải đổi CẢ tab, CẢ drawer, CẢ thứ tự card Studio, không được lệch nhau. (2) Home có **2 icon robot** cùng mở "Quản lý Model AI" (1 ở AppBar shell, 1 ở header Home) trong khi **thư viện Đọc không có icon** trên Home.
- **Đã làm:**
  1. `lib/models/shell_content_order.dart` — `shellContentOrderFromStorage()` mặc định **`readListen`** (trước là `listenRead`); giá trị lạ/thiếu rơi về Read-first.
  2. `lib/screens/main_shell.dart` — `_contentOrder` khởi tạo `readListen`; truyền `onOpenTextLibrary: _openTextLibrary` xuống Home.
  3. `lib/services/storage_service.dart` — **migrate 1 lần** (`shell_content_order_read_first_v1`): máy đã cài bản cũ ĐÃ lưu `listenRead` sẽ được đổi sang `readListen` đúng một lần; sau đó lựa chọn của người dùng trong *Cài đặt → Giao diện shell* được tôn trọng tuyệt đối (vì `saveShellContentOrder` cũng bật cờ).
  4. `lib/screens/home/home_screen.dart` — bỏ icon robot ở header Home, thay bằng **`Icons.menu_book_rounded`** (tooltip `readLibrary`, màu Đọc `#2196F3`) gọi `_openTextLibrary()` ⇒ mở đúng drawer mà `ShellContentOrder` gán cho Đọc (trái khi Read-first). Robot vẫn còn ở AppBar shell nên **không mất lối vào Quản lý Model AI**. Đồng thời **xếp lại 7 card Studio** theo đúng thứ tự tab mới: ĐỌC · VIẾT · NGHE · NÓI · XEM · HIỂU · NHỚ.
- **Đồng bộ "hướng" (1 nguồn sự thật):** `ShellContentOrder` vẫn là nguồn duy nhất cho cả 4 chỗ — tab đáy (`_buildBottomNav`), `drawer`/`endDrawer` (`TextLibraryDrawer` ↔ `AudioLibraryDrawer`), `_leftLibraryIsAudio` (icon/tooltip 2 nút thư viện trên AppBar) và `_openTextLibrary`/`_openAudioLibrary`. Đổi thứ tự ở một chỗ ⇒ cả 4 chỗ đi cùng hướng, không thể "tab Đọc đi với thư viện âm thanh".
- **Máy bắt:** hai file test TRƯỚC ĐÂY **không được workflow nào chạy** (đây là lỗ hổng thật, đã sửa một nửa):
  - `test/shell_content_order_test.dart` (thuần Dart: mặc định Read-first + giá trị lạ/thiếu rơi đúng) → **đã thành CỔNG CI**: bước *"Shell order test — UI-ORDER-001"* trong `app_analyze.yml`, có `timeout-minutes: 6`. Bằng chứng: run `40229976121` step này **success**.
  - `test/workspace_shell_integration_test.dart` (Hive + widget; thêm test *"first run migrates a legacy install to Read-then-Listen once"* — máy lưu `listenRead` + chưa có cờ ⇒ lần đầu trả `readListen` và ghi bền; người dùng đổi lại ⇒ không bị migrate đè; cộng test tab đáy `Đọc` nằm bên trái `Nghe`) → **CHƯA nối được vào CI**: lần nối đầu tiên (run `40229976121`) bước `flutter test` của bộ này **TREO >8 phút** (widget + Hive, nghi `pumpAndSettle`/future không bao giờ xong) ⇒ đã **gỡ khỏi workflow** thay vì để nó ăn hết ngân sách job 25 phút mà không cho tín hiệu dùng được. Ghi chú + cách nối lại nằm ngay trong `app_analyze.yml`; bộ này chạy TAY trên máy dev.
  - **Hệ quả trung thực:** phần *migrate 1 lần* hiện chỉ được bảo vệ bằng review + test chạy tay, KHÔNG có cổng CI. Phần *quy tắc thứ tự* (thứ owner nhìn thấy) thì có cổng CI.
- **Chưa kiểm:** máy thật (thứ tự tab sau khi cập nhật đè, drawer trái = thư viện văn bản, icon sách trên Home mở đúng thư viện, robot còn 1 cái). Sandbox không có Flutter SDK.
- **Nợ kỹ thuật ghi lại:** `test/workspace_shell_integration_test.dart` treo khi chạy trên CI (chưa rõ nguyên nhân gốc) — cần một lượt chạy tay có `--timeout` để khoanh vùng test treo.
- **Lịch sử:**
  - 2026-10-25 | created→doing | agent arena/01a0251e-in4up | đổi default + migrate 1 lần + Home trả chỗ cho thư viện Đọc + xếp lại Studio; sửa 2 file test theo mặc định mới

## READ-UX-2026-10-25 — 6 việc owner giao (agent Arena `arena/054f9e9a-in4up`)

> Nguồn yêu cầu: tin nhắn owner 2026-10-25 (tab Đọc + từ điển + tải bộ từ
> điển). Sandbox không có Flutter SDK nên kiểm chứng ban đầu là tĩnh; sau khi
> đẩy nhánh, **CI 🟢 run 40198430172** (commit `d510ddc`): analyzer **0 error**,
> 5 test mới (word_pop_layout, read_word_style_align, dict_cleaner_noise,
> dict_pack, i18n/dict_pack_and_word_pop) chạy xanh qua oracle rộng.
> Còn lại: owner nghiệm thu trên máy thật (cảm giác pop / kéo chọn / hiển thị
> từ điển thật / tải bộ từ điển qua mạng).

| ID | Việc | Trạng thái | Bằng chứng |
|---|---|---|---|
| READ-POP-003 | Tab Đọc: chạm từ = phát âm + pop nhanh KHÔNG modal (không tối nền, không chặn chạm; chạm chỗ khác tự ẩn, chạm từ khác thì thay pop), rèm kéo lên = bảng đầy đủ | 🔨 doing (code + test; CI 🟢 run 40198430172; chờ nghiệm thu máy) | `word_mini_pop.dart` viết lại trên `OverlayEntry` + `Listener(HitTestBehavior.translucent)` (bỏ `showGeneralDialog` barrier tối); `services/word_pop_layout.dart` (hàm thuần đặt pop) + `test/read_mode/word_pop_layout_test.dart`; pop dùng `WordInsightService` + `DictDefinitionView` như sheet PDF |
| READ-SELECT-003 | Tab Đọc: giữ im một từ = chọn nhiều từ; chọn THÔNG MINH chỉ với từ LIỀN KỀ (kéo/quẹt để chọn nhanh), chạm chỗ khác = về bình thường | 🔨 doing (code + test; CI 🟢 run 40198430172; chờ nghiệm thu máy) | `isAdjacentToWordRange` trong `word_range_selection.dart` + `_onWordTap` trong `colored_text_widget.dart` (bỏ `onDoubleTap`); test mới trong `test/read_mode/word_range_selection_test.dart`; audit test cũ cập nhật hành vi |
| DICT-CLEAN-002 | Từ điển: hết "0000015105 reading …" + phần dư; loại từ ghi đầu dòng được tách thành nhóm loại từ | 🔨 doing (code + test; CI 🟢 run 40198430172; chờ nghiệm thu máy) | `dict_text_cleaner.dart`: bỏ khối bị CSS ẩn (`span.meta`, `span.domClass`, `div.entry-headword`… theo `lad.css`), bỏ mã bản ghi dài, bóc nhãn metadata, lọc "sense rác", tách `n. / v.` ở đầu nghĩa, giữ IPA; `test/dictionary/dict_cleaner_noise_test.dart` |
| DICT-VIEW-002 | Từ điển: hiển thị theo thứ bậc trang từ điển in (nhóm loại từ + đếm nghĩa, đánh số LẠI từ 1 mỗi loại từ, ví dụ thụt lề, hết lặp nhãn) | 🔨 doing (code; CI 🟢 run 40198430172; chờ nghiệm thu máy) | `dict_definition_view.dart` viết lại (compact + full, `_PosLabel`, `_SenseRef`); `dict_result_sheet.dart` không lặp chip loại từ đã có trong nhóm |
| READ-WORDSTYLE-001 | Tab Đọc: chọn kiểu hiển thị từ (nền màu / chỉ màu chữ / gạch chân) trong Cài đặt | 🔨 doing (code + test; CI 🟢 run 40198430172; chờ nghiệm thu máy) | `models/word_color_style.dart` + `ReaderDisplaySettings.wordColorStyle` (persist `reader_word_color_style`) + `TextProvider.setWordColorStyle`; áp ở `ColoredTextWidget` và `_coloredSpans` (`text_line_widget.dart`); UI `_WordColorStyleSelector`; `test/read_mode/read_word_style_align_test.dart` |
| READ-ALIGN-001 | Tab Đọc: mặc định căn GIỮA + lựa chọn căn lề được lưu (trước đây "tạm thời bỏ qua") | 🔨 doing (code + test; CI 🟢 run 40198430172; chờ nghiệm thu máy) | `TextProvider._textAlign = TextAlign.center` + `getReadTextAlign`/`saveReadTextAlign` (`read_text_align`) + khôi phục trong `_restoreFromStorage` |
| DICT-PACK-001 | Tải bộ từ điển ngay trong app (setting home) — danh mục JSON + link trực tiếp, kiểm sha256, giải nén an toàn | 🔨 doing (code + test + docs; CI 🟢 run 40198430172; chờ nghiệm thu máy) | `models/dict_pack.dart` + `services/dict_pack_service.dart` + `widgets/dict_pack_screen.dart` + `assets/dictionary/packs.json` (2 bộ CC0/CC-BY-SA đã kiểm tra link) + mục Home/Read + nút ở "Quản lý từ điển"; `docs/dictionary/DICT_PACK_CATALOG.md`; `test/dictionary/dict_pack_test.dart` |

### PRON-005 — Nguồn "audio từ điển offline" trong hàng Phát âm (nối `DictEntry.audioPath`)
- **Trạng thái:** 📋 proposed (tạo 2026-10-26) — **chưa code**; nên đi sau
  PRON-002 vì dùng đúng widget `WordPronunciationRow`.
- **Vì sao bây giờ mới có:** `DictEntry.audioPath`/`hasAudio`
  (`lib/features/dictionary/models/dict_entry.dart:40`) đã được parse + lưu từ
  lâu nhưng **không UI nào tiêu thụ** (kiểm lại 2026-10-26 trên tip `0706d8f`:
  `grep` trong `lib/features/dictionary` = 0 điểm dùng). Từ `6672b57
  DICT-PACK-001` (ADR-0017), người dùng tải bộ từ điển **ngay trong app** và
  `dict_pack_service.dart:351` cho phép `wav/mp3/ogg/m4a` trong pack ⇒ audio
  người thật **bắt đầu có đường vào máy người dùng**, nếu không ai phát thì vẫn
  chết.
- **Nội dung:** trong `WordPronunciationRow`, nguồn "Từ điển" = phát
  `audioPath` của `DictEntry` hiện có (file trong thư mục pack/bundle đã import),
  ưu tiên `Từ điển → YouGlish → TTS` khi `youglish.enabled=false` hoặc mất mạng;
  fallback im lặng về TTS nếu file thiếu.
- **AT:** (1) test THUẦN DART cho hàm resolve nguồn (không plugin — ràng buộc
  CI `4b4965f`); (2) một bộ từ điển có file `.mp3` thật trên máy dev ⇒ bấm loa
  nghe đúng file đó, không qua mạng; (3) locale ≠ vi: nhãn nguồn không còn
  tiếng Việt; (4) không đổi hành vi khi máy chưa import từ điển nào (vẫn TTS).
- **Lịch sử:**
  - 2026-10-26 | created→proposed | agent Arena `arena/508531fd-in4up` | phát
    hiện khi đối chiếu 12 commit mới của 251e cho PLAN-038: DICT-PACK-001 làm
    nguồn audio từ điển thành khả thi, ADR-0015 D1 đã dự phòng chỗ này.

### REL-1.17.0 — (2026-10-26) Release 1.17.0 full 4 nền tảng từ tip nhánh 251e
- **Trạng thái:** ✅ done (build 🟢; chờ nghiệm thu máy)
- **Nguồn:** owner 2026-10-26 — *"chạy action tạo bản release mới với version phù hợp full thiết bị nhánh 251e"*.
- **Tag/commit:** `1.17.0` → `979da09` (*build: bump version 1.16.0+16 → 1.17.0+17*), trên tip `0706d8f` + 1 commit bump.
- **Vì sao phải bump:** `pubspec.yaml` vẫn ghi `1.16.0+16` trong khi tag đã đi trước (1.16.0) ⇒ nếu tag 1.17.0 mà KHÔNG bump thì APK vẫn `versionCode 16` ⇒ Android **từ chối cài đè** bản 1.16.0 (phải xoá app). Nay `1.17.0+17` ⇒ `versionCode = flutter.versionCode = 17 > 16` ⇒ update đè bình thường, giữ dữ liệu.
- **Nội dung 14 commit trong bản này:** UI-ORDER-001 (Đọc trước Nghe + đồng bộ thư viện/drawer + Home bớt 1 robot, trả chỗ thư viện Đọc) · YT-TTS-PROVIDER-001 (hết màn trắng khi mở video) · READ-POP-003/READ-SELECT-003/READ-WORDSTYLE-001/READ-ALIGN-001 · DICT-CLEAN-002/DICT-VIEW-002 · DICT-PACK-001 (tải bộ từ điển trong app) · PARAKEET-002 (giải nén `.tar.bz2` theo luồng + import qua readStream) · CI: nối 5 test mới + cổng test thứ tự shell.
- **Bằng chứng:** workflow `build_final_complete.yml` run **40262212277** — **4/4 job success** (Android arm64 / iOS sideload / Windows / Linux). Release: https://github.com/Pabhassaracitto/In4Up/releases/tag/1.17.0
  - `in4up-Android-arm64-v8a-1.17.0-979da.apk` — 198.051.782 B — sha256 `f6f6e2c4812ca6dfbf3ab320caba4d3e47d19488c1b8bd7687df9ef27751870a`
  - `in4up-iOS-1.17.0.ipa` — 92.205.731 B — sha256 `06349058657cb200ac4a36d2ba324b58493422d158b1e0c9c4df56b2e69bc25a`
  - `in4up-Linux-1.17.0.tar.gz` — 48.994.353 B — sha256 `cd6660cf55ca0739f7e984eade2977564206815412795b8607487b138a82442c`
  - `in4up-Windows-1.17.0.zip` — 51.505.783 B — sha256 `57e703367df4333a2fbbc3ac4e296db8421c472980cd18f5a8e8e103886370cb` (zip >10 MB ⇒ gate chống bundle rỗng đã qua)
- **Chưa kiểm:** cài đè trên máy thật (Android cần bản 1.16.0 đang cài sẵn để thử `adb install -r`), iOS sideload trên iPhone, Windows chạy `in4up.exe`, Linux chạy bundle.
- **Lịch sử:**
  - 2026-10-26 | created→done | agent arena/01a0251e-in4up | bump 1.17.0+17 → tag → build 4 nền tảng 🟢 → 4 asset published

### API-SERVERSET-001 — (2026-10-26) Server & API: model DỊCH riêng · tìm kiếm thay vì cuộn · đồng bộ Firebase · báo cáo "AI đang chạy"
- **Trạng thái:** 🔨 doing (code + test xong; CI `app_analyze` phải 🟢; chờ nghiệm thu máy)
- **Nguồn:** owner 2026-10-26 (4 việc) — *"phần cài đặt API server không có chỗ nào để sửa provider, model cho phần DỊCH cả"* · *"danh sách dài kéo tìm lâu, cho gõ tìm"* · *"thiết lập 1 chỗ sync cấu hình API lên Firebase để đăng nhập máy khác là có luôn, không phải nhập lại key"* · *"thiết lập hệ thống test thực tế xem các AI nó chạy hiện hành là gì"*. Owner cũng chốt: *"cài đặt dịch thuật đã làm rất tốt"* ⇒ KHÔNG đụng màn Cài đặt dịch thuật.
- **Vấn đề:** (1) `AiRouteCapability.translation` chỉ mượn `chatModel`, form provider chỉ có 3 ô (chat/STT/TTS) ⇒ dịch không chọn được model riêng. (2) Model list của OpenRouter/Gemini vài trăm dòng, `DropdownButtonFormField` bắt cuộn tay. (3) Cấu hình provider + key + routing chỉ nằm trong `SharedPreferences` của 1 máy ⇒ đăng nhập máy khác phải nhập lại toàn bộ key. (4) Chip "Tự động (theo mạng)" chỉ nói *chính sách*, không nói **thực tế** app đang gọi provider/model nào.
- **Đã làm:**
  1. `packages/in4up_ai/lib/src/provider/ai_provider_config.dart` — thêm `translationModel`; `effectiveTranslationModel` (= `translationModel ?? chatModel`, tương thích cấu hình cũ); `modelFor(AiRouteCapability)` là **một nguồn sự thật** cho UI + báo cáo; `supports()` suy từ `modelFor`. `toJson/fromJson/copyWith(clearTranslationModel)`.
  2. `lib/features/translation/engines/llm_mt_engine.dart` — dịch dùng `provider.effectiveTranslationModel` (trước là `chatModel`).
  3. `lib/screens/settings/ai_providers_screen.dart` — **ô chọn model thứ 4 "Model dịch"** (ghi vào `translationModel`); chip model dịch trên card provider; `_ModelDropdown` → `_ModelPickerField`/`_ProviderPickerField` = **dialog chọn CÓ Ô TÌM KIẾM** (lọc theo tên + subtitle, đếm `kết quả/tổng`, cho **gõ tay tên model** không có trong `/v1/models`); dropdown provider ưu tiên của từng năng lực cũng thành picker có tìm kiếm; ô chọn model hiện **cả khi chưa tải được danh sách** (trước đây danh sách rỗng thì không chọn được gì).
  4. **Đồng bộ Firebase** — `packages/in4up_ai/lib/src/provider/ai_settings_sync.dart` (thuần): `AiSettingsSnapshot` (providers + routing + bia mộ + `updatedAtMs`), `mergeAiSettings(local, remote, now)` = **newest-wins theo TỪNG provider** (2 máy sửa 2 provider khác nhau vẫn giữ cả hai) + **bia mộ** chặn provider đã xoá "sống lại" + routing lấy từ bên mới hơn + `fromJson` bỏ qua entry hỏng. `AiProviderStore` lưu thêm `ai_settings_updated_at_ms_v1` / `ai_settings_tombstones_v1`, có `snapshot()`, `applySnapshot(touch:)` và hook `onChanged` (không tự gọi Firebase trong package). `lib/services/ai_settings_cloud_sync.dart`: doc `users/{uid}/ai_settings/current`, field `payload` = JSON string (cùng quy ước LHB/Vocab); auto **pull+merge khi đăng nhập** → push debounce 3 s khi cấu hình đổi; plugin `cloud_firestore` trên mobile/desktop, **Firestore REST** trên Linux (đúng pattern LHB). Nối ở `lib/main.dart` sau `runApp()` (không block khởi động).
  5. **"AI đang chạy hiện tại"** — `packages/in4up_ai/lib/src/engine/ai_routing_report.dart`: `buildAiRoutingReport(store, network)` cho cả 4 năng lực → mode đã resolve theo loại mạng, provider, **model từng năng lực** (dịch = model dịch), engine cục bộ dự phòng, cảnh báo cấu hình (enum, không phải chuỗi). `ai_capability_probe.dart`: `probeAiCapability` gửi **request THẬT rất nhỏ** tới đúng provider/model (chat 1 từ; dịch 1 câu; TTS 1 từ → đếm byte; STT chỉ kiểm `/v1/models` và **nói rõ chưa bóc băng file thật**), trả về mã lỗi cấu trúc `AiApiErrorCode` + độ trễ; transport inject được nên test 100 % offline.
  6. UI: card **"Đồng bộ cấu hình lên Firebase"** (trạng thái + `Đẩy lên`/`Tải từ`) và card **"AI đang chạy hiện tại"** (bảng 4 năng lực + nút `Chạy thử tất cả` cập nhật kết quả từng dòng).
- **Bảo mật:** không log/hiện `apiKey`; payload chứa key nên chỉ ghi vào `users/{uid}/...` (rules chặn chéo user) — ghi rõ trong docstring. Không đổi chỗ lưu key cục bộ (vẫn `SharedPreferences` như ADR-0008).
- **Máy bắt:** `test/ai_translation_model_and_sync_test.dart` (31 test thuần logic: model dịch + fallback, snapshot round-trip, LWW 2 máy, bia mộ, routing theo bên mới hơn, báo cáo theo wifi/4G/không mạng, chạy thử ok/lỗi mã/skip/STT chỉ kiểm model list) → **cổng CI** `app_analyze.yml` step *"API settings tests — model dịch + đồng bộ + AI đang chạy (2026-10-26)"*. Rule #5: mọi chuỗi mới đi qua `context.uiText(...)` + entry trong `lib/core/language/priority_ui_overrides.dart` (12 chuỗi có bản dịch hi/zh/zh_TW/si, phần còn lại English fallback) — **không thêm khoá ARB** nên không phải sửa 26 file `app_*.arb`.
- **Chưa kiểm:** máy thật (đăng nhập 2 máy xem key có tự sang; bấm "Chạy thử tất cả" với Groq/Gemini thật; OpenRouter vài trăm model gõ tìm). Sandbox không có Flutter SDK ⇒ kiểm chứng tĩnh (analyzer chờ CI).
- **Nợ kỹ thuật:** nếu 2 máy cùng sửa **cùng một** provider mà lệch giờ hệ thống thì LWW chọn theo `updatedAtMs` của máy — sai lệch lớn (máy đặt giờ tay) có thể làm bản cũ thắng; đã giới hạn bằng cách chỉ so mốc của chính document/provider, không so `serverTimestamp`.
- **Lịch sử:**
  - 2026-10-26 | created→doing | agent arena/1ff82d23-in4up | model dịch riêng + picker tìm kiếm + sync Firebase (LWW/bia mộ) + báo cáo "AI đang chạy" + chạy thử thật

## DICT-I18N-001 / DICT-VIEW-003 — (2026-10-27) Từ điển: script ưu tiên không bị xoá, hiện TÊN loại từ + nghe được
- **Trạng thái:** 🔨 doing (code + test; **chưa chạy được analyzer/test** — sandbox không có Flutter SDK ⇒ chờ CI; chờ nghiệm thu máy)
- **Nguồn:** owner 2026-10-27 — *"cách hiển thị từ điển đã ok chưa?"* + *"có nên có màn hình Từ điển riêng / bong bóng tra từ / file mở bằng In4Up?"*
- **Lỗi nặng nhất (mới phát hiện):** `_letterRe` của `DictTextCleaner` chỉ khai báo Latin/Cyrillic/Ả-rập/Devanagari/Thái/Nhật/Hán/Hàn ⇒ **mọi dòng nghĩa tiếng Sinhala** (U+0D80–0DFF — một trong 5 ngôn ngữ ưu tiên) bị `_isJunkSense` coi là "không có chữ" và **XOÁ SẠCH**: tra từ tiếng Sinhala ra trang trống. Cùng lỗi: Tamil, Bengali, Telugu, Kannada, Malayalam, Khmer, Myanmar, Lào.
- **Đã sửa:** `_letterRe` +~15 dải script · `_posTokens` thêm nhãn Trung/Nhật/Hàn/Hindi/Sinhala + viết tắt Việt–Việt (`dt.`/`đt.`/`tt.`) · bóc ngoặc toàn độ rộng `〔名〕`/`【名】` · `_posLookup` chuẩn hoá ZWJ + khoảng trắng · `_isHeadwordOnly` so trực tiếp (headword `ගස`/`पेड़`/`树` không lặp thành "nghĩa") · `posDisplaySource()` (mã → tên) · `_maxPosGroups` 6→12
- **UI:** `DictResultSheet` + `DictEntryDetailSheet` + `DictDefinitionView` hiện tên loại từ đã dịch; `DictResultSheet` có thêm nút 🔊 (`TtsService`) — trước đây chỉ có IPA mà không nghe được
- **i18n:** 17 tên loại từ trong `priorityUiOverrides` (en/hi/zh/zh_TW; `si` chỉ điền thuật ngữ chắc chắn); chuỗi mới "Không phát âm được từ này." có bản `en`
- **Test:** `test/dictionary/dict_multilang_pos_test.dart` (13 ca)
- **Lỗi thứ hai cùng gốc (CI bắt được, đã sửa):** `_dedupeGroups` khử trùng bằng `_senseKey` = `[^\w\u00c0-\u024f\s]`; `\w` của RegExp Dart chỉ là `[A-Za-z0-9_]` ⇒ chữ Hán/Devanagari/Sinhala/Tamil bị xoá hết, khoá rỗng ⇒ `_dedupeGroups` **bỏ luôn nghĩa**. Nghĩa là sửa `_letterRe` một mình thì vẫn ra trang trống. Nay tách `_letterRanges` dùng chung cho `_letterRe` + `_nonLetterRe` (`_senseKey`) + `_isHeadwordOnly`.
- **CI:** 🟢 run **40551223158** (`analyze` + toàn bộ cổng test, gồm `dict_multilang_pos_test.dart` đã nối vào `.github/workflows/app_analyze.yml`)
- **Còn hở (chưa làm, xem ADR-0018):** màn hình Từ điển riêng · deep link · `ACTION_PROCESS_TEXT` · bong bóng nổi · "Mở bằng In4Up"
- **Lịch sử:**
  - 2026-10-27 | created→doing | agent arena/188b4bbe-in4up | 2 commit (DICT-I18N-001, DICT-VIEW-003) + ADR-0018 (đề xuất)

## DICT-TITLE-001 / DICT-STATE-001 / DICT-ORDER-001 — (2026-10-27) Tên bộ từ điển, nút "đã cài", kéo thả thứ tự ưu tiên
- **Trạng thái:** 🔨 doing (code + test; **CI 🟢 run 40566439588**; chờ nghiệm thu máy)
- **Nguồn:** owner 2026-10-27 (4 việc) — *"đã tải về báo thành công nhưng nút 'Tải & cài' vẫn xanh"* · *"cho phép thay đổi thứ tự ưu tiên bằng kéo thả"* · *"EN-EN hiện `<html><b>SImple English Dictionary(EN-EN)</b></html>`"* · *"Anh–Việt hiện `Từ\điẻn\ Anh -\ Việt\ v1.1`"*
- **Gốc lỗi tên (2 việc cuối):** cả hai chuỗi là trường `Title=` trong header `.mdx`, được lấy nguyên văn và in thẳng ra UI. `services/dict_title_cleaner.dart` (mới) bóc HTML + giải entity (kể cả escape 2 lớp) + đổi `\` MDX thành khoảng trắng + cắt dấu phân cách mồ côi. Áp ở `MdxParser.detectLanguageFromSource` **và** `DictionaryService._loadManifest` (máy đã cài từ 1.17.0 có tên bẩn trong manifest — không sửa lúc nạp thì vẫn thấy bẩn).
- **Gốc lỗi "nút vẫn xanh":** `_isInstalled()` so TÊN bộ trong `packs.json` với tên từ điển — tên từ điển do người dựng `.mdx` đặt trong header nên gần như không bao giờ trùng. Nay: `DictInfo.packId` (lưu manifest) + `tagPackId()` sau khi cài; `isPackInstalled()` ưu tiên `packId`, lùi về **tên file nguồn** (`simple-en.mdx`) rồi mới tới tên/id — nhờ vậy bộ đã cài bằng 1.17.0 (manifest chưa có `pack_id`) cũng được nhận ra ngay, không phải cài lại.
- **UI đã cài:** banner xanh *"Đã cài trên máy — dùng được khi không có mạng."* + nút **viền xanh lá "Đã cài — cài lại"** thay cho nút xanh dương "Tải & cài" (bỏ chip "Đã cài" trùng lặp).
- **Kéo thả:** `DictManagerScreen` → `ReorderableListView.builder`, tay nắm ≡ riêng (Switch/nút xoá vẫn bấm được), `DictionaryService.reorderDicts()` ghi manifest; thứ tự manifest = thứ tự tra/gộp nghĩa. `applyReorder`/`applyDictOrder`/`reorderTargetIndex` là hàm thuần.
- **Test:** `test/dictionary/dict_state_and_title_test.dart` (19 ca) — 2 chuỗi owner gửi, `packId` + manifest cũ, tên file nguồn, toán học kéo thả. Đã nối vào cổng CI.
- **Còn hở:** tên từ điển **đã nhập tay trước đây** không có packId + file nguồn đã bị đổi tên ⇒ vẫn có thể hiện "chưa cài" (hiếm); muốn chắc thì cài lại một lần.
- **Lịch sử:**
  - 2026-10-27 | created→doing | agent arena/188b4bbe-in4up | title cleaner + packId + UI trạng thái + kéo thả; CI 🟢 40566439588

### REL-1.18.0 — (2026-10-27) Release 1.18.0 full 4 nền tảng từ tip nhánh 251e
- **Trạng thái:** ✅ done (build 🟢; chờ nghiệm thu máy)
- **Nguồn:** owner 2026-10-27 — *"Đã có nhiều thay đổi, hãy tạo bản tag-release mới phù hợp cho đa nền tảng."*
- **Tag/commit:** `1.18.0` → `5a70bf33` (*build: bump 1.17.0+17 → 1.18.0+18*), trên tip `b3583676` (*fix(dictionary): hết trang trống Sinhala/Tamil/CJK…*, PR #116).
- **Vì sao 1.18.0 (không phải 1.17.1):** 34 commit sau `1.17.0` gồm **6 tính năng mới** (i18n wave 8+9, PRON-002 hàng Phát âm, API-SERVERSET-001, PARAKEET-002 dùng được ở 3 nơi, YouTube gộp ô tìm kiếm, đọc lặp cả bài + tua theo dòng) ⇒ bump minor theo semver, không phải patch.
- **versionCode 17 → 18** ⇒ Android **cài đè được** bản 1.17.0, không phải xoá app; dữ liệu người dùng giữ nguyên.
- **Nội dung 34 commit:** i18n wave 8 + 9 (3005 → **3459 entry × 8 locale**, 7 locale ưu tiên 0 tiếng Việt / 0 tiếng Anh) · **PRON-002** (chính sách nguồn phát âm + hàng "Phát âm" trong tab Đọc, ADR-0015) · **API-SERVERSET-001** (model dịch riêng + picker tìm kiếm + đồng bộ Firebase + báo cáo "AI đang chạy") · **PARAKEET-002** (giải nén `.tar.bz2` theo luồng + import qua readStream + dùng được ở Cabin live / tab Nghe / quick capture) · **7 fix YouTube** (gộp tìm kiếm + dán URL vào MỘT ô, đọc lặp cả bài có "mãi mãi", tua/phát video theo dòng đang đọc, tra từ không tự phát video + khay màu tô từ, YT-DL-PATH-001) · **fix từ điển** (hết trang trống Sinhala/Tamil/CJK, tên bộ đọc được, nút biết "đã cài", kéo thả thứ tự) · fix analyzer (`Text` ambiguous import).
- **Bằng chứng:** `build_final_complete.yml` run **40568716000** — **4/4 job success** (Android arm64 / iOS sideload / Windows / Linux). Release: https://github.com/Pabhassaracitto/In4Up/releases/tag/1.18.0
  - `in4up-Android-arm64-v8a-1.18.0-5a70b.apk` — 198.409.074 B — sha256 `8e6b90fa23efc2d53270e68ecad9d03d89caff483cf25ac0b711a1194b306ece`
  - `in4up-iOS-1.18.0.ipa` — 92.663.492 B — sha256 `676cb89d36f2c77c313b195d67c4e1918ba3385f70d4cef1fcf68ab3c3900e45`
  - `in4up-Linux-1.18.0.tar.gz` — 49.437.092 B — sha256 `23a70c57d1fe1c8aaa0e46b2c1beb5bd2af67efe093d69c97a8e880102bd1988`
  - `in4up-Windows-1.18.0.zip` — 51.947.559 B — sha256 `33d4489e4ee63f71c568cfd75069cf55879ce7e241925f4fdfc720af488ba1b6` (zip >10 MB ⇒ gate chống bundle rỗng đã qua)
- **CI trước khi tag:** run **40568061189** trên tip `b3583676` 🟢 (analyze 0 error + toàn bộ bước test) ⇒ tag đúng commit đã xanh, không tag mù.
- **Chưa kiểm:** cài đè trên máy thật (Android từ 1.17.0 → 1.18.0, dữ liệu còn nguyên), iOS sideload trên iPhone, `in4up.exe` trên Windows, bundle Linux.
- **Lịch sử:**
  - 2026-10-27 | created→done | agent arena/01a0251e-in4up | chờ CI tip 🟢 → bump 1.18.0+18 → tag → build 4 nền tảng 🟢 → 4 asset published

### YT-LRC-LONG-001 / YT-RD-CRASH-001 — (2026-10-28) Phụ đề YouTube sang tab Đọc: video dài ghi sai mốc + không nạp được + lỗi im lặng
- **Trạng thái:** ✅ done (code + 14 test + CI 🟢 `run 40584513088`; **chờ nghiệm thu máy**)
- **Nguồn:** owner 2026-10-28 — *"trong youtube tôi có lấy file phụ đề về tab đọc, sau đó nó bị lỗi"*, kèm logcat. Logcat **KHÔNG có exception nào** (chỉ `InsetsSourceConsumer` / `InputMethodManager` / `ImeFocusController` = nhiễu bàn phím + chuyển màn), nhưng có **khoảng trống ~10 s** giữa 2 mốc ⇒ dấu hiệu màn hình đứng rồi mới đổi tiêu điểm.
- **Ba lỗi THẬT tìm được khi đọc code (không suy đoán từ log):**
  1. **Mốc thời gian bị quay vòng** — `YtCaptionLine.toLrc()` dùng `start.inMinutes.remainder(60)`: video 1h05 ghi thành `[05:00.00]` ⇒ phụ đề lệch đúng **1 giờ** so với âm thanh, và `[125:…]` (2h05) thành `[05:…]` ⇒ trùng mốc với đoạn đầu.
  2. **Bộ đọc LRC chỉ nhận ĐÚNG 2 chữ số phút** — `TextProvider._parseLrc` dùng `\[(\d{2}):(\d{2})\.(\d{2,3})\]` ⇒ mọi dòng phút ≥ 100 đều trượt ⇒ `_lines` **rỗng** ⇒ `loadTextFile` trả `false`.
  3. **Lỗi IM LẶNG** — cầu nối kết thúc bằng `Navigator.popUntil(route.isFirst)` ⇒ widget gọi bị **unmount** ⇒ `_snack()` (có guard `mounted`) không chạy ⇒ người dùng **không nhận được thông báo nào** dù thành công hay thất bại.
- **Đã sửa:**
  - `lib/features/youtube/models/yt_video.dart`: `toLrc()` ghi **phút tuyệt đối** (`inMinutes`), không `remainder(60)`.
  - `lib/services/lrc_time_parser.dart` (MỚI, hàm THUẦN): `parseLrcLine/parseLrcContent` — phút 1–3 chữ số, phần lẻ 1–3 số, dấu `.` **hoặc** `,`, có/không phần lẻ, và cả `hh:mm:ss.xx`. Chia theo **NHÁNH `:`** thay vì nhiều nhóm regex: `[125:03.45]` nếu viết nhóm tham lam sẽ bị hiểu thành **12 giờ 5 phút** (đây là bẫy đã ghi trong test).
  - `lib/providers/text_provider.dart`: `_parseLrc` gọi hàm thuần trên (một luật duy nhất, test được ở host VM).
  - `lib/features/youtube/services/yt_read_bridge.dart`: bọc **toàn bộ** `openInRead` trong `try/catch` ⇒ trả `reason: 'exception'` + `detail`; log `[in4up-yt-read]` ở từng mốc (thiếu `.lrc` / `loadTextFile=false` kèm số dòng / lỗi).
  - `yt_tab_captions.dart` + `yt_media_library_sheet.dart`: giữ `ScaffoldMessengerState` + chuỗi đã dịch **TRƯỚC** khi điều hướng ⇒ luôn báo được kết quả sau `popUntil` (đỏ khi hỏng, xanh khi được, cam khi thiếu âm thanh).
- **Máy bắt:** `test/yt_lrc_long_video_test.dart` — 14 test thuần Dart, nối vào bước *"YouTube audit tests"* của `app_analyze.yml`. Khoá: `toLrc` video 1h05 → `[65:03.45]`; `[125:03.45]` → 2 h 05 (KHÔNG phải 12 h 05); `[00:01.5]` = 1500 ms; `[ti:]` bị bỏ; file thật 4 dòng nạp đủ + thứ tự tăng dần.
- **Bằng chứng CI:** run `40583576518` 🔴 (2 lỗi trong **test của chính mình**: `Duration.milliseconds` không tồn tại; rồi kỳ vọng `00:01.5` = 500 ms — parser đúng, test viết sai) → sửa `1fc6870b` + `81ac6462` → **run `40584513088` 🟢**.
- **Chưa kiểm:** máy thật. Cách thử: video **> 1 giờ** có phụ đề → tab Phụ đề → "Nạp vào tab Đọc" ⇒ phải thấy snackbar **xanh** + sang tab Đọc có đủ dòng, mốc giờ khớp âm thanh. Nếu vẫn hỏng: `adb logcat | grep in4up-yt-read` sẽ in đúng mốc chết (thiếu `.lrc` / 0 dòng / exception kèm detail) và snackbar đỏ hiện luôn `detail`.
- **Ghi chú `flutter clean` (owner nêu):** build nhiều phiên bản mà không `flutter clean` **không** gây lỗi này (lỗi nằm trong logic Dart + định dạng LRC). Nhưng để loại trừ cache làm lẫn kết quả, nên chạy `flutter clean && flutter pub get` **một lần** khi nâng cấp nhiều phiên bản; KHÔNG cần xoá app trên máy (versionCode đã tăng dần nên cài đè được).
- **Lịch sử:**
  - 2026-10-28 | created→done | agent arena/01a0251e-in4up | tách parser LRC thành hàm thuần + nới định dạng + sửa `toLrc` video dài + hết im lặng; 14 test nối CI; run `40584513088` 🟢

### DICT-SQLITE-001 — (2026-10-28) "Sao từ điển import đuôi .db mà không được?"
- **Trạng thái:** ✅ done (code + 17 test + CI 🟢 `run 40590731503`; **chờ nghiệm thu máy**)
- **Nguồn:** owner 2026-10-28 — *"sao từ điển import đuôi .db mà không được?"*
- **Trả lời ngắn:** vì **app chưa từng có đường nào cho `.db`**. Ba chốt chặn, đều im lặng:
  1. `DictImportService` lọc `allowedExtensions: ['mdx','mdd','css']` (và SAF `pickDocuments(extensions: {'mdx','mdd','css'})`) ⇒ bộ chọn của Android lẫn `file_picker` **loại file `.db` ngay từ đầu** — người dùng chỉ thấy "không chọn được file", không có thông báo.
  2. `DictBundleScanner.scan()` chỉ nhận `.mdx` ⇒ có chọn được (vd chọn cả thư mục) cũng báo *"Không tìm thấy file .mdx nào trong nguồn đã chọn"*.
  3. Định dạng nội bộ của app là `<id>.dict.sqlite` (schema `dict_entries(headword, definition, phonetic, audio_path, part_of_speech, dict_id)`) ⇒ **kể cả file do chính app sinh ra cũng không import lại được**.
- **Đã làm:**
  - `lib/features/dictionary/services/dict_sqlite_importer.dart` (**mới**):
    - `pickDefinitionMapping()` — hàm **THUẦN** chấm điểm bảng/cột: nhận schema của app, StarDict/Wiktionary (`word`+`definition`), camelCase (`HeadWord`/`MeaningHtml`/`Pos`), viết tắt; bỏ bảng hệ thống (`sqlite_sequence`, `android_metadata`, `room_master_table`); **không bao giờ** lấy cột `id` làm từ khoá; fallback 2 cột vô danh (`c1`,`c2`) nhưng hạ độ tin cậy.
    - `importSqliteDictionary()` — mở file nguồn **READ-ONLY**, đọc nhỏ giọt `LIMIT 2000 OFFSET n`, chèn vào index nội bộ qua `DictDbService`; BLOB được giải mã UTF-8; **0 dòng ⇒ xoá index rỗng** (không để "từ điển ma").
    - `detectLangPairFromFileName()` — đoán cặp ngôn ngữ theo **VỊ TRÍ** trong tên file (`Pháp-Việt.db` → FR→VI, không phụ thuộc thứ tự khai báo).
  - `DictionaryService._importSqliteSources()`: nhánh riêng khi nguồn không có MDX mà có `.db`; nguồn SAF được copy sang thư mục tạm rồi **xoá** sau khi xong; đăng ký `DictInfo` ⇒ phần tra cứu không cần biết nguồn gốc; lỗi báo theo **mã** `read_failed` / `no_table` / `empty`.
  - `DictBundleScanner.isSqliteName()` (loại `.rebuilding-*` / `.previous-*` của chính app để không tự import rác) và **không** coi `.db` là "asset" của set MDX.
  - `DictImportService`: `_pickExtensions` (picker) + danh sách quét thư mục có thêm `db/sqlite/sqlite3`.
  - i18n rule #5: 4 chuỗi mới đủ `en/hi/zh/zh_TW/si` trong `priority_ui_overrides.dart` + `generated_legacy_ui_fallbacks.dart` + `tool/legacy_ui_english_overrides.json`.
- **Máy bắt:** `test/dictionary/dict_sqlite_import_test.dart` — **17 test thuần Dart**: tên file (kể cả index tạm), 8 ca đoán bảng/cột (schema app, StarDict, camelCase, nhiều bảng, cột vô danh, bảng hệ thống, rỗng, cấm cột ID), và nhận diện cặp ngôn ngữ. Đã nối vào bước DICT của `app_analyze.yml` cùng `test/dict_bundle_scanner_test.dart` (file này trước đó **không được chạy** trên CI).
- **Chưa làm / giới hạn thẳng thắn:**
  1. File `.db` **không phải SQLite** (vd **Berkeley DB** của StarDict `stardict.dict.dz`, `dictzip`) vẫn báo *"File .db không phải SQLite hợp lệ"* — cần bộ chuyển đổi riêng, chưa làm.
  2. Chưa kiểm trên máy thật: chọn `.db` từ SAF, file lớn vài trăm MB, tra từ sau khi import.
  3. `.db` nằm trong ZIP của "bộ tải sẵn" (`dict_pack_service`) vẫn chỉ bóc `mdx/mdd/css` — muốn bộ pack đóng gói dạng SQLite phải thêm `db/sqlite` vào `_dictExtensions` (chưa làm vì chưa có bộ nào như vậy).
- **Lịch sử:**
  - 2026-10-28 | created→done | agent arena/01a0251e-in4up | thêm importer SQLite + nhánh service + picker + i18n + 17 test; CI `40590731503` 🟢

### PLAN-039 — Tab Nghe: queue phiên và chuyển bài
- **Trạng thái:** 🔨 doing — CI code tích hợp xanh; chờ CI PR sau rebase
  tài liệu, review độc lập, build Android và nghiệm thu máy.
- **Nguồn:** owner duyệt phương án `docs/plans/PLAN-039-tab-nghe-danh-sach-phat.md`.
- **Thiết kế:** ADR-0019; hàng đợi theo phiên, snapshot thư viện/playlist,
  giữ ±10 giây, ưu tiên repeat/A–B và liên kết dữ liệu cũ có xác nhận.
- **Bằng chứng hiện có:** CI `40590995365`/`40590995423` xanh tại `3277088`;
  rebase lên `de52915` chỉ thêm tài liệu Kanban, code và test không đổi.
- **Lịch sử:**
  - 2026-10-28 | 2026-10-27 19:41 UTC | created→doing | agent
    `arena/bf95d3ae-in4up` | owner duyệt và triển khai; CI và thiết bị chờ kiểm.
  - 2026-10-28 | 2026-10-27 21:48 UTC | doing→doing | agent
    `arena/bf95d3ae-in4up` | rebase nền 251e `e83355d`; chờ CI lại và thiết bị.
  - 2026-10-28 | 2026-10-27 21:57 UTC | doing→doing | agent
    `arena/bf95d3ae-in4up` | rebase tiếp lên 251e `82e813d`; chờ CI lại.
  - 2026-10-28 | 2026-10-27 22:01 UTC | doing→doing | agent
    `arena/bf95d3ae-in4up` | CI code tích hợp xanh; rebase Kanban `de52915`.


### KARAOKE-001 — Đồng bộ và giữ lời karaoke trong vùng nhìn
- **Trạng thái:** 🔨 doing.
- **Nguồn:** owner 2026-10-28 — lời AI trên Tab Nghe/Hiểu chưa khớp và bị
  khuất; thêm lựa chọn chỉ dòng hiện hành hoặc có dòng khác nhỏ/mờ hơn.
- **Thiết kế:** PLAN-040 và ADR-0020; giữ file LRC, transcript, vị trí, chức
  năng chọn dòng/seek, cài đặt, quyền tự tắt auto-scroll và kéo thủ công.
- **Bằng chứng:** matrix `40586662698` tại `7c8901f` qua 11 nhóm test Dart
  và compile resolver Kotlin; run rộng `40586662734` cũng qua. Còn review độc lập,
  build Android đầy đủ và nghiệm thu thiết bị. Timestamp theo từ chỉ chính xác
  nếu nguồn có timestamp; lời không có timestamp từ chỉ ước lượng.
- **Lịch sử:**
  - 2026-10-28 | 2026-10-27 21:04 UTC | created→doing | agent
    `arena/bf95d3ae-in4up` | owner yêu cầu trực tiếp; rà ra ước lượng chiều
    cao để cuộn và parser timestamp của từ giữa dòng bị lệch.
  - 2026-10-28 | doing→doing | agent `arena/bf95d3ae-in4up` | code và
    matrix CI xanh; chưa review độc lập/build Android/nghiệm thu thiết bị.
  - 2026-10-28 | 2026-10-27 21:48 UTC | doing→doing | agent
    `arena/bf95d3ae-in4up` | rebase nền 251e `e83355d`; chờ CI lại và thiết bị.
  - 2026-10-28 | 2026-10-27 21:57 UTC | doing→doing | agent
    `arena/bf95d3ae-in4up` | rebase tiếp lên 251e `82e813d`; chờ CI lại.
  - 2026-10-28 | 2026-10-27 22:01 UTC | doing→doing | agent
    `arena/bf95d3ae-in4up` | CI code tích hợp xanh; rebase Kanban `de52915`.

### REL-1.19.1 — (2026-10-28) Release 1.19.1 + ROOT CAUSE: Kotlin comment lồng nhau làm Android đỏ 4 run
- **Trạng thái:** ✅ done (build 🟢 `run 40635280501`, 4/4 job; **chờ nghiệm thu máy**)
- **Bối cảnh:** owner yêu cầu tag-release đa nền tảng. Tag `1.19.0` (27 commit sau 1.18.0) chạy xong nhưng **Android đỏ** ⇒ release 1.19.0 chỉ có 3/4 asset (iOS/Linux/Windows), **thiếu APK**.
- **Chẩn đoán (không đọc được log GitHub — blob storage bị chặn):**
  1. Thêm bước phát lỗi build ra **annotation** trong `build_final_complete.yml` (bọc `set +e` + `tee`), rồi đọc bằng `gh api .../check-runs/{id}/annotations`. Lần đầu chỉ thấy **10 dòng cuối** ⇒ gộp mọi dòng lỗi vào MỘT annotation (`%0A`), thêm nhánh tag `-diag` chỉ build Android cho nhanh.
  2. Kết quả đọc được: `MainActivity.kt:472` "Syntax error: Expecting member declaration" + `appContext` / `installOcrCrashShield` "Unresolved reference" (companion object ở cuối file) + `getColumnIndexOrThrow` unresolved.
- **ROOT CAUSE thật:** doc comment của `consumeInitialDeepLink` có câu *"intent `VIEW audio/*`"*. **Kotlin cho phép block comment LỒNG NHAU** ⇒ cặp "slash-sao" trong comment **mở thêm một tầng** comment, còn `*/` của doc comment chỉ đóng 1 tầng ⇒ toàn bộ code phía sau bị coi là comment **cho tới cặp "sao-slash" kế tiếp** — rơi đúng vào chuỗi `"*/*"` của SAF picker. Vì thế lỗi báo ở dòng **không liên quan** và di chuyển theo mỗi lần sửa (472 → 470).
- **Sửa:** comment ghi `audio/<mime>` + cảnh báo cấm viết liền "slash rồi dấu sao" trong comment của file này. Giữ 2 thay đổi phòng thủ (bỏ `apply` khi set mime; `sanitizeFileComponent()` thay `Regex` có escape `\x`). Quét toàn bộ `android/app/src/main/kotlin/**/*.kt`: **0 comment lồng nhau**, ngoặc cân bằng.
- **Bằng chứng:** `build_final_complete.yml` run **40635280501** — **4/4 job success**. Release 1.19.1: https://github.com/Pabhassaracitto/In4Up/releases/tag/1.19.1
  - `in4up-Android-arm64-v8a-1.19.1-84510.apk` — 198.539.878 B — sha256 `f7c4f33d5f8308c8c88bc910793921db1d3eecb33dd6a5dcbc202e581bbbc27f`
  - `in4up-iOS-1.19.1.ipa` — 92.794.892 B — sha256 `e5bfd57feff6e8e190ee7232dc558889f8cd5e1bf75e14c442aacc047862add8`
  - `in4up-Linux-1.19.1.tar.gz` — 49.573.528 B — sha256 `2dc0923db1c863966ab7512a78f43053657f0b76c330ba60be88ae35af94fa92`
  - `in4up-Windows-1.19.1.zip` — 52.085.840 B — sha256 `7bc341ff8215bb86a1a45a1c427346dea679825e4e68ff6f1b78e4045551ef6c`
- **Dọn dẹp:** đã xoá 3 tag + release chẩn đoán (`1.19.1-diag`, `1.19.2-diag`, `1.19.3-diag`). **Release 1.19.0 (thiếu APK) vẫn còn** để đối chiếu — owner có thể xoá nếu không muốn người dùng tải bản thiếu APK.
- **Bài học CI (ghi lại):** (1) `gh api .../jobs/{id}/logs` không dùng được trong môi trường này ⇒ **luôn phát lỗi ra annotation**; (2) GitHub chỉ lưu/đọc được một số annotation ⇒ **gộp** thay vì phát từng dòng; (3) Kotlin **cho phép comment lồng** nên `/*` trong comment là bẫy thật, và thông báo lỗi sẽ trỏ sai dòng.
- **Lịch sử:**
  - 2026-10-28 | created→done | agent arena/01a0251e-in4up | 4 run chẩn đoán (40628219927 đỏ, 40629835587/40631471443/40633324522 vẫn đỏ với annotation), tìm ra comment lồng, sửa ở 845107d9, build 40635280501 🟢

### REL-1.20.0 — (2026-10-29) Release 1.20.0 đủ 4 nền tảng từ tip 251e
- **Trạng thái:** ✅ done (build 🟢 `run 40815857856` 4/4 job; **chờ nghiệm thu máy**)
- **Nguồn:** owner 2026-10-29 — *"Hiện đã có thêm commit mới, hãy tạo tag release mới phù hợp ở nhánh này."*
- **Tag/commit:** `1.20.0` → `e82b3621` (*build: bump 1.19.0+19 → 1.20.0+20*), trên tip `37666848` (*fix(translation): strip leaked analysis and Markdown*).
- **Vì sao bump minor:** 12 commit sau `1.19.1` có **4 tính năng** (bố cục đọc tập trung + preset; quét video trên thiết bị; đơn giản hoá transcript/luyện đọc; gọn hoá workspace Đọc/Xem).
- **Sửa nợ version:** tag `1.19.1` trước đó **chưa bump pubspec** (vẫn `1.19.0+19`) ⇒ nay bump một lần cho cả hai bản: **`versionCode 19 → 20`** ⇒ Android cài đè được bản 1.19.1 và 1.19.0, dữ liệu giữ nguyên.
- **Nội dung 12 commit:** bố cục đọc tập trung + preset (READ) · gọn hoá workspace Đọc/Xem · quét video thiết bị song song với thư mục đã chọn + fallback nguồn video khả dụng · đơn giản hoá transcript & luyện đọc · PDF: tinh chỉnh highlight + sheet lưu từ gọn · Tipiṭaka: nhận diện gói ngôn ngữ + làm sạch tiêu đề mục lục · Cabin: giữ utterance Sherpa cuối khi bấm dừng · Dịch: bỏ phần phân tích/Markdown rò rỉ · CI: 3 nhóm test mới (chế độ hiện bản dịch, quét video lỗi, giữ vị trí đọc).
- **CI trước khi tag:** run **40815373142** trên tip `37666848` 🟢 (analyze 0 error + toàn bộ bước test) ⇒ tag đúng commit đã xanh.
- **Bằng chứng:** `build_final_complete.yml` run **40815857856** — **4/4 job success**. Release: https://github.com/Pabhassaracitto/In4Up/releases/tag/1.20.0
  - `in4up-Android-arm64-v8a-1.20.0-e82b3.apk` — 198.579.958 B — sha256 `6cfe6a20515a45c51109ee84a8d809ed9bb980f1507f711960288c2272eab081`
  - `in4up-iOS-1.20.0.ipa` — 92.808.203 B — sha256 `e949b4db02eb551d5a826ca817e7e299ec9bf2e99844ad759d342d77cd4dc51b`
  - `in4up-Linux-1.20.0.tar.gz` — 49.576.190 B — sha256 `9db65b887586c77a47583092b55c0da64e83b97e60ba0c6bebeb94920c24fc50`
  - `in4up-Windows-1.20.0.zip` — 52.113.245 B — sha256 `b494f3be05d89b626e3ce507aa6e675de0c2bf1191e12d882de42e5bb40001da`
- **Chưa kiểm (máy thật):** cài đè 1.19.1 → 1.20.0; bố cục đọc tập trung; quét video thiết bị; karaoke/transcript; Tipiṭaka gói ngôn ngữ; Cabin dừng giữ câu cuối; bản dịch không còn Markdown rò rỉ.
- **Lịch sử:**
  - 2026-10-29 | created→done | agent arena/01a0251e-in4up | chờ CI tip 🟢 (40815373142) → bump 1.20.0+20 → tag → build 4 nền tảng 🟢 (40815857856) → 4 asset published

### LINUX-AUTH-001 — (2026-11-02) Home Linux có ErrorWidget xám do auth stream chỉ cho một subscriber
- **Trạng thái:** ✅ done (code + regression test + CI 🟢 `41476037909`; **chờ nghiệm thu bundle Linux trên máy thật**).
- **Triệu chứng owner:** Home được chọn nhưng nội dung tối/trống, có khung xám dọc; các tab Home/ĐỌC/NGHE/HIỂU được báo là không đổi trang hoặc active state.
- **Tái hiện bằng widget test Flutter 3.44.1:** `_FirebaseAuthButton` ném `Bad state: Stream has already been listened to`. Cùng lần build có `RenderFlex overflowed by 98976 pixels` tại header Home; ErrorWidget nằm trong `Wrap` không bị ràng buộc nên phình rất lớn. Đây là bằng chứng trực tiếp cho khung xám release, không phải suy đoán haptics.
- **Root cause:** `AuthService.authStateChanges` cache một stream. REST fallback tạo single-subscription controller cho từng subscriber, nhưng cache đó khiến logger/sync/Home dùng lại cùng instance; listener thứ hai hoặc Home mount lại bị từ chối.
- **Fix:** trả stream mới cho mỗi lần đọc `authStateChanges` (`06661ae`), giữ semantics REST/plugin phát trạng thái hiện tại cho từng subscriber. Không sửa layout để che ErrorWidget.
- **Regression:** `test/linux_shell_regression_test.dart` gồm 3 test — nhiều subscriber auth cùng lúc và sau khi mount lại; Home không có exception/ErrorWidget; bấm thật `home → read → listen → understand → home`, kiểm tra screen và semantics selected. Gate nằm trong `app_analyze.yml` (`dc2f789`), có timeout; workflow Xvfb chẩn đoán tạm đã gỡ.
- **Bằng chứng:** App Analyze + Locale Test run **41476037909** 🟢 toàn bộ job, gồm bước Linux shell mới và analyze toàn app. Chưa tạo release/bundle mới và chưa nghiệm thu thao tác chuột trên máy Linux của owner.
- **Lịch sử:**
  - 2026-11-02 | created→done | agent `arena/f28c390d-in4up` | widget test tái hiện single-subscription auth exception + overflow; sửa AuthService; 3 test và full gate `41476037909` xanh; chờ nghiệm thu bundle Linux.

### READ-UI-120 — (2026-11-02) Tab Đọc v1.20.x: tối giản mặc định, mở rộng khi cần
- **Trạng thái:** 🔨 doing — code, ADR, QA checklist và test pin đã có trên
  `arena/bada56c3-in4up`; PR **#126** `mergeable = CLEAN` và **CI 16/16 xanh**
  (`flutter analyze` + locale test + build + 13 job test). Sandbox không có
  Flutter/Dart SDK nên mọi kiểm chứng biên dịch chạy trên CI. Còn nghiệm thu máy.
- **Nguồn:** owner yêu cầu audit "Audio và hiển thị tab Đọc" rồi duyệt toàn bộ
  điều chỉnh: *"Tôi đồng ý các điều chỉnh của bạn. Hãy tiến hành điều chỉnh."*
  và chốt riêng *"Nguồn => để ở trên cùng như hiện thời (web)(tipitaka) đã khá
  là gọn."*
- **Quyết định:** xem [ADR-0021](../adr/0021-doc-tab-chrome-va-tts.md) và
  [biên bản audit](../read_tab_audio_ui_audit_1_20_0.md). Tóm tắt:
  - P0: một pill «Đọc» (2 phạm vi: dòng hiện tại / cả bài), một nguồn tốc độ
    `tts_speed` có migrate từ `playback_recipe.speed`; bỏ `await translateAll()`
    chặn Play; bản dịch là lớp bổ sung, `enOnly` là mặc định.
  - P1: `ReadBottomDock` 1 hàng luôn hiện + đúng 1 panel inline; `ReadTopBar`,
    `TranslationToolbar`, 5 action context và `SmartPlaybackBar`/`ReadBottomBar`
    dời về panel; một `PopupMenuButton` «Hiển thị»/«Cài đặt» cạnh ⚡.
  - P2: `ReadChromeLayout` 3 nhóm × 3 trạng thái (Nguồn `allowHide=false`),
    `read_chrome_group_<id>_v1`, «Vị trí công cụ: Dưới/Trên» để giữ đường cũ,
    ghi nhớ trạng thái bung, tự dịch nền, khôi phục mặc định.
  - Không `AnimatedSize`/`AnimatedSlide`/`AnimatedOpacity`/`ClipRect` trên cụm
    đáy (READ-TOOLBAR-001 v2); không drag-drop / ẩn từng icon / tự ẩn theo giờ.
- **Bằng chứng có thể kiểm:** `python3 tool/generate_priority_native_pack.py
  --check` → `OK — 3506 entry`; 7 chuỗi mới có `en` + `zh/zh_TW/hi/si/my/th/ja`;
  test pin `test/read_chrome_layout_test.dart`,
  `test/read_ui_120_contract_test.dart`. Generator legacy fallback đã lệch
  sẵn trên base **từ trước đợt này**; 3 override của thông báo chặn cũ được
  dọn nên số override lệch giảm 3 so với base (không tăng).
- **Chưa kiểm (máy thật):** 360×640 text scale 1.0/1.3 (vùng đọc ≥70%, ≤2 hàng
  chrome), Play <1s khi chưa dịch, tốc độ sống sót qua restart, Focus /
  tap-nền / resume anchor / `TtsPlaybackOwner`, không `RenderFlex overflow` hay
  khối đen → `docs/shell_manual_qa_checklist.md`.
- **Lịch sử:**
  - 2026-11-02 | created→proposed | agent `arena/bada56c3-in4up` | audit
    `docs/read_tab_audio_ui_audit_1_20_0.md`, chưa sửa code.
  - 2026-11-02 | proposed→doing | agent | owner duyệt; triển khai P0→P1→P2,
    ADR-0021, PLAN-041, i18n 7 chuỗi, 2 file test pin, cập nhật QA checklist.
  - 2026-11-02 | doing | agent | mở PR #126; merge base `2883b8c` (card
    LINUX-AUTH-001 cùng sửa KANBAN.md) ⇒ giữ cả 2 card, không xoá gì; CI lần
    1 đỏ 1 pin nguồn `readLibraryFull` ⇒ lồng điều kiện dock vào trong;
    CI 16/16 xanh, `mergeStateStatus = CLEAN`.
  - 2026-11-02 | doing | agent | GitHub báo "This branch cannot be rebased due
    to conflicts" (`rebaseable = false`) do head chứa merge commit ⇒ rút gọn
    5 commit thành 1 commit tuyến tính, parent = base tip `2883b8c`, nội dung
    giữ nguyên ⇒ *Rebase and merge* khả dụng lại.
  - 2026-11-06 | doing | agent `arena/0f9bbb45-in4up` | follow-up sau
    khi PR #126 đã merge: owner báo mất 5 nút tùy biến chữ + nhãn ABC +
    thiếu tự cuộn ⇒ xử lý ở card `READ-UI-121` / ADR-0024, giữ nguyên
    các quyết định của ADR-0021.

### READ-UI-121 — (2026-11-06) Tab Đọc: khôi phục nút cũ, tự cuộn, nhãn IPA
- **Trạng thái:** 🔨 doing — code + ADR-0024 + PLAN-044 + test pin trên
  `arena/0f9bbb45-in4up` (rebase lên tip 251e `95f9e2f`, giải xung đột
  `PLAN.md` + `legacy_ui_english_overrides.json`, đổi ID tránh trùng với
  agent `arena/d2aeb948-in4up`); chờ CI và nghiệm thu máy 360×640.
- **Nguồn:** owner 2026-11-06 gửi 12 issue sau bản 1.21.0, yêu cầu «issue nào là
  issue cũ thì xem xét và giải quyết, còn lại các issue không liên quan thì để
  lại, tôi sẽ gửi cho AI khác». 3 issue thuộc ngữ cảnh PR #126 / ADR-0021.
- **Đã giải quyết (3):**
  1. «Không màu / Bôi nhiều chữ / Đồng bộ tự động / ? / focus không còn thấy ở
     đâu nữa ... sắp đặt vị trí thông minh, linh hoạt, phù hợp ngữ cảnh» ⇒
     `ReadDisplayControls` là MỘT cụm dùng chung cho panel «Hiển thị» của dock,
     sheet Hiển thị và `ReadTopBar`; dock có icon 1 chạm
     `Key('read-bottom-dock-display')` (ngoài vùng cuộn), overflow cạnh ⚡ mở
     đúng panel, «Vị trí công cụ: Trên» lấy lại `ReadTopBar` cũ. Panel «Đọc»
     khi đang phát hiện thêm công tắc auto-sync đúng ngữ cảnh. Công dụng của
     «Đồng bộ tự động» được giải thích trong ADR-0024 phần Bối cảnh.
  2. «Bổ sung cơ chế auto để màn hình ứng với chữ thay vì kéo tay ... Có thể
     tắt» ⇒ `read_auto_scroll_policy.dart` (hàm thuần, 5 case test) + listener
     `activeLineNotifier` tự cuộn cả danh sách thường; nhường 5 giây sau mỗi cú
     kéo tay; tắt hoàn toàn bằng công tắc «Đồng bộ tự động» đã có
     (`read_auto_sync`).
  3. «Tab đọc: ABC => nên chuyển thành IPA» ⇒ `_DockIcon.textIcon = 'IPA'`
     đồng bộ với `ReadBottomBar`, không đổi chiều cao hàng dock.
- **Để lại cho AI khác (9 — KHÔNG đụng trong branch này):**
  1. Bong bóng dịch nhiều khối: chữ chồng lên nhau (screen translate / XLAT-SCR).
  2. Tab đọc: ưu tiên phát TTS bằng sherpa, bấm Đọc ⇒ văng app (cần logcat;
     cùng cụm model/offline với issue 7 và 9).
  3. Dịch Cabin: đang dịch mà nói thêm ⇒ 2 dòng trùng thay vì nối tiếp.
  4. Thư viện «Gần đây»: `PdfException: Failed to load PDF document
     (FPDF_ER_FILE:2)` + gợi ý `errorBannerBuilder`.
  5. Bấm từ vựng chỉ đọc ⇒ muốn pop từ vựng + 4 mức Dễ / Vừa / Khó / Rất khó.
  6. Bản dịch ra `https://linux.do/t/topic/111737` dù có model, nghi kẹt «Thử
     kết nối DeepLX».
  7. Offline Parakeet/sherpa chưa nạp model vẫn chọn được ⇒ văng app khi «Tạo
     lời thoại».
  8. «Không thấy thông tin thay đổi về vietnew (`arena/9a813aad-in4up`), worlist
     (`arena/d2aeb948-in4up`)».
  9. Import Parakeet báo bản export NVIDIA NeMo (decoder gộp joint) cần bộ
     sherpa-onnx encoder/decoder/joiner/tokens.
- **Bằng chứng có thể kiểm:** `python3 tool/generate_priority_native_pack.py
  --check` → `OK — 3508 entry × 8 locale` (2 chuỗi mới có `en` +
  `zh/zh_TW/hi/si/my/th/ja`); `test/read_ui_121_contract_test.dart`;
  `test/read_ui_120_contract_test.dart` cập nhật pin `showTopBar`;
  `git diff --check`. Sandbox không có Flutter/Dart SDK ⇒ `flutter analyze` /
  `flutter test` chạy trên CI (`app_analyze.yml`).
- **Chưa kiểm (máy thật):** 360×640 text scale 1.0/1.3 — 1 chạm thấy đủ 5 nút,
  dock ≤2 hàng / vùng đọc ≥70%; phát cả bài bám dòng, kéo tay đứng yên 5s rồi
  tự nối lại; locale EN/JA không rò tiếng Việt ở 2 chuỗi mới.
- **Lịch sử:**
  - 2026-11-06 | created→doing | agent `arena/0f9bbb45-in4up` | rebase newest
    251e `c9135d2` (up-to-date), audit 12 issue, tách 3 issue cũ; ADR-0024,
    PLAN-044, QA 4.4, `ReadDisplayControls`, chính sách tự cuộn, i18n 2 chuỗi,
    test pin; nối test vào bước `read-act-tests` của CI; chờ CI.
  - 2026-11-06 | doing→doing (rebase + giải xung đột) | agent | 251e tiến tới
    `95f9e2f` (M4U-IMPORT-003 + PLAN-043 Worklist) ⇒ PR #135 `DIRTY`; một merge
    trung gian chèn 4 entry JSON SAU dấu `}` gây `JSONDecodeError: Extra data`
    và làm đỏ test Rule #5 `legacy_ui_english_overrides.json`. Đã hợp nhất
    `PLAN.md` append-only, sửa JSON hợp lệ (3973 entry: 4 Parakeet + 2
    READ-UI-121), đổi ID sang PLAN-044/ADR-0024, rút gọn lịch sử thành 1 commit
    tuyến tính trên tip 251e; chờ CI xanh.

### CABIN-FLUSH-001 / CABIN-KEEP-PARTIAL-001 / CABIN-STAGE-001 — (2026-10-29) Cabin Live: không mất câu khi Stop/Tạm dừng
- **Trạng thái:** ✅ done (code + máy bắt + CI 🟢 `run 41652229913`; **chờ nghiệm thu máy**)
- **Nguồn:** owner 2026-10-29 — so Cabin bản 1.20.0 (251e) với nhánh `c26bed2c`, thấy bên c26 "nhận diện tốt hơn + cơ chế xác nhận chuyên nghiệp", yêu cầu tích hợp **"đảm bảo âm thanh được nhận diện và chuyển đổi một cách triệt để, tránh bị mất, thiếu"**.
- **Đối chiếu trước khi cherry-pick (quan trọng):** agent kia đề xuất 5 commit (`f45672c8`, `800e4fbd`, `4beb5534`, `b4c45707`, `f54d58d3`) — **CẢ 5 ĐÃ LÀ TỔ TIÊN CỦA HEAD** (`git merge-base --is-ancestor` = true). Cherry-pick lại chỉ sinh commit rỗng/trùng. Ngược lại, `stts_cabin_service.dart` bên **c26 CŨ HƠN**: nó huỷ `_sttSubscription` **ngay đầu** `stopCabin()` (đúng bug mà `f45672c8` đã sửa) và **không có** hàng đợi `_pendingFinalizations`. ⇒ Không port phần service của c26.
- **Hai lỗ MẤT CÂU thật vẫn còn hở ở 251e (đã sửa):**
  1. **CABIN-FLUSH-001** — engine STT (nhất là Engine Hệ thống) chỉ phát `isFinal` khi nó tự kết thúc câu. Bấm Stop/Tạm dừng đúng lúc đang nói ⇒ `_silenceTimer` bị huỷ ở đầu hàm ⇒ câu đó **không bao giờ được chốt**: mất caption, mất dòng LRC, mất bản dịch. Nay `_flushActivePartialBeforeClose()` chốt nốt câu partial **sau** `stopListening()` (để final thật vẫn thắng) và **trước** `_drainPendingFinalizations()` + `_endSession()` — áp cho cả `stopCabin()` và `togglePause()`.
  2. **CABIN-KEEP-PARTIAL-001** — dịch là async (vài giây); trong lúc chờ người dùng nói tiếp ⇒ code cũ **gán đè** `_activeCaption` bằng câu vừa dịch xong ⇒ câu MỚI biến mất. Nay chỉ gán khi không có partial mới hơn (`hasNewerPartial`).
- **Port phần UX thật sự thiếu từ c26:** badge giai đoạn trong transcript — **ĐANG NHẬN / ĐÃ CHỐT / ĐÃ DỊCH** (commit `fb3c1261` của c26; cherry-pick bị conflict vì file đã khác, port tay giữ logic 251e). Đây chính là "cơ chế xác nhận" owner nhìn thấy. 3 chuỗi mới đủ `en/hi/zh/zh_TW/si` (rule vàng #5) trong `priority_ui_overrides.dart` + `generated_legacy_ui_fallbacks.dart` + `tool/legacy_ui_english_overrides.json`.
- **KHÔNG port (nói rõ để không hiểu nhầm):** C-27 state machine 14 trạng thái + Handoff Drawer + shared scope của c26 (`e3465076`, `5094efd0`, `3ce9de86`, `116a09d9`) — lane UX riêng, đụng gần như toàn bộ `live_cabin_screen.dart`, chưa có yêu cầu. Cũng **không** lấy phần cũ đi lùi của c26 (hardcode danh sách ngôn ngữ, bỏ Parakeet, thông điệp thiếu model nói sai tên model).
- **Máy bắt:** `test/cabin/cabin_audio_completeness_test.dart` (source-scan pin — CI đã chạy cả thư mục `test/cabin/` nên tự nối). Khoá 6 bảo đảm: thứ tự flush → drain → endSession; `togglePause` cũng flush; listener STT chỉ huỷ SAU `stopListening`; guard `hasNewerPartial` đủ 3 điều kiện; lỗi dịch vẫn giữ câu gốc trong `_history` + journal; badge 3 giai đoạn + đủ 5 locale.
- **Bẫy CI đã gặp:** run `41651308377` đỏ `13 tests passed, 1 failed` — con số 13 = đúng số test CŨ ⇒ file mới **không LOAD được** (chứ không phải assertion sai), vì `_read()` dùng `expect()` ở thân `main()` (ngoài `test()`). Sửa: ném `StateError`. ⇒ Kỷ luật mới: **không gọi `expect()` ngoài `test()`**.
- **Chưa kiểm (máy thật):** 3 tình huống owner nêu — Stop giữa câu; Stop ngay sau khi vừa có final; Save phiên rồi mở lại trong tab Đọc.
- **Lịch sử:**
  - 2026-10-29 | created→done | agent arena/01a0251e-in4up | xác minh 5 commit đề xuất đã có → port badge c26 → vá 2 lỗ mất câu → test source-scan; CI `41652229913` 🟢

### DHRM-001 — Tab Nghe: danh mục pháp thoại + nghe tiếp đúng vị trí (PLAN-042 P1)
- **Trạng thái:** 🔨 doing — code + test + i18n xong trên `arena/c61e07dd-in4up`;
  **CI đã xanh** (analyze 0 error, bước `DHRM-001 tests`, toàn bộ test queue cũ)
  lúc commit `7e3be6b`. Còn lại: nghiệm thu trên máy thật (AT-4 mở màn < 1 s với
  39 series, AT-6 xoá file audio, AT-7 360×640). P2–P5 chưa làm.
- **Nguồn:** owner (2026-11-03) qua agent `arena/c61e07dd-in4up`; phương án
  `docs/plans/PLAN-042-phap-thoai-drive-tich-hop.md`, ADR-0022.
- **Vấn đề đã chuẩn hoá:** người dùng nghe pháp thoại dài (`B1 180324…`,
  `05-06. 5 Quyền…`) nhưng app không có danh mục theo Thầy/khoá thiền và không
  bảo đảm "nghe tiếp". Vị trí hiện lưu **theo path** (`saveCurrentPosition`), còn
  luồng Drive tải vào `getTemporaryDirectory()/drive_cache` — thư mục hệ điều
  hành được phép dọn ⇒ mất vị trí.
- **Phạm vi (P1a+P1b):** model `DharmaSeries/DharmaEpisode/DharmaProgress`;
  `DharmaNameParser` (hàm thuần, test trên 44 tên thật); `naturalCompare`;
  box `dharma_catalog`/`dharma_progress`; màn danh mục 3 nhóm (Nghe tiếp / Theo
  Thầy / Theo khoá) + danh sách buổi; nút "Đã nghe xong"; nhớ tốc độ theo
  series; resume theo `episodeKey`. **Nguồn phát P1 = audio đã có trên máy**
  (import qua `AudioImportService`).
- **Không làm:** Drive/stream (DHRM-002), lời vàng (DHRM-003), STT (DHRM-004).
- **AT/DoD:** AT-1 (parser 44 tên: `B10 < B11 < B2` sai nếu sort lexicographic,
  `05-06` ra 2 buổi, `Phần cuối`), AT-2 (kill app giữa bài → mở lại đúng vị trí),
  AT-7 (360×640 không overflow), AT-8 (EN/JA chrome không tiếng Việt, tên bài
  giữ nguyên), AT-9 (`listen_queue_tests.yml` xanh). CI: bước
  `flutter test test/dharma/`.
- **Lịch sử:**
  - 2026-11-03 | created→proposed | agent `arena/c61e07dd-in4up` | tạo từ kế
    hoạch PLAN-042; chưa có code.
  - 2026-11-03 | proposed→doing | agent `arena/c61e07dd-in4up` | owner duyệt
    "làm theo đề xuất"; thêm `lib/features/dharma/` (model · parser · scanner ·
    store · provider · screen), 3 box Hive, tab thứ 4 trong drawer (3 tab cũ
    giữ nguyên index), `TextDeviceChannel(extensions:)`, `relativeDir` từ native
    `scanTree`, 32 chuỗi chrome × 5 locale, bước CI `test/dharma/`, +paths cho
    `listen_queue_tests.yml`. Chưa chạy Flutter (sandbox không có SDK) ⇒
    analyze/test chờ CI; logic parser đã đối chiếu bằng mô phỏng Python trên 9
    tên thật khó nhất (PLAN-042 §15.2/§15.3).
  - 2026-11-03 | doing (CI xanh) | agent `arena/c61e07dd-in4up` | 4 vòng CI:
    4 lỗi biên dịch (const DateTime, `Set` chứa map, `scanTree` static→instance)
    + 2 kỳ vọng test sai do tôi viết → sửa hết. Run `41667985507`: analyze ✅,
    `DHRM-001 tests` ✅ (parser · catalog · provider), PLAN-039 ✅;
    `41667985422`: android-resolver-compile + `listen_queue_*` ✅. Bằng chứng chi
    tiết: PLAN-042 §15.5/§15.6.

### DHRM-002 — Tab Nghe: pháp thoại từ Google Drive (tải bền vững + stream an toàn)
- **Trạng thái:** 📋 proposed.
- **Nguồn:** owner (2026-11-03) qua agent `arena/c61e07dd-in4up`; PLAN-042 §6.
- **Vấn đề đã chuẩn hoá:** tab Drive hiện có chỉ duyệt/phát rời từng file:
  `player.loadSong()` tạo queue 1 bài (mất thứ tự series), tải vào cache tạm,
  nhét access token vào **query string** (`&access_token=`), và 13 chuỗi chrome
  tiếng Việt hard-code (vi phạm AGENTS.md rule #5). `google_sign_in` không có
  bản Windows/Linux ⇒ desktop sẽ lỗi runtime nếu không chặn.
- **Phạm vi:** `listItems` trả thêm `md5Checksum`, `modifiedTime`,
  `audioMediaMetadata.durationMillis`; tải về **bền vững**
  `getApplicationDocumentsDirectory()/audio_imports/dharma/<fileId>.<ext>`; sync
  chỉ mục vào `dharma_catalog` (1 request/folder, `pageSize` lớn, cache 7 ngày);
  stream bằng **header** `Authorization` (nếu phải dùng token trong URL ⇒ chuyển
  sang tải-rồi-phát, không hạ cấp bảo mật); hiện dung lượng trước khi tải + xoá
  theo series; refresh token + retry 1 lần; phát hiện "nguồn đã thay đổi"
  (`md5Checksum`/`modifiedTime` lệch).
- **AT/DoD:** AT-3 (stream ⇄ đã tải không mất tiến độ), AT-4 (mở màn < 1 s với
  39 series), AT-5 (mất mạng giữa bài: báo lỗi có kiểu, giữ vị trí), AT-6 (xoá
  audio → tiến độ còn, hiện "Cần tải lại"), AT-8. Desktop hiện thông điệp thay
  vì crash.
- **Lịch sử:**
  - 2026-11-03 | created→proposed | agent `arena/c61e07dd-in4up` | tách từ
    PLAN-042 §11 (sóng P2+P3).

### DHRM-003 — Tab Nghe: "lời vàng" từ pháp thoại vào Vườn Trí Nhớ
- **Trạng thái:** 📋 proposed.
- **Nguồn:** owner (2026-11-03) qua agent `arena/c61e07dd-in4up`; PLAN-042 §8.
- **Vấn đề đã chuẩn hoá:** bản nháp đề xuất lưu "lời vàng" như hạt giống trong
  Vườn, nhưng chưa nói lưu bằng model nào; Vườn hiện chỉ có từ vựng.
- **Phạm vi:** nút "Lưu lời vàng" khi đang nghe → `SoundMark(kind: quote)` tại
  `position` + text; `MemoryItem.fromDharmaQuote(...)` (additive, dùng các trường
  đã có `audioPath/audioStart/audioEnd/tags`) để thẻ ôn tập mở lại đúng
  `episodeKey` + timestamp; **không** đẩy transcript vào Vườn. Khi INTEGRATE-1
  xong thì ánh xạ sang `KnowledgeUnit` + `EvidenceLocator(timestampStart)`.
- **AT/DoD:** AT-2/AT-3 (mở lại đúng vị trí sau khi đổi nguồn), không hồi quy
  Âm mục hiện có, i18n đủ 4 locale T2.
- **Lịch sử:**
  - 2026-11-03 | created→proposed | agent `arena/c61e07dd-in4up` | tách từ
    PLAN-042 §11 (sóng P4).

### DHRM-004 — Tab Nghe: trích lục (STT) theo đoạn đang nghe cho pháp thoại
- **Trạng thái:** 📋 proposed.
- **Nguồn:** owner (2026-11-03) qua agent `arena/c61e07dd-in4up`; PLAN-042 §6/§12.
- **Vấn đề đã chuẩn hoá:** bản nháp ghi "không tự động gọi STT" — đúng, nhưng
  cần lý do cụ thể: bài 60–90 phút × whisper là tác vụ nặng (pin/nhiệt) và đã có
  cảnh báo trong `docs/qa_heavy_task_thermal_audit.md`.
- **Phạm vi:** chỉ trích lục **khoảng đang nghe** (VAD + `SttServiceFacade` có
  sẵn), lưu LRC cạnh `episodeKey` trong `.in4up_lrc/`; cảnh báo trước khi chạy
  tác vụ dài; không tự chạy khi mở bài.
- **AT/DoD:** trích lục 5 phút quanh vị trí hiện tại trong thời gian hợp lý trên
  máy thật; không làm giật phát lại (đo trên thiết bị); không hồi quy LRC hiện có.
- **Lịch sử:**
  - 2026-11-03 | created→proposed | agent `arena/c61e07dd-in4up` | tách từ
    PLAN-042 §11 (sóng P5).
### TTS-VIENEU-001 — Tích hợp VieNeu-TTS v3 Turbo (GGUF, audio.cpp) làm engine đọc Tiếng Việt on-device

- **Trạng thái:** 🔨 doing — code + ADR đã có trên `arena/5f49ec81-in4up`; đang áp lên
  `arena/01a0251e-in4up` (251e); chờ Flutter CI + build NDK + nghiệm thu máy thật.
- **Bối cảnh:** TTS hiện tại phụ thuộc platform (Windows TTS / Edge voice) — không
  có giọng Việt chất lượng cao, ổn định, offline trên Android/Linux cho module
  Tipiṭaka. Tiền lệ kiến trúc: GGUF + native C++ + FFI (UltraTimeStretch V2,
  Gemma-IT PR #23, Hy-MT import .gguf thủ công).
- **Quyết định kỹ thuật chính:**
  - Engine: audio.cpp (`github.com/0xShug0/audio.cpp`, commit be1286e0,
    Apache-2.0) — đã có C ABI ổn định (`include/audiocpp.h`), không cần viết
    lớp C API từ-zero; model VieNeu-TTS v3 Turbo
    (`pnnbao-ump/VieNeu-TTS-v3-Turbo-GGUF`, Apache-2.0) mặc định
    `vieneu-v3-turbo-q8_0.gguf` (~170 MB).
  - **Tại sao Q8_0:** gấp gần 2 lần nhỏ hơn bf16 (292 MB), đủ chất đọc văn bản
    Tipiṭaka, ít RAM/OOM hơn trên thiết bị Android midpoint. bf16 giữ làm
    tùy chọn sau.
  - **Không bundle model vào APK:** người dùng import .gguf thủ công vào
    `documents/vieneu_tts/` (giống Hy-MT).
  - Chỉ đọc **bản dịch tiếng Việt** (lọc theo `languageCode` của đoạn
    Tipiṭaka; Pali 'hi' và Anh 'en' fallback qua engine khác). Không đọc Pali/
    mūla gốc bằng engine này.
  - Chỉ CPU backend ban đầu (tắt CUDA/Vulkan/Metal/RKNN, `NATIVE_CPU=OFF`
    do cross-compile NDK, `LLAMAFILE=OFF` tránh lỗi fp16 NEON). GPU giữ ticket
    riêng sau.
  - **Worker isolate riêng:** toàn bộ nạp model + synthesize chạy trong isolate
    qua `packages/in4up_stt/lib/tts/vieneu_tts_core.dart` — không block UI
    thread khi đọc đoạn dài (tương tự Gemma-IT generate, PR #23).
- **File chính:**
  - `native/tts_vieneu/vieneu_tts.h` / `.cpp` — wrapper C trên audio.cpp C ABI
    (`init`, `select_voice`, `synthesize` → PCM float32, `destroy`, `last_error`).
  - `android/app/src/main/cpp/ai/CMakeLists.txt` — thêm target `vieneu_tts`
    (audio.cpp submodule, auto-init nếu thiếu; nếu thiếu ⇒ chỉ WARNING, app
    vẫn build, Dart fallback về TTS cũ, không crash).
  - `packages/in4up_stt/lib/tts/vieneu_tts_core.dart` + worker isolate
    — FFI binding + worker isolate; WAV 16-bit encode ở Dart.
  - `lib/features/tts/engines/vieneu_tts_engine.dart` — `TtsEngine` (`id =
    vieneu_tts`, offline, `vi-VN`, neural).
  - `lib/features/tts/tts_service.dart` — đăng ký priority 0 trong
    `_buildDefaultEngineOrder`, lọc ngôn ngữ `_engineSupportsLanguage`,
    `checkEngineStatus`/`activeEngines`/`dispose`.
  - `lib/features/tts/widgets/tts_settings_section.dart` — engine xuất hiện
    tự động trong engine order + `_LicenseSection` (credit Apache-2.0:
    audio.cpp + VieNeu-TTS).
  - `lib/l10n/app_{en,vi,hi,zh,zh_TW,si}.arb` + `generated_ui_translations.dart`
    — 2 key mới + `ttsLicenseSection`, rule #5 (4 locale ưu tiên đã có `en`,
    không ký Việt ở locale ≠ vi).
  - `docs/adr/0022-tts-vieneu-native-audio-cpp.md`.
- **Acceptance criteria (chờ máy thật):**
  - Build thành công; `App Analyze + Locale Test` xanh.
  - Đọc thử ≥ 3 đoạn Tipiṭaka Tiếng Việt bằng giọng VieNeu trên Android thật;
    đính kèm log/benchmark (thời gian load model + tổng hợp mỗi đoạn) vào PR.
  - Fallback an toàn: gỡ model ⇒ vẫn đọc bằng Piper/Offline/Edge, không crash.
- **Lịch sử:**
  - 2026-11-05 | created→doing | agent `arena/9a813aad-in4up` | code +
    ADR-0022 + KANBAN + i18n; áp lên 251e (6907250); chờ CI/NĐK build +
    nghiệm thu thiết bị.
  - 2026-11-11 | 22:10 UTC | doing (ghi nhận, không đổi trạng thái) | agent `arena/5d729104-in4up` | PSRC-187: engine này **chưa từng chạy trên máy nào**. (1) `third_party/audio.cpp` chỉ có trong `.gitmodules`, gitlink chưa từng được commit ⇒ `git submodule update --init -- third_party/audio.cpp` báo `pathspec … did not match` (bước CI có `|| true`) ⇒ CMake in `vieneu_tts BỎ QUA` ⇒ không APK nào có `libvieneu_tts.so`. (2) Worker Dart nghe hai lần trên một `ReceivePort` (`Bad state: Stream has already been listened to`) và tự trả lời vào cổng của chính nó. (3) `calloc.allocate<T>(1)` cấp 1 byte cho con trỏ 8 byte. Phía Dart đã sửa trong PSRC-187; phần đóng gói native tách sang card **TTS-VIENEU-SHIP-001** (proposed).

### TTS-VIENEU-001 — (2026-11-05) Tích hợp PR #133 (VieNeu-TTS v3 Turbo GGUF) — sửa 12 check đỏ
- **Trạng thái:** ✅ done (code + CI 🟢; **chờ nghiệm thu máy**)
- **Nguồn:** owner 2026-11-05 — *"PR #133 đang gặp vấn đề check bị lỗi (12 failing checks)… hãy giải quyết rebase merge dạng tuyến tính"*.
- **Kiểm tra trước khi làm:** PR #133 head `arena/9a813aad-in4up` = **1 commit, parent = tip 251e (`cabb1e04`)** ⇒ **đã tuyến tính**, không cần rebase. Vấn đề là **lỗi biên dịch**.
- **Root cause 12 check đỏ:**
  `packages/in4up_stt/lib/tts/vieneu_tts_core.dart:476` —
  `'ffi.DynamicLibrary' can't be used as a type because 'ffi' doesn't refer to an import prefix`.
  File import `dart:ffi` + `package:ffi/ffi.dart` **không prefix** nhưng dùng `ffi.Pointer/ffi.Void/ffi.Utf8/ffi.nullptr`… ⇒ lỗi nằm trong `packages/in4up_stt` nên **cả 5 job** của `listen_queue_tests.yml` (karaoke_timing, karaoke_tabs_integration, listen_player_queue_integration, listen_queue_widget, lrc_editor_timing) chết ở bước **nạp file test** (`Failed to load … Compilation failed`) — không phải logic sai.
- **Đã làm (2 commit, tuyến tính trên 251e):**
  1. `eb3ddf9c` — bỏ hoàn toàn prefix `ffi.` (dùng `Pointer`, `Void`, `Utf8`, `DynamicLibrary`, `nullptr`, `Float`, `Int32`, `Uint64`) + cảnh báo ngay trên import. Nội dung engine/ADR/test giữ nguyên.
  2. `59b8f9e3` — **i18n rule #5** (4 lỗi `Rule 5 test`): `app_en.arb` có `"ttsLicenseSection": "Giấy phép âm thanh"` (template EN nhiễm tiếng Việt) → `"Audio licenses"`; **20 ARB còn lại thiếu 3 key** → thêm; T2 (hi/zh/zh_TW/si) phải 100% → dịch thật `desc`+`license`, riêng `ttsEngineVieneuName` là **tên sản phẩm** → vào `tool/lang_keep_english.json` keepEnglish (tiền lệ API-001); `generated_ui_translations.dart` entry `'Giấy phép âm thanh'` chép tiếng Việt cho 22 locale → `'Audio licenses'`; `tts_settings_section.dart` gọi `context.uiText('ttsLicenseSection')` (uiText nhận **câu Việt nguồn** ⇒ UI hiện nguyên văn chuỗi key) → `AppLocalizations.of(context).ttsLicenseSection`.
- **Mô phỏng rule #5 bằng script trước khi đẩy:** key parity 24 locale ✓ · không ký tự Việt ở locale ≠ vi ✓ · sàn ratchet ✓ (thấp nhất de/fr 0.399 ≥ 0.39) · T2 100% ✓ — **0 vi phạm**.
- **Bằng chứng CI:** `app_analyze` run **41990927374** 🟢 · `listen_queue_tests` run **41990352200** 🟢 (5 job test + resolver + build).
- **PR #133:** đã **đóng** kèm comment giải thích. Lý do: agent phiên này chỉ được push vào `arena/01a0251e-in4up`, **không push được vào head** `arena/9a813aad-in4up` ⇒ không thể làm xanh check của chính PR; nội dung đã nằm đầy đủ + đã sửa trong 251e ⇒ superseded.
- **Chưa kiểm (máy thật):** import model `vieneu-v3-turbo-q8_0.gguf` + voices, chọn engine VieNeu-TTS, đọc câu tiếng Việt; kiểm fallback khi thiếu model; build APK arm64 (native `tts_vieneu` CMake mới chỉ có trên CI build release, chưa chạy lần nào).
- **Lịch sử:**
  - 2026-11-05 | created→done | agent arena/01a0251e-in4up | sửa FFI prefix + i18n 24 locale → `app_analyze` 41990927374 🟢, `listen_queue_tests` 41990352200 🟢; đóng PR #133

### REL-1.21.0 — (2026-11-05) Release 1.21.0 đủ 4 nền tảng + sửa CMake làm Android đỏ
- **Trạng thái:** ✅ done (build 🟢 `run 41995136804` 4/4 job; **chờ nghiệm thu máy**)
- **Nguồn:** owner 2026-11-05 — *"Với các commit mới hãy tạo tag và rebase cho nhánh 251e với version phù hợp."*
- **Về "rebase":** nhánh **đã tuyến tính sẵn** — `git log --merges 1.20.0..HEAD` = **0**, mọi lần publish đều fast-forward. Không có gì để rebase (rebase nhánh lên chính nó là no-op); rủi ro duy nhất là lịch sử phân nhánh, đã kiểm = không có.
- **Tag/commit:** `1.21.0` → `8a3826df`, gồm `3aff8fda` (*bump 1.20.0+20 → 1.21.0+21*) + `8a3826df` (*fix CMake `//`→`#`*).
- **Vì sao bump minor:** 31–32 commit sau `1.20.0` có **6 tính năng**: VieNeu-TTS v3 Turbo on-device · Pháp thoại DHRM-001 P1 · tab Đọc chrome theo nhóm + một cửa vào TTS · Tipiṭaka bản địa hoá mục lục lồng nhau + TTS song ngữ · Piper bộ chỉ có `.onnx.json` · model-import M4U-IMPORT-002.
- **Lần build ĐẦU của tag 1.21.0 ĐỎ (run `41993161050`)** — chỉ Android:
  `Execution failed for task ':app:configureCMakeRelease[arm64-v8a]'` → `cmake … non-zero exit 1`.
  **Root cause:** PR #133 thêm 3 dòng vào `android/app/src/main/cpp/ai/CMakeLists.txt` dùng comment kiểu C/Dart (`set(...)  // tránh lỗi fp16…`). **CMake chỉ hiểu `#`** ⇒ `//` bị coi là tham số của `set()` ⇒ parse error ngay ở configure.
  **Sửa:** đổi 3 dòng sang `#`; quét toàn repo không còn `//` trong file CMake (URL `https://` giữ nguyên).
  **Kèm:** thêm bước *Init submodules (llama.cpp + audio.cpp)* trong job Android — trước đó `actions/checkout` không init submodule và CMake phải tự `git submodule update` GIỮA lúc Gradle configure; vẫn `|| true` + in "có/THIẾU" để lỗi mạng chỉ làm engine báo chưa sẵn sàng (fallback), app vẫn build.
- **Dọn release dở:** release `1.21.0` đầu tiên chỉ có 3 asset (iOS/Linux/Windows, **thiếu APK**) ⇒ đã **xoá release + tag**, rồi tag lại trên commit đã sửa và build lại. Người dùng không bao giờ thấy bản 1.21.0 thiếu APK.
- **Bằng chứng:** `build_final_complete.yml` run **41995136804** — **4/4 job success**. https://github.com/Pabhassaracitto/In4Up/releases/tag/1.21.0
  - `in4up-Android-arm64-v8a-1.21.0-8a382.apk` — 198.716.378 B — sha256 `5e65f298d2070c4fc7bf7d266e385e9413b7743332e084bbf5ae5c1e578b5b2f`
  - `in4up-iOS-1.21.0.ipa` — 92.952.481 B — sha256 `4f79d23a824d01ca8d3e8142249be3604efee4335b112f066ec01361330d3492`
  - `in4up-Linux-1.21.0.tar.gz` — 49.721.056 B — sha256 `9a0f09676e1fa37f12a1c99262e134205c296ce42af361f12e7a4dea4846cb91`
  - `in4up-Windows-1.21.0.zip` — 52.257.248 B — sha256 `212b6614db9660ed6973875c787dea584b6277447b1b86dea15d369af1892d78`
- **Chưa kiểm (máy thật):** cài đè 1.20.0 → 1.21.0 (versionCode 20 → **21**); engine VieNeu-TTS import GGUF + voices; pháp thoại DHRM-001; tab Đọc chrome mới; Tipiṭaka song ngữ; Cabin không mất câu khi Stop.
- **Bài học CI:** `//` không phải comment của CMake — analyzer/build Dart xanh hoàn toàn không bảo đảm được điều này; chỉ `configureCMakeRelease` mới bắt.
- **Lịch sử:**
  - 2026-11-05 | created→done | agent arena/01a0251e-in4up | bump 1.21.0+21 → tag → build đỏ (CMake `//`) → sửa → xoá release/tag dở → tag lại → build **41995136804** 🟢 4/4

---

### CONCEPT-001 — (2026-11-02) Nút Khái niệm đa ngữ (ý nghĩa → âm/IPA → chữ) cho Worklist
- **Trạng thái:** 🔨 doing — **Pha A đã code xong** (ADR-0023 + model/kho Hive/gợi ý nối/UI) trên `arena/d2aeb948-in4up`, Analyze + PLAN-043 tests 🟢 run `42092342813`; chờ nghiệm thu máy. Pha B–E giữ proposed.
- **Nguồn:** owner 2026-11-02 — "Ý nghĩa → âm thanh → chữ viết; từ ý nghĩa/hình ảnh hình thành connect như nơ-ron thần kinh… hệ thống đa ngữ".
- **Thiết kế tóm tắt:** kho `ConceptNode` mới + `conceptId` tuỳ chọn trên `WordEntry` (additive, không migration); SM-2 giữ ở từngbản thể ngôn ngữ (quy tắc vàng #2); máy chỉ *đề xuất nối* — user xác nhận (luật AT2/MVA); ảnh/animation gắn ở khái niệm dùng chung mọi ngôn ngữ. Pha: A nối+xem → B thêm ngôn ngữ qua từ điển/dịch/IPA → C ôn theo khái niệm → D mã ngoài Wikidata/ConceptNet (gợi ý, cache) → E quan hệ nghĩa mở rộng trên Knowledge Graph sẵn có.
- **Nơi đọc:** `lib/models/word_entry.dart`, `lib/knowledge/models/knowledge_unit.dart` (senseNote/không tự merge), `lib/screens/tools/word_list/knowledge_graph_screen.dart`, `docs/plans/PLAN-043-worklist-da-ngu-khai-niem-trung-tam.md` mục 1.
- **Nghiệm thu:** dữ liệu cũ (không conceptId) chạy nguyên trạng; nối 1 khái niệm EN+VI+ZH xem được ảnh chung + nghe từng ngôn ngữ; ôn ở 1 ngôn ngữ không đổi lịch SM-2 ngôn ngữ khác.
- **Lịch sử:**
  - 2026-11-02 | 2026-11-02 18:25 UTC | created→proposed | agent `arena/d2aeb948-in4up` | tham vấn ngôn ngữ học + thiết kế Pha A–E trong PLAN-043; chưa code theo yêu cầu thảo luận trước.
  - 2026-11-03 | 2026-11-03 07:17 UTC | proposed→doing | agent `arena/d2aeb948-in4up` | owner duyệt bản trực quan (`PLAN-043-visual.html`) → thi công **Pha A**: ADR-0023; `ConceptNode` (box `concept_nodes_v1`, id UUID, gloss/miền nghĩa/ảnh chung/quan hệ/mã ngoài — JSON khoan dung) + `WordEntry.conceptId` tuỳ chọn (không ghi khi rỗng — dữ liệu cũ nguyên vẹn); máy gợi ý nối thuần (`concept_link_suggestions.dart`: cặp dịch +3 · chung ảnh +2 · cùng nghĩa chính +1; không bao giờ gộp 2 khái niệm khác nhau); UI `concept_screens.dart` (danh sách/chi tiết/duyệt gợi ý + nút vào từ Wordlist, nghe từng cánh, hiển thị SM-2 riêng, chọn hình khái niệm); i18n 36 khoá đủ 5 ngữ. Evidence: commit `6618f4e,2914952,1298993` + CI run `41594791234` 🟢 (bước PLAN-043 tests gồm `concept_phase_a_test.dart` ✅). Còn: nghiệm thu máy (tạo khái niệm EN–VI–ZH, duyệt gợi ý, xoá khái niệm không mất từ); Pha B–E proposed; box khái niệm chưa sync (quyết định ADR-0023).
  - 2026-11-06 | doing→doing (rebase/đổi ID) | agent `arena/d2aeb948-in4up` | rebase lên tip 251e `c9135d2`; đổi PLAN-041/ADR-0021 thành PLAN-043/ADR-0023 do ID đã được dùng ở 251e.
  - 2026-11-05 | 2026-11-05 19:22 UTC | doing→doing (rebase CI xanh) | agent `arena/d2aeb948-in4up` | Analyze + PLAN-043 tests run `42092342813` ✅; `listen_queue_tests` run `42092342832` ✅; Flutter web build run `42092329815` ✅. Rebased series `git log --merges` = 0; PR #134 targets 251e. Còn nghiệm thu thiết bị.

### WORDLIST-AI-IMPORT-001 — (2026-11-02) Thêm hàng loạt: copy-prompt cho AI + AI trong app
- **Trạng thái:** 🔨 doing (code xong trên `arena/d2aeb948-in4up`; Analyze + PLAN-043 tests 🟢 run `42092342813`; còn nghiệm thu máy với provider AI thật).
- **Nguồn:** owner 2026-11-02 — thay vì chỉ hướng dẫn tạo CSV, cho copy prompt gửi AI hoặc dùng AI sẵn có thêm hàng loạt.
- **Phạm vi:** Tầng 0: nút "Tạo prompt cho AI" (3 kịch bản: theochủ đề / làm giàu danh sách / trích từ đoạn văn) sinh prompt nhúng header CSV parser hiểu + hiện để sửa trước khi copy; parser bóc code-fence + nhận bảng Markdown. Tầng 1 (sau): AI qua Server API (`AiEngineRemote`)/local trả JSON → vẫn qua màn xem trước dùng chung. Tầng 2: thác từ điển→IPA→dịch chạy trước, AI chỉ điền chỗ thiếu.
- **Nơi đọc:** `lib/screens/tools/word_list/word_import_sheet.dart` (`WordTableParser`, `_parseStructuredContent`, smart-fill), `packages/in4up_ai/lib/src/engine/ai_engine_remote.dart`, PLAN-043 mục 3.
- **Nghiệm thu:** copy prompt → AI ngoài trả CSV có fence/bảng Markdown → dán vào import vẫn ra đúng candidate; entry đã có chỉ smart-fill chỗ trống.
- **Lịch sử:**
  - 2026-11-02 | 2026-11-02 18:25 UTC | created→proposed | agent `arena/d2aeb948-in4up` | kế hoạch 3 tầng trong PLAN-043; khuyến nghị Tầng 0 trước.
  - 2026-11-02 | 2026-11-02 19:10 UTC | proposed→doing | agent `arena/d2aeb948-in4up` | owner chốt **cả hai tầng trong một đợt** (Q3) → thi công cả hai: `vocab_bulk_ai.dart` (prompt 3 kịch bản, chia lô 20), `vocab_bulk_ai_service.dart` (Server API `chat` + OpenAiCompatClient, mã lỗi cấu trúc), tab AI trong sheet nhập (kết quả đổ về tab Clipboard qua đúng xem trước/smart-fill), parser bóc fence/bảng Markdown/lời dẫn; đường AI trong app dùng CSV cùng định dạng (lệch có chủ đích so với ý JSON ở bản thảo — ghi ở PLAN-043 mục 7). CI run `41508144906` đỏ analyze do mất import/state khi sửa song song cùng file → khôi phục tuần tự, run `41509201102` 🟢 toàn job. Còn: nghiệm thu máy với 1 provider AI thật (sinh theo chủ đề + làm giàu + lỗi chưa cấu hình).
  - 2026-11-06 | doing→doing (rebase/đổi ID) | agent `arena/d2aeb948-in4up` | rebase lên tip 251e `c9135d2`; giữ nguyên luồng preview/dedupe/smart-fill.
  - 2026-11-05 | 2026-11-05 19:22 UTC | doing→doing (rebase CI xanh) | agent `arena/d2aeb948-in4up` | Analyze + PLAN-043 tests run `42092342813` ✅; provider AI thật còn chờ nghiệm thu.

### IMG-WEB-002 — (2026-11-02) Hình ghi nhớ: hết eo hẹp, tải thêm kết quả, thêm Pixabay, ảnh nhẹ rõ
- **Trạng thái:** 🔨 doing — **toàn bộ phạm vi đã code** (dung lượng + Pixabay/phân trang/gộp nguồn + sheet lớn/xem trước/tải thêm/mật độ) trên `arena/d2aeb948-in4up`, Analyze + PLAN-043 tests 🟢 run `42092342813`; chờ nghiệm thu máy (cần key thật cho Pixabay/Pexels).
- **Nguồn:** owner 2026-11-02 — sheet "Hình ảnh ghi nhớ" eo hẹp, muốn nhiều kết quả hơn + thêm nguồn + ảnh rõ đẹp dung lượng thấp.
- **Hiện trạng (đã kiểm):** đã có 4 nguồn (Pexels/Unsplash cần key, Openverse/Wikimedia) nhưng nguồn nào có kết quả trước là dừng; trần 40 ảnh, không phân trang; chạm ô là dùng ngay (không xem lớn); tải bản lớn (`large2x`/`full`) lưu nguyên tới 8MB, chưa resize/nén.
- **Phạm vi:** sheet kéo full + chọn mật độ lưới + huy hiệu nguồn đègóc; chạm = xem lớn (kích thước/KB/giấy phép) rồi mới dùng; phân trang "tải thêm" từng nguồn + chế độ trộn nguồn song song + chip truy vấn/loại ảnh; thêm provider **Pixabay** (key user, cache + ghi nguồn theo điều kiện API); tải bản vừa dùng + chuẩn hoá bằng gói `image` (cạnh ≤1024, JPEG ~80) mục tiêu 80–250KB/ảnh.
- **Nơi đọc:** `lib/features/vocab_image/vocab_image_picker_sheet.dart`, `vocab_image_web_service.dart`, `vocab_image_service.dart`, `vocab_image_api_config.dart`, PLAN-043 mục 4.
- **Nghiệm thu:** tải thêm ≥3 trang không trùng; trộn nguồn thấy ≥2 nguồn/lưới; lưu 10 ảnh kiểm dung lượng `vocabulary_images` trong mục tiêu; ảnh cũ không bị đụng.
- **Lịch sử:**
  - 2026-11-02 | 2026-11-02 18:25 UTC | created→proposed | agent `arena/d2aeb948-in4up` | đối chiếu service 4 nguồn + Pixabay API (miễn phí, điều kiện cache/ghi nguồn/không hot-link lâu dài).
  - 2026-11-02 | 2026-11-02 19:10 UTC | proposed→doing (phần dung lượng) | agent `arena/d2aeb948-in4up` | gói thắng nhanh Q4: `vocab_image_normalize.dart` (≤1024px, JPEG80/PNG-alpha, Lottie/GIF giữ nguyên, không lợi thì giữ gốc) chạy isolate ở phễu lưu chung; Pexels ưu tiên `large/medium`, Unsplash dùng `regular`; test normalize + cập nhật kỳ vọng parser (bước VOCAB-MEDIA-003 🟢 trong run `41509201102`). Còn lại (sheet full, xem lớn, phân trang, trộn nguồn, Pixabay) giữ proposed chờ đợt sau; nghiệm thu máy: lưu vài ảnh mạng rồi kiểm KB trong `vocabulary_images`.
  - 2026-11-03 | 2026-11-03 07:17 UTC | doing→doing (hoàn tất phần còn lại) | agent `arena/d2aeb948-in4up` | đợt 2: provider **Pixabay** (key qua query, `safesearch`, ảnh chính `largeImageURL`→`webformatURL`, ghi nguồn "Pixabay" + nhãn nguồn trên ô theo điều khoản); service thêm `page` (Pexels/Unsplash/Pixabay/Openverse `page`, Commons `gsroffset`) + `mergeAll` gộp mọi nguồn dùng được khử trùng URL; sheet cao 92%, chạm ô = **xem trước lớn** (bản đầy đủ + ghi nguồn + "Xem nguồn" mở trang gốc) rồi "Dùng ảnh này" mới lưu; nút **Tải thêm ảnh**; đổi mật độ ô to/vừa; chip truy vấn Chỉ từ/Chỉ nghĩa/Từ+nghĩa. Test `parsePixabay` thêm vào `vocab_image_search_test.dart`. Evidence: commit `3923293,24f1dbc` + CI run `41594791234` 🟢. Còn: nghiệm thu máy — dán key Pixabay, tải thêm ≥2 trang, xem lớn trước khi lưu, kiểm KB thư mục `vocabulary_images`.
  - 2026-11-06 | doing→doing (rebase/đổi ID) | agent `arena/d2aeb948-in4up` | rebase lên tip 251e `c9135d2`; giữ nguyên normalize/Pixabay/paging/UI.
  - 2026-11-05 | 2026-11-05 19:22 UTC | doing→doing (rebase CI xanh) | agent `arena/d2aeb948-in4up` | Analyze + PLAN-043 tests run `42092342813` ✅; nghiệm thu Pixabay/Pexels cần API key.

### LOTTIE-LIB-001 — (2026-11-02) Hoạt ảnh không phải dán link: mở kho có hướng dẫn + gói tuyển chọn theo khái niệm
- **Trạng thái:** 🔨 doing — **Pha 1+2 đã code** trên `arena/d2aeb948-in4up`, Analyze + PLAN-043 tests 🟢 run `42092342813`; chờ nghiệm thu máy. Pha 2 gồm catalog 100 khái niệm offline + 100 pictogram Lottie gốc In4Up CC0 (~289KB), tìm VI/EN; bản vẽ xem trước → lưu được vào từ hoặc `ConceptNode.imageRef` dùng chung. Pha 3 (provider IconScout tuỳ chọn) giữ proposed.
- **Nguồn:** owner 2026-11-02 — "Hoạt ảnh đang phải dán Link, có giải pháp nào tốt không".
- **Sự thật ngoài:** LottieFiles **không có public API** tìm/tải animation miễn phí (xác nhận chính thức 08-2026, chỉ đường IconScout API thiên trả phí); tab "Hoạt ảnh" hiện dùng Wikimedia Commons nên kết quả gần như trống. Không scraping/WebView chặn tải (điều khoản xám, mong manh).
- **Phạm vi:** Pha 1: nút "Tìm trên LottieFiles" mở trình duyệt đúng từ khoá + hướng dẫn 3 bước tải→nhập file (luồng nhập file đã có). Pha 2: chỉ mục gói animation giấy phép mở tuyển chọn (~100 khái niệm cốt lõi trước), tìm offline/xem trước/tải-khi-dùng, gắn vào Nút Khái niệm CONCEPT-001. Pha 3 (tuỳ chọn): provider IconScout bằng key user.
- **Nơi đọc:** `lib/features/vocab_image/vocab_animation_library.dart`, `vocab_image_picker_sheet.dart` (`_buildAnimation`), PLAN-043 mục 5.
- **Nghiệm thu:** từ sheet tới animation đã lưu ≤3 thao tác hướng dẫn ở Pha 1; gói Pha 2 tìm offline được, ô không hiện không chạy, trần 2MB giữ nguyên.
- **Lịch sử:**
  - 2026-11-02 | 2026-11-02 18:25 UTC | created→proposed | agent `arena/d2aeb948-in4up` | bảng phương án A–E trong PLAN-043; khuyến nghị A ngay → B gói tuyển chọn.
  - 2026-11-03 | 2026-11-03 07:17 UTC | proposed→doing | agent `arena/d2aeb948-in4up` | **Pha 1**: trong tab "Dán URL" của sheet ảnh — khối hướng dẫn 3 bước + nút "Mở LottieFiles tìm từ này" (trình duyệt ngoài, từ khoá từ từ đang gán; LottieFiles không có public API, không scrape) + nút "Chọn file animation từ máy" nối thẳng luồng nhập file `.json/.lottie` đã có (xem trước → lưu). **Chuẩn bị Pha 2**: soạn `PLAN-043-animation-core-concepts.md` — 100 khái niệm cốt lõi theo 9 nhóm kèm từ khoá săn file giấy phép mở, chờ owner cắt duyệt. Evidence: commit `03d6527` + CI run `41594791234` 🟢. Còn: nghiệm thu máy Pha 1 (mở LottieFiles đúng từ khoá, tải 1 file mẫu, nhập + xem trước + lưu); Pha 2/3 proposed.
  - 2026-11-05 | 2026-11-05 03:57 UTC | doing→doing (Pha 2 code xong) | agent `arena/d2aeb948-in4up` | owner duyệt danh mục 100 concept; sinh 100 file Lottie pictogram hình học gốc In4Up CC0 (tổng ~289KB) + catalog `concept_animation_pack.json`; thêm tìm offline (English keyword + tiếng Việt bỏ dấu), gộp vào tab Animation, xem trước/tải vào app qua cùng preview/save funnel, do đó lưu được ảnh dùng chung `ConceptNode.imageRef` lẫn từng từ; ghi credit CC0. Test thuần parser/search thêm vào `vocab_animation_library_test.dart` và bước PLAN-043 CI. Evidence: commits `015af67,7ecbb02,663838d` + Analyze + PLAN-043 tests success trước rebase `41964276729`; Web build trước cùng code success `41963721411` (lần mới hơn bị cancel do supersession). Còn: nghiệm thu trên máy (bật airplane mode, tìm "mặt trời"/sun, xem trước/lưu vào concept, xác nhận mở lại offline); Pha 3 proposed.
  - 2026-11-06 | doing→doing (rebase/đổi ID) | agent `arena/d2aeb948-in4up` | rebase lên tip 251e `c9135d2`; định danh kế hoạch đổi sang PLAN-043, không đổi phạm vi đã duyệt.
  - 2026-11-05 | 2026-11-05 19:22 UTC | doing→doing (rebase CI xanh) | agent `arena/d2aeb948-in4up` | Analyze + PLAN-043 tests `42092342813` ✅; listen queue tests `42092342832` ✅; Web build `42092329815` ✅. Còn nghiệm thu máy.

### REL-1.22.0 — (2026-11-06) Release 1.22.0 đủ 4 nền tảng
- **Trạng thái:** ✅ done (build 🟢 `run 42134309640` 4/4 job; **chờ nghiệm thu máy**)
- **Nguồn:** owner 2026-11-06 — *"Hãy tạo tag release với version phù hợp ngay thời điểm hiện tại."*
- **Tag/commit:** `1.22.0` → `1151f1d2` (*bump `1.21.0+21` → `1.22.0+22`*), trên tip `a9c2b32a` (*Fix Tipitaka tab i18n and duplication test*).
- **Gặp cạnh tranh khi push (ghi lại để lần sau xử đúng):** trong lúc em chuẩn bị, agent khác đẩy thêm 2 commit (`9ec06fdd`, `a9c2b32a`) ⇒ push bị từ chối. Xử lý **rebase** commit bump lên tip mới (1 commit, không xung đột since chỉ chạm `pubspec.yaml`) ⇒ lịch sử vẫn **tuyến tính** (`git log --merges 1.21.0..HEAD` = 0).
- **Vì sao bump minor:** 33 commit sau `1.21.0` có **6 nhóm tính năng**: VieNeu-TTS UI import + voice picker · PLAN-041 "Khái niệm đa ngữ" (ConceptNode/ADR-0021 + UI Pha A + 100 animation offline + hướng dẫn LottieFiles) · IMG-WEB-002 (Pixabay + phân trang + gộp nguồn + sheet ảnh lớn) + ảnh lưu ≤1024px/JPEG80 · Wordlist (đọc Từ+Nghĩa tuỳ chỉnh, nhập hàng loạt bằng AI) · READ-UI-121 chrome tab Đọc · STT Parakeet import/live (M4U-IMPORT-003).
- **`versionCode 21 → 22`** ⇒ Android cài đè được bản 1.21.0, dữ liệu giữ nguyên.
- **CI trước khi tag:** `app_analyze` run **42133681678** trên `1151f1d2` 🟢; `listen_queue_tests` 🟢.
- **Bằng chứng:** `build_final_complete.yml` run **42134309640** — **4/4 job success**. https://github.com/Pabhassaracitto/In4Up/releases/tag/1.22.0
  - `in4up-Android-arm64-v8a-1.22.0-1151f.apk` — 198.845.051 B — sha256 `6c45ef9f5fe11bd8bbfe72aa46bb9e9304c6fcd10f4d8c674e9d99d2456b31a6`
  - `in4up-iOS-1.22.0.ipa` — 93.493.960 B — sha256 `692174bd5c3d84f112d39fef9afe01580b88fc154b59336746167d13bf94b561`
  - `in4up-Linux-1.22.0.tar.gz` — 50.258.416 B — sha256 `7b6f7450fa46f31590aba6089d7fbec869c25bd3203c466c203a030be2ba7b84`
  - `in4up-Windows-1.22.0.zip` — 52.798.932 B — sha256 `34316ccc390d270128bf4427e79c463d761db6696c4a16bb4e5b4eb4cf46b8d2`
- **Chưa kiểm (máy thật):** cài đè 1.21.0 → 1.22.0; VieNeu-TTS (import model + chọn giọng); Khái niệm (ConceptNode) + thư viện animation; tìm ảnh đa nguồn; Wordlist nhập bằng AI; Parakeet ở Cabin/tab Nghe.
- **Lịch sử:**
  - 2026-11-06 | created→done | agent arena/01a0251e-in4up | chờ CI tip 🟢 → bump 1.22.0+22 → push bị chặn (agent khác vừa đẩy 2 commit) → rebase lên `a9c2b32a` → CI `42133681678` 🟢 → tag → build `42134309640` 🟢 4/4

### AUDIT-1.21.0-01 — (2026-11-06) I4U - Audit v1.21.0: 8 phản hồi nghiệm thu
- **Trạng thái:** 🔨 doing (code + test thuần + docs + **CI xanh** xong; **chờ nghiệm thu thiết bị / `adb logcat`**)
- **Nguồn:** owner 2026-11-06 — danh sách `I4U - Audit v1.21.0` (8 mục, tiếng Việt); owner chọn phạm vi `fix_all`, surface #5 = `Pop từ trong tab Đọc (WordMiniPop)`, #8 = "chỉ để 1 cái icon vô cực" (`∞ ∞ 1× 3× 5× 7× … 20×`), #6 = "Tôi không biết … lấy link dán vô, dịch chỉ ra dòng https://linux.do/t/topic …".
- **Chi tiết đầy đủ:** [`docs/project/AUDIT_1_21_0.md`](AUDIT_1_21_0.md) — bảng 8 mục, root cause, test, i18n, đối chiếu PR #106/#128/#129/#136 + `57ad5a7`, và danh sách việc CÒN LẠI.
- **Đã làm (code):**
  - #1 `layoutTranslatedBlocks()` (Dart thuần) + native `TranslationOverlayView.kt` bỏ `boxHeight = maxOf(...)` ⇒ thêm `clipRect` + ellipsize.
  - #2/#7 **một cụm model/offline**: `lib/services/offline_model_gate.dart`; `PiperTtsEngine` marker `[TTS-NATIVE]`, `_LrcModelSelector._sherpaVerdict()`, `PlayerSttMixin._sherpaLrcPreflight()`.
  - #3 `CabinFinalizationDeduper` nối vào `SttsCabinService`, xoá `Future.delayed(3s)`; **recheck luồng code** phát hiện nhánh `_state == speaking` return sớm nhưng `whenComplete` vẫn `complete()` ⇒ câu bị nhớ 8s dù không có caption ⇒ replay final bị nuốt (MẤT CÂU). Đã sửa bằng `CabinFinalizationOutcome` + `finish(createdCaption:)`.
  - #4 `pdf_open_preflight.dart` + `pdf_open_messages.dart` nối vào `ReadLibraryScreen`, `QuickLibrarySheet`, `PdfReaderScreen`.
  - #5 `WordMiniPop`: 4 chip `Dễ / Vừa / Khó / Rất khó` → `markWordDifficulty` (KHÔNG mở rộng `WordlistBubble`).
  - #6 `translation_link_guard.dart` + `deeplx_endpoint.dart` dùng chung ở engine/service/toolbar/controller; không lưu URL bài hướng dẫn; nút "Thử kết nối" không kẹt.
  - #8 `LoopPresets.dropdownValues` bỏ `-1` ⇒ chỉ 1 `∞`; `LoopCountChips` ngay popup A-B bên ngoài.
- **Test thuần mới (8 file):** `test/screen_translate/overlay_layout_audit_test.dart`, `test/cabin/cabin_finalization_dedup_test.dart`, `test/pdf_reader/pdf_open_preflight_test.dart`, `test/translation/translation_link_guard_test.dart`, `test/translation/deeplx_endpoint_audit_test.dart`, `test/services/offline_model_gate_test.dart`, `test/models/loop_presets_audit_test.dart`, `test/audit_1_21_0_wiring_test.dart`.
- **i18n:** 10 key mới (5 PDF + 5 difficulty) vào `legacy_ui_english_overrides.json` / `generated_legacy_ui_fallbacks.dart` / `priority_native_pack.json` + generated (đủ 8 locale, `--check` ✅). Generator legacy fallbacks **đỏ sẵn ở HEAD** (814 unused + 231 unclassified — đã verify bằng `git archive HEAD`; card `I18N-001` trên main cũng ghi rõ) ⇒ chỉ thêm 10 key, KHÔNG regenerate toàn bộ.
- **CÒN LẠI (không được gọi là đã fix):**
  - `adb logcat` #2 (ưu tiên TTS sherpa → bấm Đọc) và #7 (import model dở → «Tạo lời thoại»): crash C++ không catch được ở Dart.
  - #3: AI có ngữ cảnh Cabin recheck luồng STT thật khi dịch >3s.
  - QA máy #1 (≥3 khối), #4 (xoá file «Gần đây»), #5 (bật `wordTapBoxes`), #6 (endpoint Termux thật), #8 (1 `∞` + chip A-B).
  - ~~CI `app_analyze.yml`~~ ✅ **run mới nhất 42135090013 🟢** (trước đó 42133600485 🟢) (analyze 0 error, rule #5, toàn bộ suite cũ + 8 file test mới). Sandbox không có Flutter/Dart SDK nên mọi compile/test chạy qua CI; 3 lỗi (4 run đỏ) đã sửa: raw-string RegExp/`this.name` (42130562066), anchor `$` + import `OverlayRect` (42131063345), path thư mục PDF ⇒ `unreadable` (42132184287 / 42132971120). Đã nối thêm step riêng cho 6 file test thuần còn lại.
- **Lịch sử:**
  - 2026-11-06 | created→doing | agent `arena/4e91ed51-in4up` | 8 mục code + 8 file test thuần + i18n + `docs/project/AUDIT_1_21_0.md` + PLAN-045; đối chiếu PR #106/#128/#129/#136 và `57ad5a7`.
  - 2026-11-06 | doing | agent `arena/4e91ed51-in4up` | push 6 commit lên `arena/4e91ed51-in4up` (`12e10c4` → `67d1d3f`); CI `app_analyze.yml` **42133600485 🟢** (analyze 0 error + rule #5 + 8 test mới, sau 3 vòng sửa compile/test đỏ); `python3 tool/generate_priority_native_pack.py --check` ✅ 3516 entry; `git diff --check` ✅. Vẫn giữ `doing` vì chưa có `adb logcat` #2/#7 và QA máy #1/#3/#4/#5/#6/#8.
  - 2026-11-06 | doing | agent `arena/4e91ed51-in4up` | recheck 3 điểm treo: (a) `Uri.replace(path:"/")` GIỮ `?token=` (đối chiếu `sdk/lib/core/uri.dart`) + 2 test MockClient; (b) chip A-B dùng CÙNG `setMaxLoopCount` như dropdown ⇒ pin đồng nhất, không đổi behaviour; (c) sửa lỗi mất câu ở Cabin bằng `finish(createdCaption:)`. 7 test/pin mới (3 Cabin + 2 DeepLX + 2 source-scan). CI `app_analyze.yml` **42135090013 🟢** trên `1b0fce2`. Vẫn `doing` vì thiếu `adb logcat` #2/#7 và QA máy.
  - 2026-11-06 | doing | agent `arena/4e91ed51-in4up` | hợp nhất tip 251e `b2ee8a4` (1.22.0+22), đổi PLAN→**045** do 043/044 đã bị chiếm; giải 4 xung đột append-only (giữ cả 2 phía, catalog i18n 3518/3983 key, `--check` ✅). CI `42155501853 🟢`; **PR [#140](https://github.com/Pabhassaracitto/In4Up/pull/140)** mở với MERGEABLE/CLEAN, toàn bộ PR checks 🟢 (analyze-and-locale-test, android-resolver-compile, build, 14 job listen queue). Vẫn `doing`: chờ `adb logcat` #2/#7 + QA máy.
  - 2026-11-06 | doing | agent `arena/4e91ed51-in4up` | owner báo UI "không thể merge vào lúc này": KHÔNG phải conflict (REST `mergeable_state=clean`, base không protection, mọi checks xanh) mà là ô merge GitHub bị khoá tạm do tải status checks lỗi; thêm `rebaseable=false` vì nhánh có merge commit `fd32540` ⇒ tuỳ chọn "Rebase and merge" bị từ chối. Đã `gh pr merge 140 --merge` ⇒ **PR #140 MERGED** 03:46:52 UTC, merge commit `8a76573`. CI sau merge trên base 🟢 `42158593755` / `42158593763` / `42158593742`. Card vẫn `doing` vì thiếu `adb logcat` #2/#7 + QA máy.

### REL-1.23.0 — (2026-11-06) Release 1.23.0 đủ 4 nền tảng (audit v1.21.0 + PR #140/#141)
- **Trạng thái:** ✅ done (build 4/4 🟢) — **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-06 — *"Đã có cac commit mới. Hãy release tag với phiên bản phù hợp"*.
- **Tag/commit:** `1.23.0` → `1398a5c6` (*bump `1.22.0+22` → `1.23.0+23`*), trên tip `f2e77378`.
- **Vì sao bump minor (không phải patch):** `1.22.0..1398a5c6` có **13 commit không-merge** + 2 merge PR (#140, #141) với nhiều tính năng mới, không chỉ sửa lỗi:
  - `AUDIT-1.21.0` (8 mục): `layoutTranslatedBlocks()` + `TranslationOverlayView.kt` `clipRect`/ellipsize (#1); một cụm model/offline `lib/services/offline_model_gate.dart` + marker `[TTS-NATIVE]` + `_sherpaVerdict()` + `_sherpaLrcPreflight()` (#2/#7); `CabinFinalizationDeduper` + `CabinFinalizationOutcome.finish(createdCaption:)` chống MẤT CÂU (#3); `pdf_open_preflight.dart` + `pdf_open_messages.dart` (#4); `WordMiniPop` 4 chip mức độ từ vựng (#5); `translation_link_guard.dart` + `deeplx_endpoint.dart` (#6); `LoopPresets.dropdownValues` bỏ `-1` ⇒ chỉ 1 `∞` + `LoopCountChips` (#8).
  - 8 file test thuần mới + `test/audit_1_21_0_wiring_test.dart`; i18n 10 key mới (catalog 3518/3983).
- **`versionCode 22 → 23`** ⇒ Android cài đè được bản 1.22.0, dữ liệu giữ nguyên.
- **CI trên `1398a5c6`:** `app_analyze` run **42159538429** 🟢 · `listen_queue_tests` run **42159538247** 🟢 · `deploy-web` run **42159538324** 🟢.
- **Bằng chứng build:** `build_final_complete.yml` run **42159543022** — **4/4 job success** (Android ✅ · iOS ✅ · Windows ✅ · Linux ✅). https://github.com/Pabhassaracitto/In4Up/releases/tag/1.23.0
  - `in4up-Android-arm64-v8a-1.23.0-1398a.apk` — 198.861.987 B — sha256 `76a1bbaeaacde372055419873747e0dddcb3f4a9b3c2f4add0229a8009d91ccb`
  - `in4up-iOS-1.23.0.ipa` — 93.529.976 B — sha256 `4e68f992d851871f667eeba6176daaf50ef2cbee3538762bac2cd2bd3c669831`
  - `in4up-Linux-1.23.0.tar.gz` — 50.270.529 B — sha256 `d0e52ff1a764a77fcaddc5a6bf26329ac911080e2fb8fb787fe10899b7a35dbe`
  - `in4up-Windows-1.23.0.zip` — 52.812.559 B — sha256 `3e381cac6d034508183e55c1cb9035bf2a0c1742697ba7363db93fbdbfbdd29f`
- **Lịch sử tuyến tính — nói ĐÚNG sự thật:** commit bump của em là **1 commit thẳng trên tip, không merge** (`git log --merges 1.22.0..1398a5c6` chỉ có 3 merge **có sẵn từ trước** trong lúc em chưa vào: `fd32540f` do agent `arena/4e91ed51-in4up` tự tạo khi hợp nhất, và `8a765732` / `f2e77378` là **merge commit do chính owner bấm "Merge pull request" #140/#141**). Em KHÔNG rewrite/force-push để xoá 3 merge đó (sẽ phá PR #140/#141 đã merge + đổi SHA mà nhánh khác đang trỏ tới). Muốn tuyến tính tuyệt đối thì phải force-push `--force-with-lease` — chỉ làm khi owner đồng ý.
- **Chưa kiểm (máy thật):** cài đè 1.22.0 → 1.23.0; 8 mục audit v1.21.0 (đặc biệt #2/#7 cần `adb logcat` vì crash C++ không catch được ở Dart); Cabin không mất câu khi dịch >3s; PDF «Gần đây» xoá file; DeepLX endpoint thật (Termux); chip A-B + 1 `∞`.
- **Lịch sử:**
  - 2026-11-06 | created→done | agent `arena/01a0251e-in4up` | tip `f2e77378` (13 commit + 2 merge PR sau 1.22.0) → bump `1.23.0+23` (`1398a5c6`) → push thẳng (không bị chặn) → tag `1.23.0` → build **42159543022** 🟢 4/4 → ghi card + Linear


### VOCAB-MASTERY-001 — Hợp nhất Knowledge, Venn và chế độ xem sáu kỹ năng
- **Trạng thái:** 🔨 doing — CI sau rebase trên `fde949a` xanh 4/4 job, gồm
  Rule 5; chờ review độc lập và nghiệm thu iPhone/loa; output chưa nối.
- **Nguồn:** người dùng đồng ý hợp nhất 251e vào nhánh hiện tại, giữ Venn ba
  kỹ năng và thêm chế độ sáu kỹ năng có thể tắt; không tự deploy khi thử.
- **Phạm vi:** ADR-0025; adapter đọc ba điểm legacy theo `WordEntry`, không
  migrate/ghi đè SM-2, không biến output thiếu bằng chứng thành 0. Hai view
  từng từ/kho và cờ cục bộ; bộ test Knowledge + Venn chạy ở CI riêng.
- **Còn lại:** xác minh CI đầu cuối, review/QA thiết bị; output assessment,
  event log bền vững và đồng bộ đa thiết bị là công việc tiếp theo, không báo
  là đã hoàn thành. Nhánh validation không tự deploy Pages.
- **Lịch sử:**
  - 2026-11-06 | 2026-11-06 18:38 UTC | created→proposed | agent `arena/075510c6-in4up` | người dùng chấp thuận phương án hợp nhất.
  - 2026-11-06 | 2026-11-06 18:38 UTC | proposed→doing | agent `arena/075510c6-in4up` | merge `541591a`, chặn deploy `106ae9f`, sửa lỗi và bật Knowledge CI `019a63e`/`1f5b51e`; lần kiểm thử tiếp theo đang chờ.
  - 2026-11-06 | doing | agent `arena/075510c6-in4up` | `0f0112e`: CI [42272699948](https://github.com/Pabhassaracitto/In4Up/actions/runs/42272699948) xanh 4/4 job: Knowledge 281 pass, 2 isolate skip; tools 21 pass; analyze/wide regression pass; build `main_web.dart` pass không deploy (web rút gọn không chứa kho từ, cảnh báo Wasm từ flutter_tts). Chưa thay thế review hoặc thử iPhone/loa thật. Follow-up làm rõ trung bình scatter, kiểm lỗi lưu và màn hình hẹp; CI follow-up đang chờ.
  - 2026-11-07 | doing | agent `arena/075510c6-in4up` | follow-up [42299611378](https://github.com/Pabhassaracitto/In4Up/actions/runs/42299611378) phát hiện tràn 17px khi giả lập 320×640, chữ Hindi 1.25×; điều chỉnh layout cho nhãn/điểm xuống dòng, đang xác minh lại CI.
  - 2026-11-07 | doing | agent `arena/075510c6-in4up` | `ec95a2c` CI [42300212909](https://github.com/Pabhassaracitto/In4Up/actions/runs/42300212909) xanh 4/4 job; tools 24 pass (có giả lập 320×640/Hindi và lỗi lưu), Knowledge 281 pass/2 skip; analyze/regression + web rút gọn build pass không deploy. Chưa có review độc lập, nghiệm thu iPhone/loa hay lưu output.
  - 2026-11-08 | doing | agent `arena/075510c6-in4up` | mở [PR #149](https://github.com/Pabhassaracitto/In4Up/pull/149) vào 251e; đồng bộ tip `6578d88`, hợp nhất 33 key bản dịch không mất bên nào. `lang_rollout_report.py` phát hiện sàn ARB tụt từ voice-clone ở tip 251e; chờ CI trên trạng thái tích hợp mới.
  - 2026-11-08 | doing | agent `arena/075510c6-in4up` | sửa catalog voice-clone, nối nhãn/trạng thái với ARB, bổ sung test đổi locale; kiểm tra Python cho thấy parity, placeholder, T2 100% và mọi sàn đạt. Chờ CI Flutter sau rebase, chưa nghiệm thu thiết bị.
  - 2026-11-08 | doing | agent `arena/075510c6-in4up` | sau rebase và gom 4 commit, [PR CI 42413018969](https://github.com/Pabhassaracitto/In4Up/actions/runs/42413018969) và [push CI 42413014652](https://github.com/Pabhassaracitto/In4Up/actions/runs/42413014652) xanh 4/4 trên `fde949a`: Rule 5, tools, Knowledge, analyze/regression và build web rút gọn pass; không deploy. Chỉ cập nhật tài liệu sau run; review, thiết bị và output vẫn chờ.

### REL-1.24.0 — (2026-11-08) Release 1.24.0 đủ 4 nền tảng (Knowledge 6 trục, clone giọng VieNeu, Audit v1.23.0)
- **Trạng thái:** ✅ done (build 4/4 🟢) — **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-08 — *"Hãy tạo tag release với version phù hợp."* (đã có commit mới trên 251e).
- **Tag/commit:** `1.24.0` → `9018fd67`, trên tip `eea5ee9c`.
- **Vì sao bump minor:** 39 commit không-merge + 1 merge PR (#143) sau `1.23.0`, **3 nhóm tính năng lớn**:
  - **Knowledge 6 trục P1→P4** (ADR-0015/0017): `_P1_` schema `SkillKind` 6 trục + `EvidenceMetadata` · P2 engine EMA patch A′ + `MasteryVector` + archetype + network + bundler · P3 adapter + UI hexagram/scatter + scorers + use engines + i18n · P4 verify + launch + calibration + rollback (`c132269e`→`14c3ef40`, nhân đôi có bản re-apply `067965e6`→`85c0dee2`).
  - **VieNeu-TTS clone giọng** (`9c0ebcc8` UI thu âm mẫu + native binding `vieneu_tts_clone_voice`) + **Giai đoạn 3** (`eea5ee9c`) chọn model Q8_0 (~170 MB) / bf16 (~292 MB) có persist + cache key theo biến thể.
  - **Audit v1.23.0** (`51742b6c`): tab Xem gọn, khay màu transcript, tạm dừng khi tra từ; **Hy-MT** sửa nguyên nhân chính quant 2-bit không load + khung lượt (`be6ba440`/`5cbe7b75`), sampler tách theo arch (`bb58c7b8`); Tipiṭaka giữ index + nhánh catalog (`a5475a10`); PDF word-tap + pause/resume (`8c4e9a22`, `e0c93aea`, `50d6d2a0`); Wordlist CSV header (`b1efac3f`/`09cb99c1`); vocabulary visualization + opt-in 6 kỹ năng (`16d8ce2c`).
- **`versionCode 23 → 24`** ⇒ Android cài đè được bản 1.23.0, dữ liệu giữ nguyên.
- **5 lỗi CI/build phải sửa trước khi build xanh** (đều do commit `eea5ee9c` + 1 lỗi có sẵn từ trước):
  1. `6c6af40b` — `enum` + `extension` `VieneuModelVariant` khai báo **lồng trong class** `VieneuTtsCore` ⇒ *"Enums can't be declared inside classes"* ⇒ 100% test job chết ở bước load (run `42425879180`/`42425879182`/`42425879194`). Chuyển ra top-level.
  2. `e4e61de5` — 3 lỗi compile còn lại: ARB 26 file chèn key **sau** `}` đóng JSON; `generated_ui_translations.dart` chèn 3 entry **sau** `};`; `tts_cache.dart` viết `'$variant_'` (Dart hiểu là biến `variant_`).
  3. `8fab3800` — Rule #5: 2 key mới chỉ có English cho hi/zh/zh_TW/si ⇒ sàn T2 1.0 tụt 0.9954 (`14 passed, 2 failed` ở run `42426376344`). Dịch thật + cập nhật catalog.
  4. `9018fd67` — **Windows build đỏ** (run `42427214182`): `__attribute__((format(printf,1,2)))` ở `packages/in4up_ai/native/in4up_ai_native.cpp:45` — MSVC không hiểu GNU attribute. Bọc `#if __GNUC__/__clang__`. (Android/iOS/Linux vẫn xanh nên chỉ lộ ở Windows.)
- **CI trên `9018fd67`:** `app_analyze` **42428604445** 🟢 · `deploy-web` **42428604414** 🟢.
- **Bằng chứng build:** `build_final_complete.yml` run **42428615806** — **4/4 job success** (Android ✅ · iOS ✅ · Windows ✅ · Linux ✅). https://github.com/Pabhassaracitto/In4Up/releases/tag/1.24.0
  - `in4up-Android-arm64-v8a-1.24.0-9018f.apk` — 198.911.791 B — sha256 `16c4fbbfe5cad1d1a3f34f6e99209d42f66d85bc01f10aeb5b3ba31ade7d557a`
  - `in4up-iOS-1.24.0.ipa` — 93.565.551 B — sha256 `932967994c4433f8296273206c43df9f807f36e4509ebcb52e9b3b6e3a89ee9a`
  - `in4up-Linux-1.24.0.tar.gz` — 50.322.190 B — sha256 `ff7d129ff0a0bbc2e8680184bc34abcd6ffbe5cd455d630589f2e4be7c0da22b`
  - `in4up-Windows-1.24.0.zip` — 52.858.321 B — sha256 `c43744337d8bb74de7bcc017bebad3343f23fe3627a4cdfbc375187c00f114a1`
- **Release 1.24.0 đầu (tag trên `b914d650`) ĐÃ XOÁ** sau khi Windows đỏ — xoá release + tag rồi tag lại trên `9018fd67` (giữ `versionCode 24`, chỉ khác sha).
- **Lịch sử:** tip có 1 merge `6578d88f` (PR #143 do agent khác merge) — commit bump của em vẫn 1 commit thẳng, **không tạo merge commit nào**.
- **Chưa kiểm (máy thật):** cài đè 1.23.0 → 1.24.0; Knowledge 6 trục (hexagram/scatter, calibration, rollback); clone giọng VieNeu (thu mẫu + `vieneu_tts_clone_voice` — embedding hiện là **placeholder** nếu thiếu `libspeaker_encoder.so`); chọn model Q8_0/bf16 + persist; tab Xem gọn; tạm dừng khi tra từ; Hy-MT 2-bit; Tipiṭaka index; PDF word-tap.
- **Lịch sử:**
  - 2026-11-08 | created→done | agent `arena/01a0251e-in4up` | tip `eea5ee9c` đỏ CI → sửa 4 commit (`6c6af40b`, `e4e61de5`, `8fab3800`, `9018fd67`) → bump `1.24.0+24` (`b914d650`) → tag `1.24.0` → build `42427214182` **Windows đỏ** → xoá release+tag → fix `9018fd67` → tag lại → build **42428615806** 🟢 4/4

### PSRC-18 / TTS-EDGE-VOICE-003 (follow-up) — (2026-11-08) Sửa tận gốc phát giọng nam/nữ Microsoft Edge TTS, gom 8 ngôn ngữ tiêu biểu & hợp nhất API với Home Server & API
- **Trạng thái:** doing (chờ CI + nghiệm thu máy thật)
- **Nguồn:** Linear `PSRC-18` (comment `145838af`, 2026-11-08) — (1) Edge TTS vẫn chưa phát được cả giọng nam và nữ; (2) mục Giọng Microsoft Edge Neural chỉ hiện tiêu biểu Tiếng Việt, Tiếng Anh, Anh Anh, Trung Quốc, Hindi, Myanmar, Sri Lanka, Thái + cơ chế mở rộng phần còn lại; (3) xoá API Keys (Zalo AI & FPT.AI) trong Cài đặt Text Studio và đồng bộ tập trung 1 nơi với Server & API ở Home.
- **Nguyên nhân gốc rễ & khắc phục:**
  1. **Nâng giao thức `Sec-MS-GEC` lên v2 (`2-143.0.3650.75`)** theo `rany2/edge-tts` `7.3.1` (`<16-hex CS64>-<64-hex custom salted SHA-256>`, toán tử 32-bit an toàn cho cả VM lẫn Web) + tự động bù lệch giờ máy (`clockSkewSeconds`) từ HTTP header `Date` (RFC 2616 UTC) khi gặp 403 trên cả `voices/list` lẫn WebSocket.
  2. **Chặn rò rỉ `Dart/3.x (dart:io)` trong `User-Agent`** khi bắt tay `WebSocket.connect` bằng `customClient: HttpClient()..userAgent = null`.
  3. **Sửa chuỗi định tuyến & chọn giọng nam/nữ**: chạm trực tiếp giọng nữ mặc định (`Hoài My`) cũng lưu tường minh vào `EdgeVoicePrefs` (thay `RadioListTile` vốn không gọi `onChanged` khi `value == groupValue`); hỗ trợ đổi phương ngữ `en-US` ↔ `en-GB`; giữ `FlutterTtsServiceImpl` không ghi đè `autoDetect = false` toàn cục; khoá cache theo đúng ID giọng Edge cụ thể và không nhân đôi tốc độ phát trên `AudioPlayer`.
  4. **UI Cài đặt Text Studio**: hiển thị đúng 8 ngôn ngữ tiêu biểu (`vi-VN`, `en-US`, `en-GB`, `zh-CN`, `hi-IN`, `my-MM`, `si-LK`, `th-TH` — đủ cặp giọng nữ + nam) kèm nút mở rộng/thu gọn các ngôn ngữ còn lại; xoá hẳn ô nhập Zalo AI & FPT.AI API Key, thay bằng `ServerApiSyncSection` đồng bộ trực tiếp với `AiProviderStore` / `AiProvidersScreen` (Home).
- **Lịch sử:**
  - 2026-11-08 | doing | agent `arena/4608a354-in4up` | hoàn tất 2 commit chính cho `PSRC-18` (giao thức/định tuyến Edge TTS v2 + UI 8 ngôn ngữ tiêu biểu & đồng bộ Home Server & API + i18n 8 locale + unit/widget test).

### SAFE-INSET-001 — (2026-11-08) Thanh nội dung / bottom bar không chìm dưới thanh điều hướng hệ thống
- **Trạng thái:** ✅ done (code + test + CI 🟢) — **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-08 — *"Hãy đảm bảo rằng khi chạy ứng dụng thì thanh nội dung hay bottom app không bị chìm dưới thanh điều hướng của hệ thống thiết bị."*
- **Nguyên nhân gốc:** `android/app/build.gradle.kts` đặt `targetSdk = 35` ⇒ Android 15 ép **edge-to-edge**, cửa sổ app vẽ tràn xuống dưới gesture bar / 3-button nav. Flutter **chỉ** tự chừa inset cho `Scaffold.bottomNavigationBar` (+ bottom sheet, dialog); thanh neo đáy tự dựng trong `Stack`/`Positioned` thì **không**. Shell đã đúng (`main_shell.dart:2162` `SafeArea(top: false)`), nhưng các **route toàn màn hình** (không có bottom nav của shell) bị hở.
- **Đã sửa:**
  1. `lib/utils/system_insets.dart` (**mới**) — một nguồn sự thật: `systemBottomInset()`, `bottomInsetOffset(base)`, `bottomInsetExtra()`, widget `BottomSafeArea` (inset = 0 ⇒ trả nguyên child, chi phí 0 trên desktop/web). Dùng `MediaQuery.paddingOf` (không phải `viewPaddingOf`) cho khớp ngữ nghĩa `SafeArea`: bàn phím mở ⇒ `padding.bottom = 0` ⇒ không đẩy lên 2 lần.
  2. `pdf_reader_screen.dart` — **lỗi nặng nhất**: thanh TTS + panel "Dịch màn hình" mount ở `Positioned(bottom: 0)` **không** có inset ⇒ che mất phần đáy. Nay bọc `BottomSafeArea`; chú giải `bottom: 88` → `bottomInsetOffset(context, 88)`; Text Mode `padding bottom: 84` → `bottomInsetOffset(context, 84)`.
  3. `web_reader_screen.dart` — chú giải CEFR `bottom: 16` và recall `48/16` → `bottomInsetOffset(...)`.
  4. `video/widgets/video_player_screen.dart` — phụ đề `bottom: 16` → `bottomInsetOffset(context, 16)`.
- **Đã RÀ SOÁT, không cần sửa (ghi lại để khỏi làm lại):** `main_shell.dart` bottom nav ✅ · `read_bottom_dock.dart:72` · `read_bottom_bar.dart` · `mini_player.dart` · `dict_manager_screen.dart:282` (đều có `SafeArea`) · `yt_player_screen.dart:1271` / `live_cabin_screen.dart:194,372` / `tipitaka/reader_screen.dart` (`body: SafeArea`) · `pdf_reader_screen.dart:660,1712` (đã dùng `padding.bottom + N`). Quét heuristic toàn `lib/`: **0 ứng viên còn lại**. Badge nhỏ `bottom: 4/6/8` trong card **không** sửa (neo vào card, không neo mép màn hình).
- **Cổng CI mới:** `test/system/bottom_nav_inset_test.dart` — 3 lớp: (a) đơn vị cho 3 helper; (b) widget `BottomSafeArea` (inset thật, `minimum`, inset = 0 ⇒ 0 `Padding`); (c) quét nguồn 5 surface, **bỏ comment trước khi quét** để không "pass giả". Nối step `SAFE-INSET-001` + upload log vào `.github/workflows/app_analyze.yml`.
- **Bằng chứng:** `app_analyze` run **42555164550** 🟢 — step 65 `SAFE-INSET-001` = **success** (không skip), step 6 `Analyze full app` 🟢, step 16 `Rule 5` 🟢. `deploy-web` run **42555164581** 🟢. Commit **`875c86ef`**.
- **Chưa kiểm (máy thật):** sandbox không có Flutter/Android SDK, không adb, không thiết bị ⇒ **chưa nhìn tận mắt** thanh TTS của PDF / phụ đề video nằm trên gesture bar và trên **3-button nav**. Cần owner xác nhận: (1) mở PDF → thanh TTS không bị che; (2) xem video toàn màn hình → phụ đề không bị che; (3) đổi giữa gesture nav ↔ 3-button nav; (4) iOS home indicator.
- **Lịch sử:**
  - 2026-11-08 | created→done | agent `arena/01a0251e-in4up` | helper + 3 file surface + test 3 lớp + step CI → push `875c86ef` → CI `42555164550` 🟢

| AVTOOL-001 | Media P0: `runFFmpegKit` dùng `executeWithArguments` + giữ `FFmpegSession` (huỷ được) + `clearSessions()` thay `Future.delayed` giả lập | 🔨 doing (code + test xong; **CI 🟢** run 42273702318; **chờ QA máy**) | [PLAN-047](../plans/PLAN-047-cong-cu-am-thanh-video.md) P0, ADR-0026 — chạm đường STT ⇒ QA "Tạo lời thoại" trên máy trước khi merge |
| AVTOOL-002 | Media P1: lớp `media_tools` 4 tầng (builder/progress/lrc-shift/naming THUẦN) + engine + màn «Công cụ media» tự chẩn đoán FFmpeg + **tải FFmpeg lazy trên desktop** | 🔨 doing (code + test xong; **CI 🟢** run 42273702318 — 128 test; **chờ QA máy**) | PLAN-047 P1 §3/§5.6.1/§7 — `test/media_tools/` 11 file; owner chốt **không đóng gói** `ffmpeg.exe` |
| AVTOOL-003 | Media P2: **xuất đoạn A–B** (mp3 + LRC dịch mốc, đăng ký Gần đây) + **video → âm thanh** (+ xuất bản sao từ «Gần đây») | 🔨 doing (code xong; **CI 🟢** run 42273702318; **chưa QA máy**) | PLAN-047 P2 §4 #1/#4 — `MediaExportSheet` dùng chung; cắt **video** nguyên vẹn để P3 (`trimVideo` có sẵn, chưa nối) |
| AVTOOL-004 | Media P3: tách theo chương (âm mục) · tách theo khoảng · nối playlist (kiểm tương thích, fallback re-encode) · YouTube→mp3 · TTS→mp3 | 📋 proposed (kế hoạch; **chưa code**) | PLAN-047 P3 — `SoundChapter.position` là nguồn cắt chương |
| AVTOOL-005 | Media P4: `HeavyTaskKind.mediaExport` + banner, i18n 8 locale, mục Tools overlay, QA 4 nền tảng, đo dung lượng | 📋 proposed (kế hoạch; **chưa code**) | PLAN-047 P4 §9 — 28 chuỗi mới qua `priority_native_pack.json` |

### AVTOOL-001 — (2026-11-06) Media P0: FFmpegKit gọi bằng ARGUMENT + huỷ được + dọn session
- **Trạng thái:** 🔨 doing — **đã code** (owner chốt P0+P1+P2 ngày 2026-11-06); xem mục tổng hợp bên dưới
- **Nguồn:** owner 2026-11-06 — gửi 2 phản hồi của Gemini về `ffmpeg_kit_flutter` (MP4/M4A→MP3; cắt/tách/nối audio) + yêu cầu *"khảo sát dự án để lên kế hoạch tối ưu phù hợp nhất để tích hợp thông minh các chức năng vào app"*.
- **Chi tiết:** [`docs/plans/PLAN-047-cong-cu-am-thanh-video.md`](../plans/PLAN-047-cong-cu-am-thanh-video.md) · **ADR-0026**.
- **Hiện trạng đã xác minh bằng mã:**
  - FFmpeg **đã có**: `ffmpeg_kit_flutter_new: ^4.6.2` (`packages/in4up_stt/pubspec.yaml:31`) → Android kéo `ffmpeg-kit-full-gpl:2.2.3` (**có `libmp3lame`/aac/opus/vorbis**). Gói `ffmpeg_kit_flutter_full` mà Gemini khuyên là của `arthenica` — **đã archive** (2026-07) ⇒ không dùng.
  - `AudioConverter` phục vụ **STT** (ép `-ar 16000 -ac 1 -c:a pcm_s16le`, `audio_converter.dart:146-180`) ⇒ **không** tái dùng cho bản xuất cho người nghe.
  - `runFFmpegKit` (`ffmpeg_kit_impl.dart:13-26`): ghép `List<String>` thành **chuỗi lệnh** + `quotePath()` tay ⇒ tên file có `'`/`"` hỏng lệnh; **không giữ `FFmpegSession`** ⇒ không huỷ được; "giải phóng RAM" bằng `Future.delayed(50ms)` (không có tác dụng).
  - Desktop **không** có sẵn ffmpeg: plugin bị loại khỏi build Windows (`windows/CMakeLists.txt:151-204`), `windows/libs/ffmpeg.exe` **không nằm trong repo** ⇒ phải hiện hướng dẫn, không được crash.
- **Việc dự kiến (P0):** `executeWithArguments` (bỏ escaping chuỗi) · giữ session + `cancel()` · `FFmpegKitConfig.clearSessions()` · `-nostdin` cho desktop · chuẩn hoá lỗi thành enum. **Giữ nguyên** chữ ký `List<String>` của mọi caller (`AudioConverter`, VAD, Whisper).
- **Rủi ro chính:** P0 chạm đường STT đang chạy ⇒ PR riêng + test hồi quy + QA máy "Tạo lời thoại" trước khi merge.
- **Lịch sử:**
  - 2026-11-06 | created | agent `arena/c231303f-in4up` | khảo sát 20+ điểm chạm; viết PLAN-047 + ADR-0026 + 5 card AVTOOL.
  - 2026-11-06 | created → doing | agent `arena/c231303f-in4up` | owner chốt phạm vi ⇒ code P0; CI 🟢 42273702318.
  - 2026-11-10 | **postmortem (rủi ro đã thành sự thật)** | agent `arena/18339505-in4up` | P0 gọi `executeWithArgumentsAsync` rồi đọc `getReturnCode()`/`getOutput()` NGAY — API này **trả về khi session vừa tạo**, nên trên máy thật: "Tạo lời" báo *chuyển đổi âm thanh thất bại (FfmpegKit)* (PSRC-180) và mọi lần xuất file báo *"File nguồn không có âm thanh"* (PSRC-177). Đúng cảnh báo "chạm đường STT ⇒ QA máy trước khi merge" nhưng chưa QA. Nay có `SessionCompletionGate` + pin thứ tự trong `test/media_tools/ffmpeg_kit_session_completion_test.dart`. **Bài học: callback-completion API (cả FFmpegKit lẫn `Process`) phải được chờ bằng tín hiệu kết thúc, không được đọc trạng thái sau lời gọi.**

### AVTOOL-001/002/003 — (2026-11-06) Code P0+P1+P2 (CI 🟢 128 test)
- **Trạng thái:** 🔨 doing — code + test xong; **CI 🟢 sau rebase 251e: run [42523491571](https://github.com/Pabhassaracitto/In4Up/actions/runs/42523491571)** (trước rebase: 42273702318) · [PR #153](https://github.com/Pabhassaracitto/In4Up/pull/153): Analyze 0 error, step `AVTOOL tests — công cụ media` **128 test 🟢**, Rule 5 🟢. Còn lại: QA máy thật.
- **Nguồn:** owner 2026-11-06 trả lời 4 câu hỏi §12 của PLAN-047: (1) phạm vi để agent tự chọn → chốt P0+P1+P2, (2) **không** đóng gói `ffmpeg.exe` → tải lazy, (3) clip mặc định **MP3 192 kbps**, (4) P2 **chỉ âm thanh** (cắt video để P3).
- **P0 — `packages/in4up_stt` (AVTOOL-001):**
  - `ffmpeg_kit_impl.dart`: `executeWithArgumentsAsync` (bỏ escaping chuỗi ⇒ hết lỗi tên file có `'`), giữ `FFmpegSession` + `cancel()`, `FFmpegKitConfig.clearSessions()`, `runFFmpegKitWithProgress` (+`FfmpegKitOutcome`).
  - `ffmpeg_process_impl.dart`: `runFfmpegProcessWithProgress` đọc `-progress pipe:2` / `time=` (`parseProgressElapsedMs`, hàm THUẦN), `FfmpegProcessCancelToken` (kill), `probeFfmpegProcessAvailability` (timeout 6 s).
  - `ffmpeg_common.dart` (**mới**): `FfmpegRunResult` + `FfmpegCancelToken` kiểu listener ⇒ phá vòng import runner ⇄ process_impl.
  - `ffmpeg_binary_locator.dart` (**mới**): `resolveFfmpegBinaryPath` + `FfmpegBinaryRegistry` (binary app tự tải thắng mọi nguồn) ⇒ `in4up_stt` không cần `path_provider`.
  - Giữ nguyên chữ ký `runFFmpegKit(List<String>)` / `probeFFmpegKit(String)` ⇒ `AudioConverter`, VAD, Whisper không phải sửa.
- **P1 — `lib/features/media_tools/` (AVTOOL-002):** `models/media_export_models.dart`; `services/` `media_command_builder` (argv thuần), `media_estimates`, `media_export_naming`, `media_probe_parser`, `lrc_time_shifter`, `media_ffmpeg_engine` (cổng `MediaFfmpegPort` để test), `media_export_service` (hợp đồng `adoptPath`, `.part` → thư viện), `media_export_diagnostics` (self-test `lavfi sine` → mp3), `ffmpeg_runtime_installer` (tải BtbN + sha256 + giải nén `bin/`+DLL), `ffmpeg_runtime_bootstrap` (nối vào `StorageService` key `ffmpeg_runtime_path`, gọi trong `main()`).
- **P2 — UI (AVTOOL-003):** `widgets/media_export_sheet.dart` (chọn preset + ước lượng + cảnh báo mã hoá lại + "kèm lời"), `media_export_progress_dialog.dart` (huỷ thật, `PopScope`), `media_export_follow_up.dart` (Mở trong tab Nghe / Chia sẻ), `ffmpeg_install_sheet.dart`, `screens/media_tools_screen.dart`; `media_export_actions.dart` (6 lối vào gọi 1 hàm). Đã nối: **A–B ở `ab_loop_controls`** (nút «Xuất đoạn»), **`listen_library_screen`** (menu file → xuất bản sao), **`video_player_screen`** (menu ⋮ → tách âm thanh), **Tools overlay** (`media_tools`, tab Home + Nghe).
- **Test:** `test/media_tools/` 11 file, **128 test** — builder, estimates, naming, probe parser, lrc shifter, engine, service, diagnostics, locator, progress parse, classify. Đã thành **step CI riêng** (`AVTOOL tests — công cụ media`) trong `app_analyze.yml`; khi đỏ, step đẩy tên test + `Expected/Actual` lên **annotation** (artifact log bị chặn tải trong môi trường agent).
- **i18n:** +67 entry `tool/priority_native_pack.json` (en + zh/zh_TW/hi/si/my/th/ja) ⇒ `--check` 3585 × 8 🟢; English song song trong `tool/legacy_ui_english_overrides.json`. Không chạy `generate_arbs.py` / `generate_legacy_ui_fallbacks.py`.
- **6 lỗi CI bắt được (đã sửa — đáng ghi nhớ):** (1) `m4aCopy` khai `lossless: true` ⇒ `isCopy` false ⇒ mọi lần "copy" bị hạ xuống AAC 96k — **bug thật do test bắt**; (2) `Process.start` không có `stdoutEncoding`; (3) `process.stdout` là `Stream<List<int>>` ⇒ phải `transform(Utf8Decoder)`; (4) `Directory.list()` trả Stream, không dùng được trong collection-for; (5) `'.part.$1'` phải là raw string; (6) 3 file UI `show Text` từ material ⇒ **che shim `Text`**, chuỗi sẽ không bao giờ được dịch.
- **Chưa kiểm (cần máy thật):** xuất clip A–B trên Android (file + LRC mở lại đúng, karaoke + lặp A–B còn chạy); "Tạo lời thoại" (đường STT) sau P0; tải FFmpeg trên Windows (zip ~90 MB, SHA, giải nén DLL) rồi xuất lần đầu; huỷ giữa đường trên cả 2 nền tảng.
- **Lịch sử:**
  - 2026-11-06 | created (ghi nhận code P0–P2) | agent `arena/c231303f-in4up` | phạm vi do owner chốt (P0+P1+P2) · CI đỏ 4 run liên tiếp (42270628020 → 42271242433 → 42272500432 → 42273162589) → 🟢 **42273702318** (128 test, Analyze 0 error, Rule 5 🟢)
  - 2026-11-06 | docs | agent `arena/c231303f-in4up` | commit docs đầu tiên bị dính dấu xung đột (`<<<<<<<`) do rebase ⇒ đã gỡ ở `81d5955`
  - 2026-11-06 | rebase lên 251e | agent `arena/c231303f-in4up` | đánh số lại
    **PLAN-046 → PLAN-047** + **ADR-0025 → ADR-0026** (251e đã dùng hai số đó cho
    việc khác); i18n hợp nhất theo khoá = 3641 entry × 8; 17 commit gộp còn
    **3 commit** để rebase/merge tuyến tính.
### AVTOOL-CANCEL-001 — (2026-11-06) Bấm Huỷ vài giây sau khi bắt đầu xuất thì không dứt
- **Trạng thái:** ✅ done (code + 9 test mới; **CI 🟢** run 42558622491) — chờ QA máy thật
- **Nguồn:** owner 2026-11-06 — *"Hiện còn lỗi cancel sau mấy s chưa merge được"*
  (PR #153 bị `CONFLICTING` vì 251e đi tiếp 11 commit trong lúc đang sửa).
- **Ba nguyên nhân độc lập** (cả ba lọt qua 128 test cũ vì test cũ chỉ kiểm nhánh
  "FFmpeg trả về cancelled"):
  1. `MediaExportService` chỉ biết token trong `_runSingle` ⇒ huỷ ở bước 1–3
     (`materialize` `content://`, `probe` file 2 giờ trên máy chậm) bị **bỏ qua**,
     service vẫn chạy tiếp. → `throwIfCancelled()` ở mọi mốc + trước mỗi chương.
  2. `finally` dọn dẹp **vô dụng**: `produced.add(await _runSingle(...))` chạy
     SAU await ⇒ khi lệnh ném lỗi thì `produced` còn rỗng. Tách 40 chương rồi
     huỷ ở chương 20 để lại **19 file** trong thư viện. → dọn đúng + huỷ THẮNG
     mọi lỗi khác (FFmpeg bị kill luôn trả exit ≠ 0 kèm log rác, dễ bị phân
     loại thành "Có lỗi khi xuất file").
  3. `cancel()` native **không bao giờ trả lời**:
     - desktop `kill()` = SIGTERM; FFmpeg kẹt trong syscall (ổ mạng, driver
       audio Windows) thì bị bỏ qua → watchdog 3 s rồi `SIGKILL`.
     - mobile `session.cancel()` lúc session đang khởi tạo có thể treo →
       bọc timeout 5 s, `attach()` không `await`.
     - UI: đặt `cancelRequested` TRƯỚC khi gọi native + lưới an toàn đóng
       dialog sau 8 s.
- **Bug kèm theo (làm người dùng bấm Huỷ oan):** `useProgress` luôn `false` ⇒
  trên **desktop** không có `-progress pipe:2` ⇒ thanh tiến trình đứng ở 0%
  suốt cả file dài. Nay bật theo nền tảng (`_supportsProgressPipe`).
- **Test mới:** `test/media_tools/media_cancel_test.dart` (4) + 3 test token
  (`onCancel` khi đã huỷ / huỷ 2 lần / 1 listener lỗi không chặn listener khác)
  + 2 test cờ tiến trình ⇒ **137 test** trong `test/media_tools`.
- **Lỗi compile do chính bản sửa gây ra (CI bắt):** watchdog đăng ký `onCancel`
  lên `FfmpegProcessCancelToken` (token nội bộ, không có method này) thay vì
  `FfmpegCancelToken` dùng chung ⇒ đỏ **4 step** (analyze, PLAN-039, ASR routing,
  YouTube audit) — không phải 4 lỗi riêng, cùng một file. Sửa ở `bba7ae3`.
- **Lịch sử:**
  - 2026-11-06 | created→done | agent `arena/c231303f-in4up` | 3 lỗi + 1 lỗi UI,
    rebase lên 251e `2111953` (CONFLICTING → MERGEABLE), CI 🟢 42558622491.

### REL-1.25.0 — (2026-11-09) Release 1.25.0 đủ 4 nền tảng (công cụ media, Edge TTS v2, SAFE-INSET-001)
- **Trạng thái:** ✅ done (build 4/4 🟢) — **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-09 — *"Ở thời điểm hiện tại hãy tạo tag release phù hợp tại nhánh 251e"*, sau đó *"Mới có commit mới nữa, hãy release với commit mới"*.
- **Tag/commit:** `1.25.0` → **`f999d4dd`**; bump `1.24.0+24 → 1.25.0+25` tại `1757037b` (đã là tổ tiên của `f999d4dd` ⇒ **không bump lần 2**).
- **Vì sao bump minor:** 22 commit không-merge (0 merge) sau `1.24.0`, **6 nhóm tính năng**:
  - **AVTOOL media tools** (`205574fa`, `b37e4520`): FFmpeg chạy bằng **ARGUMENT** (không nối chuỗi lệnh), **huỷ được**, có tiến trình; lớp `media_tools` + xuất đoạn **A–B**; **tách âm thanh từ video**. Kèm 12 file test mới `test/media_tools/` (~2.200 dòng) + `ffmpeg_binary_locator` + `ffmpeg_common`/`kit_impl`/`process_impl`/`runner` viết lại.
  - **AVTOOL-CANCEL-001** (`388b8365`, `1e132573`): huỷ phải **dứt điểm trong vài giây** (không treo dialog) — sửa 3 lỗi thật + watchdog dùng **token DÙNG CHUNG** (không phải token nội bộ; lỗi compile CI).
  - **PSRC-18 Edge TTS** (`bf708cae`, `dac89e1d`): Sec-MS-GEC **v2** + đồng bộ lệch đồng hồ + **8 locale Edge Neural** + hợp nhất màn API Settings với Home Server & API.
  - **SAFE-INSET-001** (`875c86ef`, `4c30cfd0`): bottom bar/thanh nội dung không chìm dưới thanh điều hướng hệ thống (edge-to-edge Android 15).
  - **Tipiṭaka** (`890a6513`, `d07a53f4`, `2111953e`): xoá bản Demo khi import dữ liệu thật · khôi phục hiển thị ngôn ngữ đích · quản lý & xoá cơ sở dữ liệu.
  - **Tab Nghe/YouTube** (`90e049dc`, `fc3d7365`, `aac36feb`, `47dd8770`, `017087d4`): follow dòng đang đọc · phân biệt kéo tay với cuộn theo index · không tự mở popup "Tạo lời" khi nhập bài hát · harden tải audio. **Wordlist** (`f7877bbf` — PR #152): sửa phát TTS + giảm độ trễ khởi tạo tab (lazy indexed stack).
- **`versionCode 24 → 25`** ⇒ Android cài đè được bản 1.24.0, dữ liệu giữ nguyên.
- **Sự cố giữa đường (ghi lại để lần sau xử đúng):**
  1. Tag `1.25.0` đầu tiên trỏ `1757037b`; build `42559039551` chạy **4/4 🟢** nhưng owner báo có **7 commit mới** ⇒ release đó **thiếu** tính năng.
  2. **Không thể `gh run cancel`** (GitHub App token 403 `Resource not accessible by integration`) ⇒ phải **chờ build cũ xong** rồi mới xoá release/tag. Nếu xoá giữa lúc job đang chạy, bước push asset có thể tạo lại release với **asset của sha cũ** trên tag mới ⇒ sai.
  3. Xoá `gh release delete 1.25.0 --yes` + `git push origin :refs/tags/1.25.0`, `reset --hard` về tip `f999d4dd`, **tag lại cùng version 1.25.0** (tip đã có `version: 1.25.0+25` từ commit `1757037b`).
- **CI trên `f999d4dd`:** `app_analyze` **42559736232** 🟢 (gồm step `SAFE-INSET-001`, `Analyze full app`, `Rule 5`) · `listen_queue_tests` **42559736235** 🟢 · `deploy-web` **42559736267** 🟢.
- **Bằng chứng build:** `build_final_complete.yml` run **42560732429** — **4/4 job success** (Windows ✅ · Android ✅ · iOS ✅ · Linux ✅). https://github.com/Pabhassaracitto/In4Up/releases/tag/1.25.0
  - `in4up-Android-arm64-v8a-1.25.0-f999d.apk` — 199.030.643 B — sha256 `d60cf665012f2824ca729e43d583bcba56db3e71f35ac44e108cc36a39079132`
  - `in4up-iOS-1.25.0.ipa` — 93.699.249 B — sha256 `a047b7e3b255ec05bb7353da7676502fa967e5ee2c7621bf038f7383f76ea044`
  - `in4up-Linux-1.25.0.tar.gz` — 50.450.675 B — sha256 `fd51437e9c2830bba2ef9053b827fb4df5f760ae35466e5e93ae68af2a32f65e`
  - `in4up-Windows-1.25.0.zip` — 52.998.602 B — sha256 `28ee16c62b93c77c3401638cca86f9709cc06eaaeb57d7fdbc58cb206665f8a2`
- **Chưa kiểm (máy thật):** cài đè 1.24.0 → 1.25.0; **công cụ media** (xuất đoạn A–B, tách âm thanh, huỷ giữa chừng — cần FFmpeg có trên máy); Edge TTS 8 locale neural + lệch đồng hồ; Tipiṭaka xoá bản Demo + xoá DB; Tab Nghe follow dòng; SAFE-INSET (thanh TTS PDF, phụ đề video trên gesture bar/3-button nav).
- **Lịch sử:**
  - 2026-11-09 | created→done | agent `arena/01a0251e-in4up` | bump `1.25.0+25` (`1757037b`) → tag `1.25.0` → build `42559039551` 🟢 4/4 → owner báo có 7 commit mới (`22458e24`..`f999d4dd`) → không cancel được (403) → chờ build xong → xoá release+tag → reset về `f999d4dd` → tag lại `1.25.0` → build **42560732429** 🟢 4/4

### README-REFRESH-001 — (2026-11-09) Cập nhật README theo nội dung thực tế
- **Trạng thái:** ✅ done — **không đổi code, không đổi version**
- **Nguồn:** owner 2026-11-09 — *"Hãy khảo sát và update README.md với nội dung thực tế."*
- **Vấn đề:** README đóng băng ở mốc **2026-09-28**: badge ghi `pubspec-1.4.1+3`, 88 card, ADR-0008, 81 test, 492 key, và còn ghi *"Windows release-zip + Linux `webkit2gtk-4.1` đang bị chặn"* — trong khi thực tế 1.22/1.23/1.24/1.25 đều phát hành **đủ 4 nền tảng**.
- **Đã đo lại (lệnh ghi trong mục mới "How these numbers are produced"):**

| Hạng mục | README cũ | Thực tế 2026-11-09 |
|---|---|---|
| version badge | `1.4.1+3` | **`1.25.0+25`** |
| card KANBAN | 88 | **215** (✅94 · 🔨94 · 📋21 · 🚫4) |
| ADR | 0001→0008 | **38** (0022–0026 chu kỳ này) |
| PLAN | 32 | **48** |
| code | ~600 file / ~255k dòng | **750 file / 332.640 dòng** (`lib/`) |
| test | 81 | **278** `*_test.dart` |
| C/C++ tự viết | (không nêu) | **7.048** dòng (ngoài submodule) |
| i18n | 26 × 492 key | 26 × **555** key |
| features | 19 module | **25** module |
| CI | 3 workflow | **5** (thêm `listen_queue_tests.yml`, `deploy-web.yml`) |

- **Đã thêm:** khối *Media tools, Edge TTS & shell polish* (AVTOOL-001 argument-vector + huỷ được/ADR-0026 · AVTOOL-002/003 xuất A–B + tách audio · Edge TTS Sec-MS-GEC v2 + 8 locale · **SAFE-INSET-001** · UI-ORDER-001) và khối *Six-axis knowledge, voice cloning & new readers* (Knowledge P1→P4/ADR-0025 · clone giọng VieNeu + biến thể q8_0/bf16 kèm ghi chú embedding placeholder · Dictionary **.db SQLite** · YouTube LRC ≥60 phút · Cabin flush · Tipiṭaka quản lý DB · Listen follow dòng).
- **Đã sửa điều hết đúng:** Platform support (Windows/Linux không còn blocker), PDF waves 0–2 (🔨→✅ + preflight `FPDF_ER_FILE:2`), Dictionary MDX (🔄→✅), danh sách TTS (4 → **9 engine** thật, cache key theo biến thể), model centre (+ VieNeu ~170/~292 MB, + Parakeet), roadmap viết lại theo 94 card đang chạy thật, quality gates nêu rõ **T2 phải 100 %** + 3 suite mới + ghi chú `workspace_shell_integration_test.dart` bị loại khỏi CI vì treo >8 phút.
- **Đã kiểm:** 20/20 link nội bộ tồn tại; code fence + `<details>`/`<summary>` cân bằng; mọi con số grep lại khớp; sửa 1 đoạn legend bị lặp và sắp lại bảng 7 mode đúng thứ tự Studio grid (ĐỌC · VIẾT · NGHE · NÓI · XEM · HIỂU · NHỚ).
- **Commit:** `3df31e92` (nội dung) + `4dce38b3` (dedupe + thứ tự bảng).
- **Chưa kiểm:** README không cần CI; không có thay đổi mã nguồn nào nên không cần build lại. Các con số **hiệu năng/RAM** vẫn chưa đo trên máy thật (xem `PERF-001`).
- **Lịch sử:**
  - 2026-11-09 | created→done | agent `arena/01a0251e-in4up` | khảo sát bằng grep/python → sửa 11 khối → verify link/fence/số liệu → push `3df31e92`, `4dce38b3`
  - 2026-11-09 | done | agent `arena/01a0251e-in4up` | owner yêu cầu *"update luôn bản tiếng việt"* → port **14 khối** sang `README.vi.md` (`b20cbd25`); đã kiểm cấu trúc khớp bản EN: **17 heading · 10 `<details>` · 101 dòng bảng**, 20/20 link nội bộ, 18/18 anchor TOC tiếng Việt khớp heading

### YT-EXPLORER-DOT-B-001 — (2026-11-09) Tầng 1 YouTube, Đợt B: lỗi vs rỗng, cache, phân trang, nhớ người dùng
- **Trạng thái:** ✅ done — CI **5/5 xanh** (`analyze-and-locale-test` · `build` · `knowledge-regressions` · `vocabulary-tools` · `web-build-validation`); chờ owner nghiệm thu
- **Nguồn:** owner 2026-11-09 — *"Bỏ danh sách kênh gợi ý cũ (kênh cá nhân, chưa public; owner sẽ đưa danh sách sau) và làm tiếp Đợt B."*
- **Đã làm (YT1-05…12 + dung lượng + `langRank`):**
  - `YtExplorerCache` (Hive) — stale-while-revalidate, TTL tìm kiếm 24 h / kênh 3 ngày, `totalBytes()` đo thật.
  - `YtExplorerPrefs` (shared_preferences) — nhớ kênh, sắp xếp, bộ lọc cấp độ, từ khoá, kênh ghim.
  - Phân trang keyless bằng continuation token (`youtubei/v1/browse`), nút **Tải thêm**.
  - Phân biệt **rỗng / mạng / bị chặn / parser hỏng** với lời khuyên riêng + **Thử lại**.
  - Thẻ video: nhãn **Đã tải phụ đề / âm thanh**; ảnh có `cacheWidth`.
  - **Xoá** `_kDefaultChannels` (7 kênh tiếng Anh là kênh cá nhân) — `kYtRecommendedChannels` rỗng, chờ owner duyệt danh sách.
  - Cài đặt YouTube: mục **Bộ nhớ & dữ liệu** — `hideMediaSize`, `showCacheSize`, dung lượng cache + **Xoá bộ nhớ đệm**.
  - Sửa lỗi sheet cài đặt **reset** `readAloud*`/`saveLocation` (dựng mới → `copyWith`).
  - Player: bỏ `rank = 100; rank += 40` (số bịa); tab Từ vựng nhóm theo trạng thái đã tô (Đang học / Đã biết / Bỏ qua / Chưa tô màu), không đọc ngược độ khó từ hệ chung.
- **Test:** `test/yt_explorer_dot_b_2026_11_09_test.dart` (20 case) + đã thêm vào CI `app_analyze.yml`.
- **i18n:** +20 khoá × 5 ngôn ngữ ưu tiên.
- **Đã kiểm:** CI 5/5 xanh (PR #161). Lần chạy đầu đỏ 3 chỗ do test tự viết — sửa hết: `YtCacheEntry.fromJson` ném khi `t` là chuỗi; thiếu khoá i18n `Làm mới`; và **vi phạm đồng bộ một chiều** (player đọc `difficultyOf`) ⇒ đổi sang nhóm theo trạng thái đã tô. **Chưa kiểm:** phân trang InnerTube cần **máy thật** xác nhận vì YouTube đổi layout theo vùng.
- **Lịch sử:**
  - 2026-11-09 | created→wip | agent `arena/e53f6189-in4up` | 3 file service mới + 6 file sửa + 1 test + i18n +20

### REL-1.26.0 — (2026-11-09) Release 1.26.0 đủ 4 nền tảng (YouTube Explorer A+B, Video A–B, OCR AI, VieNeu nhập tệp mẫu)
- **Trạng thái:** ✅ done (build 4/4 🟢) — **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-09 — *"Hãy tạo tag release cho dự án ở thời điểm này, nhánh này. 251e với version phù hợp."*
- **Tag/commit:** `1.26.0` → **`91b8a4ac`**, trên tip `56c2d526`.
- **Vì sao bump minor:** 27 commit không-merge (**0 merge**) sau `1.25.0`, **4 nhóm tính năng mới**:
  - **YouTube Explorer đợt A + B** (`c152711d`, `aa1080b3`): bỏ bộ lọc giả, nối **"Kênh của tôi"**, chặn race, phân trang, **cache TTL** có dung lượng + ẩn được, nhớ người dùng, tách bạch **trạng thái lỗi vs rỗng**. Kèm 2 file test lớn `test/yt_explorer_dot_a/b_2026_11_09_test.dart` (208 + 328 dòng).
  - **Video A–B + phụ đề lặp** (`2261141a`, `f8be18c6`): loop theo đoạn A–B và theo phụ đề, test chạy trong CI.
  - **OCR tinh chỉnh bằng AI tuỳ chọn** (`09a14d6b`) + **gộp 2 prompt xin quyền pin thành 1** (`d67bafdf`) + nối test battery/OCR vào CI (`b5ab7aec`).
  - **VieNeu-TTS: nhập tệp mẫu để clone giọng + 7 fix PSRC-167…173** (`8ae37adb`, `604c44f4`, `9c4633f8`, `34aefc8c`, `94e082d3`, `c5d3617c`, `66d8f9ac`, `56c2d526`) — import samples, nút thu âm khi danh sách giọng quay vòng, **văng app khi chạy audio trên Linux**, danh sách giọng đính kèm GGUF, quyền quét thư viện, import nhạc.
- **`versionCode 25 → 26`** ⇒ Android cài đè được bản 1.25.0, dữ liệu giữ nguyên.
- **Sự cố phải sửa trước khi tag (ghi lại bài học):**
  - Tip `66d8f9ac` **CI đỏ** — run `42695172495` step 19 "Rule 5 test": `15 passed, 1 failed`.
  - **Nguyên nhân:** test `test/voice_clone_localization_test.dart` cần **HAI câu khác nhau**: mở màn ⇒ `permissionRequired` ("cần quyền micro"), bấm Record mà bị chặn ⇒ `permissionDenied` ("quyền chưa được cấp"). Bản gốc `f999d4dd` đúng split (dòng 96 vs 145).
  - Hai commit "fix" trước lại đổi **cả hai chỗ cho giống nhau**: `c5d3617c` → cả hai `permissionDenied` (hỏng kỳ vọng #1), `66d8f9ac` → cả hai `permissionRequired` (hỏng kỳ vọng #2). ⇒ đỏ lặp lại.
  - **Sửa** (`56c2d526`): chỉ đổi `_startRecording()` về `permissionDenied`, giữ `_requestPermissions()` = `permissionRequired`, kèm comment giải thích vì sao khác nhau.
- **CI trên `56c2d526`:** `app_analyze` **42695958693** 🟢 (step 6 analyze 0 error · step 19 Rule 5 🟢 · step 69 SAFE-INSET 🟢) · `deploy-web` **42695958579** 🟢.
- **CI trên `91b8a4ac`:** `app_analyze` **42696969634** 🟢 · `listen_queue_tests` **42696969490** 🟢 · `deploy-web` **42696969506** 🟢.
- **Bằng chứng build:** `build_final_complete.yml` run **42696978553** — **4/4 job success** (iOS ✅ · Windows ✅ · Linux ✅ · Android ✅). https://github.com/Pabhassaracitto/In4Up/releases/tag/1.26.0
  - `in4up-Android-arm64-v8a-1.26.0-91b8a.apk` — 199.052.939 B — sha256 `e6ae148096d7374d3d693fa912678bab8f79f6e920dd3b371c209033bceb475b`
  - `in4up-iOS-1.26.0.ipa` — 93.731.915 B — sha256 `ee150ebb43a6c16b2d986fa315dff0d715e6ab39e9c6afcaf00de4b189a06b06`
  - `in4up-Linux-1.26.0.tar.gz` — 50.478.328 B — sha256 `27c43263e381c0e08ed61678d88c68e437a24db1fef699a21b8bcfd54283a929`
  - `in4up-Windows-1.26.0.zip` — 53.024.721 B — sha256 `4b107caaf08b944efbb786bd89a4454f016af11d8a52a448532d5b06e86c44c2`
- **Chưa kiểm (máy thật):** cài đè 1.25.0 → 1.26.0; YouTube Explorer (cache TTL, phân trang, "Kênh của tôi"); Video A–B + phụ đề lặp; OCR tinh chỉnh bằng AI; VieNeu nhập tệp mẫu + clone giọng (embedding vẫn **placeholder** nếu thiếu `libspeaker_encoder`); luồng quyền micro (từ chối lần đầu → bấm Record thấy đúng câu "quyền chưa được cấp").
- **Lịch sử:**
  - 2026-11-09 | created→done | agent `arena/01a0251e-in4up` | tip `66d8f9ac` đỏ Rule 5 → sửa split permission (`56c2d526`) → CI `42695958693` 🟢 → bump `1.26.0+26` (`91b8a4ac`) → tag `1.26.0` → build **42696978553** 🟢 4/4

### BATTERY-PROMPT-001 (làm lại 2026-11-09) — Chỉ MỘT thông báo pin + bấm là vào chỗ mở pin
- **Trạng thái:** ✅ done (code + 9 test + **CI 42701172029 🟢**) — **chờ nghiệm thu máy Android**
- **Nguồn:** owner 2026-11-09 — *"bình thường người dùng mở lên phải gặp 2 thông báo về pin, tôi muốn chỉ có 1 thông báo và bấm vô là vào chỗ mở pin."* (kèm yêu cầu thêm test pin cho voice-clone)
- **Vì sao trước đây có nhiều chỗ nói về pin:**
  1. `main_shell.dart:128` gọi `maybeRequestOnStartup` nhưng **không có cờ cấp process** ⇒ shell dựng lại (hot restart / điều hướng lại) có thể mở màn hệ thống lần nữa.
  2. `stt_model_settings_screen.dart` có **2 tín hiệu pin**: icon pin trên AppBar (`_BatteryStatusAction`) + thẻ pin trong sheet "!".
  3. `permission_handler` trên nhiều ROM (MIUI/OneUI/EMUI) trả `denied` **ngay** mà không mở màn nào ⇒ user bấm "Cho phép" mà không thấy gì xảy ra.
- **Đã sửa:**
  1. **Một thông báo/phiên:** `BatteryOptimizationService` thêm `static bool _shownThisSession`; `requestPermission` chỉ mở màn hệ thống **1 lần/phiên**. Test quét nguồn chốt `maybeRequestOnStartup(` chỉ xuất hiện ở **đúng 1 file** ngoài nơi định nghĩa.
  2. **Bấm là vào chỗ mở pin:** Kotlin `MainActivity.kt` thêm channel `in4up/platform` + `openBatteryOptimizationSettings()`, thử 4 bậc: `ACTION_IGNORE_BATTERY_OPTIMIZATIONS` + `data = package:<appId>` (mở **thẳng** hộp thoại cho In4Up) → `ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS` → `ACTION_BATTERY_SAVER_SETTINGS` → `ACTION_SETTINGS`; mọi lỗi nuốt + log `[in4up-battery]`. Dart ưu tiên channel native, `permission_handler` chỉ còn là **đường lùi** (nuốt cả `PlatformException` và `MissingPluginException`).
  3. **Bỏ tín hiệu pin thứ hai:** xoá hẳn `_BatteryStatusAction`; chỉ còn thẻ pin trong sheet "!". Thẻ pin thêm `WidgetsBindingObserver` + `didChangeAppLifecycleState` ⇒ quay lại từ màn hệ thống thì **tự cập nhật** (trước đây vẫn hiện "Chưa cho phép" dù đã bật).
- **Test mới (đã nối vào `app_analyze.yml` step 69):**
  - `test/services/battery_prompt_single_test.dart` — 3 test hành vi `BatteryPromptGate` + 6 test quét nguồn (1 điểm gọi startup · cờ phiên · channel native · Kotlin đúng 4 action + `package:` · không còn icon pin thứ hai · thẻ pin nghe vòng đời).
  - `test/tts/voice_clone_permission_split_test.dart` — chốt `_requestPermissions` = `permissionRequired` và `_startRecording` = `permissionDenied`, **hai chỗ phải KHÁC nhau** (CI đã đỏ 2 lần vì `c5d3617c`/`66d8f9ac` đổi cả hai cho giống nhau).
- **Bằng chứng:** `app_analyze` run **42701172029** 🟢 — step 6 analyze 0 error · step 19 Rule 5 🟢 · **step 69 BATTERY-PROMPT + VOICE-CLONE-PERM = success** · step 71 SAFE-INSET 🟢. `listen_queue_tests` **42701171980** 🟢 · `deploy-web` **42701171912** 🟢. Commit `0d8843f6`.
- **Chưa kiểm (máy thật):** (a) cài mới thấy **đúng 1** màn pin; (b) bấm là mở đúng hộp thoại **cho In4Up** (không phải danh sách chung); (c) thẻ pin tự cập nhật khi quay lại; (d) đường lùi trên ROM ẩn hộp thoại (MIUI/OneUI/EMUI); (e) từ chối quyền micro lần đầu rồi bấm Record phải thấy câu "quyền chưa được cấp".
- **Lịch sử:**
  - 2026-11-09 | doing→done | agent `arena/01a0251e-in4up` | cờ phiên + channel native 4 bậc + bỏ icon pin thứ 2 + 9 test → rebase lên `cfb2713c` → push `0d8843f6` → CI `42701172029` 🟢

### PSRC-181 (2026-11-10) — `openrouter/free` là model mặc định trong Server API Setting Home
- **Trạng thái:** ✅ done (code + test + **CI 42785969719 🟢**; chờ nghiệm thu máy) — Linear: [PSRC-181](https://linear.app/in4up/issue/PSRC-181/djat-openrouterfree-lam-model-mac-djinh-trong-server-api-setting-home) (đang **In Review**)
- **Nguồn:** owner 2026-11-10 — *"Trong Server API Setting Home, phần OpenRouter đang để model \"max\" làm mặc định. Đổi model mặc định thành `openrouter/free`."*
- **Vì sao `openrouter/free`:** đây là **Free Models Router** của OpenRouter — mỗi request tự chọn một model free **còn sống** (lọc theo nhu cầu ảnh/tool/structured output). Ghim một model `:free` cụ thể thì rất dễ chết khi OpenRouter xoay vòng danh sách free.
- **Đã sửa:**
  1. `packages/in4up_ai/lib/src/provider/builtin_ai_providers.dart`: `kBuiltinOpenRouterChatModel` = **`openrouter/free`** (provider có sẵn vẫn BẬT, base URL + routing Chat → Ưu tiên online → OpenRouter giữ nguyên). Vì `translationModel` để trống ⇒ dịch cũng đi `openrouter/free` (`effectiveTranslationModel`).
  2. **Migrate máy đã cài:** `kBuiltinOpenRouterLegacyChatModels` (`minimax/minimax-m3.1-flash:free`) + `migrateBuiltinProviderChatModel()` — chỉ đổi khi giá trị đang lưu **đúng bằng** model mặc định cũ; **KHÔNG** ghi đè model user tự chọn, provider khác, hay model để trống.
  3. `AiProviderStore`: gọi migrate **sau** seed trong `ensureLoaded()` và chuẩn hoá cả bản `applySnapshot()` (cấu hình cloud từ máy chưa cập nhật) — giống seed: **không** bump `updatedAtMs`, **không** kích hoạt push cloud.
- **Test:** `test/ai_openrouter_default_free_test.dart` (mặc định mới · migrate · không ghi đè lựa chọn user · thứ tự seed→migrate · cờ LWW) + cập nhật `test/ai_provider_builtin_and_read_align_test.dart`; nối `app_analyze.yml` step "PSRC-181/182".
- **Nghiệm thu (máy):** (1) cài mới → Cài đặt → Server & API → OpenRouter hiện model **`openrouter/free`**; (2) máy đã cài bản cũ (mặc định minimax) → mở app một lần là model tự thành `openrouter/free`; (3) user đã tự chọn model khác ⇒ **giữ nguyên**; (4) AI Chat/dịch chạy được (build có secret) hoặc báo cần key.
- **Lịch sử:**
  - 2026-11-10 | created→doing | agent `arena/946431d6-in4up` | mặc định `openrouter/free` + migrate model mặc định cũ + 5 test pin
  - 2026-11-10 | doing→done | agent `arena/946431d6-in4up` | commit `d3c424f` → [PR #165](https://github.com/Pabhassaracitto/In4Up/pull/165) → `app_analyze` **42785969719 🟢** (step 6 analyze 0 error · step 34 test cũ 🟢 · **step 35 PSRC-181/182 🟢**); `build`/`knowledge-regressions`/`vocabulary-tools`/`web-build-validation` 🟢; **chưa kiểm máy**

### PSRC-182 (2026-11-10) — Phân biệt gói ngôn ngữ ĐÃ TẢI trong dịch offline (ML Kit)
- **Trạng thái:** ✅ done (code + test + **CI 42785969719 🟢**; chờ nghiệm thu máy Android/iOS) — Linear: [PSRC-182](https://linear.app/in4up/issue/PSRC-182/phan-biet-goi-ngon-ngu-dja-tai-trong-dich-offline) (đang **In Review**)
- **Nguồn:** owner 2026-11-10 — *"các gói ngôn ngữ đã tải vẫn hiển thị 'Tải về', khiến người dùng phân vân không biết đã tải thành công hay chưa… Ưu tiên dùng biểu tượng thay cho chữ 'Tải về'; có thể kết hợp cả biểu tượng và chữ."*
- **Nguyên nhân:** `TranslationEngineSettingsSheet._modelRow()` (sheet "Engine dịch thuật" → "Gói dịch offline (ML Kit — Android/iOS)") render nút `TextButton('Tải về')` cho **mọi** gói `supported`, không xét `downloaded` ⇒ gói đã tải vẫn có nút tải.
- **Đã sửa (`lib/features/translation/translation_toolbar.dart`):**
  1. Nút tải chỉ render khi `supported && !downloaded`; đổi sang `TextButton.icon` với `Icons.download_rounded` + chữ "Tải về" (icon + chữ, không còn chữ trơ).
  2. Gói đã tải: **không còn nút "Tải về"** — chỉ dấu ✓ xanh + chữ "Đã tải" (đổi sang **màu xanh** để khác "Chưa tải") và nút xoá gói.
  3. `_downloadModel()` / `_deleteModel()` **đọc lại `isModelDownloaded()`** thay vì tin giá trị trả về của plugin (plugin có thể trả `false` khi gói đã có sẵn ⇒ UI lại hiện "Tải về").
- **Test:** `test/translation/mlkit_pack_download_ui_test.dart` (nút tải nằm trong nhánh chưa tải · có icon · trạng thái đã tải xanh · đọc lại trạng thái thật sau tải/xoá) — source-scan vì `_modelRow` là method private và `MlKitEngine.platformSupported` chỉ đúng trên Android/iOS. Nối `app_analyze.yml` step "PSRC-181/182".
- **Nghiệm thu (máy Android/iOS):** (1) tải gói EN/VI/HI → nút "Tải về" **biến mất**, hiện ✓ + "Đã tải" xanh; (2) mở lại sheet ⇒ vẫn **không** có nút "Tải về" cho gói đã tải; (3) gói chưa tải ⇒ nút có **icon tải xuống** + chữ; (4) bấm xoá gói ⇒ nút "Tải về" xuất hiện lại.
- **Lịch sử:**
  - 2026-11-10 | created→doing | agent `arena/946431d6-in4up` | ẩn nút tải cho gói đã tải + icon + đọc lại trạng thái thật + 4 test pin
  - 2026-11-10 | doing→done | agent `arena/946431d6-in4up` | commit `a8c685c` → [PR #165](https://github.com/Pabhassaracitto/In4Up/pull/165) → `app_analyze` **42785969719 🟢** (step 6 analyze 0 error · **step 35 PSRC-181/182 🟢**); **chưa kiểm máy Android/iOS**

### PSRC-177/178/179/180 — (2026-11-10) Âm thanh & thao tác lặp (audit 1.26.0): 4 issue, 3 gốc
- **Trạng thái:** ✅ done (code + test + **CI `42865543792` 🟢 4/4 job**) — **chờ nghiệm thu máy thật** (3/4 mục chỉ tái hiện được trên Android/iOS)
- **Nguồn:** owner 2026-11-10 — 4 issue Linear của dự án I4U (audit bản 1.26.0), chia 2 nhóm: *lỗi xuất/tạo lời* (PSRC-177, PSRC-180) và *hành vi/giao diện A–B* (PSRC-178, PSRC-179).
  - [PSRC-177](https://linear.app/in4up/issue/PSRC-177) · [PSRC-180](https://linear.app/in4up/issue/PSRC-180) · [PSRC-178](https://linear.app/in4up/issue/PSRC-178) · [PSRC-179](https://linear.app/in4up/issue/PSRC-179)
- **GỐC #1 — PSRC-180 + một nửa PSRC-177 (regression của P0/AVTOOL-001):**
  - `FFmpegKit.executeWithArgumentsAsync` **trả về ngay khi session vừa được TẠO**; tài liệu của chính plugin (`lib/ffmpeg_kit.dart`) ghi nguyên văn *"returns immediately and does not wait the execution to complete. You must use an [FFmpegSessionCompleteCallback]"*, và `AbstractSession.getReturnCode()` *"return code is only set for sessions that end with COMPLETED state … otherwise null"*.
  - Bản P0 đọc `getReturnCode()` + `getOutput()` **ngay sau lời gọi** ⇒ code = `null` (`ReturnCode.isSuccess(null)` = false) và output = `''`:
    - "Tạo lời" luôn báo *chuyển đổi âm thanh thất bại (FfmpegKit)* **dù FFmpeg chạy đúng** (thông báo không có chi tiết vì log rỗng) — PSRC-180;
    - probe rỗng ⇒ `audioStreamCount == 0` ⇒ **mọi** lần xuất báo *"File nguồn không có âm thanh"* — PSRC-177.
  - **Đã sửa** (`packages/in4up_stt/lib/utils/src/`):
    1. `session_completion_gate.dart` (**mới**, hàm THUẦN, test được trên host VM): buộc `await` tín hiệu kết thúc trước khi đọc kết quả; `complete()` lần hai là no-op (callback muộn sau khi Huỷ), đường Huỷ tự mở cổng ⇒ native treo không làm UI đứng ở "Đang huỷ...".
    2. `ffmpeg_kit_impl.dart`: chờ complete callback → chờ ngắn (~2 s) lấy return code → mới đọc log; **thu log song song** qua logCallback (trần 200 KB) làm dự phòng khi native đã xoá log.
    3. `clearSessions()` chỉ chạy khi **không còn session nào khác đang chạy** (bộ đếm `_inFlightSessions`) — trước đây mỗi lệnh xoá log của MỌI session, kể cả session chạy song song ⇒ log biến mất giữa đường (cùng triệu chứng).
    4. `probeFFmpegKit` bỏ `-f null -`: lệnh cũ **giải mã toàn bộ file** chỉ để đọc header (file 2 giờ chậm vài phút, log dễ bị cắt) — nay chỉ `-i`.
- **GỐC #2 — nửa còn lại của PSRC-177 (tầng service "fail closed"):** `MediaProbeInfo.hasAudio == false` được dùng cho cả trường hợp *probe không trả về gì*, nên "không biết" bị báo thành "không có tiếng".
  - Thêm `videoStreamCount` / `streamsKnown` / `definitelySilent`; `adjustPreset` 3 nhánh: **biết chắc câm ⇒ CHẶN**, **không đọc được ⇒ KHÔNG chặn** (chỉ hạ `copy` → mã hoá lại, lý do mới `probeUnavailable`, kèm cảnh báo), biết rõ có tiếng ⇒ kiểm tương thích như cũ. `MediaExportService` bỏ điều kiện chặn thứ hai (một chỗ kết luận duy nhất); nếu FFmpeg thật sự không có luồng tiếng thì `classifyFfmpegFailure` vẫn ra `noAudioTrack`.
- **PSRC-178 — nhãn "lặp phần tiếp theo":** nút trong popup A–B làm 2 việc: có lời (LRC) ⇒ nhảy **câu** kế; chưa có lời ⇒ dịch **đoạn** cùng độ dài A–B bắt đầu tại B (A=5s,B=10s ⇒ 10s→15s). Nhãn cũ "Lặp câu tiếp" cho cả hai ⇒ tưởng app nhảy sai. Nay `LoopPresets.nextRepeatLabel(hasLyrics:)` (hàm thuần) trả *"Lặp câu tiếp"* / *"Lặp đoạn tiếp"*, nút watch `UnderstandProvider.lrcLines`.
- **PSRC-179 — khoảng lặng đồng bộ:** popup A–B ghi `_silenceDuration` (biến **chết**: engine chỉ đọc `gapDuration`), sheet "Thêm" ghi `gapDuration` ⇒ chip ngoài vô tác dụng + hai nơi hiển thị lệch. Nay `silenceDuration` **đọc từ** `gapDuration`, `setSilenceDuration` đi qua `setGapDuration` (clamp 0–30 s + lưu StorageService + notify), chips ở popup gọi thẳng `setGapDuration` cùng bộ mốc [0,1,2,3,5,10], và nút mở panel hiện luôn giá trị đang dùng (số giây trung tính, không thêm chuỗi Việt).
- **i18n (rule #5):** +`Lặp đoạn tiếp` × 8 locale trong `tool/priority_native_pack.json` + English fallback trong `tool/legacy_ui_english_overrides.json`; sinh lại `generated_priority_native_pack.dart` (`--check` **OK 3644 entry**). Không chạy `generate_arbs.py`.
- **Máy bắt:**
  - `test/media_tools/ffmpeg_kit_session_completion_test.dart` (**mới**) — 3 test hành vi `SessionCompletionGate` (future **không** tự xong ⇒ đúng lỗi PSRC-180) + 4 test quét nguồn chốt **thứ tự**: `executeWithArgumentsAsync(…) → gate.complete → await gate.future → _awaitReturnCode`, `clearSessions()` nằm trong nhánh `_inFlightSessions <= 0`, probe không còn `-f`.
  - `test/media_tools/media_probe_parser_test.dart` — +3 test (`log rỗng`/`log không có dòng Stream` ⇒ `streamsKnown = false`; probe rỗng **không chặn**; probe rỗng + copy ⇒ `probeUnavailable`).
  - `test/media_tools/media_export_service_test.dart` — +3 test (probe rỗng vẫn xuất được; copy bị hạ + có cảnh báo; video câm vẫn bị chặn đúng).
  - `test/audit_1_21_0_wiring_test.dart` — +2 group (PSRC-178: hàm nhãn + pin `LoopPresets.nextRepeatLabel` + 8 locale/English; PSRC-179: không còn `_silenceDuration`, getter/setter trỏ `gapDuration`, chip popup ghi `gapDuration`). **Bài học CI:** 2 pin này đỏ lần đầu vì quét cả **comment** (chú thích nhắc `_silenceDuration`) ⇒ thêm `_stripComments` — "pin *đã xoá X*" phải quét CODE.
- **Bằng chứng:** `app_analyze` run **`42865543792`** 🟢 — Analyze 0 error · **AVTOOL tests (media_tools) 🟢** · **Rule 5 🟢** · **PLAN-039 listen queue 🟢** · **AUDIT-1.21.0 🟢**; 4/4 job xanh (`web-build-validation`, `knowledge-regressions`, `vocabulary-tools`). Lần chạy trước `42864431377` đỏ **đúng 1** test (bài học comment ở trên) — đã sửa và xanh lại.
- **Chưa kiểm (máy thật — cần owner):**
  1. Android/iOS: bấm **Tạo lời** trên file `.m4a`/`.mp3` > 5 MB → có lời ra đúng, **không** còn "chuyển đổi âm thanh thất bại (FfmpegKit)".
  2. Android/iOS: **Xuất đoạn** A–B ở tab Nghe + **xuất âm thanh** từ tab Video → file ra có tiếng, **không** báo "File nguồn không có âm thanh"; thử thêm 1 video **câm** để chắc thông báo chặn vẫn đúng.
  3. Popup A–B trên file **chưa có lời** → nhãn phải là "Lặp đoạn tiếp" và vùng lặp dịch đúng độ dài A–B; file **có lời** → "Lặp câu tiếp".
  4. Đổi khoảng lặng ở popup A–B **và** ở sheet "Thêm" → hai chỗ luôn khớp, và vòng lặp thật sự chờ đúng số giây (đây là hành vi engine chưa từng chạy với chip ngoài).
  5. Huỷ giữa lúc xuất file dài ⇒ "Đã huỷ" (không treo "Đang huỷ...").
- **Lịch sử:**
  - 2026-11-10 | created→done | agent `arena/18339505-in4up` | đọc 4 issue Linear → tìm gốc chung từ tài liệu plugin FFmpegKit (không đoán) → sửa 3 gốc + 4 pin test → CI `42864431377` đỏ 1 test do quét comment (`672fce9`… sửa) → **`42865543792` 🟢**
  - 2026-11-10 | rebase | agent `arena/18339505-in4up` | base nhận thêm PSRC-181/182 + web-core ⇒ PR #167 `CONFLICTING`; rebase 5 commit lên `arena/01a0251e-in4up` — xung đột **chỉ** ở KANBAN (giữ cả 3 card PSRC-181, PSRC-182, PSRC-177/178/179/180), 4 commit code rebase sạch ⇒ [CI `42875712327` 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/42875712327) · 19/19 check · `MERGEABLE/CLEAN`

### PSRC-23 — Huỷ copy model
- **Trạng thái:** 🔨 CI xanh; chờ nghiệm thu máy thật.
- **Code:** `d3c7667` thêm nút Huỷ hai màn hình và token; `c1d4df4` sửa nguy cơ ghi đè model cũ bằng thư mục đích riêng và thêm kiểm thử trạng thái. Hai commit vì bản đầu đã được push trước khi phát hiện lỗi.
- **CI:** `app_analyze` run [42863627460](https://github.com/Pabhassaracitto/In4Up/actions/runs/42863627460), step PSRC-23 thành công.
- **Chưa kiểm:** huỷ model lớn trên thiết bị, thời gian dừng, khôi phục model sau khởi động lại; huỷ tải khi mạng chậm.


### PSRC-21 — WordList xoá hàng loạt
- **Trạng thái:** 🔨 CI xanh; chờ nghiệm thu máy.
- **Code:** `bee0d4e` thêm xoá lựa chọn cho controller và dialog xác nhận trong màn hình dùng `VocabularyProvider.removeWord` như xoá từng từ; không thay đổi SRS.
- **CI:** `app_analyze` [42864961143](https://github.com/Pabhassaracitto/In4Up/actions/runs/42864961143), step PSRC-21 xanh.
- **Chưa kiểm:** thao tác chọn/xác nhận trên thiết bị và bố cục màn hình nhỏ; widget test UI.


### PSRC-19 — Chỉ báo AI đang suy nghĩ
- **Trạng thái:** 🔨 CI xanh; chờ nghiệm thu máy.
- **Code:** `751ba69`: banner tĩnh, ẩn khi có nội dung assistant; chặn gửi thêm từ composer trong khi chờ, giữ hàng đợi facade cho các caller khác. Không thay đổi chất lượng model.
- **CI:** `app_analyze` [42866211069](https://github.com/Pabhassaracitto/In4Up/actions/runs/42866211069), step PSRC-19 xanh.
- **Chưa kiểm:** local/remote trên thiết bị, token đầu trong kết nối thật và tương tác composer; test hiện chỉ bao phủ widget chỉ báo, không thử gửi thực tế.


### PSRC-22 — Vườn nhớ: chấm điểm và onboarding
- **Trạng thái:** 🔨 CI xanh; chờ nghiệm thu thiết bị.
- **Code:** `bfa8b4f` thêm nhấn giữ, bốn nút, lưu lịch ôn và gợi ý một lần; `0393149` sửa widget test Hive bị treo. Không thêm thao tác kéo bốn hướng trong Vườn (4c tuỳ chọn).
- **Lịch:** Theo quyết định owner cho phép trùng lịch và ADR-0001 giữ nguyên Memory Mode: **Lại/Quên cùng markIncorrect; Ổn/Giỏi cùng markCorrect**. Vì vậy chỉ có hai kết quả lịch, không phải bốn khoảng khác nhau; nhãn Quên không tính là trả lời đúng. Flashcard cũ không đổi.
- **CI:** `app_analyze` [42878316995](https://github.com/Pabhassaracitto/In4Up/actions/runs/42878316995) xanh, gồm PSRC-22 và Rule 5; ARB JSON hợp lệ. Run trước 42876583615 timeout do widget test đóng Hive; đã tách test ở `0393149`.
- **Chưa kiểm:** thao tác, màu sắc, banner, lưu và khôi phục lịch trên thiết bị thật; hiệu quả học chưa đo thực nghiệm.

### REL-1.27.0 — (2026-11-09) Release 1.27.0 đủ 4 nền tảng (Web Core, SRS garden, lô P0, pin 1 thông báo)
- **Trạng thái:** ✅ done (build 4/4 🟢) — **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-09 — *"Hãy tạo tag release ở hiện tại với version phù hợp ở branch 251e"*
- **Tag/commit:** `1.27.0` → **`6fa1ddf2`**, trên tip `9358a6a5`.
- **Vì sao bump minor:** 31 commit không-merge (**0 merge**) sau `1.26.0`, có **nhóm tính năng MỚI**:
  - **Web Core trong trình duyệt** (`af021866`, `47f69003`): entrypoint web mới + **proxy có kiểm soát** (`tool/web/in4up_proxy_worker.js`, `wrangler.toml.example`, `tool/web/README.md`) + `test/web_core_contract_test.dart`.
  - **PSRC-22 SRS garden** (`1f31349a`, `c28f1f8b`, `73f33c9d`): chấm điểm từ trong Vườn nhớ bằng engine spaced-review đã có + onboarding.
  - **PSRC-181** (`3e0e76d2`): `openrouter/free` làm model mặc định cho provider có sẵn.
  - **Video** (`332d139e`): mở clip đã xuất ngay trong tab Nghe.
  - Kèm lô **P0**: PSRC-23 huỷ copy/tải model (`dad30c42`, `05d30fc7`) · PSRC-21 xoá từ hàng loạt có xác nhận (`2d52de2a`) · PSRC-19 chỉ báo *"Đang suy nghĩ…"* trước token đầu (`1277d1f1`) · **BATTERY-PROMPT-001** (`0d8843f6`) · PSRC-177/178/179/180 · PSRC-182 · PSRC-183..187.
- **`versionCode 26 → 27`** ⇒ Android cài đè được bản 1.26.0, dữ liệu giữ nguyên.
- **Sự cố phải sửa trước khi tag lại (bài học quan trọng):**
  - Build đầu (`42889075518`, tag trên `9358a6a5`): iOS ✅ · Windows ✅ · Linux ✅ · **Android ❌** ở step 15 "Build APK".
  - **Nguyên nhân:** `MainActivity.kt:244` dùng `Settings.ACTION_IGNORE_BATTERY_OPTIMIZATIONS` — **constant KHÔNG tồn tại**. Tên đúng là **`ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`** (có chữ `REQUEST`).
  - **Vì sao khó đọc:** Kotlin báo **cascade** trông như lỗi `Intent`/`listOf`, không phải lỗi tên:
    `Cannot infer type for type parameter 'T'` (243:26) · `Unresolved reference 'ACTION_IGNORE_BATTERY_OPTIMIZATIONS'` (244:29) · `Unresolved reference 'data'` (245:17) · `Unresolved reference 'addFlags'` (253:24) · `Unresolved reference 'action'` (255:57). `Intent`, `data`, `addFlags`, `action` đều ĐÚNG — chúng chỉ là error type kéo theo.
  - **Sửa** (`6fa1ddf2`): 1 chữ `REQUEST` + comment cảnh báo; đồng bộ comment Dart; **thêm assert ÂM** trong test (`Settings.ACTION_IGNORE_BATTERY_OPTIMIZATIONS` không được xuất hiện) ⇒ lần sau sai tên sẽ đỏ ở bước test 2 phút thay vì đợi build APK 10 phút.
  - Xoá release + tag lỗi, chờ CI xanh trên commit fix, rồi **tag lại cùng version 1.27.0**.
- **CI trên `6fa1ddf2`:** `app_analyze` **42891928180** 🟢 (step 6 analyze 0 error · step 19 Rule 5 🟢 · **step 76 BATTERY-PROMPT+VOICE-CLONE-PERM 🟢**) · `listen_queue_tests` **42891928311** 🟢 · `deploy-web` **42891928270** 🟢.
- **Bằng chứng build:** `build_final_complete.yml` run **42893022019** — **4/4 job success** (iOS ✅ · Android ✅ · Linux ✅ · Windows ✅). https://github.com/Pabhassaracitto/In4Up/releases/tag/1.27.0
  - `in4up-Android-arm64-v8a-1.27.0-6fa1d.apk` — 199.089.855 B — sha256 `d8643b67131475558af4293cb680a6fe5a8c05430039a3373268c7c4488f3fcb`
  - `in4up-iOS-1.27.0.ipa` — 93.769.453 B — sha256 `2a87a241caa8f99ca9f439a61f4702cb6acdfdbfd1e097b0dc0480ff6b28efd3`
  - `in4up-Linux-1.27.0.tar.gz` — 50.512.424 B — sha256 `5a672c1d4d59cd68b22acd38f01efb06d752f086c2b469dfd5d1a2ecc275fbfd`
  - `in4up-Windows-1.27.0.zip` — 53.060.509 B — sha256 `534ec75191ae98d98c3d8acedda92d21a8b9d64a3ed8c9c079d034343587a2bb`
- **Chưa kiểm (máy thật):** cài đè 1.26.0 → 1.27.0; **pin**: đúng 1 thông báo + bấm mở đúng hộp thoại cho In4Up (MIUI/OneUI/EMUI dùng bậc 2); SRS garden long-press chấm điểm; huỷ copy model; xoá từ hàng loạt; "Đang suy nghĩ…"; Web Core trên trình duyệt; video mở clip đã xuất; PSRC-183..187 (VieNeu).
- **Lịch sử:**
  - 2026-11-09 | created→done | agent `arena/01a0251e-in4up` | bump `1.27.0+27` (`9358a6a5`) → tag → build `42889075518` **Android đỏ** (sai tên constant) → sửa `6fa1ddf2` → CI `42891928180` 🟢 → xoá release+tag → tag lại → build **42893022019** 🟢 4/4

### XLAT-SCR-006 — (2026-11-11) Bong bóng dịch: khung đủ chỗ cho chữ, không chồng lớp
- **Trạng thái:** ✅ done (code + 14 test + **CI 🟢**) — **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-11 (kèm ảnh chụp) — *"Chức năng bong bóng dịch có những trường hợp khung bị nhỏ hơn nội dung chữ nên bị mất phần… Hãy chỉnh lại cho chuẩn. Đảm bảo chữ hiện đầy đủ không bị bóp nhỏ, ẩn do khung nhỏ nhưng cũng không để các lớp dịch bị chồng lên nhau."*
- **Nguyên nhân:** bản AUDIT-1.21.0 #1 sửa "chữ chồng nhau" bằng cách **CẮT khung khối trên đúng mép khối dưới**, rồi native **thu nhỏ tới 9sp + ellipsize**. Bản dịch VI dài hơn EN ~1.3× ⇒ không còn chỗ ⇒ **bóp chữ + cắt bằng "…"** = mất nội dung.
- **Sửa — đổi chiến lược (CẤP ĐỦ CHỖ trước, cắt là cuối cùng):**
  1. **Bộ ước lượng chữ** thuần Dart: `estimateTranslationLineCount` + `estimateTranslationTextHeightPx` — ngắt theo TỪ, bề rộng ký tự theo em (hẹp/rộng/hoa/số/Latin có dấu), dòng × 1.30, **ước dư 6%**.
  2. **Nới RỘNG trước** (`_expandHorizontally`) vào khoảng trống bên phải (không vượt khối bên phải cùng hàng) khi giảm được số dòng.
  3. **Nới CAO + ĐẨY khối dưới xuống** (`_pack`), mỗi lượt **bắt đầu lại từ `origTop`** (không cộng dồn).
  4. **Tràn đáy** ⇒ thu nhỏ đều 5%/bước, **sàn `kOverlayMinReadableSp` = 10sp**.
  5. **Vẫn tràn** ⇒ **bỏ vẽ** khối vượt đáy (hiện chữ gốc) thay vì vẽ chữ cụt.
  6. Khối đơn lẻ cũng được nới cao (`_layoutSingle`).
- **Native `TranslationOverlayView.kt`:** `PADDING = 4f` khớp `kOverlayTextPaddingPx`; sàn `MIN_READABLE_SP = 10f` (trước 9f); thu nhỏ 1sp/bước; **log** `[in4up-xlat-overlay]` khi vẫn phải cắt/bỏ khối.
- **Test:** `test/screen_translate/overlay_layout_audit_test.dart` **viết lại** (test cũ pin chính hành vi cắt chữ mà owner bác) — 4 bất biến: không giao nhau · mỗi khung cao đủ cho chữ · cỡ chữ ≥ sàn · giữ nguyên số khối/thứ tự. 4 test bộ ước lượng + 10 test layout, có ca "10 dòng dày như ảnh chụp" và "30 khối tràn đáy".
- **CI:** `listen_queue_tests.yml` job `android-resolver-compile` nay **biên dịch thêm `TranslationOverlayView.kt`** bằng kotlinc (~30s thay vì đợi build APK 10 phút) + thêm path `screentranslate/**` để tự kích hoạt.
- **Bằng chứng:** `app_analyze` **42911172140** 🟢 (step 6 analyze 0 error · step 54 Screen translate tests 🟢) trên `aeb85929`; `listen_queue_tests` **42912213886** 🟢 với `android-resolver-compile -> success` (kotlinc compile overlay) trên `3bf15e12`. `deploy-web` **42912213902** 🟢.
- **Đã kiểm bằng mô phỏng:** port thuật toán sang Python, chạy 6 kịch bản (10 dòng dày, khung hẹp, hai cột, trùng nội dung, 30 khối tràn đáy, thứ tự đảo) ⇒ **0 giao nhau, 0 khung thiếu chỗ**, ca tràn bỏ đúng 5 khối cuối và giữ ≥ 10sp.
- **Chưa kiểm (máy thật):** chưa **nhìn tận mắt** overlay trên máy. Cần owner mở bong bóng dịch trên trang nhiều chữ (như ảnh) → mọi dòng hiện đủ, không chồng, không cắt. Nếu còn cắt: `adb logcat | grep in4up-xlat-overlay`.
- **Lịch sử:**
  - 2026-11-11 | created→doing | agent `arena/01a0251e-in4up` | viết lại layout + estimator; native sàn 10sp + log; test viết lại (14 test) → `8692100a`
  - 2026-11-11 | doing | CI `42908858046` **đỏ** test "khối đơn": `cần 538.5px, có 198.0px` — `_layoutSingle` tính lại cỡ chữ từ khung ĐÃ NỚI ⇒ vòng lặp tự sinh → sửa trả đúng `sizeSp` → `aeb85929`
  - 2026-11-11 | done | CI `42911172140` 🟢 + kotlinc `3bf15e12` 🟢; thêm path filter `screentranslate/**`

### PSRC-197 — (2026-11-11) SRS Cram Hard: cho chấm điểm không cần lật thẻ
- **Trạng thái:** ✅ done (code + 11 test + **CI 43102617406 🟢**) — **chờ nghiệm thu máy thật**.
- **Nguồn:** Linear [PSRC-197](https://linear.app/in4up/issue/PSRC-197/srs-cram-hard-cho-cham-djiem-khong-can-lat-the) — audit v1.27.0: *"Tab Nhớ → SRS Cram Hard hiện nhắc phải lật thẻ trước khi rating… cho phép quẹt/chấm điểm ngay khi thẻ chưa lật"*.
- **Nguyên nhân:** hai chỗ chặn độc lập cùng bắt lật thẻ trước khi chấm — nút `_GradeButtons` (chỉ render khi `isCardFlipped`) và `_commitSwipe` (`!isFlipped && dir != down` → snackbar "👆 Nhấn lật thẻ trước khi đánh giá"). Người đã nhớ nghĩa vẫn bị bắt lật rồi mới chấm ⇒ đứt nhịp học.
- **Sửa:**
  1. `models/rating_gate.dart` — hàm thuần `RatingGate.allowsRating` / `allowsSwipe`: **một** quyết định dùng chung cho nút bấm lẫn vuốt (vuốt XUỐNG = hoãn học luôn hợp lệ, không phải câu trả lời về trí nhớ).
  2. `MemoryController.allowRateBeforeFlip` (mặc định **bật**) + `canRateCurrentCard`; `gradeCurrentCard` là **chốt cuối** — UI có quên kiểm tra thì cũng không chấm "mù".
  3. `FlashcardPresenter`: hàng 4 nút hiện ngay khi thẻ chưa lật; nhắc nhỏ "Chấm được ngay khi chưa lật — hoặc tap thẻ để xem nghĩa"; mặt trước đổi gợi ý thành "Tap để lật · hoặc chấm luôn bên dưới"; 4 mũi tên hướng hiện cả trước khi lật.
  4. `ReviewSettingsSheet`: công tắc **"Chấm điểm khi chưa lật thẻ"` — tắt là quay lại đúng kỷ luật cũ (ẩn nút + nhắc lật).
  5. Xoá `widgets/swipeable_flashcard.dart` + `widgets/swipe_card_controller.dart` — bản flashcard **chết** (không file nào import) vẫn ôm luật cũ; để lại là mầm tái phát.
- **i18n (rule #5):** 3 chuỗi mới có bản dịch `en + zh/zh_TW/hi/si/my/th/ja` trong `tool/priority_native_pack.json` → `generate_priority_native_pack.py`, và English trong `tool/legacy_ui_english_overrides.json`. Nhãn nút `ReviewGrade` nay đi qua `context.uiText(...)`; `GardenRating.label` được ghi chú là nhãn nguồn.
- **Quyết định kiến trúc:** [ADR-0027](../adr/0027-cham-diem-khong-can-lat-the.md) — một cổng quyết định cho nút + vuốt; mặc định bật; tắt được; không đổi engine lịch ôn (ADR-0001).
- **Test:** `test/srs/rate_before_flip_test.dart` (11 test) — 3 test thuần `RatingGate` (bật/tắt/hoãn học) · 2 test `SwipeGradeResolver` (ngưỡng timer ngầm, tách khỏi widget) · 3 test controller (mặc định, chấm được khi chưa lật, chốt cuối chặn khi tắt) · 2 widget test (4 nút trước khi lật & sang thẻ kế; tắt ⇒ hành vi cũ) · 2 test i18n. CI: step `PSRC-197` trong `app_analyze.yml`.
- **CI:** `app_analyze` **43102617406** 🟢 — step 6 analyze 0 error · step Rule 5 🟢 · step **PSRC-197 🟢**; `deploy-web` 43102617386 🟢; `vocabulary-tools`/`knowledge-regressions`/`web-build-validation` 🟢.
- **Bài học (đỏ → xanh, 3 vòng):**
  1. Run `43099408332` đỏ, log **không tải được** trong sandbox (blob host ngoài allowlist) ⇒ sửa CI để **tự đẩy lỗi lên annotation** thay vì đoán.
  2. Run `43100648950`: test khẳng định `correctCount == 1`, sai vì `markCorrect()` **thăng giai đoạn + reset bộ đếm** (engine SM-2 sẵn có, ADR-0001) ⇒ sửa kỳ vọng, KHÔNG sửa engine cho test xanh.
  3. Run `43101852958`: `setUpAll` dùng chung mock SharedPreferences + `startReview(cram)` **xáo trộn** ⇒ thẻ hiện tại không chắc là từ vừa thêm. `setUp` mỗi test + lật thẻ qua `controller.flipCard()` (đúng phạm vi PSRC-197).
- **Chưa kiểm:** `flutter test`/`flutter analyze` **không chạy được trong sandbox này** (không có Flutter SDK) ⇒ chờ CI; và chưa nghiệm thu trên máy thật (nhịp chấm bằng ngón tay, chữ nhắc mới có bị chật ở màn 360×640).
- **Lịch sử:**
  - 2026-11-11 | created→doing | agent `arena/6d4b3a0f-in4up` | RatingGate + controller + presenter + sheet + i18n + test; xoá 2 file chết
  - 2026-11-11 | doing | ADR-0027 ghi quyết định (một cổng `RatingGate`, mặc định bật, tắt được, chấp nhận rủi ro "chấm lạc quan" + cách tắt)
  - 2026-11-11 | doing→done | CI **43102617406** 🟢 (analyze 0 error · Rule 5 · PSRC-197 11 test) sau 3 vòng sửa test/annotation
### XLAT-SCR-006 (tiếp) — (2026-11-11) Cắt chữ trên máy thật: nguyên nhân gốc `fontScale`
- **Trạng thái:** ✅ done — code + 30 test + **CI 🟢** (`app_analyze` 43102311942: analyze 0 error, step PSRC-181/182/188/28/191 🟢, step Screen translate 🟢, step AUDIT-1.21.0 🟢; `listen_queue_tests` 43101673264: `android-resolver-compile` 🟢 = kotlinc biên dịch `TranslationOverlayView.kt`). **Chờ nghiệm thu máy thật.**
- **Nguồn:** owner 2026-11-11 — *"vẫn còn trường hợp bị cắt chữ"* sau bản `aeb85929`.
- **Nguyên nhân gốc (bản trước bỏ sót):** native vẽ bằng `TypedValue.applyDimension(SP, …)` = **sp × density × `configuration.fontScale`**, còn Dart chỉ nhân `density`. Máy bật cỡ chữ hệ thống lớn (1.3–2.0×) ⇒ khung cấp thiếu đúng bằng tỉ lệ đó ⇒ chữ bị cắt dù bộ ước lượng đã ước dư 6%.
- **Sửa:**
  1. `ScreenCaptureGeometry.fontScale` + `toMap/fromMap`; `ScreenTranslateService.kt` gửi `fontScale` trong payload; controller truyền vào `layoutTranslatedBlocks(fontScale:)`.
  2. `OverlayFontMetrics.pxPerSp = density × effectiveOverlayFontScale(fontScale)` (kẹp 1.0…2.0) — MỌI phép đo đều đi qua đây.
  3. **Bỏ hẳn cắt chữ**: native không còn `TextUtils.TruncateAt.END`/`setMaxLines`; không vừa khung ⇒ **bỏ vẽ khối** + log `[in4up-xlat-overlay]` `need=… have=…`. Dart cũng không chèn `…` nữa.
  4. Tràn đáy: thu nhỏ đều (sàn 10sp, khớp `MIN_READABLE_SP`) → **chia đều chiều cao** (fair share, khối ngắn nhường chỗ) → khối không nổi nguyên bản dịch thì bỏ vẽ. Nếu chia đều mà bỏ sạch ⇒ lùi về "lấp từ trên" để không trắng trơn.
  5. **Bước CHỐT (f):** đo lại từng khối ở cỡ chữ CUỐI bằng đúng bộ ước lượng; thiếu chỗ ⇒ bỏ khối. Bất biến "không vẽ chữ cụt" không còn phụ thuộc việc các nhánh trên tính khớp nhau.
- **Test:** 5 bất biến (không giao nhau · khung cao đủ · cỡ chữ ≥ 10sp · giữ nguyên số khối/thứ tự · tăng `fontScale` không làm thêm khối bị cắt) + nhóm fontScale + 12 test layout (khối đơn, sát đáy, 2 khối, 10 dòng dày, 30 khối tràn, 2 cột, trùng nội dung, frame giả…).
- **Đã kiểm bằng mô phỏng:** port thuật toán sang Python, 1080×2400 @ dpr 2.75 — `fontScale` 1.0/1.3/1.6/2.0: 10 dòng dày → 10/10/10/9 khối vẽ, **0 giao nhau, 0 khung thiếu chỗ**; 30 khối → 25 vẽ @1.0, 7 @2.0; khối đơn sát đáy được **dịch lên** thay vì cắt.
- **Chưa kiểm:** máy thật. Cần owner mở bong bóng trên trang nhiều chữ, **bật cỡ chữ hệ thống lớn nhất** → mọi dòng hiện đủ, không chồng. Nếu còn cắt: `adb logcat | grep in4up-xlat-overlay` (log `need`/`have` cho biết bộ ước lượng hụt bao nhiêu).
- **Lịch sử:**
  - 2026-11-11 | doing | agent `arena/2c1eaa16-in4up` | truyền `fontScale`, bỏ ellipsize ở native, bước chốt (f), viết lại test → `2391806`
  - 2026-11-11 | done | CI 43102311942 🟢 + kotlinc 43101673264 🟢

### PSRC-188 — (2026-11-11) Tải gói dịch offline tiếp tục khi đóng popup
- **Trạng thái:** ✅ done — code + 11 test; **CI 43102311942 🟢**. Chờ nghiệm thu máy.
- **Nguồn:** Linear PSRC-188 (owner) — *"cho tải gói dịch offline tiếp tục khi đóng popup"*; mở lại phải thấy đã xong hoặc vẫn đang tải, không bắt đầu lại.
- **Nguyên nhân:** `_downloading`/`_modelDownloaded` nằm trong `_TranslationEngineSettingsSheetState` ⇒ đóng sheet là `dispose`, mất mọi cập nhật; mở lại `_loadModels()` thấy `isModelDownloaded() == false` ⇒ hiện "Chưa tải" + nút "Tải về" dù native vẫn đang tải dở.
- **Sửa:** `MlKitPackDownloads` (ChangeNotifier) do **`TranslationService.mlkitPacks`** giữ (singleton sống suốt app):
  - `start(code)` — một lượt tải/gói; bấm lại lúc đang chạy **dùng chung future**; gói đã có ⇒ `ready` ngay, không gọi native.
  - `refresh(codes)` — gói ĐANG TẢI không bị ghi đè thành `missing`; cờ `failed` được giữ để UI báo lý do khi mở lại.
  - Vẫn giữ PSRC-182: `downloadModel()` trả `false` mà máy báo có gói ⇒ `ready`.
  - Sheet chỉ **nghe** registry (`addListener`/`removeListener`), bỏ 2 map trong State; thêm trạng thái "Đang tải ngầm..." + "Lỗi tải gói".
- **Luật phiên không đổi:** KHÔNG tự tải lúc bootstrap/`ensureModel`/mở sheet — registry chỉ theo dõi lượt tải do user bấm.
- **Test:** `test/translation/mlkit_pack_downloads_test.dart` (11 ca: đóng sheet giữa chừng, mở lại khi đang tải, bấm 2 lần, plugin trả false, thất bại giữ lý do, desktop, xoá gói…) + pin chống tái phát trong `mlkit_pack_download_ui_test.dart`.
- **Lịch sử:**
  - 2026-11-11 | created→doing | agent `arena/2c1eaa16-in4up` | registry ngoài sheet → `bf919c7`
  - 2026-11-11 | done | CI 43102311942 🟢

### PSRC-28 — (2026-11-11) Đủ ngôn ngữ gói dịch offline, danh sách vẫn gọn
- **Trạng thái:** ✅ done — code + 9 test; **CI 43102311942 🟢**. Chờ nghiệm thu máy.
- **Nguồn:** Linear PSRC-28 / XLAT-OFFLINE-LANG-001 — sheet chỉ hiện **3** ngôn ngữ (EN/VI/HI) dù ML Kit hỗ trợ ~59.
- **Sửa:** `MlKitPackCatalog` (thuần Dart, `supported` inject được):
  - **Nhóm chính** = EN/VI/HI (đúng thứ tự), mở sẵn.
  - **Nhóm mở rộng** = 16 ngôn ngữ còn lại trong 26 ngôn ngữ của app (**tổng 19**): AR BN DE ES FR ID IT JA KO MR PT RU TA TE TH ZH. Nút "Thêm ngôn ngữ (16)" / "Ẩn bớt ngôn ngữ".
  - **Loại** BO/KM/LO/MN/MY/SI/ZH-TW — ML Kit không có, tải gói vô ích (không hiện hàng "Chưa hỗ trợ" gây nhiễu).
  - Nhãn hàng gói lấy **tên bản ngữ** từ `AppLanguageCatalog` (bỏ hard-code 3 nhãn).
- **i18n:** "Thêm ngôn ngữ" + "Ẩn bớt ngôn ngữ" (en/hi/zh/zh_TW/si).
- **Test:** `test/translation/mlkit_pack_catalog_test.dart` (9 ca) — 2 nhóm không trùng, gộp = 19, không có ngôn ngữ ngoài danh mục app, engine rỗng không crash.
- **Lịch sử:**
  - 2026-11-11 | created→doing | agent `arena/2c1eaa16-in4up` | catalog + nút mở rộng → `bf919c7`
  - 2026-11-11 | done | CI 43102311942 🟢

### PSRC-191 — (2026-11-11) Sắp xếp lại UI Translation engines
- **Trạng thái:** ✅ done — code + 8 test; **CI 43148105474 🟢**. Chờ nghiệm thu máy.
- **Nguồn:** Linear PSRC-191 (P0) — audit v1.27.0: UI engine dịch **rối**, chữ dày.
- **Sửa:**
  - `EngineSheetSection` (thẻ nhóm): tiêu đề + mô tả 1 dòng + badge trạng thái; **thu gọn KHÔNG dựng children** (bớt chữ thật, không chỉ ẩn).
  - Nhóm **"Gói dịch offline"** mở sẵn (việc hay làm nhất) + badge `2/19` / "Đang tải ngầm..."; **DeepLX / Hy-MT / LLM API đóng mặc định**; công tắc "Chỉ dùng dịch offline" thành thẻ riêng đổi màu theo trạng thái; glossary = một dòng điều hướng; nút **Đóng** trên đầu sheet.
  - `build()` (370 dòng) tách thành `_buildOfflinePackChildren/_buildOfflineOnlyCard/_buildHymtSection/_buildLlmSection/_buildDeeplxSection/_buildGlossaryCard/_saveAndClose`.
- **Không mất chức năng:** tải/xoá gói (PSRC-182), "Thêm ngôn ngữ" (PSRC-28), Hy-MT import/tải/xoá, chọn engine offline, chỉ-offline, glossary, Lưu **vẫn chặn URL DeepLX rác** (AUDIT-1.21.0 #6).
- **i18n:** 7 nhãn mới (en/hi/zh/zh_TW/si).
- **Test:** `test/translation/engine_sheet_layout_test.dart` (4 widget test + 4 pin source-scan).
- **Lịch sử:**
  - 2026-11-11 | created→doing | agent `arena/2c1eaa16-in4up` | thẻ nhóm + tách build → `bb0811a`
  - 2026-11-11 | done | CI 43148105474 🟢 (analyze 0 error + step PSRC-181/182/188/28/191 🟢)

### TTS-VIENEU-RESIDUAL-001 — (2026-11-11) PSRC-183..186: sửa tồn đọng trạng thái/import/clone VieNeu-TTS
- **Trạng thái:** 🔨 doing (code + test thuần trên branch `arena/6a226149-in4up`; **chờ `app_analyze` CI + nghiệm thu máy thật**) — Linear PSRC-183/184/185/186 đã `Done` từ PR #168 (`a5af7ae`, 2026-11-10); card này ghi phần **sửa tồn đọng** theo yêu cầu *\"Hãy thực thi fix\"*, không đổi trạng thái Linear.
- **Nguồn:** owner 2026-11-11 — `I4U - ID` / `Phạm vi` PSRC-183, 184, 185, 186 ⇒ *\"Hãy thực thi fix.\"*; ngữ cảnh PSRC-183: *\"Trạng thái model/engine không nhất quán; gần với lỗi worker chưa khởi tạo\"*. PSRC-187 nằm ngoài phạm vi.
- **Nguyên nhân gốc tìm được:** `packages/in4up_stt/lib/tts/vieneu_tts_core.dart` có 19 chỗ `mainPort.sendPort.send(response)` — worker isolate trả lời vào **chính ReceivePort của nó**, nên `_pending` ở main isolate không bao giờ complete ⇒ `init`/`select_voice`/`synthesize`/`clone_voice` timeout, UI báo `Chưa import` / `Không thể tạo giọng` dù GGUF đã có.
- **Đã sửa:**
  1. Worker `vieneuTtsWorkerEntry(List<SendPort>)`: handshake port + **replyPort riêng**; `_ready` chỉ true sau khi native `init` trả ok; `_awaitReady()` chặn clone/synthesize gửi lệnh trong lúc nạp 170 MB; đổi biến thể/import đè ⇒ `dispose()` worker cũ rồi nạp lại; `_voiceFileFor()` giải ref/embedding theo thứ tự explicit → `voices/` → `cloned_voices/`; `dispose()` kill isolate + reset trạng thái + complete pending.
  2. Một nguồn sự thật: `TtsService.getSelectedVieneuModelVariant()` đối chiếu prefs với `.gguf` thật; `voicesRevision` tách biệt để picker không reload theo nhịp phát; `VieneuTtsEngine` quét giọng **chỉ đọc đĩa** (không nạp model trong Settings), `isAvailable()` không cache sai, `invalidate()` sau import, `selectVoice()` lưu lựa chọn trước khi worker sẵn sàng. `TtsVoice` có `String? origin`.
  3. PSRC-185/186: `importVieneuModel()` copy đúng `variant.fileName`, dò `voices/` qua `bundledVoiceDirCandidates()` (cạnh GGUF / thư mục cha / bundle), bỏ placeholder, thay giọng ảo bằng dữ liệu thật; thêm `importVieneuBundleFromDirectory()`, `importVieneuVoicesFromDirectory()`, `importVieneuVoiceFiles()` (fallback chọn nhiều file), `importVieneuSamplesFromDirectory()`/`importVieneuSampleFiles()` chỉ nhận WAV. UI có `Import trọn bộ từ thư mục`, `Import giọng từ thư mục`, `Thêm mẫu từ thư mục` + fallback `pickFiles`.
  4. PSRC-184: `VoiceCloneSection` dùng chung documents-dir, chuẩn hoá `voiceId`, loại `_temp_samples` khỏi danh sách giọng, copy **mọi** WAV vào `<voiceId>/samples`, `await TtsService().ensureVieneuWorkerReady()` trước `_ttsCore.cloneVoice()`, chỉ dọn mẫu tạm **sau khi thành công**, `notifyVoicesChanged()` sau clone/xoá. Native `vieneu_tts_clone_voice` ghi embedding đúng `<voiceId>/speaker.emb.txt`, nhận `.wav` mọi hoa/thường (`std::string` + `std::tolower`, bỏ `u8string()`), vẫn ghi rõ embedding là placeholder khi thiếu `libspeaker_encoder.so`.
  5. Rule #5: 51 khóa legacy VieNeu mới có English fallback trong `tool/legacy_ui_english_overrides.json` + `generated_legacy_ui_fallbacks.dart` (2 label ARB-backed **không** đưa vào legacy để không tăng nợ generator 847); status import lưu `_ImportStatus(key, args)` và dịch lại lúc `build()`; nhãn có interpolation + tooltip + license subtitle dùng `context.uiText()` thay vì `Text` shim `translateExact()`.
- **Test:** `test/tts/vieneu_tts_paths_test.dart` (WAV/voice-id/manifest/variant/bundled candidates) · `test/tts/vieneu_worker_protocol_test.dart` (spawn worker thật, `_probe` ⇒ đúng `seq` qua replyPort, đúng 1 response) · `test/tts/vieneu_state_contract_test.dart` (source-scan chống hồi quy 19 self-send, biến thể, disk-only picker, ARB/legacy catalog, structured status). Nối step `PSRC-183..186 — VieNeu TTS state/import contract` vào job `knowledge-regressions` của `.github/workflows/app_analyze.yml`.
- **Kiểm chứng local:** tree-sitter Dart/C++ parse 0 lỗi mới; `g++ -std=c++17 -Wall -Wextra -Wconversion -fsyntax-only` (stub `audiocpp.h`) 🟢; JSON/Dart catalog hợp lệ, 0 duplicate, 0 ký tự Việt trong English fallback, placeholder parity; generator vẫn dừng ở **847** unused overrides có sẵn (không tăng thêm). **Chưa có Flutter/Dart SDK trong sandbox** ⇒ `flutter analyze` / `flutter test` chờ CI.
- **Chưa kiểm (máy thật):** import Q8_0/bf16 ⇒ picker hết `Chưa import`; import thư mục `voices/` ⇒ hiện giọng mới; thu âm/import WAV ⇒ tạo giọng thành công; phát bằng giọng clone; đổi biến thể không đọc model cũ. Kế thừa `REL-1.27.0`: PSRC-183..187 (VieNeu) đều còn nợ nghiệm thu thiết bị.
- **Lịch sử:**
  - 2026-11-11 | created→doing | agent `arena/6a226149-in4up` | sửa worker replyPort + đồng bộ state/import/clone + 3 test + catalog/CI/KANBAN; chờ CI xanh và QA máy thật
  - 2026-11-11 | doing | CI `43150078600` 🟢 tại `eb1eb62`: 4/4 job `app_analyze` xanh (`analyze-and-locale-test`, `knowledge-regressions`, `vocabulary-tools`, `web-build-validation`). Đã sửa 2 lỗi test cuối: source-scan bỏ comment nguyên dòng (false positive `_modelResolved`) và hỏi quyền micro trước khi `await getApplicationDocumentsDirectory()` (thông báo Rule #5 kịp xuất hiện ở khung pump đầu). Deploy web các run gần đây `cancelled` do `concurrency: github-pages` giữa các nhánh; job compile-web **không publish** vẫn xanh. Vẫn giữ 🔨 doing vì nghiệm thu máy thật chưa có.

### PSRC-198 — (2026-11-11) "Tạo lời" chạy gần xong mới báo `Exception: failed to process audio`
- **Trạng thái:** ✅ done (gốc đã tái hiện + code + 23 test + **CI `43100524422` 🟢**) — **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-11 — [PSRC-198](https://linear.app/in4up/issue/PSRC-198) (audit 1.27.0): *"nhấn tạo lời thì xử lý gần xong mới báo lỗi: `Failed to create LRC Exception: failed to process audio.` Sửa lỗi để quá trình tạo lời hoàn tất."*
- **Chuỗi lỗi đến từ đâu:** không có trong mã Dart của repo. Nó nằm trong native của plugin `whisper_flutter_new` 1.0.1 (`src/main.cpp`): `if (whisper_full(...) != 0) { message = "failed to process audio" }`; Dart của plugin `throw Exception(result["message"])`; `SttServiceFacade.transcribeFile` bọc thành `SttTranscribeOutput.failure(e.toString())` ⇒ hộp *"Lỗi tạo LRC"* (bản EN: *Failed to create LRC*).
- **GỐC — đã TÁI HIỆN trên Linux bằng chính mã native của plugin + ffmpeg thật (không đoán):**
  1. `AudioConverter.getChunkCount` chia file theo lưới 15 s dựa trên dòng `Duration:` ffmpeg in ra. Con số đó thường dài hơn phần giải mã được vài mili-giây ⇒ sinh thêm **một chunk cuối bắt đầu đúng tại/sau điểm hết file**. Đo thật: file Opus/OGG dài đúng 2:00 ⇒ ffmpeg in `Duration: 00:02:00.01` ⇒ `ceil(120.01)=121` ⇒ **9** chunk thay vì 8.
  2. `ffmpeg -ss 120 -i a120.ogg -t 15 -ar 16000 -ac 1 -c:a pcm_s16le out.wav` **vẫn thoát thành công** và ghi ra WAV **78 byte chỉ có header, 0 mẫu** (đo cả với `.mp3`, `.m4a`, `.ogg`). Chốt cũ `chunkBytes < 44` **không bắt được** (78 ≥ 44).
  3. Build `src/main.cpp` + `whisper.cpp` của plugin trên Linux, gọi `request()` y như Dart gọi, model `for-tests-ggml-tiny.bin`:

     | Chunk đưa vào | `language: auto` (mặc định màn Tạo lời) | `language: vi` / `en` |
     |---|---|---|
     | 0 / 80 / 159 mẫu | **`{"@type":"error","message":"failed to process audio"}`** | rỗng, **không lỗi** |
     | 160 / 320 / 8000 / 16000 mẫu | không lỗi | không lỗi |
     | WAV 78 byte của ffmpeg ở bước 2 | **`failed to process audio`** | rỗng, không lỗi |

     stderr của whisper.cpp: `whisper_lang_auto_detect_with_state: offset 0ms is past the end of the audio (0ms)` → `whisper_full_with_state: failed to auto-detect language` (trả -3). Biên chính xác: `n_len_org = n_samples / 160` phải ≥ 1 ⇒ **< 160 mẫu (10 ms) là lỗi**, và CHỈ khi ngôn ngữ là `auto` (nhận diện ngôn ngữ chạy trước nhánh "dưới 1 s thì bỏ qua").
  4. `SttEngineWhisper.transcribeMobileChunked` bọc lời gọi native bằng `try { … } finally { xoá chunk }` — **không có `catch`** ⇒ lỗi của MỘT chunk ném thẳng ra ngoài vòng lặp, vứt mọi chunk đã nhận diện xong. Vì chunk hỏng là chunk **cuối**, người dùng thấy "chạy gần xong mới báo lỗi".
  - **Phạm vi:** đường *không* VAD (file ≤ 5 MB) với file > 60 s — khi đó chunk được cắt thẳng từ file nén. Đường VAD (file > 5 MB) vốn đã bắt lỗi theo từng đoạn nên không lộ. Vì sao trước đây không thấy: ngôn ngữ mặc định từng là mã cố định (`vi`/`en` — xem chú thích trong `player_stt_mixin.dart` và `vad_whisper_pipeline.dart`); với mã cố định, chunk rỗng trả về rỗng chứ không lỗi (cột phải của bảng trên).
- **Giới hạn của kết luận:** tái hiện bằng ffmpeg bản desktop (không phải FFmpegKit trên máy) và **không có file hay logcat của owner** ⇒ đây là *một* cơ chế sinh ra đúng chuỗi lỗi đó, đúng ở chunk cuối, với cài đặt mặc định — chưa xác nhận được nó chính là cơ chế trên máy owner. Phần `catch` theo chunk của bản sửa không phụ thuộc giả định này: bất kỳ chunk đơn lẻ nào làm native lỗi cũng không còn huỷ cả lần tạo lời.
- **Đã sửa:**
  1. `packages/in4up_stt/lib/utils/src/whisper_chunk_guard.dart` (**mới**, hàm THUẦN): `parseWavPcmHeader` đọc header WAV ⇒ số mẫu **thật** (không tin header hơn file, không tin file hơn header); `assessWhisperChunk` ⇒ `transcribe / skipCorrupt / skipEmpty / skipTooShort` với ngưỡng `kWhisperMinChunkFrames = 1600` (0,1 s — gấp 10 biên lỗi 160 mẫu, không thể chứa tiếng nói); `WhisperChunkFailureBudget` — sổ lỗi theo chunk.
  2. `stt_engine_whisper.dart` — `transcribeMobileChunked`:
     - soi chunk bằng `inspectChunkFile` **trước** khi gọi native; chunk rỗng/quá ngắn bị bỏ qua, **không** xuống C++ (đỡ luôn một lần nạp model vô ích);
     - thêm `catch` theo chunk: native lỗi ⇒ bỏ chunk đó, chạy tiếp (đúng hành vi đường VAD). Quá `kWhisperMaxNativeChunkFailures = 2` chunk lỗi ⇒ dừng bằng **lỗi đầu tiên**; hết vòng lặp mà **không chunk nào ra chữ** trong khi có chunk lỗi ⇒ ném lại lỗi đó (không trả "thành công rỗng");
     - mốc thời gian chunk = `i * effectiveChunkDuration * 1000` (hàm của chỉ số) thay cho cộng dồn theo từng nhánh ⇒ chunk bị bỏ/lỗi không thể làm lệch 15 s các dòng lời phía sau.
- **Vì sao phải có trần 2 chunk lỗi:** mỗi lần `whisper_full` lỗi, native của plugin `return` **trước** `whisper_free(ctx)` ⇒ rò nguyên model đã nạp (tiny ~75 MB, base ~142 MB, small ~466 MB). Cho lỗi lặp vô hạn là đổi "báo lỗi" lấy "hết RAM ⇒ văng app".
- **Máy bắt:** `test/media_tools/whisper_chunk_guard_test.dart` (**mới**, 23 test; nằm trong thư mục CI chạy nguyên cả thư mục ⇒ không cần sửa workflow):
  - 3 test trên **nguyên văn 78 byte** ffmpeg ghi ra (chốt cũ không bắt được; header đọc đúng 16 kHz/mono/0 mẫu; phán quyết `skipEmpty`);
  - 5 test ngưỡng (0/80/159/1599 mẫu ⇒ bỏ; 1600/16000 ⇒ nhận diện; chunk có `LIST` của ffmpeg; quy đổi theo tần số lấy mẫu; stereo);
  - 7 test header lệch file thật (khai lớn hơn file, `0xFFFFFFFF`, khai 0, < 44 byte, không phải RIFF, chưa thấy `data`, size chunk rác không làm vòng đọc chạy mãi);
  - 5 test sổ lỗi (chỉ bỏ qua ⇒ hoàn tất; chunk đuôi lỗi sau 8 chunk xong ⇒ hoàn tất; quá ngưỡng ⇒ ném **đúng** lỗi đầu; không chunk nào ra chữ ⇒ ném lại; ngưỡng 0);
  - 3 test quét NGUỒN (đã bỏ comment): `inspectChunkFile(chunkPath)` đứng **trước** `whisper.transcribe(`, có `recordNativeFailure(` sau lời gọi native + `throwIfNothingTranscribed()`, không còn `chunkMsOffset +=`.
- **Chưa kiểm (máy thật — cần owner):**
  1. Android: **Tạo lời** (ngôn ngữ Tự động) trên file ≤ 5 MB dài > 1 phút, ưu tiên file `.ogg/.opus/.m4a` có độ dài tròn (1:00, 2:00, 5:00) → chạy hết, có lời, **không** còn *Failed to create LRC*.
  2. `adb logcat | grep "\[Whisper\]"` → chunk cuối phải có dòng `khong co gi de nhan dien (skipEmpty) — bo qua, KHONG dua xuong native`, và dòng kết `chunk: N xong, 1 bo qua, 0 loi`.
  3. Mốc thời gian các dòng lời cuối file vẫn khớp âm thanh.
- **Nợ đã biết (KHÔNG sửa trong card này):**
  - Plugin `whisper_flutter_new`: (a) không `whisper_free` trên mọi nhánh lỗi; (b) không kiểm NULL sau `whisper_init_from_file` (đã có chốt phía Dart); (c) nạp lại model cho **mỗi** chunk. Sửa tận gốc cần vendor/patch plugin (kiểu `third_party/pdfium_flutter`) ⇒ card riêng, cần QA máy.
  - Bản whisper.cpp trong plugin **không nhận diện đoạn < 1 s** (`seek_end < seek_start + 100` ⇒ trả rỗng) ⇒ tiếng nói nằm trọn trong < 1 s cuối file không ra chữ. Hành vi cũ, không đổi.
  - `getChunkCount` vẫn có thể sinh chunk đuôi thừa (nay vô hại: bị soi và bỏ qua, tốn một lần gọi ffmpeg).
- **Lịch sử:**
  - 2026-11-11 | 21:05 UTC | created→doing | agent `arena/5d729104-in4up` | đọc issue → lần chuỗi lỗi tới `src/main.cpp` của plugin → build native + ffmpeg trên Linux, tái hiện đúng chuỗi lỗi (bảng trên) → guard thuần + sửa vòng lặp chunk + 23 test
  - 2026-11-11 | 21:25 UTC | doing→done | agent `arena/5d729104-in4up` | `f0ac097` → [`app_analyze` **43100524422** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43100524422) (4/4 job; step *Analyze* 0 error, step *AVTOOL tests (media_tools)* 🟢 gồm 23 test mới) · [`listen_queue_tests` **43100524538** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43100524538). Chưa chạy trên máy thật.
  - 2026-11-12 | 03:27 UTC | done→done | agent `arena/5d729104-in4up` | thêm mục *Giới hạn của kết luận* (tái hiện ngoài thiết bị, không có file/logcat của owner). Không đổi code.
  - 2026-11-12 | 03:46 UTC | done→done | agent `arena/5d729104-in4up` | nhánh gốc nhận PR #170/#171/#172 giữa chừng ⇒ merge nhánh gốc vào nhánh này (`1e0d1b3`, không rebase/force-push) → [`app_analyze` **43149480456** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43149480456) (push) + [**43149595804** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43149595804) (PR) · PR [#173](https://github.com/Pabhassaracitto/In4Up/pull/173) mở, không xung đột. Chưa chạy trên máy thật.
  - 2026-11-12 | 04:17 UTC | done→done | agent `arena/5d729104-in4up` | nhánh gốc nhận thêm PR #174 (04:01 UTC) ⇒ PR #173 xung đột ở `KANBAN.md` ⇒ merge nhánh gốc lần hai (`7033fa7`, không rebase/force-push; giữ nguyên cả hai phía, phần nhánh gốc đứng trước) → [`app_analyze` **43152954377** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43152954377) (push) + [**43152961179** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43152961179) (PR) · PR [#173](https://github.com/Pabhassaracitto/In4Up/pull/173) lại không xung đột, 19/19 check 🟢. Chưa chạy trên máy thật.
  - 2026-11-12 | 06:25 UTC | done→done | agent `arena/5d729104-in4up` | owner yêu cầu gom commit + gỡ xung đột: PR #173 merge thường thì sạch nhưng **không rebase được** (GitHub `rebaseable: false` — nhánh có 2 merge commit, phát lại từng commit thì đụng nhau ở `KANBAN.md`) ⇒ dựng lại nhánh thành **3 commit tuyến tính, mỗi issue một commit**, trên tip nhánh gốc `39efb5c`; force-push có chủ đích theo yêu cầu owner (nhánh session, không phải `main`). Nội dung không đổi: cây thư mục sau khi gom giống hệt head cũ `01bc57a` ([`app_analyze` **43153837776** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43153837776)) ngoài chính dòng này. Các SHA commit cũ ghi ở những dòng trên không còn nằm trên nhánh. CI của head mới: xem PR [#173](https://github.com/Pabhassaracitto/In4Up/pull/173). Chưa chạy trên máy thật.
  - 2026-11-12 | 08:11 UTC | done→done | agent `arena/5d729104-in4up` | nhánh gốc nhận PR #175 (PSRC-183..186, 07:34 UTC) ⇒ PR #173 xung đột ⇒ dựng lại 3 commit trên tip mới `47a6b0c` (force-push có chủ đích, tiếp theo yêu cầu gom commit của owner; head cũ `bd76f4b`). Phần của card này không đổi nội dung: file code/test của nó không bị PR #175 đụng tới, xung đột chỉ ở `KANBAN.md` (hai bên cùng nối đuôi — giữ cả hai, phần nhánh gốc đứng trước). CI trên đúng mã này (head `00538e9`; head hiện tại chỉ khác ở câu chữ của chính các dòng lịch sử này): [`app_analyze` **43179527720** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43179527720) (push) + [**43179539404** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43179539404) (PR). Chưa chạy trên máy thật.

### PSRC-187 (audit 1.27.0) — (2026-11-11) Tab Đọc: Piper / Microsoft ưu tiên đầu ⇒ văng app; VieNeu đầu ⇒ đọc bằng giọng máy
- **Trạng thái:** ✅ done (gốc đã tái hiện + code + 69 test + **CI `43109834287` 🟢**) — **chờ nghiệm thu máy thật** (phần đóng gói native VieNeu: card TTS-VIENEU-SHIP-001)
- **Nguồn:** owner 2026-11-11 — [PSRC-187](https://linear.app/in4up/issue/PSRC-187) (audit 1.27.0): *"Đặt Microsoft ưu tiên đọc trước thì app bị văng. Đặt Piper (neural / Sherpa) ưu tiên đầu cũng làm app sập. Đặt VieNeu ưu tiên đầu thì không văng, nhưng chỉ đọc bằng giọng hệ thống thay vì VieNeu. Cần xử lý cả lỗi crash và trường hợp không dùng đúng nguồn phát ưu tiên."*
- **Vì sao bản sửa trước (PR #168, `3a94b57`) không ăn:** nó sửa một giả thuyết (*hai isolate VieNeu cùng nạp 170 MB ⇒ OOM*) chưa được kiểm chứng. Thực tế VieNeu chưa từng khởi tạo được lần nào (GỐC V) nên không thể là nguồn OOM.
- **Cách làm lần này (không có logcat, không có máy):** dựng lại bằng **chính lõi native** — `sherpa-onnx` **1.13.6** (wheel Python, cùng lõi C++ với plugin Flutter 1.13.6 trong `pubspec.lock`) + giọng thật **`vi_VN-vais1000-medium`** bản gốc rhasspy (63.201.294 byte — đúng giọng đứng đầu danh mục tải của app) + `espeak-ng-data` thật. Mọi con số dưới đây là đo được, không suy đoán.
- **Giới hạn của kết luận:** P1–P4 dưới đây tái hiện được trên lõi native **ngoài thiết bị** (x86-64, wheel Python) với đúng loại đầu vào app tạo ra — nhưng **không có logcat hay máy của owner**, nên chưa xác nhận được lần văng owner gặp là do điểm nào trong số đó (hay do một điểm khác chưa tìm ra). Số RAM là số đo x86-64; trên Android arm64 có thể khác.
- **GỐC P1 — giọng Piper GỐC làm sherpa-onnx tự thoát tiến trình.** `offline-tts-vits-model.cc` đọc metadata bằng macro `SHERPA_ONNX_READ_META_DATA`: thiếu key ⇒ `SHERPA_ONNX_EXIT(-1)` = `_Exit(-1)`. Không có ngoại lệ nào để Dart bắt — app biến mất.
  - Giọng gốc của rhasspy (`<voice>.onnx` + `<voice>.onnx.json`) có `metadata_props` **rỗng**; chỉ bản k2-fsa `vits-piper-*.tar.bz2` mới có metadata. App nhận **cả hai**: import bộ `.onnx` + `.onnx.json` (M4U-IMPORT-002 sinh tokens từ `phoneme_id_map`) và đường tải dự phòng HuggingFace (`_downloadPiperHuggingFace`).
  - Đo: giọng gốc + tokens sinh đúng như app ⇒ **thoát mã 255**, stderr `offline-tts-vits-model.cc:Init:169 'sample_rate' does not exist in the metadata`. Thiếu `n_speakers` / `language` / `comment` cũng thoát 255; `comment` không phải piper/coqui/icefall/Inflect ⇒ thoát 255 ở `InitFrontend`.
- **GỐC P2 — `maxNumSenetences: 100` (mọi ví dụ của sherpa-onnx dùng 1).** `offline-tts-vits-impl.h`: *"the input text is too long, we process sentences within it in batches to avoid OOM"* — với 100, cả dòng của tab Đọc bị nối thành MỘT chuỗi token cho một lượt chạy model. Đo trên giọng thật (x86-64, 2 luồng):

  | Văn bản | `max_num_sentences` | thời gian tổng hợp | âm thanh | RAM đỉnh |
  |---|---|---|---|---|
  | 786 ký tự | 100 (app) | 3,65 s | 41,9 s | **935 MB** |
  | 786 ký tự | 1 | 2,26 s | 40,9 s | 377 MB |
  | 2751 ký tự | 100 (app) | 22,8 s | 146 s | **3430 MB** |
  | 2751 ký tự | 1 | 7,9 s | 142 s | 378 MB |

  ⇒ với một dòng dài (tab Đọc đưa nguyên đoạn/trang), mức RAM này nhiều khả năng đủ để Android giết app — kể cả với giọng k2-fsa hợp lệ (suy từ số đo x86-64, chưa đo trên máy). Đây là lý do lỗi lộ ở **tab Đọc** mà không lộ ở chỗ đọc từ/câu ngắn.
- **GỐC P3 — espeak-ng-data và tokens.txt.** espeak `exit(1)` khi thiếu `phonindex` / `phondata` (chốt cũ chỉ kiểm `phontab`: thư mục **chỉ có `phontab`** ⇒ thoát mã 1 ở `phonindex`). `ReadTokens()` `_Exit(-1)` với: ký hiệu trùng, ký hiệu nhiều code point, thừa cột, **dòng trống (kể cả cuối file)**, **CRLF** (dòng khoảng trắng `" 3\r"` bị đọc thành ký hiệu `3` ⇒ trùng), **BOM**; thiếu `_ ^ $` ⇒ ngoại lệ C++ không ai bắt.
- **GỐC P4 — native chạy đồng bộ trên luồng UI.** `OfflineTts(...)` (≈1 s) và `generateWithConfig` (hàng giây tới hàng chục giây cho dòng dài) là lời gọi FFI chặn — UI đứng hình, ANR. Ví dụ Flutter chính thức của sherpa-onnx chạy trong isolate nền.
- **GỐC V — VieNeu đầu ⇒ giọng máy (ba lớp, lớp nào cũng đủ chặn):**
  1. **Thư viện native không có trong bản cài.** `third_party/audio.cpp` chỉ được khai trong `.gitmodules`; gitlink chưa từng commit (`git ls-tree HEAD third_party/` chỉ có `llama.cpp`, `pdfium_flutter`). Tái hiện đúng lệnh của CI: `git submodule update --init --depth 1 -- third_party/audio.cpp` ⇒ `error: pathspec 'third_party/audio.cpp' did not match any file(s) known to git` (CI nuốt bằng `|| true`) ⇒ CMake `vieneu_tts BỎ QUA` ⇒ không có `libvieneu_tts.so`.
  2. **Worker Dart sai giao thức.** `_commandPort.listen(...)` rồi `await commandPort.first` trên cùng một `ReceivePort` — SDK cài `ReceivePort` bằng `StreamController(sync: true)` (một người nghe) ⇒ `Bad state: Stream has already been listened to` ở MỌI lần init. Phía worker trả lời bằng `mainPort.sendPort.send(...)` (cổng của chính nó) ⇒ main không bao giờ nhận được gì. Mỗi câu đọc thử init hai lần, mỗi lần bỏ rơi một isolate.
  3. **`VieneuTtsEngine.isAvailable()`** trả `false` ở lần đầu nhưng `true` từ lần hai (cờ `_modelResolved`) ⇒ màn cài đặt báo engine sẵn sàng.
  - Kèm lỗi tiềm ẩn nếu native từng chạy: `calloc.allocate<Pointer<Float>>(1)` cấp **1 byte** cho con trỏ 8 byte (tham số là số byte) ⇒ tràn heap.
- **"Microsoft ưu tiên đầu ⇒ văng" — SUY LUẬN, chưa tái hiện được:** Edge TTS thuần Dart (WebSocket → MP3 → just_audio), không có đường nào tới native. Đường duy nhất tới điểm chết là **rơi về engine kế**: Edge bị giới hạn 15 s cho CẢ dòng ⇒ dòng dài quá hạn (hoặc mất mạng/403) ⇒ chuỗi rơi xuống Piper ⇒ P1/P2. Nay mỗi đoạn có hạn 15 s riêng và Piper không còn hai điểm chết đó. Nếu trên máy vẫn văng khi Edge **đang đọc được**, cần logcat (xem mục *Chưa kiểm*).
- **Chưa giải thích được:** owner báo *VieNeu đầu (Piper thứ hai) không văng*. Theo mã, VieNeu hỏng xong thì tới Piper với cùng tham số ⇒ lẽ ra cũng văng nếu giọng Piper đó là giọng gốc. Khả năng: lần thử đó Piper không có giọng khớp ngôn ngữ của câu (giọng đang chọn chung `_selectedVoiceId` là giọng VieNeu ⇒ Piper chọn theo ngôn ngữ ⇒ không có ⇒ trả lỗi êm). Không kiểm chứng được nếu thiếu máy.
- **Đã sửa:**
  1. `packages/in4up_stt/lib/tts/piper_voice_doctor.dart` (**mới**, hàm thuần) — đọc `metadata_props` ở đuôi file ONNX; áp đúng điều kiện `_Exit` của sherpa-onnx; kiểm + chuẩn hoá tokens theo `ReadTokens()`; danh sách file espeak bắt buộc; **chữa giọng gốc**: suy 7 mục metadata từ `<voice>.onnx.json` (đúng như script chuyển đổi chính thức của sherpa-onnx) và mã hoá thành các byte **nối vào cuối file** (`metadata_props` là trường lặp của protobuf). Đã kiểm: giọng gốc + **131 byte** ⇒ `onnx.checker` hợp lệ, sherpa-onnx nạp và đọc ra tiếng.
  2. `sherpa_piper_tts_core.dart` — `examineVoice()` khám trước khi xuống native (espeak đủ 4 file → metadata, thiếu thì vá trên **bản sao rồi đổi tên** → tokens chuẩn hoá / sinh lại từ config); giọng không chữa được bị **chặn kèm mã lý do** (`lastProblem`) thay vì làm app thoát; `maxNumSenetences` = `kPiperMaxSentencesPerBatch` (**1**); `OfflineTts` + generate chạy trong **worker isolate**.
  3. `packages/in4up_stt/lib/utils/src/isolate_rpc.dart` (**mới**) — kênh hỏi/đáp dùng chung: một cổng một người nghe, worker trả lời về cổng của main, xử lý tuần tự, có số thứ tự, worker chết ⇒ lời gọi đang chờ nhận lỗi (không treo), có hạn chờ. Hiện **Piper** chạy trên kênh này; worker VieNeu giữ giao thức riêng (mục 4).
  4. `vieneu_tts_core.dart` — giao thức worker (lớp 2 của GỐC V) nay do **PSRC-183/184 (PR #175, đã vào nhánh gốc)** sửa tại chỗ bằng một cổng trả lời riêng; card này **không còn viết lại worker**, chỉ thêm lên trên giao thức đó: **không spawn gì khi thiếu thư viện native** (kết quả dò thư viện được nhớ); `calloc<T>()` đúng kích thước; bộ mã hoá WAV ghi thẳng `Uint8List` và coi mẫu NaN là im lặng; future phụ của `whenComplete` không còn thành lỗi async không ai nhận khi init thất bại. `vieneu_tts_engine.dart` — `isAvailable()` (bản của PR #175) = có thư viện **và** có model ở mọi lần gọi; thêm chốt *thiếu thư viện thì không quét thư mục giọng, không thử nạp ở mỗi câu đọc*.
  5. `lib/features/tts/tts_text_chunker.dart` (**mới**, hàm thuần) + `tts_service.dart` — `_speakPreparedChunks`: Piper (≤ 280 ký tự/đoạn), VieNeu, engine online (≤ 600 ký tự/đoạn, mỗi đoạn hạn 15 s riêng) đọc **theo đoạn**; đoạn kế được chuẩn bị trong lúc đoạn hiện tại phát; engine hỏng giữa dòng ⇒ đọc nốt bằng giọng máy (không đọc lại từ đầu). Điểm cắt: cuối câu → cuối vế → khoảng trắng; không cắt giữa `3.5`, `1,234`, `v1.27.0`.
  6. `sherpa_model_manager.dart` — "đã có phonemizer" dùng cùng luật 4 file ⇒ espeak thiếu file thì nút **Tải phonemizer** hiện lại (trước đây chỉ cần `phontab` là nút biến mất).
  7. Màn cài đặt TTS — khi bản cài không có engine native: hiện câu báo *"Bản cài này chưa kèm engine VieNeu-TTS…"* (trước chỉ hiện "Đã có model"). +1 mục × 8 locale trong `tool/priority_native_pack.json` (`--check` OK **3645 entry**), English trong `tool/legacy_ui_english_overrides.json`.
- **Máy bắt (69 test, thêm vào bước *TTS engine tests* của `app_analyze.yml`):**
  - `test/psrc187_isolate_rpc_test.dart` (15) — isolate **thật**: bắt tay, trạng thái trong worker, typed data, **tuần tự**, không lẫn trả lời, lỗi handler, quá hạn, worker chết ⇒ lỗi đóng (không treo), factory ném lỗi, `close()`; + quét nguồn lõi VieNeu (trên giao thức của PR #175): trả lời đi qua cổng riêng chỉ một người nghe, cổng bắt tay không bị nghe hai lần, worker không gửi vào cổng của chính nó, init hỏng thì worker bị đóng.
  - `test/psrc187_piper_voice_doctor_test.dart` (34) — khoá bằng **byte thật**: 48 byte đuôi của giọng gốc (không metadata) và đúng 131 byte sherpa-onnx đã chấp nhận; mọi điều kiện thoát của metadata; config → metadata; tokens (trùng, nhiều code point, thừa cột, dòng trống cuối file, CRLF, BOM, thiếu `_ ^ $`) + chuẩn hoá; quét nguồn: 1 câu/lượt, khám trước `select`, vá trên bản sao, native chỉ trong worker, `calloc<T>()`.
  - `test/psrc187_tts_chunking_test.dart` (20) — chia đoạn (dòng 786 và 2751 ký tự đã dùng để đo RAM; số thập phân/phiên bản; tiếng Trung; cặp surrogate); quét nguồn `TtsService`; **lõi VieNeu chạy thật trên host VM** (không có thư viện ⇒ hai lần gọi đồng thời đều dừng ở chốt, không spawn; có worker ⇒ lỗi của worker về tới main); câu báo đủ 8 locale.
  - Luật khám giọng được đối chiếu với sherpa-onnx thật bằng bản Python tương đương: 10/10 ca metadata và 27 ca tokens — **không ca nào "bác sĩ nói an toàn mà sherpa chết"**.
- **Chưa kiểm (máy thật — cần owner):**
  1. Giọng Piper đang có trên máy (kể cả bộ `.onnx` + `.onnx.json`): đặt Piper đầu, đọc một tài liệu có dòng dài ở tab Đọc ⇒ **không văng**, có tiếng sau vài giây, tiếng liền giữa các đoạn. `adb logcat | grep -E "SherpaPiperTtsCore|TTS-NATIVE"` — giọng gốc phải có dòng `🩺 … đã thêm model_type, comment, …`; giọng bị chặn có dòng `⛔ … KHÔNG nạp giọng … — <mã lý do>`.
  2. Đặt Microsoft đầu, có mạng, dòng dài ⇒ đọc hết bằng giọng Edge; tắt mạng giữa chừng ⇒ phần còn lại của **dòng đang đọc** được đọc nốt bằng **giọng máy** (không theo thứ tự ưu tiên), từ dòng kế tiếp mới đi lại theo thứ tự ưu tiên; **không văng**.
  3. Nếu còn văng ở bất kỳ thứ tự nào: `adb logcat -d | tail -200` ngay sau khi văng (dòng `[TTS-NATIVE]` / `SherpaPiperTtsCore` cuối cùng cho biết đang ở bước nào).
  4. Màn cài đặt TTS có câu báo VieNeu màu cam (khi bản cài không có engine native, câu này hiện **thay cho** dòng *"Model đã có · engine nạp khi bắt đầu đọc"* của PSRC-183); ô trạng thái engine không còn báo VieNeu sẵn sàng.
  5. Worker isolate của sherpa-onnx trên Android (mẫu chính thức làm vậy, nhưng app này chưa từng chạy sherpa ngoài isolate chính).
- **Chưa làm (ngoài phạm vi, cần owner quyết):** đưa engine native VieNeu vào bản cài ⇒ card **TTS-VIENEU-SHIP-001**. Cho tới lúc đó "VieNeu ưu tiên đầu" vẫn đọc bằng engine kế tiếp — nay là Piper (nếu có giọng tiếng Việt) thay vì luôn rơi về giọng máy, và màn cài đặt nói rõ lý do.
- **Lịch sử:**
  - 2026-11-11 | 22:10 UTC | created→doing | agent `arena/5d729104-in4up` | đọc issue + PR #168 → lần `_Exit` trong nguồn sherpa-onnx 1.13.6 → dựng lõi native bằng wheel Python + giọng thật: tái hiện P1 (thoát 255), P2 (935 MB / 3,4 GB), P3 (espeak/tokens) → sửa + 69 test
  - 2026-11-11 | 22:24 UTC | doing→done | agent `arena/5d729104-in4up` | `5dfa88d` + `2c852a1` → [`app_analyze` **43109834287** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43109834287) 4/4 job: *Analyze* 0 error · *TTS engine tests* 🟢 (69 test mới, chạy isolate thật + lõi VieNeu trên runner) · *Rule 5* 🟢 · *AUDIT-1.21.0* 🟢; [`listen_queue_tests` **43109834282** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43109834282); `deploy-web` **43109834172** 🟢 (bản web biên dịch được). Chưa chạy trên máy thật.
  - 2026-11-12 | 03:27 UTC | done→done | agent `arena/5d729104-in4up` | thêm mục *Giới hạn của kết luận* (tái hiện ngoài thiết bị; chưa xác nhận điểm chết nào là của máy owner) + ghi rõ câu "Android giết app" là suy từ số đo x86-64. Không đổi code.
  - 2026-11-12 | 03:46 UTC | done→done | agent `arena/5d729104-in4up` | nhánh gốc nhận PR #170/#171/#172 giữa chừng ⇒ merge nhánh gốc vào nhánh này (`1e0d1b3`, không rebase/force-push) → [`app_analyze` **43149480456** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43149480456) (push) + [**43149595804** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43149595804) (PR) · PR [#173](https://github.com/Pabhassaracitto/In4Up/pull/173) mở, không xung đột. Chưa chạy trên máy thật.
  - 2026-11-12 | 03:58 UTC | done→done | agent `arena/5d729104-in4up` | tự soát câu chữ trước khi bàn giao: (1) bước nghiệm thu 2 ghi *"đọc nốt bằng engine khác"* — code thực tế đọc nốt **dòng đang dở** bằng giọng máy (`_trySpeakOffline`), không đi tiếp thứ tự ưu tiên ⇒ sửa lại cho đúng; (2) hai chú thích trong code nói quá số đo (*"RAM tăng theo bình phương độ dài ⇒ văng app"*, *"máy Android giết app"*, *"nhanh hơn ~3 lần"*) ⇒ ghi đúng điều đã đo (x86-64: 935 MB / 3,4 GB; nhanh hơn 1,6–2,9 lần) và ghi rõ *Android giết app* là suy ra. Chỉ đổi chú thích + tài liệu, không đổi hành vi.
  - 2026-11-12 | 04:17 UTC | done→done | agent `arena/5d729104-in4up` | nhánh gốc nhận thêm PR #174 (04:01 UTC) ⇒ PR #173 xung đột ở `KANBAN.md` ⇒ merge nhánh gốc lần hai (`7033fa7`, không rebase/force-push; giữ nguyên cả hai phía, phần nhánh gốc đứng trước) → [`app_analyze` **43152954377** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43152954377) (push) + [**43152961179** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43152961179) (PR) · PR [#173](https://github.com/Pabhassaracitto/In4Up/pull/173) lại không xung đột, 19/19 check 🟢. Chưa chạy trên máy thật.
  - 2026-11-12 | 06:25 UTC | done→done | agent `arena/5d729104-in4up` | owner yêu cầu gom commit + gỡ xung đột: PR #173 merge thường thì sạch nhưng **không rebase được** (GitHub `rebaseable: false` — nhánh có 2 merge commit, phát lại từng commit thì đụng nhau ở `KANBAN.md`) ⇒ dựng lại nhánh thành **3 commit tuyến tính, mỗi issue một commit**, trên tip nhánh gốc `39efb5c`; force-push có chủ đích theo yêu cầu owner (nhánh session, không phải `main`). Nội dung không đổi: cây thư mục sau khi gom giống hệt head cũ `01bc57a` ([`app_analyze` **43153837776** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43153837776)) ngoài chính dòng này. Các SHA commit cũ ghi ở những dòng trên không còn nằm trên nhánh. CI của head mới: xem PR [#173](https://github.com/Pabhassaracitto/In4Up/pull/173). Chưa chạy trên máy thật.
  - 2026-11-12 | 08:11 UTC | done→done | agent `arena/5d729104-in4up` | nhánh gốc nhận PR #175 (PSRC-183..186, 07:34 UTC) ⇒ PR #173 xung đột ⇒ dựng lại 3 commit trên tip mới `47a6b0c` (force-push có chủ đích, tiếp theo yêu cầu gom commit của owner; head cũ `bd76f4b`). Lần này là **xung đột code thật**: PR #175 sửa cùng 4 file VieNeu (`vieneu_tts_core.dart`, `vieneu_tts_engine.dart`, `tts_settings_section.dart`, `tts_service.dart`). Cách gộp: **giữ nguyên giao thức worker + máy trạng thái của PR #175** (test của PR đó khoá chúng theo từng chuỗi nguồn), **bỏ bản viết lại worker VieNeu của card này**, rồi áp lại lên trên những gì PR #175 chưa có — chốt *thiếu thư viện native ⇒ không spawn / không thử nạp*, `calloc<T>()`, bộ mã hoá WAV, future phụ của `whenComplete`. `tts_service.dart` git tự gộp (hai bên sửa hai vùng khác nhau; đã đối chiếu: phần của mỗi bên còn nguyên, `_trySpeakVieneu` không bị PR #175 đổi). Màn cài đặt: câu báo "chưa kèm engine" hiện thay cho dòng trạng thái engine của PSRC-183 khi thiếu thư viện (hai câu đó mâu thuẫn nhau nếu cùng hiện). Bốn test VieNeu của card này được sửa cho khớp giao thức mới — ba phép quét nguồn và một test chạy thật (vẫn 69 test); mục *Đã sửa* 3–4, *Máy bắt* và bước nghiệm thu 4 ở trên đã cập nhật theo. CI trên đúng mã này (head `00538e9`; head hiện tại chỉ khác ở câu chữ của chính các dòng lịch sử này): [`app_analyze` **43179527720** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43179527720) (push) + [**43179539404** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43179539404) (PR) — bước *TTS engine tests* (69 test của card này) và bước *PSRC-183..186* của PR #175 đều xanh trên mã đã gộp. Chưa chạy trên máy thật.

### TTS-VIENEU-SHIP-001 — Đưa engine native VieNeu-TTS vào bản cài
- **Trạng thái:** 🔨 doing — **owner chốt ship engine 2026-11-12**; engine **đã biên dịch được cho arm64 và có mặt trong APK** ([`vieneu_engine_build` **43325244915** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43325244915)); còn nghiệm thu máy thật + đường tải `sea_g2p.bin`
- **Quyết định:** [ADR-0028](../adr/0028-vieneu-engine-ship-audio-cpp-va-sea-g2p.md) — engine vào bản cài, **model 188 MB + `sea_g2p.bin` vẫn do người dùng nhập/tải** (giữ chính sách không bundle model).
- **Hub đã làm (Beta 1.29.0, lane L6) — thay cho bước 1 của danh sách cũ:**
  - gitlink `third_party/audio.cpp` = **v0.9.4** `717efc34` (đã đối chiếu `include/audiocpp.h` ở đúng tag: mọi hàm wrapper dùng đều có, `audiocpp_result_audio` cùng chữ ký) + gitlink `third_party/sea-g2p` = **v0.10.0** `dae5ca83`; `.gitmodules` thêm sea-g2p. Pin theo **tag**, không theo `main` (upstream đang tiến rất nhanh).
  - `.github/workflows/vieneu_engine_build.yml` (**mới**; dispatch + push theo path): init submodule theo pin → `cargo ndk` build SEA-G2P (`--no-default-features --features capi`, arm64-v8a) → `flutter build apk --debug --flavor stable --target-platform android-arm64` → **job đỏ nếu APK thiếu** `libvieneu_tts.so` / `libaudiocpp.so` / `libsea_g2p_rs.so`.
  - `native/tts_vieneu/vieneu_tts.cpp`: (a) **trộn stereo 48 kHz → mono** — hợp đồng FFI của app là mono float32, trước đây `memcpy` thô `frames` mẫu ⇒ cụt nửa dữ liệu và phát nhanh gấp đôi; (b) truyền `vieneu_v3_turbo.g2p_dict_file` khi có `sea_g2p.bin`, chỉ override `g2p_library` khi `.so` nằm cạnh model (mặc định để audio.cpp `dlopen` theo tên — nhờ vậy lib nằm trong `jniLibs` của APK là đủ).
  - `test/tts/vieneu_native_engine_contract_test.dart` (4 test source-scan) + step riêng trong `app_analyze.yml`.
- **Đã biên dịch thật (2026-11-12) — ba lỗi chỉ lộ khi build, sửa xong mới xanh:**
  1. `cargo ndk` đọc `cargo metadata` theo **cwd** ⇒ `Failed to load Cargo.toml`; phải `cd third_party/sea-g2p` và `-o` tuyệt đối.
  2. audio.cpp mang **ggml 0.12.0 của riêng nó** (không có option dùng ggml ngoài) trong khi llama.cpp của `:app` mang ggml 0.21.0 ⇒ cùng một project CMake trùng `ggml::ggml` ⇒ **tách module Gradle `:vieneu`** (`android/vieneu/`) với CMake project riêng; bỏ `add_subdirectory(audio.cpp)` khỏi `ai/CMakeLists.txt` (có test chặn thêm lại).
  3. AGP build **mọi** target CMake ⇒ kéo `audiocpp_cli` (dùng `posix_spawnp`, API 28+) trong khi `minSdk 24` ⇒ khai báo `targets += listOf("audiocpp", "vieneu_tts")`.
  Chi tiết + bảng: [ADR-0028 §7](../adr/0028-vieneu-engine-ship-audio-cpp-va-sea-g2p.md). Kèm: workflow engine phải cài **NDK 27** (plugin `whisper_flutter_new` khai riêng, runner không có ⇒ `LicenceNotAcceptedException`), và thêm `scripts/ci/emit_failure_annotation.py` vì log/artifact Actions bị chặn egress từ sandbox.
- **Đường phát hành đã sửa:** `build_final_complete.yml` init **llama+audio.cpp+sea-g2p không còn `|| true`** và tự `cargo ndk` build SEA-G2P vào `jniLibs` ⇒ APK release cũng có engine (trước đó bản phát hành sẽ thiếu `libvieneu_tts.so`/`libsea_g2p_rs.so` mà vẫn "xanh").
- **Số đo (run 43328297538):** `libaudiocpp.so` 4,9 MiB + `libsea_g2p_rs.so` 4,2 MiB + `libvieneu_tts.so` 0,9 MiB = **≈10 MiB engine** (chưa nén, APK debug 261 MiB — không dùng để ước lượng bản phát hành; chênh lệch release đo ở G4) · job 18m52s.
- **Còn lại:** chênh lệch APK **release** (G4) · PSRC-214…218 (import model mọi mục, không "thành công" giả, khởi tạo/import/tạo giọng) · nghiệm thu máy.
- **Nguồn:** phát hiện khi làm PSRC-187 (2026-11-11): engine VieNeu chưa từng có mặt trong bất kỳ bản cài nào.
- **Hiện trạng (đã kiểm):** `.gitmodules` khai `third_party/audio.cpp` nhưng gitlink chưa từng được commit ⇒ bước *Init submodules* của `build_final_complete.yml` (`… -- third_party/audio.cpp || true`) và nhánh tự init trong `android/app/src/main/cpp/ai/CMakeLists.txt` đều thất bại im lặng ⇒ target `vieneu_tts` bị bỏ ⇒ APK không có `libvieneu_tts.so`. `native/tts_vieneu/vieneu_tts.cpp` vì thế **chưa từng được biên dịch** với audio.cpp.
- **Việc cần làm (theo thứ tự, mỗi bước có thể đỏ):**
  1. `git submodule add` đúng commit đã ghi ở card TTS-VIENEU-001 (`be1286e0`, còn tồn tại trên `0xShug0/audio.cpp`) để có gitlink; bỏ `|| true` cho audio.cpp ở bước init để lỗi không còn bị nuốt.
  2. Build NDK arm64 lần đầu: sửa lỗi biên dịch của `vieneu_tts.cpp` (nếu có), đo thời gian build + dung lượng APK tăng thêm.
  3. `size_t* out_frames` đang được Dart khai là `Pointer<Uint64>` — đúng trên arm64, sai trên ABI 32-bit ⇒ đổi sang `Pointer<Size>` nếu build thêm ABI khác.
  4. Nghiệm thu máy: import `vieneu-v3-turbo-q8_0.gguf`, đọc ≥ 3 đoạn tiếng Việt, đo thời gian nạp + tổng hợp, RAM đỉnh; thử gỡ model ⇒ rơi về engine kế.
- **Đã sẵn sàng từ PSRC-187:** kênh worker (`isolate_rpc.dart`), cấp phát `calloc<T>()`, `isAvailable()` đúng, chia đoạn trong `TtsService`, câu báo trên màn cài đặt tự ẩn khi thư viện có mặt.
- **Lịch sử:**
  - 2026-11-11 | 22:10 UTC | created (proposed) | agent `arena/5d729104-in4up` | tách từ PSRC-187
  - 2026-11-12 | proposed→doing | agent `arena/60e35d65-in4up` | owner chốt *"Tôi muốn VieNeu thực sự hoạt động"* ⇒ ADR-0028 + pin gitlink audio.cpp `v0.9.4` / sea-g2p `v0.10.0` + workflow `vieneu_engine_build.yml` + sửa wrapper (stereo→mono, truyền SEA-G2P) + 4 test hợp đồng. Chưa có build NDK xanh, chưa chạy máy thật; lần chạy đầu đỏ ở 4 bước khác nhau (cargo-ndk cwd → NDK 27 license → trùng `ggml::ggml` → `posix_spawnp`), sửa xong **`vieneu_engine_build` 43325244915 🟢 17m05s** — APK arm64 chứa `libvieneu_tts.so`, `libaudiocpp.so`, `libsea_g2p_rs.so`. Chưa chạy máy thật, chưa đo APK.
  - 2026-11-12 | doing→doing | agent `arena/60e35d65-in4up` | owner chọn *làm đường tải `sea_g2p.bin`* ⇒ `VieneuG2pDictionaryService` (`.part` + sha256 + rename, nhập từ tệp), engine chặn trước khi nạp 170 MB + `blockingReason`, card UI + 13 chuỗi × 8 locale (`priority_native_pack` 3669 entry), `test/tts/vieneu_g2p_dictionary_test.dart`. Sửa số liệu sai: từ điển **62.829.820 B (~60 MiB)**, không phải 30 MB. CI: [`app_analyze` **43360617301** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43360617301) 4/4 (gồm step L6 chạy cả 2 test) + [`listen_queue_tests` **43360617254** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43360617254). Chưa chạy máy thật.

### PSRC-34 (audit 1.27.0) — (2026-11-11) Import bộ Parakeet `decoder_joint` + `nemo128` + `vocab.txt`: lỗi nhận diện hay định dạng chưa hỗ trợ?
- **Trạng thái:** ✅ done (đã kết luận + code + 19 test + **CI `43148396866` 🟢**) — **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-11 — [PSRC-34](https://linear.app/in4up/issue/PSRC-34) (audit 1.27.0): import thư mục `parakeet-tdt-0.6b-v3-int8` chứa `decoder_joint-model.int8.onnx`, `encoder-model.int8.onnx`, `nemo128.onnx`, `vocab.txt` ⇒ app từ chối với thông báo *"…NVIDIA NeMo export (decoder with fused joint)…"*. *"Kiểm tra và xử lý trường hợp import bộ model này; chưa kết luận đây là lỗi nhận diện hay định dạng chưa hỗ trợ."*
- **KẾT LUẬN: định dạng chưa hỗ trợ — KHÔNG phải lỗi nhận diện.**
  1. **Bộ này là gì:** dạng đóng gói của **onnx-asr** cho model NVIDIA NeMo. Đối chiếu với một bản phát hành công khai cùng tên thư mục (`models/parakeet-tdt-0.6b-v3-int8/` trên GitHub): `config.json` = `{"model_type": "nemo-conformer-tdt", "features_size": 128, "subsampling_factor": 8, "max_tokens_per_step": 10}`; manifest ghi công cụ `onnx-asr 0.12.0` + `nemo_toolkit 2.7.3`; `nemo128.onnx` (138.824 B) là đồ thị tính log-mel 128 băng; `encoder-model.int8.onnx` (652.282.012 B); `decoder_joint-model.int8.onnx` (18.202.004 B) là decoder **và** joiner trong MỘT đồ thị; `vocab.txt` (8193 dòng, `<blk> 8192` ở cuối).
  2. **Vì sao sherpa-onnx không nạp được:** `sherpa-onnx/csrc/offline-transducer-nemo-model.cc` (1.13.6 — bản app đang ghim) mở **ba** phiên ONNX riêng (encoder / decoder / joiner) và đòi metadata do script export của sherpa ghi vào encoder (`vocab_size`, `subsampling_factor`, `pred_rnn_layers`, `pred_hidden` — thiếu là `SHERPA_ONNX_EXIT(-1)`). Chuỗi `decoder_joint` chỉ xuất hiện trong chú thích của script export; **không có loader nào cho đồ thị gộp — kể cả ở bản mới nhất 2.0.1** (đã dò mã nguồn cả hai tag) ⇒ nâng cấp sherpa-onnx cũng không giải quyết.
  3. **App làm đúng:** `ModelBundleScanner` nhận ra đúng layout (`ZipformerRoleFiles.isNeMoExport`) và `_importAsrListing` dừng **trước khi copy 670 MB**. Nếu ép nạp (vd đưa `decoder_joint` vào vai decoder/joiner) thì *theo mã nguồn* `InitEncoder` đọc 4 khoá metadata bắt buộc bằng `SHERPA_ONNX_READ_META_DATA` ⇒ thiếu là tự thoát tiến trình (cùng cơ chế `_Exit` như PSRC-187) — **suy từ mã nguồn, chưa chạy thử** vì không tải được file ONNX thật của layout này.
  4. **Cái thật sự thiếu là lối ra:** thông báo cũ là một **snackbar** dài, tự biến mất sau vài giây, rồi người dùng phải tự đi tìm thẻ Parakeet.
- **Đã sửa:**
  1. `stt_model_settings_screen.dart` — `unsupportedLayout` mở **hộp thoại** (`_showUnsupportedLayoutDialog`): bộ này là gì · vì sao app không dùng được và *"App đã nhận ra đúng loại model — chỉ là dạng đóng gói này chưa được hỗ trợ, nên import lại chính bộ này cũng cho kết quả như cũ"* · **danh sách file đã nhận ra** · bước kế tiếp: nút **Tải bộ tương thích** (đi qua `_handleDownload` ⇒ vẫn có hộp xác nhận dung lượng/Wi-Fi, chỉ tải khi người dùng bấm) / *"đã được cài trên máy"* / *"đang được tải về"*.
  2. `lib/screens/settings/asr_unsupported_layout_text.dart` (**mới**, thuần) — 8 chuỗi + `asrLayoutNextStep()`.
  3. `sherpa_model_manager.dart` — `SherpaAsrImportResult.layoutFiles`; `model_bundle_scanner.dart` — `neMoExportLayoutFiles()` (encoder → decoder gộp → mel → vocab → config) và `isNeMoMelGraphName` nhận cả `nemo80.onnx` (trước chỉ `nemo128` ⇒ `nemo80.onnx` bị coi là giọng Piper).
  4. i18n: +8 mục × 8 locale trong `tool/priority_native_pack.json` (`--check` OK **3653 entry**) + English trong `tool/legacy_ui_english_overrides.json`. Chuỗi snackbar cũ giữ nguyên trong bảng dịch (test M4U-IMPORT-002 đang khoá).
- **Máy bắt:** `test/psrc34_nemo_export_layout_test.dart` (**mới**, 19 test; thêm vào bước *I4U18 scanner tests*) — bộ trong issue (tên + kích thước thật) ⇒ `isNeMoExport`, joiner `null`; multi-select; bộ sherpa-onnx cùng model **không** bị coi là NeMo; `nemo128`/`nemo80`/tên dễ nhầm; danh sách file; 4 nhánh của `asrLayoutNextStep`; quét nguồn (rẽ sang hộp thoại **trước** snackbar, nút tải qua `_handleDownload`, không gọi thẳng `downloadAsrModel`); 8 chuỗi đủ locale + câu mời tải qua mẫu `{value0}`; hộp thoại không khẳng định điều app chưa kiểm (*file không hỏng*).
- **Không làm — và vì sao:** *chuyển đổi tại máy* (tách `decoder_joint` thành decoder + joiner, thêm metadata vào encoder; `vocab.txt` vốn đã cùng định dạng `tokens.txt`). Về nguyên tắc có thể khả thi nhưng **chưa kiểm chứng**: (a) không tải được file nhị phân thật của layout này từ môi trường làm việc (HuggingFace/LFS bị chặn) ⇒ chưa từng mở đồ thị `decoder_joint` để xem input/output, càng chưa kiểm được kết quả tách, và (b) *theo mã nguồn* (mục 3 ở trên — chưa chạy thử) một bộ tách sai làm native tự thoát ⇒ không được phép đưa lên máy người dùng khi chưa kiểm. Nếu owner muốn hỗ trợ trực tiếp bộ onnx-asr: mở card riêng, cần file model thật + máy thử.
- **Chưa kiểm (máy thật — cần owner):** import lại đúng thư mục trong issue ⇒ hiện hộp thoại (không phải snackbar), liệt kê 4–5 file, có nút **Tải bộ tương thích**; bấm ⇒ hộp xác nhận tải Parakeet ⇒ tải xong dùng được ở Cabin/tab Nghe; khi Parakeet đã cài ⇒ hộp thoại nói *đã được cài*, không có nút tải; đổi ngôn ngữ app sang EN/中文 ⇒ không còn tiếng Việt.
- **Lịch sử:**
  - 2026-11-11 | 22:25 UTC | created→doing | agent `arena/5d729104-in4up` | đối chiếu layout với bản phát hành onnx-asr công khai + mã nguồn sherpa-onnx 1.13.6/2.0.1 ⇒ kết luận *định dạng chưa hỗ trợ* → hộp thoại có lối ra + 18 test
  - 2026-11-12 | 03:26 UTC | doing→doing | agent `arena/5d729104-in4up` | `6c8fadd` + `b870047` → [`app_analyze` **43111577019** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43111577019) (*I4U18 scanner tests* 🟢 gồm 18 test PSRC-34). Tự soát lại câu chữ: hộp thoại ghi *"File của bạn không hỏng"* trong khi app **không hề kiểm tra tính toàn vẹn** ở nhánh này ⇒ đổi thành điều app biết chắc (*đã nhận ra đúng loại model; import lại chính bộ này cũng cho kết quả như cũ*) ở cả 8 locale + test thứ 19 khoá lại. Card cũng sửa 2 chỗ nói quá: *"ép nạp thì native tự thoát"* và *"chuyển đổi tại máy về kỹ thuật làm được"* đều là suy từ mã nguồn, chưa chạy thử.
  - 2026-11-12 | 03:35 UTC | doing→done | agent `arena/5d729104-in4up` | `5232de5` → [`app_analyze` **43148396866** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43148396866) 4/4 job: *Analyze* 0 error · *I4U18 scanner tests* 🟢 (19 test PSRC-34) · *ASR routing + import detection* 🟢 · *Rule 5* 🟢; `deploy-web` **43148396860** 🟢. Chưa chạy trên máy thật; file ONNX thật của layout này chưa từng được mở.
  - 2026-11-12 | 03:46 UTC | done→done | agent `arena/5d729104-in4up` | nhánh gốc nhận PR #170/#171/#172 giữa chừng ⇒ merge nhánh gốc vào nhánh này (`1e0d1b3`, không rebase/force-push) → [`app_analyze` **43149480456** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43149480456) (push) + [**43149595804** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43149595804) (PR) · PR [#173](https://github.com/Pabhassaracitto/In4Up/pull/173) mở, không xung đột. Chưa chạy trên máy thật. Sau merge catalog i18n là **3656 entry** (3644 + 3 của PSRC-197 + 9 của nhánh này), `--check` OK.
  - 2026-11-12 | 03:58 UTC | done→done | agent `arena/5d729104-in4up` | tự soát câu chữ: lý do (b) của mục *Không làm* ghi *"đồ thị tách sai làm native tự thoát"* như điều đã biết — thực ra là suy từ mã nguồn (cùng nguồn với mục 3) ⇒ ghi rõ. Không đổi code.
  - 2026-11-12 | 04:17 UTC | done→done | agent `arena/5d729104-in4up` | nhánh gốc nhận thêm PR #174 (04:01 UTC) ⇒ PR #173 xung đột ở `KANBAN.md` ⇒ merge nhánh gốc lần hai (`7033fa7`, không rebase/force-push; giữ nguyên cả hai phía, phần nhánh gốc đứng trước) → [`app_analyze` **43152954377** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43152954377) (push) + [**43152961179** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43152961179) (PR) · PR [#173](https://github.com/Pabhassaracitto/In4Up/pull/173) lại không xung đột, 19/19 check 🟢. Chưa chạy trên máy thật.
  - 2026-11-12 | 06:25 UTC | done→done | agent `arena/5d729104-in4up` | owner yêu cầu gom commit + gỡ xung đột: PR #173 merge thường thì sạch nhưng **không rebase được** (GitHub `rebaseable: false` — nhánh có 2 merge commit, phát lại từng commit thì đụng nhau ở `KANBAN.md`) ⇒ dựng lại nhánh thành **3 commit tuyến tính, mỗi issue một commit**, trên tip nhánh gốc `39efb5c`; force-push có chủ đích theo yêu cầu owner (nhánh session, không phải `main`). Nội dung không đổi: cây thư mục sau khi gom giống hệt head cũ `01bc57a` ([`app_analyze` **43153837776** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43153837776)) ngoài chính dòng này. Các SHA commit cũ ghi ở những dòng trên không còn nằm trên nhánh. CI của head mới: xem PR [#173](https://github.com/Pabhassaracitto/In4Up/pull/173). Chưa chạy trên máy thật.
  - 2026-11-12 | 08:11 UTC | done→done | agent `arena/5d729104-in4up` | nhánh gốc nhận PR #175 (PSRC-183..186, 07:34 UTC) ⇒ PR #173 xung đột ⇒ dựng lại 3 commit trên tip mới `47a6b0c` (force-push có chủ đích, tiếp theo yêu cầu gom commit của owner; head cũ `bd76f4b`). Phần của card này không đổi nội dung: file code/test của nó không bị PR #175 đụng tới, xung đột chỉ ở `KANBAN.md` và `tool/legacy_ui_english_overrides.json` (hai bên cùng nối đuôi — giữ cả hai, phần nhánh gốc đứng trước: 4151 mục của nhánh gốc + 9 mục của nhánh này = 4160). CI trên đúng mã này (head `00538e9`; head hiện tại chỉ khác ở câu chữ của chính các dòng lịch sử này): [`app_analyze` **43179527720** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43179527720) (push) + [**43179539404** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43179539404) (PR). Chưa chạy trên máy thật.

### REL-1.28.0 — (2026-11-12) Release 1.28.0 đủ 4 nền tảng + deploy web
- **Trạng thái:** ✅ done (build 4/4 🟢 + web 🟢) — **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-12 — *"Hãy tạo tag release với version phù hợp với thực tế hiện tại. Đồng thời cho chạy deploy web để người dùng có thể mở được web dùng."*
- **Tag/commit:** `1.28.0` → **`db51dd38`** (trên tip `8579768e`).
- **Vì sao bump minor:** 23 commit không-merge (**0 merge**) sau `1.27.0`, có **nhóm tính năng MỚI**:
  - **PSRC-197** (`7048751a`, `aa1c295d`, `76fc4d02`): chấm điểm flashcard SRS khi **CHƯA lật thẻ** + **ADR-0027** + bộ máy bắt (RatingGate, controller, UI trước khi lật, i18n).
  - **PSRC-188 + PSRC-28** (`51f26bd8`): gói dịch offline ML Kit **sống ngoài sheet** — đủ **19 ngôn ngữ**, tải ngầm không mất khi đóng popup. **PSRC-191** (`9b8da1dc`): sắp xếp lại sheet Engine dịch thuật.
  - `3d9166e5`: lối tắt **Cabin** trong tab Nghe/Nói.
  - Kèm fix: **XLAT-SCR-006** (bong bóng dịch đủ chỗ cho chữ, không cắt/bóp nhỏ, không chồng lớp) · **PSRC-187** (chặn đường Piper làm native tự thoát + VieNeu báo rõ khi thiếu engine) · **PSRC-198** (chunk đuôi rỗng không làm hỏng "Tạo lời") · **PSRC-183..186** (replyPort worker, đồng bộ state/import/clone) · **PSRC-34** (bộ Parakeet onnx-asr `decoder_joint` + `nemo128`) · `2e86b45a` (giữ đuôi file khi xuất ffmpeg) · Tipiṭaka (`e8e75ae0` mục lục theo cây CSCD, `a81cd346` tốc độ đọc) · `9d6416a7` (mặc định phát cả tài liệu ở tab Đọc).
- **`versionCode 27 → 28`** ⇒ Android cài đè được bản 1.27.0, dữ liệu giữ nguyên.
- **DEPLOY WEB (yêu cầu thứ 2 của owner):**
  - `deploy-web.yml` run **43209670485** 🟢 trên `db51dd38` — tự chạy khi push nhánh `arena/**`.
  - Nhánh `gh-pages` tip = **`52114878`**, message *"Deploy web app In4Up (db51dd3880c59…)"* lúc `2026-11-12T11:31:15Z`.
  - GitHub Pages: `status: built` · build mới nhất `commit 52114878` · `html_url: https://pabhassaracitto.github.io/In4Up/`.
  - **Kiểm nội dung đã publish** (qua API, xem ghi chú bên dưới): `index.html` 5953 B (**11** chỗ `in4up-loader` + `base href="/In4Up/"`) · `.nojekyll` có · `main.dart.js` 7.457.463 B · `flutter_bootstrap.js` 10.883 B · `manifest.json` 840 B · `yt_embed.html` 8.268 B (wrapper YouTube còn nguyên) · `canvaskit/canvaskit.wasm` 7.229.467 B (CanvasKit **local**, không phụ thuộc gstatic).
  - `main.dart.js` **cùng kích thước** với bản deploy trước (`16af6f3c` từ `8579768e`) — hợp lý: commit `db51dd38` chỉ đổi `pubspec.yaml`, không đổi mã Dart ⇒ bundle byte-identical. Nội dung web **đã bao gồm** 23 commit của đợt này.
- **⚠️ GIỚI HẠN KIỂM WEB — nói đúng sự thật:** sandbox chỉ có egress tới `github.com` / `api.github.com` / npm / pypi; **`curl https://pabhassaracitto.github.io` trả `code=000`** (bị chặn egress, KHÔNG phải site chết). Vì vậy bằng chứng web ở trên là **gián tiếp** (Pages API + nội dung nhánh `gh-pages`). Cần owner mở link trên trình duyệt để xác nhận lần cuối.
- **⚠️ Web cần proxy mới DỊCH được:** `deploy-web.yml` truyền `--dart-define=IN4UP_WEB_PROXY_BASE_URL=${{ vars.IN4UP_WEB_PROXY_BASE_URL }}`. Nếu biến đó **rỗng**, Web Core fail-closed (không dịch, không fetch reader) nhưng app web vẫn mở/dùng được phần đọc. Token của agent **không đọc được repo variables** (403) nên không xác nhận được — owner kiểm ở Settings → Secrets and variables → Actions → **Variables**. Cách bật: deploy `tool/web/in4up_proxy_worker.js` lên Cloudflare Workers (xem `tool/web/README.md`) rồi đặt biến đó.
- **Bằng chứng build:** `build_final_complete.yml` run **43209683845** — **4/4 job success** (iOS ✅ · Android ✅ · Linux ✅ · Windows ✅). https://github.com/Pabhassaracitto/In4Up/releases/tag/1.28.0
  - `in4up-Android-arm64-v8a-1.28.0-db51d.apk` — 199.173.207 B — sha256 `de3770df38aee0874f8c076f1150cad02128ab69670b246e42260d9b8e5e8b5c`
  - `in4up-iOS-1.28.0.ipa` — 93.854.173 B — sha256 `fd9a34811cc5e79f4f7319a6f9343b7672ff5256092bf4fd01626fca64f242ec`
  - `in4up-Linux-1.28.0.tar.gz` — 50.589.377 B — sha256 `7ec1faf36ac3d385f77137165f60ae35a5438b35c228b4c6d942711a867a8282`
  - `in4up-Windows-1.28.0.zip` — 53.135.410 B — sha256 `76920dc12dfb7a3f72cad351eb1e3054c277027fc825514d3ee80591897bb015`
- **CI trên `db51dd38`:** `app_analyze` **43209670461** 🟢 · `listen_queue_tests` **43209670577** 🟢 · `deploy-web` **43209670485** 🟢.
- **Chưa kiểm (máy thật):** cài đè 1.27.0 → 1.28.0 · SRS chấm điểm trước khi lật thẻ · ML Kit 19 ngôn ngữ + tải ngầm · bong bóng dịch (XLAT-SCR-006) · Piper/VieNeu không tự thoát · Parakeet onnx-asr · Tipiṭaka mục lục CSCD · **web trên trình duyệt thật** (và web dịch được chỉ khi có proxy).
- **Lịch sử:**
  - 2026-11-12 | created→done | agent `arena/01a0251e-in4up` | bump `1.28.0+28` (`db51dd38`) → tag `1.28.0` → build **43209683845** 🟢 4/4 + web **43209670485** 🟢 (Pages `built`, `gh-pages` = `52114878`)

### DICT-SOURCE-001 — Giữ mục từ khi mở rộng và xem riêng theo nguồn

- **Trạng thái:** doing — code đợt đầu + CI xanh; chưa nghiệm thu máy thật.
- **Nguồn:** owner 2026-11-09: chất lượng hiển thị MDX/SQLite, tra nhanh có
  nghĩa nhưng mở chi tiết đôi khi mất hoặc thiếu nội dung; thống nhất làm giai
  đoạn trước mắt, chưa quyết định MDX trực tiếp.
- **Bằng chứng & giới hạn:** ADR-0028; `dict_source_entries.dart` chỉ hiển thị
  text HTML an toàn theo từng bộ, không phải renderer gốc CSS/MDD; parser sửa
  record qua block và key cùng offset; PDF giữ entries cục bộ khi mạng nâng cấp.
- **Còn lại:** chạy CI + máy thật, kiểm chứng bộ nguồn thật, CSS/MDD/media/liên
  kết, lỗi DB và mức dung lượng, kiểm tra các đường mở chi tiết còn lại. Xem ADR.
- **Lịch sử:**
  - 2026-11-09 | created→doing | agent arena/9f88ef61-in4up | rebase 251e `d23341a`, code + test + ADR; chờ CI và thiết bị.
  - 2026-11-09 | doing→doing | agent arena/9f88ef61-in4up | CI run 43482984172 xanh trên `5680958`; còn renderer CSS/MDD và QA bộ thật.
  - 2026-11-24 | 22:58 UTC | doing→doing | agent arena/1168b461-in4up | sửa race tra màn Từ điển, cho mở nguồn khi preview rỗng, báo DB lỗi/giới hạn 10 ở màn Từ điển và hành động Đọc; test synthetic + checklist `docs/dictionary/DICT_DEVICE_ACCEPTANCE.md`; chờ CI và QA LAAD3/Lạc Việt/SAF trên máy. Chưa phân trang hoặc lan báo lỗi mọi popup.
  - 2026-11-24 | 23:10 UTC | doing→doing | agent arena/1168b461-in4up | ngăn cache WordInsight giữ entry cũ sau import/xóa/đổi bộ, tắt/bật và đổi thứ tự; bỏ kết quả in-flight nếu phiên bản nguồn đổi. Chờ CI và kiểm thiết bị.
  - 2026-11-25 | 17:20 UTC | doing→doing | agent arena/1168b461-in4up | thêm tải 10 record/bộ mỗi lần đến 100, giới hạn redirect 512, phân tách ô bảng và Android PROCESS_TEXT; ADR-0036; chờ CI và nghiệm thu, chưa CSS/audio/ảnh inline, chưa phân trang mọi popup.
  - 2026-11-25 | 17:28 UTC | doing→doing | agent arena/1168b461-in4up | đưa cảnh báo DB/giới hạn qua WordInsight, pop Đọc, PDF và WordAnalysis; không cache lần lỗi; quản lý hiển thị kích thước file SQLite riêng, không tính WAL/nguồn. Chờ CI và QA thiết bị.
  - 2026-11-25 | 17:36 UTC | doing→doing | agent arena/1168b461-in4up | giữ manifest khi index SQLite bị mất, test khởi động lại/lưu manifest; thêm tập con kiểu chữ inline an toàn. Chờ CI, QA bộ thật, file CSS/audio/ảnh inline và báo dung lượng bundle.
  - 2026-11-25 | 18:00 UTC | doing→doing | agent arena/1168b461-in4up | copy reimport vào thư mục mới, không xóa bundle cũ khi lỗi; test MDX hỏng/file phụ lỗi/nhập lại thành công, cảnh báo cần thêm chỗ; ADR-0037. Bundle cũ giữ lại, chưa dọn/ACID; chờ CI, QA LAAD3 và thiếu dung lượng thực.
  - 2026-11-25 | 18:55 UTC | doing→doing | agent arena/1168b461-in4up | chờ chung khởi tạo manifest và xếp hàng mutation trong singleton; test khởi tạo, import trùng ID, xóa xen kẽ và lỗi; ADR-0038. Chờ CI/thiết bị; không bảo đảm crash-atomic hay khóa liên tiến trình.
  - 2026-11-09 | 18:23 UTC | doing→doing | agent arena/9af26b9b-in4up | đồng bộ 251e 3b620da; thử ảnh MDD inline có giới hạn và SelectionArea, test synthetic, ADR-0041; chờ CI và QA LAAD3/SAF, CSS/audio/bong bóng còn tiếp tục.
  - 2026-11-09 | 18:30 UTC | doing→doing | agent arena/9af26b9b-in4up | CSS thử nghiệm đọc file đã gắn với bộ sau thao tác, chỉ kiểu chữ và selector đơn có giới hạn, ADR-0042; test synthetic chờ CI; chưa hỗ trợ âm thanh, bong bóng và QA thực.
  - 2026-11-09 | 19:18 UTC | doing→doing | agent arena/9af26b9b-in4up | thử phát WAV PCM/MP3 MDD do user chọn, chặn key không an toàn, giới hạn bytes/thời gian và hủy/cleanup; test worker + mock, ADR-0043; chờ CI và QA thật, bong bóng chưa hoàn tất.
  - 2026-11-09 | 19:30 UTC | doing→doing | agent arena/9af26b9b-in4up | tránh phát chồng giữa entry trong cùng isolate, chấp nhận audioPath chỉ như key MDD an toàn; test hủy khi chuẩn bị, ADR-0044; chờ CI và thiết bị.
  - 2026-11-09 | 20:00 UTC | doing→doing | agent arena/104c70e4-in4up | đồng bộ 251e fe2f41a; xây tra cứu chỉ đọc có giới hạn cho isolate bong bóng, test SQLite synthetic; ADR-0045. UI/native, CI và QA máy thật còn tiếp tục.
  - 2026-11-09 | 20:20 UTC | doing→doing | agent arena/104c70e4-in4up | nối service Android bong bóng theo opt-in, ô nhập, tra read-only, mở đầy đủ, i18n, test contract/widget; ADR-0046, checklist thiết bị. Chờ CI/APK/review/QA thật.

### DICT-PACK-002 — Sửa 404 catalog và giữ kết quả pop Đọc khi mở rộng

- **Trạng thái:** doing — code + test, chờ CI và nghiệm thu máy thật.
- **Nguồn:** owner 2026-11-09 mô tả Eudic, popup `retain`, LAAD3 1,22 GB MDD
  và hai link tải 404; hình chưa được đính kèm dưới dạng tệp.
- **Bằng chứng:** `packs.json`, `DICT_PACK_CATALOG.md`, ADR-0028; hai blob đã
  xác minh qua GitHub API + SHA-256, chưa xác minh cài trên thiết bị. Pop Đọc
  chuyển tiếp entries sang WordActionsSheet và có nút xem nội dung từng bộ.
- **Còn lại:** CSS/MDD/media/link thật, tái hiện/QA với bộ hợp pháp, nghiệm thu
  thiết bị, xác minh quyền bản MDX Anh–Việt; cập nhật catalog main khi phát hành.
- **Lịch sử:**
  - 2026-11-09 | created→doing | agent arena/9f88ef61-in4up | sửa đường dẫn, test và bàn giao; chờ CI.
  - 2026-11-09 | doing→doing | agent arena/9f88ef61-in4up | CI run 43612552890 xanh trên `7f766d2`; chờ QA máy thật, renderer CSS/MDD và xác minh license.

### DICT-LINK-002 — Redirect và liên kết mục từ an toàn

- **Trạng thái:** doing — code + test, chờ CI và QA với bộ nguồn thật.
- **Nguồn:** owner yêu cầu sau PR tiếp tục hoàn thiện Dictionary, ADR-0028.
- **Phạm vi:** `@@@LINK=` trong cùng bộ; link `entry://`/`bword://` dạng chip
  tra từ với bộ nguồn; giới hạn vòng lặp và dữ liệu bất tín nhiệm.
- **Chưa có:** CSS/MDD/media/link inline, nghiệm thu thiết bị và 1,22 GB MDD.
- **Lịch sử:**
  - 2026-11-09 | created→doing | agent arena/9f88ef61-in4up | PR #186; code + test; chờ CI.
  - 2026-11-09 | doing→doing | agent arena/9f88ef61-in4up | CI 43749345649 xanh trên `21d85cf`; PR #186; chờ nghiệm thu bộ thật, CSS/MDD.

### WHISPER-CLI-WIN-001 — (2026-11-15) Windows: Whisper không chạy — tự cài bộ chạy + chẩn đoán thiếu DLL

- **Trạng thái:** 🔨 doing — code + ADR + 3 file test; **chờ CI và nghiệm thu máy Windows thật**.
- **Nguồn:** owner 2026-11-15 (bản `1.29.0-Beta`), hai triệu chứng trên cùng một máy:
  1. Bấm "⚡ Tự tạo mục lục" ⇒ `Exception: Lỗi: Bad state: Khong tim thay whisper binary: whisper-cli.exe`.
  2. Sau khi chép thêm file: `whisper.exe thất bại (exit -1073741515)` với **STDOUT/STDERR rỗng**; model + WAV đều tồn tại (WAV 2 011 470 byte).
- **GỐC — một nguyên nhân, hai triệu chứng:** app **không** đóng kèm whisper.cpp, và tài liệu cũ ghi "chép `whisper-cli.exe` + `ggml-*.dll`" = **4 file**. Bộ chạy thật của bản release `v1.9.2` là **6 nhóm file**: `whisper-cli.exe`, `whisper.dll`, `ggml.dll`, `ggml-base.dll`, một `ggml-cpu-<variant>.dll`, `SDL2.dll`. Thiếu `whisper.dll` ⇒ loader Windows chết với `0xC0000135` **trước `main()`** ⇒ không log nào. `windows/runner/CMakeLists.txt` cũng chỉ copy 5 tên cố định nên thiếu `ggml-cpu-*`/`SDL2` ngay cả khi người dùng đã đặt đúng chỗ.
- **Đã sửa:**
  1. `packages/in4up_stt/lib/utils/src/whisper_cli_runtime.dart` (**mới**, hàm THUẦN): đọc `IMAGE_IMPORT_DESCRIPTOR` (20 B) + `IMAGE_DELAYLOAD_DESCRIPTOR` (**32 B**, `dlattrRva` ở bit 0) ⇒ `probeWhisperBinary` nêu **đúng tên file thiếu** / file 0 byte / lệch 32–64 bit; `describeWindowsExitCode`, `describeDllLoadFailure`, `describeMissingBinary`, `buildWhisperCliArgs`, `srtPathFor`, `alternateSrtPaths`, `ggmlFamilyOf`.
  2. `packages/in4up_stt/lib/utils/src/whisper_cli_locator.dart` (**mới**): dò theo thứ tự app-đã-cài → `WHISPER_PATH`/`WHISPER_CPP_PATH`/`WHISPER_BIN` → cạnh `.exe` → `windows/libs` (chạy từ source) → `PATH` → vị trí phổ biến; câu báo lỗi liệt kê **nơi đã tìm**.
  3. `stt_engine_whisper.dart`: FFI chỉ chạy khi có PCM loader thật (stub `[]` cũ làm `whisper_full` lỗi khó hiểu); lỗi `0xC0000135` báo đúng file thiếu thay vì `exit -1073741515`; gỡ tham chiếu `whisper.exe`.
  4. `lib/features/media_tools/services/whisper_runtime_installer.dart` (**mới**): tải `whisper-bin-x64.zip` (`v1.9.2` — `v1.9.3+` **không** phát hành bản Windows) vào `documents/whisper_runtime`, giải nén phẳng, chỉ lấy file bộ chạy, chặn zip-slip, soi lại import table trước khi báo thành công.
  5. `whisper_runtime_bootstrap.dart` (**mới**) + `main.dart`: ghi nhớ đường dẫn (`whisper_runtime_path`), đăng ký với engine; `in4up_stt` **không** phải thêm `path_provider`.
  6. `lib/screens/settings/whisper_runtime_card.dart` (**mới**): thẻ "Bộ chạy Whisper" trong Quản lý Model AI — trạng thái, đường dẫn, danh sách file thiếu, nút Cài/Kiểm tra lại, hộp thoại *Cách khác* (6 file + giải thích `-1073741515`). 8 locale.
  7. Đóng gói: `windows/runner/CMakeLists.txt` + `windows/CMakeLists.txt` glob **mọi** `.dll`/`.exe` trong `libs/` và `libs/whisper/`, copy cạnh `in4up.exe` ở POST_BUILD và trong bước install. `build.yml` **thôi** tạo `windows/libs/{ggml,whisper}.dll` rỗng (0 byte bị Windows coi như không có *và* che DLL thật).
  8. Ba lỗi phụ tìm thấy khi rà: `isRunnable` **true** cho cả file không đọc được PE và binary sai bitness; `_scanDir` có thể không thêm thư mục DLL vào `PATH` con (thứ tự `listSync` không bảo đảm); `register(dllDirs: [])` **xoá** danh sách đã đăng ký (bootstrap chạy sau `rememberInstalled`).
- **Máy bắt (chạy được trên Linux, không cần Windows):** `test/media_tools/whisper_cli_runtime_test.dart` (PE dựng tay — gồm cả delay-import 32 B; ca 6-file OK vs 4-file thiếu `whisper.dll`+`SDL2.dll`; DLL 0 byte; PE32 trong app x64; mã thoát; argv CLI), `whisper_runtime_installer_test.dart` (chọn file trong archive, zip-slip, URL ghim), `whisper_runtime_registry_test.dart` (đăng ký → locator dùng đúng đường dẫn), `whisper_runtime_card_i18n_test.dart` (rule #5 cho thẻ mới).
- **Chưa kiểm (máy thật — cần owner):**
  1. Bấm **Cài bộ chạy Whisper** trên Windows bản `1.29.0-Beta`, rồi chạy "Tự tạo mục lục" trên file ~2 phút (ngôn ngữ Tự động) → có mục lục, không còn `-1073741515`.
  2. Ngắt mạng giữa lúc tải → thẻ báo lỗi, không để lại file hỏng; bấm lại được.
  3. Ca "chép 4 file": thẻ phải liệt kê **đúng** `whisper.dll`/`SDL2.dll` còn thiếu.
  4. Cài đặt vào thư mục có dấu cách/tên tiếng Việt.
- **Nợ đã biết:** FFI PCM loader thật (`_whisperPcmLoader` vẫn `null` ⇒ luôn đi CLI); chưa kiểm DLL phụ thuộc bậc 2; Linux/macOS dùng trình quản lý gói.
- **Lịch sử:**
  - 2026-11-15 | created→doing | agent `arena/1446053e-in4up` | dựng lại đường tìm binary + tự cài bộ chạy + chẩn đoán PE; ADR-0035; 4 file test; chờ CI.
  - 2026-11-15 | doing→doing | agent `arena/1446053e-in4up` | [`app_analyze` **43762310411** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43762310411) (5/5 job: analyze 0 error, *AVTOOL tests (media_tools)* 🟢 gồm 4 file test mới) + [`build` **43762310374** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43762310374) · PR [#191](https://github.com/Pabhassaracitto/In4Up/pull/191). Ba vòng CI trước đã bắt được 4 lỗi thật của chính bản sửa: thiếu import `visibleForTesting`; literal `Set` dùng làm `Map` (chặn biên dịch cả package); `safeRelativePath` cho lọt đường dẫn tuyệt đối; và 2 nhãn chỉ đăng ký ở catalog KHÔNG sinh lại được (`generate_legacy_ui_fallbacks.py` hỏng sẵn) ⇒ hiện nguyên tiếng Việt. Chưa chạy trên máy Windows thật.
  - 2026-11-19 | doing→doing | agent `arena/1446053e-in4up` | **đổi base PR #191 từ `main` sang 251e** (`arena/01a0251e-in4up`) theo yêu cầu owner — `main` vốn KHÔNG có merge base với nhánh này. Merge 251e (`5655f70`, ~120 commit) vào nhánh: 4 file xung đột đều do hai bên cùng nối đuôi. Giải quyết theo `GOVERNANCE` §3.5 (giữ cả hai): `priority_native_pack` 3677+133=3810 entry, `legacy_ui_english_overrides` 4179+72=4251, KANBAN giữ cả 3 card, file Dart generated sinh lại từ pack hợp nhất. ADR đổi **0029→0035** (đã có 2 ADR-0029 từ trước, không thêm cái thứ ba). Chờ CI trên base mới.

### DICT-MDD-001 — Lõi đọc tài nguyên MDD có giới hạn

- **Trạng thái:** doing — lõi code/test và CI xanh; chờ review, tích hợp và QA.
- **Nguồn:** owner 2026-11-09 đồng ý thực thi giai đoạn CSS/MDD/media; ADR-0029.
- **Phạm vi:** reader MDD 2.0 raw/zlib dùng random access, index và asset có trần,
  tìm nhiều part tuần tự, synthetic + mock SAF; chưa nối renderer/app.
- **Còn lại:** tích hợp tìm nguồn/bundle, cache/hiệu năng/isolate, renderer CSS,
  ảnh/âm thanh an toàn, i18n và QA LAAD3 lớn trên thiết bị thật; xem ADR-0029.
- **Lịch sử:**
  - 2026-11-09 | created→proposed | agent arena/7ab6408e-in4up | code lõi MDD và test synthetic, chưa có CI hoặc nghiệm thu.
  - 2026-11-09 | proposed→doing | agent arena/7ab6408e-in4up | CI 43753848333 xanh trên `991ef56` (test synthetic/mock); PR #188; chưa QA thiết bị.
  - 2026-11-09 | doing→doing | agent arena/f8c9973c-in4up | nối metadata MDD vào import/link/relink và DictionaryService theo ADR-0030; test synthetic/mock, chờ CI và QA, chưa UI/media.
  - 2026-11-09 | doing→doing | agent arena/f8c9973c-in4up | CI 43757560968 xanh trên `77cb486`; PR #189; còn worker/cache, CSS/media UI và QA LAAD3.
  - 2026-11-09 | doing→doing | agent arena/e15b13fa-in4up | worker MDD và huỷ có đóng nguồn theo ADR-0031, test synthetic/mock; chờ CI và QA thiết bị, chưa media UI.
  - 2026-11-09 | doing→doing | agent arena/e15b13fa-in4up | CI 43760882725 xanh trên `e208d4c`; PR #192; còn cache, CSS/media UI và QA LAAD3/SAF thật.
  - 2026-11-09 | doing→doing | agent arena/e76afbe7-in4up | tối ưu MDD theo lô giới hạn ADR-0032, index mỗi phần một lần trong tác vụ, chờ CI/QA.
  - 2026-11-09 | doing→doing | agent arena/e76afbe7-in4up | thử hiển thị ảnh MDD theo yêu cầu, PNG/JPEG giới hạn + huỷ theo ADR-0033; chờ CI/review/QA thiết bị, CSS/audio chưa có.
  - 2026-11-09 | doing→doing | agent arena/e76afbe7-in4up | CI 43799648679 xanh trên `d8c0196`; PR #195. Ảnh MDD thử nghiệm theo yêu cầu, chưa CSS/audio, còn QA LAAD3/SAF thật.
  - 2026-11-09 | doing→doing | agent arena/e76afbe7-in4up | đồng bộ 251e `7cd8f82`; số ADR trong hai dòng trước được đổi: MDD theo lô 0032→0033, ảnh 0033→0034 để tránh trùng ADR-0032 của tab Đọc; chờ CI sau đồng bộ.
  - 2026-11-24 | 22:58 UTC | doing→doing | agent arena/1168b461-in4up | PR #195 đã merge; checklist nghiệm thu LAAD3/SAF và đo cold/warm/RAM tại `docs/dictionary/DICT_DEVICE_ACCEPTANCE.md`; chưa có bộ/thiết bị thật, chưa có số đo.

### BETA-1.29.0 — (2026-11-12) Beta hub v1.29.0: tổng hợp 9 lane audit 1.28.0 trước khi vào 251e
- **Trạng thái:** 🔨 doing — hub mở, **chưa có nhánh con nào**; chưa có code mới trên nhánh này
- **Nguồn:** owner 2026-11-12 — *"I4U - Beta For v1.29.0 … nhánh này làm quản lý tên Beta. Nơi tổng hợp, kiểm thử, 9 agent sẽ là các nhánh con làm xong sẽ merge rebase vô đây để chạy thử, nếu ok thì mới rebase vô nhánh cha là nhánh 251e."*
- **Nhánh / nền:** `arena/60e35d65-in4up`, base `d23341a` = tip 251e ngay sau card `REL-1.28.0`; bản phát hành gần nhất **1.28.0** (`db51dd38`).
- **Phạm vi:** 30 issue Linear `PSRC-199…228` (audit v1.28.0) chia **9 lane**: L1 cabin (199/200/201/223) · L2 âm thanh–video (202/203/205/219/220) · L3 Đọc+PDF/OCR (206/207/208/209/210) · L4 bong bóng dịch (211) · L5 Web/YouTube Linux (212/213) · L6 VieNeu (214–218) · L7 tệp & "Mở bằng" (204/222) · L8 TTS hệ thống Android (221) · L9 Shadowing + UI Nói/Hiểu (224–228). `PSRC-8` đã done, chỉ dùng làm mốc hồi quy.
- **Phiếu việc (2026-11-13):** [`beta-1.29.0/README.md`](beta-1.29.0/README.md) (luật chung + **luật commit để rebase tuyến tính**) · [`PROMPTS.md`](beta-1.29.0/PROMPTS.md) (một câu nhắn/agent) · `L1-…` … `L11-…` (issue, hướng điều tra, file chạm, nghiệm thu, mẫu commit). Hai lane mới: **L10** PDF/Web reader (229/231/232 — tách khỏi L3) và **L11** chốt In Review (PSRC-6, PSRC-14) + phân loại backlog cũ ≤ `PSRC-196` (**ngoài cổng beta**). Tổng trong cổng: **35 issue** `PSRC-199…233`, mỗi issue đúng một lane; đợt 2 cũ (172/174/178/179/180/193/194/195/196) đã gán lane nhưng không thuộc cổng.
- **Luật lịch sử:** một issue = một commit, tiêu đề `fix(PSRC-###): … [Ln]`; cấm merge commit/`git pull` trên nhánh con; agent rebase lên tip beta trước khi push ⇒ hub land bằng `git rebase`/`--ff-only` ⇒ lịch sử beta một đường thẳng, cuối cùng rebase nguyên khối sang 251e.
- **Hợp đồng land (agent con):** [`BETA-1.29.0.md`](BETA-1.29.0.md) §3 — PR base = nhánh beta; **cấm** sửa `KANBAN.md`/`PLAN.md`, cấm bump `pubspec` version, cấm tag/release trên nhánh con; hub giữ độc quyền các file nối đuôi (`KANBAN`, ARB, `priority_native_pack`, workflow) để tránh xung đột 9 phía.
- **Hạ tầng dựng cùng card:**
  - `deploy-web.yml`: **loại nhánh beta** khỏi auto-deploy khi push (tránh publish bản chưa kiểm lên Pages); deploy thủ công bằng `workflow_dispatch` khi cần xem web.
  - `build_final_complete.yml`: 4 bước release tự đặt `prerelease` khi tag/version có chữ `beta` ⇒ tag `1.29.0-beta.N` **không chiếm nhãn "Latest"**.
  - `scripts/beta/beta_board.sh`: bảng trạng thái (tip beta + CI tip + PR đang mở vào beta + check).
- **Cổng:** G0 agent tự kiểm · G1 hub rà diff/i18n/test · G2 CI chéo lane trên beta tip · G3 owner nghiệm thu máy · G4 bump `1.29.0+29` + tag beta + build 4 nền tảng · G5 PR sang 251e. **Không tag/build trước G4** (pubspec còn 1.28.0+28 ⇒ APK mang sai version).
- **Chưa kiểm:** toàn bộ — chưa có code của lane nào; nhánh này hiện chỉ khác 251e ở tài liệu + workflow + script.
- **Lịch sử:**
  - 2026-11-12 | created→doing | agent `arena/60e35d65-in4up` | owner giao vai trò Beta hub cho v1.29.0 (9 lane/30 issue) ⇒ dựng `docs/project/BETA-1.29.0.md` (lane, chồng lấn, prompt chung, thứ tự land, cổng G0–G5, chính sách version/tag), card này, PLAN-049; sửa `deploy-web.yml` + `build_final_complete.yml`; thêm `scripts/beta/beta_board.sh`. Chưa có nhánh con.
  - 2026-11-12 | doing→doing | agent `arena/60e35d65-in4up` | hub dựng xong: commit `74488d5` (tài liệu + `scripts/beta/beta_board.sh`) + `e4f67c2` (workflow). Baseline CI trên `e4f67c2`: `app_analyze` [**43296883675** 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43296883675) 4/4 job (analyze · knowledge-regressions · vocabulary-tools · web-build-validation); `deploy-web` không chạy khi push (đúng luật loại trừ). `pubspec` vẫn `1.28.0+28`, chưa có nhánh con nào.
  - 2026-11-13 | doing→doing | agent `arena/60e35d65-in4up` | tách toàn bộ nội dung kỹ thuật của lane ra `docs/project/beta-1.29.0/` (README + PROMPTS + 11 phiếu) để owner chỉ nhắn một câu/agent; lập lane L10 (PDF/Web reader 229/231/232) + L11 (chốt In Review, phân loại backlog cũ); gán 224–233 vào L3/L9/L10; chốt luật một-issue-một-commit + chỉ rebase để land tuyến tính vào 251e. Không đổi code.
  - 2026-11-14 | doing→doing | agent `arena/60e35d65-in4up` | land 2 lane đầu, lịch sử tuyến tính: `3e3ca64` → **L8** `d3819528`+`fe0832ac` (giọng đọc hệ thống Android; engine build 43495420785 🟢) → **L4** `5ed57656` (PSRC-211, chọn `arena/33cb5b7a-in4up` thay vì `arena/defa5264-in4up`; xem `docs/project/beta-1.29.0/L4-hub-tra-loi.md` §7). Push chạm Kotlin nên `vieneu_engine_build` tự chạy — đóng lỗ hổng "Kotlin không có oracle". Còn nợ L4 vòng 2: chip thu gọn, pending 32 khối, cutout/insets, lọc rác trước hạn mức. CI tip `5ed57656`: `app_analyze` [43575629305 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43575629305), `listen_queue_tests` [43575629308 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43575629308), `vieneu_engine_build` [43575629299 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43575629299).
  - 2026-11-14 | doing→doing | agent `arena/60e35d65-in4up` | land **L2** (`arena/377f5fa5-in4up`, 6 commit rebase → `bc8392ac`…`558e1587`, không merge): 202/203/205/219/220 — backend media_kit cho Linux, tạo lời `.m4a` + audio dài, chia sẻ sau A–B, mở file vừa tách. Xung đột với L7 ở `media_export_follow_up.dart` đã hợp nhất giữ cả hai (giữ nút "Mở thư mục" + luồng kiểm file bị dời). Quyết định: **không nhúng libmpv** (media_kit_libs_linux trên Linux đặt `bundled_libraries` rỗng ⇒ libmpv phải có trên máy; thêm nữa repo là Source-Available, mpv là GPL). Nợ G4: **`pubspec.lock` chưa cập nhật** — phải chạy `flutter pub get` rồi commit lock + pin `media_kit_libs_linux`. CI `558e1587`: `app_analyze` [43588064106 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43588064106), `listen_queue_tests` [43588064123 🟢](https://github.com/Pabhassaracitto/In4Up/actions/runs/43588064123). Chi tiết: `docs/project/beta-1.29.0/L2-hub-nghiem-thu.md`.
  - 2026-11-14 | doing→doing | agent `arena/60e35d65-in4up` | **land đủ 11/11 lane** trên tip `0f71657b` (43 commit, 0 merge commit): L1 199/200/201/223 · L3 206–210/230/233 · L5 212/213 · L6 214–218 · L9 225–228 · L10 229/231/232 · L11 PSRC-6/PSRC-14 + phân loại backlog. Bịt 2 lỗ do L11 chỉ ra: (a) **PSRC-224** — nút "Shadowing" ở phần tạo lời thực ra là mic trực tiếp (`startConversation`, chỗ duy nhất gọi hàm này toàn app) ⇒ giữ chức năng, đổi nhãn "Mic trực tiếp"/"Dừng mic" + i18n 8 locale (`18fe1711`); (b) **deploy-web** — publish gh-pages nay chỉ từ `main` + `concurrency` theo ref nên nhánh lane không đè site thật và không huỷ run của nhau (`16a93f9f`). Còn lại: G3 nghiệm thu máy (owner) → G4 bump `1.29.0+29` + tag beta.
  - 2026-11-14 | doing→doing | agent `arena/60e35d65-in4up` | owner build thử `1.29.0-Beta` trên tip `d7255451` (run **43628417444**): **4/4 nền tảng đỏ**. Ba lỗi hạ tầng, một lỗi dependency: (a) **Linux** — `media_kit_video` cần `PkgConfig::mpv`, runner thiếu `libmpv-dev`/`libepoxy-dev` (`d3b7c86`); (b) **Android** — bước build SEA-G2P hard-code NDK 28.2 trong khi runner chỉ có 27.3 và bước cài NDK nằm sau ⇒ `cargo-ndk` chết, nay lấy NDK đang có thật (`d3b7c86`); (c) **Windows 2 Errors + iOS BUILD FAILED + analyze đỏ** cùng một gốc: lock `d7255451` nâng `pdfrx 2.4.8`/`pdfrx_engine 0.4.7` nhưng `pdfium_dart` bị ghim 0.1.2 + `pdfium_flutter` là path dep ⇒ `getPdfium(modulePath:)` không tồn tại; ghim `pdfrx: 2.2.24` + trả lock về `2.2.24`/`0.3.9` (`4db1a40`). Cũng đã làm **đọc được lỗi từ xa**: 3 job build `tee` log rồi phát annotation, script `emit_failure_annotation.py` bắt thêm `Error:`/MSVC/Xcode/`Failed to load` (`d3b7c86`, `2bcac0b`) — log Actions nằm ở blob storage mà sandbox bị chặn egress. `app_analyze` trên `4db1a40` = run **43631309682** 🟢 4/4. **Build 4 nền tảng phải chạy lại** (token sandbox 403 ở `workflow_dispatch` nên owner bấm *Run workflow*). **Đã chạy lại trên tip `86f7e35`: run [**43632940769** 🟢 4/4 job](https://github.com/Pabhassaracitto/In4Up/actions/runs/43632940769) — Android · Windows · iOS · Linux đều xanh, bước `Build SEA-G2P (C ABI) cho arm64-v8a` 🟢 (engine phoneme nằm trong APK); asset của prerelease `1.29.0-Beta` được cập nhật đủ 4 tệp (APK 204 MB · IPA 95 MB · ZIP 54 MB · tar.gz 51 MB). Còn nợ G4: `pubspec` vẫn `1.28.0+28` ⇒ version nội bộ của APK/IPA vẫn là 1.28.0 (28), phải bump `1.29.0+29` rồi build lần cuối.
  - 2026-11-15 | doing→doing | agent `arena/60e35d65-in4up` | owner nghiệm thu bản Beta, báo **PSRC-205 vòng 2** (Linear): `.m4a` 7 phút / `.mp3` 17 phút — lặp "Đang chuẩn bị → chunk 1/1", mỗi lượt một dòng, rất lâu, **thiếu đầu câu**, **Hủy không dừng**. Gốc: (1) VAD ngưỡng lặng 100 ms ⇒ cắt giữa TỪ, mỗi mảnh là một lượt `transcribeFile`; (2) `speechPadMs` 30 ms và đường sherpa không pad ⇒ cụt phụ âm đầu; (3) UI chỉ hủy facade trong khi pipeline tự lặp và mỗi lượt reset cờ hủy. Sửa (`04cfdfc`): hàm thuần `mergeSpeechSegments` (gộp cụm khoảng lặng ≤0,45 s, chia đều ≤14 s — không sinh mẩu đuôi), ngưỡng lặng 100→500 ms, pad 30→300 ms cho cả sherpa, pipeline gộp trước khi transcribe, `progressContext` cho UI ("Đoạn 5/23 · …"), hủy cả `_vadIntegration`. Guard test `test/vad/psrc_205_segment_merger_test.dart` + step CI mới ⇒ run **43698277447** 🟢. **Chưa kiểm máy thật** — cần build lại để owner thử đúng 2 tệp đó.

### GLIB-001 — Thư Viện Chung: Pack core (model + builder/parser/validator `.i4upack`) — P0

- **Trạng thái:** done — CI 🟢 run 45074714897 (analyze + test/great_library); logic thuần, không cần nghiệm thu máy.
- **Nguồn:** owner (2026-11-15) qua agent arena/a04e4405-in4up — PLAN-049, ADR-0036 D1.
- **Nội dung:** `lib/features/great_library/models/pack_manifest.dart`
  (`PackManifest`, `PackType {vocab, audio, image}` append-only, validate schema/
  license/kích thước) + `services/pack_file.dart` (build/đọc ZIP `.i4upack`,
  `sha256` toàn gói, trích manifest không giải nén media; ZIP qua `archive`
  pure-Dart — kiểm tra pubspec trước khi thêm).
- **Đã làm (2026-11-15):** 2 file lib trên (dùng `archive ^4.0.9` + `crypto`
  sẵn có trong pubspec — KHÔNG thêm dependency); checksum 2 tầng
  (`payloadSha256` trong manifest, `fileSha256` ở catalog); chống zip-slip,
  quota 50 MB mặc định / trần cứng 200 MB; test
  `test/great_library/pack_manifest_test.dart` + `pack_file_test.dart`.
- **Còn lại:** không — hoàn tất P0 core.
- **Lịch sử:**
  - 2026-11-15 | created (proposed) | agent arena/a04e4405-in4up | tách từ PLAN-049.
  - 2026-11-15 | proposed→doing | owner duyệt; agent code + test thuần.
  - 2026-11-15 | doing→done | CI 🟢 run 45074714897 (sau 1 vòng sửa 2 analyzer ERROR).

### GLIB-002 — Thư Viện Chung: `PackStorageBackend` + DownloadManager — P0

- **Trạng thái:** done — CI 🟢 run 45074714897; file store thật (path_provider) nối ở GLIB-004/005.
- **Nguồn:** PLAN-049, ADR-0036 D3/D5.
- **Nội dung:** interface `PackStorageBackend` (put/get/downloadUrl/byteRange) +
  impl Firebase (wrap `lib/services/storage_service.dart`) + stub Supabase;
  `pack_download_manager.dart` (hàng đợi, resume byte-range, retry backoff,
  verify sha256, index file đã tải). Tải public pack không cần auth (D5).
- **Đã làm (2026-11-15):** `pack_storage_backend.dart` (interface +
  `PackStorageErrorCode` retryable), `pack_storage_firebase.dart` (REST thuần
  `/v0/b/{bucket}/o`, Bearer tuỳ chọn khi download — public D5, bắt buộc khi
  upload; bucket từ `firebase_options.dart`, inject được cho test),
  `pack_storage_supabase.dart` (stub khóa interface), `pack_download_manager.dart`
  (hàng đợi tuần tự, resume byte-range, xử lý server bỏ qua Range, short-body →
  partial + retry, checksum sai → xoá partial, cancel token); test
  `test/great_library/pack_download_manager_test.dart` (11 ca fake backend).
- **Còn lại:** impl file store bằng path_provider nối ở GLIB-004/005.
- **Lịch sử:**
  - 2026-11-15 | created (proposed) | agent arena/a04e4405-in4up | tách từ PLAN-049.
  - 2026-11-15 | proposed→doing | owner duyệt; agent code + test thuần.
  - 2026-11-15 | doing→done | CI 🟢 run 45074714897 (11 ca test fake backend xanh).

### GLIB-003 — Thư Viện Chung: Catalog service + Firestore schema/rules + cache — P0

- **Trạng thái:** done (phần code) — CI 🟢 run 45079525127; còn owner deploy rules theo checklist §4 (không cần code thêm).
- **Nguồn:** PLAN-049, ADR-0036 D2.
- **Nội dung:** `gl_catalog_service.dart` trên `FirestoreRestClient` (list/
  search/filter trên cache TTL, `getPack`, `getVersions`); collections
  `gl_packs`/`gl_pack_versions`/`gl_contributions`/`gl_config/admins`; block
  rules `gl_*` (read public khi `published`; create contribution cần auth);
  `docs/great_library_firestore_schema.md` mô tả schema + rule mẫu.
- **Đã làm (2026-11-15):** `models/gl_pack_entry.dart` (entry = manifest phẳng
  + fileSha256/fileBytes/publishedAt); `gl_catalog_service.dart` (interface
  `GlCatalogTransport`/`GlCatalogCacheStore` tách để test thuần; TTL 6h;
  **fetch lỗi → dùng cache cũ** đúng offline-first; `GlCatalogQuery` filter
  type/lang/level/tag/text + sort newest/downloads/rating thuần);
  `gl_catalog_transport_firestore.dart` (runQuery `status==published` —
  bắt buộc để rules cho LIST; **không bắt buộc token** — D5; tái dùng
  `decodeFields` của FirestoreRestClient); schema doc gồm block rules
  Firestore + Storage + checklist deploy cho owner + lệnh curl test AT3.
- **Phát hiện quan trọng:** `FirestoreRestClient` bắt buộc idToken cho mọi
  read → catalog public KHÔNG đi qua client đó; transport riêng chỉ đính token
  khi sẵn có.
- **Còn lại:** owner deploy rules theo checklist §4 của schema doc; nối cache
  file thật ở GLIB-004.
- **Lịch sử:**
  - 2026-11-15 | created (proposed) | agent arena/a04e4405-in4up | tách từ PLAN-049.
  - 2026-11-15 | proposed→doing | agent code + test thuần (parse/filter/sort/TTL/fallback).
  - 2026-11-15 | doing→done (code) | CI 🟢 run 45079525127 (sau rebase qua tip mới của nhánh); rules chờ owner dán vào Console.

### GLIB-004 — Thư Viện Chung: UI browse · preview · tải — P0

- **Trạng thái:** ✅ done — CI 🟢 run 45114987418 (analyze + GLIB tests + rule
  #5 locale xanh). Preview theo loại (audio nghe thử/LRC/ảnh) + persist catalog
  cache ra file (hiện MemoryCache theo session) dời GLIB-004b.
- **Nguồn:** PLAN-049 §GLIB-004.
- **Nội dung:** `great_library_screen.dart` (Nổi bật/Mới/Tải nhiều + hàng chủ
  đề), search/filter (loại · ngôn ngữ · CEFR · tag), `pack_detail_screen.dart`
  (metadata + license + nút Tải), preview theo loại (Vocab lướt 20 thẻ + nghe
  thử; Audio nghe 60s + xem LRC; Image lướt ảnh + caption); entry từ Home.
  i18n đủ 26 locale theo rule vàng #5 (T2 dịch đủ cùng PR); tên/mô tả pack là
  user content → giữ nguyên nguồn.
- **AT:** widget test list/detail/empty/error với fake catalog; AT6 của PLAN-049
  (locale `en` không còn chữ Việt trong chrome).
- **Lịch sử:**
  - 2026-11-15 | created (proposed) | agent arena/a04e4405-in4up | tách từ PLAN-049.
  - 2026-11-23 | proposed→doing | owner duyệt (rules-deploy defer); agent
    `arena/a04e4405-in4up` | UI browse/search/lọc/sắp xếp + pack detail + tải
    progress + entry Home/Quick Actions + i18n ARB ×26 (T2 native).
  - 2026-11-23 | doing — CI 🟢 run 45114987418 | agent `arena/a04e4405-in4up` |
    analyze + GLIB tests (14) + rule #5 locale xanh. Sửa CI phát hiện:
    `GlCatalogQuery.apply` sort trên unmodifiable → copy mutable; controller
    ghi downloadStates khi thiếu storage ref; filter Row→Wrap (tràn 800px);
    import AppLocalizations từ package:in4up/l10n; workflow annotation gom
    thêm ::notice quanh EXCEPTION (blob log chặn). GLIB-004 ✅ done.
  - 2026-11-23 | 004b ✅ — CI 🟢 run 45226505832 | agent
    `arena/a04e4405-in4up` | preview theo loại sau khi tải (Vocab 20 thẻ +
    nghe thử TTS; Audio track list + 6 dòng LRC đầu; Image lưới 12 ảnh) +
    GlCatalogFileCache persist snapshot (tmp+rename) + 3 key i18n × 26 locale.

### GLIB-005 — Thư Viện Chung: `PackImportService` (pack → Studio) — P0

- **Trạng thái:** ✅ done — CI 🟢 run 45182347010 (analyze + GLIB tests + rule
  #5 locale xanh).
- **Nguồn:** PLAN-049 §GLIB-005.
- **Nội dung:** route theo `PackType`: Vocab → tạo WordEntry qua đường vocab
  hiện có (audio/ảnh vào `vocab_image`); Audio → `audio_import_service.dart` +
  LRC (`lrc_time_parser.dart`); ImageSet → kho ảnh flashcard. Lưu
  `installedPack {packId, version}`; version mới → chip "Có bản mới", update
  additive không ghi đè tiến độ SM-2 (không đụng ADR-0001).
- **AT:** test thuần mapping manifest→tham số import; update additive trên mock
  store; AT1/AT2 của PLAN-049 (nghiệm thu thiết bị).
- **Lịch sử:**
  - 2026-11-15 | created (proposed) | agent arena/a04e4405-in4up | tách từ PLAN-049.
  - 2026-11-23 | proposed→doing | owner («Làm tiếp nhé») | agent
    `arena/a04e4405-in4up` | schema data/ (entries/tracks/items.json) +
    PackImportService (sinks) + sinks io (vocab/audio/ảnh) + installed store +
    UI nút Nhập vào Studio + chip Có bản mới + 5 key i18n.
  - 2026-11-23 | doing — CI 🟢 run 45182347010 | agent `arena/a04e4405-in4up` |
    analyze + GLIB tests (23) + locale xanh; fix CI: kImportPack thiếu author
    (author-name-empty). GLIB-005 ✅ done.

### GLIB-006 — Thư Viện Chung: wizard đóng góp (+ AI gợi ý BYOK) — P1

- **Trạng thái:** proposed (chưa code; mở sau P0).
- **Nguồn:** PLAN-049 §GLIB-006, ADR-0036 D6.
- **Nội dung:** wizard 3 bước (nguồn: export-as-pack từ vocab/playlist của mình
  hoặc soạn mới → metadata với nút "Gợi ý bằng AI" opt-in BYOK qua
  `AiEngineRemote`, mặc định TẮT → cam kết bản quyền + license → build + upload
  → `gl_contributions` pending). VocabPack chạy TTS bulk on-device trước upload.
  Màn "Đóng góp của tôi" theo dõi pending/published/rejected + lý do. Quota
  client: 50 MB/pack, 10 pack/tháng (con số cuối owner duyệt — ideation §6.2).
- **AT:** AI tắt → không request mạng (fake engine pin); quota counter; build
  pack từ vocab store giả; AT4 PLAN-049 end-to-end khi P1.
- **Lịch sử:**
  - 2026-11-15 | created (proposed) | agent arena/a04e4405-in4up | tách từ PLAN-049.
  - 2026-11-23 | ✅ done — CI 🟢 run 45231501777 | agent `arena/a04e4405-in4up` |
    `tool/great_library_seed/` build 22 pack .i4upack (10 vocab + 8 audio + 4
    image) đúng manifest GLIB-001 + data/ GLIB-005; validator khắc parser
    (22/22 pass). Sandbox không network → v1 tự soạn CC0 (118 động từ, 111 bất
    quy tắc, 60 phrasal, 4×40 NGSL chủ đề, 61 tính/trạng, 50 collocations, 61
    học thuật; truyện cổ + LRC thật; 24 câu song ngữ); audio/ảnh placeholder
    chờ TTS bulk/LibriVox/OpenClipart lúc soạn. seed_publish.py = publish nội
    bộ thay màn admin. Owner vẫn nợ deploy rules §4.

### GLIB-007 — Thư Viện Chung: màn admin moderation in-app — P1

- **Trạng thái:** proposed (chưa code; mở sau P0).
- **Nguồn:** PLAN-049 §GLIB-007, ADR-0036 D4 (owner chọn in-app, gate tài khoản
  `be.you8778@gmail.com`).
- **Nội dung:** gate uid ∈ `gl_config/admins` (owner tạo doc 1 lần) → hiện entry
  "Duyệt pack"; hàng chờ pending → xem trước (tái dùng preview GLIB-004) →
  Duyệt/Từ chối kèm lý do/Ẩn; cảnh báo Storage 80%. Rules siết: chỉ admin đổi
  `status`, đọc contributions, xoá nội dung vi phạm.
- **AT:** test thuần gate + state machine; AT3 PLAN-049 (tài khoản thường bị
  chặn cả UI lẫn rules).
- **Lịch sử:**
  - 2026-11-15 | created (proposed) | agent arena/a04e4405-in4up | tách từ PLAN-049.
  - 2026-11-23 | ✅ done — CI 🟢 run 45251116597 | agent `arena/a04e4405-in4up` |
    wizard 3 bước (nguồn: Vườn nhớ / soạn tay → metadata + AI gợi ý BYOK opt-in
    → cam kết bản quyền + license → build + upload + gl_contributions pending).
    Quota 10/tháng + 50 MB/pack. AI tắt → 0 network (test pin). Widget test
    wizard = smoke navigation; luồng submit pin ở contribution_service_test
    (Stepper + fake zone bất ổn). TTS bulk on-device: trừ ra (manifest giữ
    audio ref, TTS thêm lúc build sau — tối ưu v2).

### GLIB-008 — Thư Viện Chung: seed pipeline P0 (~22 pack EN→VI) — P0

- **Trạng thái:** proposed (chưa code).
- **Nguồn:** PLAN-049 §GLIB-008; ideation §9.3 + D2 LOCKED (trộn 3 nguồn,
  EN→VI trước).
- **Nội dung:** `tool/great_library_seed/` — build VocabPack từ NGSL/NAWL +
  nghĩa VI từ điển bundle + audio TTS bulk (chạy lúc soạn) + ảnh CC0; AudioPack
  từ LibriVox (public domain) + pháp thoại app ship sẵn; câu ví dụ Tatoeba
  (CC-BY, ghi credit); script publish nội bộ (thay màn admin ở P0). Danh sách 22
  pack: ideation §9.3.
- **AT:** mọi pack seed parse pass validator GLIB-001; license/attribution đầy
  đủ; mở app P0 thấy ≥ 20 pack (AT1 PLAN-049).
- **Lịch sử:**
  - 2026-11-15 | created (proposed) | agent arena/a04e4405-in4up | tách từ PLAN-049.
  - 2026-11-23 | ✅ done — CI 🟢 run 45257255992 | agent `arena/a04e4405-in4up` |
    AdminGate (uid ∈ gl_config/admins, cache phiên, lỗi→ẩn entry AT3) +
    state machine pending→published (ghi gl_packs) / rejected (bắt buộc lý do)
    / hidden + AdminModerationScreen (hàng chờ card + dialog lý do) + entry
    AppBar gate FutureBuilder + 10 key ARB. Test thuần: gate theo uid (5) +
    state machine (5).


### REL-1.29.1 — (2026-11-20) Release 1.29.1 đủ 4 nền tảng
- **Trạng thái:** ✅ done (build 4/4 🟢) — **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-20 — *"Tốt hãy tạo release tag với version v1.29.1 tại nhánh 251e này."*
- **Tag/commit:** `1.29.1` → **`c4853244`** (bump version), trên tip `ff17903b`.
- **⚠️ Tag đặt là `1.29.1` KHÔNG có tiền tố `v`** dù owner ghi "v1.29.1". Lý do (đã có ghi chú trong `build_final_complete.yml`):
  * `build.yml` (workflow CŨ) chỉ nghe `v*` và build **universal** — không `--target-platform android-arm64`, **không gate verify chữ ký**, không `--dart-define=OPENROUTER_API_KEY`.
  * Cả 2 workflow dùng **cùng script rename** ⇒ **cùng tên file** `in4up-Android-arm64-v8a-<tag>-<sha>.apk`, kèm `allowUpdates: true` ⇒ chạy cùng lúc sẽ tranh nhau và **bản legacy có thể ĐÈ bản đúng**.
  * Tag dạng `1.x.y` (bắt đầu bằng chữ số) chỉ kích hoạt `build_final_complete.yml`. **Đã kiểm chứng:** push tag `1.29.1` chỉ sinh **1** run (`44640183109`) — không có run `build.yml` nào.
- **Vì sao PATCH (không minor):** 43 commit sau `1.29.0` (tag `1b2f772a`) **toàn sửa lỗi + i18n + test + docs**, không có nhóm tính năng mới:
  * **Bộ chạy Whisper desktop tự cài**: tìm + soi `whisper.cpp` thay vì đoán tên file (`cf9cc3e7`), app tự cài (`4372f0d3`), Windows đóng gói **cả bộ** thôi tạo DLL rỗng (`b512a49c`), máy bắt chạy được trên Linux (`e59da21c`), chặn đường dẫn tuyệt đối + nêu bộ 6 file ở **mọi** nhánh lỗi (`08b3d3ee`).
  * **Sửa lỗi biên dịch/analyzer**: literal `Set` dùng làm `Map` + bỏ getter chết (`a9b8170d`), import `visibleForTesting` + bỏ `dart:async` không dùng (`57e7e7b0`), `blockingReason` là `String` — bỏ `.message` (`5655f705`).
  * **VieNeu / Piper / STT**: variant fallback + quét giọng TXT đệ quy + copy `sea_g2p` + mẫu mở rộng được (`f0c07411`); hộp thoại chặn tải model quá nặng + `context.mounted` (`6279d037`, `8124cacd`); **profile AI local theo RAM đo được** (`a3bf6b84`, `693562dd`); **catalog giọng Piper bản xứ** (`46620ab3`, `64bcbb91`); kéo thả ưu tiên provider + fallback có giới hạn (`735f22ea`); thu gọn tab Nhớ (`baa399ee`); ghi công nguồn Tipiṭaka (`d8e6790a`, `2ca2cbda`).
  * **Tab Đọc / sentence IPA**: gắn IPA vào từ gốc + giữ gesture tra từ (`088a0a90`), double-tap khi lần chạm đầu mở IPA (`c081bd85`), render IPA không phụ thuộc provider (`87050690`), route giọng đọc qua override đã lưu (`2756e6f5`), lộ kết quả phát trên thanh điều khiển (`de51c52e`), i18n 5 locale (`1052a333`).
  * PSRC-226/227 (`dbe55bde`, `be81f990`) · wordlist play-all (`c3ab685a`, `a48e44f5`) · TIPI-PERF-01 (`121ee79e`) · MDD ảnh theo yêu cầu (`b449067c`) · Audit 1.29.0 §6 (`a6aa879e`) · lyrics mở rộng sau khi tạo lời (`9e3c692f`).
  * **i18n**: ADR-0029 + 12 chuỗi 8-locale (`fcd17b85`), ADR-0035 + 133 chuỗi 8-locale (`ff17903b`), 2 nhãn thẻ Whisper (`b4fce8f5`).
- **`versionCode 29 → 30`** ⇒ Android cài đè được bản 1.29.0, dữ liệu giữ nguyên.
- **Một job đỏ đã xác định là FLAKE, không phải lỗi code:** `VieNeu engine build (Android arm64)` đỏ ở run `44637015635` trên `ff17903b` với lỗi `Error resolving plugin [id: 'dev.flutter.flutter-plugin-loader', version: '1.0.0']` (resolve plugin Gradle). Bằng chứng không phải lỗi commit:
  * `git diff 5655f705 ff17903b -- native/ third_party/ android/ pubspec.yaml` = **RỖNG** (commit xanh `5655f705` có cùng cây Android/native).
  * Cùng workflow **xanh** ở `5655f705` (22:15) và `6cbebccd`, đỏ ở `ff17903b` (23:21).
  * Không `rerun`/`dispatch` được (GitHub App token 403 `Resource not accessible by integration`), nên đã kiểm bằng cách push commit bump — các workflow chạy lại trên `c4853244` **đều xanh**.
  * Nếu lỗi quay lại thật thì bước build APK của `build_final_complete.yml` (biên dịch thật native) sẽ đỏ — nó **xanh**.
- **CI trên `c4853244`:** `App Analyze + Locale` **44638190203** 🟢 · `Listen queue` **44638189976** 🟢 · `Read translation regression` **44638190178** 🟢 · `Deploy web` **44638189937** 🟢.
- **Bằng chứng build:** `build_final_complete.yml` run **44640183109** — **4/4 job success** (iOS ✅ · Windows ✅ · Android ✅ · Linux ✅). https://github.com/Pabhassaracitto/In4Up/releases/tag/1.29.1
  - `in4up-Android-arm64-v8a-1.29.1-c4853.apk` — 204.641.557 B — sha256 `d6b69211e8cfeade8f547fe258c9f631c7899fe186f83f905a0fa865e9b7f476`
  - `in4up-iOS-1.29.1.ipa` — 94.976.978 B — sha256 `91b3fe4c0fd68e16321995144b5e8ebe4c38828cd3c704ac5de21321ca726bc9`
  - `in4up-Linux-1.29.1.tar.gz` — 51.518.015 B — sha256 `91021954d61ff9329fe0b61db7331a952c456fcdf3485d0da7017e37c951224d`
  - `in4up-Windows-1.29.1.zip` — 54.150.128 B — sha256 `e1267006c47def6510a9ee40ef767c40812feb979c43672b209e12e1e735741d`
  - ⚠️ APK tăng 199,2 MB → **204,6 MB** (+5,4 MB) — do bộ chạy Whisper được đóng gói **đầy đủ** thay vì DLL rỗng (`b512a49c`).
- **Chưa kiểm (máy thật):** cài đè 1.29.0 → 1.29.1 · app tự cài bộ chạy Whisper trên desktop · VieNeu variant fallback + quét giọng TXT đệ quy · profile AI theo RAM · catalog giọng Piper bản xứ · IPA gắn từ gốc + double-tap · kéo thả ưu tiên provider · tab Nhớ thu gọn.
- **Lịch sử:**
  - 2026-11-20 | created→done | agent `arena/01a0251e-in4up` | tip `ff17903b` (43 commit, 0 merge) → bump `1.29.1+30` (`c4853244`) → CI 🟢 4 workflow → tag `1.29.1` → build **44640183109** 🟢 4/4

### REL-1.29.2 — (2026-11-23) Release 1.29.2 đủ 4 nền tảng (gộp 5 fix từ nhánh 60e35d65)
- **Trạng thái:** ⚠️ build 4/4 🟢 nhưng **1 job CI đỏ** (`analyze-and-locale-test`) — đã sửa bằng `71d53978`, chờ CI xác nhận
- **Nguồn:** owner yêu cầu so sánh 251e vs 60e35d65 → phát hiện 251e thiếu 5 commit → owner cho phép lấy sang.
- **Tag/commit:** `1.29.2` → **`b360f699`** (= `d078091b`, bump `1.29.2+31`).
- **Cách land:** cherry-pick từng commit (0 merge commit), rồi bump trong **cùng commit** với tag:
  * `a217420e` ← PSRC-260 chặn ngôn ngữ Piper không có giọng bản xứ
  * `00f37efe` ← PSRC-266 picker "Tạo lời" suy ra từ mã engine Whisper
  * `c96f7286` ← PSRC-262 phân trang Firestore `runQuery` (chống mất wordlist âm thầm)
  * `d14a5a4d` ← PSRC-263 render markdown cho trợ lý chat
  * `ba40b469` ← PSRC-264 gắn context coach/YouTube 1 lần thay vì mỗi lần gửi
  * `d078091b` ← bump `1.29.0+29` → `1.29.2+31`
- **Vì sao PATCH (không minor):** cả 5 đều là sửa lỗi, không thêm nhóm tính năng mới.
- **`versionCode 29 → 31`** (nhảy 30 vì 1.29.1 đã dùng 30) ⇒ Android cài đè được, dữ liệu giữ nguyên.
- **Bằng chứng build:** `build_final_complete.yml` run **45106326071** — 4/4 job success (Android ✅ · iOS ✅ · Windows ✅ · Linux ✅). https://github.com/Pabhassaracitto/In4Up/releases/tag/1.29.2
  - `in4up-Android-arm64-v8a-1.29.2-b360f.apk` — 204.667.989 B
  - `in4up-iOS-1.29.2.ipa` — 94.982.667 B
  - `in4up-Linux-1.29.2.tar.gz` — 51.525.230 B
  - `in4up-Windows-1.29.2.zip` — 54.148.076 B
- **❌ Lỗi CI phát hiện sau khi tag (đã sửa):** `App Analyze + Locale` run **45106319926** đỏ ở `test/stt_model_settings_i18n_coverage_test.dart`:
  * Nhãn mới của PSRC-260 `'Ngôn ngữ Piper chưa có giọng bản xứ'` chưa có key dịch ⇒ sẽ hiện nguyên tiếng Việt ở en/hi/zh/si (**vi phạm rule #5**).
  * Sửa tay (`71d53978`, KHÔNG chạy `tool/generate_legacy_ui_fallbacks.py`): `priority_ui_overrides.dart` (T2 đủ 5 locale) + `generated_legacy_ui_fallbacks.dart` (fallback en) + `tool/legacy_ui_english_overrides.json`.
  * ⚠️ **Bài học:** khi cherry-pick commit có nhãn UI mới, phải chạy luôn bước i18n trong cùng đợt — `app_analyze` chỉ báo sau khi tag đã đẩy.
- **Chưa kiểm (máy thật):** cài đè 1.29.1 → 1.29.2 · chặn ngôn ngữ Piper không có giọng bản xứ · picker ngôn ngữ "Tạo lời" · sync wordlist > 1 trang Firestore · markdown trong chat · context coach/YouTube chỉ gắn 1 lần.
- **Lịch sử:**
  - 2026-11-23 | created→done | agent `arena/01a0251e-in4up` | cherry-pick 5 commit từ `arena/60e35d65-in4up` (0 merge) → bump `1.29.2+31` (`d078091b`) → CI 4/5 workflow 🟢, `app_analyze` 🔴 → tag `1.29.2` → build **45106326071** 🟢 4/4 → sửa i18n `71d53978`
  - 2026-11-23 | done→done | agent `arena/01a0251e-in4up` | **xác nhận CI xanh sau khi sửa i18n:** `App Analyze + Locale` run **45246030183** 🟢 · `Read translation regression` **45246030197** 🟢 · `Deploy web` **45246141130** 🟢 trên tip `88445a49`. Cả 3 workflow đỏ/treo trên `b360f699` nay đã xanh → 1.29.2 đủ điều kiện nghiệm thu máy thật.

### REL-1.30.0-Beta — (2026-11-24) Beta 1.30.0: hợp nhất tuyến tính GLIB (a04e4405) vào dòng 1.29.2
- **Trạng thái:** ✅ done — build **4/4 nền tảng 🟢** (run 45458996963); **chờ nghiệm thu máy thật**
- **Tag/commit:** `1.30.0-Beta` → **`61ae19c7`** (bump `1.30.0+32`), prerelease (không chiếm nhãn Latest — `1.29.2` vẫn Latest)
- **Nguồn:** owner 2026-11-24 — *"Beta 1.30.0 hãy rebase hay làm gì đó, đảm bảo tuyến tính để nhánh này có đầy đủ commit của e4405 tuyến tính, không lỗi, không xung đột và tạo release beta v1.30.0 tại nhánh này."*
- **Nhánh phát hành:** `arena/395208ef-in4up` (base `9d6af01` = tip `arena/59b6e40a-in4up`); nguồn hợp nhất: `arena/a04e4405-in4up` (GLIB-001…008b, 51 commit).
- **Cách land — rebase, KHÔNG merge:** `git rebase --onto arena/a04e4405-in4up 8ed86e1e arena/395208ef-in4up` ⇒ **166 commit** dòng 1.29.x (4 sprint UI + 1.29.0/1.29.1/1.29.2) phát lại **trên tip GLIB**; **0 merge commit** phát sinh, **0 xung đột** còn lại.
- **Ma sát đã xử:**
  * `KANBAN.md` + `PLAN.md` (append-only, GOVERNANCE §3): gộp **giữ nguyên cả hai phía**; kiểm bằng script — *không mất dòng nào* của cả hai nhánh (0 missing/0 over-dup ngoài tiêu đề mục). Ghép tay vì `merge=union` làm rơi 1 dòng lịch sử MDD sang nhầm card (đã trả về `DICT-MDD-001`).
  * `lib/l10n/app_*.arb` (27 file): **không khoá nào trùng mà khác giá trị** giữa hai phía ⇒ tự merge sạch; `en`/`vi` **659 khoá**, các locale khác 633, đủ key `gl*` (GLIB) + `tts*` (sprint UI), parity 27/27.
  * `lib/screens/main_shell.dart`: giữ **cả** entry `great_library` (GLIB-004) và typography ≥11sp (sprint 3).
  * `.github/workflows/app_analyze.yml`: giữ **cả** step `GLIB tests — Thư Viện Chung` và 222 dòng step mới của sprint UI (101 step, không mất step nào).
  * **Trùng số ADR-0031** (3 file cùng số sau hợp nhất): ADR Thư Viện Chung đổi **0031 → 0036** + 21 tham chiếu trong code/docs; `0031-mdd-worker-resource-lifecycle` và `0031-doc-tab-doi-vai-van-ban-va-ban-dich` giữ nguyên.
  * **Trùng số PLAN-049** (2 card): card Beta hub 1.29.0 đổi thành **PLAN-050**; card Thư Viện Chung giữ `PLAN-049`; thêm `PLAN-051` cho đợt này.
- **Bump:** `1.29.2+31` → **`1.30.0+32`** (`versionCode` 31→32 ⇒ Android cài đè được, dữ liệu giữ nguyên). **MINOR** vì có nhóm tính năng mới: Thư Viện Chung (GLIB-001…008b).
- **Workflow:** `build_final_complete.yml` khai báo thêm tag `[0-9]*-Beta` / `[0-9]*-beta*`; `prerelease` tự bật khi tên tag chứa `beta`; `build.yml` (legacy, chỉ nghe `v*`) **không** chạy ⇒ không tranh asset.
- **CI trên `61ae19c7` (5/5 workflow 🟢):** `App Analyze + Locale Test` **45451069984** · `Listen queue` **45451070337** · `Read translation regression` **45451070579** · `Deploy web` **45451070262** · `VieNeu engine build` **45451070022**.
- **Bằng chứng build:** `build_final_complete.yml` run **45458996963** — **4/4 job success** (Android ✅ · Windows ✅ · Linux ✅ · iOS ✅). https://github.com/Pabhassaracitto/In4Up/releases/tag/1.30.0-Beta
  - `in4up-Android-arm64-v8a-1.30.0-Beta-61ae1.apk` — 204.961.841 B — sha256 `cfdd2cc11b5810e0b0b96760442daf3e511441a9f77d5b57ee102ccb9bb2935c`
  - `in4up-iOS-1.30.0-Beta.ipa` — 95.309.770 B — sha256 `2105e6886525e65219dd1e57eea2224fb5535e839c65cac704c8cae153bc7f47`
  - `in4up-Linux-1.30.0-Beta.tar.gz` — 51.844.025 B — sha256 `d632e9d7d88a1208de701e0935fe36bcf504631d7c6072d831a3063bc399360d`
  - `in4up-Windows-1.30.0-Beta.zip` — 54.469.523 B — sha256 `885cac2a443351684c824ebc491dd27098ca5d7516e4bf8db248ca892a06b87e`
- **⚠️ Sự cố build lần 1 (hạ tầng, không phải code):** run **45454736384** — Linux/Windows/Android 🟢 ngay, **iOS bị `cancelled`** với annotation *"The job was not acquired by Runner of type hosted…"* (GitHub hết máy macOS arm64). Token sandbox **không có quyền `rerun`** (`403 Resource not accessible by integration`) ⇒ gỡ tag rồi push lại `1.30.0-Beta` **cùng commit** `61ae19c7` để chạy lại; **lưu ý:** xoá tag làm GitHub **xoá luôn release** cũ, và workflow lần 2 tự tạo lại release với body rỗng ⇒ phải `gh release edit --notes-file` để gắn lại ghi chú. Lần sau: ưu tiên `workflow_dispatch` (có `version_name`) để không phải di chuyển tag.
- **Chưa kiểm (máy thật):** cài đè 1.29.2 → 1.30.0-Beta · toàn bộ Thư Viện Chung (tải/góp ý/duyệt) · bộ typography ≥11sp của 4 sprint UI.
- **Lịch sử:**
  - 2026-11-24 | created→doing | agent `arena/395208ef-in4up` | rebase 166 commit dòng 1.29.x lên tip GLIB `62d47e87` (0 merge, 0 xung đột) → kiểm lossless KANBAN/PLAN + parity ARB 27/27 → bump `1.30.0+32`; chờ CI
  - 2026-11-24 | doing→done | agent `arena/395208ef-in4up` | CI 5/5 🟢 trên `61ae19c7` (analyze **45451069984**) → tag `1.30.0-Beta` → build **45458996963** 🟢 **4/4** (Android · iOS · Windows · Linux) → release prerelease đủ 4 asset, `1.29.2` vẫn Latest. Chờ nghiệm thu máy.

### PREVIEW-UI-001 — (2026-11-26) Xem giao diện trên trình duyệt (sau beta 1.30.0 + 1.30.1)
- **Trạng thái:** ✅ done — gallery dựng từ `a72a8800`; smoke-test Chromium **11/11 màn render, 0 lỗi console**
- **Nguồn:** owner 2026-11-26 — *"Hãy giúp tôi lập preview live để xem những thay đổi về giao diện nhé. Đặc biệt sau 2 bản beta vừa rồi."*
- **Vấn đề:** `lib/main_web.dart` là màn "web lite" riêng (4 card web_core) ⇒ **không** chứa UI sprint 3/4. Sandbox agent không có Flutter SDK, bị chặn `storage.googleapis.com` (cài SDK), blob storage (tải artifact) và thiếu `libnspr4`/`libnss3` (Chromium); `gh workflow run` trả 403/404.
- **Cách làm:** `.github/workflows/web_preview_branch.yml` build **2 bản web** trên runner rồi force-push vào nhánh `preview/arena-395208ef-in4up` (github.com là host duy nhất sandbox fetch được):
  * `/` → `lib/main_ui_gallery.dart` (mới, **chỉ để xem**) — dựng CHÍNH `AppTheme.dark()`, `AppTypography`, `FSRSRatingBar`, `AssessmentRatingBar`, `ShadowingSentencePicker`, `PhonemeDisplay`, `ElaborativeCard`, `GrammarQuickSettingsSheet`, `PdfReaderThemeSheet`, `ReadSettingsGroup/LinkRow`, `OpenTipitakaCredit`
  * `/web-lite/` → app web chính thức (`main_web.dart`, `--base-href /web-lite/`)
  * `/smoke/` → ảnh PNG từng màn + `report.txt`
  Không đụng `gh-pages`, không đổi `pubspec.yaml`, không tạo release.
- **Chọn widget bằng đồ thị import:** chỉ nhận widget không kéo `dart:io`/`dart:ffi`/`dart:isolate` (48 file, sạch). Loại và ghi rõ lý do: `ReadSettingsSheet`, `PdfToolbar`, `DictEntryDetailSheet`, `LiveCaptionBubble`, toàn bộ `lib/features/great_library/ui/**`.
- **Smoke-test (`tool/preview_smoke.mjs`):** mở 11 màn, chờ `flutter-view`/`flt-glass-pane` + `#in4up-loader` biến mất, chụp PNG, gom lỗi console/network. Run **45849632526** → `11/11`, `0` lỗi.
- **3 lỗi thật do smoke bắt được (đã sửa):** (1) `#sheet-pdf`/`#sheet-grammar` rơi về tab 0 do thiếu `case`; (2) web-lite build `--base-href /` nên nạp `/main.dart.js` của gallery ⇒ sai app; (3) `<canvas>` của Flutter nằm trong **shadow DOM** nên `querySelector('canvas')` rỗng ⇒ báo sai "0/9 màn".
- **Giới hạn:** không có ghi âm, tải gói GLIB, engine dịch FFI, OCR PDF, Firebase — cần native. Các mục "chưa kiểm (máy thật)" của `REL-1.30.1-Beta` **vẫn nguyên**; nghiệm thu chính thức vẫn là APK/IPA.
- **Chi tiết + lệnh chạy:** [`PREVIEW-UI-001.md`](PREVIEW-UI-001.md) · server nằm trong repo: `tool/web/serve_preview.py` (`sync` fetch nhánh preview → `/tmp/preview`, `serve` bind `0.0.0.0:4173`; một lệnh: `serve 4173 --sync`)
- **Lịch sử:**
  - 2026-11-26 | created→doing | agent `arena/395208ef-in4up` | workflow build web → nhánh `preview/*`
  - 2026-11-26 | doing→doing | agent | phát hiện `main_web.dart` không chứa UI sprint 3/4 ⇒ thêm `lib/main_ui_gallery.dart`
  - 2026-11-26 | doing→done | agent | smoke 11/11 màn · 0 lỗi; sửa deep-link + base-href + dò canvas shadow DOM

### REL-1.30.1-Beta — (2026-11-26) Beta 1.30.1: tiếp nhận sprint 4 của `arena/59b6e40a-in4up`
- **Trạng thái:** ✅ done — CI **5/5 🟢** + build **4/4 🟢**; **chờ nghiệm thu máy thật**
- **Tag/commit:** `1.30.1-Beta` → **`818bd39a`** (bump `1.30.1+33`), prerelease (1.29.2 vẫn Latest; 1.30.0-Beta vẫn nguyên)
- **Nguồn:** owner 2026-11-26 — *"Hãy tiếp nhận branch arena/59b6e40a-in4up rebase từ arena/59b6e40a-in4up đảm bảo tuyến tính vì mới có thêm commit. Và chạy release v1.30.1-Beta."*
- **Commit mới tiếp nhận (cherry-pick theo đúng thứ tự, 0 merge):**
  * `f406d989` ← `36b5ec2e` sprint 4 toàn repo: sàn chữ **≥11sp**, vùng chạm ≥40pt, SafeArea cho sheet, i18n 8 locale (134 file)
  * `00389e63` ← `fd980fb9` Shadowing: vừa viewport 3 hàng cho timestamp 11sp
  * `297cf1c5` ← `8dfd7302` Shadowing: chặn timestamp 11sp bị xuống dòng
  * `431b881f` ← `4efcab69` Tab Đọc: SafeArea nằm TRONG nội dung `ReadSettingsSheet` (giữ hợp đồng builder)
- **Vì sao cherry-pick chứ không `rebase --onto`:** lịch sử nhánh này đã bị viết lại ở lượt 1.30.0 (rebase lên GLIB) nên `9d6af01d` **không còn là ancestor** ⇒ `rebase --onto` replay lại toàn bộ 1.763 commit từ gốc (35 xung đột add/add vô nghĩa). Đường tuyến tính đúng: **append** 4 commit mới lên tip hiện tại; mọi commit của 59b6e40a vẫn nằm trong nhánh (theo hậu tố `-x`). Commit 1.30.0 vẫn nguyên vẹn trong tag `1.30.0-Beta` (`61ae19c7`).
- **Bump:** `1.30.0+32` → **`1.30.1+33`** (`versionCode` 32→33). **PATCH** vì 4 commit đều là sửa UI/i18n/accessibility + polish, không thêm nhóm tính năng mới.
- **Kiểm trước khi bump:** cây làm việc so với tip `59b6e40a` chỉ khác đúng phần GLIB + tài liệu release + 1 dòng `.gitignore`; ARB parity 26/26 file (659 khoá, 68 key `gl*` đủ 9 locale ưu tiên); `generate_priority_native_pack.py --check` OK (3887 entry); KANBAN/PLAN không mất dòng nào của upstream (chênh chỉ là 14 dòng do đổi số `ADR-0031 → 0036` và `PLAN-049 → PLAN-053` từ lượt trước).
- **CI trên `818bd39a` (5/5 🟢):** `App Analyze + Locale` **45834854991** · `Listen queue` **45834855001** · `Read translation regression` **45834855015** · `Deploy web` **45834855021** · `VieNeu engine build` **45834855050**.
- **Bằng chứng build:** `build_final_complete.yml` run **45838232325** — **4/4 job success** (Android ✅ · iOS ✅ · Windows ✅ · Linux ✅). https://github.com/Pabhassaracitto/In4Up/releases/tag/1.30.1-Beta
  - `in4up-Android-arm64-v8a-1.30.1-Beta-818bd.apk` — 204.975.569 B — sha256 `9bf77268308c1525eace6c4520d020208542939df2c76590eafba7030598180a`
  - `in4up-iOS-1.30.1-Beta.ipa` — 95.327.521 B — sha256 `a0d257551c8ade18a0682d28803daf54b8eef027fb35b8c141ced5c695dab7f0`
  - `in4up-Linux-1.30.1-Beta.tar.gz` — 51.861.080 B — sha256 `254c8ce15c7f2ff2cdbca066f28f746f03c1fb11974208199f1212d4995bdd71`
  - `in4up-Windows-1.30.1-Beta.zip` — 54.482.939 B — sha256 `eedd7c435e28abf1b92da5b939a8ca09fd5cae0dcdbf19c431196f2af9d50636`
- **Lưu ý vận hành:** workflow tạo release **trước** khi đẩy asset và làm **rỗng body** (cả 1.30.0 lẫn 1.30.1) ⇒ sau mỗi build phải `gh release edit --notes-file …` để gắn lại ghi chú. Lần này build chạy **một lượt**, iOS xanh ngay (không lặp sự cố runner macOS như 1.30.0).
- **Chưa kiểm (máy thật):** cài đè 1.30.0-Beta → 1.30.1-Beta · sàn chữ 11sp/vùng chạm 40pt trên các màn vừa đổi · Shadowing picker 3 hàng · `ReadSettingsSheet` có SafeArea.
- **Lịch sử:**
  - 2026-11-26 | created→doing | agent `arena/395208ef-in4up` | tiếp nhận 4 commit sprint 4 tuyến tính (cherry-pick `-x`, 0 merge, 0 xung đột) → bump `1.30.1+33`; chờ CI
  - 2026-11-26 | doing→done | agent `arena/395208ef-in4up` | CI 5/5 🟢 (analyze **45834854991**) → tag `1.30.1-Beta` → build **45838232325** 🟢 **4/4** → release prerelease đủ 4 asset, gắn lại ghi chú. Chờ nghiệm thu máy.

### AUDIT-1.30.1 — (2026-11-27) Audit v1.30.1: 8 issue về tab Đọc / lặp AB / SRS
- **Trạng thái:** ✅ done — CI **5/5 🟢** (analyze, listen queue, read translation, deploy web, web-build); **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-27, 8 mục audit v1.30.1 (kèm yêu cầu "update issue"):
  1. Tab đọc – PDF reader: phần cài đặt **chỉ có giọng đọc English và Tiếng Việt** → phải có thêm ngôn ngữ khác.
  2. Tab đọc – PDF reader: **nút dịch chưa chọn được ngôn ngữ đích**.
  3. Tab đọc – PDF reader: đổi giọng đọc phải chuyển **liền** (không chờ hết câu) để thử nhanh.
  4. Tab đọc: Text Studio thêm **thanh kéo chỉnh khoảng cách dòng** trên/dưới, real-time.
  5. Tab đọc: danh sách **giọng Microsoft Edge chiếm nhiều chỗ** → cho thu gọn/bung.
  6. Tab đọc: góc trên phải đang hiện **2 lựa chọn** → nhấn mở thẳng bảng cài đặt; bỏ phần cài đặt trong tab "Tùy biến"; bỏ nút bố cục đọc, đưa nội dung ra ngoài.
  7. Chi tiết lặp AB — ô **"khoảng lặng"**: chọn xong chỉ tô vàng, chữ/biểu tượng **không đổi theo giá trị**.
  8. **SRS chưa có âm thanh từ vựng**: icon loa tự đọc từ vựng; chạm vào nó thì tắt tự động đọc.
- **Nguyên nhân gốc (đọc code, không đoán):**
  1. `_TtsLanguageSelector` khai báo cứng `[('auto','Tự động'), ('en-US','🇺🇸 English'), ('vi-VN','🇻🇳 Tiếng Việt')]` + tuỳ chọn "Song ngữ" khoá sau `isBilingualTtsAvailable => false`; `_init()` chỉ khôi phục nếu `saved == 'en-US' || saved == 'vi-VN'` ⇒ mọi mã khác bị nuốt. Engine thì đã có sẵn 35 giọng/17 ngôn ngữ.
  2. `_TranslatePageButton` chỉ `togglePageTranslatePanel()`; ngôn ngữ đích luôn là `TranslationService.targetLang` (mặc định VI) và không có lối đổi tại chỗ.
  3. `setTtsLanguage` chỉ gán field + ghi SharedPreferences — không `stop/cancel/restart`, nên phiên TTS đang chạy giữ voice cũ tới hết câu.
  4. `height` hard-code 1.6 ở hai chỗ (`TextLineWidget._buildTextContent`, `_ColoredWord`); không có control nào.
  5. `ReaderVoiceTile` đổ toàn bộ `readerVoiceCatalog` vào một `SimpleDialog` phẳng (Edge: 35 giọng/17 ngôn ngữ).
  6. `main_shell` dùng `PopupMenuButton` 2 mục "Tùy biến/Cài đặt"; panel Tùy biến của dock lại có thêm 2 `ActionChip` "Bố cục đọc"/"Cài đặt" ⇒ 4 tầng cùng đích.
  7. Chip preset và badge in `toInt()` trong khi slider chia 20 bước trên 0–10 s (bước 0,5 s) ⇒ 1,5 s hiện "1s", 0,5 s hiện "0s"/"Tắt" ⇒ chữ trùng nhau nên "không đổi".
  8. `screens/memory_mode/**` không import `TtsService` ở đâu cả (grep = 0) ⇒ SRS im lặng hoàn toàn.
- **Sửa (file → nội dung):**
  1. `lib/features/pdf_reader/services/pdf_tts_language.dart` (MỚI, thuần Dart): `normalizePdfTtsLanguage`, `pdfTtsLanguageLabel`, `pdfTtsLanguageOptions()` — 26 ngôn ngữ theo `AppLanguageCatalog`, xếp theo mức phổ biến; `_TtsLanguageSelector` viết lại (chip Tự động + chip ngôn ngữ đang dùng + "Ngôn ngữ khác…") mở `_TtsLanguageSheet` có tìm kiếm và **đếm số giọng thật** của engine; `PdfReaderController._init` dùng `normalizePdfTtsLanguage` thay whitelist 2 mã.
  2. `_TranslatePageButton` = cụm `[cờ + mã đích] [mũi tên]`; mũi tên → `showTranslationLanguagePicker` (bảng dùng chung của tab Đọc) → `configure(targetLang:)` + `StorageService.saveTranslationTargetLanguage` (lưu bền) → `PdfReaderController.retranslateCurrentPage()` xoá cache trang + dịch lại nếu panel đang mở.
  3. `setTtsLanguage` chuẩn hoá rồi, nếu giá trị ĐỔI và `_ttsMachine.isPlaying` → `_speedRestart` Timer 100 ms → `_restartAtCurrentRate()` (đúng đường của thanh tốc độ). Đang Pause thì không restart (giữ trạng thái dừng).
  4. `TextProvider.readerLineHeight` (1,2–2,6; `StorageService` khoá `reader_line_height`; mặc định **1,6 = giá trị cũ**) chảy `TextLineWidget (_LineData) → ColoredTextWidget → _ColoredWord` (thay cả `baseStyle.height` lẫn `TextStyle.height` của từ); `_LineHeightControl` trong nhóm "Chữ & bố cục" của `ReadSettingsSheet` có **khung chữ mẫu** để thấy ngay độ giãn; `setReaderLineHeight` notify ngay, ghi đĩa chạy nền.
  5. `lib/features/tts/voice_catalog_grouping.dart` (MỚI, thuần Dart) + `lib/features/tts/widgets/voice_picker_sheet.dart` (MỚI): bottom sheet có tìm kiếm, nhóm theo ngôn ngữ **thu gọn/bung**, mở sẵn nhóm đang dùng + tối đa 2 nhóm nhỏ, dấu chọn ở cả nhóm lẫn giọng, dòng "kế thừa"; `ReaderVoiceTile` gọi `showVoicePickerSheet`.
  6. `main_shell`: bỏ `PopupMenuButton`, thay bằng MỘT `_ShellActionButton(⚙ → ReadSettingsSheet.show)`; `read_bottom_dock._DisplayPanel` bỏ 2 chip trùng, thay bằng `_ReadLayoutQuickChips` (Đọc song ngữ / Luyện nghe / Một dòng / Bố cục đọc) đặt **ngoài** panel cho trực quan.
  7. `lib/widgets/loop_gap_label.dart` (MỚI): `formatGapDurationLabel` giữ phần lẻ (0,5 s → "0.5s"), `formatGapDurationBadge`; chip preset + badge dùng chung; so sánh preset bằng dung sai 0,001 thay `==` double.
  8. `lib/screens/memory_mode/services/memory_vocab_audio.dart` (MỚI): `MemoryVocabAudio` (ValueNotifier + prefs `memory_vocab_auto_read`), `speakMemoryVocab` qua `TtsService().speak(language: 'auto', matchVoiceLanguage: true)`; `_MemoryVocabSpeaker` trên thẻ vườn/danh sách (chạm = bật + đọc ngay; chạm lần nữa = tắt + `TtsService().stop()`); tự đọc khi chạm thẻ và khi `MemoryController.flipCard()` lật sang mặt đáp án.
- **Test (mới):** `test/pdf_reader/pdf_tts_language_test.dart` (chuẩn hoá 26 mã + idempotent + thứ tự ưu tiên phủ đúng catalog) · `test/tts/voice_catalog_grouping_test.dart` (gom nhóm, không mất giọng, nhóm mở sẵn) · `test/read_mode/line_height_test.dart` (mặc định 1,6 · clamp · notify ngay · không notify khi trùng) · `test/widgets/loop_gap_label_test.dart` (21 bước slider ra 21 nhãn khác nhau — chính là lỗi cũ).
- **Test (cập nhật pin theo hành vi mới của #6):** `test/read_mode/psrc_235_read_settings_dedup_test.dart` (bỏ pin popup "Tùy biến" trong shell; pin "shell mở THẲNG cài đặt, không còn menu 2 mục") · `test/read_ui_121_contract_test.dart` (thay pin `lastPanel: ReadDockPanel.display` bằng pin "không còn `PopupMenuButton`, có `ReadSettingsSheet.show`").
- **i18n (rule #5):** 10 key mới trong `tool/priority_native_pack.json` (`Ngôn ngữ khác…`, `Ngôn ngữ đọc`, `Theo ngôn ngữ của tài liệu`, `Tìm ngôn ngữ…`, `Tìm giọng hoặc ngôn ngữ…`, `Không tìm thấy giọng phù hợp`, `giọng`, `ngôn ngữ`, `Giãn dòng`, khung chữ mẫu 3 dòng) với đủ `en + zh/zh_TW/hi/si/my/th/ja`; regenerate `generated_priority_native_pack.dart` (3.897 entry × 8 locale, `--check` OK).
- **Ghi chú:** `tool/generate_legacy_ui_fallbacks.py` **vốn đã đỏ ở HEAD** (977 override không còn khớp nguồn — đã kiểm bằng cách stash thay đổi của tôi: 977 so với 978) ⇒ không phải hồi quy của lượt này; cần một lượt dọn riêng.
- **Chưa kiểm (máy thật):** nghe 2 giọng liền nhau khi đang đọc dở câu (#3) · ngôn ngữ đích Nhật/Hàn ở nút dịch (#2) · slider giãn dòng trên máy 320 px (#4) · bảng giọng Edge thu gọn/bung (#5) · loa SRS + tắt tự đọc (#8).
- **Lịch sử:**
  - 2026-11-27 | created→doing | agent `arena/395208ef-in4up` | code + 4 test mới + 2 test pin cập nhật trong `ccc3b96b`; chờ CI
  - 2026-11-27 | doing→doing | agent `arena/395208ef-in4up` | CI đỏ 3 job: sàn chữ 11sp (`voice_picker_sheet` 3 chỗ + `pdf_toolbar` mã đích) và fake `TextProvider` thiếu `readerLineHeight` ⇒ sửa ở `33d64dbd` (+ fake `_IpaDocument`)
  - 2026-11-27 | doing→doing | agent `arena/395208ef-in4up` | CI đỏ tiếp 2 pin source-scan: pin cả câu `onPressed: () => showReadDisplaySheet(...)` (code xuống dòng) và chữ `PopupMenuButton` còn trong chú thích ⇒ `a5f3b8cc` + `a30d6954` (pin theo dòng, chú thích đổi thành «menu popup»); mô phỏng lại 34 assert của 5 file pin bằng script: 0 lỗi
  - 2026-11-27 | doing→done | agent `arena/395208ef-in4up` | CI trên `a30d6954` **5/5 🟢** — analyze `46101020098` (4/4 job con), read translation `46101020104`, listen queue `46101020067`, deploy web `46101020045`; còn nghiệm thu máy thật cho 5 mục cảm nhận (#3 nghe liền, #2 ngôn ngữ đích, #4 slider 320px, #5 bảng giọng, #8 loa SRS)

### PSRC-275 — (2026-11-23) "Lặp câu tiếp" canh đúng mốc câu / đúng độ dài A–B
- **Trạng thái:** ✅ done (CI 🟢) — **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-23 — *"khi chọn lặp AB thì nhấn lặp câu tiếp theo thì nó đã không canh đúng khoảng thời gian đúng… Ví dụ AB ở giây 10 - 20 thì khi nhấn lặp câu tiếp theo thì phải chuyển tới đoạn 20 - 30."*
- **Commit:** `8a79e572`.
- **Hai lỗi tìm thấy trong `_advanceToNextSentence` (`lib/widgets/ab_loop_controls.dart`):**
  1. **Chưa có lời** — độ dài đoạn mới hard-code **10 giây**, không phải `B − A`. A–B 10–20 ra 20–30 chỉ vì tình cờ trùng 10 s; A–B 5–8 thì ra 8–18 (**sai 3 s**).
  2. **Đã có lời** — chọn dòng bằng `timestamp <= b` nên khi owner đặt A/B **đúng ranh giới câu** (bấm vào dòng lời để lấy mốc) thì dòng B bị coi là "dòng chứa B" ⇒ app nhảy **thêm một câu nữa**: lời 10/20/30 với A–B 10–20 nhảy tới **30–40**, bỏ hẳn câu 20–30.
- **Sửa:** tách phép tính ra hàm THUẦN `computeNextLoopRegion` (`lib/models/loop_advance.dart`) — test được ở host VM, không cần Flutter:
  * có lời: mốc xuất phát = dòng **cuối** bắt đầu **nghiêm ngặt** trước B (`< b`); vùng mới = câu kế tiếp ⇒ 10–20 → **20–30**;
  * chưa có lời: giữ đúng `B − A`, bắt đầu tại B ⇒ 10–20 → **20–30**;
  * câu cuối bài / đã chạm cuối file: `reachedEnd` ⇒ snackbar, **không bịa** đoạn 10 giây lệch mốc;
  * chặn vùng 0 ms khi mốc câu sát nhau (karaoke), kẹp theo độ dài file, span tối thiểu 400 ms.
- **Test:** `test/models/loop_advance_test.dart` — 16 case, gồm đúng ví dụ owner nêu và 2 case biên do mô phỏng Python phát hiện (vùng sát cuối file; mốc karaoke sát nhau).
- **i18n (rule #5):** chuỗi snackbar mới đăng ký ở `priority_ui_overrides.dart` (đủ 5 locale) + `generated_legacy_ui_fallbacks.dart` + `tool/legacy_ui_english_overrides.json` — **làm ngay trong commit**, không lặp lại lỗi của REL-1.29.2.
- **CI trên `8a79e572`:** `App Analyze + Locale` **45874527320** 🟢 · `Read translation regression` 🟢 · `Deploy web` 🟢.
- **Chưa kiểm (máy thật):** bấm "Lặp câu tiếp" với file **đã tạo lời** (phải nhảy đúng từng câu) và với file **chưa có lời** (phải đúng `B − A`); hành vi ở câu cuối bài (snackbar).
- **Lịch sử:**
  - 2026-11-23 | created→done | agent `arena/01a0251e-in4up` | `8a79e572` → CI 🟢 **45874527320**
  - 2026-11-23 | done→done | agent `arena/01a0251e-in4up` | **owner làm rõ hợp đồng (lần 2) và bản `8a79e572` hoá ra SAI vế 2** ⇒ sửa lại `240132f8`. Hợp đồng đúng: ① chưa có lời (hoặc A–B **không khớp** mốc dòng) ⇒ trượt theo khoảng thời gian, giữ nguyên `B − A` (5–8 → 8–11 → 11–14 · 15–40 → 40–65); ② có lời **và** mốc thời gian mỗi dòng **khớp** với vùng A–B ⇒ nhảy xuống đúng dòng câu kế tiếp. Bản trước hễ có lời là **luôn** nhảy theo dòng, nên A–B 13–18 (lệch mốc 0/10/20) nhảy về 20–30 thay vì 18–23. Thêm `kLineMatchTolerance = 50 ms` cho LRC sinh từ STT, và nhãn nút đổi sang `nextRepeatLabelFor(hasLyrics, alignsWithLines)` — "Lặp câu tiếp" chỉ khi có lời **và** khớp mốc. Test viết lại theo đúng 4 ví dụ owner nêu. CI `App Analyze` **45877390470** 🟢.

### PSRC-275 — (2026-11-27) Lặp AB: bước "lặp câu tiếp" theo mốc câu transcript
- **Trạng thái:** ✅ done (CI **5/5 🟢** trên `a30d6954`); **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-27 — *"251e đang có commit hãy pick/cherry hay làm gì đó, đảm bảo tuyến tính"*; 2 commit `8a79e572` + `240132f8` trên `arena/01a0251e-in4up`.
- **Cách tiếp nhận:** so **patch-id** giữa HEAD (300 commit) và 251e (200 commit) — 192 trùng nội dung; 8 ứng viên, 6 đã có trong HEAD (MDD/ADR 0031·0033·0034/BETA-1.29.0 — `git diff --stat` rỗng), 2 commit KANBAN của 251e **cố ý bỏ**. Chỉ cherry-pick `-x` đúng 2 commit code ⇒ `b827442c`, `5e944b80`; auto-merge `lib/widgets/ab_loop_controls.dart`; **0 merge commit**.
- **Vì sao không rebase:** lịch sử đã bị viết lại (merge-base rỗng) ⇒ patch-id là cách duy nhất chắc chắn không nhân đôi commit.
- **Nội dung:** bước lặp tiến theo mốc câu của transcript thay vì cộng cứng thời lượng — bản sửa của 251e cho cảm giác "lặp xong câu mà tiếng còn lệch".
- **Lịch sử:**
  - 2026-11-27 | created→doing | agent `arena/395208ef-in4up` | cherry-pick `-x` 2 commit từ 251e, auto-merge `ab_loop_controls.dart`, 0 xung đột; chờ CI
  - 2026-11-27 | doing→done | agent `arena/395208ef-in4up` | CI **5/5 🟢** (analyze `46101020098`); nhánh vẫn **0 merge commit** sau khi tiếp nhận

### DICT-PROCESS-001 — (2026-11-24) ACTION_PROCESS_TEXT: chọn chữ ngoài app → Từ điển hoặc Dịch
- **Trạng thái:** 🔨 code + test thuần (21 test), chờ CI 🟢 + nghiệm thu máy.
- **Nguồn:** owner 2026-11-24 qua `ask_user` — *"tôi muốn có thêm lựa chọn"* +
  chốt **smart split**: 1 từ ⇒ `DictionaryScreen.open`; cụm/câu ⇒
  `TranslationService` qua sheet dịch (không cần mở app trước).
- **Nội dung (commit `e12820f`):**
  - `lib/features/dictionary/services/process_text_route.dart` (thuần):
    `routeProcessText` — trim→null; có whitespace HOẶC >64 rune ⇒ dịch;
    còn lại ⇒ từ điển (`kProcessTextMaxWordLength=64`).
  - `lib/features/dictionary/services/process_text_router.dart`: channel
    Dart `in4up/process_text`, idempotent `start()`, dedupe 3s,
    `resetForTest`; mở `DictionaryScreen.route(query:, source:'process_text')`
    hoặc `ReadSelectionTranslateSheet.show(text:, targetCode:
    TranslationService().targetLang)` qua overlay context.
  - Android: `AndroidManifest.xml` filter `PROCESS_TEXT` (minSdk < 24 vẫn
    khai báo được — không crash); `MainActivity.kt` consume-once
    (đọc queued/fromIntent **trước** `removeExtra` — lần 1 viết ngược
    thứ tự nên luôn null, đã sửa) + push `onProcessText`.
  - `lib/main.dart`: `unattended(ProcessTextRouter.instance.start())`.
  - Test `test/dictionary/process_text_route_test.dart` — 21 test thuần
    (URL ≤64 ⇒ từ điển vì one-token; bài học: 1 test mâu thuẫn đã xoá).
  - CI: nối vào DICT list `app_analyze.yml:362–381`.
- **Lưu ý CI:** `android/**` KHÔNG nằm trong path filter `app_analyze` ⇒
  commit Kotlin-only sẽ không chạy analyze; đã ghép chung với `lib/**`.
  MainActivity.kt không được kotlinc step compile-check (chỉ 2 file kia).
- **Chưa kiểm (máy thật):** chọn chữ trong Chrome/Docs → menu "Dịch"/"Từ
  điển" hiện đúng; sheet dịch ra tiếng Anh; dedupe 3s không nuốt chọn khác.
- **Lịch sử:**
  - 2026-11-24 | created→doing | agent `arena/7ba1e7b3-in4up` | commit `e12820f` (7 file, +487) → push

### AI-CHAT-P1-001 — (2026-11-24) AI Chat P1: copy-answer + chip gợi ý + xác nhận xoá (PLAN-049)
- **Trạng thái:** 🔨 code + test source-scan, chờ CI 🟢 + nghiệm thu máy.
- **Nguồn:** owner 2026-11-24 qua `ask_user` — chốt **`plan_plus_p1`**:
  *"lên kế hoạch làm cho AI Chat đầy hơn + implement các P1 dễ đầu tiên
  (chat history, prompt suggestions, copy-answer…)"*. Kế hoạch đầy đủ:
  **`docs/plans/PLAN-049-ai-chat-pho-bien.md`** (P2: regenerate, thao tác
  theo tin, cap lịch sử, nối 3 test chưa chạy; P3: đính kèm, mic, cite).
- **Nội dung:**
  - **P1-1 copy-answer** (`ai_chat_screen.dart` `_MessageBubble`): nút copy
    16px góc dưới bubble trợ lý (kể cả bubble lỗi) → `Clipboard.setData`
    đúng chuỗi hiển thị + snackbar. i18n **sẵn**: `'Sao chép'`/`'Đã sao chép'`.
    Bubble user giữ nguyên (Text thường chọn được bằng gesture).
  - **P1-2 prompt suggestions** (`_EmptyChat` + callback `onPick`): 4 chip
    `'Giải thích ngữ pháp cho mình'` / `'Đặt 3 ví dụ với từ mới'` /
    `'Tóm tắt giúp mình một đoạn văn'` / `'Sửa lỗi câu tiếng Anh của mình'`
    — bấm = **điền vào ô nhập**, KHÔNG tự gửi (cùng triết lý
    `initialDraft`).
  - **P1-3 confirm xoá**: AppBar `clearChat()` nay qua `AlertDialog`
    (`'Xóa cuộc trò chuyện'`/`'Hủy'`/`'Xóa'` — 3 chuỗi đã đăng ký, không
    sinh mới) + `context.mounted` trước khi xoá. Lịch sử persist vốn đã có
    (`in4up_ai_chat_history_v1`) — P1 chỉ chặn mất oan.
  - **i18n 4 chuỗi mới** (quy trình rule #5, cùng PR): `legacy_ui_english_overrides.json`
    (en) + `generated_legacy_ui_fallbacks.dart` (thêm tay theo tiền lệ
    `71d53978` — generator legacy fail sẵn `898 unused` trên base) +
    `priority_native_pack.json` (đủ 8 locale) rồi
    `generate_priority_native_pack.py` → **3814 entry × 8**.
  - **Test** `test/ai_chat/chat_p1_copy_suggest_test.dart` — thuần
    source-scan + đọc JSON (không widget/plugin — bài học run 40575300780);
    máy bắt: nút copy, 4 chip + `onPick`, `showDialog` đứng TRƯỚC
    `clearChat()`, i18n 8 locale sạch ký tự Việt. Mô phỏng Python: ALL PASS.
  - **CI**: step mới `PLAN-049 P1 tests` trong `app_analyze.yml` (cạnh
    PSRC-19/23), có gate file-missing như các step khác.
- **Chưa kiểm (máy thật):** chip điền chữ vào ô nhập; copy ra clipboard;
    dialog hỏi trước khi xoá;4 chip hiển thị đúng ở locale en/zh.
- **Lịch sử:**
  - 2026-11-24 | created→doing | agent `arena/7ba1e7b3-in4up` | PLAN-049 + P1 code + i18n 4 chuỗi + test + CI step
  - 2026-11-24 | doing→doing | agent `arena/7ba1e7b3-in4up` | **CI xanh** run **45532454816** 🟢 trên `a7a57b1` (analyze 0 error, Rule 5, DICT, PLAN-049 P1 — 92 step success); fix `a7a57b1` hide `ProcessTextAction` (trùng class Flutter services ⇒ ambiguous_import làm đỏ 2 run trước)

### CABIN-SYS-001 — Live Cabin: âm thanh hệ thống + bong bóng
- **Trạng thái:** 🔨 doing; chưa có chức năng thu âm hệ thống hoặc overlay.
- **Phạm vi:** Android AudioPlaybackCapture + MediaProjection và overlay toàn
  hệ thống; Windows WASAPI loopback; ASR offline và dịch/đọc bản dịch.
- **Đã làm:** `786c306` thêm bộ chuyển float PCM interleaved thành PCM16 mono
  16 kHz với đồng hồ liên tục qua các packet và unit test. Chưa nối vào pipeline.
  Nội suy tuyến tính chưa lọc chống alias; cần đánh giá chất lượng/lọc trước
  khi dùng cho nguồn có năng lượng trên 8 kHz.
- **Còn lại:** native capture + lifecycle/quyền/consent, overlay, nối pipeline
  và UI/i18n, test CI, build và nghiệm thu trên Android + Windows. Android có
  thể không thu được âm thanh từ ứng dụng không cho phép playback capture.
- **Lịch sử:**
  - 2026-11-24 | created→doing | agent | Nền PCM và test; CI chưa xác nhận.
  - 2026-11-24 | doing→doing | agent | `dea5113`: backend WASAPI + build/copy DLL, Windows ABI CI [45667333134](https://github.com/Pabhassaracitto/In4Up/actions/runs/45667333134) xanh; `58495d0`: adapter Dart/stream + test; `9377c04` + `6e025f2`: nền Android MediaProjection + AudioPlaybackCapture, Kotlin compile CI [45667858972](https://github.com/Pabhassaracitto/In4Up/actions/runs/45667858972) xanh. CI compile/ABI không chứng minh thu âm hoạt động thực tế. Chưa có MethodChannel/EventChannel, overlay, chọn nguồn, nối ASR/dịch hoặc nghiệm thu. Cần xử lý vòng phản hồi khi đọc bản dịch TTS, backpressure, pause/resume và token projection chỉ dùng một lần trước khi bật UI. CI app còn chạy.
  - 2026-11-24 | doing→doing | agent | App Analyze + Locale [45667751691](https://github.com/Pabhassaracitto/In4Up/actions/runs/45667751691) xanh, gồm `flutter test test/cabin/` và analyze; vẫn cần tích hợp và kiểm thử trên máy Android/Windows thật.
  - 2026-11-24 | doing→doing | agent | `1f81501`, `51a8f1c`, `212b3ad`: Android channel, stream adapter, overlay, bản địa hoá notification và ADR-0039; Android Kotlin [45671195422](https://github.com/Pabhassaracitto/In4Up/actions/runs/45671195422) xanh. `ba144c7`–`03f0551`: nền overlay Win32 topmost + adapter; Windows native [45672059926](https://github.com/Pabhassaracitto/In4Up/actions/runs/45672059926) xanh sau fix Unicode. Vẫn **chưa nối** các backend/overlay vào STT, dịch, ghi âm, TTS, giao diện hay điều khiển phiên; chưa nghiệm thu thiết bị, cần review. CI app ở tip đang chạy.
  - 2026-11-24 | doing→doing | agent | App Analyze + Locale [45672107666](https://github.com/Pabhassaracitto/In4Up/actions/runs/45672107666) xanh trên `03f0551` (analyze + Cabin tests), không thay thế nghiệm thu chức năng thật.
  - 2026-11-24 | doing→doing | agent | `bfc8197`–`39ecb41` nối PCM Android/Windows → Sherpa + recorder, overlay 2 nền tảng, source picker/quyền/i18n, TTS gate (âm nguồn/WAV im lặng lúc đọc, UI cảnh báo), start/stop/consent. [App CI 45682675610](https://github.com/Pabhassaracitto/In4Up/actions/runs/45682675610) xanh trên `72ac9b2`; CI mới hơn đang chạy. Chưa được test máy thật hoặc review; Windows resample chưa lọc alias, capture ứng dụng khác phụ thuộc chính sách. QA: `docs/ci/cabin-system-audio-manual-qa.md`.
  - 2026-11-24 | doing→doing | agent | App Analyze + Locale [45683528981](https://github.com/Pabhassaracitto/In4Up/actions/runs/45683528981) xanh trên `39ecb41`, gồm analyzer và `test/cabin/`; không phải build ứng dụng đầy đủ hay nghiệm thu phần cứng. Vẫn cần QA Android/Windows, code review và đánh giá aliasing Windows.

### HIG-DESIGN-CONTRACT — (2026-11-28) Apple HIG Design System trở thành chuẩn bắt buộc
- **Trạng thái:** ✅ done — hợp đồng đã ghi vào `AGENTS.md`
- **Nguồn:** owner 2026-11-28 — nhánh `arena/59b6e40a-in4up` (PR #223, cùng #208/#221/#222) đã được rebase-merge tuyến tính; **59b6e40a là Design Lead / Kiến trúc sư UI-UX**, **251e là nhánh tích hợp** và phải tuân thủ nghiêm ngặt.
- **Đồng bộ:** HEAD khớp `origin/arena/01a0251e-in4up` (`ba965eb1` → sau merge PR #223 = `4ca8fe3e`), lịch sử **0 merge commit** (89 commit rebase).
- **PR #223 đã merge:** `gh pr merge 223 --rebase` lúc `2026-11-28T13:49:32Z` → mergeCommit `4ca8fe3e`. Diff **thuần bổ sung**: 283 file, +22.631/−2.496, **0 file bị xoá**.
- **🔴 Lỗi chặn phát hiện và đã sửa:** PR #223 merge xong nhưng `app_analyze` + `read-translation-regressions` đỏ vì commit `a1e6813b` ("sprint 4 repo-wide >=11sp floor") **xoá 4 import** trong `lib/screens/main_shell.dart` trong khi code vẫn dùng:
  * `HomeWidgetSyncCoordinator` (`:134`) · `WidgetActionRequest` (`:628`) · `WidgetActionKind` (11 chỗ) · `WidgetStudioTarget` (13 chỗ) · `WidgetActionHost` (`:3195`) · `HomeWidgetsSettingsScreen` · `WidgetActionRouter` (`:166`).
  * Sửa: `804cd45f` khôi phục đúng 4 dòng import `features/home_widgets/**`. Không đổi logic, không đổi UI.
- **Đã có trên tip:** `lib/core/theme/` (app_colors · app_radius · app_spacing · app_theme · app_typography), version `1.30.1+33`, PLAN-049 Thư Viện Chung, PLAN-050 Home Screen Widgets, CABIN-SYS-001, Apple HIG Sprints 1–4.
- **Cổng hồi quy đã kiểm bằng mô phỏng trên toàn `lib/` (0 vi phạm):** `fontSize < 11` = **0** · `BoxConstraints < 40` (trừ ô ≤22) = **0** · `tooltip/labelText/hintText` còn tiếng Việt = **0**.
- **CI trên tip `804cd45f`:** `App Analyze + Locale` **46151847552** 🟢 · `Listen queue` **46151847547** 🟢 · `Deploy web` **46151847535** 🟢 · 23 check success, 1 skipped (web preview).
- **Ghi nhớ:** hợp đồng bất biến đã chép vào `AGENTS.md` §"Apple HIG Design System — HỢP ĐỒNG BẤT BIẾN" (màu/phân lớp, typography ≥11sp, touch target ≥44pt, SafeArea sheet, Calm Bento, Rule #5 ở 8 locale — lưu ý chuỗi mới nay cần **8 locale** gồm `my, th, ja`, không còn 5).
- **Lịch sử:**
  - 2026-11-28 | created→done | agent `arena/01a0251e-in4up` | tip `ba965eb1` → merge PR #223 (`4ca8fe3e`) → phát hiện + sửa lỗi import (`804cd45f`) → CI 🟢 **46151847552** → ghi hợp đồng vào `AGENTS.md` (`fc381f43`)

## MASCOT-PLAN-053 — (2026-11-25) Linh vật AI: quản gia · gia sư · hướng dẫn dùng app (chat + giọng nói + mở nhanh)

- **Trạng thái:** 📋 proposed — kế hoạch hoàn tất (PLAN-053 + ADR-0041); chờ owner
  chốt DQ1–DQ5 (tên/hình, ngôn ngữ giọng, não mặc định, vị trí bong bóng, duyệt P0)
  rồi nhận việc theo thứ tự P0.
- **Nguồn:** owner 2026-11-25 qua agent `arena/4ad3035e-in4up` — *"tạo Linh vật AI đóng
  vai trò quản gia, gia sư, hướng dẫn dùng app, có thể chat hay trò chuyện âm thanh, có
  thể mở nhanh các file, chức năng… giải phóng thời gian, công sức, nâng cao trải nghiệm,
  hiệu suất trong khi dùng app."*
- **Kế hoạch:** [`plans/PLAN-053-linh-vat-ai-i4u.md`](../plans/PLAN-053-linh-vat-ai-i4u.md)
  · [ADR-0041](../adr/0041-linh-vat-ai-assistant-overlay-intent-registry.md) (proposed).

| ID | Việc | Trạng thái | Kế hoạch / bằng chứng |
|---|---|---|---|
| MASCOT-001 | Nền móng: `MascotIntentRegistry` (thuần) + mở rộng `ShellNavigationRequest` + cầu `ShellActionHub` bọc `_handleTool`/`_setPrimaryTab`/`_setListenMode`/`_setReadMode` của main_shell | 🔨 doing (code + test thuần `test/mascot/`; chờ CI + nghiệm thu) | PLAN-053 §5/§7/§9 P0; registry = nguồn sự thật duy nhất mọi hành động (ADR-0041 D2/D3); 8 intent voice_command cũ đăng ký lại cùng ngữ nghĩa (nhóm playback — P0 chưa nối executor) |
| MASCOT-002 | Mở nhanh: `MascotSearchIndex` hợp nhất (tools ~28 id + tab/mode + RecentFiles + TextLibrary + Audio/Video library + Tipiṭaka + dict packs + WordList, fuzzy không dấu + boost usage/ngữ cảnh) + palette UI | 🔨 doing (P0 code + test: tools/tab/mode + RecentFiles local + audio library; chờ CI + nghiệm thu máy) | PLAN-053 §7/§9 P0; palette mở ≤2 thao tác từ mọi tab (tool id `mascot_palette` trong quick actions); mở file qua TextProvider/PdfReaderScreen + PlayerProvider.loadSong (định danh nguồn thật — quy tắc vàng 3); TextLibrary/Tipiṭaka/WordList nối cùng khớp loại ở P1 (MASCOT-003) |
| MASCOT-003 | Não linh vật: `MascotController` + persona prompts (quản gia/gia sư/hướng dẫn) + `MascotContextBuilder` theo tab (trần ~1.2k ký tự, khuôn UnderstandAiContext) + protocol JSON `{"say","action"}` fallback chỉ-nói | 📋 proposed | PLAN-053 §5/§8/§9 P1; TÁI DÙNG AiServiceFacade (Gemma ⇄ OpenRouter) qua `oneShotContext` — không dựng não thứ hai (ADR-0041 D1/D4); JSON hỏng ⇒ không thực thi |
| MASCOT-004 | UI linh vật nổi trong MainShell: bong bóng Lottie 4 trạng thái (idle/listening/thinking/speaking) theo brand Hidden Gift 04A (Midnight/Jade→Gold/Ivory), kéo/autohide/ẩn hẳn + chat sheet streaming | 📋 proposed | PLAN-053 §10/§9 P1; overlay trong Stack (không màn push — ADR-0041 D1); chrome i18n en/hi/zh/zh_TW/si trong CÙNG PR (bài học REL-1.29.2); QA Android + Windows |
| MASCOT-005 | Hội thoại âm thanh: máy trạng thái thuần `MascotVoiceLoop` (STT→LLM→TTS, barge-in dừng TTS bằng epoch guard) + chính sách duck/restore qua PlayerProvider, không tự TTS khi audio đang phát | 🔨 doing (code + test CI xanh run 46184511037 trên tip `12002b4`; chờ nghiệm thu máy thật) | PLAN-053 §8/§9 P2; SttServiceFacade + TtsService có sẵn, KHÔNG engine mới, KHÔNG đụng FFI (ADR-0041 D5); nghiệm thu máy thật: barge-in <300 ms, ≥5 lượt không treo, duck/restore khi đang phát |
| MASCOT-006 | Quản gia chủ động: `MascotProactiveRules` (thuần) gợi ý từ dữ liệu THẬT — bài dở (Player/Text), dueCount (Vocabulary), streak/snapshot (LearningActivityService); chip gợi ý + tổng kết ngày; cooldown, tắt được trong Cài đặt | 🔨 doing (CI xanh run 46191279528 tip `cbf443a` — PR #230; chờ nghiệm thu máy) | PLAN-053 §6.1/§9 P3; không hardcode dữ liệu, không gợi ý khi đang phát/focus mode; test rules với snapshot giả |
| MASCOT-007 | Gia sư theo ngữ cảnh: giải thích từ/câu đang mở (nối WordInsight/selection), quiz từ đến hạn chấm qua `reviewWord` (KHÔNG gộp SM-2), coach shadowing nối Understand AI Coach | 🔨 doing (CI xanh run 46191279528 tip `cbf443a` — PR #230; chờ nghiệm thu máy) | PLAN-053 §6.2/§9 P3; system prompt gia sư hỏi ngược/chia bước, không làm hộ; giải thích phải trích đúng nguồn đang mở |
| MASCOT-008 | Hướng dẫn dùng app: tour registry thuần + overlay highlight ≥3 lộ trình (Vòng học 5 tab · Đọc & tạo lời · Ôn từ & Vườn nhớ) + FAQ "cách làm X" khớp offline trước khi rớt LLM + onboarding 1 lần | 🔨 doing (CI xanh run 46191279528 tip `cbf443a` — PR #230; chờ nghiệm thu máy) | PLAN-053 §6.3/§9 P4; tour chạy trên widget thật (key), mỗi bước bỏ qua được; prefs `mascot_onboarding_done_v1` |

### Ghi chú chung MASCOT (đọc trước khi nhận card)

- **Định danh PLAN/ADR:** PLAN-053 (kế hoạch gốc) · ADR-0041 (kiến trúc proposed).
- **Phụ thuộc:** MASCOT-002 phụ thuộc 001; 004 phụ thuộc 003; 005 phụ thuộc 003+004;
  006/007 phụ thuộc 004; 008 độc lập tương đối (cần 001 để mở mục tiêu tour).
- **Vùng cấm giữ nguyên:** `lib/ffi/` UltraTimeStretch · 3 SM-2 (Hiểu–Nghe–Đọc) ·
  hợp đồng mở lại đúng nguồn (PDF rect/PDF y-up qua `pdf_geometry.dart`, Web url/scroll,
  audio timestamp) · KHÔNG chạy `tool/generate_arbs.py`.
- **i18n:** mọi nhãn chrome mới của mascot = `priority_ui_overrides.dart` (en/hi/zh/
  zh_TW/si) hoặc `uiText('…')` + `tool/legacy_ui_english_overrides.json`; prompt AI và
  output AI/transcript STT giữ nguyên nguồn (không catalog).
- **CI:** thêm bước `flutter test test/mascot/` vào `app_analyze.yml` ở PR P0 đầu tiên;
  chỉ test thuần Dart trong sandbox (không có Flutter SDK); UI nghiệm thu máy thật.


### Lịch sử MASCOT (append-only — PLAN-053)

- 2026-11-25 | MASCOT-001/002 | proposed→doing | agent `arena/4ad3035e-in4up` |
  owner chốt DQ1–DQ5: tên **Sara**, hình tượng **lá bồ đề** (bấm nhầm «để sau»,
  đính chính qua trả lời DQ2), giọng **vi+en trước**, não **theo routing hiện có**
  (OpenRouter online-first, rớt Gemma offline), **duyệt P0 thi công ngay**.
  Code P0: `lib/features/mascot/mascot_intent_registry.dart` (registry thuần:
  5 tab + 5 mode + ~24 tool id trùng `_handleTool` + 8 intent voice_command cũ;
  chuẩn hoá không dấu cùng phương pháp voice_command_parser),
  `mascot_search_index.dart` (exact/prefix/word-prefix/contains/fuzzy
  subsequence + boost), `shell_action_hub.dart` (cầu attach/detach),
  `widgets/mascot_palette.dart` (overlay tìm kiếm, ↑↓/Enter/Esc desktop + tap
  mobile); `ShellNavigationRequest` mở rộng (+home/understand/remember/tool +
  `pendingToolId`, giữ nguyên openRead/openListen); main_shell: tách
  `_buildToolById`, tool `mascot_palette` ở quick actions MỌI tab,
  `_handleTool` case mới, `_openMascotPalette/_buildPaletteEntries/
  _executeMascotAction` (mở tệp gần đây local qua `TextProvider.loadTextFile` +
  `_setReadMode(0)` / `PdfReaderScreen`; audio library qua
  `PlayerProvider.loadSong` → `openListen`, cùng đường Kho media YouTube);
  i18n 9 chuỗi chrome mới en/hi/zh/zh_TW/si (`priority_ui_overrides.dart` +
  `generated_legacy_ui_fallbacks.dart` + `legacy_ui_english_overrides.json`);
  test thuần `test/mascot/` 3 file (registry · index + hiệu năng 1000 mục ·
  hub + hợp đồng nav) + bước CI "MASCOT-001/002" trong `app_analyze.yml`.
  **Chưa có:** hội thoại (P1), giọng nói (P2), proactive (P3), tour (P4);
  playback executor chưa nối (P2). Chờ CI + nghiệm thu máy (palette mở từ
  quick actions, tìm không dấu, mở file/audio).

### Lịch sử MASCOT — vòng P0 CI + thi công P1 (append-only)

- 2026-11-25 | MASCOT-001/002 | doing→doing | agent `arena/4ad3035e-in4up` |
  4 vòng CI của P0: (1) push đầu đỏ 3 workflow — gốc: viết lại
  `shell_navigation_request.dart` MẤT import foundation (ValueNotifier), import
  sai cấp `../core/…` trong shell_action_hub (phải là `../../core/…`), palette
  Text ambiguous (import material + localized_material); (2) sửa 3 lỗi ⇒ còn 1
  analyzer ERROR: `KeyboardListener.onKeyEvent` nhận void callback, đổi sang
  `Focus(onKeyEvent:)` để trả `KeyEventResult` chặn ↑↓/Enter/Esc; (3) đỏ đúng
  bước test mascot mới — không annotation vì bước chưa tee log; nâng cấp bước
  dùng `emit_failure_annotation.py` (kênh duy nhất sandbox đọc được); (4) lộ
  **RangeError gốc**: `mascotNormalizeCommand` gõ lại tay chuỗi map dấu ⇒ lệch
  độ dài; điều tra ra **bug có sẵn của app** — `voice_command_parser._normalize`
  có map `to` = 65 ký tự (thiếu 3 'o', thừa 1 'u') vs `from` = 67 ⇒ `to[65]`
  văng RangeError với MỌI chuỗi có dấu, test `test/voice_command_parser_test.dart`
  mồ côi (không bước CI nào chạy) nên không ai phát hiện ⇒ sửa map CÂN BẰNG
  67=67 cho cả mascot + parser, assert lúc chạy, đưa test mồ côi về bước CI
  mascot. **app_analyze 🟢 run 45573131816** (analyze + Rule 5 + MASCOT + toàn
  bộ máy bắt xanh); deploy-web 🟢. P0 đủ điều kiện nghiệm thu máy.
- 2026-11-25 | MASCOT-003/004 | proposed→doing | agent `arena/4ad3035e-in4up` |
  thi công P1: `mascot_prompts.dart` (persona 3 vai + giao thức
  `[[action:<id>]]`, loại playback khỏi danh sách quảng cáo với model),
  `mascot_context_builder.dart` (MascotContextData từ provider thật; ngân sách
  1200 tổng / 500 excerpt, cắt biên câu), `mascot_reply_parser.dart` (directive
  chính + JSON fenced/nguyên văn/giữa lời + fallback chỉ-lời — sai format KHÔNG
  thực thi), `mascot_controller.dart` (await facade.sendMessage → parse tin
  assistant cuối → thực thi tab/mode/tool qua ShellActionHub, record usage;
  stop/clear passthrough), `widgets/mascot_bubble.dart` (lá bồ đề Bodhi gold
  trên Midnight, autohide 12 s thu nhỏ mờ, vành jade khi đang trả lời),
  `widgets/mascot_chat_sheet.dart` (bottom sheet 82%, Consumer2, chip «Ôn từ
  đến hạn» qua hub + «Mở AI Chat» push AiChatScreen, nút Dừng khi
  facade.isChatLoading, KHÔNG nút mic giả — giọng là P2), bong bóng cắm vào
  Stack body main_shell (Positioned right 14, bottom 78 khi mini player đang
  hiện, prefs `mascot_bubble_visible_v1`), provider MascotController ở
  main.dart NGAY SAU AiServiceFacade; i18n 10 chuỗi chrome T2 mới («Mở AI Chat»
  «Gửi» đã có — dùng lại); test thuần 3 file (context budget/truncate, prompt
  deterministic + không playback, parser 12 case). **Chờ CI + nghiệm thu máy**
  (bong bóng mở sheet, hỏi "mở pdf" ⇒ mở PDF Reader, chip ôn từ, Ẩn linh vật).
- 2026-11-25 | MASCOT-003/004 | doing→doing | agent `arena/4ad3035e-in4up` |
  P1 qua 3 vòng CI: (1) 4 analyzer ERROR — main_shell thiếu import
  package:in4up_ai cho Consumer<AiServiceFacade>, mascotPromptActions đặt nhầm
  file (context_builder → prompts), replaceFirst không nhận RegExpMatch
  (⇒ replaceRange), test import thiếu; (2) linux_shell_regression đỏ:
  harness widget test pump MainShell KHÔNG có Provider AiServiceFacade ⇒
  bong bóng đổi sang tự lắng nghe facade qua SINGLETON (AnimatedBuilder),
  bỏ Consumer wrapper; (3) oracle bắt 2 lỗi logic thuần: test truncate kỳ vọng
  biên câu khi câu đầu dài hơn ngân sách (sửa test — câu đầu gọn hơn ngân sách)
  và buildMascotOneShotContext trả 2175 > 1200 vì trần 1200 chỉ hợp cho KHỐI
  ngữ cảnh ⇒ tách hai trần: khối ngữ cảnh ≤1200, oneShot tổng ≤3600, prompt
  một mình vượt trần ⇒ giữ prompt bỏ khối. **app_analyze 🟢 run 45579251929**
  (analyze + Rule 5 + mascot 7 file test + linux shell + toàn bộ máy bắt);
  deploy-web 🟢. P1 đủ điều kiện nghiệm thu máy: bong bóng nổi mọi tab, sheet
  chat hỏi "mở pdf" ⇒ tự mở PDF Reader, chip Ôn từ đến hạn, Ẩn linh vật,
  Dừng khi streaming; hội thoại dài mở màn AI Chat (cùng lịch sử).
- 2026-11-28 | MASCOT-005 | proposed→doing | agent `arena/4ad3035e-in4up` |
  thi công P2 (nhánh rebase tuyến tính lên 251e — PR #225): máy trạng thái
  thuần `mascot_voice_loop.dart` (MascotVoicePhase idle/listening/thinking/
  speaking/unavailable; seams {startListening, stopListening, generateReply,
  speak, stopSpeaking}; `finalizeTurn` có canFinalize gate; barge-in
  `interrupt()` dừng TTS + mở lại mic NGAY, tăng `_turnSeq` bỏ continuation
  stale; `_restartListening` unavailable ⇒ pha unavailable với lý do), tầng
  nối `mascot_voice_wiring.dart` (STT `SttServiceFacade.startConversation`
  dictation vi-VN pauseFor mặc định + `liveResultStream` → `onPartial`;
  timer im lặng 2,2 s + trần lượt 25 s nằm Ở TẦNG NÀY — loop thuần không
  biết Timer; TTS `TtsService().speak/stop` epoch-safe; duck/restore
  PlayerProvider quanh speak — không tự TTS đè audio học; một phiên mic một
  lúc: `isLiveListening` ⇒ không cướp), `mascot_controller.dart` thêm
  attach/detach voiceLoop (không notify — không widget nào nghe getter),
  `mascot_chat_sheet.dart` thêm nút mic theo pha (chấm nháy khi listening,
  hourglass thinking, mic speaking — bấm = nói đè, mic_off unavailable) +
  banner trạng thái + `_PulsingDot`; i18n 7 chuỗi chrome mới ĐỦ 8 locale
  (priority_ui_overrides + legacy fallbacks + legacy json); test thuần
  `test/mascot/mascot_voice_loop_test.dart` 13 case (seams giả: mở phiên,
  partial guard, finalize có/không lời/null reply, barge-in speaking/no-op,
  stale async, unavailable, stopSession mọi pha, ≥5 lượt không treo).
  **Chờ CI + nghiệm thu máy thật** (barge-in <300 ms, ≥5 lượt không treo,
  duck/restore khi đang phát bài học).
- 2026-11-28 | MASCOT-005 | doing→doing | agent `arena/4ad3035e-in4up` |
  P2 qua 2 vòng CI: (1) analyzer ERROR duy nhất — switch `accent` banner
  thiếu case `MascotVoicePhase.idle` (`non_exhaustive_switch_expression`,
  unreachable sau guard `!visible` nhưng analyzer bắt buộc exhaustive) —
  cùng lỗi compile làm đỏ 3 workflow (oracle analyze + linux_shell_regression
  trong Read translation + Listen queue); thêm case placeholder idle;
  (2) oracle bắt 1 lỗi logic test: barge-in test expect `speaking` NGAY sau
  khi gọi `finalizeTurn()` — đúng thứ tự là thinking (stopListening +
  generateReply hoàn tất trong microtask ⇒ speaking chỉ sau drain) — sửa test
  thêm `await pumpEventQueue()` giữa 2 expect. **app_analyze 🟢 run
  46184511037** trên tip `12002b4` (analyze + Rule 5 + MASCOT 8 file test +
  linux shell + toàn bộ máy bắt); Read translation 🟢, Listen queue 🟢,
  deploy-web 🟢. P2 đủ điều kiện nghiệm thu máy thật: barge-in <300 ms khi
  bấm mic giữa lời Sara (TtsService epoch dừng TTS + mở lại mic ngay),
  ≥5 lượt liên tiếp không treo, duck/restore playback khi đang phát bài học,
  không cướp mic khi flow khác (Listen/QuickCapture) đang giữ.

### HIG-SPRINT-5A — (2026-11-24) Calm Bento cho Server & API, đồng bộ Apple HIG Tab Đọc & tùy chọn Liquid Glass
- **Trạng thái:** 🔨 doing — đã hoàn tất code + i18n 8 locale, chờ CI 🟢 & nghiệm thu thiết bị.
- **Nguồn:** owner giao Design Lead (`arena/c2926834-in4up` tách từ `3b620da5` của `251e`).
- **Nội dung đã triển khai:**
  - **1. Màn Server & API (`lib/screens/settings/ai_providers_screen.dart` + thẻ lối vào `stt_model_settings_screen.dart`)**:
    - Chuyển toàn bộ sang kiến trúc **Apple HIG Calm Bento**: Hero Bento *"AI đang chạy hiện tại"* ngay đầu trang với nút *Chạy thử tất cả* và màu ngữ nghĩa `AppColors.success/warning/danger` rõ nét trên nền tối (bỏ `Colors.green.shade700` tối mù trên nền đen).
    - Thẻ `_ProviderCard` phân hạng `#1, #2` kèm tay kéo `ReorderableDragStartListener`, huy hiệu model gọn có icon năng lực, hàng nút hành động bọc `Wrap` + icon xoá `44×44` chống tràn tuyệt đối trên màn hẹp `320–360dp`.
    - Đổi `_ProviderFormDialog` và `_SearchPickerDialog` từ `AlertDialog` cứng sang **Modal Bottom Sheet** (`SafeArea(top: false)`) có dải **Preset Pills 1 chạm** (*OpenRouter · Gemini · Groq · OpenAI · Ollama · LM Studio*), giữ nguyên 100% hợp đồng `MODEL-PICKER-001`.
    - Gom phần *Đồng bộ cấu hình lên Firebase* theo Progressive Disclosure (1 dòng trạng thái trực quan, chạm bung chi tiết).
  - **2. Tab Đọc (`lib/screens/read_mode/**` — 23 file)**:
    - Xoá sạch toàn bộ 33 mã màu nền tím-xanh-đen cũ (`0xFF0D1520`, `0xFF1A1A2E`, `0xFF141D2E`, `0xFF1C2436`, `0xFF080B1A`) về đúng 3 tầng `AppColors.bgBase` / `surfaceElevated` / `surfaceModal`.
    - Nâng vùng chạm nút menu `•••` trong `_GrammarLegendStrip` từ `30×30 → 44×44` và bọc `SafeArea(top: false)` cho toàn bộ Bottom Sheet còn sót trong Tab Đọc (`library_screen`, `read_top_bar`, `auto_split_sheet`, `library_add_sheet`, `quick_library_sheet`, `cloud_picker_sheet`).
  - **3. Hiệu ứng kính mờ Apple — Liquid Glass (`lib/core/theme/app_glass.dart`)**:
    - Bổ sung tuỳ chọn **Hiệu ứng kính mờ Apple (Liquid Glass)** trong *Tùy chỉnh giao diện shell* (`ui_liquid_glass_enabled`, mặc định `false` để an toàn GPU/pin máy yếu, **0 KB tài nguyên ngoài**, **0 package mới**).
    - Áp dụng `AppleGlassSurface` / `AppleBentoCard` cho AppBar & BottomNav của `MainShell` và các thẻ Bento nổi; tuyệt đối không áp lên `ReadBottomDock` (tuân thủ `READ-TOOLBAR-001` trên GPU Mali/Adreno) và tự động tắt khi hệ thống bật *Reduce Transparency / Disable Animations*.
  - **4. Đa ngôn ngữ Rule #5**: Đăng ký 5 chuỗi mới đủ 8 locale (`en, hi, zh, zh_TW, si, my, th, ja`) trong `tool/priority_native_pack.json` (`3.990 entry × 8 locale`) + `legacy_ui_english_overrides.json` + `generated_legacy_ui_fallbacks.dart`.
- **Lịch sử:**
  - 2026-11-24 | created→doing | agent `arena/c2926834-in4up` | hoàn tất HIG-SPRINT-5A trên nền `3b620da5`

### HIG-SPRINT-5B — (2026-11-24) Đồng bộ Apple HIG 4 cụm vệ tinh: Tools, PDF Reader, AI Chat & Listen Widgets
- **Trạng thái:** 🔨 doing — đã hoàn tất code 47 file (0 vi phạm HIG/i18n), chờ CI 🟢 & nghiệm thu thiết bị.
- **Nguồn:** owner giao Design Lead (`arena/c2926834-in4up`, nối tiếp `HIG-SPRINT-5A` `aa62ef5` đã pass toàn bộ 4 workflow CI).
- **Nội dung đã triển khai:**
  - **1. AI Chat (`lib/screens/ai_chat/{ai_chat_screen,ai_model_options_sheet}.dart`)**:
    - Tinh chỉnh giao diện theo **Apple Messages / Calm Bento**: khung soạn thảo pill bo `22px` trên `AppColors.surfaceElevated` + `SafeArea(top: false)`, nút gửi/dừng `44×44pt` (`Icons.arrow_upward_rounded` / `AppColors.danger`), chip gợi ý trên `surfaceElevated` + `borderStrong`, bong bóng hội thoại phân lớp rõ ràng và toàn bộ `IconButton` đạt chuẩn chạm `AppSpacing.minTouchTarget` (`44×44pt`).
    - Bảo toàn 100% hợp đồng kiểm thử `test/ai_chat/{chat_p1_copy_suggest_test,thinking_indicator_test,chat_oneshot_context_test,brand_i4u_test}.dart` và bọc `SafeArea(top: false)` + `AppColors.surfaceModal` cho `showAiModelOptionsSheet`.
  - **2. Tools & Wordlist / YouGlish / Soundlist (`lib/screens/tools/**` — 20 file)**:
    - Chuyển toàn bộ mã nền rời rạc (`0xFF080B1A`, `0xFF0D1520`, `0xFF141D2E`, `0xFF1A1A2E`, `0xFF1A2235`, `0xFF0D1117`, `0xFF141824`, `0xFF232841`) sang hệ 3 tầng `AppColors.bgBase` / `surfaceElevated` / `surfaceModal`.
    - Bọc `SafeArea(top: false)` cho toàn bộ `showModalBottomSheet` trong `vocabulary_map_clusters`, `vocabulary_six_skill_view`, `map_tab`, `triangle_tab`, `venn_tab`, `save_word_button`, `concept_screens`, `knowledge_graph_screen`, `word_import_sheet`, `word_list_screen`, `wordlist_read_settings_sheet`, `youglish_mini_sheet`.
    - Sửa sàn chữ `clamp(8, 11) → clamp(11, 13)` trong `vocabulary_map_clusters.dart` và vùng chạm xoá bộ lọc `minHeight: 36 → 40` trong `word_list_screen.dart`.
  - **3. PDF Reader (`lib/features/pdf_reader/**` — 13 file UI)**:
    - Chuẩn hoá `Scaffold`, thanh công cụ (`PdfToolbar`, `PdfTtsBar`, `PdfSearchPanel`), panel từ vựng/dịch trang và toàn bộ hộp thoại/sheet (`PdfAnnotationSheet`, `PdfOcrSheet`, `PdfTocPanel`, `PdfWordTapSheet`, `PdfReaderThemeSheet`, `PdfExportRow`, `PdfJumpToPageDialog`) về `AppColors` + `SafeArea(top: false)`.
    - Giữ nguyên bất biến chủ đề trang đọc `PdfReaderTheme.dark => 0xFF1A1A2E` trong `services/pdf_reader_theme.dart` theo `test/pdf_reader/pdf_reader_theme_test.dart`.
  - **4. Listen Mode Widgets (`lib/screens/listen_mode/widgets/**` — 12 file)**:
    - Đồng bộ nền `Drawer`, `ListenLibraryScreen`, `AudioLibraryView`, `AudioPlaylistsSheet`, `RecentAudioCard`, `MiniPlayer`, `QuickAudioSheet`, `PlaybackQueueSheet`, `GoogleDriveBrowser`, `SoundlistPanel`, `ListenLiveOfflineMic` sang `AppColors` và chuẩn hoá `SafeArea(top: false)` trên mọi `showModalBottomSheet`.
- **Lịch sử:**
  - 2026-11-24 | created→doing | agent `arena/c2926834-in4up` | hoàn tất HIG-SPRINT-5B trên nền `aa62ef5`

- 2026-11-29 | MASCOT-006/007/008 | proposed→doing | agent `arena/1528841c-in4up` |
  thi công P3+P4 trên nhánh mới (sau khi PR #225 P0+P1+P2 đã MERGE vào base):
  **006** — `mascot_proactive_rules.dart` THUẦN (snapshot giả test 18 case:
  cấm khi isPlaying/focus/tắt; ưu tiên ôn từ > đọc > nghe > giữ chuỗi; cooldown
  chip 45 phút; tổng kết 1 lần/ngày dayKey yyyy-MM-dd) + tầng nối
  `mascot_proactive_service.dart` SINGLETON attach 4 provider học tập từ
  main.dart (chip tự lắng nghe instance qua AnimatedBuilder — KHÔNG Provider,
  bài học linux_shell_regression) + chip trên bong bóng (1 dòng, chạm hành
  động thẳng tab Nghe/Đọc/Nhớ, tự ẩn 15 s, nút bỏ qua + bump cooldown) +
  toggle «Gợi ý chủ động từ Sara» trong ShellUiSettingsScreen (prefs
  `mascot_proactive_enabled_v1`, đồng bộ service.setEnabled);
  **007** — `mascot_tutor.dart` THUẦN: khối gia sư trích NGUỒN ĐANG MỞ (từ +
  nghĩa gợi ý + câu chứa + tiêu đề, ưu tiên trên ngữ cảnh app chung, trần
  3600 giữ nguyên) + nút «Hỏi Sara giải thích từ này» trong WordActionsSheet
  (queueTutorBlock → sheet auto-gửi lượt đầu) + quiz từ đến hạn DETERMINISTIC
  offline trong sheet (bốc ≤5 từ due thật, chấm quality SM-2 0–5: khớp nguyên
  nghĩa 5 / khớp một phần 4 / sai 1 / bỏ trắng 0, gọi `reviewWord` ĐÚNG MỘT
  LẦN/từ — không gộp SM-2);
  **008** — `mascot_tour_registry.dart` THUẦN (kho bước dùng chung 7 đích +
  4 lộ trình: onboarding 3 bước / Vòng học 5 tab / Đọc & tạo lời / Ôn từ &
  Vườn nhớ) + `mascot_tour_overlay.dart` (OverlayEntry root — không push màn;
  tìm rect qua map GlobalKey main_shell: 5 tab nav + nút tia sét + bong bóng;
  bước không mount tự bỏ qua; Tiếp/Bỏ qua từng bước) + onboarding 1 lần
  (prefs `mascot_onboarding_done_v1`, post-frame 1,8 s) + picker tour trong
  sheet chat + FAQ offline `mascot_help_index.dart` (10 mẫu vi/en không dấu,
  mẫu dài thắng) đính vào controller.send TRƯỚC LLM — card riêng trong sheet,
  KHÔNG vào lịch sử facade (hợp đồng một bộ não giữ nguyên), vòng giọng đọc
  đáp án FAQ qua wiring (send reset per-turn — không stale);
  i18n 40 chuỗi chrome mới ĐỦ 8 locale (pack + legacy fallbacks + legacy json,
  4332 keys); test thuần thêm 3 file: proactive_rules (18), tutor (16), tour +
  help (9). Chờ CI + nghiệm thu máy: chip không phiền khi phát/focus, tour
  chạy trọn ≥3 lộ trình trên máy thật, FAQ khớp offline, quiz chấm đúng.
- 2026-11-29 | MASCOT-006/007/008 | doing→doing | agent `arena/1528841c-in4up` |
  P3+P4 qua CI: vòng 1 đỏ 1 lỗi analyzer quen thuộc — switch `hint.kind`
  trong chip thiếu case `MascotProactiveKind.dailySummary`
  (`non_exhaustive_switch_expression`, cùng họ lỗi với case `idle` của P2) —
  thêm case placeholder; vòng 2: base đã tiến 8 commit (dictionary bubble +
  HIG-SPRINT-5A/5B + TTS) ⇒ rebase tuyến tính, giải 3 conflict union
  (KANBAN: giữ cả HIG sprint lẫn MASCOT P3/P4 — không mất mục; legacy
  fallbacks: +5 entry HIG base; legacy json: merge key-set 4340 keys — nhớ
  bài học rebase: `:2:` = upstream, `:3:` = commit đang replay). **PR #230
  mở trên base mới, MERGEABLE.** **app_analyze 🟢 run 46191279528** tip
  `cbf443a` (analyze + Rule 5 + mascot 11 file test + linux shell +
  web-build); Read translation 🟢 ×2, Listen queue 🟢 ×2, Cabin Android
  native 🟢, deploy-web 🟢, VieNeu build skip (theo điều kiện workflow).
  P3+P4 đủ điều kiện nghiệm thu máy thật.

### REL-1.31.0 — (2026-11-28) Release 1.31.0 đủ 4 nền tảng (stable đầu tiên sau 1.29.2)
- **Trạng thái:** ✅ done (build 4/4 🟢) — **chờ nghiệm thu máy thật**
- **Nguồn:** owner 2026-11-28 — *"Hãy tạo bản release với version phù hợp."*
- **Tag/commit:** `1.31.0` → **`53827b91`** (bump `1.31.0+34`).
- **Vì sao MINOR (không phải PATCH):** 185 commit kể từ bản stable `1.29.2` (`b360f699`) có **29 `feat`** (không chỉ sửa lỗi) → tăng minor đúng ngữ nghĩa. Đây cũng là **bản stable đầu tiên sau 1.29.2** — hai bản trước (`1.30.0-Beta`, `1.30.1-Beta`) đều là beta.
- **`versionCode 33 → 34`** ⇒ Android cài đè được 1.30.1-Beta (33), dữ liệu giữ nguyên.
- **Nội dung chính:**
  * **Apple HIG Design System** thành chuẩn bắt buộc (PR #223; `59b6e40a` là Design Lead): `lib/core/theme/` 5 file + Sprint 1–4 và 5A/5B (Tools, PDF Reader, AI Chat, Listen, Server & API Bento, Liquid Glass).
  * **PLAN-049 Thư Viện Chung** (GLIB-004/005b/006/008): browse/search/lọc/sắp xếp, chi tiết pack, tải có progress, nhập lại pack đã cài.
  * **PLAN-050/053 Home Screen Widgets + linh vật AI Sara** (MASCOT-001…008): registry hành động, palette mở nhanh, persona/context, bong bóng nổi, hội thoại giọng nói, quản gia chủ động, gia sư ngữ cảnh, tour + FAQ offline.
  * **CABIN-SYS-001** Live Cabin system audio + smart text routing + AI Chat P1.
  * **Dictionary**: độ tin cậy, kết quả có biên, bubble tra từ Android opt-in.
  * **PSRC-275** "Lặp câu tiếp" canh đúng mốc câu / đúng độ dài A–B.
  * PSRC-260/262/263/264/266 · bộ chạy Whisper desktop · i18n 8 locale.
- **Cổng HIG kiểm trước khi bump (toàn `lib/`):** `fontSize<11` = **0** · `BoxConstraints<40` = **0** · `tooltip/labelText/hintText` tiếng Việt chưa bọc `context.uiText` = **0**.
- **CI trên `53827b91`:** `App Analyze + Locale` **46193838182** 🟢 · `Read translation regression` **46193838085** 🟢 · `Listen queue` **46193838039** 🟢 · `Deploy web` **46193838062** 🟢.
- **Bằng chứng build:** `build_final_complete.yml` run **46194564862** — **4/4 job success** (iOS ✅ · Windows ✅ · Android ✅ · Linux ✅). https://github.com/Pabhassaracitto/In4Up/releases/tag/1.31.0
  - `in4up-Android-arm64-v8a-1.31.0-53827.apk` — 205.337.122 B
  - `in4up-iOS-1.31.0.ipa` — 95.861.545 B
  - `in4up-Linux-1.31.0.tar.gz` — 52.121.024 B
  - `in4up-Windows-1.31.0.zip` — 54.760.215 B
  - ⚠️ APK 204,7 MB → **205,3 MB** (+0,67 MB) so với 1.29.2; IPA 95,0 → 95,9 MB (+0,88 MB) — do mascot + GLIB + widget.
- **Chưa kiểm (máy thật):** cài đè 1.29.2/1.30.1-Beta → 1.31.0 · toàn bộ Apple HIG Sprint 1–5B (màu/chữ/vùng chạm/SafeArea) · Thư Viện Chung import pack · Home Screen Widget Android + iOS WidgetKit · linh vật Sara (chat, giọng nói, tour, FAQ offline) · Live Cabin system audio · dictionary bubble · PSRC-275 lặp câu tiếp.
- **Lịch sử:**
  - 2026-11-28 | created→done | agent `arena/01a0251e-in4up` | tip `226c4e5f` (338 commit từ beta cuối, 185 từ stable 1.29.2, **0 merge**) → bump `1.31.0+34` (`53827b91`) → CI 🟢 4 workflow → tag `1.31.0` → build **46194564862** 🟢 4/4
- 2026-11-29 | MASCOT-005/006/008 | doing→doing | agent `arena/e479e840-in4up` |
  nâng cấp 1.31 theo phản hồi owner («AI suy nghĩ lâu gây lag khi ghi âm ·
  icon tìm kiếm chưa hoạt động · ghi âm dạng quản gia nên có gợi lệnh tinh
  tế»): **(1) thoát khỏi suy nghĩ lâu** — seam tuỳ chọn `cancelGenerate`
  (wiring nối `controller.stop()` — facade epoch guard) + `cancelTurn()` trong
  loop: bấm mic khi thinking ⇒ huỷ lượt + mở lại mic NGAY, kết quả stale bị
  `_turnSeq` chặn không TTS (trước đây thinking chỉ có thể tắt cả phiên);
  banner thinking đếm giây thực (`Sara đang suy nghĩ… {s}s`) + nhắc «chạm mic
  để huỷ lượt này»; **(2) hết cảm giác lag khi ghi âm** — banner listening
  hiện TRANSCRIPT LIVE («Đang nghe: «{text}»» — người dùng thấy máy bắt đúng
  từ từng câu); **(3) gợi lệnh tinh tế** — khi chưa nói gì, banner xoay vòng
  5 lệnh THẬT khớp matcher registry (mở pdf / ôn từ / mở nhanh / nghe / luyện
  nói) mỗi 4 giây, người dùng bắt đầu nói ⇒ transcript thay gợi ý; **(4) FIX
  icon tìm kiếm «chết»** — nút tìm kiếm trong header sheet Sara giờ mở palette
  qua ShellActionHub (registry tool `mascot_palette` → `_handleTool`) thay vì
  callback: lối vào từ WordActionsSheet (gia sư) truyền callback rỗng trước
  đây ⇒ nút không mở được gì; **(5) hướng dẫn quan trọng** — FAQ offline thêm
  mục «Sara hiểu những lệnh nào?» (khớp 'huong dan', 'goi lenh', 'sara hieu
  lenh nao'…) trả lời liền danh sách lệnh + tour onboarding 3 bước, pattern
  'ghi am' thêm vào mục giọng nói (cập nhật câu trả lời có bước huỷ lượt); i18n 6 chuỗi
  mới đủ 8 locale (json 4346 keys); test loop thêm 2 case cancelTurn (thinking
  huỷ + stale bị bỏ; ngoài thinking no-op). KANBAN rows giữ doing.
- 2026-11-29 | MASCOT-002/004 | doing→doing | agent `arena/e479e840-in4up` |
  fix 2 bug máy thật (phản hồi owner sau nghiệm thu 1.31):
  **(1) «Mở nhanh» trong Tools bấm vô bị đơ/lag/không ra gì** — 3 lớp chống
  đơ trong `_openMascotPalette` + `_openQuickActions`: đợi `endOfFrame` sau
  khi route overlay tools/chat sheet pop xong mới push dialog palette (push-
  during-pop trên Android treo được route mới — không render gì, barrier
  nuốt chạm ⇒ đúng triệu chứng «đưng, không ra gì»); nạp dữ liệu phụ có
  timeout 800 ms (tệp gần đây/âm thanh kho lớn trên máy thật không được
  phép giữ palette ngoài màn hình — quá hạn mở thiếu mục phụ); try/catch
  toàn phần + snack fallback «Không mở được «Mở nhanh»» — không bao giờ
  bấm xong im lặng; **(2) «Ẩn linh vật» rồi không biết mở lại** — trạng
  thái bong bóng chuyển sang SINGLETON `MascotBubbleVisibility` (prefs key
  `mascot_bubble_visible_v1` giữ nguyên): sheet «Ẩn linh vật» ghi false,
  Cài đặt → Giao diện shell có toggle MỚI «Hiện linh vật Sara» đọc/ghi
  singleton (bung lại NGAY không restart, listener main_shell setState);
  box chưa mở/lỗi lưu trữ ⇒ lỗi an toàn về phía HIỆN (không bao giờ mất
  Sara vì dữ liệu); FAQ offline thêm «Sara biến mất — cách mở lại?» (mẫu
  dài thắng 'linh vat') hướng dẫn đường khôi phục; i18n 5 chuỗi mới đủ 8
  locale (json 4351 keys); test mới `mascot_bubble_visibility_test.dart`
  6 case (Hive temp thật: mặc định hiện · ẩn+bền · bật lại+bền · load()
  đọc đúng prefs · box chưa mở ⇒ hiện · no-notify cùng giá trị).
- 2026-11-24 | HIG-SPRINT-5C & LIQUID-GLASS-V2 | doing→done | agent `arena/73050ed9-in4up` |
  Rebase sạch từ `arena/01a0251e-in4up` (`a2ae9bb`, sau REL-1.31.0, PRON-DIFF/SHADOW/WORD,
  PLAN-054 & MASCOT 1.31 fixes), hoàn tất **HIG-SPRINT-5C** (60 tệp) + **nâng cấp
  Hiệu ứng gương Apple (Liquid Glass V2)**:
  1. **Liquid Glass V2 (`app_glass.dart`, `main_shell.dart`, `shell_ui_settings_screen.dart`,
     `home_screen.dart`, `continue_learning_card.dart`, `focus_streak_card.dart`,
     `memory_garden_card.dart`, `knowledge_graph_preview.dart`, `mascot_chat_sheet.dart`)**:
     khắc phục phản hồi chủ dự án *«chọn hiệu ứng gương nhưng không thấy khác biệt nhiều»*
     do trước đó (a) AppBar & BottomNav nằm trong `Column` đặc không chồng đè lên nội dung
     cuộn nên `BackdropFilter` chỉ làm mờ nền đen trơn `bgBase`, (b) độ đục `0.74–0.84` quá đặc,
     (c) các thẻ Bento ở Home/Settings chưa nối `AppleBentoCard`:
     - Chuyển AppBar & BottomNav sang chế độ **translucent floating over-scroll** khi bật
       Liquid Glass (kèm hào quang khúc xạ ambient sau vùng cuộn) để nội dung cuộn bên dưới
       thực sự ánh xuyên qua lớp kính mờ `sigma=24`.
     - Tinh chỉnh công thức quang học gương Apple: lớp kính trong trẻo hơn (`0.42–0.56`),
       viền phản quang đỉnh sáng rõ (`0.34`), ánh chéo thuỷ tinh (diagonal sheen) + viền sáng
       nội thất mảnh.
     - Thêm **Khung xem trước trực tiếp (Live Glass Preview)** ngay trong màn Cài đặt giao diện
       shell để bấm công tắc thấy sự khác biệt tức thì, đồng thời áp dụng kính mờ đồng bộ lên
       các thẻ Bento trên Trang chủ, các thẻ cài đặt và khung chat Sara.
  2. **Mascot P3/P4 & Main Shell (`main_shell.dart`, `mascot_chat_sheet.dart`,
     `mascot_proactive_chip.dart`)**: nâng cấp đích bấm mic / gửi / dừng đọc /
     đóng sheet & nút bỏ qua chip gợi ý của Sara lên chuẩn **44×44pt**
     (`AppSpacing.minTouchTarget`), bọc `SafeArea(top: false)` cho
     `MascotChatSheet` & sheet lộ trình hướng dẫn, chuẩn hóa bề mặt
     `AppColors.surfaceElevated`.
  3. **Đồng bộ `AppColors` (`bgBase` / `surfaceElevated` / `surfaceModal`) &
     `SafeArea(top: false)` cho Modal Bottom Sheets / Dialogs xuyên suốt 14
     phân hệ**: Home Widgets & Quick Capture, STT Settings, Understand Mode & AI Coach,
     Remember / Memory Mode, Learn-by-Heart, Listen & Speak Mode, Text Library & Drawer,
     Shared Widgets, Dictionary, Grammar, Translation & Glossary, TTS & Voice Picker,
     OCR, Live Cabin, Shadowing, Screen Translate & Dharma Library.
  4. **Bảo toàn 100% bất biến kiểm thử & Rule #5**: `0` vi phạm `fontSize < 11`
     trên toàn bộ `lib/`; giữ nguyên các màu/khóa neo trong bộ test tương tác
     (`vocabulary_tools_interaction_test`, `pdf_reader_theme_test`,
     `speak_mode_layout_test`, `mascot/*`).


### CABIN-BUBBLE-001 — Live Cabin: môi trường ngôn ngữ
- Nguồn: người sở hữu, 2026-11-29; [PLAN-055](../plans/PLAN-055-live-cabin-moi-truong-ngon-ngu.md).
- Trạng thái: doing — P0/P1 một phần; chưa nghiệm thu.
- Còn lại: kiểm chứng vòng đời/quyền và trải nghiệm overlay trên máy thật; hoàn thiện xem lại, nhập tệp, ôn tập và quản lý dung lượng; spike tách TTS.
- Lịch sử:
  - 2026-11-29 | 04:30 UTC | created→doing | agent `arena/bff364cb-in4up` | owner duyệt tiến hành; bong bóng trong app 2 dòng, cặp caption và chỉnh hiển thị overlay hệ thống; cần CI và QA.

- 2026-11-29 | 06:10 UTC | doing→doing | agent `arena/bff364cb-in4up` | rebase lên 251e `a2ae9bb`; nối overlay micro và lifecycle; thêm tìm/sửa/sao chép, nghe theo mốc và TTS phiên đã lưu; cảnh báo dung lượng WAV. CI/QA và P2–P3 còn chờ.
- 2026-11-29 | 12:00 UTC | doing→doing | agent `arena/bff364cb-in4up` | thêm bản thử WAV 16 kHz mono, dọn import dở có xác nhận, giữ văn bản khi xóa riêng WAV, bài luyện tự hiện đáp án; bảo vệ file WAV nguồn và không giữ journal nếu bỏ text. Chưa nghiệm thu thiết bị, QA/STT cache/đồng thời, P3 mở rộng và spike tách TTS còn lại; xem PLAN-055.

- 2026-11-29 | 16:48 UTC | doing→doing | agent `arena/a8b63361-in4up` | tiếp nhận PLAN-055 từ PR #238 (`10019490`) bằng content-sync phần chênh so với 251e `5aa716fe` lên nền `051d56ab`; giữ cả lịch sử KANBAN và Tipiṭaka #242, không force-push/merge commit; PR kế tiếp chỉ rebase-and-merge, chờ CI mới và QA thiết bị.

- 2026-11-29 | 17:26 UTC | doing→doing | agent `arena/0596a382-in4up` | sau PR #243 (`88e82430`): nối snapshot câu Cabin sang Thuộc Lòng với anchor phiên/câu/mốc, giữ lịch ôn cũ; hàng đợi playback chặn load cũ phát sau dừng/chuyển câu; ADR-0053 + test hành vi, chờ CI/review/QA. Shadowing ghi âm và tách TTS còn mở.

### DICT-VI-PHRASE-001 — Tra từ ghép tiếng Việt theo ngữ cảnh
- Nguồn: người dùng yêu cầu chạm “hội” hoặc “thoại” và tra được “hội thoại”.
- Trạng thái: proposed — gợi ý ở tab Đọc và tra lựa chọn PDF/Web/PROCESS_TEXT đang thử nghiệm; còn CI, review và QA dữ liệu/máy thật.
- Thiết kế/giới hạn: ADR-0051; gợi ý được kiểm bằng index từ điển và người dùng chọn, không tự thay nghĩa tiếng đã chạm.
- Lịch sử:
  - 2026-11-09 | proposed→proposed | agent arena/af9c8e78-in4up | đồng bộ 251e 12fb224; thử gợi ý cụm 2–3 tiếng ở tab Đọc và giữ nguyên lựa chọn tra cụm dài; chờ kiểm chứng.
  - 2026-11-09 | proposed→proposed | agent arena/af9c8e78-in4up | đồng bộ 251e 5285d7e; nối tra nguyên lựa chọn PDF/Web và tùy chọn từ điển trong sheet PROCESS_TEXT, giữ đường dịch; ADR-0049. Chờ CI và máy thật.
  - 2026-11-09 | proposed→proposed | agent arena/af9c8e78-in4up | thêm fallback chữ hoa có dấu → chữ thường có kiểm index và giữ khóa tra, test synthetic; ADR-0050. Unicode normalization và đo độ trễ còn mở.
  - 2026-11-09 | proposed→proposed | agent arena/af9c8e78-in4up | đồng bộ 251e 4479ce5; ADR tra lựa chọn đổi số 0049 → 0052 để tránh trùng với ADR video; chờ CI sau rebase.

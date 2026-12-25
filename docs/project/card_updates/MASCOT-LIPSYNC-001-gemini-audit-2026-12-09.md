# MASCOT-LIPSYNC-001 — Khớp miệng song ngữ, prosody & X-Ray giải phẫu (audit Gemini)

Status: **doing — code & toàn bộ CI test xanh tại `6539d1c` (PR #339 `MERGEABLE`); chờ cổng `251e` hợp nhánh + chạy lại README stats (`HQ-001`) & device QA trước khi đóng thẻ**.
Decision: [ADR-0100](../../adr/0100-mascot-articulatory-accuracy-bilingual-prosody-and-xray-anatomy.md)
+ khảo sát [design/lipsync/KHAO_SAT_KHOP_MIENG_2026-12-09.md](../../../design/lipsync/KHAO_SAT_KHOP_MIENG_2026-12-09.md).
Nhánh: `arena/ec1978f1-in4up` → cổng tích hợp `arena/01a0251e-in4up`.
Nguồn sự thật 6 diện mạo (gồm Mitta áo trắng): `mascot_skin_preference.dart`.

## Phạm vi đã cài (D1–D8)

- **D1 — `i4u.viseme.v1` mở rộng tương thích:** `VisemeEvent` thêm `wordIndex`,
  `phonemeIndex`, `stress`, `labialized`, `glide`, `voiced` + `eventIndexAt`;
  `ArticulatoryMeta`, `VowelLength`, `TonguePlace`, `ProsodicStress`. JSON cũ vẫn
  đọc được; `sil` luôn xoá `wordIndex`/`phonemeIndex` để không giữ nhãn từ cũ.
- **D2 — Brand & router song ngữ từng từ:** `SpeechBrandLexicon` (pure Dart) làm
  một nguồn cho TTS (`speechTextFor`, sau `speechTextForTts`, chỉ bản đọc — hiển
  thị giữ `In4Up`), lip-sync và ASR (`IN4UV`, `in-4-up`, `in 4 u` → `In4Up`, tuyệt
  đối không đánh vần `I-N-4-U-V`). EN brand `/ˈɪn fɔːr ˈʌp/`, VI `In bốn áp`.
  `BilingualLipSyncMapper` định tuyến từng token EN/VI/brand/số theo ngữ cảnh vế;
  `EnglishCoreLexicon` + G2P, nguyên âm đôi có `glide:true`, không chèn `sil`
  giữa từ. `PhonemeAnalyzer.normalizeEnglishToken` gỡ ngoặc cong biên trước cổng
  phi ASCII (`“Don’t!” → don't`), gập Latin-1 (`café → cafe`), từ chối `tạo/một/bài`
  thay vì xoá dấu thành âm tiếng Anh sai.
- **D3 — Ngữ âm Bắc:** `d/gi → [z] (SS)`, `đ → [ɗ] (DD)`, `r → [ʐ]`, `nh/[c]`
  ngạc cứng, `th → [tʰ]` (lợi, không nhầm `[θ]` giữa răng), labial hoá `-ng/-c`
  sau `u/ô/o`. `expandGlides:false` giữ nguyên hành vi cũ; router bật `true`
  (`tạo → [dd,aa,ou]`, `tiếng → [dd,ih,e,kk]`, `uyê/uya` có onglide `[w]`, `ie/ye/uo`
  không dấu khớp bản có dấu).
- **D4 — Rig theo IPA + C¹ co-articulation:** `refineRigForPhoneme` phân biệt
  `i/ɪ`, `u/ʊ`, `o/ɔ`, `æ/ɛ/ə/ɯ`, stress và labial hoá; `coarticulateTimelineRig`
  làm mượt C¹ trên cả 7 kênh với cửa sổ `≤0.45×dur`, nhìn trước tròn môi qua phụ
  âm `≤90 ms`, cung nguyên âm và cổng năng lượng (`AA` gần im → hàm hạ).
- **D5 — Prosody, neo từ & clock:** dấu câu phân tầng (phẩy 150 / chấm phẩy 190 /
  xuống dòng 220 / hết câu 250 / đổi ngôn ngữ 85 ms, trần 300 ms), media pad
  36+52 ms, warp ngoài `[0.85, 1.30]`, neo từ tính **sau** `Coarticulator.apply`.
  `LipSyncClock` sub-frame 24 ms, ease 35%/70%, hard-snap `>120 ms`, trần ngoại suy
  240 ms, tích lũy phần lẻ `0.65×/1.25×`, remap khi đổi tốc độ `>20 ms`, pause giữ
  nguyên rig; timer sub-frame chỉ chạy sau mốc phần cứng đầu tiên và tự ngắt quá
  đuôi. `TtsLipSyncCoordinator` hiện getter chính xác `currentWord`,
  `currentSpokenText`, `currentWordIndex`, `currentPhonemeIndex`, `currentStress[Level]`,
  `currentTokenLocale`, `currentIpa`; brand dùng cùng quy tắc locale với TTS.
  Tốc độ mượn tạm được trả sau `awaitLineFinished()` + generation guard; unduck
  chờ kết thúc câu thật.
- **D6 — Lưới chân dung, mày, chớp mắt & settle:** hai khóe môi đối xứng trên cả
  6 skin (`buildSymmetricAperturePath` Catmull–Rom → cubic Bézier, spline đi qua
  đủ 2 khóe kể cả khi có `pad`), môi trên `upperPhiltrumFollow=0.18` /
  `upperVermilionFollow=0.72`, mày bất đối xứng `≤1.02 / ≥0.98` và không hạ khi
  chớp mắt, mọi mood kẹp `|tilt| ≤ 0.024 rad`, `0.995 ≤ scale ≤ 1.010`. Settle
  `≤220 ms` (stage) / `≤200 ms` (avatar). `SaraIdleBlinkDriver`: Timer MỘT LẦN
  3.6–6.0 s (tách nhịp theo skin), xung 65+105 ms, 0 Ticker khi nghỉ, chỉ khi
  `size ≥ 76 dp`, tôn trọng `disableAnimations`/lifecycle/đổi skin/dispose.
- **D7 — Giải phẫu mặt cắt dọc (X-Ray) & nội khoang chính diện:**
  `SagittalOralGeometry` thuần Dart hướng phải: hàm dưới xoay quanh TMJ, răng dưới
  không xuyên răng trên, lưỡi không xuyên ngạc cứng, cổng mũi hạ lưỡi gà; phân biệt
  `[θ]` vs `[tʰ]`, T/D/N/L lợi (`/l/` hạ phiến sau đầu), `[ɹ]` bầu/cuộn không chạm
  ngạc, `[s]/[ʃ]` máng xì, `[k]/[g]` ranh ngạc, `[ŋ]` gặp vòm hạ, `[ɲ]/[c]` ngạc
  cứng. `SaraArticulatoryPainter` vẽ nội khoang theo `OralMannerProfile` cả khi có
  lưới chân dung lẫn fallback; painter không vẽ text và sở hữu 0 Ticker.
- **D8 — UI & hồi quy:** `SaraLiveStageSheet` (front + X-Ray cùng viseme/meta, IPA
  badge, generation guard, mượn/trả tốc độ an toàn), `MascotChatSheet` (giữ nhãn
  hero 220 ms đồng bộ khép miệng, truyền `language` khi đọc tin nhắn), scrubber
  theo `currentPhonemeIndex` chính xác (`các`: âm thứ 3 hiển thị `kk · 3/3`),
  prompt mascot nói rõ quy tắc đọc `In4Up`. Tái sử dụng `context.uiText`, không
  sinh ARB mới.

Ngoài phạm vi (không chạm): `lib/ffi/`, SM-2, Evidence, GOP, Rive/3D, ngữ âm Nam,
`EdgeTtsEngine.buildSsml` (vẫn một `<voice><prosody>`), ARB, `pubspec.yaml`,
`README*` và `KANBAN*`.

## Tests & cổng kiểm tra

- Test thêm/sửa: `test/mascot/lipsync/bilingual_articulatory_test.dart`,
  `prosody_clock_d5_test.dart`, **`sagittal_mesh_d6_d7_test.dart`** (mới: 15 viseme
  × 5 mức hàm, TMJ đơn điệu, điểm tiếp xúc từng nhóm âm EN/VI, đối xứng 6 skin,
  spline khóe môi có `pad`, `0.18/0.72`, mày/blink/tilt/scale, `uyê/khuya/tieng/nghien/uong`,
  front+X-Ray 15 viseme, `shouldRepaint` theo meta, one-shot blink `size≥76` vs
  `<76`/`disableAnimations`, scrubber `kk · 3/3`, avatar settle + `pumpAndSettle`).
- Không có Flutter/Dart SDK trong sandbox ⇒ **không** tuyên bố chạy `flutter test`
  hay `flutter analyze` tại máy; CI là nguồn kiểm chứng biên dịch/test. Tại chỗ đã
  chạy: kiểm tra ngoặc/import tương đối + guard const-assert/raw-regex/nullable,
  `tool/design_lint.py`, `tool/dart_glass_lint.py` (1121 file, 0 lỗi),
  `gen_tab_palette.py --check`, `gen_design_preview.py --check` — đều exit 0.
- `scripts/check_commit_ready.py`: lint kính & priority i18n pack OK; chỉ FAIL ở
  mục **số liệu README** thuộc cổng tích hợp (xem `HQ-001`).
- Lịch sử CI nhánh (run → kết quả):
  - `5eec751` ([48319386213](https://github.com/Pabhassaracitto/In4Up/actions/runs/48319386213)):
    `Analyze full app` xanh; `MASCOT-001/002` lộ 6 lỗi (timer sub-frame cuối câu,
    `gh+a`, cửa sổ probe `/k/→/u/`, kỳ vọng surface `IN4UV`, chuỗi test `'đa'`,
    trim ngoặc cong trước non-ASCII guard).
  - `ae03cbe` ([48322439089](https://github.com/Pabhassaracitto/In4Up/actions/runs/48322439089)):
    lỗi biên dịch thiếu import `viseme_event.dart` trong live sheet, const-assert
    `corners.length`, `ArticulatoryRig7` thiếu 5 kênh required trong test mới.
  - `e0279db` ([48323465982](https://github.com/Pabhassaracitto/In4Up/actions/runs/48323465982)):
    `review-audio-regressions`, `build`, `web-build-validation`, `Test hoà sắc`,
    `knowledge-`, `mlkit-language-`, `around-me-native`, `vocabulary-tools` và các
    shard listen/karaoke/shadowing xanh; analyze chỉ còn 5 kênh `ArticulatoryRig7`
    + `coord.timeline` nullable ở test D6/D7 (đã vá ở `cde4997`/`b49e83a`).
  - `b49e83a` ([48326864077](https://github.com/Pabhassaracitto/In4Up/actions/runs/48326864077))
    & `00d2626` ([48351162563](https://github.com/Pabhassaracitto/In4Up/actions/runs/48351162563)):
    `Analyze full app` xanh; `MASCOT-001/002` qua 407/409 (toàn bộ D7 sagittal, D6 mesh/
    blink/settle, prosody/clock/VI/stage qua). `reason:` trên `00d2626` chỉ đúng 2 gốc:
    (a) `_collapseSpokenBrandPhrases` trả chính `input` khi `<3` token rồi bị
    `raws..clear()..addAll(mergedRaws)` xoá trùng tham chiếu ⇒ mọi câu 1–2 từ rỗng;
    (b) `_latin1Fold` gập `'à'→'a'` biến `'bài'→'bai'` trước cổng chặn VI. Đã vá cả hai
    + thêm test khoá 1–2 token VI/EN và `bài/mẹ/tòa` vs `café/naïve`.
  - `5bbd430` ([48355725970](https://github.com/Pabhassaracitto/In4Up/actions/runs/48355725970))
    → `0a57e52` / `89b5005` ([48359491784](https://github.com/Pabhassaracitto/In4Up/actions/runs/48359491784)):
    `bilingual_articulatory_test` xanh hoàn toàn; MASCOT qua 410/411. Ca scrubber còn lại
    đã qua cả `currentPhonemeIndex == 2`, `kk · 3/3`, không còn `kk · 1/3` sau khi đặt
    mốc phần cứng lệch trái theo `kNaturalVisualLeadMs` (+42 ms) trước drift dương của
    `Stopwatch` thật; lỗi cuối chỉ là `!timersPending` vì `_subFrameTimer` ngoài widget
    tree chỉ bị hủy trong `addTearDown` (chạy SAU invariant của `testWidgets`) → vá bằng
    `coord.stop()` + unmount stage ngay cuối thân test.
  - Đã merge cổng `bbfe36f` tại `caf1d5b`: kế thừa vá thật `IMPORT-MODELS-001`
    (`3a31007`, `3d67881`, `122ec52`) và `vocab_quick_save_forms_test` (`a748101`);
    `AGENT-SYNC.md` theo bảng 7 cột mới của cổng (chỉ thêm 1 dòng của nhánh này);
    PR #339 `MERGEABLE`. Số đo README read-only hậu-merge: lib `1121` / `472,919`,
    test `571`, ADR `125`, KANBAN `309 {30/155/119/5}` (`HQ-001`).
  - **`6539d1c` — XANH toàn bộ oracle code/test**:
    [push 48367511305](https://github.com/Pabhassaracitto/In4Up/actions/runs/48367511305)
    & [PR 48367533361](https://github.com/Pabhassaracitto/In4Up/actions/runs/48367533361)
    (`analyze-and-locale-test` `completed/success` cả hai: `Analyze full app`,
    `Read IPA`, `MASCOT-001/002` 411/411, `ASR routing (IMPORT-MODELS-001)`,
    `Rule 5`, `TTS`, `LHB`, `AVTOOL`, …); `vocabulary-form-regressions`,
    `review-audio-regressions`, `build`, `Test hoà sắc (flutter)`,
    `web-build-validation`, `android-resolver-compile`, `around-me-native`,
    `knowledge-regressions`, `mlkit-language-regressions`, `vocabulary-tools`,
    `read-translation-regressions` và toàn bộ shard `test (...)` đều `success`.
    Chỉ còn `Design guard` (`Bảng màu & token`, runs
    [48367511360](https://github.com/Pabhassaracitto/In4Up/actions/runs/48367511360) /
    [48367532933](https://github.com/Pabhassaracitto/In4Up/actions/runs/48367532933))
    và `Docs stats guard` (`guard`,
    [48367533147](https://github.com/Pabhassaracitto/In4Up/actions/runs/48367533147))
    đỏ cùng một bước `Check README stats` thuộc cổng `251e`.

## Đỏ ngoài phạm vi slice — trạng thái tại `6539d1c`

1. **`ASR routing + import detection test (IMPORT-MODELS-001)` — ĐÃ XANH** trên
   `6539d1c`: trước đó đỏ nền trên cổng `a120ff17` / `3a310070` (runs
   `48305878117`, `48311952659`, `48317267178`); cổng đã vá thật tại `3a31007`,
   `3d67881`, `122ec52` và nhánh này kế thừa qua merge `bbfe36f` (`caf1d5b`).
2. **`vocabulary-form-regressions` — ĐÃ XANH** trên `6539d1c`: 2 ca
   `vocab_quick_save_forms_test` (`Bad state: No element` tại dòng 22 do `ListView`
   không dựng widget ngoài viewport) đã được cổng vá tại `a748101`, kế thừa qua
   cùng merge `bbfe36f`.
3. **`Design guard` (`Bảng màu & token`) & `Docs stats guard` (`guard`) — CÒN ĐỎ
   DUY NHẤT ở `Check README stats`**: số đo read-only hậu-merge `caf1d5b`/`6539d1c`:
   version `1.38.0+43`, arb `26`, `app_en` `656`, lib `1121` file / `472,919` dòng
   (`472.919`), test `571` file, features `31`, ADR `125`, plans `61`, native
   `7822`, workflows `18`, KANBAN `309` (`proposed:30, done:155, doing:119,
   blocked:5`); README đang thiếu `**1121**`, `**472,919**` / `**472.919**`,
   `**571**`, `**125**`, `**665 files**` / `**665 file**`. `dart_glass_lint`
   (1121 file) & pack i18n (4865 entry) đều OK. Cổng `251e` chạy lại
   `tool/refresh_readme_stats.py` **sau khi hợp nhánh** theo `HQ-001`.

## Device QA & review còn mở (bắt buộc trước khi đóng thẻ)

- Android/iOS thật: đối chiếu hình chụp trước/sau cả **6 diện mạo** (nhất là Mitta
  áo trắng) ở `AA`, `OU`, `E`, `PP`, `FF`, `TH` chế độ chính diện lẫn X-Ray;
  text scale 200%, `disableAnimations`, nền ↔ tiền cảnh (hủy chớp mắt nhàn rỗi).
- Đồng bộ thật với `EdgeTts` / ExoPlayer `positionStream` ở `0.65×`, `1.0×`,
  `1.25×`: nghỉ dấu câu, đổi ngôn ngữ giữa câu, barge-in ≤60 ms, unduck sau khi câu
  kết thúc thật, không rò Timer/Ticker khi tắt hình hoặc đóng sheet giữa chừng.
- Nghe thử brand `In4Up` trên engine EN (`In four Up`) và VI (`In bốn áp`), cùng
  câu lệnh ASR nói tên app (`IN4UV`/`in 4 u`) vẫn vào đúng intent.
- Review code/ADR-0100 và nghiệm thu cổng `251e` trước khi chuyển trạng thái done.

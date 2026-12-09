# Bàn giao MASCOT-LIPSYNC-001 — 2026-12-09

Nhánh: `arena/ec1978f1-in4up` → base: `arena/01a0251e-in4up` (đã merge cổng tới `bbfe36f` tại `caf1d5b`; PR **#339** `MERGEABLE`).
Quyết định: `docs/adr/0100-mascot-articulatory-accuracy-bilingual-prosody-and-xray-anatomy.md`.
Khảo sát trước/sau & bản đồ 6 skin: `design/lipsync/KHAO_SAT_KHOP_MIENG_2026-12-09.md`.
Thẻ cập nhật chi tiết + CI/device-QA:
`docs/project/card_updates/MASCOT-LIPSYNC-001-gemini-audit-2026-12-09.md`.
Yêu cầu gửi cổng `251e`:
`docs/handoff/HQ-001-refresh-readme-stats-sau-merge-mascot-lipsync.md`.

## 1. Đã thay đổi theo lớp

| Lát cắt | File trọng tâm | Điểm chốt |
| --- | --- | --- |
| D1 schema | `lipsync/domain/viseme_event.dart` | Additive `wordIndex`, `phonemeIndex`, `stress`, `labialized`, `glide`, `voiced`; `sil` xoá nhãn; JSON cũ tương thích |
| D2 brand & router | `core/language/speech_brand_lexicon.dart`, `bilingual_lip_sync_mapper.dart`, `english_core_lexicon.dart`, `tts_service.dart`, `mascot_voice_wiring.dart`, `phoneme_analyzer.dart` | Một nguồn brand: TTS đọc `In four Up` / `In bốn áp`, UI giữ `In4Up`, ASR gập `IN4UV`/`in 4 u`; định tuyến EN/VI từng token; không chèn `sil` giữa từ; G2P giữ `don't`, gập `café`, từ chối VI có dấu |
| D3 VI Bắc | `vi_syllable_phoneme_mapper.dart` | `d/gi→[z]`, `đ→[ɗ]`, `th→[tʰ]` (không nhầm `[θ]`), labial hoá `-ng/-c`; `expandGlides:false` mặc định, router bật `true` + `uyê` `[w]` & `ie/ye/uo` không dấu |
| D4 rig & C¹ | `articulatory_rig.dart`, `sara_expressive_rig.dart`, `coarticulator.dart` | Rig tinh chỉnh theo IPA/stress/labial hoá; `coarticulateTimelineRig` C¹ 7 kênh, cửa sổ `≤0.45×dur`, nhìn trước tròn môi `≤90 ms`, cổng năng lượng |
| D5 prosody & clock | `tiered_timing_engine.dart`, `lip_sync_clock.dart`, `tts_lip_sync_coordinator.dart`, `sara_live_stage_sheet.dart`, `mascot_chat_sheet.dart` | Nghỉ phân tầng + nghỉ đổi ngôn ngữ 85 ms; neo từ sau coarticulation; clock sub-frame 24 ms + tích lũy `0.65×`; getter index/stress/locale/IPA chính xác; trả tốc độ & unduck sau `awaitLineFinished()` + gen guard |
| D6 lưới & nhịp nghỉ | `sara_portrait_mesh.dart`, `sara_idle_blink_driver.dart`, `sara_lip_sync_stage.dart`, `mascot_avatar.dart` | Khóe môi đối xứng 6 skin + spline qua đủ 2 khóe; môi trên `0.18/0.72`; mày `1.02/0.98`, không hạ khi chớp; tilt `≤0.024 rad`, scale `≤1.010`; settle `≤220/200 ms`; chớp Timer một lần 3.6–6.0 s chỉ `size≥76 dp`, 0 Ticker nghỉ |
| D7 giải phẫu | `sagittal_oral_geometry.dart`, `sara_articulatory_painter.dart` | Mặt cắt hướng phải quanh TMJ, không xuyên răng/ngạc; đúng tiếp xúc `[θ]/[tʰ]/t,d,n,l/ɹ/s,ʃ/k,g/ŋ/ɲ,c`; nội khoang chính diện theo manner; painter 0 text, 0 Ticker |
| D8 hồi quy & prompt | `test/mascot/lipsync/{bilingual_articulatory,prosody_clock_d5,sagittal_mesh_d6_d7}_test.dart`, `mascot_prompts.dart` | Bao phủ brand EN/VI + ASR surface `IN4UV`, contraction/Latin-1/VI guard, C¹/clock/prosody/neo từ, 15 viseme × 5 hàm, 6 skin, X-Ray, blink & scrubber `kk · 3/3` |

## 2. Bất biến & giới hạn đã giữ

- `mascot_skin_preference.dart` (6 diện mạo) là nguồn landmark duy nhất — không sửa
  landmark skin và không lấy hằng số mắt cũ trong `design/lipsync/warp_sim.py`.
- `EdgeTtsEngine.buildSsml` giữ một `<voice><prosody>`; mở rộng brand chỉ ở lớp văn
  bản chính tả cho TTS (`speechTextFor` sau `speechTextForTts`), không chèn SSML thủ công.
- `TtsService` là singleton khởi tạo trong constructor; test logic thuần không new
  `TtsService()` trần.
- Ngưỡng khoá cũ giữ nguyên: mesh `aa/ou/e/pp`, `AA→PP→OU` liên tục tại `119→121 ms`,
  cổng năng lượng `AA`, `smoothArticulatoryRigDt` 16 ms ≡ 2×8 ms (`<0.005`), WAV đuôi
  im `jaw<0.18`, 0 Ticker nhàn rỗi + `pumpAndSettle` hoàn tất, Golden-40 A1 median
  `≤45`/p95 `≤90 ms`, A2 p95 `≤120 ms`; `expandGlides:false` giữ `nghiêng→[kk,ih,kk]`.
- Không chạm `lib/ffi/`, SM-2, Evidence, GOP, Rive/3D, ngữ âm Nam, ARB, `pubspec`,
  `README*`, `KANBAN*`. UI dùng lại `uiText`, `fontSize ≥ 11`, target `≥40/44 dp`,
  `SafeArea(top:false)`.

## 3. Kiểm chứng & việc còn mở

- Sandbox không có Flutter/Dart SDK: mọi kết luận biên dịch/test lấy từ GitHub Actions
  (xem URL từng run trong `card_updates`). Tại chỗ: delimiter/import/const/raw-regex/
  nullable guard, `design_lint`, `dart_glass_lint`, `gen_tab_palette --check`,
  `gen_design_preview --check` đều pass; `check_commit_ready.py` chỉ đỏ mục README stats
  thuộc cổng (số đo chi tiết ở `HQ-001`).
- **CI tại `6539d1c` đã XANH toàn bộ oracle code/test** (push `48367511305`,
  PR `48367533361`): `Analyze full app`, `Read IPA`, `MASCOT-001/002` 411/411,
  `ASR routing (IMPORT-MODELS-001)`, `vocabulary-form-regressions`, `build`,
  `Test hoà sắc`, `web-build-validation`, `review-audio-regressions` và mọi shard
  test đều `success` (đã kế thừa vá cổng `3a31007`/`122ec52` & `a748101` qua
  merge `bbfe36f`). Chỉ còn `Design guard` & `Docs stats guard` đỏ cùng bước
  `Check README stats` thuộc cổng `251e` (`HQ-001`).
- Chưa đóng thẻ cho tới khi: cổng `251e` hợp PR #339 + chạy lại
  `refresh_readme_stats.py`, và QA thiết bị thật 6 skin (front & X-Ray),
  `0.65×/1.25×` với audio thật, nền↔tiền cảnh, text 200%, `disableAnimations`,
  nghe thử `In4Up` EN/VI & lệnh ASR tên app.

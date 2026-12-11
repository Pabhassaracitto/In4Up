# PLAN-062 — Khẩu hình Sara (Lip-Sync): từ Spec V6-MAX tới triển khai

> **Nguồn quyết định:** Hội đồng AI V6-MAX (`v1.0-MAX`, **94/100, 0 lỗi High**,
> D1–D8 D-LOCKED). Prompt hội đồng: `docs/prompts/PROMPT_COUNCIL_I4U_MASCOT_LIPSYNC.md`.
> **Kết luận rà soát (2026-11-30):** Đủ điều kiện dừng theo protocol B.7
> (≥85 + 0 High) — **KHÔNG cần thêm vòng hội đồng**. Tiến hành theo thứ tự
> **S0 (audit) → P0 (core) → P1 (mic + 3D)**. Mọi giả định chưa đo trong V6
> đã khóa vào cổng kiểm định `LS-S0-1` / `LS-P0-6` / `LS-P1-2` kèm fallback
> tất định — không bịa số đo trước khi chạy code.

## 0. Đã khóa (không bàn lại)

| ID | Quyết định |
|---|---|
| D1 | Schema `i4u.viseme.v1`: 15 Oculus IDs + `ArticulatoryMeta` → 7 kênh `J,R,S,P,T,N,K` |
| D2 | Timing 4 tầng (`sidecar_verified`, `pcm_anchored` A1/A2, `word_boundary`, `clause_illustrative` + Scrubber) qua `TtsLipSyncCapability` + `LipSyncClock` |
| D3 | Renderer 3 lớp: `R0-Lottie` → `R0-Vector` (P0, 0 MB, 0 plugin mới) → `R1-3D` (P1 sau spike); Amend ADR-0041 D7 |
| D4 | Không bundle Rhubarb; CLI `tools/gen_viseme_sidecar.dart` cho VI & EN |
| D5 | P0 dùng `R0-Vector` tự chủ; P1 model `sara_bodhi_v1.glb` nội bộ/CC0; loại VRoid/Avaturn/Sketchfab |
| D6 | GLB: **0 byte lúc bootstrap**; user bật 3D mới tải (Wi-Fi tải / 4G hỏi / Offline dùng R0); qua `OfflineModelGate` |
| D7 | P0 = TTS (Đọc/Chat/Luyện/Bài học); P1 Mic = cue VAD + replay khẩu hình mẫu (ADR-0047); GOP tách ADR riêng |
| D8 | Cổng cha `mascot_bubble_visible_v1` + 3 công tắc (Đọc `false`, Chat `true`, Luyện `true`); Inline Docked Slot 0 px che trang; tắt hình không tắt tiếng |

## 1. S0 — Audit trên repo (làm TRƯỚC khi code P0) — ✅ XONG 2026-11-30

Chi tiết: [`PLAN-062-S0-audit.md`](PLAN-062-S0-audit.md).

- [x] **LS-S0-1a — ADR:** Số ADR lớn nhất sau rebase `251e` là **0064** (`0064-unified-sara-jade-glass.md`) ⇒ 4 ADR mới dùng **0065–0068**.
- [x] **LS-S0-1b — TTS capability:** Piper/VieNeu/Edge/Google/OpenAI có PCM bytes
      (Tầng A); FPT/Zalo có bytes hoặc stream URL (A/C); Offline (`flutter_tts`)
      không PCM/không đồng hồ/không word callback ⇒ **Tầng C duy nhất**, Tầng B không khả thi.
      Đồng hồ just_audio `positionStream` dùng được cho file/URL.
- [x] **LS-S0-1c — VieNeu G2P:** `vieneu_g2p_dictionary.dart` là bộ cài `sea_g2p.bin`,
      không phải API phoneme ⇒ kiểm native audio.cpp ở LS-P0-2.
- [x] **LS-S0-1d — Layout đọc:** `PdfTtsBar` đã 5–6 nút ⇒ slot `44×44 dp` phải kiểm
      không tràn 320 dp ở LS-P0-5.
- [x] **LS-S0-1e — WebView (R1-3D):** Android/iOS/Win có sẵn; Linux (trình duyệt ngoài)
      và Web không có ⇒ R1 khóa ở 3 nền tảng, Linux/Web giữ R0.
- [x] **LS-S0-1f — i18n:** `priority_native_pack.json` + `uiText` có sẵn; nhãn mới đủ 5 locale.

**Cổng S0:** ✅ Đạt — bảng capability + số ADR đã chốt, không có High mới.

## 2. P0 — Core (0 MB, 0 plugin mới, 5 nền tảng)

| Task | Nội dung | DoD |
|---|---|---|
| LS-P0-1 ✅ | Schema `i4u.viseme.v1` + `ArticulatoryRig7` + `Coarticulator` (giữ PP/FF/TH ≥60 ms) — `lib/features/mascot/lipsync/domain/` + `test/mascot/lipsync/` (chờ CI) | Unit JSON round-trip, đơn điệu `[startMs,endMs)`, property test 30 FPS |
| LS-P0-2 ✅ | `TextPhonemeMapper` EN (tái dùng `PhonemeAnalyzer`/CMU) + VI (`ViSyllablePhonemeMapper`) — `lib/features/mascot/lipsync/services/` + `test/mascot/lipsync/` (chờ CI) | 100% ARPAbet-39 + ≥200 âm tiết VI (pass `th`→`DD`, `ư/ơ`, `-p/-m`, `-ng/-nh/-ch`) |
| LS-P0-3 ✅ | `TieredTimingEngine` (S/A1/B/C) + `LipSyncClock` theo epoch `TtsService` — `lib/features/mascot/lipsync/services/` + `test/mascot/lipsync/` (chờ CI) | FakeAsync pause/resume/stop/barge-in ≤60 ms; lệch `audioId`/speed bỏ sidecar |
| LS-P0-4 ✅ | `R0-Vector` (`SaraArticulatoryPainter`: chính diện + mặt cắt dọc lưỡi–răng + Scrubber) — `lib/features/mascot/lipsync/widgets/` + `test/mascot/lipsync/` (chờ CI) | Golden 15 viseme + cặp `iː/ɪ`, `θ/tʰ`, Dark/Light, `textScale 2.0`; 0 Ticker khi `idle` |
| LS-P0-5 ✅ | Gắn `SaraLipSyncStage` vào Chat + thanh TTS Web/PDF/Tipiṭaka (Inline Docked Slot) + Shadowing Practice + 3 công tắc (`ShellUiSettingsScreen`) + i18n `vi/en/hi/zh/zh_TW/si` (chờ CI) | Widget test: tắt hình vẫn phát tiếng; `visible==false` ẩn hết; không che rect; giữ reopen PDF/Web/Audio |
| LS-P0-6 ✅ | `lipsync_eval_test.dart` (Golden 40 câu EN/VI) + `tools/gen_viseme_sidecar.dart` + ADR `0065–0068` + ứng viên `buildPcmAnchoredA2` so với A1 (chờ CI) | Báo `median/p95 offset`, confusion; giữ A1 mặc định cho tới khi đo thêm WAV neural thật |

**Ngưỡng mục tiêu `[H]` (kiểm ở Profile mode):** Tầng S/A `median ≤45 ms, p95 ≤90 ms`;
Tầng B `median ≤80 ms, p95 ≤150 ms`; vẽ ≤2 ms/frame, ΔRSS ≤15 MB, 30 FPS.

## 3. P1 — Mic + 3D (sau P0 xanh)

| Task | Nội dung | DoD |
|---|---|---|
| LS-P1-1 ✅ | Mic: cue thu âm VAD lúc nói (`SaraMicVadCue` trong `WordSpeakCheck` + `MascotChatSheet`) + thẻ replay khẩu hình mẫu tại âm sai (`SaraTargetPhonemeReplay` kèm nhãn minh bạch ADR-0047) + i18n 6 locale (chờ CI) | Widget test nhãn minh bạch; không gộp SM-2 |
| LS-P1-2 ✅ | Spike `S0-4` R1-3D (`Sara3dWebViewStage` Push-Once Timeline tự thân 0 CDN + lùi nóng R0 khi `didHaveMemoryPressure`/RAM <3GB/Linux/Web) + `MascotModelGate` (0 byte bootstrap, Wi-Fi/4G consent, SHA-256 + kiểm glTF v2) (chờ CI) | Spy `HttpClient`: 0 request lúc bootstrap; Wi-Fi/4G theo user; file lỗi lùi về R0 |

## 4. Cổng chung mọi PR (Global DoD)

- `git diff lib/ffi/` **rỗng** (không đụng UltraTimeStretch).
- i18n `vi` + `en/hi/zh/zh_TW/si` cùng PR; không lộ chữ Việt khi `locale != vi`.
- `flutter analyze` 0 cảnh báo; unit/widget test xanh trong CI.

## 5. Rủi ro & hồi phục (từ V6, không thêm)

1. Engine không có PCM/callback → Tầng C + Scrubber (luyện từ vẫn xem chuẩn 100%).
2. R1-3D ngốn RAM cùng Piper (378 MB) → khóa R1 khi RAM <3 GB / Linux; lùi nóng về R0 khi `didHaveMemoryPressure`.
3. CMU vs neural mismatch → kênh `J` bám bao năng lượng PCM (A1); A2 chỉ bật qua cổng đo LS-P0-6.

## 6. Hành động tiếp theo

1. Chạy **LS-S0-1** (mục 1) → chốt bảng capability + 4 ADR (0065–0068).
2. Code **LS-P0-1 → LS-P0-6** theo thứ tự; mỗi task 1 PR nhỏ, push ngay.
3. Nghiệm thu máy thật (Android + Windows) trước khi mở P1.

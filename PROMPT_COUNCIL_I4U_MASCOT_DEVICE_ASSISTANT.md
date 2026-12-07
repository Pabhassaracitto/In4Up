# 📝 PROMPT HỘI ĐỒNG AI — Sáng kiến «Tung hoành 4 phương»: Sara toàn thiết bị

> ⚡ **VÒNG ĐẦU (V0 → V1 SCHEMA-FIRST)** — chủ đề **MỚI**, chưa qua hội đồng.
> Hội đồng **KHÔNG** chốt code ngay. Nhiệm vụ: **lock kiến trúc tầng «Context Bus» +
> phạm vi theo nền tảng + mô hình quyền riêng tư** trước, rồi mới đến UX/MVP.
> Output là **quyết định hành động** (Spec + ADR + task list), không phải prose.
>
> Mục tiêu của file này: một prompt **tự chứa**, bạn copy nguyên file gửi cho hội đồng AI
> lớn (Claude / ChatGPT / Gemini / Grok / Kimi / Qwen / DeepSeek). Hội đồng sẽ chắt lọc
> thành **bản spec + ADR + danh sách task** qua các vòng lặp tinh hoa.
>
> File này dùng chung protocol v3.0 với `PROMPT_COUNCIL_I4U_MASCOT_LIPSYNC.md`
> (đội hình 4 vai, V0→V4, rubric, evidence bắt buộc). Đọc file đó để biết luật chơi chi tiết.
>
> 📌 **Quyết định render linh vật đã lock riêng tại
> `docs/adr/0096-linh-vat-render-2d-default-3d-ondemand.md`** (2D mặc định giữ Lottie;
> 3D on-demand phân lớp, không bundle; Rive / TalkingHead chưa chốt). Hội đồng device-wide
> **KHÔNG** cần quyết lại render — chỉ tập trung **Context Bus + phạm vi nền tảng + privacy**.

---

## 0. MỤC TIÊU & RÀNG BUỘC (bắt đầu)

- **Mục tiêu (1 câu):** nâng cấp linh vật Sara từ **trợ lý trong app** (lớp phủ MainShell +
  chat sheet) thành **trợ lý học tập toàn thiết bị** — có **mắt** (chụp màn hình / camera),
  **tai** (micro), **não** (AI local + mạng) — để **hiểu ngay dòng scan màn hình, trả lời
  hỏi đột ngột, và biến bất cứ màn hình nào thành học liệu**, vẫn **nguyên tắc offline-first /
  BYOK / quyền riêng tư** của I4U, **tái dùng** mọi khối có sẵn (capture / STT / `AiServiceFacade`
  / từ điển / SM-2-FSRS), **không đụng FFI**, **không dựng não thứ hai**.
- **Loại:** Spec / Kế hoạch kiến trúc (cần hội đồng góp ý thành vòng lặp).
- **Audience:** owner I4U + agent triển khai (Arena/Claude Code/Cursor).
- **TC4:** Đo lường được (latency capture→câu trả lời, % màn hình FLAG_SECURE từ chối, battery drain/h).
- **TC5:** Thực thi được (additive, không phá FFI, chạy đúng từng nền tảng, cost-aware).

### Ràng buộc BẮT BUỘC (vi phạm = reject ngay)
1. **KHÔNG** đụng `UltraTimeStretch` C++ FFI / `lib/ffi/` — audio realtime là vùng bảo vệ (AGENTS.md quy tắc vàng 1).
2. **KHÔNG** gộp 3 kỹ năng SM-2 input (Hiểu–Nghe–Đọc) thành 1 điểm — tách là có chủ đích (rule 2).
3. **KHÔNG** làm mất khả năng reopen đúng vị trí nguồn (PDF page/rect, Web url/scroll, audio timestamp) (rule 3).
4. Đổi kiến trúc → **ADR** trong `docs/adr/`, không dùng «hội đồng AI» để duyệt code (rule 4).
5. Chuỗi UI mới đủ i18n `en + hi/zh/zh_TW/si` (ADR-0002); locale ≠ vi → chrome không tiếng Việt (rule 5).
6. **Một bộ não** `AiServiceFacade` (ADR-0041 D1/D4) — **không** tạo facade AI thứ hai.
7. Mascot là **lớp phủ**, không màn hình push mới (ADR-0041 D1); **tái dùng** Sara sẵn có, **không** dựng nhân vật mới.
8. **Quyền riêng tư là品牌 (brand)**: capture/mic **theo yêu cầu (on-demand)**, xử lý **local mặc định**,
   **không** ghi hình/ghi âm luôn bật, **không** đẩy cloud trừ khi user BYOK, bỏ capture sau khi dùng.
9. Mọi claims của hội đồng phải **có căn cứ file/symbol**; KHÔNG bịa.

---

## A. NỘI DUNG CẦN CHẤT LỌC (dán thực tế vào đây)

### A.1 Hiện trạng dự án (đã đọc code — tóm tắt có căn cứ)

**I4U / In4Up** là xưởng học ngôn ngữ **offline-first**, 7 chế độ (Đọc·Viết·Nghe·Nói·Xem·Hiểu·Nhớ),
5 nền tảng (Android·iOS·Win·Linux·Web), Flutter 3.44.1. Bộ não AI local = llama.cpp (GGUF) +
mạng BYOK (Edge/Google/FPT/Zalo/OpenAI-compat). Giá trị cốt lõi: **riêng tư, offline, không kèm key**.

**Phát hiện quan trọng nhất:** ý tưởng «Sara tung hoành ra thiết bị» **KHÔNG phải xây từ đầu** —
dự án **đã có sẵn mọi khối** (mắt-chụp, tai, não, từ điển). Việc còn thiếu là **mối nối (Context Bus)**
ghép capture → `AiServiceFacade` → bubble, cộng **đóng gói đúng từng nền tảng**.

**Mắt — chụp màn hình (ĐÃ CÓ, chưa ghép vào Sara):**
- `lib/features/screen_translate/` — dịch màn hình thời gian thực: `screen_translate_channel.dart`
  (`requestOverlayPermission`, `hasOverlayPermission`, native `SYSTEM_ALERT_WINDOW`),
  `screen_translate_card.dart` (bubble `Icons.bubble_chart_outlined`, consent MediaProjection),
  `ScreenCaptureGeometry` (`lib/features/screen_translate/screen_translate_geometry.dart`).
- `lib/features/cabin/services/cabin_android_capture.dart` — «Owns one Android MediaProjection
  capture. Consent is always requested… consent MediaProjection chết cùng tiến trình».
- `lib/features/cabin/services/cabin_overlay_lifecycle.dart`, `cabin_windows_overlay.dart` —
  **vòng đời overlay / cửa sổ trên cùng** đã có sẵn.
- **Camera (CHƯA CÓ):** grep repo **không** thấy module camera nào → cần thêm (P3).

**Mắt — OCR (ĐÃ CÓ):**
- `lib/features/ocr/` — `ocr_service.dart`, `ocr_scan_guard.dart`, `ocr_precheck.dart`,
  `ocr_cancel_token.dart`. ML Kit pipeline (PLAN-064): auto ngôn ngữ đã code/CI xanh.

**Tai — micro / STT / VAD (ĐÃ CÓ):**
- `packages/in4up_stt/` — `SttServiceFacade` (Whisper / Sherpa streaming+file / remote),
  `SherpaVadService` (Silero VAD).
- `lib/features/mascot/mascot_voice_loop.dart` — máy trạng thái `idle→listening→thinking→speaking`,
  **barge-in** (nói đè dừng TTS), duck/restore qua `PlayerProvider`.
- `lib/features/mascot/mascot_voice_wiring.dart` — STT → `MascotController.send` → `TtsService`.

**Não — `AiServiceFacade` (ĐÃ CÓ, DÙNG CHUNG):**
- `lib/features/mascot/mascot_controller.dart`, `mascot_context_builder.dart`,
  `mascot_proactive_service.dart` đều qua `AiServiceFacade` (ADR-0041 D1/D4: **một bộ não**).
- Local: `packages/in4up_ai/` (llama.cpp GGUF). Mạng: BYOK opt-in.
- `MascotChatSheet` (`lib/features/mascot/widgets/mascot_chat_sheet.dart`) + `sara_live_stage_sheet.dart`.

**Học từ vựng (ĐÃ CÓ, thiếu lấy từ màn hình ngoài app):**
- Tap-to-save + từ điển + SM-2 + FSRS + Vườn Trí Nhớ. `mascot_source_study.dart`,
  `mascot_tutor.dart`, `mascot_dharma_guard.dart` (Sara không đáp pháp nếu thiếu nguồn).
- `lib/features/cabin/services/cabin_vocab_bridge.dart` — **cầu vocab từ cabin session** → tái dùng pattern.

**Vị trí Sara hiện tại (lớp phủ, không màn hình mới):**
- `lib/screens/main_shell.dart` — bubble trong `Stack`; `MascotBubbleVisibility`
  (`lib/features/mascot/mascot_bubble_visibility.dart`, pref `mascot_bubble_visible_v1`) —
  sheet «Ẩn linh vật» ghi `false`. ADR-0041 D1 «Sara phủ mọi tab», D7 «Lottie, no new dep».

### A.1.1 KIỂM CHỨN GỢI Ý GỐC (đối chiếu repo — hội đồng dùng bảng này)

| # | Ý chủ («Sara tung hoành ra thiết bị») | Kết luận | Căn cứ |
|---|---|---|---|
| 1 | Sara nay chỉ ở «trong nhà app» | ✅ ĐÚNG | Sara = overlay MainShell + chat sheet, não `AiServiceFacade` (`mascot_controller.dart`) |
| 2 | Cho tung hoành «ra thiết bị» | ⚠️ CÓ MẦM, CHƯA GHÉP | `screen_translate` có MediaProjection + overlay bubble + `SYSTEM_ALERT_WINDOW`; `cabin` có overlay lifecycle — nhưng **CHỈ Android** (xem #6) |
| 3 | Mắt: chụp màn hình | ✅ ĐÃ CÓ | `screen_translate/` + `cabin_android_capture.dart` + `ocr/` (ML Kit) |
| 4 | Mắt: camera | ❌ CHƯA CÓ | grep repo không thấy module camera → P3 |
| 5 | Tai: micro | ✅ ĐÃ CÓ | `in4up_stt` + `mascot_voice_loop.dart` (barge-in) |
| 6 | Não: AI local + mạng | ✅ ĐÃ CÓ | `AiServiceFacade` (GGUF + BYOK) |
| 7 | «Hiểu ngay dòng scan màn hình» | ⚠️ THIẾU MỐI NỐI | capture+OCR+brain đều có; **chưa** có Context Bus đẩy frame/text vào Sara |
| 8 | «Hỏi đột ngột» | ⚠️ THIẾU CHẠY KHI NỀN | voice loop chạy **trong app**; thiếu foreground service / overlay khi app nền |
| 9 | «Giúp học từ vựng» | ⚠️ THIẾU LẤY TỪ NGOÀI APP | vocab pipeline có; `cabin_vocab_bridge` có; thiếu lấy text từ màn hình app khác |
| 10 | Chạy 4–5 nền tảng | ⚠️ BẤT ĐỐI XỨNG | `screen_translate_channel.dart`: «CHỈ Android: iOS không cho overlay toàn hệ thống, desktop/web không có» |

**3 lỗ hổng lớn nhất gợi ý gốc chưa giải quyết (hội đồng PHẢI chốt):**
1. **Bất đối xứng nền tảng** — «ra thiết bị» là Android-first; iOS/desktop/web có giới hạn cứng (overlay, background capture). Phải scope riêng, không 1 UX cho tất cả.
2. **Thiếu Context Bus** — capture/OCR/STT/brain rời rạc; cần một lớp mỏng đưa context (ảnh/text/mic) vào `AiServiceFacade` rồi trả về bubble, **không** tạo facade thứ hai.
3. **Chi phí quyền riêng tư + pin** — screen+mic liên tục = nghịch với brand offline/BYOK; phải on-demand, local-first, discard-after-use.

### A.2 Vấn đề cốt lõi
1. Sara bị **giam trong app** dù đã có mọi giác quan (capture/OCR/STT/brain).
2. **Không có Context Bus** ghép các khối — capture xong để đâu, ai gọi `AiServiceFacade`, trả về bubble thế nào?
3. **Bất đối xứng nền tảng** chưa được thừa nhận → dễ hứa hẹn quá mức ở iOS.
4. **Quyền riêng tư / pin** chưa có mô hình rõ → dễ thành «app do thám» trái brand.
5. **Tái dùng hay tái tạo?** capture (`screen_translate`/`cabin`), brain (`AiServiceFacade`), vocab (`cabin_vocab_bridge`) đã có — đừng làm lại.

### A.3 Đề xuất khung (giả thuyết — hội đồng chắt lọc)

**Nguyên lý vàng:** *Sara toàn thiết bị = compose lại, không xây lại.* Chỉ thêm **1 lớp mỏng
«Context Bus / Capture Intake»** nối `screen_translate`+`cabin`+`ocr`+`in4up_stt` → `AiServiceFacade`
→ bubble có sẵn. Mọi khối nặng đã có.

**Phân kỳ (MVP dễ nhất trước):**
- **P0 — «Hiểu ngay dòng scan màn hình» (làm trước, rủi ro thấp nhất):** reuse MediaProjection
  capture (`screen_translate`) + `ocr_service` (ML Kit) → text → `AiServiceFacade` (local GGUF)
  → Sara giải nghĩa/dịch/định nghĩa trong bubble (`cabin_overlay_lifecycle`). Capture+OCR+brain
  đều sẵn; chỉ thiếu mối nối. Android-first.
- **P1 — «Hỏi đột ngột» (floating mic khi app nền):** mở rộng `MascotVoiceLoop` (đã có
  idle→listening→thinking→speaking + barge-in) thành **foreground service + overlay bubble**
  (`SYSTEM_ALERT_WINDOW`) trên Android; iOS = Share Extension / App Clip; Win/Linux = topmost
  window + hotkey. User hỏi Sara từ mọi app.
- **P2 — «Học từ vựng từ mọi màn hình»:** vùng chọn / text trên màn hình → tap-to-save Vườn Trí Nhớ,
  tái dùng `cabin_vocab_bridge.dart` + từ điển + SM-2/FSRS.
- **P3 — «Mắt camera» (tùy chọn, sau):** camera → ML Kit OCR / vision model on-device → học liệu
  thực tế (biển báo, sách). Cần quyền camera + model vision; thấp nhất ưu tiên.

**Mô hình quyền riêng tư (bắt buộc):**
- Capture **theo yêu cầu** (user bấm), **không** luôn bật. Local xử lý mặc định; cloud chỉ khi BYOK.
- Bỏ frame/text sau khi trả lời. Consent rõ từng lần. Tái dùng pattern «tùy chọn, không bắt buộc»
  của ADR lip-sync.

### A.4 CÂU HỎI CHẤT VẤN HỘI ĐỒNG (phải trả lời rõ)
1. **Phạm vi nền tảng:** Android / iOS / Win / Linux / Web — mỗi nền tảng làm gì, degraded mode gì?
   (iOS cấm overlay → Share Extension? Web không capture OS → chỉ in-web selection?)
2. **Context Bus:** interface/class nào? Đẩy (push) hay kéo (pull)? Crop ROI trước OCR hay OCR nguyên frame?
   Không tạo `AiServiceFacade` thứ hai — vậy Bus gọi facade thế nào?
3. **Vòng đời quyền:** MediaProjection «chết cùng tiến trình» (`cabin_android_capture.dart`) →
   re-consent flow khi app nền/sleep? iOS background capture cấm → bù bằng gì?
4. **FLAG_SECURE:** app ngân hàng/DRM trả ảnh đen (`screen_translate_controller.dart` B4) → Sara xử lý thế nào (thông báo, bỏ qua)?
5. **Capture→Brain wiring:** frame → OCR → prompt cho local GGUF; context window hẹp → crop + OCR-first rồi hỏi?
6. **Vocab bridge:** tái dùng `cabin_vocab_bridge.dart` ra sao để lấy từ màn hình app khác vào Vườn Trí Nhớ?
7. **Camera (P3):** on-device vision model nào (không GPU nặng), hay ML Kit OCR từ camera? Quyền + pin?
8. **Perf / pin:** RAM/FPS budget so với Piper 378 MB? Battery drain/h khi overlay+mic on-demand? LOD theo device?
9. **i18n + brand:** bubble toàn thiết bị phải i18n (rule 5); key ở đâu (Cài đặt → Giao diện shell)?
10. **ADR cần thiết:** (1) Device-wide mascot architecture, (2) Context Bus + capture intake,
    (3) privacy/on-demand capture model, (4) per-platform scope (Android-first + degraded modes).
11. **Evaluation / acceptance:** latency capture→trả lời (mục tiêu ms)? % FLAG_SECURE từ chối? Pin/h?
12. **Rủi ro ≤3 + hồi phục:** permission fragility, always-on backlash, iOS hard limit, local LLM context.

### A.5 Thành phẩm mong đợi (FINAL SUMMARY — không phải văn xuôi)
- **1 Spec FINAL** (Context Bus + per-platform scope + privacy model + P0→P3 + perf budget + evaluation) có version, không còn câu hỏi mở.
- **ADR mới** (`docs/adr/`): device-wide mascot, Context Bus, privacy/on-demand, per-platform scope.
- **Danh sách task** có DoD (i18n 5 locale + test thuần + CI xanh), phân phase P0..P3.
- **Rủi ro ≤3** + hồi phục. **Sổ quyết định** cuối: D-locked hay dự kiến.

### A.6 Chế độ mạng / phân phối model (áp dụng Context Bus)
- **Cheap (online/bundle):** mapping bảng, prompt template, JSON sidecar (KB).
- **Expensive (offline/user-gate):** GGUF local, vision model, OCR model — tải khi user bấm, cache, không bundle mặc định (tái dùng `SherpaModelManager` + `OfflineModelGate`).
- **3 lớp:** Auto (WiFi auto / 4G hỏi / offline local-only) · User override · Fallback (không capture → trong-app Sara).

---

## B. PROTOCOL HỘI ĐỒNG — v3.0 (đồng bộ với council lip-sync)

### B.1 Đội hình
- **Architect:** lock Context Bus + per-platform scope + privacy model.
- **Evaluator:** chấm rubric. **Red Team:** tìm lỗi High (đặc biệt bất đối xứng nền tảng, privacy, FFI).
- **Synthesizer:** viết bản cuối + ADR + task.

### B.2 Vòng lặp (5 vòng)
- **V0 Pre-register:** lock rubric + ràng buộc + non-goals.
- **V1 Schema-first:** ƯU TIÊN lock **Context Bus interface + per-platform scope + privacy model**. CHƯA code.
- **V2 Adversarial:** Red Team tấn công (iOS limit, FLAG_SECURE, permission death, pin, luật FFI).
- **V3 Flow + asset:** chọn nguồn capture/vision, flow tải model, fallback.
- **V4 Synthesis:** bản cuối + ADR + task + DoD.

### B.3 Luật trò chơi
1. **CHẨN ĐOÁN:** 0–3 lỗi High/Med/Low, có căn cứ file/symbol. 2. **ƯU TIÊN:** 1 lỗi đòn bẩy cao nhất.
3. **CHẮT LỌC:** 10–20% nếu hợp lý. 4. **BỔ SUNG:** ≤1 ý mới. 5. **HỒI QUY:** FAIL → quay B3 tối đa 1 lần.
6. **MÂU THẪN:** Vn trái Vn−1 → PHẢI xuất DIFF. 7. **EVIDENCE:** claims ghi file path + symbol/line.
8. **CẬP NHẬT:** viết 【A】, tăng version.

### B.4 Điểm (1=Tệ→5=Xuất sắc) — ghi lý do
- TC1 (30) Đúng mục tiêu · TC2 (25) Rõ ràng · TC3 (20) Súc tích ·
  TC4 (15) Đo lường được (latency/FLAG_SECURE/pin) · TC5 (10) Thực thi (additive, không phá FFI, per-platform).
- Tổng: __/100. Ngưỡng: ≥85 Usable · ≥90 (2 vòng) Stable · ≥95 Final Lock.

### B.5 Điều kiện dừng (1 trong 4)
1. ≥85 + không lỗi High · 2. 2 vòng không tăng điểm · 3. Không còn đề xuất hợp lệ · 4. Chỉ chỉnh câu chữ.

---

## C. HƯỚNG DẪN CHO HỘI ĐỒNG (ghi rõ trước khi trả lời)
- **Đọc file thật, KHÔNG bịa:** `AGENTS.md`, `docs/adr/0041-linh-vat-ai-assistant-overlay-intent-registry.md`,
  `lib/features/mascot/` (`mascot_controller.dart`, `mascot_voice_loop.dart`, `mascot_voice_wiring.dart`,
  `mascot_bubble_visibility.dart`, `mascot_source_study.dart`, `mascot_tutor.dart`,
  `widgets/mascot_chat_sheet.dart`), `lib/features/screen_translate/`
  (`screen_translate_channel.dart`, `screen_translate_card.dart`, `screen_translate_geometry.dart`),
  `lib/features/cabin/services/` (`cabin_android_capture.dart`, `cabin_overlay_lifecycle.dart`,
  `cabin_windows_overlay.dart`, `cabin_vocab_bridge.dart`), `lib/features/ocr/`,
  `lib/screens/main_shell.dart`, `packages/in4up_ai/`, `packages/in4up_stt/`, `pubspec.yaml`.
- **BẮT BUỘC trả lời theo thứ tự:** (1) Current-state audit có căn cứ → (2) Chẩn đoán 0–3 lỗi →
  (3) Ưu tiên 1 đòn bẩy → (4) Trả lời rõ 12 câu A.4 → (5) Chắt lọc thành Spec + ADR + task.
- Nếu đề xuất **sai nguyên tắc** (đụng FFI, tạo facade AI thứ hai, luôn-bật do thám, hứa overlay iOS,
  phá reopen-source, bỏ i18n) → **nói KHÔNG** và giải thích.

---

## D. ĐỔI GÌ SO VỚI COUNCIL LIP-SYNC (tại sao prompt này khác)
| Điểm | Lip-sync | Device-wide Sara | Lý do |
|---|---|---|---|
| Trọng tâm | Viseme/timing 3D | **Context Bus + per-platform scope + privacy** | Vấn đề không phải render, mà ghép khối + đóng gói nền tảng |
| Hiện trạng | Chưa có 3D | **Khối đã có sẵn (capture/OCR/STT/brain)** | Ý tưởng = compose lại, không xây lại |
| Rủi ro lớn nhất | Timing thiếu | **Bất đối xứng nền tảng + privacy/pin** | «Ra thiết bị» va ngay giới hạn iOS/desktop/web + brand riêng tư |
| MVP | P0 TTS/audio | **P0 scan→hiểu (capture+OCR+brain sẵn)** | Đường ngắn nhất đến value |

### Phiên bản
- Document: v1.0 (V0 → V1 SCHEMA-FIRST; **compose lại khối có sẵn**, **không xây lại**;
  **Android-first + degraded modes**; **Context Bus mỏng không tạo facade thứ hai**;
  **on-demand / local-first / discard-after-use**; P0 scan→hiểu → P1 hỏi đột ngột →
  P2 vocab ngoài app → P3 camera).
- Nội dung 【A】: Sara toàn thiết bị — mắt/chụp màn hình+camera, tai/mic, não/local+mạng.
- Ghi nhận: vòng đầu với hội đồng AI Arena; target ≥95 + Final Lock; kết quả → **ADR** (rule 4), không tự duyệt code.

# 📝 PROMPT HỘI ĐỒNG AI — Khẩu hình chính xác cho linh vật Sara (I4U Mascot Lip-Sync)

> ⚡ **VÒNG ĐẦU (V0 → V1 SCHEMA-FIRST)** — đây là chủ đề **MỚI**, chưa qua hội đồng.
> Hội đồng **KHÔNG** chốt asset 3D ngay. Nhiệm vụ vòng này: **lock viseme set +
> chiến lược timing + renderer 3D** trước, asset polish sau (áp dụng ADR-0001:
> schema quyết định downstream). Output là **quyết định hành động** (Spec + ADR +
> task list), không phải prose.
>
> Mục tiêu của file này: một prompt **tự chứa**, bạn copy nguyên file gửi cho hội đồng AI lớn
> (Claude / ChatGPT / Gemini / Grok / Kimi / Qwen). Hội đồng sẽ chắt lọc đề xuất thành
> một **bản spec + ADR + danh sách task** qua các vòng lặp tinh hoa.
>
> Protocol bên dưới là **v3.0** — đã cải tiến từ handoff v2.8 bạn cung cấp (xem phần
> “ĐỔI GÌ TRONG PROTOCOL” ở cuối). Nếu bạn thích giữ nguyên v2.8, bỏ phần đó đi vẫn dùng được.

---

## 0. MỤC TIÊU & RÀNG BUỘC (bắt đầu)

- **Mục tiêu (1 câu):** thiết kế tính năng **mấp máy môi chính xác (lip-sync)** cho linh vật Sara của I4U để người học **nhìn rõ môi/răng/lưỡi** khi luyện phát âm, theo tiêu chí **ngon – bổ – rẻ** (miễn phí, offline được trên mobile/desktop, nhẹ RAM, dễ tích hợp vào kiến trúc C++ DSP / Sherpa-ONNX / Whisper có sẵn của `in4up`); lip-sync phải **bật/tắt tùy chọn** khi **đọc web/txt/PDF** (TTS đọc) và khi **chat/hội thoại với Sara** (Sara nói câu trả lời), **tái dùng Sara sẵn có** — không dựng nhân vật mới, không ép người dùng phải có mascot.
- **Loại:** Spec / Kế hoạch kiến trúc (cần hội đồng AI góp ý thành vòng lặp).
- **Audience:** owner I4U + agent triển khai (Arena/Claude Code/Cursor).
- **TC4:** Khả năng đo lường được (độ chính xác khẩu hình phải đo được: sync offset, phoneme→viseme confusion, human rating).
- **TC5:** Khả năng thực thi (additive, không phá FFI, không bundle model nặng lúc bootstrap, chạy được 4 nền tảng).

### Ràng buộc BẮT BUỘC (vi phạm = reject ngay)
1. **KHÔNG** dùng model AI video như Wav2Lip / SadTalker — cực nặng, ngốn GPU, trái tiêu chí offline/nhẹ RAM.
2. **KHÔNG** đụng `UltraTimeStretch` C++ FFI / `lib/ffi/` — audio realtime là vùng bảo vệ (AGENTS.md quy tắc vàng 1).
3. **KHÔNG** gộp 3 kỹ năng SM-2 input (Hiểu–Nghe–Đọc) thành 1 điểm số duy nhất — tách là có chủ đích.
4. **KHÔNG** làm mất khả năng reopen đúng vị trí nguồn (PDF page/rect, Web url/scroll, Audio timestamp).
5. Linh vật là **lớp phủ trong MainShell, không phải màn hình push mới**; **một bộ não** (`AiServiceFacade`) — ADR-0041 D1/D4. Mọi quyết định kiến trúc mới → phải ra **ADR** trong `docs/adr/` (repo quy định: không qua “hội đồng AI” để duyệt code).
6. Chuỗi UI mới phải đủ i18n `en` + `hi/zh/zh_TW/si` (ADR-0002); chrome không tiếng Việt khi locale ≠ vi.
7. Mọi claims của hội đồng phải **có căn cứ file/symbol**; KHÔNG bịa. Gợi ý gốc đã được kiểm chứng ở **A.1.1** — hội đồng phải dùng bảng đó, không tin mù.
8. Lip-sync là **tùy chọn, không bắt buộc**: người dùng **lựa chọn có/không có mascot** khi đọc web/txt/PDF và khi chat; **tái dùng Sara sẵn có** (không dựng nhân vật mới); mascot **không được che nội dung đọc**, phải tôn trọng prefs hiển thị hiện có (`mascot_bubble_visible_v1`) và focus mode.

---

## A. NỘI DUNG CẦN CHẤT LỌC (dán thực tế vào đây)

### A.1 Hiện trạng dự án (đã đọc code — tóm tắt có căn cứ)

**I4U** là xưởng học ngôn ngữ đa nền (Android/iOS/Win/Linux/Web), 7 chế độ:
Nghe · Nói · Xem · Đọc · Viết · Hiểu · Nhớ. Nền tảng là engine âm thanh UltraTimeStretch.
App **linh hoạt theo kết nối** (adaptive + quyền người dùng), không offline-first tuyệt đối.

**Linh vật Sara hiện tại (`lib/features/mascot/`, ADR-0041, PLAN-053):**
- 20 file: `mascot_controller.dart` (não phiên chat, qua `AiServiceFacade`), `mascot_bubble.dart`
  (bong bóng nổi lá bồ đề, icon `Icons.eco_outlined`, autohide 12 s), `mascot_voice_loop.dart`
  (máy trạng thái `idle → listening → thinking → speaking`, barge-in, duck/restore),
  `mascot_voice_wiring.dart`, `mascot_intent_registry.dart`, `mascot_search_index.dart`,
  `shell_action_hub.dart`, tour/FAQ/proactive… (MASCOT-001..008, trạng thái **doing**).
- Hình mẫu chốt: **lá bồ đề — Midnight `#06121E` / Jade→Gold / Ivory** (brand Hidden Gift 04A).
  ADR-0041 **D7** quy định: hoạt ảnh **Lottie CC0** trong `assets/animations/mascot/`, 4 trạng thái
  idle/listening/thinking/speaking, **không thêm dependency**.
- **CHƯA có 3D/GLB/blendshape/morph** nào. `pubspec.yaml` không có `flutter_3d_controller`,
  `model_viewer`, `o3d` hay Three.js. Có `webview_flutter`, `video_player`, `lottie: ^3.6.1`.
  `assets/animations/files/` là Lottie JSON concept pack, không phải mascot 3D.
- **Sara đã phủ mọi tab** (ADR-0041 D1): bong bóng trong `Stack` của `MainShell`
  (`lib/screens/main_shell.dart`), hiển thị do singleton `MascotBubbleVisibility`
  (`lib/features/mascot/mascot_bubble_visibility.dart`, prefs key
  `mascot_bubble_visible_v1`) — sheet «Ẩn linh vật» ghi `false`, Cài đặt → Giao diện shell
  ghi lại được (đường khôi phục duy nhất). → Lip-sync **tái dùng đúng lớp phủ này**,
  không tạo màn hình/mascot mới.
- **Bề mặt đọc đã có TTS** (điểm gắn lip-sync khi đọc): Web Reader
  (`lib/features/web_reader/web_reader_controller.dart` + `web_reader_screen.dart`),
  PDF Reader (`lib/features/pdf_reader/pdf_reader_controller.dart` + `pdf_reader_screen.dart`
  + `services/pdf_tts_machine.dart` + `widgets/pdf_tts_bar.dart`), Tipiṭaka
  (`lib/features/tipitaka/screens/reader_screen.dart`). Text Studio dùng chung `TtsService`.
  → Khi TTS đọc web/txt/PDF, Sara có thể **bật/tắt tùy chọn** để đọc kèm khẩu hình.
- **Bề mặt chat đã có giọng nói** (điểm gắn lip-sync khi chat): `MascotChatSheet`
  (`lib/features/mascot/widgets/mascot_chat_sheet.dart`, bottom sheet `SafeArea`, cùng bộ não
  `AiServiceFacade`) + `MascotVoiceWiring` (`lib/features/mascot/mascot_voice_wiring.dart`:
  STT → `MascotController.send` → `TtsService` + duck/restore `PlayerProvider`, một phiên mic
  một lúc, không cướp mic flow khác). → Khi Sara **nói câu trả lời**, khẩu hình gắn vào
  đúng seam `speak` này, không cần não/đường nói mới.

**TTS hiện tại (`lib/features/tts/`, 8 engine, `TtsService` singleton + epoch/stop guard + cache):**
- **Piper (offline neural)** — `PiperTtsEngine` → `SherpaPiperTtsCore` (sherpa-onnx VITS,
  `OfflineTts.generateWithConfig` trả `Audio{samples, sampleRate}`). Thư mục model:
  `<documents>/sherpa_piper_models/` gồm `espeak-ng-data/` (phonemizer **dùng chung**) +
  `<voice>.onnx` + `<voice>_tokens.txt` + `<voice>.onnx.json`. Chạy trong **worker isolate**;
  `maxNumSenetences: 1` (bài học RAM: 100 → 935 MB–3,4 GB đỉnh). **KHÔNG expose phoneme
  timestamp** qua Dart API hiện tại.
- **VieNeu (offline, tiếng Việt)** — `VieneuTtsEngine` (audio.cpp C API, GGUF, on-device).
  Cần `sea_g2p.bin` (từ điển phát âm) cạnh model; thiếu → thông báo
  `kVieneuMissingG2pNotice`. Có `vieneu_g2p_dictionary.dart`.
- **Offline TTS hệ thống** — `OfflineTtsEngine` (`flutter_tts`, phát trực tiếp, **không trả
  bytes/phoneme/timestamp**). Luôn sẵn sàng, chất lượng tùy device.
- **Online** — Edge / Google / FPT / Zalo / OpenAI-compat (BYOK, opt-in).
- Interface chung: `TtsEngine.synthesize({text, language, speed, pitch, voiceId})` →
  `TtsResult` (`audioData` / `audioUrl` / `offline`). **Không có trường phoneme/viseme nào.**

**Phiên âm IPA / âm vị (`lib/features/shadowing/`):**
- `PhonemeAnalyzer.getPhonemes(word)` → `PhonemeResult` (IPA list + source + confidence).
  Nguồn: **CMU Dictionary 134k từ** (`CMUDictionaryService`, ARPAbet→IPA map, asset
  `assets/dictionary/cmudict.dict`, fallback mini-dict) → **G2P rules** (`G2PRulesService`,
  pattern `tion/sh/th/ee/oo…`, fallback letter-by-letter). Đây là **text→phoneme**,
  không phải **audio→phoneme**, và **không có timing**.
- `PronunciationTips` — mẹo **khẩu hình bằng chữ** theo âm vị lệch (nhắm lỗi người Việt:
  `θ/ð/ʃ/r/l/ŋ`, phân biệt `iː/ɪ`, `uː/ʊ`, `æ`, nguyên âm đôi…). Chuỗi nguồn tiếng Việt,
  hiển thị qua `context.uiText(...)` (đủ 8 locale). Đây là “lip hint” 2D hiện có.
- **ADR-0047 (giới hạn thành thật):** chấm âm vị được **SUY RA từ bản chép lời STT**,
  không đo âm học từng âm vị; *“Muốn chấm âm vị thật (GOP/forced alignment) cần ADR riêng.”*
  → mic lip-sync bằng RMS chỉ là “nhấp nháy theo nhịp”, không phải “đúng khẩu hình”.

**STT / VAD / mic (`packages/in4up_stt/`, `lib/features/vad/`, `lib/features/cabin/`):**
- `SttServiceFacade` (Whisper / Sherpa streaming+file / remote), `SherpaVadService`
  (Silero VAD `silero_vad.onnx` ~629 KB, `minSilenceDurationMs: 500`, `speechPadMs: 300`).
- `RecordedAudioInspector` (kiểm tra tín hiệu PCM WAV: peak ≥ −44 dBFS ⇒ audible).
- `MascotVoiceLoop` đã có barge-in (nói đè dừng TTS bằng epoch) + duck/restore qua `PlayerProvider`.

**Phân phối model (`SherpaModelManager`, `OfflineModelGate`):**
- Model **chỉ tải khi user bấm — không auto-download lúc bootstrap**. Thư mục:
  `sherpa_vad_models/`, `sherpa_piper_models/` (kèm `espeak-ng-data/`), `sherpa_asr_models/`.
- `assessOfflineModel` là **cửa preflight duy nhất** (chặn SIGSEGV khi model import dở).
  → GLB 3–5 MB phải đi theo **cùng pattern này** (on-demand + gate), không bundle APK/IPA mặc định.

### A.1.1 KIỂM CHỨNG GỢI Ý GỐC (đã đối chiếu repo — hội đồng dùng bảng này)

| # | Claim trong gợi ý gốc | Kết luận | Căn cứ / ghi chú |
|---|---|---|---|
| 1 | Không dùng Wav2Lip/SadTalker vì nặng GPU | ✅ **ĐÚNG** | Khớp ràng buộc offline/RAM/mobile. Giữ nguyên. |
| 2 | Tách 2 phần: Engine viseme + Model 3D `.glb` | ⚠️ **HỢP LÝ nhưng xung đột ADR** | Kiến trúc 2 lớp là đúng hướng. Nhưng ADR-0041 **D7** chốt Lottie + không thêm dependency ⇒ 3D cần **ADR mới** (sửa D7), không tự ý thêm. |
| 3 | Rhubarb MIT ~15–25 MB, C++ thuần, không GPU | ⚠️ **ĐÚNG 1 PHẦN** | License/size đúng. Nhưng **English-only** (PocketSphinx tích hợp) ⇒ **vi-VN không dùng được**; chỉ xử lý **file audio có sẵn** (preprocess), **không realtime TTS**; bundle 4 platform (Android/iOS/Win/Linux) = phức tạp. |
| 4 | Rhubarb 9 viseme Preston Blair, chính xác từng ms, JSON mốc thời gian | ⚠️ **ĐÚNG nhưng quá thô** | Output đúng. Nhưng **9 viseme quá thô** cho dạy phát âm (khó phân biệt đủ phụ âm); JSON sidecar cần đồng bộ player; “0% CPU lúc phát” đúng cho playback nhưng vẫn cần lerp/coarticulation. |
| 5 | Phoneme→Viseme “0 đồng, 0 MB”, tận dụng IPA/eSpeak-ng | ⚠️ **ĐÚNG 1 PHẦN — thiếu TIMING** | CMU/G2P (text→phoneme) + `espeak-ng-data` (Piper) **có sẵn thật**. Nhưng **phoneme sequence không có duration/timestamp** ⇒ không đồng bộ môi được. Đây là **rủi ro lớn nhất** mà gợi ý gốc bỏ qua. |
| 6 | Ánh xạ trực tiếp cho mọi TTS offline | ❌ **SAI nếu hiểu là có phoneme** | `OfflineTtsEngine` (`flutter_tts`) **không trả phoneme/timestamp**; Piper Dart API **không expose timestamp**. Chỉ có **text → G2P + ước lượng duration**. |
| 7 | VRoid Studio miễn phí, thương mại OK, có A/I/U/E/O | ⚠️ **KHÔNG ĐỦ cho khẩu hình chính xác** | VRoid free, nhưng output **VRM** (không phải GLB trực tiếp, cần convert), chỉ **5 vowel viseme** (thiếu P/B/M mím môi, F/V răng-cắn-môi…) ⇒ **không đủ** cho mục tiêu “nhìn rõ cấu tạo môi”. Cần thêm morph custom hoặc đổi nguồn. |
| 8 | Avaturn / MetaPerson có ARKit 52 / Oculus, xuất GLB | ❓ **CẦN KIỂM CHỨNG** | Cần kiểm **ToS/license thương mại, watermark, account, watermark/attribution**. ARKit 52 morph = nặng, có thể thừa cho mascot nhẹ. |
| 9 | Sketchfab CC-BY, 1–4 MB, “mascot blendshapes” | ❓ **CẦN KIỂM CHỨNG** | Cần kiểm **chất lượng morph, attribution, consistency** với brand Sara (lá bồ đề, Hidden Gift 04A). |
| 10 | GLB 3–6 MB, texture 512px, tải on-demand như Whisper/TTS | ✅ **HỢP LÝ** | Khớp pattern `SherpaModelManager` + `OfflineModelGate`. Đã có spike WebView `Sara3dWebViewStage` + `MascotModelGate`, nhưng HTML hiện vẽ Canvas 2D, chưa chứng minh render GLB 3D thật ⇒ đánh giá renderer + đo RAM/FPS trên máy yếu (ADR-0096). |
| 11 | `flutter_3d_controller` hoặc Three.js, 30 FPS lerp | ❓ **CẦN ĐÁNH GIÁ** | Cần đánh giá **maintenance, desktop (Win/Linux) support, offline asset, JS bridge overhead**. Lerp đơn không đủ — cần **coarticulation window** (blend giữa 2 phoneme). |
| 12 | Mic: RMS/FFT nhấp nháy + Whisper đối chiếu | ⚠️ **CHỈ ĐÚNG 1 PHẦN** | Khớp VAD/STT có sẵn, hợp cho **P1**. Nhưng ADR-0047 đã cảnh báo: scoring từ transcript **không phải GOP thật** ⇒ mic lip-sync chỉ là “nhấp nháy”, không phải “đúng khẩu hình”. |

**3 lỗ hổng lớn nhất gợi ý gốc chưa giải quyết (hội đồng PHẢI chốt):**
1. **Timing** — phoneme không có timestamp thì lip-sync không đồng bộ (Piper/Vieneu/system TTS đều chưa có).
2. **Viseme set không thống nhất** — gợi ý trộn 9 (Blair) / 15 (Oculus) / 52 (ARKit) / 5 (VRoid) ⇒ phải lock **1**.
3. **Renderer + fallback** — spike R1 chưa chứng minh render GLB 3D thật; máy yếu/Web/Linux không GPU thì sao; ADR-0041 D7 (Lottie) có bị phá không.

### A.2 Vấn đề cốt lõi (theo người dùng + phân tích code)

1. **Mascot hiện 2D, chưa có miệng nói.** Muốn khẩu hình chính xác để dạy phát âm (nhìn môi/răng/lưỡi) mà vẫn offline/nhẹ RAM/chạy 4 nền tảng.
2. **Thiếu timing.** Phoneme (CMU/G2P/espeak-ng) không có timestamp ⇒ không biết khi nào chuyển viseme.
3. **Thiếu viseme set thống nhất.** 9 vs 15 vs 52 vs 5 — mỗi set có độ chính xác/size/asset khác nhau.
4. **Thiếu renderer 3D + asset pipeline + fallback 2D.** Thêm GLB = thêm dependency + RAM + pin + license.
5. **Vi-VN vs EN.** Gợi ý gốc chỉ nói EN; app **vi-first** (26 locale, vi là nguồn) ⇒ cần cả hai, và Rhubarb (EN-only) không cover vi.
6. **Lip-sync phải là tùy chọn và đa ngữ cảnh.** Khẩu hình rất có lợi khi học, nhưng người dùng phải **lựa chọn có/không có mascot** khi đọc web/txt/PDF và khi chat — không ép. Sara **đã có sẵn** (lớp phủ MainShell + chat sheet + voice wiring) ⇒ tái dùng, không dựng nhân vật mới; mascot **không được che nội dung đọc** hay phá focus mode.

### A.3 Đề xuất (giả thuyết cần hội đồng chắt lọc — đã dọn từ gợi ý gốc)

**Giai đoạn 0 — lock SCHEMA trước khi lock asset (quan trọng nhất):**
- Lock **viseme set** (1 set duy nhất) + **chiến lược timing** (làm sao có timestamp) +
  **renderer 3D** (4 nền tảng) + **nguồn asset** (chính + dự phòng, kèm license).
- **CHƯA** chốt model 3D cụ thể, **CHƯA** code. Chỉ ra Spec + ADR + task.

**Giai đoạn 1 — P0 (đọc mẫu: TTS / audio bài học) — khuyến nghị làm trước:**
- Khi **TTS đọc mẫu** (Piper/Vieneu/system): dùng bảng ánh xạ **IPA/Phoneme → Viseme**
  (tái dùng `PhonemeAnalyzer` + `PronunciationTips`) + **ước lượng duration** + coarticulation.
- Khi **audio bài học có sẵn (file)**: chạy **Rhubarb offline lúc prep content** (EN-only),
  xuất JSON sidecar (`start/end/value`), lưu kèm bài học; lúc phát chỉ đọc bảng mốc thời gian.
- Render: truyền trọng số viseme `0.0 → 1.0` ở **30 FPS** với làm mượt (lerp + coarticulation window).
- **Đọc web/txt/PDF (bổ sung theo owner):** khi TTS đọc nội dung (Web Reader / PDF TTS /
  Tipiṭaka / Text Studio), người dùng **lựa chọn bật mascot kèm khẩu hình** nếu cần —
  tái dùng lớp phủ Sara trong `MainShell` (`MascotBubbleVisibility`), không tạo màn hình mới.
  Mascot là **overlay tùy chọn**, không che nội dung, tôn trọng focus mode + prefs
  `mascot_bubble_visible_v1`. Mặc định (on/off) và mức độ chi tiết (global vs theo ngữ cảnh)
  do hội đồng chốt ở A.4 Q11.
- **Chat với Sara (bổ sung theo owner):** khi Sara **nói câu trả lời** trong `MascotChatSheet`
  (seam `speak` của `MascotVoiceWiring` → `TtsService`), khẩu hình gắn vào đúng seam này —
  cùng một bộ não `AiServiceFacade`, không đường nói mới. Người dùng **lựa chọn có/không**
  nghe + nhìn Sara nói (tắt nhìn vẫn nghe được). Chi tiết ở A.4 Q12.

**Giai đoạn 2 — P1 (mic realtime — làm sau, có guardrail):**
- Người dùng nói qua micro: **RMS/VAD** cho miệng nhấp nháy tức thì theo nhịp nói
  (tái dùng `SherpaVadService` + `RecordedAudioInspector`), sau đó **Whisper/shadowing**
  đối chiếu lại (ADR-0047: không phải GOP thật — phải ghi rõ giới hạn).
- GOP/forced alignment thật = **ADR riêng sau**, không nhét vào P0/P1.

**Asset 3D (giả thuyết):**
- Tạo 1 nhân vật bằng **VRoid Studio** (hoặc **Avaturn**), tối ưu texture `512px`,
  GLB **~3–5 MB**, lưu ngoài (tải on-demand như model Whisper/TTS), không phình APK/IPA.
- Fallback: khi chưa có GLB / máy yếu / Web / Linux không GPU ⇒ dùng **Lottie/2D hiện tại**,
  không chặn TTS.

### A.4 CÂU HỎI CHẤT VẤN HỘI ĐỒNG (phải trả lời rõ, không được trả lời chung chung)

1. **Viseme set:** lock **9 Blair vs 15 Oculus vs 52 ARKit vs 5 VRoid**? Lý do cụ thể
   (accuracy cho dạy phát âm vs size/RAM vs asset có sẵn)? Có cần hybrid (15 + blink/jaw)?
   VRoid 5 viseme có đủ không, hay phải thêm morph custom?
2. **Timing:** làm sao có **phoneme timestamp** cho Piper / VieNeu / system TTS?
   (forced alignment? duration model? Piper internal? ước lượng tuyến tính + coarticulation?)
   Rủi ro nếu ước lượng sai là gì, và cách đo sync offset?
3. **Rhubarb:** có nên **bundle binary** hay chỉ chạy **offline lúc prep content** (ship JSON)?
   EN-only có chấp nhận được khi app vi-first? Có alternative cho vi (VieNeu G2P + duration)?
4. **Renderer 3D:** `flutter_3d_controller` vs **webview + Three.js** vs native?
   Đánh giá theo **4 nền tảng** (Android/iOS/Win/Linux), RAM, offline, maintenance,
   desktop webview (`webview_windows` đã có), JS bridge overhead?
5. **Asset 3D:** VRoid (5 viseme, VRM) vs Avaturn/MetaPerson (ARKit/Oculus, ToS?) vs
   Sketchfab (CC-BY, quality?) vs tự dựng (Blender morph)? Chọn **1 chính + 1 dự phòng**,
   kèm **kiểm chứng license** (thương mại, attribution, watermark)?
6. **Phạm vi:** P0 chỉ TTS/audio (khuyến nghị) hay làm cả mic ngay?
   Mic RMS có đáng (chỉ nhấp nháy, không đúng khẩu hình) hay nên chờ GOP/forced alignment (ADR riêng)?
7. **Fallback & perf:** máy yếu / Web / Linux không GPU thì sao? Giữ Lottie 2D?
   FPS cap? **RAM budget** (so với bài học Piper 378 MB)? Pin? Có cần LOD / tắt 3D theo device?
8. **i18n + brand:** Sara lá bồ đề (Hidden Gift 04A) có tương thích 3D anime/semi-realistic?
   Chrome 3D controls phải i18n (Rule 5) thế nào? ADR-0041 **D7 (Lottie, no new dep)**
   có bị phá không — **ADR mới** cần nội dung gì (sửa D7 hay supersede)?
9. **Đánh giá độ chính xác:** làm sao đo lip-sync đúng?
   (human rating? phoneme→viseme confusion matrix? sync offset ms?) **Ngưỡng pass** là gì?
10. **Migration additive:** GLB + JSON sidecar lưu ở đâu (documents vs assets)?
    Model gate/download pattern (`SherpaModelManager` + `OfflineModelGate`) áp dụng thế nào?
    Không auto-download lúc bootstrap — kiểm bằng test gì?
11. **Tùy chọn mascot khi đọc (web/txt/PDF):** toggle ở mức nào — **global** (một công tắc cho mọi
    ngữ cảnh) hay **theo ngữ cảnh** (đọc / chat / luyện nói riêng)? **Mặc định on hay off**?
    Vị trí/kích thước mascot sao cho **không che nội dung đọc**, không phá focus mode,
    vẫn đạt HIG (touch ≥ 44px, `SafeArea`, font scale lớn)? Có cần chế độ “chỉ hiện khi TTS đang đọc” không?
12. **Tùy chọn mascot khi chat:** Sara nói câu trả lời trong `MascotChatSheet` thì khẩu hình hiện
    **trong sheet** hay **ở bong bóng phủ**? Tắt nhìn có vẫn nghe được (tách audio/visual) không?
    Có cần đồng bộ trạng thái `listening/thinking/speaking` (4 trạng thái Lottie hiện có) với viseme không?
    Mọi nhãn toggle phải i18n (Rule 5) — key nào, ở đâu (Cài đặt → Giao diện shell)?

### A.5 Thành phẩm mong đợi (FINAL SUMMARY — không phải văn xuôi)
- **1 Spec FINAL** (viseme set + timing + renderer + asset + phases P0/P1 + fallback + perf budget + evaluation + **UX tùy chọn mascot khi đọc/chat**) có version, **không còn câu hỏi mở**.
- **ADR mới** (`docs/adr/`) cho: (1) lip-sync architecture (sửa/supersede ADR-0041 D7), (2) viseme set + timing strategy, (3) renderer + asset pipeline + model gate, (4) **tùy chọn mascot theo ngữ cảnh** (tái dùng `MascotBubbleVisibility`, không che nội dung).
- **Danh sách task** có DoD (i18n 5 locale + test thuần + CI xanh), phân phase P0..P1.
- **Rủi ro ≤3** + cách hồi phục.
- **Sổ quyết định** cuối: D-locked hay còn dự kiến.

### A.6 Chế độ mạng / phân phối model (áp dụng cho GLB + Rhubarb JSON)

**Nguyên tắc phân tầng dung lượng (data tiers) — giữ nguyên như I4U:**
- **Cheap (online được / bundle được):** JSON sidecar viseme (KB), bảng ánh xạ phoneme→viseme (vài KB Dart).
- **Expensive (giữ offline / cần user-gate):** GLB 3–5 MB, model TTS/STT — chỉ tải khi user bấm, cache, không bundle APK/IPA mặc định.

**Mô hình đề xuất — 3 lớp (khớp `SherpaModelManager`):**
1. **Auto (mặc định):** WiFi → cho tải GLB; 4G → hỏi user trước; offline → dùng Lottie/2D fallback, không chặn TTS.
2. **User override:** nút “Tải linh vật 3D / Dùng 2D” trong Cài đặt; có thể tắt 3D theo device yếu.
3. **Fallback:** chưa có GLB → Lottie/2D hiện tại; Rhubarb JSON thiếu → ước lượng từ phoneme.

**Ràng buộc:**
- Không tải GLB/model nặng lúc bootstrap (giữ nguyên rule hiện tại).
- Cost-aware default theo connection type; user luôn có quyền override.
- GLB phải qua **OfflineModelGate** (preflight: tồn tại + size hợp lệ) trước khi render, tránh crash native.

**Chính sách UX tùy chọn mascot (bổ sung theo owner — áp dụng cho đọc + chat):**
- Mascot là **tùy chọn, không bắt buộc**: người dùng lựa chọn có/không có mascot khi đọc
  web/txt/PDF và khi chat; **tái dùng Sara sẵn có** (lớp phủ `MainShell` + `MascotChatSheet`),
  không dựng nhân vật mới.
- Mascot **không được che nội dung đọc** (PDF page/rect, Web url/scroll, Text) và không phá
  focus mode; overlay phải tự quản lý inset/autohide/fontScale (bài học ADR-0041 hệ quả).
- Toggle tôn trọng prefs hiện có (`mascot_bubble_visible_v1` qua `MascotBubbleVisibility`);
  nhãn toggle mới phải i18n đủ `en + hi/zh/zh_TW/si` trong cùng PR (Rule 5), đặt ở
  Cài đặt → Giao diện shell (đường khôi phục duy nhất đã có).
- Tắt nhìn vẫn nghe được: audio (TTS) và visual (khẩu hình) **tách riêng** — tắt mascot
  không được tắt giọng đọc.

---

## B. PROTOCOL HỘI ĐỒNG — v3.0 (cải tiến từ handoff v2.8)

### B.1 Đội hình (council, không phải 1 AI)
- **Kiến trúc sư (Architect):** lock viseme set + timing + renderer + asset.
- **Đánh giá viên (Evaluator):** chấm điểm theo rubric.
- **Kẻ đỏ (Red Team):** tìm lỗi High / mâu thuẫn / giả định sai (đặc biệt timing, license, 4-platform).
- **Tổng hợp viên (Synthesizer):** viết bản cuối + ADR + task list.

### B.2 Vòng lặp (5 vòng tối đa)
- **V0 Pre-register:** lock rubric + ràng buộc + non-goals **trước** khi chắt lọc nội dung.
- **V1 Schema-first gate:** ƯU TIÊN lock **viseme set + timing strategy + renderer**.
  **CHƯA** chốt model 3D cụ thể. (Áp dụng ADR-0001: schema quyết định downstream.)
- **V2 Adversarial:** Kẻ đỏ tấn công (timing, VRoid 5-viseme, Rhubarb EN-only, desktop webview, RAM);
  Architect phản biện; ghi nhận mâu thuẫn.
- **V3 Asset + flow:** chỉ sau khi schema lock, mới chọn nguồn asset (chính + dự phòng) + flow tải GLB + fallback 2D.
- **V4 Synthesis:** Tổng hợp viên ra bản cuối + ADR + task + DoD.

### B.3 Luật trò chơi (cách cải tiến so với v2.8)
1. **CHẨN ĐOÁN:** 0–3 lỗi High/Med/Low, **có căn cứ file/symbol**, không bịa.
2. **ƯU TIÊN:** 1 lỗi đòn bẩy cao nhất + giải thích.
3. **CHẮT LỌC:** 10–20% nếu hợp lý; nếu không, nói rõ KHÔNG cắt.
4. **BỔ SUNG:** ≤1 ý tưởng mới; chỉ khi thực sự cần.
5. **HỒI QUY:** FAIL → quay B3 tối đa 1 lần.
6. **MÂU THẪN (mới):** nếu Vn trái ngược Vn−1 → **PHẢI** xuất DIFF/giải quyết, không chỉ đổi điểm.
7. **EVIDENCE (mới):** mọi claims/recommendation ghi file path + symbol/line.
8. **CẬP NHẬT:** Viết 【A】, cập nhật B/C/D, tăng version.

### B.4 Điểm chất lượng (1=Tệ → 5=Xuất sắc) — ghi rõ lý do mỗi ô
- TC1 (30): Đúng mục tiêu
- TC2 (25): Rõ ràng
- TC3 (20): Súc tích
- TC4 (15): Khả năng đo lường được (sync accuracy đo được)
- TC5 (10): Khả năng thực thi (additive, không phá FFI, 4-platform)
→ Tổng: __/100

### B.5 Ngưỡng đánh giá
- ≥85 = Usable
- ≥90 (2 vòng liên tiếp) = Stable
- ≥95 + không còn đề xuất hợp lệ = Final Lock

### B.6 Sổ quyết định (🏗️Kiến trúc | 🧱Cấu trúc | 🎨Bề mặt)
ID | Quyết định | Cấp | Trạng thái | Vòng

### B.7 Điều kiện dừng (1 trong 4)
1. Điểm ≥85 + không lỗi High
2. 2 vòng liên tiếp không tăng điểm
3. Không còn đề xuất hợp lệ
4. Chỉ còn chỉnh câu chữ
→ Khi dừng, xuất **Evidence**: Vn−1: __/100 → Vn: __/100, Lỗi High: __.
→ Sau đó xuất: **Bản cuối + 3 điểm mạnh + ≤3 rủi ro**.

### B.8 Theo dõi
Vòng: __ | Điểm: __/100 | Độ dài: V1:___ → Vn:___ | Mode: DEV/PROD

---

## C. HƯỚNG DẪN CHO HỘI ĐỒNG (ghi rõ trước khi trả lời)

- Đọc file thật, KHÔNG bịa: `AGENTS.md`, `docs/adr/0041-linh-vat-ai-assistant-overlay-intent-registry.md`,
  `docs/adr/0047-shadowing-shared-pronunciation-engine.md`, `docs/plans/PLAN-053-linh-vat-ai-i4u.md`,
  `lib/features/mascot/`, `lib/features/tts/engines/{piper_tts_engine,offline_tts_engine,vieneu_tts_engine,tts_engine}.dart`,
  `lib/features/shadowing/services/{phoneme_analyzer,cmu_dictionary_service,g2p_rules_service,pronunciation_tips}.dart`,
  `packages/in4up_stt/lib/tts/sherpa_piper_tts_core.dart`, `packages/in4up_stt/lib/sherpa_model_manager.dart`,
  `lib/services/offline_model_gate.dart`, `pubspec.yaml`, `docs/project/KANBAN.md` (MASCOT-001..008).
- **BẮT BUỘC trả lời theo thứ tự:** (1) Current-state audit với căn cứ → (2) Chẩn đoán 0–3 lỗi →
  (3) Ưu tiên 1 đòn bẩy → (4) Trả lời rõ 12 câu chất vấn A.4 → (5) Chắt lọc thành Spec + ADR + task.
- Nếu bạn thấy đề xuất **sai về nguyên tắc** (ví dụ: cần Wav2Lip/GPU, cần đụng FFI, cần bundle GLB lúc bootstrap,
  cần phá ADR-0041 D7 mà không ra ADR mới, VRoid 5-viseme mà đòi “chính xác”, hoặc ép mascot che nội dung đọc),
  **nói KHÔNG ngay** và giải thích.

---

## D. ĐỔI GÌ TRONG PROTOCOL (tại sao v3.0 > v2.8)

| Điểm | v2.8 | v3.0 | Lý do |
|---|---|---|---|
| Đội hình | 1 AI chấm điểm | 4 vai trò (Architect/Evaluator/RedTeam/Synthesizer) | Đa AI phải có đa vai trò, tránh chỉ một góc nhìn |
| Trật tự | Chắt lọc nội dung trước | **Lock schema trước, asset sau** | Asset là downstream của viseme/timing/renderer; lỡ chốt model trước sẽ phải làm lại |
| Bằng chứng | Không bắt buộc | **Claims phải có file/symbol** | Tránh “đề xuất AI mơ hồ” |
| Mâu thuẫn | Không xử lý | **Phải xuất DIFF nếu Vn trái Vn−1** | Ngăn hội đồng “đổi ý mềm” mà không chịu trách nhiệm |
| Thành phẩm | Bản cuối + điểm mạnh/rủi ro | + **Spec + ADR + task list + DoD** | Hội đồng phải ra quyết định hành động, không phải văn xuôi |
| Cấp pháp | Không có | **Pre-register rubric + non-goals trước nội dung** | Ngăn chấm điểm thiên lệch (self-serving) |

---

### Phiên bản
- Document: v1.1 (V0 → V1 SCHEMA-FIRST; kèm kiểm chứng 12 claims gợi ý gốc ở A.1.1;
  **viseme set + timing + renderer phải lock trước asset**; **P0 = TTS/audio, P1 = mic**;
  **GLB on-demand + OfflineModelGate**, không bundle lúc bootstrap;
  **bổ sung owner: lip-sync tùy chọn khi đọc web/txt/PDF + khi chat, tái dùng Sara sẵn có**)
- Nội dung 【A】: khẩu hình chính xác cho linh vật Sara (Engine viseme + Model 3D `.glb`, ngon – bổ – rẻ)
- Ghi nhận: vòng đầu tiên với hội đồng AI, target ≥95 + Final Lock.

---

## A.7 PHẢN BIỆN KỸ THUẬT THỰC TẾ — đã đối chiếu repo (verified, 2026-12-06)

> Nguồn: phản biện của một agent khác về chất lượng khẩu hình 2D mesh của Sara.
> **Đã đối chiếu trực tiếp với mã repo** — các symbol/line dưới đây có thật, nên
> phần *chẩn đoán cấu trúc* đáng tin. **Cảnh báo:** các *số đo pixel* (41,42 px,
> 3,24 px, 7,8 %, 0/255…) lấy từ file mô phỏng Python (`warp_sim.py`) của agent
> đó, **không có trong repo này** ⇒ chỉ mang tính chỉ báo, cần xác nhận lại bằng
> mắt trên máy thật. Structural claims thì verify được ngay.

### A.7.1 Điều đang TỐT (đừng sửa)
- Tầng thời gian `coarticulateTimelineRig` (`lib/features/mascot/lipsync/domain/sara_expressive_rig.dart:334`,
  gọi từ `tts_lip_sync_coordinator.dart:79`) làm mịn C¹ smoothstep, vùng nhân `[0.34..0.66]`,
  điều biến theo năng lượng PCM. Cảm giác "cứng" không đến từ nhịp → **sửa tầng hình dạng, không sửa timeline**.

### A.7.2 4 lỗi hình dạng (có căn cứ file:line)
1. **Khóe miệng bị ghim** — `sara_portrait_mesh.dart:274` `final inMouth = c > kMouthLeftCol && c < kMouthRightCol;`
   loại trừ chính 2 cột khóe ⇒ tại đó `envUpper = envLower = 0`, khóe chỉ nhúc nhích nhờ `cornerRelaxNorm` (`:251`, `:356`).
2. **Khóe tạo góc nhọn (chữ V)** — số mũ bao hình tắt quá nhanh + 10 cột chia đều ⇒ chỗ cong gắt nhất ít điểm nhất.
3. **Đường bao khoang miệng gãy khúc** — `aperturePath` chỉ `lineTo` qua 11 điểm (`:406`–`:415`).
4. **Ảnh mẫu vẽ sẵn nụ cười KHÉP** — nguyên nhân sâu nhất: lưới chỉ kéo giãn texture, nét cười cố định bị kéo theo;
   mọi âm vị "đánh nhau" với nụ cười. Quy ước rig: ảnh gốc phải **miệng trung tính, hơi hé, thả lỏng**.

### A.7.3 Giải pháp theo hiệu quả/chi phí (của agent kia — cần owner/agent thi công xác nhận)
- **A (rẻ nhất, hiệu quả nhất):** cho khóe DỊCH CHUYỂN (không hé ra) qua `cornerW = tSq^1.6`, áp đều cho
  `_kUpperSeamRowIdx` + `_kLowerSeamRowIdx` ⇒ khe tại khóe vẫn = 0, khóe trôi ~3,24→15,95 px. ~15 dòng, **không đổi asset**.
- **B:** hạ số mũ bao hình (`1.25→0.95` môi trên, `1.08→0.82` môi dưới); chia cột theo cosin thay đều. ~3 dòng.
- **C:** `aperturePath` dùng `quadraticBezierTo` thay chuỗi `lineTo`. ~8 dòng.
- **D:** giữ bề dày môi trên khi há (tăng chênh lệch hàng 7/8).
- **E:** vẽ lại ảnh gốc miệng trung tính **cho nhân vật MỚI** (đòn bẩy lớn nhất, miễn phí vì chưa căn mốc);
  5 nhân vật cũ **để nguyên** (vẽ lại = căn lại toàn bộ mốc).
- **F (đắt nhất):** hai texture chồng mờ theo `jawOpen` (cách Live2D). ~25 KB/nhân vật.
- **Thứ tự:** (1) A+B+C một tệp không đụng asset → (2) E cho char mới → (3) D tinh chỉnh → (4) F nếu cần.

### A.7.4 Đưa vào đâu
- Lỗi 1–3 thuộc P0 (TTS/audio lip-sync, khung 2D mesh `sara_portrait_mesh.dart`). Fix A+B+C là **additive, không phá FFI**,
  khớp ràng buộc Golden Rule #1. Cần test đo khẩu hình (sync offset / viseme confusion) như rubric TC4.
- Lỗi 4 (ảnh gốc) liên quan trực tiếp ADR-0096 D1 (2D default giữ Lottie) — nếu nhân vật mới dùng mesh portrait,
  vẽ ảnh gốc trung tính theo E.
- ⚠️ Agent kia **không chạy được Flutter** (sim Python) và **chưa vẽ răng/lưỡi** ⇒ hệ số (0.30, 0.085…) là điểm khởi đầu,
  **phải chỉnh bằng mắt trên thiết bị thật** trước khi lock.

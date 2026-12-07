# ADR-0096 — Chiến lược render linh vật: 2D mặc định + 3D on-demand phân lớp (không bundle)

- **Trạng thái:** 🔨 proposed (draft — agent lập theo chỉ thị owner 2026-12-06; chờ owner ratify)
- **Nguồn:** owner (2026-12-06, qua agent `arena/4be98a94-in4up`); bàn luận từ so sánh
  «Rive 2D + wLipSync» vs «TalkingHead 3D + HeadAudio», gắn với sáng kiến
  «Tung hoành 4 phương» (Sara toàn thiết bị).
- **Liên quan:** ADR-0041 (D7: Lottie, no new dep); `PROMPT_COUNCIL_I4U_MASCOT_LIPSYNC.md`
  (schema-first, P0 = TTS/audio, 3D sau, on-demand); `PROMPT_COUNCIL_I4U_MASCOT_DEVICE_ASSISTANT.md`
  (Sara toàn thiết bị); ADR-0066 (schema/timing V1 đề xuất, đã có code),
  ADR-0067 (R0 và spike R1, proposed).

## Bối cảnh

Yêu cầu: quyết định render linh vật Sara khi (a) mở rộng từ in-app sang device-wide
(«Tung hoành 4 phương») và (b) gắn lip-sync (`PROMPT_COUNCIL_I4U_MASCOT_LIPSYNC.md`).
Hai hướng được đưa ra: (1) **2D Rive + wLipSync** (audio-reactive FFT, vài trăm KB, native
Flutter, khớp đa ngôn không cần từ điển); (2) **3D TalkingHead + HeadAudio** (WebView
Three.js, Oculus 15 visemes, model `.glb/.vrm` 5–15 MB, tốn thêm ~80–150 MB RAM).

Hiện trạng liên quan (bằng chứng trong repo):

- **Mascot hiện là 2D Lottie** — `pubspec.yaml: lottie: ^3.6.1`; ADR-0041 **D7** chốt
  «Lottie CC0, **không thêm dependency**». `pubspec.yaml` **không có** `rive`, `three`,
  `model_viewer`, `o3d`, `flutter_3d_controller`. → Bảng so sánh «Đề xuất 1: Rive» thực chất
  là **đổi Lottie → Rive**, không phải «giữ 2D».
- **App chạy AI offline nặng đồng thời** — Whisper/Sherpa (`packages/in4up_stt`),
  VieNeu-TTS/Piper (`lib/features/tts`), llama.cpp GGUF (`packages/in4up_ai`). RAM là tài
  nguyên khan hiếm trên máy tầm trung (6 GB). → Lớp render nặng (WebView 3D) tranh chấp
  trực tiếp với model AI.
- **Đã có hạ tầng on-demand + size guard** — `lib/services/offline_model_gate.dart`,
  `packages/in4up_stt/lib/sherpa_model_manager.dart`, `MascotModelGate` và `.github/workflows/size_guard.yml`
  (ngân sách kích thước release). Luật: asset nặng **chỉ tải khi user bấm, KHÔNG bundle lúc
  bootstrap** (`SO_TAY_CHU.md` mục 5.1).
- **Đã có nền lip-sync V1 và spike R1, không phải bắt đầu từ số 0** —
  `docs/adr/0066-viseme-v1-schema-and-tiered-timing-contract.md` mô tả schema
  `i4u.viseme.v1` và timing đã triển khai, trạng thái vẫn proposed. `MascotModelGate`
  (`lib/features/mascot/lipsync/services/mascot_model_gate.dart`) và
  `Sara3dWebViewStage` đã có code thử nghiệm: HTML hiện vẽ bằng Canvas 2D,
  không chứng minh đã render GLB/Three.js thật. ADR-0067 mô tả R1 WebView +
  Three.js; phải đối chiếu code, tài liệu và nghiệm thu trước khi coi đó là
  renderer 3D hoàn chỉnh. Không tự ghi đè ADR-0066/0067 bằng draft này.
- **Lip-sync council CHƯA lock renderer 3D** — `PROMPT_COUNCIL_I4U_MASCOT_LIPSYNC.md`
  A.1.1 claim #11: `flutter_3d_controller` vs `webview + Three.js` «CẦN ĐÁNH GIÁ»; P0 = TTS/audio,
  3D = pha sau; rà soát `MascotModelGate` và chính sách tải trước khi chốt.
- **Device-wide đòi hẹ mascot NHẸ + NATIVE** — bong bóng nổi khi app nền
  (`SYSTEM_ALERT_WINDOW` / overlay lifecycle trong `lib/features/cabin/services/`). WebView 3D
  (80–150 MB RAM, dễ bị OS giết khi background) **không hợp** làm floating / device-wide.

Ba lực đẩy xung đột cần cân: (1) khẩu hình chân thực cho luyện phát âm ⇒ nghiêng 3D;
(2) nhẹ + chạy mượt cùng AI offline + floating device-wide ⇒ nghiêng 2D native;
(3) dung lượng cơ sở + quyền riêng tư + bảo trì ⇒ không bundle, tách lớp.

## Quyết định

### D1 — 2D là LỚP MẶC ĐỊNH (companion luôn bật)
- Sara mặc định = **2D**, hiện diện xuyên suốt mọi màn hình học + bong bóng nổi device-wide.
- **Hiện tại giữ Lottie** (ADR-0041 D7). Đổi sang Rive là đề xuất riêng, **không** tự quyết ở
  ADR này — xem **D4**.

### D2 — 3D là CHẾ ĐỘ TÙY CHỌN, PHÂN LỚP, KHÔNG BUNDLE
- 3D chỉ bật ở **chế độ toàn màn hình có chủ đích** (luyện nói / roleplay / gia sư phát âm),
  **không** dùng làm bong bóng nổi / device-wide overlay.
- 3D **không bundle** vào APK/IPA. Tải **on-demand** qua `MascotModelGate` (theo mẫu preflight
  của `OfflineModelGate`), cache, **fallback về 2D** khi chưa tải / máy yếu / Web / Linux
  không GPU.
- Chỉ tải sau khi người dùng chủ động yêu cầu, kể cả Wi-Fi; dữ liệu di động cần
  đồng ý riêng; offline dùng 2D. Không tự tải lúc bootstrap.

### D3 — Tác động dung lượng cơ sở ≈ 0
- 2D (Lottie/Rive) + vài KB–vài trăm KB → không đáng kể.
- 3D on-demand → **+0 vào base APK/IPA**; bundle 3D sẽ **vi phạm `size_guard.yml`** + luật
  «không tải nặng lúc bootstrap».

### D4 — Rive là ỨNG VIÊN ĐÁNH GIÁ (không tự duyệt)
- Đổi Lottie→Rive mang lại lip-sync **audio-reactive đa ngôn** (FFT, không cần từ điển) +
  cross-platform (kể cả Web), nhưng là **dependency mới**, phá ADR-0041 D7 «không thêm dependency».
- → Cần **ADR riêng supersede D7** trước khi thêm `rive`. ADR này **KHÔNG** chốt Rive.

### D5 — Renderer 3D CHƯA LOCK
- Không cam kết WebView + Three.js (bảng thừa nhận desktop-webview khó đồng bộ mượt).
  Chờ **lip-sync council V1 schema gate** chốt renderer (`flutter_3d_controller` vs
  `webview + Three.js`) theo 4 nền tảng + RAM + desktop pain.
- License TalkingHead/HeadAudio phải **verify** (đừng tin chắc «MIT» — Red Team council
  lip-sync claim #8 đã cảnh báo Avaturn/MetaPerson). Rive runtime MIT/mở; editor free tier
  đủ xuất `.riv` thương mại — vẫn xác nhận không cần tính năng trả phí.

### D6 — Tái dùng, không tái tạo; giữ nguyên quy tắc vàng
- Không đụng `UltraTimeStretch` FFI (rule 1); không gộp 3 skill SM-2 (rule 2); không mất
  reopen-source (rule 3); một bộ não `AiServiceFacade` (ADR-0041 D1/D4).
- Mascot là lớp phủ (ADR-0041 D1), tái dùng Sara sẵn có; **tùy chọn, không bắt buộc**; chrome
  UI i18n đủ `en + hi/zh/zh_TW/si` (rule 5).

## Hậu quả

- **Tích cực:** base size không tăng; chạy mượt cùng AI offline; device-wide floating khả thi;
  3D sâu có khi cần; bảo trì 1 renderer mặc định (2D).
- **Tiêu cực / chi phí:** 2 pipeline lip-sync (2D audio-reactive + 3D viseme) nếu làm cả 2;
  3D chỉ full-screen (không floating); cần thêm ADR bổ sung (D4, D5).
- **Rủi ro:** user kỳ vọng 3D ở mọi chỗ → phải communicate rõ scope; WebView 3D desktop lag →
  luôn fallback 2D.

## Theo dõi (open follow-ups)

- [ ] ADR supersede D7: Lottie vs Rive (có hay không thêm `rive`).
- [ ] Lip-sync council V1: rà soát schema/timing V1 đã có theo ADR-0066; đánh giá
  spike R1 và chốt renderer 3D sau review + đo thực tế, không coi draft là phê duyệt.
- [ ] Theo dõi qua card `MASCOT-RENDER-001`; đưa card lên `251e` theo quy trình tích hợp.
- [ ] Verify license TalkingHead/HeadAudio + Rive commercial export terms.

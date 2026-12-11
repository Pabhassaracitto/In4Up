# PROMPT_COUNCIL_I4U_MASCOT_R3D_V1 — Gói mở vòng R3D-V1: chốt engine renderer 3D (hoặc kill 3D)

> **Vai trò:** tài liệu chứng cứ + **mục A** (draft quyết định renderer của agent thi công),
> soạn 2026-12-08 theo phúc đáp của hội đồng («dọn sẵn ~80%»). Tài liệu này **không tự
> lock gì** — kết luận belong về vòng R3D-V1. Chủ đề duy nhất của vòng: **engine của
> R1-3D, hoặc quyết định không ship 3D**.
> **Nguồn repo:** nhánh `arena/47d530c8-in4up` (PR #332 → `251e`), mọi file:line dưới
> đây kiểm được trực tiếp.

---

## 0. Hai điểm nhất quán — trả lời đã kiểm chứng (điều kiện mở vòng)

### 0.1. ADR-0099 ↔ D3 (V6): «2D-on-demand» nghĩa là gì? → **3D vẫn là option, vòng R3D-V1 hợp lệ**

Trích nguyên văn phần quyết định của `docs/adr/0099-linh-vat-render-2d-default-3d-ondemand.md`:

> **D1 — 2D là LỚP MẶC ĐỊNH (companion luôn bật).** Sara mặc định = 2D, hiện diện xuyên
> suốt mọi màn hình học + bong bóng nổi device-wide. Hiện tại giữ Lottie (ADR-0041 D7).
> **D2 — 3D là CHẾ ĐỘ TÙY CHỌN, PHÂN LỚP, KHÔNG BUNDLE.** 3D chỉ bật ở chế độ toàn màn
> hình có chủ đích (luyện nói / roleplay / gia sư phát âm), không dùng làm bong bóng nổi /
> device-wide overlay. 3D không bundle vào APK/IPA. Tải on-demand qua `OfflineModelGate`,
> cache, fallback về 2D khi chưa tải / máy yếu / Web / Linux không GPU. Cost-aware: WiFi
> auto / 4G hỏi user / offline dùng 2D.
> **D3 — Tác động dung lượng cơ sở ≈ 0.** 3D on-demand → +0 vào base APK/IPA.
> **D5 — Renderer 3D CHƯA LOCK.** Không cam kết WebView + Three.js. Chờ lip-sync council
> V1 schema gate chốt renderer (`flutter_3d_controller` vs `webview + Three.js`) theo 4
> nền tảng + RAM + desktop pain.

⇒ **Nhất quán hoàn toàn với D3 (V6)** (R0-Lottie → R0-Vector mặc định → R1-3D sau spike):
3D KHÔNG bị loại — nó là lớp tùy chọn, và D5 **chỉ đích danh** vòng này là nơi lock engine.
R3D-V1 trả lời đúng một biến: *R1 có tồn tại không, nếu có thì engine nào*.

Hai lưu ý trung thực:
1. ADR-0099 hiện status **`proposed` (draft — chờ owner ratify)**. Hội đồng dùng làm
   bằng chứng thì nên ghi kèm trạng thái này (đoán = reject — B.3.7).
2. Nhãn «2D-on-demand» trong tiêu đề commit `8093aa3` là chữ tắt vụng — nghĩa chính xác
   theo D1/D2 là «**2D mặc định + 3D on-demand**», không phải «2D theo yêu cầu».

### 0.2. Mesh 2D ↔ schema `i4u.viseme.v1`: có hardcode phá schema? → **KHÔNG**

- `i4u.viseme.v1` (ADR-0066): **15 Oculus IDs** (`sil, PP, FF, TH, DD, kk, CH, SS, nn, RR,
  aa, E, ih, oh, ou`) map xác định → **`ArticulatoryRig7` 7 kênh** `J, R, S, P, T, N, K`
  (`jawOpen, lipRound, lipSpread, lipPress, lipBite, tongueTip, tongueBack`) —
  `lib/features/mascot/lipsync/domain/viseme_event.dart:20`, `articulatory_rig.dart:16`.
- `sara_portrait_mesh.dart` chỉ nhận `ArticulatoryRig7` + mốc `MascotSkin` — **không
  import `VisemeId`, không hardcode số viseme**. Hằng số `_kVertexRows=17`, `_kStride=21`
  là định dạng lưới hình học, không phải schema.
- Cùng một hợp đồng, hai consumer độc lập: mesh 2D (test `sara_portrait_mesh_test.dart`
  chạy 15 viseme qua `rigForViseme`) và stage 3D (`SaraPushOnceBridgeProtocol.buildRigTableJson()`
  xuất bảng 15→7 sang JS — `sara_3d_webview_stage.dart`). Không có đường nào phá schema.

---

## A. V1 RENDERER DECISION — draft của agent thi công (mục A của vòng R3D-V1)

### A.1. Khung đã lock (pre-register non-goals — không mở lại)

- Kiến trúc 3 lớp (D3-V6 / ADR-0067 / ADR-0099): `R0-Lottie` → **`R0-Vector`
  (`SaraArticulatoryPainter`) mặc định P0** → `R1-3D` tùy chọn sau spike, sau cổng.
- Asset 3D = **`sara_bodhi_v1.glb` nội bộ/CC0** (D5-V6); **0 byte bootstrap**, tải
  on-demand qua gate (D6-V6 / ADR-0099 D2/D3).
- 3D **full-screen-only** (luyện nói / roleplay / gia sư phát âm), không floating;
  mọi nơi thiếu điều kiện → R0-Vector.
- Non-goals vòng này: viseme set, timing tiers, UX toggle, network policy (đã D-locked).

### A.2. Biến duy nhất cần chốt

**R1-3D ship hay kill. Nếu ship — engine nào.**

### A.3. Bằng chứng repo hôm nay (2026-12-08) — cập nhật quan trọng cho ma trận ứng viên

1. **Ứng viên «WebView + Push-Once Timeline» ĐÃ CÓ SPIKE CODE, không còn trên giấy.**
   `lib/features/mascot/lipsync/widgets/sara_3d_webview_stage.dart` (LS-P1-2 / spike S0-4,
   PLAN-062 D3/D5/D6):
   - Tái dùng `webview_flutter` (Android/iOS) + `webview_win_floating` (Windows) — **0 plugin
     mới**; Linux/Web chủ động lùi `R0-Vector`.
   - **Push-Once Timeline**: đẩy JSON `VisemeTimeline` (`i4u.viseme.v1`) sang JS **đúng một
     lần** mỗi câu (`window.saraPushTimeline(...)`); vòng `requestAnimationFrame` nội bộ tự
     nội suy 7 kênh — **không spam bridge 30 FPS**. Lệnh nhẹ chỉ khi seek/pause/resume/stop
     (barge-in). Rubric «per-frame morph control» được đáp bằng bridge protocol + bảng 15→7,
     test được trên CI thuần Dart (`SaraPushOnceBridgeProtocol`).
   - HTML nhúng tự thân — **0 HTTP request** khi mở stage.
   - Nghe `didHaveMemoryPressure` → lùi nóng `R0-Vector`.
   - Có test: `test/mascot/lipsync/mascot_model_gate_and_r1_test.dart`.
2. **Cổng `MascotModelGate`** (`lib/features/mascot/lipsync/services/mascot_model_gate.dart`):
   0 byte bootstrap (kiểm bằng spy `HttpOverrides` trong CI); Wi-Fi/Ethernet/VPN tải ngay,
   4G trả `requiresCellularConsent`, offline giữ R0; **khóa R1 trên Linux/Web và máy RAM
   < 3 GB** hoặc đang memoryPressure; kiểm vẹn toàn `.glb` (magic `glTF` `0x46546C67`,
   version 2, độ dài header == file, SHA-256 tùy chọn, ghi `.part` + rename nguyên tử;
   file hỏng → R0).
3. **`pubspec.yaml` hôm nay:** `webview_flutter ^4.9.0`, `webview_flutter_wkwebview ^3.25.1`,
   `webview_win_floating ^3.0.0`, `webview_windows ^0.4.0` (chỉ Windows). **0 dependency 3D**:
   không `three`, `rive`, `model_viewer`, `o3d`, `flutter_3d_controller`, `scene`, `flutter_gpu`.
4. **Asset:** **0 file `.glb`/`.gltf` trong repo** — đúng thiết kế D6. `sara_bodhi_v1.glb`
   chưa tồn tại; vòng này chỉ lock engine + brief asset (D5-V6 đã chốt tên + nguồn).
5. **WebView hiện dùng cho:** từ điển (HTML gốc), web reader + auth handoff (PR #318),
   trình duyệt ngoài Linux, **và** stage 3D — tái dùng thật, không phải suy đoán.

### A.4. Ma trận ứng viên (cập nhật bảng của hội đồng — thêm cột «bằng chứng hôm nay»)

| Ứng viên | Android/iOS | Windows | Linux/Web | Dep mới | Bằng chứng hôm nay | Rủi ro chính |
|---|---|---|---|---|---|---|
| **WebView + Push-Once (spike S0-4)** | ✅ `webview_flutter` | ✅ `webview_win_floating` *(spike dùng package này, không phải `webview_windows` — Red Team nên sửa bảng gốc)* | ❌ chủ động R0-Vector | **0** | **code + test sẵn trong repo** (A.3.1–2) | Nền trong suốt; RAM WebView chạy cùng Piper; chưa có GLB để eyeball |
| `flutter_3d_controller` | ? | ❓ | ❓ | Có pubspec | Không hiện diện trong repo; chưa chứng minh morph 7 kênh/tuần | Nghi dựa `model-viewer`; theo rubric «claim không có bằng chứng = tự động hạ hạng» |
| **Không ship 3D** (2D mesh = final) | — | — | — | 0 | Mesh 2D A+B1+B2+C+A.2 (PR #332) + Lottie sẵn | Mất «wow factor» luyện phát âm 3D |

### A.5. Khuyến nghị của agent thi công (CHƯA lock — để Red Team bắn)

1. **Giữ «không ship 3D» là ứng viên chính thức** trên bàn (đồng ý đề xuất của hội đồng —
   sau khi 2D mesh qua mắt owner ở PR #332, đây hoàn toàn có thể là kết luận tối ưu).
2. Nếu ship: **WebView + Push-Once** là ứng viên duy nhất có code + test hôm nay;
   `flutter_3d_controller` tự hạ hạng theo rubric vì thiếu bằng chứng morph/tuần.
3. Cổng an toàn đã code sẵn (gate + memory-pressure + Linux/Web R0) ⇒ rủi ro spike còn lại
   chủ yếu là «trông không đẹp», không phải «treo máy».
4. **Gợi ý quyết định 2 bước** (rẻ hơn gộp một): (a) R3D-V1 lock *engine* =
   WebView+Push-Once nếu Red Team không bắn hạ được bằng chứng A.3; (b) *ship/kill R1*
   chốt ở cổng quyết định riêng sau khi có `sara_bodhi_v1.glb` + eyeball trên máy thật.

---

## B. 5 mục owner cần dán — trạng thái

| # | Mục | Trạng thái |
|---|---|---|
| 1 | Toàn văn / phần quyết định ADR-0099 | ✅ trích D1–D6 tại §0.1; toàn văn: `docs/adr/0099-linh-vat-render-2d-default-3d-ondemand.md` (trong PR #332) — ghi kèm status **proposed** |
| 2 | Draft «V1 renderer decision» của agent | ✅ §A ở trên |
| 3 | `pubspec.yaml` (webview còn, 0 dep 3D) | ✅ §A.3.3 |
| 4 | `flutter analyze` + `sara_portrait_mesh_test.dart` trên PR #332 | ⏳ **chưa chạy được** (sandbox không Flutter SDK); guard CI local xanh (`refresh_readme_stats --check`, `kanban_index --check`) — chờ owner/CI chạy, sẽ ghi vào sổ quyết định «2D mesh đã xanh» |
| 5 | Trạng thái asset GLB | ✅ §A.3.4 — 0 GLB trong repo |

## C. Sẵn sàng trả lời 6 câu chất vấn (nháp từ repo — Red Team bắn tự do)

1. **ADR-0099 lock «2D-on-demand» theo nghĩa nào?** → §0.1: 2D mặc định + 3D tùy chọn
   on-demand; KHÔNG phải «chỉ 2D, không 3D bao giờ». Vòng renderer cần tồn tại. (ADR đang
   `proposed` — nếu owner ratify nguyên văn thì kết luận này cố định.)
2. **Linux có trong phạm vi 3D?** → Cả ba tầng (ADR-0099 D2, gate, stage) đều chốt
   Linux/Web = **vĩnh viễn R0-Vector**. Khuyến nghị giữ nguyên (đồng ý hội đồng).
3. **`webview*` dùng cho gì, tái dùng được?** → §A.3.5: từ điển / web reader / auth
   handoff / trình duyệt Linux / stage 3D — và spike **đã tái dùng thật**.
4. **GLB `sara_bodhi_v1` đã tồn tại?** → Chưa (§A.3.4). Vòng này lock engine + brief asset.
5. **Ngân sách RAM trần cho R1 khi chạy cùng Piper?** → Code hiện khóa **RAM thiết bị
   < 3 GB** + lùi khi memoryPressure; **trần per-process chưa có con số** — cần owner chốt.
   Tham chiếu đối chiếu: ADR-0099 ước WebView 3D **80–150 MB**; Piper theo hội đồng
   **~378 MB**. Đo được trên máy thật ở bước eyeball.
6. **Nếu kill 3D?** → Amend ADR-0099 D2/D5 một dòng «3D = non-goal»; **LS-P1-2 không mất
   gì** — gate + bridge + test đã xong, còn lại brief asset + visual QA → đóng card, giữ
   spike như experimental. Không đụng ADR-0066/0067.

## D. Pre-register (transcribe nguyên đề xuất của hội đồng)

- **Phạm vi duy nhất:** engine R1-3D cho Sara, hoặc «không ship 3D» (2D mesh = final).
- **Non-goals:** viseme set, timing tiers, UX toggle, network policy (đã D-locked).
- **Rubric pass:** mọi ứng viên phải có bằng chứng **per-frame morph control (7 kênh)** trên
  từng nền tảng mà nó claim; claim không có bằng chứng = tự động hạ hạng.
- **Kill criteria khóa trước:** spike LS-P1-2 fail ≥2/4 nền tảng mục tiêu, hoặc ΔRAM vượt
  ngân sách khi chạy cùng Piper, hoặc không nạp được GLB local → **R1 bị kill, 2D mesh là
  sản phẩm cuối**, không thử ứng viên thứ 3.
- **Câu hỏi chất vấn:** 6 câu tại §C (đánh số khớp).
- **Lịch đề nghị:** V1 đề xuất → V2 Red Team → V3 chốt (2–3 lượt).

# THƯ 46 — WP0: Báo cáo khảo sát & khuyến nghị Go/No-Go (VieNeu v3 Nano)

> MÃ VIỆC: `VIENEU-NANO-001` · WP: **WP0** (khảo sát, chưa code/dependency)
> TRẠNG THÁI: ✅ WP0 xong — **CHỜ HUB duyệt Go/No-Go bằng văn bản trước WP1**
> SHA báo cáo: `65eff5015c2d60b625fcfaab9fb1aabbe59975ae` (commit nhận việc + WP0)
> Cơ sở kiểm: repo HEAD `8c60917`; asset VieNeu tham chiếu commit `2e3532fd`
> Ngày: 2026-12-25 · Tác giả: agent I4U (Arena)

---

## 1. Tóm tắt phát hiện (điểm mấu chốt)

1. **Nano là engine ONNX riêng biệt, không cùng họ với Turbo.** Upstream `pnnbao97/VieNeu-TTS` có cả `v3_turbo` (ggml/audio.cpp) và `v3nano` (ONNX, CPU-only, torch-free) — hai đường inference hoàn toàn khác. App hiện chỉ chạy Turbo qua `audio.cpp`.
2. **Pinned `audio.cpp` (v0.9.4, `f7ac446`) KHÔNG hỗ trợ Nano.** `model_specs/` chỉ có `vieneu_v3_turbo.json` + `neutts.json`; bản `main` mới nhất cũng không có `vieneu_v3_nano.json`. Nano **không thể** chạy qua đường `audio.cpp` hiện tại → phải tích hợp ONNX Runtime (ORT) riêng.
3. **Catalog Nano có thật, 11 giọng, khớp danh sách Owner.** `voices_v3_nano.json` @ `2e3532fd` có đúng 11 preset trùng tên Owner. Mỗi preset = **192-d x-vector + [50,256] style tokens** (khác hẳn Turbo dùng acoustic `ref_codes`). `default_voice` = **Minh Quân**, **không phải Adam** như Owner ghi — điểm lệch nhỏ cần HUB/Owner xác nhận.
4. **Thông số Nano xác minh từ mã nguồn khớp giả thuyết thư:** `SAMPLE_RATE = 24000` (khác Turbo 48 kHz), `steps` 16 mặc định, **8 + `sway=-1` ≈ 2× nhanh**, `cfg` (CFG) 3.0, 4 graphs ONNX + `config.json` + `constants.npz`.
5. **Rủi ro cổng Go lớn nhất: license phân phối model/graphs Nano.** Nguồn chính là HuggingFace `pnnbao-ump/VieNeu-TTS-v3-Nano` (không phải GitHub) → sandbox không truy cập được để kiểm license/kích thước. Code `pnnbao97/VieNeu-TTS` là Apache-2.0, nhưng **license của trọng số/model trên HF chưa rõ**.
6. **Không đo được RTF/kích thước trên máy thật trong sandbox** (không Flutter/Dart SDK, không máy Android) → đo thuộc WP4.

---

## 2. Bảng chứng cứ (có chứng cứ, cập nhật so với thư giao)

| Thành phần | URL / Revision | Ngày | License | ABI / nền tảng | Kích thước tải/đĩa | ID / prefs / clone tương thích | Rủi ro | Đánh dấu |
|---|---|---|---|---|---|---|---|---|
| **audio.cpp** (pin) | `0xShug0/audio.cpp` @ `f7ac446` = v0.9.4 | 2026-11-05 | **Apache-2.0** (ShugoAI LLC — đọc tệp LICENSE, gh báo `NOASSERTION` do không tự nhận diện tên) | ggml, CPU, cross-platform (đã build Android/Win) | không bundle model | họ `vieneu_v3_turbo` hoạt động; **không có họ Nano** | pin cũ (2026-11-05), main chưa có Nano | 🔧 **giữ** Turbo; **không** dùng cho Nano |
| **Turbo GGUF / model** | user-import on-demand; asset `voices_v3_turbo.json` từ commit `2e3532fd` (blob `3e07d6d`) | — | Apache-2.0 (asset metadata) | GGUF ggml, arm64 | chưa đo (do người dùng import) | 25 preset, default Hải Đăng; alias cũ | — | ✅ giữ nguyên, không đổi |
| **voices_v3_turbo.json** | trong repo `assets/tts/vieneu/` | — | Apache-2.0 | — | 180 KB | 25 preset; Mỹ Duyên/Đức Trí = **Nam** | — | ✅ giữ, namespace `turbo/<id>` |
| **voices_v3_nano.json** | `pnnbao97/VieNeu-TTS` @ `2e3532fd`, `src/vieneu/assets/` | — | Apache-2.0 (file asset) | — | ~2,3 MB (có embedding) | **11 preset**, default **Minh Quân**; mỗi preset 192-d x-vector + 50×256 style | cùng tên ≠ cùng miền (Mỹ Duyên/Đức Trí = **Bắc** ở Nano) | ✅ dùng làm catalog chuẩn, namespace `nano/<id>` |
| **VieNeu-TTS SDK** (`pnnbao97`) | `pnnbao97/VieNeu-TTS` (main) | push 2026-12-25 | **Apache-2.0** | Python ref; có `v3nano.py` + `v3_turbo_serve` | — | code tham chiếu | — | ✅ tham chiếu; không bundle code |
| **sea-g2p** (pin) | `pnnbao97/sea-g2p` @ `dae5ca8` | push 2026-12-20 | **Apache-2.0** | Rust → `libsea_g2p_rs.so` (arm64) | nhỏ (thư viện + `sea_g2p.bin`) | dùng chung Turbo & Nano (cùng pipeline g2p tiếng Việt) | — | ♻️ **tái dùng** cho Nano |
| **Nano model/graphs** | **HuggingFace** `pnnbao-ump/VieNeu-TTS-v3-Nano` (`repo_type=model`) | ? | **CHƯA XÁC MINH** (HF, ngoài GitHub → sandbox không truy cập) | ONNX, CPU | **CHƯA ĐO** (thư gợi ý upstream ~280 MB / fp16 141–204 MB, clone 95–110 MB — chỉ là giả thuyết) | 4 graphs + config + constants + clone graphs | **license phân phối trọng số chưa rõ** | ⚠️ **chưa xác minh** — cổng Go |
| **khanhphan/sonabooks-vieneu-onnx** (repack) | 404 trên GitHub | — | CHƯA XÁC MINH | — | — | mốc khảo sát thay thế | không tìm thấy trên GitHub | ⚠️ chưa xác minh |
| **vieneu-tts-rs** (Rust) | 404 trên GitHub | — | CHƯA XÁC MINH | — | — | mốc khảo sát thay thế | không tìm thấy trên GitHub | ⚠️ chưa xác minh |

**Ghi chú chéo:** `pnnbao-ump/VieNeu-TTS-v3-Nano` và `-v3-Turbo` (HF) đều 404 qua `gh api` → nằm trên HuggingFace, **ngoài các host sandbox được phép** → không kiểm được license/kích thước từ đây.

---

## 3. Kiểm Nano 16 steps / 8 steps + sway (từ `v3nano.py`)

Xác minh trực tiếp từ mã nguồn upstream — **khớp giả thuyết thư giao**:

| Thông số | Giá trị | Nguồn |
|---|---|---|
| `SAMPLE_RATE` | **24000** (khác Turbo 48000) | `v3nano.py: SAMPLE_RATE = 24_000` |
| `steps` (Euler) | **16 mặc định**; **8 ≈ 2× nhanh + `sway=-1`** | docstring: *"16 default; 8 is ~2x faster and still intelligible — pair it with sway=-1"* |
| `cfg` (CFG) | **3.0** | docstring: *"cfg … 3.0"* |
| Graphs | `text_encoder.onnx`, `duration_predictor.onnx`, `vector_estimator.onnx`, `codec_decoder.onnx` + `config.json` + `constants.npz` | `_GRAPH_FILES` |
| Clone graphs | `speaker_encoder.onnx`, `codec_encoder.onnx`, `reference_encoder.onnx` | `_CLONE_FILES` |
| Denoiser | `denoiser.onnx` (tùy chọn, fallback copy của Turbo) | `_DENOISER_FILE`, `_TURBO_REPO_FOR_DENOISER` |
| Preset layout | 192-d x-vector + [50,256] style tokens | `meta.note`, `prepare_reference` |

→ **Kết luận WP0:** Nano 16 steps là revision chuẩn, và 8 steps + sway −1 khả thi về mặt tham số (chỉ đổi inference param, không model riêng, không nhánh/native riêng) — **miễn là WP1 nạp được graphs**. Chất lượng prosody 8 steps "vẫn hiểu được" là nhận định Owner/upstream, **chưa đo trên máy thật** (WP4).

---

## 4. Đề xuất đường tích hợp (ít native nhất, arm64, reuse sea-g2p)

**Nguyên tắc:** Nano là engine riêng → tách hẳn khỏi đường Turbo; dùng **ONNX Runtime** chứ không dùng `audio.cpp`.

1. **Runtime:** thêm **ONNX Runtime** (Microsoft, **MIT**) cho Android **arm64-v8a** qua AAR chính thức (`com.microsoft.onnxruntime:onnxruntime-android`). ORT hiện **chưa là dependency** Flutter của app — đây là net-new, nhưng app **đã có sẵn cơ chế on-demand `.onnx`** (sherpa-onnx Parakeet) và import `.gguf` thủ công (VieNeu Turbo) → tái dùng luồng giao hàng.
2. **G2P:** tái dùng `libsea_g2p_rs.so` (pin `dae5ca8`) — Nano vẫn cần grapheme→phoneme tiếng Việt, cùng pipeline Turbo. Không thêm native g2p.
3. **Graphs:** nạp 4 graphs + `config.json` + `constants.npz` từ **download on-demand có consent** (thông báo dung lượng, kiểm đĩa, có tiến độ/hủy — đúng luật thư). **Không nhúng model vào APK, không tự tải lúc mở app.** Ưu tiên mirror asset sang nơi có license rõ (GitHub Release của owner) thay vì phụ thuộc token HF.
4. **Namespace & validator:** catalog Nano riêng `nano/<id>`, validator tách khỏi Turbo (16 codebooks / embedding khác format). **Không đè ID Turbo.** Preset mặc định theo catalog (`Minh Quân`), giữ lựa chọn Turbo đã lưu của người dùng.
5. **Sample rate:** đầu ra 24 kHz → resample vào đường phát hiện có (Turbo đã downmix 48k stereo→mono; thêm bước 24k→tốc độ phát). Header WAV phản ánh sample rate thực.
6. **Profile routing (sau WP1 đạt):** `turbo` mặc định | `nano16` | `nano8` (khi đạt gate). Truyền `steps/sway/cfg` thực xuống runtime; cache key phân biệt profile+model/revision+giọng+steps+cfg/sway.
7. **Clone Nano:** để task riêng `VIENEU-NANO-CLONE` (chỉ sau preset, chỉ nếu graphs tương thích + HUB duyệt chi phí nhỏ). Không chặn preset, không tự mở rộng.

---

## 5. So sánh phương án

| Phương án | Ưu | Nhược | Kết luận WP0 |
|---|---|---|---|
| **A. ORT riêng cho Nano** (đề xuất) | Ít native mới (chỉ AAR ORT + reuse sea-g2p); khớp chính xác kiến trúc upstream; arm64 có sẵn | ORT net-new dependency; license trọng số HF chưa rõ | ✅ khả thi nhất; phụ thuộc điều kiện license (§7) |
| **B. Mở rộng audio.cpp thành họ `vieneu_v3_nano`** | Dùng lại native đã có | Pinned v0.9.4 **không có** họ Nano; main cũng chưa có; phải nâng audio.cpp + port Nano sang ggml — rủi ro cao, trái giả thuyết thư | ❌ không nên; vi phạm "ít native nhất" |
| **C. Repack ONNX (`khanhphan/sonabooks-vieneu-onnx`) / Rust (`vieneu-tts-rs`)** | (mốc khảo sát) | **404 trên GitHub**, không xác minh được license/compatibility | ⚠️ chưa xác minh; chỉ cân nhắc nếu A tắc vì license |

---

## 6. Rủi ro & điểm CHƯA XÁC MINH (ghi rõ, không bịa)

- 🔴 **License phân phối trọng số Nano trên HF `pnnbao-ump/VieNeu-TTS-v3-Nano` CHƯA XÁC MINH.** Code Apache-2.0 nhưng trọng số model thường có license riêng trên HF. **Đây là cổng Go/No-Go.** → Cần HUB/Owner xác nhận hoặc mirror sang nơi license rõ.
- 🟠 **Kích thước tải/đĩa Nano CHƯA ĐO** (sandbox không tải được HF). Số ~280 MB / fp16 141–204 MB / clone 95–110 MB chỉ là giả thuyết upstream → không lấy làm cam kết.
- 🟠 **RTF / chất lượng / prosody / rớt âm câu dài CHƯA ĐO** — chỉ đo được trên máy Android thật yếu (WP4). Owner lưu ý Nano có thể phẳng prosody, yếu tiếng Anh xen tiếng Việt, chunk ngắn ngắt nghỉ, không frame-streaming.
- 🟡 **`default_voice` Nano = Minh Quân, không phải Adam** như Owner ghi. Cần HUB/Owner xác nhận giọng mặc định chuẩn.
- 🟡 **Cùng tên ≠ cùng miền/timbre:** Mỹ Duyên/Đức Trí = **Nam** (Turbo) nhưng **Bắc** (Nano); Minh Quân/Anh Khôi/Mạnh Dũng **không có** trong Turbo catalog (chỉ alias). → bắt buộc namespace `nano/<id>` riêng, không áp alias Turbo.
- 🟡 **Repack/alt (C)** chưa xác minh (404 GitHub).

---

## 7. Khuyến nghị Go/No-Go

**→ GO CÓ ĐIỀU KIỆN cho WP1 (spike Nano preset tiếng Việt trên Android):**

- **Điều kiện 1 (cổng):** HUB/Owner xác nhận **license phân phối** của model/graphs Nano (`pnnbao-ump/VieNeu-TTS-v3-Nano`) tương thích với phát hành app — hoặc mirror asset sang nơi có license rõ (GitHub Release owner). **Nếu không rõ license → No-Go** (không đóng gói trọng số chưa rõ license).
- **Điều kiện 2:** Chấp nhận RTF/kích thước/quality **đo ở WP4 trên máy thật yếu**, không đo ở WP0 (sandbox không có thiết bị/SDK).
- **Điều kiện 3:** Giữ nguyên Turbo làm mặc định; Nano là profile tùy chọn; không đổi voice ID Turbo, không tự tải model lúc mở app.

**Lý do Go:** catalog Nano có thật (11 giọng, khớp Owner), kiến trúc ONNX rõ ràng, đường arm64 qua ORT tồn tại, sea-g2p tái dùng được, code tham chiếu Apache-2.0. Mọi giả thuyết thư (16/8 steps, sway −1, cfg 3.0, 24 kHz) **đã xác minh từ mã nguồn**.

**No-Go tức thì nếu:** (a) license trọng số Nano không thể làm rõ, hoặc (b) WP1 không nạp được graphs trên arm64 thực.

---

## 8. SHA / commit / danh sách file

- `65eff5015c2d60b625fcfaab9fb1aabbe59975ae` — `VIENEU-NANO-001 WP0: nhận việc, dòng AGENT-SYNC` (commit nhận thư + WP0)
- Cơ sở kiểm repo: `8c60917` (hub giao THƯ-46)
- Asset tham chiếu: `pnnbao97/VieNeu-TTS` @ `2e3532fd` (voices_v3_nano.json, voices_v3_turbo.json)
- Pin: audio.cpp `f7ac446`, sea-g2p `dae5ca8`, llama.cpp `d7fa69b`
- File báo cáo: `docs/Bangiao/THU-46-VIENEU-NANO-WP0-BAO-CAO.md`
- PR khai báo sớm: #402 (draft, base `arena/01a0251e-in4up`)

**Dừng ở đây — chờ HUB duyệt Go/No-Go bằng văn bản trước WP1. Chưa sửa code/dependency sản phẩm.**

---

## Cập nhật 2026-12-26 — đối chiếu nguồn sau phản hồi HUB

Nguồn quyết định: PR #402, comment HUB 07:11 và 07:18 UTC (GO có điều kiện cho spike WP1; không phải nghiệm thu).

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| Model card `pnnbao-ump/VieNeu-TTS-v3-Nano` | ✅ đã đọc trực tiếp | Mục Usage Rights & Licensing FAQ + License: Apache-2.0 cho graph, config, constants, preset. Chưa đối chiếu revision/commit. |
| Mâu thuẫn model card | ⚠️ ghi nhận | Intro “6 preset voices” vs bảng “11”; default ghi `Adam` vs catalog `voices_v3_nano.json` default `Minh Quân`; card ghi `constants.npz` vs release mirror `constants.json`. |
| HF truy cập từ sandbox | ❌ không kết nối được | Không tải được graph/weights từ HF. |
| Mirror `hieuka001/sachnoi-offline` `vieneu-nano-v1` | ⚠️ chỉ metadata | Repo license “none”; release tự khai Apache-2.0; 7 tệp có digest SHA-256 theo API; tải bị chặn (redirect tới objects.githubusercontent.com không kết nối được). Chưa tải, chưa kiểm digest thực tế. |
| `pnnbao97/sea-g2p` | ✅ Apache-2.0 | Commit `dae5ca8` tồn tại (2026-09-23); PyPI `sea-g2p` 0.13.0 (Apache Software License). Chưa kiểm tương thích với Nano. |
| `pnnbao97/VieNeu-TTS` (catalog 11 giọng) | ✅ Apache-2.0 (repo) | Đã xác nhận cấu trúc 192-d + 50×256 ở WP0; default Minh Quân khác model card. |
| Nano 16 bước / 8 bước + sway −1 | ⚠️ chưa chạy | Model card ghi 16 bước mặc định, 8 bước + sway −1 là tùy chọn trên cùng graph. Chưa kiểm được vì không có graph. |
| Kích thước graph | ⚠️ ước tính | Model card ~280 MB khi chạy; metadata mirror cộng ~282 MB cho 4 graph. Chưa đo tệp thật. |
| RTF / chất lượng | ❌ chưa đo | Số 0.22 (16 bước) và 0.11 (8 bước) là số của tác giả trên một CPU desktop, không phải của dự án; không áp dụng cho Android. |
| ORT arm64 ABI / chi phí | ❌ chưa đo | |

Kết luận cập nhật: điều kiện license cho spike đã có chứng cứ công khai từ model card (đọc trực tiếp) nhưng chưa pin revision; việc tải tệp và kiểm digest đang bị chặn bởi mạng của sandbox. Chưa có số đo Android. Turbo vẫn mặc định.

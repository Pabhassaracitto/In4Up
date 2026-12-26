# THU-46 / VIENEU-NANO-001 — WP1 trạng thái (cổng license chưa đạt)

Ngày: 2026-12-25. Nhánh: `arena/2aac3558-in4up`. Cơ sở: WP0 (`020e581`).

## 1. Điều kiện HUB đã duyệt
HUB: "Được, hãy nhận nơi licence minh bạch" — chỉ lấy trọng số Nano từ **nơi/mirror có license minh bạch**, KHÔNG lấy trực tiếp từ HF `pnnbao-ump/VieNeu-TTS-v3-Nano`.

## 2. Kết quả kiểm tra nguồn (chỉ đọc, không tải trọng số)

| Nguồn | Nội dung | License | Kết luận |
|---|---|---|---|
| `pnnbao97/VieNeu-TTS` (GitHub, code gốc) | catalog `voices_v3_nano.json` 11 giọng | Apache-2.0 (repo) | Dùng được cho **catalog giọng**. Đã xác nhận cấu trúc: 11 preset, mỗi preset `speaker_emb` 192 số, `style` 50×256, default Minh Quân. |
| `thanh-tl/vieneu-nano-rs` (GitHub, Rust + ORT) | code + `models/voices_v3_nano.json` + `config.json` + `NOTICE` | Apache-2.0 (repo) | **KHÔNG phải mirror trọng số.** `scripts/prepare_models.py` tải 4 graph ONNX từ **chính repo HF** `pnnbao-ump/VieNeu-TTS-v3-Nano` (`hf_hub_download`). `NOTICE` ghi "software and models developed by Pham Nguyen Ngoc Bao", **không nêu license riêng cho model**. ⇒ Không đạt điều kiện. |
| HF `pnnbao-ump/VieNeu-TTS-v3-Nano` | 4 graph ONNX | **chưa xác minh** | Sandbox không truy cập được huggingface.co (ngoài allowlist) nên không đọc được model card / license. |

Không tìm thấy mirror trọng số Nano có license minh bạch trên GitHub/PyPI (tìm kiếm: `vieneu v3 nano onnx`, PyPI `vieneu`/`vieneu-nano`/`vieneu-tts` — các gói PyPI là Apache-2.0 nhưng là SDK, không phải trọng số Nano).

## 3. Việc chưa làm (có chủ đích)
- **Không tải** 4 graph ONNX (vì nguồn duy nhất là HF, chưa đạt điều kiện).
- **Không đo** RTF, kích thước ORT AAR, kích thước graph trên Android: `chưa đo được` (không có Flutter/Android SDK, không có thiết bị, không có trọng số).
- **Không thêm** `assets/tts/vieneu/voices_v3_nano.json` vào repo: file 2.3 MB sẽ đi vào APK. Catalog giữ ở nguồn ngoài đến khi có quyết định.
- Namespace đề xuất: `nano/<id>`. Lưu ý kỹ thuật: `sanitizeVieneuVoiceId` cấm ký tự `/` trong id, nên id trên đĩa phải dùng tiền tố an toàn (ví dụ `nano__<id>`); id logic vẫn hiển thị là `nano/<id>`.

## 4. Lựa chọn cần HUB/Owner quyết định
1. Cung cấp địa chỉ một mirror trọng số có license minh bạch (ví dụ release/repo ghi rõ license cho model) → WP1 tiếp tục tải graph và spike ORT.
2. Hoặc cho phép tiến hành phần **code không cần trọng số** trước (parser catalog Nano 192-d + style 50×256, namespace `nano/<id>`, test bằng fixture nhỏ tổng hợp), để trọng số chờ mirror.
3. Hoặc dừng WP1 ở đây và báo No-Go tạm thời cho đến khi có mirror.

Turbo vẫn là mặc định; không đổi `kVieneuDefaultVoiceId`.

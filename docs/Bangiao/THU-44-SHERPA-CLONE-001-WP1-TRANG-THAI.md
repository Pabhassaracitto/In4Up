# SHERPA-CLONE-001 — WP1 (spike) trạng thái

> Mã việc: `SHERPA-CLONE-001` · THƯ-44 · Nhánh: `arena/bf1dd1f3-in4up`
> Căn cứ: GO CÓ ĐIỀU KIỆN của HUB cho spike code (comment PR #401, `8087956497`).
> Trạng thái: **spike code đã viết; AT-WP1 CHƯA ĐẠT.** Không chuyển sang WP2 sản phẩm/UI.
> Không phải Go phát hành. Không merge, không release.

## 1. Phạm vi đã làm

| Hạng mục | Kết quả |
|---|---|
| Giữ `sherpa_onnx` 1.13.8 | Không đổi `pubspec.yaml`, `pubspec.lock`, `abiFilters` (đã kiểm bằng git diff của nhánh). |
| Code spike | `packages/in4up_stt/lib/tts/sherpa_zipvoice_contract.dart` — hàm thuần, không FFI, không nạp model. |
| Test spike | `test/tts/zipvoice_spike_contract_test.dart` — 20 ca (cờ, vai trò file, WAV, yêu cầu). |
| Cờ | `kSherpaZipVoiceSpikeEnabled` mặc định **false** (`--dart-define=IN4UP_ZIPVOICE_SPIKE=true` mới bật). Không có chỗ nào trong app gọi module này. |
| Piper / VieNeu / STT / VAD / chọn giọng | Không đụng. Không có file nào được sửa ngoài hai file mới ở trên và tài liệu này. |
| Model / vocoder | Không tải, không nhúng, không tự tải. |

## 2. Lỗi native upstream (sherpa-onnx #4051) và cách chặn

**Triệu chứng upstream:** trong `offline-tts-zipvoice-model.cc` (v1.13.8), `kept_frames = num_frames - prompt_feat_len`; khi `num_frames <= prompt_feat_len` (văn bản quá ngắn so với mẫu tham chiếu, và `speed > 1` làm số khung giảm) thì phép `copy` và tạo tensor vượt bộ nhớ. Bản 2.0.0 chỉ thêm kiểm tra `num_frames <= prompt_feat_len` và trả về null, không đổi kiến trúc.

**Vì sao không vá native:** ứng dụng dùng binary dựng sẵn từ pub (`sherpa_onnx_android_arm64 1.13.8`). Sandbox không có NDK/Flutter, nên không build được lại `.so`. Backport C++ là việc riêng và cần quyết định HUB.

**Biện pháp đã làm (fail-closed ở Dart, chưa phải chứng minh):**

| Điều kiện | Mã lỗi | Ghi chú |
|---|---|---|
| `speed != 1.0` | `speedNotAllowed` | Chặn đúng vùng `speed > 1` của #4051. |
| văn bản đích ngắn hơn transcript (ký tự) | `textShorterThanReference` | **Heuristic.** `num_frames` thật phụ thuộc encoder và chưa đo. Không coi là chứng minh. |
| ngôn ngữ ngoài en/zh | `languageUnproven` | Theo WP0 và GO: không có bằng chứng tiếng Việt. |
| transcript/văn bản rỗng, numSteps ngoài 1–8 | tương ứng | Kiểm đầu vào. |

**Chưa chứng minh:** rằng mọi tổ hợp văn bản/mẫu/steps với `speed = 1.0` đều an toàn trên 1.13.8. Không có test native nào đã chạy để xác nhận điều này.

## 3. Ràng buộc WAV mẫu

Spike yêu cầu PCM16, mono, 24 kHz, 3–10 s. Đây là khuyến nghị của PoC cộng đồng và tài liệu upstream, không phải yêu cầu API đã kiểm riêng. Header được đọc bằng bộ phân tích RIFF tự viết (kiểm chunk `fmt `/`data`, cắt cụt, thiếu chunk).

## 4. Kiểm chứng đã chạy

| Lệnh / kiểm | Kết quả |
|---|---|
| Kiểm tra cú pháp Dart | **Không chạy được:** không có Dart/Flutter SDK trong sandbox; npm/PyPI không có gói Dart SDK; `storage.googleapis.com` không truy cập được. |
| `flutter test test/tts/zipvoice_spike_contract_test.dart` | **Chưa chạy.** |
| CI | **Chưa chạy.** `app_analyze.yml` chỉ chạy các file test được liệt kê; file mới không nằm trong danh sách. Cần HUB ủy quyền sửa workflow hoặc thêm vào bước phù hợp. |
| `git diff` cho `pubspec*.yaml` và `build.gradle.kts` | Không có thay đổi. |

## 5. Cổng AT-WP1 (theo thư + GO)

| Cổng | Trạng thái | Lý do |
|---|---|---|
| Build Android `arm64-v8a` | **Chưa đạt** | Không có Flutter SDK, không chạy được Gradle. |
| Piper `vi_VN-vais1000-medium` đọc được | **Chưa đạt** | Không có thiết bị Android, không tải được model. |
| Piper `vi_VN-vivos-x_low` đọc được | **Chưa đạt** | Như trên. |
| STT sherpa chạy | **Chưa đạt** | Như trên. |
| VAD sherpa chạy | **Chưa đạt** | Như trên. |
| ZipVoice native với văn bản ngắn (kiểm lỗi #4051) | **Chưa đạt** | Không tải được model (`release-assets` và HuggingFace không truy cập được). |
| ABI arm64 còn nguyên | Đã kiểm bằng tệp cấu hình | Lockfile vẫn có `sherpa_onnx_android_arm64 1.13.8`. Chưa kiểm bằng build thật. |
| Footprint APK, dung lượng model thực đo | **Chưa đo** | Không có build và không tải được model. |
| RAM / RTF / thời gian nạp | **Chưa đo** | Như trên. |

## 6. Kế hoạch kiểm native khi có model (đề xuất)

1. Lấy `sherpa-onnx-zipvoice-distill-int8-zh-en-emilia` và `vocos_24khz.onnx` từ GitHub release, kiểm sha256 theo digest GitHub API đã ghi trong báo cáo WP0.
2. Dùng Python wheel `sherpa-onnx==1.13.8` (có trên PyPI, cùng lõi native) để chạy trong **tiến trình con**, vì lỗi native có thể `_Exit`.
3. Ca cần chạy: văn bản đích 1–2 từ với mẫu 8–10 s, ở `speed = 1.0` và `speed = 1.2`, và `numSteps` 1, 4, 8. Ghi exit code và log.
4. Chỉ khi các ca ở `speed = 1.0` đều thoát sạch mới cân nhắc mở rộng. Ca `speed = 1.2` chỉ để xác nhận việc chặn là đúng, không dùng để mở.
5. Nếu có ca làm tiến trình chết ở `speed = 1.0`, dừng và báo HUB. Không mở chức năng.

## 7. Kết luận

- Spike code và test đã viết, cờ tắt mặc định, không chạm đường TTS hiện có.
- Chưa có bằng chứng biên dịch hay chạy test. Đây là lỗi cần báo rõ, không thể coi là đạt.
- Lỗi native upstream chưa được kiểm chứng. Chặn ở Dart là biện pháp tạm thời, không phải bản vá.
- Chưa đạt cổng AT-WP1. Không tiến tới WP2 cho đến khi HUB nhận kết quả và duyệt tiếp.
- Test chưa được đưa vào CI. Cần HUB quyết định cách chạy.

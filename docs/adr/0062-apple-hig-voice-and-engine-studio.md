# ADR-0062 — Kiến trúc 5 Tầng Inset-Grouped chuẩn Apple HIG cho Trang «Giọng đọc & engine»

- **Trạng thái**: Chấp thuận (`Accepted`)
- **Ngày**: 2026-11-24
- **Tham chiếu**: `docs/plans/PLAN-058-apple-hig-voice-and-engine-studio.md`, ADR-0021 (`READ-UI-120`), ADR-0028 (`SEA-G2P`), ADR-0030 (`PSRC-236`), ADR-0055 (`PLAN-057`)

---

## Bối cảnh

Sau khi `ADR-0030` tách `TtsSettingsSection` sang trang riêng `ReadVoiceSettingsPage`, bản thân `TtsSettingsSection` vẫn là một cột phẳng gần 3.000 dòng mã: người dùng muốn đổi giọng đọc hằng ngày hoặc sắp xếp thứ tự nguồn phát phải cuộn qua toàn bộ khu vực nạp mô hình `.gguf`, tải từ điển `sea_g2p.bin` và phòng thu *Voice Clone* (những tác vụ thiết lập thỉnh thoảng). Đồng thời, `ReaderVoiceTile` vẫn mở `SimpleDialog` kiểu cũ, tiêu đề phụ `'Text-to-Speech'` và `'Chế độ phát'` chưa chuẩn hoá đa ngôn ngữ, và bảng màu tím mặc định lệch tông với không gian Đọc (`AppColors.accentRead`).

## Quyết định

1. **Phân tầng Thông tin 5 Nhóm theo Chuẩn *iOS Spoken Content* (`Progressive Disclosure`)**:
   - **Tầng 1 — Tổng quan & Chế độ phát (`Active Routing Hero & Priority Mode`)**: Tóm tắt ngay nguồn phát ưu tiên số #1 đang bật, số nguồn dự phòng và bộ chọn chế độ mạng (`TtsPriority`).
   - **Tầng 2 — Thứ tự nguồn phát (`_EngineOrderSection`)**: Đưa lên ngay dưới chế độ phát để luồng quyết định *«Chế độ mạng → Thứ tự bộ máy → Chọn giọng từng bộ máy»* diễn ra tự nhiên từ trên xuống dưới.
   - **Tầng 3 — Giọng đọc & Mô hình theo bộ máy**: Tổ chức thành các ngăn gập điều kiện tức thời (không dùng `AnimatedSize` / `AnimatedCrossFade` để giữ an toàn GPU Mali/Adreno):
     - *Microsoft Edge Neural* (`EdgeVoicePicker` — mở sẵn mặc định).
     - *VieNeu-TTS On-Device* (`_VieneuVoicePicker` đặt ngay đầu ngăn; bên dưới tách gọn ngăn *Quản lý Model `.gguf` & Từ điển `sea_g2p.bin`* và ngăn *Tạo giọng từ mẫu thu âm `VoiceCloneSection`*).
     - *Piper / Sherpa Offline* (`_PiperVoicePicker`).
   - **Tầng 4 — Ghi đè theo nơi đọc (`ReaderVoiceTile` × 4 trình đọc)**: Nhóm riêng kèm số lượng trình đọc đang ghi đè; thay `SimpleDialog` bằng *Modal Bottom Sheet* chuẩn Apple HIG (`AppColors.surfaceModal`).
   - **Tầng 5 — Máy chủ API, Bộ nhớ đệm & Chẩn đoán**: Gom `ServerApiSyncSection`, `_CacheSection`, `_EngineStatusSection` và `_LicenseSection` vào khu vực quản trị gọn sạch ở cuối trang.

2. **Không tạo lối phát thứ hai (`ADR-0021 D1`)**:
   - Trang cài đặt giọng đọc chỉ cấu hình nguồn phát, giọng đọc, model và nghe thử mẫu giọng nội bộ của bộ chọn VieNeu (`previewVieneuVoice`); tuyệt đối không gọi `speakLine`, `speakAll` hay `setTtsSpeed` của trình đọc tài liệu.

3. **Đồng bộ Bảng màu & Đa ngôn ngữ (Quy tắc vàng #5)**:
   - `ReadVoiceSettingsPage` truyền `AppColors.accentRead` (`#2196F3`) hài hoà với hệ thống *Midnight Elevated Cards* (`AppColors.bgBase` / `AppColors.surfaceElevated` / `AppColors.surfaceModal`).
   - Mọi nhãn trạng thái, chế độ phát và hộp chọn trình đọc đều đi qua `AppLocalizations` hoặc `context.uiText` với đủ 8 ngôn ngữ ưu tiên.

## Hệ quả

- **Tích cực**: Chiều dài ban đầu của trang giảm hơn 65%; người học nắm bắt ngay nguồn phát đang hoạt động, đổi giọng Edge hoặc sắp xếp thứ tự nguồn phát chỉ trong 1 màn hình đầu tiên mà không bị choáng ngợp bởi chi tiết kỹ thuật `.gguf` / `Voice Clone`; toàn bộ thao tác chọn nguồn phát theo trình đọc đồng nhất chuẩn Bottom Sheet ≥ 44×44pt.
- **Tương thích**: Giữ nguyên mọi khoá `SharedPreferences`, `TtsService`, `EdgeVoicePrefs`, `PiperVoicePrefs`, `ReaderVoicePreference` và toàn bộ hợp đồng kiểm thử tự động hiện có.

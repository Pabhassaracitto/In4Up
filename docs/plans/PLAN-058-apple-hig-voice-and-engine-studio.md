# PLAN-058 — Quy hoạch Kiến trúc Trang «Giọng đọc & engine» chuẩn Apple HIG Spoken Content Studio

- **Trạng thái**: Đang triển khai (`doing`)
- **Ngày**: 2026-11-24
- **ADR liên quan**: `docs/adr/0062-apple-hig-voice-and-engine-studio.md`

---

## 1. Bối cảnh & Chẩn đoán

Trang **«Giọng đọc & engine»** (`ReadVoiceSettingsPage` + `TtsSettingsSection` + `ReaderVoiceTile` + `voice_picker_sheet.dart`) hiện gom toàn bộ cấu hình TTS nhưng bộc lộ 5 hạn chế trải nghiệm so với chuẩn *iOS Settings → Accessibility → Spoken Content*:

1. **Cuộn dọc phẳng ~3.000 dòng, thiếu phân tầng ưu tiên (`Progressive Disclosure`)**:
   - Đổ thẳng liên tiếp: `ExpansionTile` thô cho *Ghi đè theo nơi đọc*, chữ trần `ttsSharedSettings`, 5 chip `Wrap` chế độ phát, giọng Piper, giọng VieNeu, toàn bộ khối hướng dẫn/nạp `.gguf` + từ điển `sea_g2p.bin` + bảng tạo giọng thu âm *Voice Clone* dài hàng nghìn pixel, rồi mới tới *Giọng Microsoft Edge Neural* và *Thứ tự nguồn phát*.
   - Hệ quả: người học chỉ muốn đổi giọng Microsoft Edge hoặc kéo thứ tự nguồn phát phải cuộn vượt qua cả màn hình hướng dẫn nạp file `.gguf` (thao tác thiết lập 1 lần).
2. **Thiếu thẻ nhận diện trạng thái trung tâm (`Active Engine Summary`)**:
   - Người dùng mở màn hình không thấy ngay câu trả lời một ánh nhìn: *«Hiện tại nguồn phát số 1 là gì, đang ở chế độ ưu tiên mạng nào, bao nhiêu nguồn đang bật?»*.
3. **Hộp thoại `SimpleDialog` lỗi thời trên `ReaderVoiceTile`**:
   - Chạm vào từng trình đọc (*Đọc*, *Tipiṭaka*, *Web*, *PDF*) bật `SimpleDialog` kiểu Android cũ ở giữa màn hình thay vì *Modal Bottom Sheet* đồng bộ với `showVoicePickerSheet` và ngôn ngữ thiết kế Midnight Dark (`AppColors.surfaceModal`).
4. **Lệch bảng màu & tiêu đề thừa**:
   - Trang `ReadVoiceSettingsPage` đã có `AppBar` *«Giọng đọc & engine»*, nhưng bên trong `TtsSettingsSection` lại in thêm tiêu đề tiếng Anh cứng `'Text-to-Speech'` màu tím `#6C63FF` lệch với tông Read Midnight Blue (`AppColors.accentRead` `#2196F3`).
5. **Chẩn đoán & Giấy phép trộn lẫn vùng thao tác chính**:
   - Huy hiệu kiểm tra trạng thái engine, xoá cache và giấy phép nguồn mở nằm rời rạc ở đáy thay vì gom gọn trong nhóm *Máy chủ API, Bộ nhớ đệm & Chẩn đoán*.

---

## 2. Kiến trúc Giải pháp Chuẩn Apple HIG («5-Tier Inset Grouped Spoken Content»)

### Tầng 1 — **Thẻ Trạng thái Trung tâm & Chế độ Ưu tiên Mạng (`Active Engine & Routing Mode Card`)**
- Hiển thị ngay đầu trang:
  - Nguồn phát ưu tiên số #1 đang bật (ví dụ: *VieNeu-TTS*, *Microsoft Edge TTS*, hoặc *Offline*), số nguồn dự phòng sẵn sàng, và trình phát gần nhất nếu có (`lastUsedEngine`).
  - Bộ chọn **Chế độ phát (`TtsPriority`)** thiết kế dạng thẻ chọn chuẩn Apple Settings (rõ biểu tượng, tên chế độ và mô tả ngắn 1 dòng, vùng chạm ≥ 44pt, dịch đầy đủ đa ngôn ngữ qua `context.uiText`).

### Tầng 2 — **Thứ tự & Công tắc Nguồn phát (`Engine Priority & Fallback Chain`)**
- Đưa `_EngineOrderSection` lên ngay dưới Chế độ phát (thay vì chôn ở cuối trang sau hàng nghìn pixel cấu hình model):
  - Danh sách kéo-thả (`ReorderableListView`) dạng *Inset Grouped* sắc nét, đánh số thứ tự `1, 2, 3…`, huy hiệu phân loại rõ ràng (*On-device* / *Online* / *API*) và công tắc bật/tắt chuẩn mực.

### Tầng 3 — **Giọng đọc theo Bộ máy (`Voices & On-Device Models — Progressive Disclosure`)**
Mỗi bộ máy là một ngăn `ReadSettingsGroup` (dựng điều kiện tức thời, **không** dùng `AnimatedSize` / `ExpansionTile` ngoài khung để tránh lỗi GPU Mali/Adreno) kèm dòng tóm tắt trạng thái sống:
1. **Microsoft Edge Neural** (mặc định **mở sẵn** vì phổ biến nhất, đa ngôn ngữ không cần cài đặt): giữ nguyên `EdgeVoicePicker` (8 ngôn ngữ tiêu biểu + mở rộng + công tắc ghim giọng ngoại ngữ).
2. **VieNeu-TTS (Tiếng Việt Neural On-Device)**:
   - Hiển thị ngay bộ chọn giọng & nút nghe thử trực tiếp (`_VieneuVoicePicker`) ở đầu ngăn.
   - Gom *Quản lý Model `.gguf` & Từ điển `sea_g2p.bin`* (`_VieneuModelImportSection`) và *Tạo giọng cá nhân (`VoiceCloneSection`)* vào hai ngăn thiết lập chuyên sâu có thể mở/đóng gọn gàng ngay bên dưới — giữ trọn vẹn thứ tự bất biến `_VieneuVoicePicker` đứng trước `_VieneuModelImportSection`.
3. **Piper / Sherpa Offline Neural**: ngăn chọn giọng Piper theo ngôn ngữ (`_PiperVoicePicker`) kèm chỉ dẫn rõ khi chưa import model.

### Tầng 4 — **Ghi đè theo Trình đọc (`Per-Reader Overrides`: Đọc · Tipiṭaka · Web · PDF)**
- Đặt trong nhóm `Inset Grouped` riêng với huy hiệu đếm số trình đọc đang ghi đè.
- Nâng cấp `ReaderVoiceTile`:
  - Thay `SimpleDialog` bằng **Apple HIG Modal Bottom Sheet** (`AppColors.surfaceModal`, thanh kéo trên cùng, danh sách chọn nguồn phát có mô tả & dấu tích xanh, nút chọn giọng riêng ≥ 44×44pt).
  - Tuyệt đối không gọi `speakLine` / `speakAll` / `setTtsSpeed` trong trang cài đặt (tuân thủ nghiêm `ADR-0021 D1`).

### Tầng 5 — **Máy chủ API, Bộ nhớ đệm & Chẩn đoán (`Cloud API, Cache & Diagnostics`)**
- Gom gọn `ServerApiSyncSection` (đồng bộ 1 nơi với *Server & API* ở Home), dòng quản lý bộ nhớ đệm âm thanh (`_CacheSection` có nút làm mới/xoá rõ ràng ≥ 44pt), bảng kiểm tra trạng thái nguồn phát (`_EngineStatusSection`) và thông tin *Giấy phép âm thanh* (`_LicenseSection`).

---

## 3. Tiêu chuẩn Nghiệm thu & Ràng buộc Bất biến

1. **Bảo toàn 100% Hợp đồng Kiểm thử & Kiến trúc**:
   - `ReadVoiceSettingsPage` giữ nguyên `Scaffold`, `Key('read-voice-settings-scroll')`, `TtsSettingsSection(`, và không chứa `speakLine(` / `speakAll(` / `setTtsSpeed(`.
   - Bảo toàn mọi `Key(...)` và hợp đồng source-scan của `EdgeVoicePicker`, `ServerApiSyncSection`, `_VieneuVoicePicker`, `_VieneuModelImportSection`, `VoiceCloneSection`, `kVieneuNativeMissingNotice`.
2. **Chuẩn Apple HIG & Sprint 4 Guardrails**:
   - Mọi `fontSize:` trong `lib/**/*.dart` ≥ `11.0`.
   - Mọi `BoxConstraints` chạm thỏa mãn `>= 40×40` (hoặc huy hiệu nhỏ `<= 22×22`).
   - Mọi chuỗi giao diện mới dịch đủ 8 ngôn ngữ ưu tiên (`en, hi, zh, zh_TW, si, my, th, ja`) trong `tool/priority_native_pack.json` và đồng bộ `README.md` / `README.vi.md` qua `tool/refresh_readme_stats.py --check`.

# VieNeu: chọn giọng và nghe thử trực tiếp

Ngày: 2026-11-28. Bản vá picker trước đây đã land qua PR #229.

**Audit v1.32 tiếp nối:** xem [ADR-0063](../adr/0063-vieneu-v132-voice-data-and-saf.md).
Đã sửa thêm native conditioning, nhập SAF và đóng gói 25 preset thật; các
mục bên dưới mô tả bản vá picker trước đó, không thay cho kết quả audit mới.

## Lỗi đã xác định trong mã

- Bộ chọn giọng nằm sau phần thiết lập/import model dài; chưa có nghe thử riêng cho VieNeu.
- Khi chưa lưu giọng hoặc giọng đã lưu không còn trên đĩa, picker hiển thị giọng đầu tiên nhưng playback yêu cầu `minh_quan_pro` dù ID này không có trong gói đã import.
- `_materializeSample` nuốt lỗi mã hoá WAV rồi tiếp tục chọn giọng với reference codes rỗng; người dùng có thể nghe giọng model thay vì giọng đã chọn.
- Playback kiểm `isAvailable()` (file + thư viện) sau `init()`, không kiểm worker đã nạp thành công; lỗi tổng hợp không được giữ trong `lastVieneuFallbackReason`.
- Lỗi chọn giọng thay toàn bộ picker bằng thông báo lỗi, không có đường chọn giọng khác.

## Bản vá

- Đưa chọn giọng VieNeu lên trước phần import, thêm **Nghe thử VieNeu-TTS** / **Dừng**.
- Nghe thử cố định tiếng Việt, tốc độ/cao độ 1.0, gọi thẳng VieNeu, không cache, không fallback sang giọng máy/Edge/Piper. Nhãn nguồn phát chứa ID giọng thực tế.
- Dùng cùng quy tắc giải quyết ID cho picker, init, đọc và xuất audio: ID đã chọn nếu còn trên đĩa → default nếu có → giọng thật đầu tiên theo thứ tự ID ổn định. Giọng mặc định hiện lấy từ preset Hải Đăng đóng gói trong app (GGUF không tự có default voice).
- Chọn giọng chỉ lưu prefs, không nạp model/mã hoá WAV và không ghi ID VieNeu vào cấu hình giọng chung của engine khác.
- Lỗi phát giữ dropdown và nút thử lại; thiếu model/native/SEA-G2P hiện lý do đã bản địa hoá, lỗi native có mục chi tiết.
- Ngừng/đóng settings huỷ quyền phát của tác vụ đang chờ; file WAV nghe thử nằm trong thư mục tạm và được dọn khi hoàn tất/dừng.
- Không nuốt lỗi mã hoá mẫu. Playback giữ lý do thất bại để đường fallback chung có dữ liệu chẩn đoán.

## Kiểm thử

- `test/tts/vieneu_tts_paths_test.dart`: ID chưa lưu, ID mất, giọng clone, default, model-only.
- `test/tts/psrc171b_voice_disk_discovery_test.dart`: chạy engine liệt kê trên thư mục tạm với path provider giả; WAV-only + clone hiện trước cả khi có model, thứ tự ổn định, không spawn worker/không sinh ref codes lúc mở picker.
- `test/tts/vieneu_state_contract_test.dart`: guard cho preview trực tiếp, huỷ theo epoch, lưu lựa chọn độc lập native, không nuốt lỗi mã hoá và đủ 8 locale mới.
- `python3 tool/generate_priority_native_pack.py --check`: đạt.
- `git diff --check`: đạt.
- Sandbox không có Flutter/Dart SDK; kiểm analyze/test bằng workflow `App Analyze + Locale Test` trên nhánh này. Xem kết quả workflow thực tế, không coi kiểm tra source là nghiệm thu âm thanh.
- Generator legacy hiện lỗi **978 unused overrides**, tái hiện y hệt trên `HEAD` trước bản vá. Không nới rule hoặc xoá catalog để che lỗi nền này. Chuỗi mới có đầy đủ English + 7 locale ưu tiên trong priority pack được sinh tự động.

## Nghiệm thu Android còn cần thực hiện

1. Import model + `sea_g2p.bin` + ít nhất hai giọng (trong đó một giọng chỉ có WAV).
2. Mở Cài đặt giọng đọc: thấy dropdown VieNeu phía trên import, tên dài không tràn hàng.
3. Chọn A → nghe thử: nguồn phải là VieNeu/A. Chọn B → nghe thử: nghe đúng B. Mở lại app vẫn chọn B.
4. Bấm Dừng/đóng settings khi model còn nạp: sau đó không được tự phát muộn.
5. Bỏ SEA-G2P: nghe thử báo thiếu từ điển, tuyệt đối không phát giọng máy thay thế. Khôi phục từ điển rồi thử lại được.
6. WAV hỏng: hiện lỗi, dropdown còn dùng được để chuyển sang giọng hợp lệ; không báo/đọc thành giọng khác.
7. Đọc bình thường với VieNeu ưu tiên và xuất WAV dùng cùng ID với picker. Override theo nơi đọc vẫn được ưu tiên.
8. Kiểm chrome EN + JA, màn hình hẹp, và chạm nút nghe thử/dừng.

Chưa xác nhận chất lượng/khả năng phát native trên thiết bị thật; bản vá không thể bổ sung thư viện native cho APK cũ đã cài, cũng không tự tạo ra model hay từ điển còn thiếu.

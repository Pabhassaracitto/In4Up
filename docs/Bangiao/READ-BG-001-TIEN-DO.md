# READ-BG-001 — tiến độ (chưa hoàn thành)

## Delta đang thử

- Bổ sung lựa chọn Hệ thống/Sáng/Sepia/Tối trong Aa và sheet hiển thị cũ; lựa chọn nối với preference độc lập, và thay màu ngay cho danh sách thường/chế độ tập trung.
- Nối màu chữ ở dòng chưa phân tích, dòng chạm từ, ô chữ và bản dịch; giữ nguyên nhánh legacy nếu chưa có preference. Tính màu chữ trên nền dòng và lớp tô từ/chọn trước khi vẽ.
- Thêm test widget bộ chọn 320 px/chữ 200% và test giữ element của dòng chạm từ khi đổi nền. Test picker được gọi từ bộ Read IPA vốn có trên CI.
- Không sửa PDF gốc. Cần khảo sát thêm các luồng nhập/hiển thị PDF để xác nhận phạm vi.

## Còn lại — chưa sẵn sàng nghiệm thu

- Chưa đo hoặc xác nhận đủ tương phản IPA, chi tiết từ, chế độ Focus (các dòng phụ đang bị opacity 0.35), bản dịch Trộn 80/20 và các trạng thái chọn/phát. Chưa có bằng chứng 4.5:1 cho toàn bộ đường render. Cần kiểm các đường này trước khi hợp.
- Đã thêm chip có nhãn «Giao diện cũ», được chọn khi preference null và cho phép quay lại sau khi thử nền mới; có test picker và lưu/mở lại Hive, **chưa chạy CI cho thay đổi này**.
- Chưa kiểm hồi quy đầy đủ cuộn, chọn từ, TTS và bố cục sheet. Test mới không thay thế test xuyên suốt màn Đọc.
- Thay đổi nền dòng giao với highlight: `_lineOverlay` giữ nguyên thứ tự ưu tiên Focus → focus cue → đang nói → dòng hiện tại → audio; phần màu chữ mới đọc lớp nền đó. Chưa tái hiện hoặc kết luận nguyên nhân lỗi highlight lúc phát mà owner báo.
- CI `c6e2a61`: App Analyze (`49070459930`) 8/8 và Read translation (`49070459952`) thành công; Design guard đỏ. Đây không phải CI của delta sau đó. Không sửa README của cổng.
- Không có Flutter/Dart SDK tại chỗ: **chưa chạy** analyze và test Flutter. Cần kiểm CI trên SHA cuối, không suy ra từ SHA trước. QA thiết bị thật **chưa kiểm**.

PR vẫn là nháp; không sửa KANBAN, hộp thư hay README.

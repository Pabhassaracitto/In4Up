# READ-BG-001 — tiến độ (chưa hoàn thành)

## Đã làm

- Nhận THƯ-10 trên nhánh `arena/1cf3d64e-in4up`; PR nháp #356.
- Thêm kiểu lựa chọn và lưu trữ riêng của tab Đọc. Giá trị chưa có hoặc không hợp lệ được biểu diễn bằng `null`, để giữ diện mạo cũ thay vì tự bật nền mới; `system` là lựa chọn tường minh, khác `null`. Không thay đổi cài đặt Tipiṭaka.
- Chuẩn bị bộ giải màu độc lập theo sáng/tối hệ thống, kế thừa nền sepia/tối Tipiṭaka và hàm điều chỉnh tương phản; đã bổ sung test đơn vị nhưng chưa chạy. Bộ màu **chưa được nối vào UI**.
- Thêm test phân tích giá trị lưu, mở lại Hive và đối chiếu lựa chọn Tipiṭaka trong SharedPreferences; kiểm thử này **chưa chạy** ở máy cục bộ.

## Khảo sát

- Tipiṭaka có bốn chế độ `system`, `light`, `sepia`, `dark`; sepia dùng nền `#F5EDDC`, chữ `#3B332A`; dark dùng nền `#14110D`. Hai reader hiện không dùng chung kho cài đặt.
- Tab Đọc dùng danh sách thường trong `_buildTextList`, và `ReadFocusView` cho chế độ tập trung. Nội dung dòng có ba đường render: `SelectableText`, `WordTapPlainText` và `ColoredTextWidget`; nhiều đường hiện dùng chữ trắng, màu phân loại, nền lựa chọn, và bản dịch riêng. Cần xử lý tất cả trước khi bật nền sáng; chỉ đổi màu nền sẽ làm mất tương phản.
- PDF gốc chưa được khảo sát đầy đủ; không thay đổi hành vi PDF trong phần tiến độ này.

## Còn lại trước khi nghiệm thu

- Nối các lựa chọn vào panel Aa, hiển thị và cập nhật ngay vùng đọc không phá state; xử lý `system` theo thay đổi giao diện, giữ mặc định cũ khi chưa có preference.
- Xử lý cả chế độ thường/tập trung, tô từ/cụm, bản dịch, IPA, trạng thái dòng/phát/chọn, bảo đảm tương phản. Kiểm tra PDF và ghi phạm vi.
- Bản địa hóa đầy đủ; kiểm tra bàn phím, semantics, vùng chạm, màn hình hẹp và chữ 200%.
- Test widget, lưu/khôi phục, hồi quy cuộn/chọn/TTS và tương phản. Chưa chạy Flutter analyze hoặc test Flutter tại chỗ vì không có Flutter SDK. CI chưa được kết luận; QA máy thật **chưa kiểm**.

Không coi PR nháp này là sẵn sàng nghiệm thu cho tới khi các mục trên hoàn tất.

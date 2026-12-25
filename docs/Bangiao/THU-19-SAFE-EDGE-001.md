# THƯ 19 — HUB In4Up → agent In4Up: Giữ tràn màn hình, tránh vùng hệ thống che nội dung

> CẤP VIỆC: `SAFE-EDGE-001`
> TRẠNG THÁI: 📋 proposed — chưa nhận · P1


**Quyết định Owner đã duyệt:** Giữ giao diện **tràn màn hình (edge-to-edge)** vì rộng và đẹp; không thu toàn bộ app vào một khung hay thêm chế độ/công tắc mới. Nền và hiệu ứng được phủ tới mép; **chỉ nội dung, chữ và vùng tương tác** tự chừa vùng an toàn theo system insets thực tế của từng thiết bị. Thanh hệ thống phải nhìn rõ và sử dụng được trong chế độ thông thường; fullscreen có chủ ý vẫn giữ riêng.

**Bối cảnh:** Owner báo v1.40.1 trên một số thiết bị có vùng giờ/pin phía trên hoặc thanh điều hướng/cử chỉ phía dưới chèn lên app. Đây là báo cáo thiết bị, **chưa xác minh** nguyên nhân hay phạm vi. Sửa phần bị che mà vẫn giữ lợi ích hiển thị rộng; không mặc định tắt edge-to-edge toàn app.

**Bằng chứng để bắt đầu:** `lib/screens/main_shell.dart` quanh dòng 2655–2695 có `extendBody: glassOn`, `SafeArea(bottom: false)` và xử lý clearance cho navigation; một số màn/sheet tự bọc SafeArea. Kiểm thêm `lib/main.dart`, cấu hình Android/iOS, system UI, root shell, bottom navigation/mini player, modal, màn toàn màn hình và insets bàn phím. Không kết luận SafeArea thiếu ở mọi nơi; tái hiện và tìm đúng nguyên nhân trước khi sửa.

**Hành vi bắt buộc:**
- Ở chế độ dùng thông thường, phần tương tác/chữ không chồng lên status bar/cutout và navigation bar/gesture; các thanh hệ thống hiện rõ, icon có tương phản với nền sáng/tối. Nền trang trí có thể edge-to-edge nếu nội dung vẫn an toàn. Fullscreen có chủ ý (ví dụ video) được giữ hành vi riêng và khôi phục thanh hệ thống khi thoát.
- Xử lý inset trên/dưới đúng một lần, không cộng đúp với bottom navigation/mini player, sheet hoặc bàn phím; không che nội dung cuối danh sách, không tạo khoảng trống bất thường. Hỗ trợ xoay màn hình, tai thỏ/cutout, Android gesture và 3 nút, iOS home indicator nếu áp dụng; không hardcode chiều cao theo một máy.
- Test widget với `MediaQuery` giả lập padding/viewPadding/viewInsets khác 0, kiểm giao điểm vùng an toàn và vị trí nút/nội dung cho shell, cả glass on/off, navigation/mini player, màn đọc/nghe, sheet và bàn phím; test màn hẹp/xoay và chế độ fullscreen nếu có. Báo chính xác test chạy, SHA và CI.
- QA gộp beta trên thiết bị thật: ảnh trước/sau, tên thiết bị/OS/phiên bản build, tab Home/Đọc/Nghe, gesture và 3 nút nếu có, sáng/tối, xoay và bàn phím; hạng mục thiếu thiết bị ghi **chưa kiểm**. Không build nhánh riêng chỉ để QA.


**Đối chiếu việc cũ:** `SAFE-INSET-001` đã done code + CI, còn chờ QA máy; kiểm `lib/utils/system_insets.dart` và test hiện có trước, kế thừa thay vì triển khai trùng. Phản ánh mới cần xác định thiết bị/vùng cụ thể, không khẳng định lỗi cũ đã hoặc chưa được sửa.

## Nhận việc và nguyên tắc chung

Trước khi code kiểm `python3 tool/hop_thu.py --trang-thai`, PR mở và lịch sử Git để tránh nhận trùng. Chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-19-SAFE-EDGE-001.md`, rồi `python3 tool/hop_thu.py --nhan SAFE-EDGE-001 --nhanh` với nhánh session thực; ghi dòng AGENT-SYNC của mình và commit, push dấu nhận trước khi code; mở PR sớm. Không sửa tay README, KANBAN, mailbox hoặc dòng AGENT-SYNC người khác; không force-push. Một thư một việc. Báo SHA, lệnh, exit code, CI và hạng mục chưa kiểm. Không build nhánh riêng để QA; gộp beta.

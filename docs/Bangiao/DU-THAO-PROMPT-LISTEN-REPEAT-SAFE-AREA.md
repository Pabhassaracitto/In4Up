# Hai prompt giao việc — lặp danh sách Nghe và vùng an toàn màn hình

Dự thảo HUB theo yêu cầu Owner; **chưa cấp trong hộp thư**, chưa xác nhận mã việc, chưa có người nhận. Mỗi việc một thư/một mã sau khi kiểm trùng và cấp qua cổng. Mốc code đã xem: HUB `011b081`; Owner phản ánh trên v1.40.1, chưa xác minh trên máy thật.

## Prompt 1 — Lặp danh sách ngay hàng điều khiển tab Nghe

**Mục tiêu:** Ở tab Nghe, thêm nút lặp dễ thấy, linh hoạt ngay gần hàng **bài trước · −10 giây · phát/tạm dừng · +10 giây · bài sau**, không phải mở “Thêm”. Một chạm chuyển vòng **không lặp → lặp một bài → lặp toàn danh sách → không lặp**; icon/màu/badge và tooltip/nhãn trợ năng cho biết rõ trạng thái, kể cả chế độ tắt. Giữ năm nút hiện có, không làm hẹp vùng chạm; ưu tiên bố trí ở cạnh hàng hoặc hàng phụ khi màn nhỏ thay vì chen ép.

**Bằng chứng để bắt đầu:** `lib/screens/listen_mode/listen_mode_control_widgets.dart` khoảng dòng 79–95 có năm nút; `listen_mode_screen.dart` khoảng 1979–2017 có chọn số lần lặp; `lib/providers/player/player_loop_mixin.dart` có repeat bài và A–B; khảo sát thêm `lib/providers/player/playback_queue_controller.dart`, `player_provider.dart`, sheet hàng đợi, mini player và các test Listen trước khi chọn điểm tích hợp. Chức năng lặp số lần/A–B hiện tại không mặc nhiên là lặp toàn hàng đợi.

**Hành vi bắt buộc:**
- Không lặp: hết bài tiếp tục thứ tự hàng đợi, hết bài cuối dừng; lặp một bài: hết bài tự phát lại bài hiện tại; lặp danh sách: hết bài cuối trở về đầu hàng đợi và tiếp tục. Trường hợp rỗng/một bài/xóa bài đang phát/đổi danh sách phải an toàn, không crash hoặc vòng gọi vô tận.
- Một nguồn sự thật cho trạng thái và engine, đồng bộ giao diện chính, menu cũ và các điều khiển nền nếu chúng có lặp. Không giả lập chỉ đổi icon. Xác định rõ và kiểm thử tương tác giữa A–B, số lần lặp hữu hạn/khoảng lặng và nút ba trạng thái; không xóa tính năng cũ hay tạo hai chế độ mâu thuẫn. Bài trước/bài sau do người dùng bấm cần hoạt động hợp lý khi đang lặp một bài; ngừng/chuyển bài không để callback cũ tự phát lại.
- Quyết định có lưu qua mở lại app hay không theo thực trạng/cấu hình hiện hành; nêu rõ trong PR, không tự thay đổi hành vi ngoài phạm vi. Không phá background audio, notification, playlist hiện có.
- Test unit/provider với nguồn phát giả lập: chuyển đủ ba trạng thái, hết từng bài và bài cuối, hàng rỗng/một bài, chuyển hàng, hủy callback cũ, A–B/lặp số lần. Widget test nút, icon/nhãn theo trạng thái, kích thước chạm, màn hẹp và text lớn. Chạy các test Listen/queue liên quan, báo SHA và CI đúng SHA.
- QA gộp beta: phát danh sách nhiều bài thật, lần lượt thử ba trạng thái và nút trước/sau, nền/khóa màn hình, màn hẹp; ghi từng kết quả, chưa có máy thì ghi **chưa kiểm**. Không build nhánh riêng chỉ để QA.

## Prompt 2 — Sửa nội dung đè thanh hệ thống trên/dưới

**Quyết định Owner đã duyệt:** Giữ giao diện **tràn màn hình (edge-to-edge)** vì rộng và đẹp; không thu toàn bộ app vào một khung hay thêm chế độ/công tắc mới. Nền và hiệu ứng được phủ tới mép; **chỉ nội dung, chữ và vùng tương tác** tự chừa vùng an toàn theo system insets thực tế của từng thiết bị. Thanh hệ thống phải nhìn rõ và sử dụng được trong chế độ thông thường; fullscreen có chủ ý vẫn giữ riêng.

**Bối cảnh:** Owner báo v1.40.1 trên một số thiết bị có vùng giờ/pin phía trên hoặc thanh điều hướng/cử chỉ phía dưới chèn lên app. Đây là báo cáo thiết bị, **chưa xác minh** nguyên nhân hay phạm vi. Sửa phần bị che mà vẫn giữ lợi ích hiển thị rộng; không mặc định tắt edge-to-edge toàn app.

**Bằng chứng để bắt đầu:** `lib/screens/main_shell.dart` quanh dòng 2655–2695 có `extendBody: glassOn`, `SafeArea(bottom: false)` và xử lý clearance cho navigation; một số màn/sheet tự bọc SafeArea. Kiểm thêm `lib/main.dart`, cấu hình Android/iOS, system UI, root shell, bottom navigation/mini player, modal, màn toàn màn hình và insets bàn phím. Không kết luận SafeArea thiếu ở mọi nơi; tái hiện và tìm đúng nguyên nhân trước khi sửa.

**Hành vi bắt buộc:**
- Ở chế độ dùng thông thường, phần tương tác/chữ không chồng lên status bar/cutout và navigation bar/gesture; các thanh hệ thống hiện rõ, icon có tương phản với nền sáng/tối. Nền trang trí có thể edge-to-edge nếu nội dung vẫn an toàn. Fullscreen có chủ ý (ví dụ video) được giữ hành vi riêng và khôi phục thanh hệ thống khi thoát.
- Xử lý inset trên/dưới đúng một lần, không cộng đúp với bottom navigation/mini player, sheet hoặc bàn phím; không che nội dung cuối danh sách, không tạo khoảng trống bất thường. Hỗ trợ xoay màn hình, tai thỏ/cutout, Android gesture và 3 nút, iOS home indicator nếu áp dụng; không hardcode chiều cao theo một máy.
- Test widget với `MediaQuery` giả lập padding/viewPadding/viewInsets khác 0, kiểm giao điểm vùng an toàn và vị trí nút/nội dung cho shell, cả glass on/off, navigation/mini player, màn đọc/nghe, sheet và bàn phím; test màn hẹp/xoay và chế độ fullscreen nếu có. Báo chính xác test chạy, SHA và CI.
- QA gộp beta trên thiết bị thật: ảnh trước/sau, tên thiết bị/OS/phiên bản build, tab Home/Đọc/Nghe, gesture và 3 nút nếu có, sáng/tối, xoay và bàn phím; hạng mục thiếu thiết bị ghi **chưa kiểm**. Không build nhánh riêng chỉ để QA.

## Quy trình chung

Trước khi viết code, kiểm card/thư đang tồn tại để tránh cấp trùng; việc phải được cấp trong `docs/project/MAILBOX.md` qua cổng hộp thư, mỗi thư một chủ đề. Người nhận đánh dấu nhận trong Git trước khi code. Không sửa tay KANBAN, README hay hộp thư ngoài cổng; không tự đóng QA máy thật. Khi hoàn thành báo PR, SHA, test/CI, phạm vi và những gì chưa kiểm.

# THƯ 18 — HUB In4Up → agent In4Up: Lặp bài và danh sách ngay tab Nghe

> CẤP VIỆC: `LISTEN-REPEAT-001`
> TRẠNG THÁI: 📋 proposed — chưa nhận · P1


**Mục tiêu:** Ở tab Nghe, thêm nút lặp dễ thấy, linh hoạt ngay gần hàng **bài trước · −10 giây · phát/tạm dừng · +10 giây · bài sau**, không phải mở “Thêm”. Một chạm chuyển vòng **không lặp → lặp một bài → lặp toàn danh sách → không lặp**; icon/màu/badge và tooltip/nhãn trợ năng cho biết rõ trạng thái, kể cả chế độ tắt. Giữ năm nút hiện có, không làm hẹp vùng chạm; ưu tiên bố trí ở cạnh hàng hoặc hàng phụ khi màn nhỏ thay vì chen ép.

**Bằng chứng để bắt đầu:** `lib/screens/listen_mode/listen_mode_control_widgets.dart` khoảng dòng 79–95 có năm nút; `listen_mode_screen.dart` khoảng 1979–2017 có chọn số lần lặp; `lib/providers/player/player_loop_mixin.dart` có repeat bài và A–B; khảo sát thêm `lib/providers/player/playback_queue_controller.dart`, `player_provider.dart`, sheet hàng đợi, mini player và các test Listen trước khi chọn điểm tích hợp. Chức năng lặp số lần/A–B hiện tại không mặc nhiên là lặp toàn hàng đợi.

**Hành vi bắt buộc:**
- Không lặp: hết bài tiếp tục thứ tự hàng đợi, hết bài cuối dừng; lặp một bài: hết bài tự phát lại bài hiện tại; lặp danh sách: hết bài cuối trở về đầu hàng đợi và tiếp tục. Trường hợp rỗng/một bài/xóa bài đang phát/đổi danh sách phải an toàn, không crash hoặc vòng gọi vô tận.
- Một nguồn sự thật cho trạng thái và engine, đồng bộ giao diện chính, menu cũ và các điều khiển nền nếu chúng có lặp. Không giả lập chỉ đổi icon. Xác định rõ và kiểm thử tương tác giữa A–B, số lần lặp hữu hạn/khoảng lặng và nút ba trạng thái; không xóa tính năng cũ hay tạo hai chế độ mâu thuẫn. Bài trước/bài sau do người dùng bấm cần hoạt động hợp lý khi đang lặp một bài; ngừng/chuyển bài không để callback cũ tự phát lại.
- Quyết định có lưu qua mở lại app hay không theo thực trạng/cấu hình hiện hành; nêu rõ trong PR, không tự thay đổi hành vi ngoài phạm vi. Không phá background audio, notification, playlist hiện có.
- Test unit/provider với nguồn phát giả lập: chuyển đủ ba trạng thái, hết từng bài và bài cuối, hàng rỗng/một bài, chuyển hàng, hủy callback cũ, A–B/lặp số lần. Widget test nút, icon/nhãn theo trạng thái, kích thước chạm, màn hẹp và text lớn. Chạy các test Listen/queue liên quan, báo SHA và CI đúng SHA.
- QA gộp beta: phát danh sách nhiều bài thật, lần lượt thử ba trạng thái và nút trước/sau, nền/khóa màn hình, màn hẹp; ghi từng kết quả, chưa có máy thì ghi **chưa kiểm**. Không build nhánh riêng chỉ để QA.


## Nhận việc và nguyên tắc chung

Trước khi code kiểm `python3 tool/hop_thu.py --trang-thai`, PR mở và lịch sử Git để tránh nhận trùng. Chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-18-LISTEN-REPEAT-001.md`, rồi `python3 tool/hop_thu.py --nhan LISTEN-REPEAT-001 --nhanh` với nhánh session thực; ghi dòng AGENT-SYNC của mình và commit, push dấu nhận trước khi code; mở PR sớm. Không sửa tay README, KANBAN, mailbox hoặc dòng AGENT-SYNC người khác; không force-push. Một thư một việc. Báo SHA, lệnh, exit code, CI và hạng mục chưa kiểm. Không build nhánh riêng để QA; gộp beta.

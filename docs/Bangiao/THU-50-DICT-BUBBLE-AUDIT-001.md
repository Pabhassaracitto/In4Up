# THƯ 50 — HUB In4Up → agent In4Up: Tìm và khôi phục bong bóng tra từ Android

> CẤP VIỆC: `DICT-BUBBLE-AUDIT-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Hiện tượng và hiện trạng
Owner báo trước có bong bóng từ điển nay không thấy. Trên HUB màn `dictionary_screen.dart` có icon “Bong bóng tra từ” chỉ Android, mở `DictBubbleSettings` xin quyền hiển thị trên app khác rồi bật/tắt; có mã không chứng minh APK người dùng có hoặc chạy thành công. Phân biệt bong bóng nhập từ thủ công với bong bóng dịch/chọn chữ và Sara; không tự đổi loại tính năng.

## Việc cần làm
Kiểm tuyến vào từ màn chính đến Từ điển, icon ở màn nhỏ/chữ lớn, APK/build flags, đăng ký native/foreground service, quyền overlay/thông báo theo API Android, lifecycle và trạng thái permission; tìm vì sao không thấy hoặc bật không hiện nếu tái hiện. Sửa điểm vào/khả năng khám phá và lỗi xác thực được, có hướng dẫn ngắn, báo lỗi/quyền rõ và bật/tắt chủ động. Không tự khởi động overlay, đọc clipboard, xin accessibility, chụp màn hình hay upload dữ liệu. Không sửa/xóa từ điển người dùng; không tuyên bố sửa xong nếu chưa tái hiện.

## Nghiệm thu
Test entrypoint Android vs web/desktop, thiếu/cấp/thu hồi quyền, quay về settings, start/stop liên tiếp, app nền/trở lại, đóng bubble và lỗi service, thiếu từ điển, tra mẫu bộ đã cài, TalkBack/chữ lớn/i18n. Test thực trong CI đúng SHA; QA Android thật (phiên bản, quyền và thử trên app khác) ghi chưa kiểm nếu thiếu máy. Không tự thêm quyền mới.

## Điều phối
Đọc AGENTS.md, kiểm KANBAN/MAILBOX, PR mở và lịch sử chống trùng; lấy HUB mới. Một thư một việc, phối hợp PR chạm file, không tự mở rộng. Không sửa README/KANBAN/MAILBOX/workflow hoặc version; nếu cần cổng CI, báo HUB kèm tên test. Không force-push, tự merge hay release. Nêu SHA, run/test thực chạy và chưa chạy; mock/source-scan không thay QA Android. Làm nhỏ, an toàn và chuẩn bị beta theo quyết định HUB.

Nhận việc qua `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-50-DICT-BUBBLE-AUDIT-001.md`, rồi `--nhan DICT-BUBBLE-AUDIT-001` với nhánh session thực; ghi AGENT-SYNC và mở PR sớm.

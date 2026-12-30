# THƯ 50 — HUB In4Up → agent In4Up: Nâng cấp bong bóng tra từ Android

> CẤP VIỆC: `DICT-BUBBLE-AUDIT-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận; Owner đã tìm thấy bong bóng

## Mục tiêu và hiện trạng
Owner xác nhận **đã thấy bong bóng từ điển**: hủy giả thuyết đang thiếu nút, không mở việc sửa lỗi không tái hiện. Owner đồng ý nâng cấp theo đề xuất HUB. Trước code khảo sát hiện trạng thực, không làm lại chức năng đã có: `dictionary_screen.dart`, `dict_bubble_settings.dart`, `dict_bubble_entrypoint.dart`, `dict_bubble_lookup.dart` và service/overlay Android; đối chiếu PR/agent và lịch sử. Phân biệt từ điển nhập từ thủ công với bong bóng dịch, Sara.

## Làm theo thứ tự ưu tiên
1. **Tra nhanh:** chạm bong bóng đến ô nhập/kết quả gọn, dùng các từ điển cục bộ đã cài và hành vi nguồn hiện có. Có nghe phát âm/lưu từ nếu cơ chế đang có hỗ trợ thật, quyền và luồng an toàn; không làm giả tính năng hay tự tải thêm. Nêu rõ khả năng chưa nối; tránh biến cải thiện UX thành viết lại engine.
2. **Thu gọn thông minh:** kéo về mép thu gọn, chạm để mở, kéo vị trí hoặc tắt dễ; nhớ vị trí và trạng thái theo lựa chọn người dùng, xử lý đổi kích thước/xoay/multiwindow/insets và màn hình nhỏ. Không che nút hệ thống hoặc nội dung quan trọng; hỗ trợ người không kéo được bằng thao tác truy cập khác. Không tự bật lại khi chưa có lựa chọn/cho phép rõ ràng; bảo toàn hành vi tắt.
3. **Nghĩa gọn trước, mở rộng sau:** hiện từ, nghĩa chính và phiên âm nếu nguồn thực sự cung cấp, cho mở thêm nghĩa/các bộ khác; giữ nguồn, không làm mất hay tự sửa nghĩa, không suy đoán phiên âm hoặc xếp hạng. Xử lý không có từ điển/không tìm thấy và kết quả đến muộn; hiển thị chữ lớn/TalkBack/i18n.
4. **Menu chọn chữ Android — chỉ WP0 khảo sát:** tra cứu tính khả thi của action “Tra bằng In4Up” trong menu văn bản; điều kiện bảo mật, giới hạn ứng dụng khác/API, UX, chi phí và tests. Báo phương án HUB duyệt riêng trước khi thêm intent/manifest hay code sản phẩm. Không hứa hoạt động mọi ứng dụng.

## An toàn và nghiệm thu
Không tự khởi động overlay, đọc/theo dõi clipboard, xin quyền trợ năng/accessibility, chụp màn hình hay tải/gửi nội dung lên mạng. Không tự thay/xóa từ điển/giọng hay ghi dữ liệu người dùng khi chưa chủ động. Xin quyền overlay chính đáng theo cơ chế hiện có, báo trạng thái/lỗi và cho tắt.

Test production/native seams + widget: bật/tắt và quyền cấp/từ chối/thu hồi, foreground/background/restart/xoay/màn nhỏ/insets, vị trí khôi phục và tắt không tự bật, không kẹt/che màn hình, tra nhiều nguồn/không có nguồn/không tìm thấy, kết quả muộn, nghĩa dài, mở rộng/thu gọn, nghe/lưu khi được hỗ trợ, hủy/lỗi, semantics/TalkBack, text scale và locale. Không chỉ source-scan; test thật chạy CI SHA cuối. QA Android với nhiều kích thước, ứng dụng khác và quyền thực ghi **chưa kiểm** nếu không có máy. Không kết luận tính năng đã hoàn thành chỉ từ CI.

## Điều phối
Đọc AGENTS.md, kiểm KANBAN/MAILBOX, PR mở và lịch sử chống trùng; lấy HUB mới. Một thư một việc, phối hợp vùng từ điển/Tipiṭaka, không tự mở rộng. Không sửa README/KANBAN/MAILBOX/workflow hoặc version; nếu cần cổng CI báo HUB kèm test. Không force-push, tự merge hay release. Báo SHA, test thực chạy/chưa chạy, chức năng còn thiếu và kết quả WP0 chọn chữ; chuẩn bị beta theo quyết định HUB.

Nhận việc qua `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-50-DICT-BUBBLE-AUDIT-001.md`, rồi `--nhan DICT-BUBBLE-AUDIT-001` với nhánh session thực; ghi AGENT-SYNC và mở PR sớm.

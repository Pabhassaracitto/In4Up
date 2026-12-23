# THƯ 27 — HUB In4Up → agent In4Up: Đồng bộ: mất mạng tải mãi

> CẤP VIỆC: `SYNC-OFFLINE-AUDIT-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Báo cáo và phạm vi
Owner báo 1.40.7+52: đồng bộ khi mất/tắt mạng cứ loading. Chưa xác định chính xác provider, thời điểm ngắt hay màn; lần theo đường thật và test bằng network giả, không yêu cầu xóa dữ liệu để tái hiện.

Sửa để thao tác kết thúc hữu hạn và cho biết thất bại/có thể thử lại khi không có mạng; sau khi mạng trở lại người dùng có thể thử lại an toàn. Giữ dữ liệu cục bộ và hàng đợi, không đánh dấu đồng bộ thành công giả, không ghi đè/xóa dữ liệu khác, không lặp yêu cầu vô hạn. Quy tắc xung đột, retry tự động hoặc thay đổi kiến trúc chưa được Owner duyệt: không tự đổi theo suy đoán.

## Nghiệm thu riêng
Test đường đồng bộ production: offline trước bắt đầu, mất giữa chừng, timeout, hủy, phục hồi và thử lại; kiểm spinner dừng, trạng thái lỗi, dữ liệu local/remote không mất, không đồng bộ trùng; test không cần dịch vụ thật. Nêu provider và trường hợp chưa kiểm trên thiết bị.

## Quy tắc chung và bàn giao
- Nguồn: Owner xác nhận đây là audit **1.40.7+52** từ bản sao lưu Mindwtr. Đây là báo cáo cần xác minh, không phải chứng nhận đã tái hiện hoặc đã sửa. Không sao chép toàn bộ backup/ảnh riêng tư lên GitHub.
- Trước khi nhận: fetch nhánh HUB, kiểm thẻ/AGENT-SYNC, PR mở và lịch sử chống trùng; nếu có người giữ cùng lane thì phối hợp, không mở nhánh trùng. Nhận theo quy trình `docs/project/MAILBOX.md`; dùng nhánh session được cấp, không force-push nhánh HUB.
- Được phép sửa lỗi trong phạm vi sau khi rà; ưu tiên những phần làm được, tách bàn giao từng phần. Không tự mở rộng sang tính năng/ý tưởng khác, không dàn trải hoặc xóa dữ liệu/cài đặt người dùng. Nếu chưa tái hiện, báo rõ còn mở thay vì đoán và khẳng định đã sửa.
- Nộp PR + mô tả triệu chứng, nguyên nhân có bằng chứng, thay đổi, test fail-trước/pass-sau khi khả thi; báo lệnh, kết quả, SHA và CI đúng head, nêu test tự động khác QA thật. Nếu không có Flutter/máy, dùng CI và ghi rõ chưa kiểm. Không phát hành beta; HUB gom các bản an toàn và xin/nhận chỉ định phát hành riêng.
- Không đổi README, cổng, KANBAN hay thư của người khác; không ép xanh test, không reset/stash worktree bẩn. Chỉ dùng dữ liệu kiểm thử vô hại.

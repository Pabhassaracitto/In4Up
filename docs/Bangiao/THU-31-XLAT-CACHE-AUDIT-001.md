# THƯ 31 — HUB In4Up → agent In4Up: Dịch: bản đệm tải theo từng 30 câu

> CẤP VIỆC: `XLAT-CACHE-AUDIT-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Báo cáo và phạm vi
Owner báo 1.40.7+52: khi dịch lại dù đã có bản đệm, chỉ hiện 30 câu rồi chờ trước nhóm 30 tiếp; khi chuyển ngôn ngữ cần ưu tiên cache đúng ngôn ngữ nếu có. Đây là hiện tượng, chưa xác nhận nguyên nhân hay liệu toàn bộ câu đều là cache hit.

Đo tuyến production: khóa cache, tách hit/miss, phân trang/UI, thời gian/trạng thái, luồng chuyển ngôn ngữ và hủy. Nếu cải thiện, cho cache hit hiển thị sớm mà vẫn giữ thứ tự và ngữ cảnh đúng, không trả bản dịch ngôn ngữ/tài liệu/phiên bản sai, không chặn UI; cache miss vẫn theo engine/quota hiện có. Không log nội dung riêng tư, không xóa cache người dùng để thử.

## Nghiệm thu riêng
Test hành vi trên nhiều hơn 30 câu: toàn hit, toàn miss và xen kẽ; đổi A→B→A, có/không cache, hủy và request cũ trả muộn, thứ tự/đúng ngôn ngữ/nguồn, lỗi. Đo số lần gọi engine và mốc hiển thị thay vì khẳng định tốc độ chỉ bằng test giả; báo QA máy thật còn lại. Trộn 80/20 là lane riêng #376, không sửa thuật toán trộn trong thư này.

## Quy tắc chung và bàn giao
- Nguồn: Owner xác nhận đây là audit **1.40.7+52** từ bản sao lưu Mindwtr. Đây là báo cáo cần xác minh, không phải chứng nhận đã tái hiện hoặc đã sửa. Không sao chép toàn bộ backup/ảnh riêng tư lên GitHub.
- Trước khi nhận: fetch nhánh HUB, kiểm thẻ/AGENT-SYNC, PR mở và lịch sử chống trùng; nếu có người giữ cùng lane thì phối hợp, không mở nhánh trùng. Nhận theo quy trình `docs/project/MAILBOX.md`; dùng nhánh session được cấp, không force-push nhánh HUB.
- Được phép sửa lỗi trong phạm vi sau khi rà; ưu tiên những phần làm được, tách bàn giao từng phần. Không tự mở rộng sang tính năng/ý tưởng khác, không dàn trải hoặc xóa dữ liệu/cài đặt người dùng. Nếu chưa tái hiện, báo rõ còn mở thay vì đoán và khẳng định đã sửa.
- Nộp PR + mô tả triệu chứng, nguyên nhân có bằng chứng, thay đổi, test fail-trước/pass-sau khi khả thi; báo lệnh, kết quả, SHA và CI đúng head, nêu test tự động khác QA thật. Nếu không có Flutter/máy, dùng CI và ghi rõ chưa kiểm. Không phát hành beta; HUB gom các bản an toàn và xin/nhận chỉ định phát hành riêng.
- Không đổi README, cổng, KANBAN hay thư của người khác; không ép xanh test, không reset/stash worktree bẩn. Chỉ dùng dữ liệu kiểm thử vô hại.

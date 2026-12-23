# THƯ 28 — HUB In4Up → agent In4Up: Sara: phản hồi chậm/sai và rung khi đọc

> CẤP VIỆC: `SARA-CHAT-AUDIT-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Báo cáo và phạm vi
Owner báo 1.40.7+52: “Chat Sara hồi âm lâu và sai” (ưu tiên cao trong Mindwtr); linh vật rung khi phiên âm thay đổi số từ, nhô lên/xuống có thể liên quan live word; trong PDF streamer nhỏ dù đã chọn lớn, thiếu lựa chọn dưới icon, muốn thanh dưới tự ẩn và chạm hiện lại. Đây là nhiều triệu chứng cùng lane Sara: khảo sát từng triệu chứng và chia commit/PR theo phần an toàn; không đợi giải hết để bàn giao phần đã kiểm.

Ảnh chat trong JSON chỉ là đường dẫn riêng trên điện thoại, chưa xem được; không suy đoán câu hỏi, model hay nguyên nhân, không lưu nội dung chat người dùng vào log. Rà lựa chọn model/provider, độ trễ từng pha bằng dữ liệu mẫu vô hại, lỗi/fallback và độ chính xác có thể kiểm; không hứa chữa mọi câu trả lời sai. Rà layout linh vật và PDF dock, phối hợp THƯ-17, #353/#368, tránh đụng việc THƯ-24 đọc nền chỉ khảo sát. UI thay đổi phải giữ khả năng chạm, i18n và cài đặt hiện có; không âm thầm bật tính năng ngoài beta.

## Nghiệm thu riêng
Test hợp đồng prompt/định tuyến với provider giả, timeout/hủy và không làm lộ nội dung; layout có/không live word và thay đổi phiên âm không đổi vị trí ngoài ý muốn; PDF dock đúng kích thước đã cấu hình, toolbar tự ẩn/hiện theo chạm, accessibility và dispose. Đo hiệu năng thật khi có điều kiện; test giả không chứng minh AI luôn đúng. Báo mục thiếu ảnh/model và phần còn chờ QA máy thật.

## Quy tắc chung và bàn giao
- Nguồn: Owner xác nhận đây là audit **1.40.7+52** từ bản sao lưu Mindwtr. Đây là báo cáo cần xác minh, không phải chứng nhận đã tái hiện hoặc đã sửa. Không sao chép toàn bộ backup/ảnh riêng tư lên GitHub.
- Trước khi nhận: fetch nhánh HUB, kiểm thẻ/AGENT-SYNC, PR mở và lịch sử chống trùng; nếu có người giữ cùng lane thì phối hợp, không mở nhánh trùng. Nhận theo quy trình `docs/project/MAILBOX.md`; dùng nhánh session được cấp, không force-push nhánh HUB.
- Được phép sửa lỗi trong phạm vi sau khi rà; ưu tiên những phần làm được, tách bàn giao từng phần. Không tự mở rộng sang tính năng/ý tưởng khác, không dàn trải hoặc xóa dữ liệu/cài đặt người dùng. Nếu chưa tái hiện, báo rõ còn mở thay vì đoán và khẳng định đã sửa.
- Nộp PR + mô tả triệu chứng, nguyên nhân có bằng chứng, thay đổi, test fail-trước/pass-sau khi khả thi; báo lệnh, kết quả, SHA và CI đúng head, nêu test tự động khác QA thật. Nếu không có Flutter/máy, dùng CI và ghi rõ chưa kiểm. Không phát hành beta; HUB gom các bản an toàn và xin/nhận chỉ định phát hành riêng.
- Không đổi README, cổng, KANBAN hay thư của người khác; không ép xanh test, không reset/stash worktree bẩn. Chỉ dùng dữ liệu kiểm thử vô hại.

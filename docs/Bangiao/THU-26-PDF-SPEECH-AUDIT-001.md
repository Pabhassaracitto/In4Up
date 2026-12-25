# THƯ 26 — HUB In4Up → agent In4Up: PDF: đọc câu bị tải mãi và khựng khi xuống dòng

> CẤP VIỆC: `PDF-SPEECH-AUDIT-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Báo cáo và phạm vi
Owner báo 1.40.7+52: trong PDF, nút đọc to câu cứ loading; đọc PDF/DOC bị khựng khi gặp xuống dòng không có dấu chấm. Chưa có đủ engine/tài liệu/đường tái hiện; kiểm luồng production trước, không giả định VieNeu là thủ phạm. Rà PDF reader, chunking và các engine đang dùng; điều tra báo lỗi và trạng thái loading cả thành công, lỗi, huỷ và chuyển câu/tài liệu.

Khắc phục nguyên nhân tái hiện được, giữ thứ tự/đồng bộ vị trí và ngắt câu có chủ ý; không sửa nội dung tài liệu gốc, không nhập tự động tài liệu người dùng. Vấn đề gap phát từng chunk đã theo dõi riêng #373: không khẳng định hết khoảng hở chỉ vì xử lý xuống dòng.

## Nghiệm thu riêng
Test production hoặc seam thực với engine giả: thành công/lỗi/timeout/huỷ, không quay vô hạn; câu xuống dòng không có dấu kết thúc, câu có dấu, đoạn ngắn/dài, ngôn ngữ và thứ tự/offset; chứng minh không đổi hành vi engine khác. Báo phần chỉ nghe/đo được bằng máy thật, không coi CI thay QA âm thanh.

## Quy tắc chung và bàn giao
- Nguồn: Owner xác nhận đây là audit **1.40.7+52** từ bản sao lưu Mindwtr. Đây là báo cáo cần xác minh, không phải chứng nhận đã tái hiện hoặc đã sửa. Không sao chép toàn bộ backup/ảnh riêng tư lên GitHub.
- Trước khi nhận: fetch nhánh HUB, kiểm thẻ/AGENT-SYNC, PR mở và lịch sử chống trùng; nếu có người giữ cùng lane thì phối hợp, không mở nhánh trùng. Nhận theo quy trình `docs/project/MAILBOX.md`; dùng nhánh session được cấp, không force-push nhánh HUB.
- Được phép sửa lỗi trong phạm vi sau khi rà; ưu tiên những phần làm được, tách bàn giao từng phần. Không tự mở rộng sang tính năng/ý tưởng khác, không dàn trải hoặc xóa dữ liệu/cài đặt người dùng. Nếu chưa tái hiện, báo rõ còn mở thay vì đoán và khẳng định đã sửa.
- Nộp PR + mô tả triệu chứng, nguyên nhân có bằng chứng, thay đổi, test fail-trước/pass-sau khi khả thi; báo lệnh, kết quả, SHA và CI đúng head, nêu test tự động khác QA thật. Nếu không có Flutter/máy, dùng CI và ghi rõ chưa kiểm. Không phát hành beta; HUB gom các bản an toàn và xin/nhận chỉ định phát hành riêng.
- Không đổi README, cổng, KANBAN hay thư của người khác; không ép xanh test, không reset/stash worktree bẩn. Chỉ dùng dữ liệu kiểm thử vô hại.

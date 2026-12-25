# THƯ 38 — HUB In4Up → agent In4Up: Tab Nghe: chọn nhiều tệp và khảo sát song ngữ

> CẤP VIỆC: `LISTEN-MULTI-FILE-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Mục tiêu
Tab Nghe cho phép người dùng chọn nhiều tệp âm thanh để đưa vào danh sách theo thứ tự rõ ràng. Khảo sát import/playlist hiện có và THƯ-18/#362 đã nhập; tái sử dụng luồng sẵn có, không làm mất hàng đợi hay trạng thái phát. Không yêu cầu quyền truy cập toàn bộ thư viện khi picker theo tệp đủ dùng, không âm thầm tải hoặc gửi âm thanh ra ngoài.

Phần “Define song ngữ for tab listen” **chưa rõ** là hiện định nghĩa hai ngôn ngữ, hai dòng phụ đề hay phát hai giọng. Rà khả năng hiện có, đề xuất phương án ngắn và hỏi Owner; chưa tự áp dụng UX/đổi cách phát song ngữ. Phần chọn nhiều file có thể làm trước, không bị giữ chờ câu trả lời.

## Nghiệm thu
Test picker và queue production: chọn 0/1/nhiều tệp, thứ tự, trùng tệp theo quy tắc hiện có, tệp mất quyền/hỏng, hủy, thêm khi đang phát, chuyển bài, repeat và khôi phục nếu hệ thống hiện hỗ trợ; không dừng bài hoặc xóa list ngoài ý muốn. Test widget thông báo và i18n; báo rõ phụ đề/song ngữ chưa được quyết, QA Android thật chưa làm.

## Điều phối và bàn giao
- Nhóm 1 được Owner cho phép giao; **ưu tiên sửa lỗi audit 1.40.7+52 trước**. Fetch nhánh HUB, kiểm KANBAN/AGENT-SYNC, PR mở và lịch sử chống trùng; phối hợp THƯ-25–32 và agent khác trước khi chạm cùng file. Không giữ phần độc lập chỉ vì phần khác chờ QA, nhưng không đẩy thay đổi rủi ro mất dữ liệu.
- Nhận theo `docs/project/MAILBOX.md` và `python3 tool/hop_thu.py --kiem-thu --tep` cho thư này; dùng nhánh session được cấp. Đọc các skill UI/i18n nếu sửa giao diện. Không sửa thư/cổng/README/KANBAN, không force-push, không khôi phục hay xoá dữ liệu người dùng.
- Gửi PR và báo nguồn hiện trạng, phạm vi, thay đổi, lệnh/test/CI đúng SHA, phần chưa làm hoặc cần quyết; không ép test xanh hay nói QA thật đã đạt nếu chỉ test giả. Dùng dữ liệu mẫu được phép. Không phát hành: HUB nghiệm thu và gom beta theo chỉ định Owner.

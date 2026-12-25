# THƯ 30 — HUB In4Up → agent In4Up: Nhớ/Hiểu: ôn tập và điều hướng nguồn PDF

> CẤP VIỆC: `MEMORY-REVIEW-AUDIT-001`
> TRẠNG THÁI: 🔨 doing — arena/98ffdb7d-in4up

## Báo cáo và phạm vi
Owner báo 1.40.7+52: ôn SRS nhấn từ liên kết PDF chỉ mở PDF mà chưa đến vị trí từ; Knowledge graph bấm ôn tập không thay đổi; nhận dạng ghi âm khó, chưa rõ đánh giá đúng/sai; luyện đầu ra sau 3 kỹ năng chưa cập nhật đánh giá thời gian thực; tab Hiểu có hai nút học thuộc lòng trùng. Đây là các quan sát, tách test/commit độc lập; phân biệt lỗi so với cải tiến cách chấm màu/đánh giá hàng loạt (để sau).

Khảo sát dữ liệu nguồn PDF hiện có trước khi định vị; nếu thiếu trang/offset, không bịa vị trí hay ghi đè dữ liệu, nêu fallback và nhu cầu cho dữ liệu mới. Xác định tuyến ôn tập graph và state thực; không thay công thức SRS/MemoryItem.strength hay chấm đúng giả để trông như hoạt động. Xác nhận hai nút thực sự dẫn cùng chức năng trước khi bỏ. Phối hợp THƯ-29 để không cùng sửa wordlist.

## Nghiệm thu riêng
Test mở đúng tài liệu/trang/đích khi dữ liệu tồn tại và fallback rõ khi thiếu; test nhấn ôn graph dẫn tới state/route hoặc báo rỗng; test cập nhật kết quả ba kỹ năng khi có tín hiệu thật, quyền mic/ASR lỗi/huỷ, không tự đánh giá khi chưa nhận được kết quả; kiểm dữ liệu lịch sử không mất. QA mic và thao tác Android thật ghi chờ nếu chưa có máy.

## Quy tắc chung và bàn giao
- Nguồn: Owner xác nhận đây là audit **1.40.7+52** từ bản sao lưu Mindwtr. Đây là báo cáo cần xác minh, không phải chứng nhận đã tái hiện hoặc đã sửa. Không sao chép toàn bộ backup/ảnh riêng tư lên GitHub.
- Trước khi nhận: fetch nhánh HUB, kiểm thẻ/AGENT-SYNC, PR mở và lịch sử chống trùng; nếu có người giữ cùng lane thì phối hợp, không mở nhánh trùng. Nhận theo quy trình `docs/project/MAILBOX.md`; dùng nhánh session được cấp, không force-push nhánh HUB.
- Được phép sửa lỗi trong phạm vi sau khi rà; ưu tiên những phần làm được, tách bàn giao từng phần. Không tự mở rộng sang tính năng/ý tưởng khác, không dàn trải hoặc xóa dữ liệu/cài đặt người dùng. Nếu chưa tái hiện, báo rõ còn mở thay vì đoán và khẳng định đã sửa.
- Nộp PR + mô tả triệu chứng, nguyên nhân có bằng chứng, thay đổi, test fail-trước/pass-sau khi khả thi; báo lệnh, kết quả, SHA và CI đúng head, nêu test tự động khác QA thật. Nếu không có Flutter/máy, dùng CI và ghi rõ chưa kiểm. Không phát hành beta; HUB gom các bản an toàn và xin/nhận chỉ định phát hành riêng.
- Không đổi README, cổng, KANBAN hay thư của người khác; không ép xanh test, không reset/stash worktree bẩn. Chỉ dùng dữ liệu kiểm thử vô hại.

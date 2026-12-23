# THƯ 34 — HUB In4Up → agent In4Up: Ôn wordlist theo chủ đề

> CẤP VIỆC: `VOCAB-TOPIC-REVIEW-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Mục tiêu
Cho người dùng chọn **tất cả hoặc một/nhiều chủ đề** để ôn từ wordlist và tại cài đặt ôn tập, phù hợp nguồn Mindwtr. Đọc code hiện có trước; nếu đã hỗ trợ một phần, sửa hoặc nối lại thay vì làm một bộ lọc song song. Ưu tiên cho lựa chọn có tác dụng lên hàng ôn thật và rõ khi rỗng. Không đổi thuật toán SRS, lịch sử hay giới hạn thẻ; không âm thầm đổi chủ đề gốc của từ.

Báo rõ lựa chọn có được lưu giữa các phiên hay không và xác nhận hành vi với Owner nếu tác động thói quen ôn; không ngầm đổi mặc định tất cả. Gộp/xóa chủ đề trùng và sửa hàng loạt là bước sau, **không triển khai trong thư này**; khi cần cấp riêng sau khi có cách bảo toàn lịch sử. Rà THƯ-29 và THƯ-30 đang có agent, phối hợp để không cùng sửa controller/UI; không đè nhánh nhau. Có thể khảo sát ngay, chỉ bắt đầu phần file xung đột sau khi thống nhất ranh giới với agent liên quan.

## Nghiệm thu
Test widget + luồng tạo hàng ôn production: tất cả, một/nhiều chủ đề, không có thẻ đến hạn, từ thuộc nhiều chủ đề, cùng tên khác định danh/ngôn ngữ, chọn lại/bỏ chọn, restart theo hành vi được chốt; ôn đúng tập, không lặp/mất thẻ và không thay tiến độ ngoài tập. Test a11y/i18n, trạng thái rỗng và hủy; báo QA Android còn lại.

## Điều phối và bàn giao
- Nhóm 1 được Owner cho phép giao; **ưu tiên sửa lỗi audit 1.40.7+52 trước**. Fetch nhánh HUB, kiểm KANBAN/AGENT-SYNC, PR mở và lịch sử chống trùng; phối hợp THƯ-25–32 và agent khác trước khi chạm cùng file. Không giữ phần độc lập chỉ vì phần khác chờ QA, nhưng không đẩy thay đổi rủi ro mất dữ liệu.
- Nhận theo `docs/project/MAILBOX.md` và `python3 tool/hop_thu.py --kiem-thu --tep` cho thư này; dùng nhánh session được cấp. Đọc các skill UI/i18n nếu sửa giao diện. Không sửa thư/cổng/README/KANBAN, không force-push, không khôi phục hay xoá dữ liệu người dùng.
- Gửi PR và báo nguồn hiện trạng, phạm vi, thay đổi, lệnh/test/CI đúng SHA, phần chưa làm hoặc cần quyết; không ép test xanh hay nói QA thật đã đạt nếu chỉ test giả. Dùng dữ liệu mẫu được phép. Không phát hành: HUB nghiệm thu và gom beta theo chỉ định Owner.

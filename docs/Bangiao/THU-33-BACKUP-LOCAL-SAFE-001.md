# THƯ 33 — HUB In4Up → agent In4Up: Sao lưu và khôi phục cục bộ an toàn

> CẤP VIỆC: `BACKUP-LOCAL-SAFE-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Mục tiêu và phân kỳ
Ưu tiên cao nhất của nhóm 1: giúp người dùng chủ động xuất sao lưu và khôi phục dữ liệu cục bộ. Trước tiên kiểm kê các đường export/import/backup/đồng bộ đã có, kho lưu, định dạng và trạng thái thật; không kết luận toàn bộ dữ liệu được hỗ trợ chỉ vì có một nút xuất. Lập bảng: loại dữ liệu, nơi lưu, đã xuất/nhập thật chưa, phụ thuộc tệp ngoài/quyền truy cập, giới hạn kích thước và các trường không nên sao lưu (khóa API, token, thông tin đăng nhập). Không tự tải dữ liệu cá nhân ra mạng.

Được phép làm phần sao lưu/nhập **an toàn, có thể kiểm chứng**, dựa trên cơ chế hiện có; chia PR nhỏ. Đề xuất nội dung ưu tiên gồm từ/cụm, wordlist/chủ đề, lịch sử ôn và cài đặt phù hợp, nhưng phải kiểm cách lưu và báo phần chưa bao phủ; không hứa backup mọi tệp PDF, model hay giọng nếu chưa chứng minh. Xuất khi người dùng chủ động chọn nơi lưu; nêu rõ dữ liệu được/không được xuất và lưu tệp tạm an toàn. Chỉ nhập sau khi người dùng chọn file, được xem tóm tắt và xác nhận. Không mặc định thay thế/xóa dữ liệu sẵn có; bản trùng/xung đột phải hiển thị và xử lý bảo toàn, không tự quyết bản nào thắng.

Nếu chưa chứng minh được merge/rollback cho toàn bộ kho thì **chỉ thực hiện export + kiểm tra/preview nhập**; không nối nút ghi khôi phục thật cho tới khi có thiết kế và kiểm thử an toàn được HUB duyệt. Không xoá dữ liệu để làm đường dễ. Không tự thêm đồng bộ cloud hoặc công khai tệp sao lưu.

## Nghiệm thu
Test round-trip qua production với dữ liệu mẫu vô hại, có trùng ID và sửa từ khi export, ngôn ngữ/chủ đề/lịch sử; kiểm file hỏng/phiên bản lạ, file lớn, quyền lưu bị từ chối, hủy, hết chỗ, lỗi giữa chừng/restart và rollback hoặc không ghi; kiểm dữ liệu cũ còn nguyên và không ghi bí mật vào log/backup. UI nói đúng phạm vi; nêu tính năng nào chỉ preview, nền tảng và QA thật còn thiếu. Tuyệt đối không xóa/ghi đè dữ liệu người dùng khi thử.

## Điều phối và bàn giao
- Nhóm 1 được Owner cho phép giao; **ưu tiên sửa lỗi audit 1.40.7+52 trước**. Fetch nhánh HUB, kiểm KANBAN/AGENT-SYNC, PR mở và lịch sử chống trùng; phối hợp THƯ-25–32 và agent khác trước khi chạm cùng file. Không giữ phần độc lập chỉ vì phần khác chờ QA, nhưng không đẩy thay đổi rủi ro mất dữ liệu.
- Nhận theo `docs/project/MAILBOX.md` và `python3 tool/hop_thu.py --kiem-thu --tep` cho thư này; dùng nhánh session được cấp. Đọc các skill UI/i18n nếu sửa giao diện. Không sửa thư/cổng/README/KANBAN, không force-push, không khôi phục hay xoá dữ liệu người dùng.
- Gửi PR và báo nguồn hiện trạng, phạm vi, thay đổi, lệnh/test/CI đúng SHA, phần chưa làm hoặc cần quyết; không ép test xanh hay nói QA thật đã đạt nếu chỉ test giả. Dùng dữ liệu mẫu được phép. Không phát hành: HUB nghiệm thu và gom beta theo chỉ định Owner.

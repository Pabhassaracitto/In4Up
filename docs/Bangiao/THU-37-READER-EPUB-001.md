# THƯ 37 — HUB In4Up → agent In4Up: Đọc sách EPUB cơ bản

> CẤP VIỆC: `READER-EPUB-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Mục tiêu
Owner xác nhận muốn EPUB trong trình đọc. Kiểm hiện trạng import/reader/nút chọn và thư viện, bao gồm deep link chỉ nhận đuôi không đồng nghĩa đọc EPUB. Nếu đã có từng phần thì nối/sửa thay vì viết lại. Pha đầu: mở tệp EPUB do người dùng chọn, hiển thị nội dung có thể đọc, mục lục/di chuyển chương, lưu và khôi phục vị trí, chọn chữ; báo lỗi rõ cho file không hỗ trợ. Giữ tài liệu gốc, không tự tải sách lên mạng hoặc thay catalog Thư Viện Chung.

Đánh giá thư viện hiện có trước; nếu cần dependency mới phải nêu license, khả năng duy trì và tác động kích thước/nền tảng; chỉ chọn giải pháp hợp lệ với license dự án. Chặn EPUB hỏng hoặc quá lớn/đường dẫn thoát thư mục khi giải nén, nội dung chủ động và yêu cầu mạng không được tự chạy; nội dung riêng không đưa vào log. Có thể tách PR bước nhỏ, nhưng **không tuyên bố EPUB hoàn chỉnh** nếu chỉ parse fixture hoặc thiếu đường mở thật. Bản mã hóa/bảo vệ bản quyền: thông báo không hỗ trợ nếu chưa có cơ chế được phép, không tìm cách vượt bảo vệ.

## Nghiệm thu
Fixture EPUB tự tạo/có quyền: mở qua picker/reader production, nội dung tiếng Việt và ảnh, mục lục, chuyển chương, chọn chữ, lưu vị trí qua đóng/mở, file hỏng/bị từ chối quyền, file lớn và đường dẫn nguy hiểm; test UI/route + parser. Kiểm các luồng PDF/txt/intent không hồi quy; báo rõ nền tảng và QA trên máy thật chưa làm.

## Điều phối và bàn giao
- Nhóm 1 được Owner cho phép giao; **ưu tiên sửa lỗi audit 1.40.7+52 trước**. Fetch nhánh HUB, kiểm KANBAN/AGENT-SYNC, PR mở và lịch sử chống trùng; phối hợp THƯ-25–32 và agent khác trước khi chạm cùng file. Không giữ phần độc lập chỉ vì phần khác chờ QA, nhưng không đẩy thay đổi rủi ro mất dữ liệu.
- Nhận theo `docs/project/MAILBOX.md` và `python3 tool/hop_thu.py --kiem-thu --tep` cho thư này; dùng nhánh session được cấp. Đọc các skill UI/i18n nếu sửa giao diện. Không sửa thư/cổng/README/KANBAN, không force-push, không khôi phục hay xoá dữ liệu người dùng.
- Gửi PR và báo nguồn hiện trạng, phạm vi, thay đổi, lệnh/test/CI đúng SHA, phần chưa làm hoặc cần quyết; không ép test xanh hay nói QA thật đã đạt nếu chỉ test giả. Dùng dữ liệu mẫu được phép. Không phát hành: HUB nghiệm thu và gom beta theo chỉ định Owner.

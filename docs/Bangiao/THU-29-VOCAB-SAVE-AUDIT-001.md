# THƯ 29 — HUB In4Up → agent In4Up: Đọc/Hiểu: lưu từ và cụm câu vào wordlist

> CẤP VIỆC: `VOCAB-SAVE-AUDIT-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Báo cáo và phạm vi
Owner báo 1.40.7+52: “Save attach meaning wrong” (có ảnh nhưng JSON chỉ trỏ bộ nhớ riêng điện thoại, chưa xem được); chọn lưu cụm câu vào wordlist không thấy phản ứng; tab Đọc lưu vào wordlist thiếu thông tin cần điền và cách hiển thị chủ đề/ngôn ngữ chưa rõ. Phân biệt lỗi mất dữ liệu, hiển thị và đề xuất thiết kế; kiểm nguồn–đích thực tế trước khi sửa, không kết luận ảnh nói gì.

Ưu tiên bảo toàn nghĩa, nguồn, liên kết và wordlist/chủ đề/ngôn ngữ người dùng đã chọn; thành công hay thất bại phải có phản hồi rõ. Không sửa/xóa dữ liệu có sẵn, không migration phá tương thích, không xuất log nội dung riêng tư. Phối hợp THƯ-23 và lane ôn tập THƯ-30, không thay catalog hay chia lại sở hữu file mà chưa trao đổi.

## Nghiệm thu riêng
Test qua UI/controller production: lưu từ, cụm/câu, nghĩa/nguồn/liên kết, chọn wordlist/chủ đề/ngôn ngữ, kiểm ghi và đọc lại sau restart, dữ liệu sẵn có, lỗi lưu và không phản hồi giả; test dữ liệu tiếng Việt/multilingual. Nêu phần chưa xác định do ảnh thiếu và QA máy thật.

## Quy tắc chung và bàn giao
- Nguồn: Owner xác nhận đây là audit **1.40.7+52** từ bản sao lưu Mindwtr. Đây là báo cáo cần xác minh, không phải chứng nhận đã tái hiện hoặc đã sửa. Không sao chép toàn bộ backup/ảnh riêng tư lên GitHub.
- Trước khi nhận: fetch nhánh HUB, kiểm thẻ/AGENT-SYNC, PR mở và lịch sử chống trùng; nếu có người giữ cùng lane thì phối hợp, không mở nhánh trùng. Nhận theo quy trình `docs/project/MAILBOX.md`; dùng nhánh session được cấp, không force-push nhánh HUB.
- Được phép sửa lỗi trong phạm vi sau khi rà; ưu tiên những phần làm được, tách bàn giao từng phần. Không tự mở rộng sang tính năng/ý tưởng khác, không dàn trải hoặc xóa dữ liệu/cài đặt người dùng. Nếu chưa tái hiện, báo rõ còn mở thay vì đoán và khẳng định đã sửa.
- Nộp PR + mô tả triệu chứng, nguyên nhân có bằng chứng, thay đổi, test fail-trước/pass-sau khi khả thi; báo lệnh, kết quả, SHA và CI đúng head, nêu test tự động khác QA thật. Nếu không có Flutter/máy, dùng CI và ghi rõ chưa kiểm. Không phát hành beta; HUB gom các bản an toàn và xin/nhận chỉ định phát hành riêng.
- Không đổi README, cổng, KANBAN hay thư của người khác; không ép xanh test, không reset/stash worktree bẩn. Chỉ dùng dữ liệu kiểm thử vô hại.

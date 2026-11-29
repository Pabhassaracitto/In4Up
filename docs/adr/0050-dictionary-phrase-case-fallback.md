# ADR-0050 — Tra cụm chữ hoa có dấu trong tab Đọc

Bổ sung ADR-0051. SQLite NOCASE mặc định không gập chữ hoa Unicode, nên
“Đối thoại” có thể không khớp mục “đối thoại” mặc dù trong từ điển có. Lượt
kiểm tra ứng viên thử trước nguyên văn, sau đó thử `toLowerCase()` khi khác;
hiển thị nguyên văn trong câu nhưng mở màn Từ điển bằng chính khóa đã khớp.
Chỉ tra chỉ mục, không tự sửa dữ liệu nguồn hoặc thay nghĩa tiếng vừa chạm.

Giới hạn cũ vẫn áp dụng: 5 ứng viên, 8 bộ đầu, 3 gợi ý, một lượt quét; mỗi
ứng viên có tối đa hai biến thể và có thể phải mở tối đa 16 DB (80 lượt cho cả
lần quét trong trường hợp xấu). Không biến thể hoa khác, không Unicode NFC/NFD
hay collator đầy đủ; chữ viết hoa trong chính từ điển vẫn có thể không khớp.
Khi các bộ lưu cách viết khác nhau, tra khóa đã khớp có thể không gom đủ các
bộ; trang đầy đủ vẫn có thể báo kết quả khác/sót. Không coi việc không tìm thấy
là kết luận từ không tồn tại. Cần đo độ trễ trên thiết bị và cân nhắc batch
index/collation sau, không cập nhật DB người dùng tùy tiện.

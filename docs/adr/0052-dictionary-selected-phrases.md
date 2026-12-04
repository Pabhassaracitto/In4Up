# ADR-0052 — Tra nguyên đoạn được chọn trong PDF, Web và từ app khác

Trạng thái: thử nghiệm, chờ CI và QA thiết bị; bổ sung ADR-0051.

Không thể suy ra “hội thoại” chỉ từ chuỗi “hội” mà app khác gửi: Android
PROCESS_TEXT chỉ có phần người dùng chọn, không có câu xung quanh. Không đọc
clipboard, Accessibility hoặc màn hình để lấy thêm chữ. Người dùng bôi chọn
nguyên cụm rồi chủ động tra; giữ cả hành động dịch cũ.

- PDF: sau khi bôi, thanh chọn có nút Từ điển; mở màn tra nguyên cụm. Thanh
  thao tác cuộn ngang trên màn hẹp, nút đóng vẫn cố định.
- Web Reader nhúng: sau khi bôi, menu Thao tác học tập có “Tra từ điển”, cạnh
  đường dịch đoạn sẵn có. Linux đang mở trình duyệt ngoài, không có thanh này.
- Android PROCESS_TEXT: hành vi đã thống nhất vẫn như cũ (một token → Từ điển,
  nhiều token → Dịch). Sheet dịch có thêm nút “Tra từ điển” cho toàn bộ đoạn
  đã chọn. **Dịch vẫn tự khởi chạy trước**, có thể dùng mạng tùy cấu hình như
  trước; nút mới không tự gửi thêm yêu cầu dịch. Back quay về sheet dịch.

Các đường mới trim hai đầu và giữ nguyên mọi ký tự bên trong, kể cả khoảng
trắng; tối đa 256 Unicode rune. Dài hơn báo người dùng chọn ngắn hơn, không
lặng lẽ cắt. Mở màn Từ điển theo nguồn `pdf`/`web`/`process_text`; lịch sử tra
vẫn hoạt động như màn chính. Không đoán ranh giới hoặc tự chia cụm, không nối
chéo cột/trang PDF. Exact match vẫn phụ thuộc index, dấu, Unicode và thứ tự
nguồn; nếu không có mục thì kết quả rỗng không có nghĩa là cụm vô nghĩa.

Chưa làm gợi ý tự động ở PDF/Web hay ngoài app, chưa sửa tokenizer Web ASCII,
chưa tìm cụm từ chữ được chạm mà không có ngữ cảnh. Cần kiểm thử thật selection
PDF thường/OCR, web tiếng Việt, app ngoài cold/warm, Back, màn hẹp/font lớn,
TalkBack, quyền/mạng, chuỗi dài, nhiều dòng, bộ mất/lỗi và tra EN/VI. Test
widget/CI không chứng minh những môi trường trên đã hoạt động trên thiết bị.

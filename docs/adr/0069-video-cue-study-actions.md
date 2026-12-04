# ADR-0069 — Học câu từ phụ đề video local

- Trạng thái: **đề xuất, chờ review và QA thiết bị**.
- Phạm vi: lựa chọn một câu trong phụ đề video local và chạy hành động học;
  không thay đổi luồng YouTube, nguồn đang mở ở tab Đọc, player Nghe hay STT.

## Bối cảnh và quyết định

Video có đồng hồ và danh tính nguồn riêng. Không đưa phụ đề vào TextProvider
như một tài liệu mới: thao tác đó sẽ thay tài liệu đang đọc và có thể gắn nhầm
vị trí/selection. Danh sách phụ đề tiếp tục dùng đồng hồ video và chạm câu để
seek. Nút Học câu riêng mở văn bản có thể chọn; từ/cụm được chọn chuyển trực
tiếp vào màn tra từ điển dùng chung. Dịch dùng sheet dịch selection của Đọc,
truyền trực tiếp phần chọn hoặc cả câu, cùng lựa chọn ngôn ngữ của người dùng
trong Đọc. Không ghi kết quả dịch đè lên video, phụ đề hoặc tài liệu Đọc.

Khi mở Học câu, player tạm dừng và không tự phát lại khi đóng; người dùng chủ
động tiếp tục. Tra từ yêu cầu chọn rõ văn bản, không đoán từ đầu tiên. Dịch là
thao tác chủ động, dùng cấu hình engine hiện có và có thể dùng mạng; UI nói rõ.
Không tự gửi toàn bộ transcript. Hành động không tạo evidence hoặc lưu tiến độ
học; từ/cụm có thể được xử lý bởi màn từ điển hiện có theo chính sách của nó.

## Phạm vi chưa thực hiện và kiểm chứng

Không tuyên bố có toàn bộ tính năng YouTube hay Đọc: chưa có dịch hàng loạt,
hiển thị song ngữ đồng bộ, đánh dấu từ theo trạng thái YouTube, shadowing,
hoặc lưu bản dịch theo video. Tính năng mới cũng không sửa lỗi văng Whisper.
Cần review ranh giới module và QA thật trên Android/iOS: chọn Unicode/RTL,
tra cụm, đổi ngôn ngữ dịch, chế độ offline và online, đóng/tua/phát lại,
phụ đề gốc lẫn tự tạo, và xác nhận tài liệu Đọc/video nguồn không đổi. Unit
và widget test không thay thế QA player/plugin thực tế.

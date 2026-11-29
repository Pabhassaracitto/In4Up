# ADR-0051 — Gợi ý cụm từ khi chạm trong tab Đọc

Trạng thái: thử nghiệm; chờ CI và kiểm thử dữ liệu/thiết bị thật.

Một dấu cách trong tiếng Việt thường ngăn **tiếng**, không nhất thiết ngăn
**từ**: “hội thoại” có thể là một mục từ, còn “hội” và “thoại” cũng có nghĩa
riêng. Không được tự thay nghĩa từ vừa chạm bằng mục dài nhất hoặc đoán ngôn
ngữ từ dấu; tiếng Anh cũng có mục nhiều từ, và tiếng Việt có từ không dấu.

Khi chạm trong tab Đọc (cả chữ liền và ô chữ), pop vẫn hoạt động với từ vừa
chạm. Từ dòng gốc và vị trí chạm, thử những cụm 2–3 tiếng chứa tiếng đó, không
vượt dấu câu hoặc xuống dòng. Chỉ gợi ý mục có trong index của bộ đang bật;
người dùng chủ động chọn cụm để mở màn Từ điển, tra lại đầy đủ theo thứ tự bộ.
Không đổi từ đang phát âm, mức độ khó, lưu từ, hoặc mượn nghĩa của tiếng lẻ.
Tìm gợi ý chỉ truy vấn cột headword read-only, không đọc nghĩa, không gửi mạng;
đường tra hiện hữu có thể dùng mạng như trước. Không xem không có gợi ý là bằng
chứng từ không tồn tại. Khi bôi chọn rõ ràng và bấm Từ điển ở tab Đọc, tra
nguyên đoạn người dùng chọn thay vì lặng lẽ cắt còn tiếng đầu nếu hơn 3 tiếng.

Giới hạn: tối đa 5 ứng viên ≤64 rune, 8 bộ ưu tiên đầu, 3 gợi ý, một lượt quét
mỗi isolate; khi pop đóng/hay bộ thay đổi, bỏ kết quả cũ, nhưng không hủy được
I/O SQLite đang chạy. Nếu còn một lượt quét chưa xong, pop tiếp theo bỏ qua gợi
ý, không xếp hàng vô hạn. Không thử toàn bộ các biến thể chữ hoa có dấu, Unicode
NFC/NFD, dấu câu, cụm dài hơn 3 tiếng hay từ ngoài index. SQLite NOCASE không
đầy đủ Unicode; nguồn lỗi/thiếu có thể làm mất gợi ý mà không có nghĩa là không
có từ. Không thay đổi tokenizer/tô màu hoặc nội dung gốc. Đây không phải mô hình
phân đoạn hay khử nhập nhằng ngữ cảnh.

PDF, Web, PROCESS_TEXT ngoài app và bong bóng Android **chưa** có tính năng gợi
ý này. PROCESS_TEXT hiện vẫn ưu tiên dịch cho cụm/câu; nên thiết kế lối chọn rõ
“Tra từ điển / Dịch” hoặc tra nguyên cụm cục bộ có giới hạn rồi vẫn cho chuyển
sang dịch, tránh tự nhận nhầm câu là từ. Web còn dùng regex ASCII trong JS và
controller, cần sửa Unicode và giữ đúng vị trí trên DOM trước khi nối gợi ý.
PDF cần chọn phạm vi theo vị trí/line và OCR, không ghép chữ qua cột/trang.
Việc tra bằng thao tác bôi chọn nguyên cụm vẫn là phương án tường minh.

Cần QA: từ điển Việt thật có “hội thoại”, “học sinh”, từ không dấu và nhiều
nghĩa; chạm từng tiếng, từ lặp, dấu câu, cả hai kiểu hiển thị, chọn cụm dài,
chuyển bộ/import/xóa khi đang tra, index thiếu/lỗi, EN phrase, TalkBack, RAM và
độ trễ. Không khẳng định đạt cho PDF/Web, mọi bộ từ điển, Unicode hay máy thật.

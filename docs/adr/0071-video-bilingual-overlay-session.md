# ADR-0071 — Bản dịch tạm trên player video local

- Trạng thái: **đề xuất, chờ review và QA thiết bị**.
- Bổ sung ADR-0070: thay quyết định xóa kết quả hiển thị ngay khi đóng bảng.

## Quyết định

Các câu đã dịch thành công được giữ tạm trong state của player, đồng bộ trên
video theo cùng `SubtitleParser.cueAt` và vị trí phát được dùng cho câu gốc.
Bản dịch không được ghi vào transcript, phụ đề hay video. Khi đóng bảng, phiên
ở bảng được dispose và không khởi chạy thêm request; kết quả đang bay bị bỏ.
Các câu đã nhận trước đó vẫn hiện đến khi đóng player hoặc nguồn phụ đề thay
đổi. Khi mở lại bảng, các câu này được phục hồi không gửi thêm request;
người dùng có thể chủ động dịch tiếp các câu chưa có. Ẩn/hiện trong bảng áp
dụng cả với overlay. Câu dài hiển thị tối đa bốn dòng trên mỗi phần gốc/dịch;
bảng phụ đề vẫn chứa đầy đủ nội dung.

Snapshot gắn với danh sách cue hiện tại và cặp ngôn ngữ nguồn/đích đã chụp.
Nguồn được thay, sửa hoặc khôi phục làm xóa snapshot. Khi cặp ngôn ngữ đang
chọn khác, snapshot cũ không hiển thị hoặc được dùng để khởi tạo bảng mới;
nếu đổi lại cặp cũ trong cùng phiên, snapshot đó vẫn có thể dùng lại. Kiểm
tra danh tính danh sách và cue để không ghép bản dịch với một phiên nguồn khác,
kể cả cue trùng thời gian. Ngoài phạm vi snapshot trong RAM, cache và engine
vẫn thuộc `TranslationService`; không cam kết không có cache hoặc yêu cầu
mạng đã phát sẽ dừng tức thời.

## Rủi ro và nghiệm thu

Unit/widget test kiểm tra mốc bắt đầu/kết thúc, tìm cue theo thứ tự player,
source/cặp ngôn ngữ khác, hủy, phục hồi và ẩn/hiện. Chưa có QA thực tế: cần
kiểm seek nhanh, cue chồng lấn, video dài, xoay màn, nền trước/sau, bộ chọn
ngôn ngữ thay khi bảng mở, đóng bảng khi request đang chạy, dừng/tiếp tục phát,
phụ đề dài và đúng video sau reopen trên Android/iOS. Chưa có lưu bản dịch qua
reopen video, đồng bộ đám mây, đánh dấu từ hay shadowing. Không coi CI là QA
thiết bị hoặc là bản sửa lỗi văng Whisper.

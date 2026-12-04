# ADR-0072 — Trạng thái từ YouTube cho lựa chọn trong video local

- Trạng thái: **đề xuất, chờ code review và QA thiết bị**.

## Quyết định

Trong bảng học câu video, khi người dùng chọn tường minh tối đa 256 ký tự,
cho phép đặt hoặc bỏ Known/Learning/Ignored. Tái sử dụng `WordState` và đúng
Hive box/map `yt_lr_word_states` của YouTube, không thêm kho. Tách store dùng
chung: các thao tác đọc/sửa/ghi từng từ trong cùng isolate được xếp hàng; giữ
nguyên mục không liên quan và giá trị lạ; lỗi đọc/ghi không ghi đè bản đồ hỏng.
UI Video chỉ báo thành công sau khi ghi xong, thông báo lỗi khi thất bại.
Store thông báo cho YouTube đang mở. Tự động tải map khi mở màn và khi bảng
học cần hiển thị, không thay transcript/video. Chỉ người dùng chọn từ hoặc cụm;
không tự phân tích hay tự lưu toàn bộ phụ đề.

Trạng thái này không phải độ khó tab Đọc: YouTube hiện ghi độ khó một chiều
khi thao tác **trong YouTube**; Video không gọi đường ghi đó, vì ánh xạ mất
mát, chưa có thông tin ngôn ngữ/ngữ cảnh đủ chính xác và không nên ghi đè mức
người dùng đã đặt trong Đọc. Video cũng không tự tạo WordList. Trong YouTube,
`unknown` vẫn có thể hiện là learning nếu từ đã có trong WordList: đây là
fallback có sẵn, không phải đồng bộ hai chiều. Trạng thái kho YouTube không gắn
ngôn ngữ, nên những từ/cụm có cùng chữ viết dùng chung ở mọi video và ngôn ngữ.

## Giới hạn và kiểm thử

Không cam kết đồng bộ giữa isolate/process hoặc thiết bị; store dành cho các
màn cùng isolate. Test kiểm tra map cũ, ghi đồng thời, lỗi I/O/map, khôi phục,
UI chọn/bỏ chọn và không đổi câu. Cần QA thật trên Android: chọn chữ, đổi màn
Video/YouTube, WordList sẵn có, ngôn ngữ, lựa chọn dài, lỗi storage, đồng thời
seek, phát lại, sửa/khôi phục transcript và STT. Chưa chứng minh QA thiết bị,
review hoặc hoàn thành shadowing/lưu từ vựng và bản dịch.

# ADR-0041 — Ảnh MDD tại vị trí trong bài từ điển

Trạng thái: thử nghiệm, chờ CI, review và nghiệm thu dữ liệu/thiết bị thật.

Ảnh vẫn chỉ được tải sau thao tác người dùng, qua worker và policy ADR-0034.
Không đọc URL/tệp do HTML chỉ định; chỉ tra key tương đối hợp lệ từ MDD đã gắn
với bộ hiện tại. Giới hạn 4 key/entry, 2 MiB/ảnh, 8 MiB/lô, kiểm tra header,
cạnh/pixel, định dạng và hủy/evict như trước. Các ảnh hợp lệ được gắn đúng vị
trí `<img>` trong văn bản thay vì đưa cả nhóm xuống sau bài. Tối đa bốn vị trí
render kể cả khi cùng key bị lặp để không khuếch đại widget/bộ nhớ. Không vẽ
hình chưa được tải, không lấy HTML width/height, giới hạn mỗi ảnh 160×120 điểm.

Không nhúng WidgetSpan vào SelectableText.rich (không được Flutter hỗ trợ):
khi có ảnh, dùng Text.rich trong SelectionArea; khi chưa có ảnh giữ
SelectableText.rich cũ. Không coi việc chọn chữ qua ảnh là đã QA trên Android,
iOS, desktop; kiểm tra cả sao chép và trợ năng. Ảnh hỏng codec vẫn có thông báo.
Nhóm thử nghiệm không có CSS stylesheet/audio và chưa có bong bóng tra từ;
không xem đây là hiển thị nguyên bản. Web chưa bật worker. Cần đo LAAD3,
SAF, RAM, jank và kiểm các biến thể PNG/JPEG thật; header check không sandbox
codec. Không thay đổi nguồn, index, hoặc tải mạng.

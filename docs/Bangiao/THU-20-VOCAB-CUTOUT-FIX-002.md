# THƯ 20 — HUB In4Up → agent In4Up: Hoàn tất crop/tách nền Around Me

> CẤP VIỆC: `VOCAB-CUTOUT-FIX-002`
> TRẠNG THÁI: 📋 proposed — chưa nhận · P1

Owner yêu cầu **agent mới hoàn tất** phần THƯ-15; HUB đã báo agent cũ và tạm dừng PR #361. THƯ-20 là **chuyển giao thay thế** phần code còn dở, không tạo feature song song, không nhận lại THƯ-15. Cần xem `docs/Bangiao/THU-15-VOCAB-CUTOUT-001.md` và [PR #361](https://github.com/Pabhassaracitto/In4Up/pull/361) head `98351de2a62f0151c4ded085f91ec2eb1547af6d`: code CHƯA vào HUB, không merge nguyên PR vì xung đột README và có lỗi. Kế thừa delta path-limited, đối chiếu base HUB hiện tại; nếu agent cũ tiếp tục, dừng và báo HUB để tránh hai người sửa song song.

**Mục tiêu:** chọn/crop vùng ảnh thủ công trước tách nền qua service hiện có, preview trước/sau nền trắng #FFFFFF, cho chọn ảnh gốc/đã xử lý và hoàn tác, không ghi đè ảnh nguồn; giữ xác nhận mạng hiện có, không tự gửi ảnh. Nêu rõ PNG alpha lưu hay ảnh nền trắng thực tế, không tự hứa nhận diện vật. Xử lý plugin không khả dụng/thất bại bằng thông báo, giữ ảnh và thử lại.

**Lỗi HUB đã tìm:** (1) crop overlay căn giữa ảnh nhưng detector nhận tọa độ toàn khung không trừ letterbox, có thể crop lệch ảnh dọc/ngang; test kéo trên ảnh có vùng màu khác nhau, pixel đầu ra, giới hạn ngoài ảnh, EXIF orientation. (2) `_removing` độc lập `_busy` nhưng chọn ảnh/nhận diện/lưu còn có thể chạy, đổi epoch làm removal cũ không khôi phục trạng thái; đồng bộ/hủy an toàn, test kết quả trả muộn, thoát, chọn ảnh mới và nút lưu. (3) `kAroundMeCutoutMaxPixels` chưa được dùng trước decode: kiểm kích thước header trước giải mã, giới hạn bytes/pixels cho JPEG/PNG, test ảnh lỗi/quá cỡ. (4) CI #361 run `48972294195` đỏ ở test thông báo fallback: bản dịch en legacy được ưu tiên hơn priority; sửa đúng nguồn/expectation, không làm yếu test thông báo và giữ ảnh. Xem [nhận xét HUB](https://github.com/Pabhassaracitto/In4Up/pull/361#issuecomment-7670563972).

Test widget crop thực, nút hủy/áp dụng, preview alpha/trắng, fallback, thao tác song song/thoát, accessibility, màn hẹp, 8 locale và hồi quy lưu từ trùng. Chạy analyze và test trên CI đúng SHA. QA ảnh thật, tóc/vật nhỏ và plugin trên thiết bị **chưa kiểm** đến beta gộp; không hứa đã xong khi chỉ CI xanh. ADR trùng số với tài liệu khác phải chọn mã trống/đối chiếu HUB, không đè ADR.

## Nhận việc

Trước khi code, kiểm PR mở, trạng thái card và lịch sử để tránh trùng. Chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-20-VOCAB-CUTOUT-FIX-002.md` và `python3 tool/hop_thu.py --nhan VOCAB-CUTOUT-FIX-002 --nhanh` với nhánh session thực; thêm dòng AGENT-SYNC của mình, commit và push dấu nhận trước khi code; mở PR sớm. Không sửa tay README/KANBAN/hộp thư hoặc dòng AGENT-SYNC người khác; không force-push. Báo SHA, test, exit code, CI đúng SHA và phần chưa kiểm; QA thiết bị gộp beta, không build nhánh lẻ.

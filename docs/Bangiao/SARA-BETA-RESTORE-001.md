# SARA-BETA-RESTORE-001 — khôi phục lựa chọn Sara trong beta

## Phạm vi và bằng chứng

Trên mã beta trước sửa, `IN4UP_FACE_TO_FACE_BETA` mặc định false; build Android workflow truyền false nếu không chủ động bật, còn Linux/Windows/iOS không truyền. Cùng cờ kiểm soát ba chế độ Chat/Cả hai/Nhân vật, các nhóm diện mạo bổ sung và khôi phục lựa chọn đã lưu. Không đổi mặc định cho stable: build beta từ tag bật; build beta thủ công mặc định bật nhưng cho phép tắt rõ ràng. Chính sách dùng chung bốn job phát hành `build_final_complete.yml`, không thay workflow khác hay APK đã phát hành.

So với tag `1.40.0-Beta`, ID `water_lotus_boy` từng chỉ Sen Nước riêng; từ `1.41.1-beta.1` bị ánh xạ sang Sen dung hợp. Khôi phục ID cũ sang `legacyLotusWater` (beta bật cờ), không sửa/xóa giá trị Hive khi load. Mặc định stable vẫn áp chính sách ẩn các diện mạo beta. Mã `sunny_bodhi_sprout` và `kalyana_lotus_kid` từng có ở 1.40.0 nhưng đã bị loại trước thay đổi này; **chưa khôi phục**, không tuyên bố toàn bộ diện mạo 1.40.0 đã trở lại. Cần quyết định/thiết kế khôi phục các nhân vật đó riêng, bao gồm asset, khẩu hình và dữ liệu đã lưu; không giả bằng nhân vật khác.

## Cần xác minh trước phát hành

- CI `sara_beta_readiness.yml` kiểm Python policy + Flutter tests hai trạng thái cờ; CI xanh không thay QA thiết bị.
- Bản beta mới phải build từ SHA có thay đổi này, ghi chính xác cờ, tag, SHA, checksum, package/chữ ký; beta.1/beta.2 cũ không tự thay đổi. Không tự cập nhật asset phát hành cũ.
- QA chung trên bản mới: mở Sara, xác nhận 3 chế độ và chuyển qua lại không mất hội thoại/bản nháp; chọn các nhóm diện mạo, đóng/mở ứng dụng vẫn giữ lựa chọn, nâng cấp từ dữ liệu cũ Sen Nước; quay lại tab Đọc/PDF và kiểm tiếng/khẩu hình. Kiểm kích thước màn hình, trợ năng; các hình preview có rig thử nghiệm cần kiểm riêng. Không xóa dữ liệu Owner.
- Không suy rằng 1.40.0 có ba chế độ mới: tag đó không có `mascot_conversation_view.dart`; bản/nguồn mà Owner từng thấy có thể khác, cần đối chiếu nếu có file hoặc ảnh.

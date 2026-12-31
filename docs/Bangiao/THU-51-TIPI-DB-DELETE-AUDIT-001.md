# THƯ 51 — HUB In4Up → agent In4Up: Sửa xóa cơ sở dữ liệu Tipiṭaka không phản ứng

> CẤP VIỆC: `TIPI-DB-DELETE-AUDIT-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận; ưu tiên lỗi Owner #412

## Báo cáo và phạm vi
Owner dùng In4Up **1.40.7**, xác nhận bấm xóa **cơ sở dữ liệu Tipiṭaka** mà không phản ứng. Chưa rõ nhấn nút không hiện xác nhận, nút đang vô hiệu hay sau xác nhận mới kẹt; cần xác minh, không suy đoán nguyên nhân. Theo dõi #412, phân biệt lỗi gói Hàn #408 và hàng đợi import #410. Không yêu cầu Owner xóa, cài lại hoặc cung cấp dữ liệu riêng để thử.

Trên HUB, `download_screen.dart::_deleteDatabase` kiểm `_busy`, hỏi xác nhận, gọi `TipitakaDb.deleteDatabase`, refresh và snackbar; nút vô hiệu lúc `busy`. Rà toàn bộ luồng thực tế, khác biệt 1.40.7/HUB, vòng đời màn, dialog, trạng thái import/ghi và đường delete/handle/lock; đây là manh mối, **không phải kết luận**. Tái hiện với DB/gói mẫu tạm độc lập, ghi rõ trường hợp nào tái hiện hoặc chưa xác minh.

## Sửa và an toàn
- Chạm nút khả dụng phải đưa ra xác nhận rõ nội dung và phạm vi xóa. Nếu đang bận/không thể xóa, giải thích lý do, tiến độ và đường phục hồi/hủy an toàn thay vì im lặng; không cho lệnh xóa chen tác vụ ghi đang chạy.
- Chỉ thực hiện xóa sau xác nhận chủ động, thông báo chính xác phạm vi trước khi xóa; hủy hoặc lỗi trước xác nhận không đổi dữ liệu. Không mở rộng phạm vi xóa DB, backup, gói tải hay dữ liệu người dùng ngoài thứ nêu rõ và được xác nhận. Không tự xóa bản sao lưu ngoài phạm vi; kiểm file/handle/cache thực, không giả định có thể import lại mọi dữ liệu cá nhân.
- Chỉ báo thành công sau khi kiểm kết quả thật, làm mới UI; báo lỗi/hoàn tất một phần trung thực và hướng xử lý an toàn, không treo busy vĩnh viễn, chống nhấn lặp và lifecycle/dispose. Bảo vệ dữ liệu và không phá import #408/#410.

## Nghiệm thu
Widget và service thực với DB tạm: nút/chạm, xác nhận/hủy, DB tồn tại/không tồn tại, concurrent import/busy, lỗi và kết quả một phần, xử lý handle, refresh, nhấn lặp, dispose và thử lại; kiểm không xóa dữ liệu ngoài phạm vi, không báo thành công giả. Test chạy CI đúng SHA; ghi rõ Android thật và các trường hợp chưa kiểm. Không coi source-scan là test hành vi hay CI là QA máy thật.

## Điều phối
Đọc AGENTS.md, MAILBOX/KANBAN, PR mở, issue #412/#408/#410 và lịch sử, lấy HUB mới; tránh agent cùng sửa DB/import mà chưa phối hợp. Một thư một việc, không sửa README/KANBAN/MAILBOX/workflow/version; cần cổng CI báo HUB tên test. Không force-push, tự merge hay release. Báo SHA, test thực chạy/chưa chạy và QA máy.

Nhận việc qua `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-51-TIPI-DB-DELETE-AUDIT-001.md`, rồi `--nhan TIPI-DB-DELETE-AUDIT-001` với nhánh session thực; ghi AGENT-SYNC và mở PR sớm.

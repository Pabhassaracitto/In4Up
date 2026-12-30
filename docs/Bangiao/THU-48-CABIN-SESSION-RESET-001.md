# THƯ 48 — HUB In4Up → agent In4Up: Cabin bắt đầu phiên mới không lẫn chữ phiên cũ

> CẤP VIỆC: `CABIN-SESSION-RESET-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Hiện tượng và hiện trạng
Owner báo sau phiên dịch Cabin, muốn dùng phiên mới nhưng chữ phiên trước còn hiện. Kiểm tái hiện đường sản phẩm: stop/start, ra/vào màn, cấu hình/lưu phiên; không giả định xóa lịch sử luôn là yêu cầu. HUB có menu “Xóa khỏi màn hình” gọi `clearHistory` và nói không xóa phiên/ghi âm đã lưu; kiểm đúng đường và khả năng người dùng không tìm thấy, không coi đó là đã sửa.

## Việc cần làm
Có cơ chế rõ, dễ thấy bắt đầu phiên mới với vùng hiển thị sạch và tách phiên cũ; khi có nội dung chưa lưu, giải thích, cho hủy/giữ/lưu phù hợp luồng hiện hữu, không âm thầm xóa. Tạm dừng/tiếp tục cùng phiên vẫn giữ chữ. Phân định session/generation để callback STT/dịch/TTS, caption tạm, bản dịch trả muộn, timer/buffer không chèn vào phiên mới; xử lý stop/flush cuối câu theo hợp đồng hiện có. Không tự xóa bản ghi âm, phiên đã lưu hay dữ liệu; xử lý hủy/đóng an toàn, không bắt tải model.

## Nghiệm thu
Test production/service/widget: phiên A có final/partial rồi bắt đầu B; B trống, A đã lưu nguyên; callback A trả muộn không hiện/sai lưu vào B; pause/resume giữ chữ; stop lúc nhận diện không mất câu theo CABIN-FLUSH-001; quay lại, bấm nhiều lần, lỗi/hủy/đổi ngôn ngữ và xoay màn hình. Test semantics/i18n, CI đúng SHA; chưa QA mic/STT Android ghi chưa kiểm.

## Điều phối
Đọc AGENTS.md, kiểm KANBAN/MAILBOX, PR mở và lịch sử chống trùng; lấy HUB mới. Một thư một việc, phối hợp PR chạm file, không tự mở rộng. Không sửa README/KANBAN/MAILBOX/workflow hoặc version; nếu cần cổng CI, báo HUB kèm tên test. Không force-push, tự merge hay release. Nêu SHA, run/test thực chạy và chưa chạy; mock/source-scan không thay QA Android. Làm nhỏ, an toàn và chuẩn bị beta theo quyết định HUB.

Nhận việc qua `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-48-CABIN-SESSION-RESET-001.md`, rồi `--nhan CABIN-SESSION-RESET-001` với nhánh session thực; ghi AGENT-SYNC và mở PR sớm.

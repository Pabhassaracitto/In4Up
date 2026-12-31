# THƯ 47 — HUB In4Up → agent In4Up: Video tạo lời không khóa trải nghiệm

> CẤP VIỆC: `I4U-VIDEO-FLOW-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Hiện tượng và phạm vi
Owner báo khi Video tạo lời/nhận diện âm thanh màn hình bị cứng, phải chờ, làm gián đoạn trải nghiệm. Chưa xác định là overlay modal hay UI thread bị block; không coi báo cáo là đã tái hiện. Kiểm đường production, video cục bộ và YouTube/đường liên quan nếu app thực sự hỗ trợ. Khảo sát THƯ-16/21 (không tự bật countdown chưa duyệt), video_transcription_dialog, video_player_screen, tác vụ STT/FFmpeg và job hiện có; tránh làm trùng.

## Việc cần làm
Cho người dùng tiếp tục xem/điều khiển video trong khi nhận diện nếu an toàn; tiến độ gọn, có trạng thái, lỗi và hủy rõ, không tự bật/tải model, không giả định tiến độ tuyến tính. Tác vụ dài không chặn UI; tái dùng worker/job, không chạy trùng ngoài chủ ý. Có thể đóng bảng tiến độ và mở lại; điều hướng nền, rời màn, đổi video và app bị hệ điều hành dừng phải có hành vi rõ ràng, không hứa tiếp tục khi nền tảng không hỗ trợ. Không ghi đè phụ đề sẵn có nếu chưa xác nhận, không mất bản gốc hay xuất nhầm cho video khác; chỉ áp kết quả đúng video/job và theo lựa chọn người dùng. Không gửi âm thanh ra mạng hay đổi engine STT ngoài lựa chọn hiện có.

## Nghiệm thu
Test production: phát/tạm dừng/seek khi STT chậm, đóng/mở tiến độ, lỗi/model thiếu, hủy từng giai đoạn, bấm hai lần, đổi/đóng video, kết quả về muộn, bảo vệ phụ đề; không cập nhật widget đã dispose hoặc leak worker/temp. Kiểm i18n, chữ lớn, accessibility. Test chạy thật CI; Android thật đo đáp ứng, giật khung hình, RAM/pin và nền, chưa đo ghi chưa kiểm.

## Điều phối
Đọc AGENTS.md, kiểm KANBAN/MAILBOX, PR mở và lịch sử chống trùng; lấy HUB mới. Một thư một việc, phối hợp PR chạm file, không tự mở rộng. Không sửa README/KANBAN/MAILBOX/workflow hoặc version; nếu cần cổng CI, báo HUB kèm tên test. Không force-push, tự merge hay release. Nêu SHA, run/test thực chạy và chưa chạy; mock/source-scan không thay QA Android. Làm nhỏ, an toàn và chuẩn bị beta theo quyết định HUB.

Nhận việc qua `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-47-I4U-VIDEO-FLOW-001.md`, rồi `--nhan I4U-VIDEO-FLOW-001` với nhánh session thực; ghi AGENT-SYNC và mở PR sớm.

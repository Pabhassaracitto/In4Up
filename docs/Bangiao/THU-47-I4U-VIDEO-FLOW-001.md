# THƯ 47 — HUB In4Up → agent In4Up: Video tạo lời không khóa trải nghiệm

> CẤP VIỆC: `I4U-VIDEO-FLOW-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Hiện tượng và phạm vi
Owner báo khi Video tạo lời/nhận diện âm thanh màn hình bị cứng, phải chờ, làm gián đoạn trải nghiệm. Chưa xác định là overlay modal hay UI thread bị block; không coi báo cáo là đã tái hiện. Kiểm đường production, video cục bộ và YouTube/đường liên quan nếu app thực sự hỗ trợ. Khảo sát THƯ-16/21 (không tự bật countdown chưa duyệt), video_transcription_dialog, video_player_screen, tác vụ STT/FFmpeg và job hiện có; tránh làm trùng.

## Việc cần làm
Cho người dùng tiếp tục xem/điều khiển video trong khi nhận diện nếu an toàn; tiến độ gọn, có trạng thái, lỗi và hủy rõ, không tự bật/tải model, không giả định tiến độ tuyến tính. Tác vụ dài không chặn UI; tái dùng worker/job, không chạy trùng ngoài chủ ý. Có thể đóng bảng tiến độ và mở lại; điều hướng nền, rời màn, đổi video và app bị hệ điều hành dừng phải có hành vi rõ ràng, không hứa tiếp tục khi nền tảng không hỗ trợ. Không ghi đè phụ đề sẵn có nếu chưa xác nhận, không mất bản gốc hay xuất nhầm cho video khác; chỉ áp kết quả đúng video/job và theo lựa chọn người dùng. Không gửi âm thanh ra mạng hay đổi engine STT ngoài lựa chọn hiện có.

## Nghiệm thu
Test production: phát/tạm dừng/seek khi STT chậm, đóng/mở tiến độ, lỗi/model thiếu, hủy từng giai đoạn, bấm hai lần, đổi/đóng video, kết quả về muộn, bảo vệ phụ đề; không cập nhật widget đã dispose hoặc leak worker/temp. Kiểm i18n, chữ lớn, accessibility. Test chạy thật CI; Android thật đo đáp ứng, giật khung hình, RAM/pin và nền, chưa đo ghi chưa kiểm.

## Bổ sung tiêu chí đạt — hiện chữ dần và thí điểm điều phối

- Mobile: dùng partial theo chunk thực có của engine hiện tại nếu khả dụng;
  preview hiện từng đoạn theo timestamp nguồn, đúng video/job/revision. Desktop
  nếu chưa có partial thì báo trung thực rằng kết quả hiện sau khi xử lý xong;
  không giả streaming, không tự thay engine hoặc tải model.
- Preview chỉ tạm trong bộ nhớ, không ghi đè phụ đề cũ. Chỉ áp khi người dùng
  chọn và xác minh lại video/job/revision cùng phiên bản phụ đề ngay trước áp;
  hủy, lỗi, đổi video hay callback cũ không được áp sai hoặc làm mất dữ liệu.
- Test production và widget chứng minh từng đoạn/timestamps, play/pause/seek,
  cancel/đổi video/callback trễ, thay phụ đề giữa lúc chạy, Apply và cleanup;
  CI đúng SHA. Ghi rõ phần engine/platform/test nào chưa kiểm, không lấy mock
  hay tiến độ giả làm bằng chứng partial thật.
- Agent đã nhận tiếp tục PR #405, tự test và đọc/sửa lỗi trong ngân sách thí
  điểm tại MAILBOX; báo SHA, lệnh/run, kết quả và chưa kiểm trên PR. HUB rà
  độc lập và kiểm cây hợp. QA Android thực tế (độ trễ, khung hình, RAM và nền)
  gom vào beta tổng hợp; không yêu cầu Owner thử riêng nhánh.

## Điều phối
Đọc AGENTS.md, kiểm KANBAN/MAILBOX, PR mở và lịch sử chống trùng; lấy HUB mới. Một thư một việc, phối hợp PR chạm file, không tự mở rộng. Không sửa README/KANBAN/MAILBOX/workflow hoặc version; nếu cần cổng CI, báo HUB kèm tên test. Không force-push, tự merge hay release. Nêu SHA, run/test thực chạy và chưa chạy; mock/source-scan không thay QA Android. Làm nhỏ, an toàn và chuẩn bị beta theo quyết định HUB.

Nhận việc qua `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-47-I4U-VIDEO-FLOW-001.md`, rồi `--nhan I4U-VIDEO-FLOW-001` với nhánh session thực; ghi AGENT-SYNC và mở PR sớm.

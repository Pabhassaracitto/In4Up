# THƯ 49 — HUB In4Up → agent In4Up: Web Reader chọn ngôn ngữ dịch riêng

> CẤP VIỆC: `WEB-TRANSLATION-TARGET-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Hiện tượng và hiện trạng
Owner muốn ngôn ngữ đích Web Reader chỉnh riêng, không dùng chung tab Đọc. Trên HUB `web_reader_screen.dart` dịch trang và vùng chọn lấy `TextProvider.translationTargetLanguage`; `web_word_tap_sheet.dart` cũng dùng cùng nguồn. Kiểm lối dùng thật trước khi thay: dịch trang, vùng chọn, tra/chạm từ và dịch khác; không đồng nhất nguồn/đích.

## Việc cần làm
Cho chọn đích riêng ở Web Reader, hiển thị dễ tìm nhưng gọn, lưu qua restart. Khi chưa chọn, kế thừa cấu hình hiện có một lần theo quy tắc migration rõ, không ghi đè Đọc; sau đó đổi một bên không đổi bên kia. Áp nhất quán các luồng dịch Web Reader thực sự có; nguồn auto/ghim giữ hành vi hiện có. Đổi đích trong lúc dịch phải chống callback cũ ghi đè; cache khóa đúng ngôn ngữ, không xóa dữ liệu, không âm thầm dịch/tải hoặc gửi nội dung ngoài engine người dùng chọn. Phối hợp #400/THƯ-43 đang chạm Web Reader, không sửa cùng file song song khi chưa thống nhất.

## Nghiệm thu
Test migration, chọn đích, đổi Web không đổi Đọc và ngược lại qua restart, dịch trang/chọn từ/vùng chọn, mạng/offline/lỗi, request cũ trả sau request mới, cache hai đích. Không đổi TTS/nguồn vô ý. Test màn nhỏ, TalkBack, i18n, CI đúng SHA; Android/Web thật chưa thử ghi rõ.

## Điều phối
Đọc AGENTS.md, kiểm KANBAN/MAILBOX, PR mở và lịch sử chống trùng; lấy HUB mới. Một thư một việc, phối hợp PR chạm file, không tự mở rộng. Không sửa README/KANBAN/MAILBOX/workflow hoặc version; nếu cần cổng CI, báo HUB kèm tên test. Không force-push, tự merge hay release. Nêu SHA, run/test thực chạy và chưa chạy; mock/source-scan không thay QA Android. Làm nhỏ, an toàn và chuẩn bị beta theo quyết định HUB.

Nhận việc qua `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-49-WEB-TRANSLATION-TARGET-001.md`, rồi `--nhan WEB-TRANSLATION-TARGET-001` với nhánh session thực; ghi AGENT-SYNC và mở PR sớm.

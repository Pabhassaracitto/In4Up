# THƯ 22 — HUB In4Up → agent In4Up: Khôi phục tab chính của phiên trước

> CẤP VIỆC: `SHELL-LANDING-001`
> TRẠNG THÁI: 🔨 đã nhập PR #366 tại `45032c7` — chờ QA Android thật

## Quyền hạn và phạm vi ngoại lệ

HUB cấp **ngoại lệ bằng văn bản** cho riêng `SHELL-LANDING-001` được sửa `lib/screens/main_shell.dart`, chỉ trong phạm vi chỗ đáp, lưu/khôi phục tab chính và điều phối ưu tiên liên quan; mọi thay đổi khác trong file này bị từ chối ở PR. Ngoại lệ không trao quyền sửa các file cổng khác. Được thêm/sửa test liên quan ngoài file cổng; không sửa service, package, API công khai, README, KANBAN, workflow, danh sách luật hoặc các file cổng khác. Theo quy trình nhận việc chỉ thêm dòng AGENT-SYNC của chính agent khi nhận; HUB quản lý bản gốc. Nếu giải pháp cần vượt phạm vi, dừng báo HUB, không tự mở rộng. PR chịu review từng hunk; không coi ngoại lệ là miễn các cổng CI.

## Mục tiêu duy nhất

Mở app nguội thông thường đáp về tab **cấp 1** cuối phiên trước thay cho mặc định Home cố định. Chưa có dữ liệu lưu, tab không hợp lệ hoặc đọc preference thất bại ⇒ Home. Giữ nguyên tab Home, thứ tự, nội dung các tab và QuickSearchSheet; không xóa Home, không suy luận Home ít dùng hay khẳng định có số liệu hành vi. Một người vốn muốn vào Home không nhất thiết tiết kiệm một chạm.

Dùng `StorageService` hiện có, một khóa mới hậu tố `_v1`; không thêm service/package, không đổi chữ ký API công khai. Không thêm lưu/khôi phục chế độ con `_readModeIndex`, `_listenModeIndex`, `_understandMode`; giữ nguyên hành vi preference chế độ con đã có. Ghi preference bất đồng bộ không chặn frame đầu; kiểm soát thứ tự ghi để chọn nhanh nhiều tab không lưu giá trị cũ sau cùng, và xử lý lỗi/lifecycle an toàn. Xác định rõ khi điều hướng tường minh thay tab thì lưu như thế nào và test nhất quán; không để thao tác khởi tạo hay khôi phục ghi đè lựa chọn hợp lệ bằng Home mặc định.

## Ý định tường minh thắng khôi phục

Share-intent/mở PDF, tệp văn bản, điều hướng shell, widget, deep link nếu thực sự được route vào shell, và thao tác người dùng sau khi dựng phải thắng tab lưu. Kiểm toàn bộ đường đổi `_currentTab`, không chỉ `_setPrimaryTab`; trên base khi cấp thư có `_openIncomingPdf`, `_openIncomingTextDocument`, `ShellNavigationRequest`, `WidgetActionRouter` cùng các đường đặt tab trực tiếp. Các luồng nhập bất đồng bộ có thể mới nhận yêu cầu nhưng chưa hoàn tất `await`; không để restore chạy muộn ghi đè và không để restore mặc định can thiệp điều hướng đã xảy ra. Kiểm hành vi thật theo cơ chế router hiện hữu, không tự khẳng định một loại deep link hiện được hỗ trợ nếu chưa kiểm chứng. Không đổi hành vi nhập tệp hay route ngoài yêu cầu.

## Nghiệm thu — chưa ✅ khi còn thiếu

- Test widget/integration có số liệu và assertion quan sát được: (a) thiếu dữ liệu ⇒ Home; (b) chọn/lưu `read`, dựng lại shell ⇒ Đọc; (c) lưu `listen`, cold start nhận share PDF ⇒ Đọc dù dữ liệu lưu là Listen, kiểm có đúng file/route; không chỉ gọi helper mô phỏng. Kiểm cả thứ tự bất đồng bộ đảo chiều (restore hoàn tất trước/sau intent và intent đến trong lúc await), thao tác người dùng thắng restore, giá trị lỗi/không hỗ trợ, thay tab nhanh, dispose, các điểm điều hướng thực có trong app. Dùng fake/router hiện có phù hợp, không bịa API mới chỉ để test.
- Chạy test liên quan và `analyze-and-locale-test`/Oracle đúng head; báo SHA, lệnh, exit code, số ca và run CI, nêu rõ test mới có thực sự chạy trong CI không. Xem bài học #223: sửa file lớn không được làm mất import; không sửa bằng script thiếu kiểm diff và analyze toàn app.
- QA thật: tắt hẳn app ở từng tab rồi mở lại; chia sẻ PDF từ app khác, kiểm mở đúng file/tab và không nhảy về tab cũ. Chưa có thiết bị thì ghi **chưa kiểm**, không ghi khống; không chuyển ✅ trước khi nghiệm thu đủ.

## Nhận việc

Trước khi code kiểm thư, card, PR mở và lịch sử chống trùng. Chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-22-SHELL-LANDING-001.md`, rồi `python3 tool/hop_thu.py --nhan SHELL-LANDING-001 --nhanh` với nhánh session thực; thêm dòng AGENT-SYNC của mình, commit/push dấu nhận và mở PR sớm. Không sửa tay README/KANBAN/hộp thư hoặc dòng AGENT-SYNC người khác; không force-push. Báo HUB SHA, test, exit code, CI đúng SHA và việc chưa kiểm; không tự build nhánh lẻ cho QA beta.

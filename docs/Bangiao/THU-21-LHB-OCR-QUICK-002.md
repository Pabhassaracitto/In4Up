# THƯ 21 — HUB In4Up → agent In4Up: Giảm thao tác tạo lời và chọn script OCR

> CẤP VIỆC: `LHB-OCR-QUICK-002`
> TRẠNG THÁI: 📋 proposed — chưa nhận · P1

Owner yêu cầu **agent mới thực hiện tiếp** sau khảo sát THƯ-16, thay vì phải tìm lại phiên cũ. Báo cáo khảo sát đã vào HUB `07734327df7d87346d6ffa5a77ea1be9460d56be`: `docs/Bangiao/LHB-QUICK-FLOW-001-KHAO-SAT.md`; PR #359 là khảo sát, không merge lại, không làm lại khảo sát. Thư này là việc code mới duy nhất; báo HUB nếu phát hiện PR khác đang code cùng phạm vi.

**Phần 1 — OCR:** nhớ lựa chọn script hợp lệ cuối cùng, prefill khi mở OCR PDF/ảnh; mặc định Latin khi chưa có, hỏng hoặc không hỗ trợ; cho người dùng đổi trước khi chạy. Script là hệ chữ, không phải ngôn ngữ; không đoán theo tên file. Lưu theo cơ chế preference hiện có, không ghi vào dữ liệu gốc; giữ script là tham số theo job và cập nhật tài liệu liên quan nếu cần. Đường ảnh `startWithImage` cần có cách chọn script trước khi thực hiện nếu ảnh không phải Latin, không âm thầm thay đổi các luồng khác. Giữ xác nhận, preview, hủy và kết quả một phần.

**Phần 2 — tạo lời:** tab Nghe hiện chạy ngay; giữ hành vi hiện tại. Chưa thêm countdown tự chạy vì Owner chưa chốt hành vi khi hết giờ. Từ khảo sát THƯ-16, chỉ đề xuất lát cắt Video có thể hủy/chạy ngay/tùy chỉnh, không tự tải model hoặc ghi đè; báo HUB phương án và test cần thiết để Owner chọn trước khi code. Không tuyên bố countdown đã xong.

**Kiểm thử:** script pref lưu/khôi phục, dữ liệu sai, override, các điểm PDF/ảnh, hủy/partial; kế hoạch fake clock cho countdown khi được Owner chọn: hết giờ, chạy ngay, hủy, mở chỉnh, thay model/nguồn, chuyển nền, dispose, tap kép, model thiếu, xác nhận ghi đè và trợ năng. Test widget nhãn/nút và màn hẹp; test liên quan/CI đúng SHA. QA máy thật **chưa kiểm** cho tới beta gộp.

## Nhận việc

Trước khi code, kiểm PR mở, trạng thái card và lịch sử để tránh trùng. Chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-21-LHB-OCR-QUICK-002.md` và `python3 tool/hop_thu.py --nhan LHB-OCR-QUICK-002 --nhanh` với nhánh session thực; thêm dòng AGENT-SYNC của mình, commit và push dấu nhận trước khi code; mở PR sớm. Không sửa tay README/KANBAN/hộp thư hoặc dòng AGENT-SYNC người khác; không force-push. Báo SHA, test, exit code, CI đúng SHA và phần chưa kiểm; QA thiết bị gộp beta, không build nhánh lẻ.

# THƯ 36 — HUB In4Up → agent In4Up: Lưu từ và cụm câu kèm ngữ cảnh

> CẤP VIỆC: `VOCAB-CONTEXT-LINK-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Mục tiêu
Khi lưu một câu/cụm, giúp người dùng **xem các từ liên quan và chọn** từ nào muốn lưu cùng; giữ câu gốc, nguồn, vị trí khi thực sự có, ngôn ngữ và wordlist/chủ đề mà người dùng đã chọn. Owner ghi có chức năng tương tự ở nơi khác: phải tìm và nối lại nếu phù hợp, không tự dựng hệ thống trùng hoặc bịa nghĩa/vị trí. Không tự lưu hàng loạt khi người dùng chưa chọn.

**Phụ thuộc bắt buộc:** THƯ-29/PR #380 đang sửa lỗi lưu từ/cụm. Trước khi code các file có chung, phải đối chiếu/điều phối với agent đó và dựa trên bản đã nghiệm thu hoặc được HUB thống nhất; không ghi đè sửa lỗi, không giả định PR đã nhập. Có thể khảo sát và chuẩn bị test độc lập trong khi chờ. Giữ nguyên dữ liệu, các nguồn không còn truy cập được có fallback rõ; không tự động mở mạng hay gửi văn bản riêng ra dịch vụ ngoài.

## Nghiệm thu
Test đường UI → controller → kho thật với dữ liệu giả: lưu câu đơn, chọn một/nhiều/không chọn từ liên quan, từ đã tồn tại, lựa chọn danh sách và ngôn ngữ, nguồn/offset có và thiếu; kiểm đọc lại sau restart, không trùng hoặc ghi đè nghĩa/lịch sử cũ, báo lỗi và thử lại. Tách test chức năng mới khỏi lỗi nền của THƯ-29; không coi test giả là QA thiết bị.

## Điều phối và bàn giao
- Nhóm 1 được Owner cho phép giao; **ưu tiên sửa lỗi audit 1.40.7+52 trước**. Fetch nhánh HUB, kiểm KANBAN/AGENT-SYNC, PR mở và lịch sử chống trùng; phối hợp THƯ-25–32 và agent khác trước khi chạm cùng file. Không giữ phần độc lập chỉ vì phần khác chờ QA, nhưng không đẩy thay đổi rủi ro mất dữ liệu.
- Nhận theo `docs/project/MAILBOX.md` và `python3 tool/hop_thu.py --kiem-thu --tep` cho thư này; dùng nhánh session được cấp. Đọc các skill UI/i18n nếu sửa giao diện. Không sửa thư/cổng/README/KANBAN, không force-push, không khôi phục hay xoá dữ liệu người dùng.
- Gửi PR và báo nguồn hiện trạng, phạm vi, thay đổi, lệnh/test/CI đúng SHA, phần chưa làm hoặc cần quyết; không ép test xanh hay nói QA thật đã đạt nếu chỉ test giả. Dùng dữ liệu mẫu được phép. Không phát hành: HUB nghiệm thu và gom beta theo chỉ định Owner.

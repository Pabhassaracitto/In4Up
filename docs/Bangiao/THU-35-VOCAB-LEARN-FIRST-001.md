# THƯ 35 — HUB In4Up → agent In4Up: Học thẻ trước khi kiểm tra

> CẤP VIỆC: `VOCAB-LEARN-FIRST-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Mục tiêu
Người dùng nói thẻ hiện thiên về kiểm tra; bổ sung hoặc nối **bước học trước khi kiểm tra**: xem từ, nghĩa, ví dụ/nguồn và nghe nếu dữ liệu/engine khả dụng, rồi người dùng chủ động chuyển sang tự nhớ/kiểm tra. Khảo sát wordlist, ôn tập và học thuộc lòng đã có; tái sử dụng dữ liệu/điều khiển sẵn thay vì tạo hệ thống SRS thứ hai hay lưu bản sao không đồng bộ.

Bước học không được tự tính đúng/sai, tạo lịch ôn hoặc ghi tiến độ giả chỉ vì mở thẻ/nghe; chỉ luồng đánh giá hiện có mới cập nhật theo hợp đồng hiện hành. Có fallback khi thiếu nghĩa, ví dụ hoặc audio; không tự gửi dữ liệu ra mạng hay tự chọn engine ngoài lựa chọn của người dùng. Làm gọn, có thể thoát/bỏ qua, tuân thủ accessibility, i18n và không phá các chế độ đang hoạt động.

THƯ-30/PR #382 đang sửa ôn tập: kiểm trạng thái mới nhất, phối hợp và không đồng thời sửa cùng controller/UI. Nếu chặn phần tích hợp, vẫn có thể chuẩn bị phần độc lập và test; báo rõ phần chờ hợp.

## Nghiệm thu
Widget và hành vi production: mở thẻ, nghe giả lập, thiếu dữ liệu, chuyển sang kiểm tra, quay lại/hủy, đánh giá thật; so sánh trạng thái/điểm SRS trước và sau, không tạo lượt ôn khi chỉ học; dữ liệu cũ và các chế độ hiện có không hồi quy. Báo rõ QA nghe/máy thật chưa làm.

## Điều phối và bàn giao
- Nhóm 1 được Owner cho phép giao; **ưu tiên sửa lỗi audit 1.40.7+52 trước**. Fetch nhánh HUB, kiểm KANBAN/AGENT-SYNC, PR mở và lịch sử chống trùng; phối hợp THƯ-25–32 và agent khác trước khi chạm cùng file. Không giữ phần độc lập chỉ vì phần khác chờ QA, nhưng không đẩy thay đổi rủi ro mất dữ liệu.
- Nhận theo `docs/project/MAILBOX.md` và `python3 tool/hop_thu.py --kiem-thu --tep` cho thư này; dùng nhánh session được cấp. Đọc các skill UI/i18n nếu sửa giao diện. Không sửa thư/cổng/README/KANBAN, không force-push, không khôi phục hay xoá dữ liệu người dùng.
- Gửi PR và báo nguồn hiện trạng, phạm vi, thay đổi, lệnh/test/CI đúng SHA, phần chưa làm hoặc cần quyết; không ép test xanh hay nói QA thật đã đạt nếu chỉ test giả. Dùng dữ liệu mẫu được phép. Không phát hành: HUB nghiệm thu và gom beta theo chỉ định Owner.

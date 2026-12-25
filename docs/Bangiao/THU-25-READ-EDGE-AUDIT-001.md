# THƯ 25 — HUB In4Up → agent In4Up: Đọc: nội dung chìm dưới thanh điều hướng

> CẤP VIỆC: `READ-EDGE-AUDIT-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Báo cáo và phạm vi
Owner thấy trên 1.40.7+52: “Tràn viền khi mở kiểu đọc, bị chìm đọc tiếng Việt dưới thanh điều hướng”. Đây là quan sát, chưa xác định chính xác màn/thiết bị/nguyên nhân. Có ghi âm đính kèm nhưng bản JSON chỉ chứa đường dẫn riêng trong điện thoại; HUB chưa nghe được. Tận dụng các dữ kiện hiện có, đừng chờ tệp mới để bắt đầu; nếu cần chi tiết thì hỏi đúng vị trí màn hoặc bản ghi âm.

Rà luồng kiểu đọc liên quan và đối chiếu THƯ-19 SAFE-EDGE (#363 đã nhập, QA chờ) trước khi sửa; đây là audit mới sau khi đã có SAFE-EDGE, không tự khẳng định trùng hay sửa lại toàn app. Sửa vùng bị che mà vẫn giữ edge-to-edge, gesture/ba nút, cuộn, bàn phím, xoay và full-screen có chủ ý.

## Nghiệm thu riêng
Test widget/layout dùng system insets khác nhau và text scaling, kiểm bằng vị trí thật (nút/chữ cuối không nằm dưới navigation bar), giữ thao tác cuộn/nhấn; phân biệt mock với đo màn Android thật. Báo vị trí tệp, kịch bản tái hiện và SHA/CI; máy thật chưa thử ghi chờ QA.

## Quy tắc chung và bàn giao
- Nguồn: Owner xác nhận đây là audit **1.40.7+52** từ bản sao lưu Mindwtr. Đây là báo cáo cần xác minh, không phải chứng nhận đã tái hiện hoặc đã sửa. Không sao chép toàn bộ backup/ảnh riêng tư lên GitHub.
- Trước khi nhận: fetch nhánh HUB, kiểm thẻ/AGENT-SYNC, PR mở và lịch sử chống trùng; nếu có người giữ cùng lane thì phối hợp, không mở nhánh trùng. Nhận theo quy trình `docs/project/MAILBOX.md`; dùng nhánh session được cấp, không force-push nhánh HUB.
- Được phép sửa lỗi trong phạm vi sau khi rà; ưu tiên những phần làm được, tách bàn giao từng phần. Không tự mở rộng sang tính năng/ý tưởng khác, không dàn trải hoặc xóa dữ liệu/cài đặt người dùng. Nếu chưa tái hiện, báo rõ còn mở thay vì đoán và khẳng định đã sửa.
- Nộp PR + mô tả triệu chứng, nguyên nhân có bằng chứng, thay đổi, test fail-trước/pass-sau khi khả thi; báo lệnh, kết quả, SHA và CI đúng head, nêu test tự động khác QA thật. Nếu không có Flutter/máy, dùng CI và ghi rõ chưa kiểm. Không phát hành beta; HUB gom các bản an toàn và xin/nhận chỉ định phát hành riêng.
- Không đổi README, cổng, KANBAN hay thư của người khác; không ép xanh test, không reset/stash worktree bẩn. Chỉ dùng dữ liệu kiểm thử vô hại.

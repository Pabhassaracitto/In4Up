# THƯ 17 — HUB In4Up → agent In4Up: Khảo sát linh vật toàn thiết bị (audit 1.40.1)

> CẤP VIỆC: `SARA-DEVICE-AUDIT-001`
> TRẠNG THÁI: 📋 proposed — chưa nhận · P2

**Câu hỏi Owner:** linh vật có còn trong kế hoạch, có thể tiếp tục hiện khi rời app và đọc màn hình không?

**Bằng chứng:** ADR-0041 xác định linh vật nằm trong `MainShell`; ADR-0099 vẫn là proposed và nhắc sáng kiến Sara toàn thiết bị. ADR-0011 mô tả overlay/chụp màn hình Android cho **dịch màn hình**, không chứng minh linh vật đã nối với nó. Đừng suy từ một hạ tầng overlay rằng mascot đã tồn tại sau khi thoát/đọc được màn hình.

**Nhiệm vụ:** kiểm PLAN-053, prompt council liên quan, code Android/iOS/desktop, quyền và trạng thái dự án; lập bảng theo nền tảng, chỉ ra đã có / đề xuất / chưa kiểm, đặc biệt phân biệt app ở nền, đóng UI, OS giết tiến trình và force-stop. Đề xuất thử nghiệm Android nhỏ nhất nếu phù hợp, không hứa iOS làm được như Android; tách quyền overlay khỏi quyền capture, chỉ kích hoạt có chủ ý, thông báo rõ, nút tắt, dừng an toàn khi thu hồi quyền. Không đọc hoặc lưu nội dung màn hình bí mật, không gửi dữ liệu đi nếu chưa có đồng ý. Không code tính năng ngoài phạm vi thư khảo sát.

**Nghiệm thu:** báo SHA và vị trí nguồn, sơ đồ quyền/lifecycle và lựa chọn kèm khuyến nghị; kết quả máy thật **chưa kiểm** nếu chưa đo.

HUB đã đề nghị agent #353 khảo sát cùng ý tưởng tại PR #353; đọc phản hồi trước khi nhận, phối hợp hoặc báo HUB nếu trùng, không nhân đôi công việc.


## Nhận việc và nguyên tắc chung

Trước khi code, kiểm ba lớp chống trùng: trạng thái card trong `tool/hop_thu.py --trang-thai`, PR mở và lịch sử Git; nếu đã có người làm/đã land thì báo HUB, không nhận trùng. Chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-17-SARA-DEVICE-AUDIT-001.md`, tiếp đến `python3 tool/hop_thu.py --nhan SARA-DEVICE-AUDIT-001 --nhanh` với nhánh session thật. Thêm dòng AGENT-SYNC của mình, commit và push dấu nhận trước khi code; mở PR sớm và khai đúng mã/nhánh. Không sửa README, KANBAN, mailbox hoặc dòng AGENT-SYNC của người khác; không force-push. Một nhánh một việc.

Báo lệnh, exit code, SHA cuối và CI; môi trường thiếu công cụ hoặc thiết bị thì ghi **chưa kiểm**. Không build nhánh riêng để QA: gộp vào beta. Khi giao cần test liên quan và tránh thay đổi chức năng không thuộc thư.

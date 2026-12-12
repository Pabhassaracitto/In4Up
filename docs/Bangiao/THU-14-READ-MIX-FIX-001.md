# THƯ 14 — HUB In4Up → agent In4Up: Khôi phục hiển thị trộn ngôn ngữ (audit 1.40.1)

> CẤP VIỆC: `READ-MIX-FIX-001`
> TRẠNG THÁI: 📋 proposed — chưa nhận · P0

**Hiện tượng Owner báo:** bấm chức năng tráo/trộn chỉ ẩn bản dịch, còn nguyên bản gốc; không thấy hiệu quả 20/80 hoặc 50/50. Cần xác nhận chính xác nút và trạng thái được dùng, không đồng nhất thao tác ẩn dịch với chức năng trộn khi chưa kiểm.

**Bằng chứng nền `ab0cf1f`:** `docs/adr/0087-translation-8020-mixed-display-mode.md` và card `I4U-20-80-001` mô tả trộn 80/20; `lib/features/translation/mixed_language_8020.dart`, `translation_toolbar.dart`, `text_line_widget.dart` đã có đường code. Hàm thuần có tham số ratio mặc định 0,2, nhưng điều đó không chứng minh UI 50/50 đã có hoặc chạy đúng.

**Nhiệm vụ:** đối chiếu card/PR đang giữ việc trước khi nhận; tái hiện với cặp gốc–dịch cụ thể có dữ liệu, theo dõi từ nút → mode → provider → render trên reader thường/focus, và kiểm trạng thái ẩn dịch/đảo chiều. Sửa lỗi thật để lựa chọn trộn cho ra từ chèn nhìn thấy và đảo chiều đúng, chạm vẫn xem được gốc + dịch, không phá chọn chữ/TTS/lưu mode. Với 50/50: đề xuất rõ cách đặt tỷ lệ, ý nghĩa mẫu số và UI, sau đó xin quyết định nếu vượt thiết kế ADR hiện có; không tự công bố có 50/50 chỉ vì hàm hỗ trợ tham số. Không ép chèn khi thiếu bản dịch/từ khóa; chỉ báo trạng thái rõ ràng, không giả dữ liệu.

**Nghiệm thu:** test từ UI tới widget hiển thị dùng câu khác ngôn ngữ có từ khóa; kiểm 20/80 hai chiều, thay cặp câu, không có dịch, câu ngắn, không có keyword, bật/tắt ẩn dịch, chạm để xem lại và trường hợp ký tự Unicode. Nếu 50/50 được duyệt, test tỷ lệ thực tế và giới hạn keyword/câu ngắn, không hứa luôn đạt tỷ lệ chính xác. CI đúng head; kiểm trên thiết bị thật **chưa kiểm**.

## Nhận việc và nguyên tắc chung

Trước khi code, kiểm ba lớp chống trùng: trạng thái card trong `tool/hop_thu.py --trang-thai`, PR mở và lịch sử Git; nếu đã có người làm/đã land thì báo HUB, không nhận trùng. Chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-14-READ-MIX-FIX-001.md`, tiếp đến `python3 tool/hop_thu.py --nhan READ-MIX-FIX-001 --nhanh` với nhánh session thật. Thêm dòng AGENT-SYNC của mình, commit và push dấu nhận trước khi code; mở PR sớm và khai đúng mã/nhánh. Không sửa README, KANBAN, mailbox hoặc dòng AGENT-SYNC của người khác; không force-push. Một nhánh một việc.

Báo lệnh, exit code, SHA cuối và CI; môi trường thiếu công cụ hoặc thiết bị thì ghi **chưa kiểm**. Không build nhánh riêng để QA: gộp vào beta. Khi giao cần test liên quan và tránh thay đổi chức năng không thuộc thư.

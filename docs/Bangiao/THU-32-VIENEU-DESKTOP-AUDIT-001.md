# THƯ 32 — HUB In4Up → agent In4Up: VieNeu Windows/Linux báo thiếu engine

> CẤP VIỆC: `VIENEU-DESKTOP-AUDIT-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Báo cáo và phạm vi
Owner ghi trong audit 1.40.7+52: Windows và Linux báo chưa kèm engine VieNeu-TTS (`libvieneu_tts`). Cần xác định bản Windows/Linux nào và cấu hình phần cứng đã thử: 1.40.7 vừa phát hành chỉ có APK Android, không suy diễn đã có build Windows/Linux 1.40.7. Không khẳng định thư viện bị thiếu chỉ từ dòng thông báo.

Kiểm mã đóng gói, tên/kiến trúc thư viện, đường tìm/loader, phụ thuộc runtime và lỗi thực; so với tài liệu và artifact desktop có thể kiểm. Khắc phục phần chứng minh được mà không ảnh hưởng Android hoặc các engine khác, không tải thư viện nhị phân không rõ nguồn, không bỏ kiểm license hoặc tự thay toolchain/asset; nếu engine chưa được hỗ trợ hay không có artifact thì báo rõ chặn và giải pháp cụ thể thay vì giả lập thành công.

## Nghiệm thu
Test loader và thông báo phân biệt thiếu file/phụ thuộc/sai kiến trúc/lỗi khởi tạo, fallback không crash; build/kiểm tra artifact Windows và Linux đúng SHA khi có CI, xác minh thư viện và phụ thuộc được đóng gói, không chỉ grep chuỗi. Có thể chưa có máy thật: báo chưa kiểm chạy hay nghe trên từng OS. Điều phối với lane PDF/TTS của THƯ-26, không sửa cùng phần cùng lúc.

## Quy tắc chung
Fetch nhánh HUB, kiểm thẻ/AGENT-SYNC, PR mở và lịch sử chống trùng; nhận theo `docs/project/MAILBOX.md`, dùng nhánh session được cấp. Không sao chép backup Mindwtr, dữ liệu hoặc file cá nhân. Sửa lỗi trong phạm vi, nộp PR + kịch bản, bằng chứng, SHA và CI; phân biệt kiểm giả/CI với QA thiết bị. Không sửa cổng/README/KANBAN, không force-push, không tạo release. Báo rõ lỗi và phần còn mở nếu không tái hiện được.

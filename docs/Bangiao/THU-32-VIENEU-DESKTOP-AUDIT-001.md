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

## HUB đối chiếu bổ sung — không khẳng định lỗi hiện hành

- Owner không chắc báo cáo này mới hay cũ. Beta `1.40.7-beta` chỉ phát hành Android, không có bản desktop 1.40.7. Bản Windows gần nhất được liệt kê trong release là `1.40.0-Beta`; Linux gần nhất là `1.40.2-Beta`. Chưa biết Owner dùng bản nào.
- Pipeline Windows tại tag `1.40.0-Beta`, run `48730449497`, job Windows đã qua bước build và verify DLL VieNeu; đây là bằng chứng trên thư mục build, không phải đã chạy thành công trên máy Owner. Vì vậy không mặc định lỗi thiếu DLL Windows vẫn còn, cần đúng bản cài và tái hiện.
- Mã tại tag Linux `1.40.2-Beta` và nhánh hiện tại ghi Linux chưa đóng gói engine; workflow Linux không có bước build VieNeu riêng. Vì vậy cần phân biệt bổ sung hỗ trợ Linux (tính năng mới) với lỗi hồi quy. Chỉ khảo sát, báo phương án cho HUB/Owner quyết; **chưa tự triển khai hỗ trợ Linux mới** trong đợt ưu tiên sửa lỗi này.
- Kiểm trực tiếp nội dung gói đã phát hành: run `51417915885` **pass**; Windows `1.40.0-Beta.zip` có `vieneu_tts.dll`, `audiocpp.dll`, `sea_g2p_rs.dll`, còn Linux `1.40.2-Beta.tar.gz` không có tên thư viện VieNeu tương ứng. Đây là kiểm tên file trong archive, không chứng minh engine nạp/đọc thành công trên máy thật.

# THƯ 15 — HUB In4Up → agent In4Up: Around Me chọn vật và tách nền (audit 1.40.1)

> CẤP VIỆC: `VOCAB-CUTOUT-001`
> TRẠNG THÁI: 📋 proposed — chưa nhận · P1

**Nhu cầu Owner:** thêm tách nền như khi thêm ảnh từ vựng; ưu tiên nền trắng thuần để làm nổi vật. Khi ảnh nhiều vật, cho chọn/crop vùng vật chính trước khi xử lý.

**Bằng chứng:** `lib/features/vocab_image/vocab_image_picker_sheet.dart` dùng `background_removal` và có fallback giữ ảnh gốc. `around_me_screen.dart` có luồng ảnh và recognition; ADR-0097 trước đây chủ ý giữ bối cảnh và hoãn crop/tách nền, nên phải đối chiếu code hiện tại và thiết kế thay đổi, không khẳng định chỉ ADR là trạng thái mới nhất.

**Nhiệm vụ:** kiểm luồng thật, tái dùng service tách nền sẵn có nếu hỗ trợ thay vì hứa nhận diện chủ thể mọi máy. Đề xuất crop thủ công trước tách, preview trước/sau với nền trắng `#FFFFFF`, cho giữ ảnh gốc, hoàn tác và tự chọn; phân biệt ảnh alpha gốc với ảnh ghép nền trắng và quyết định cách lưu rõ ràng. Không tự ghi đè nguồn gallery, không xóa ngữ cảnh hay ảnh cũ của từ; không tự gửi ảnh qua mạng, giữ xác nhận hiện có. Nếu segmentation không khả dụng/thất bại, giữ ảnh gốc, thông báo và cho thử lại. Không tuyên bố crop đảm bảo model chọn đúng vật chính; giới hạn bộ nhớ/kích thước ảnh, xoay ảnh, metadata, hủy và xử lý kết quả trả muộn.

**Nghiệm thu:** test cancel crop/removal, ảnh nhiều vật, crop theo chiều/EXIF, preview trắng và alpha, giữ gốc, fallback plugin/model vắng, lưu trùng/tắt màn hình, kích thước ảnh, không gửi ảnh ngầm; widget test thao tác, accessibility và localizations. Xác nhận ảnh thực tế/viền tóc/vật nhỏ trên máy thật **chưa kiểm**.

## Nhận việc và nguyên tắc chung

Trước khi code, kiểm ba lớp chống trùng: trạng thái card trong `tool/hop_thu.py --trang-thai`, PR mở và lịch sử Git; nếu đã có người làm/đã land thì báo HUB, không nhận trùng. Chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-15-VOCAB-CUTOUT-001.md`, tiếp đến `python3 tool/hop_thu.py --nhan VOCAB-CUTOUT-001 --nhanh` với nhánh session thật. Thêm dòng AGENT-SYNC của mình, commit và push dấu nhận trước khi code; mở PR sớm và khai đúng mã/nhánh. Không sửa README, KANBAN, mailbox hoặc dòng AGENT-SYNC của người khác; không force-push. Một nhánh một việc.

Báo lệnh, exit code, SHA cuối và CI; môi trường thiếu công cụ hoặc thiết bị thì ghi **chưa kiểm**. Không build nhánh riêng để QA: gộp vào beta. Khi giao cần test liên quan và tránh thay đổi chức năng không thuộc thư.

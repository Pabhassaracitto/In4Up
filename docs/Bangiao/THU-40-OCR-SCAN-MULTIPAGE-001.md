# THƯ 40 — HUB In4Up → agent In4Up: Quét OCR hơn 10 trang an toàn

> CẤP VIỆC: `OCR-SCAN-MULTIPAGE-001`
> TRẠNG THÁI: 🔨 đã nhập PR #393 tại `71bbeb7` — chờ QA Android thật trước release

## Nguồn và hiện trạng
Owner xác nhận đây là điểm quan trọng trước release chính thức từ HUB. Trong backup Mindwtr Dropbox có mục **“ORC cho quét 10+ tài liệu -> đồng bộ + xuất pdf”**, trạng thái `next`, Owner đã làm rõ “đồng bộ”: sau khi quét, đưa tài liệu vào tab Đọc xem dạng trang gốc hoặc text OCR, và có thể xuất PDF; không phải yêu cầu cloud. Không tự khẳng định PDF phải là searchable hay gửi dữ liệu lên mạng.

Kiểm tra HUB `9210e684`: `lib/features/ocr/ocr_service.dart` `scanDocumentPages(pageLimit = 10)` và `ocr_flow.dart` gọi mặc định. `OcrStudyDocument.maxPages = 1000` là giới hạn dữ liệu khác, không chứng minh camera quét quá 10. Cơ sở OCR nhiều trang MLKIT-STUDY-001/#274 đã có; THƯ-21/#365 là lựa chọn script, không giao tăng giới hạn. Kiểm PR, lịch sử và card mới nhất trước khi nhận để không làm lại hoặc đè phần đã có. Chưa QA thiết bị.

## Việc cần làm
- Làm cho **luồng quét tài liệu bằng camera Android có thể thu nhận hơn 10 trang vào cùng một tài liệu OCR**, không mất trang, giữ thứ tự, chỉnh sửa và mở lại. Chọn giải pháp có giới hạn hợp lý và công bố rõ cho người dùng; khảo sát giới hạn plugin/thiết bị, không hứa vô hạn hay chỉ tăng một hằng số mà bỏ qua tài nguyên. Nếu cần nhiều lượt quét, phải có thao tác tiếp tục/thêm trang rõ ràng và ghép an toàn; nếu một lượt làm được thì ưu tiên trải nghiệm đơn giản. Không phá việc quét tối đa 10 trang hiện nay.
- Xử lý tập ảnh theo khả năng máy: không giữ toàn bộ ảnh gốc trong RAM, có tiến độ, chống chạy kép, hủy/lỗi/gián đoạn không xóa kết quả đã xác nhận hoặc tài liệu gốc. Quản lý file tạm, quyền truy cập và lỗi thiếu dung lượng có thông báo; không tự âm thầm bỏ trang, không để ghi dữ liệu dở thành tài liệu hoàn chỉnh. Duy trì chọn script, OCR, preview, sửa, lưu nguồn bền và reopen; không làm hỏng thay thế/chuyển job.
- Kết nối kết quả quét đã xác nhận vào tab Đọc, cho người dùng mở lại dạng trang gốc và dạng text OCR theo dữ liệu thực có, bảo toàn ảnh nguồn bền, thứ tự và vị trí; thiếu ảnh/text thì báo rõ, không bịa. Đây là nghĩa Owner vừa làm rõ của “đồng bộ”. THƯ-41 phụ trách bộ xuất PDF; thống nhất hợp đồng nguồn/trang với agent đó, không làm hai bộ xuất hay sửa đè nhau. Không gửi tệp cá nhân lên mạng, không gọi PDF ảnh là searchable PDF.
- Không tự đổi version, phát hành hay tạo beta; HUB quyết định release sau nghiệm thu, CI và QA thiết bị. Phối hợp THƯ-21/#365 và các thay đổi OCR đã nhập, không sửa lane người khác ngoài phạm vi.

## Nghiệm thu
- Test fail-trước/pass-sau qua đường production acquisition → OCR → preview/lưu/reopen: ít nhất **11 trang**, kiểm thứ tự, số lượng và nội dung từng trang, mở lại đúng trang ở chế độ ảnh nguồn lẫn text OCR; thêm ca 20+ trang trong điều kiện thử phù hợp và ngưỡng giới hạn công bố; kiểm cả trường hợp một hoặc nhiều lượt tùy giải pháp.
- Test scanner trả ít/hủy/lỗi giữa các lượt, OCR lỗi từng trang, người dùng hủy, dispose/background, nhấn kép, thiếu dung lượng/ảnh tạm mất, reopen sau đóng app, tài liệu trước đó và script đã chọn không bị ghi đè. Test sync/xuất PDF theo đúng hành vi thực có, xác nhận số trang/thứ tự và tính chất chữ/ảnh; chưa hỗ trợ thì chỉ rõ thay vì fake.
- Ghi giới hạn, kích thước và phép đo tài nguyên (RAM/đĩa/thời gian) trên thiết bị Android thật; kiểm scanner Google Play Services, 11+ trang, lưu/mở lại, xuất nếu có. Test giả và CI không thay QA máy thật; nếu thiếu thiết bị ghi **chưa kiểm**. Chạy test liên quan + CI trên đúng SHA cây hợp, liệt kê lệnh và kết quả.

## Nhận việc và bàn giao
Kiểm `tool/hop_thu.py --trang-thai`, PR mở và lịch sử; kiểm thư bằng `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-40-OCR-SCAN-MULTIPAGE-001.md`. Nhận theo `docs/project/MAILBOX.md`, khai AGENT-SYNC trên nhánh session thật, mở PR sớm. Không sửa README/KANBAN/mailbox hay dòng người khác; không force-push. Báo SHA, test/CI, giới hạn chuyển Đọc, hợp đồng nguồn cho THƯ-41 và QA chưa kiểm.

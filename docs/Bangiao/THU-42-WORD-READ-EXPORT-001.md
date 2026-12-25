# THƯ 42 — HUB In4Up → agent In4Up: Đọc Word gần nguyên bản và xuất Word

> CẤP VIỆC: `WORD-READ-EXPORT-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Mục tiêu
Owner muốn đọc Word `.docx` và `.doc` gần bố cục nguyên bản trong In4Up và xuất Word cho nội dung học. Đây là việc sau đợt sửa lỗi; không giữ việc quét THƯ-40 chờ khảo sát Word. Hiện `TextSourceLoader.docxToPlainText` rút chữ, không phải trình render Word nguyên bản; `.doc` cũ chưa được hỗ trợ. Đừng gọi đọc chữ thuần là giữ bố cục.

## Công việc
- Rà luồng nhập/Đọc hiện hữu, THƯ-37/#387 (EPUB) và PR mở trước khi code. Làm **proof of concept có thể đo** so sánh giải pháp hiển thị `.docx` trên Android, ưu tiên offline, chất lượng và dung lượng hợp lý. Đánh giá font, phân trang, hình, bảng, cột, header/footer, định dạng và tài liệu phức tạp; độ trung thành không cam kết 100%. Đo APK tải/cài, ABI, RAM, tốc độ, giấy phép và khả năng duy trì; tách đọc/hiển thị khỏi chỉnh sửa và xuất Word. Không tự thêm engine lớn, phụ thuộc thương mại hoặc chuyển tài liệu lên máy chủ nếu chưa được HUB/Owner duyệt.
- Nếu có giải pháp nhỏ, license phù hợp, an toàn và khả thi: triển khai bước đầu để mở `.docx` do người dùng chọn **ngay trong In4Up**, giữ bố cục gần nguyên bản trong phạm vi đã kiểm; có chế độ văn bản hiện hữu cho tra từ/đọc to và chuyển đổi rõ ràng. Không âm thầm thay thế nội dung gốc, giữ vị trí mở lại, báo giới hạn; cho phép mở bằng ứng dụng ngoài nếu người dùng chủ động chọn và nền tảng hỗ trợ. Nếu chưa tìm được giải pháp phù hợp, bàn giao kết quả/đề xuất đo được để HUB quyết, không báo đã xong tính năng.
- Khảo sát `.doc` cũ riêng: nếu chưa hỗ trợ an toàn, báo rõ và gợi ý lưu thành `.docx` hoặc mở ngoài; không đổi đuôi và giả vờ chuyển định dạng, không hứa tương đương `.docx`.
- Xuất `.docx` cho nội dung học (bao gồm văn bản OCR và cặp gốc–dịch đã có), giữ Unicode, cấu trúc đoạn và cặp theo đúng dữ liệu; cân nhắc bố cục trên–dưới/hai cột khi khả thi. Không tự tạo bản dịch hay giả vờ giữ nguyên hoàn toàn bố cục Word gốc khi xuất từ text/OCR. Cấu trúc dữ liệu cho CEFR/từ loại tương lai chỉ khi có dữ liệu xác thực; phối hợp THƯ-41 để tái dùng hợp đồng, không sao chép engine hoặc chặn lẫn nhau. Việc xuất do người dùng chủ động lưu/chia sẻ, không ghi đè nguồn, có xử lý hủy/lỗi, không gửi mạng.

## Nghiệm thu
Fixture tự tạo/có quyền: `.docx` văn bản tiếng Việt, bảng, ảnh, header/footer, font thiếu, tài liệu phức tạp; đối chiếu Word tham chiếu bằng ảnh/trang và liệt kê điểm sai; file hỏng, đặt mật khẩu, lớn, không quyền, `.doc` cũ. Kiểm tab Đọc, mở lại/vị trí, chọn text/tra từ/TTS ở chế độ text, không phá PDF/EPUB/intent. Export mở bằng ứng dụng Word/LibreOffice độc lập: chữ Unicode, cấu trúc/cặp, không mất đoạn, số liệu đúng; hủy/thiếu đĩa không ghi đè. Ghi phép đo kích thước, hiệu năng và license, CI đúng SHA; QA thiết bị thực ghi riêng, chưa kiểm nếu không có.

## Điều phối
Chống trùng bằng PR/card/lịch sử, nhận theo `docs/project/MAILBOX.md`; chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-42-WORD-READ-EXPORT-001.md`, khai AGENT-SYNC trên nhánh session, mở PR sớm. Phối hợp THƯ-37/#387 ở cổng import, THƯ-40/#393 ở OCR và THƯ-41 ở bộ xuất; tránh cùng sửa file. Không sửa README/KANBAN/mailbox, không force-push hay tự release; báo bằng chứng, trade-off, giới hạn và phần cần duyệt.

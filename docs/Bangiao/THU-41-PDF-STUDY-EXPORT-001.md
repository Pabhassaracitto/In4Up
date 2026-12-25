# THƯ 41 — HUB In4Up → agent In4Up: Xuất PDF phục vụ đọc và học

> CẤP VIỆC: `PDF-STUDY-EXPORT-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Mục tiêu và hiện trạng
Owner muốn xuất PDF chất lượng tốt, dung lượng hợp lý từ nội dung học, trong đó có kết quả quét nhiều trang và nội dung song ngữ; tính trước khả năng xuất phân tích CEFR/từ loại. Không có công nghệ nào mặc nhiên tốt nhất cho mọi tài liệu: đo thực tế và nêu đánh đổi. Trên HUB, `PdfReaderExportRow` có PDF ảnh cho trang có chú thích, tối đa 24 trang; đó không phải bộ xuất tài liệu hoàn chỉnh và không in nội dung ghi chú đầy đủ. Không gỡ, đổi ngầm hay gọi nó là tính năng mới.

Owner làm rõ “đồng bộ” trong yêu cầu quét: **đưa kết quả quét thành công vào tab Đọc để xem dạng trang gốc hoặc text OCR; có thể xuất PDF**, không phải đồng bộ cloud. THƯ-40/#393 phụ trách quét >10, bảo toàn nguồn và chuyển vào Đọc; thư này phụ trách **xuất PDF**, dùng giao diện dữ liệu đã thỏa thuận, không sửa song song acquisition/OCR. Phối hợp agent #393 và HUB sớm; có thể phát triển bộ xuất độc lập bằng fixture chờ tích hợp, không nhân đôi pipeline.

## Phạm vi
- Khảo sát các đường text/Đọc, kết quả OCR nhiều trang và nguồn phụ đề đã có, tái sử dụng hạ tầng phù hợp, đề xuất và triển khai lát cắt an toàn: xuất **đủ trang, đúng thứ tự** tài liệu OCR đã lưu, có lựa chọn bản giữ hình trang gốc hoặc bản văn bản OCR theo dữ liệu thực có; nếu thiếu ảnh hoặc text thì báo rõ trang/giới hạn, không bịa, không làm mất nguồn. Bản văn bản hỗ trợ Unicode tiếng Việt và chọn/tìm được trong trình PDF khi engine thực sự hỗ trợ. PDF ảnh ghi rõ không có chữ chọn được; không giả vờ là searchable PDF.
- Cho xuất nội dung đã có bản gốc và bản dịch/phụ đề đối chiếu; hỗ trợ bố cục **trên–dưới và hai cột** khi dữ liệu ghép cặp đáng tin đã sẵn. Không tạo dịch, tự gọi mạng/model, tự suy diễn căn chỉnh hay gắn timestamp giả. Thiếu cặp thì hiển thị rõ và giữ nội dung đơn, không xóa hoặc nhầm cặp. Phối hợp THƯ-38/#386 về import/phụ đề; không làm lại luồng đó.
- Thiết kế đầu vào có cấu trúc để tương lai đưa **CEFR, từ loại/phân tích từ** vào bản xuất khi dữ liệu có thật; báo rõ loại dữ liệu nào hiện có và chứng minh bằng fixture. Không bịa phân loại hay hứa đã phân tích CEFR. Bàn giao giới hạn, và nếu thiếu dữ liệu thì để nhãn “chưa hỗ trợ” thay vì tạo tính năng giả.
- Xuất khi người dùng chủ động chọn nơi lưu/chia sẻ, không ghi đè nguồn; báo tiến độ/hủy/lỗi và giới hạn thực tế, tránh nạp toàn bộ tài liệu lớn vào RAM, dọn file tạm có kiểm soát. Hỗ trợ font/Unicode, hình, ngắt trang, bảo đảm không cắt hoặc mất chữ. Không thêm engine nặng hay giấy phép không rõ chỉ vì tiện; so sánh giải pháp gồm dung lượng APK tải/cài, RAM, thời gian, chất lượng, font, hỗ trợ nền tảng/offline và license trước khi quyết. Nếu cần phụ thuộc lớn/thương mại, báo HUB trước khi tích hợp.

## Nghiệm thu
Test đường production từ dữ liệu đã lưu tới PDF mở lại độc lập: tài liệu 1, 11 và 20+ trang, thứ tự/trang thiếu, Unicode và ngắt trang, không thay nguồn, hủy/thiếu quyền/thiếu đĩa, nguồn lớn; kiểm số trang, text trích xuất và khả năng chọn/tìm thật cho bản text; bản ảnh render đúng. Đối chiếu hai kiểu bố cục với cặp và thiếu cặp; kiểm dữ liệu CEFR/từ loại có/không có mà không bịa. Test widget, trợ năng, i18n, CI đúng SHA. Đo APK tăng thêm, RAM/đĩa, kích thước PDF và kiểm ngoại quan với nội dung mẫu hợp lệ; QA Android thật ghi riêng, thiếu thì ghi chưa kiểm.

## Điều phối
Kiểm PR/card/lịch sử để tránh trùng, nhận theo `docs/project/MAILBOX.md`; chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-41-PDF-STUDY-EXPORT-001.md`, khai AGENT-SYNC đúng session, mở PR sớm. Phối hợp THƯ-40/#393, THƯ-38/#386 và THƯ-42 về hợp đồng nguồn/xuất, tránh sửa cùng file. Không tự sửa README/KANBAN/mailbox, không force-push, không tự release; tách PR độc lập, báo CI, giới hạn và những gì chưa QA.

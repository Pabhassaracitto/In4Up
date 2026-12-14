# READ-BG-001 — tiến độ (chưa hoàn thành)

## Delta đang thử

- Bổ sung lựa chọn Hệ thống/Sáng/Sepia/Tối trong Aa và sheet hiển thị cũ; lựa chọn nối với preference độc lập, và thay màu ngay cho danh sách thường/chế độ tập trung.
- Nối màu chữ ở dòng chưa phân tích, dòng chạm từ, ô chữ và bản dịch; giữ nguyên nhánh legacy nếu chưa có preference. Tính màu chữ trên nền dòng và lớp tô từ/chọn trước khi vẽ.
- Thêm test widget bộ chọn 320 px/chữ 200% và test giữ element của dòng chạm từ khi đổi nền. Test picker được gọi từ bộ Read IPA vốn có trên CI.
- Khảo sát `UnifiedReadImportService`: mở nguyên bản và OCR mở `PdfReaderScreen`, không đi qua palette Đọc; nhánh trích văn bản lưu TXT rồi gọi `TextProvider.loadTextFile`, nên văn bản trích hiển thị theo nền Đọc. Không tô lại trang PDF nguyên bản. Đây là kết luận từ mã nguồn; hồi quy PDF/OCR thực tế **chưa kiểm**.
- Bổ sung xử lý màu IPA theo nền thực tế của từ (kể cả lớp tô/chọn ô chữ), màu nhãn chi tiết và chữ nền Trộn 80/20 thay vì trắng cố định; thêm test widget IPA và Trộn. Test picker kiểm nền sau từng lựa chọn; workflow dịch chạy thêm test Hive preference. Các test mới **chưa kiểm CI**.

## Còn lại — chưa sẵn sàng nghiệm thu

- Đã đưa chọn lọc commit Focus `edebf5e` của HUB vào cây nhánh, giải xung đột tại `text_line_widget.dart` bằng cách giữ cả palette và chính sách Focus. Thêm test cây `ReadFocusView` thực với IPA/Trộn/dịch ở các nền; điều chỉnh màu chữ dịch trên nền sau lớp phủ và nhãn số dòng trên nền badge. Các test kết hợp **chưa kiểm CI**; chưa phủ toàn bộ trạng thái chọn/phát và làm mờ bản dịch, chưa chứng minh 4.5:1 mọi đường render.
- Đã thêm chip có nhãn «Giao diện cũ», được chọn khi preference null và cho phép quay lại sau khi thử nền mới; có test picker và lưu/mở lại Hive, **chưa chạy CI cho thay đổi này**.
- Chưa kiểm hồi quy đầy đủ cuộn, chọn từ, TTS và bố cục sheet. Test mới không thay thế test xuyên suốt màn Đọc.
- Thay đổi nền dòng giao với highlight: `_lineOverlay` giữ nguyên thứ tự ưu tiên Focus → focus cue → đang nói → dòng hiện tại → audio; phần màu chữ mới đọc lớp nền đó. Chưa tái hiện hoặc kết luận nguyên nhân lỗi highlight lúc phát mà owner báo.
- CI `c3933fb`: Read translation `49207765037` thành công; Oracle `49207765044` thất bại test Trộn không tìm thấy dòng trộn; code cũ có thao tác sửa tập stopword bất biến, đã được THƯ-13 `edebf5e` sửa, cần CI xác nhận; Design guard đỏ bước README. Sửa và cây hợp Focus **chưa kiểm lại CI**. Không sửa README của cổng.
- Không có Flutter/Dart SDK tại chỗ: **chưa chạy** analyze và test Flutter. Cần kiểm CI trên SHA cuối, không suy ra từ SHA trước. QA thiết bị thật **chưa kiểm**.

PR vẫn là nháp; không sửa KANBAN, hộp thư hay README.

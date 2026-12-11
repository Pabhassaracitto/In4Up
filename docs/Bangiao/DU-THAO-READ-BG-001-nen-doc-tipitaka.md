# DỰ THẢO THƯ GIAO VIỆC — READ-BG-001: nền đọc kế thừa Tipiṭaka

> Trạng thái: **dự thảo gửi cổng**, chưa cấp vào hộp thư và chưa nhận việc. Mã `READ-BG-001` là đề xuất; cổng kiểm tra trùng và cấp mã chính thức trước khi giao. Chỉ cổng sửa `docs/project/MAILBOX.md` và KANBAN. Một thư, một chủ đề.

## Yêu cầu của owner

Kế thừa nền đọc của Tipiṭaka cho tab Đọc; trong bảng mở bằng biểu tượng liên quan đến font, người dùng chọn nền và thấy thay đổi **ngay trên nội dung đang đọc**. Giao diện tinh tế, chất lượng cao theo tinh thần Apple; không làm mất các chức năng đọc hiện tại.

## Điểm xuất phát đã kiểm

Đối chiếu tại commit `c94fdfe80ae02da306284a8926a5a4c9a7566427`:

- `lib/features/tipitaka/models/reader_appearance.dart`: `TipitakaReadingTheme` có `system`, `light`, `sepia`, `dark`. `lib/features/tipitaka/screens/reader_screen.dart` mục `_buildReadingTheme` định nghĩa màu nền và chữ; sepia có nền `#F5EDDC`, chữ `#3B332A`. Cần khảo sát toàn bộ luồng lưu và hiển thị trước khi tái sử dụng.
- `lib/screens/read_mode/widgets/read_bottom_dock.dart`: biểu tượng `read-bottom-dock-display` là **Aa** mở panel Tùy biến; `_ReadFontFamilyPicker` và `_AppleBooksFontStepper` đã ở đó. Thêm lựa chọn nền vào luồng này, không tạo thêm biểu tượng cạnh tranh.
- `lib/screens/read_mode/read_mode_screen.dart` và `widgets/word_tap_plain_text.dart`: khảo sát vùng đọc, màu chữ và các đường render trước khi chọn điểm tích hợp. Phân biệt nền toàn trang với nền đánh dấu từ/cụm từ (READ-COLOR-004).
- Kiểm tra sơ bộ `gh pr list --state open --search 'READ-BG'` trả danh sách rỗng; `git log --all --grep='READ-BG-001'` không có kết quả tại thời điểm soạn. **Cổng/thợ vẫn phải kiểm lại ba lớp chống trùng**; tìm kiếm này không chứng minh không có việc tương tự dưới mã khác.

## Phạm vi và cách thực hiện

1. Khảo sát toàn bộ nền thực tế của Tipiṭaka và mọi trạng thái/vùng đọc của tab Đọc. Tái sử dụng hoặc trích xuất phần dùng chung khi hợp lý; không phụ thuộc cứng vào singleton cài đặt của Tipiṭaka nếu khiến hai nơi thay đổi ngoài ý muốn. Giữ nguyên hành vi và dữ liệu cũ của Tipiṭaka.
2. Đưa bộ chọn nền vào panel **Aa / Tùy biến** hiện có, cạnh cài đặt font, không thay thế chúng. Tối thiểu cung cấp Hệ thống, Sáng, Sepia, Tối tương ứng Tipiṭaka; nếu khảo sát phát hiện nhiều lựa chọn khác, báo rõ và đề xuất cách kế thừa.
3. Chạm một lựa chọn phải cập nhật nền **và màu chữ thực tế ngay**, khi panel vẫn mở; có trạng thái đang chọn rõ ràng bằng nhãn/dấu chọn, không chỉ dựa vào màu. Giữ vị trí đọc, nội dung, lựa chọn từ và phát âm thanh; không reset tài liệu hay nhảy cuộn.
4. Lưu lựa chọn bền vững bằng cơ chế preference hiện hành của tab Đọc. Mặc định phải giữ hành vi hiện tại cho người dùng cũ; kiểm tra khởi động lại và thay đổi giao diện hệ thống với tùy chọn Hệ thống. Làm rõ có đồng bộ cài đặt giữa hai reader hay không; mặc định độc lập để tránh thay đổi ngoài ý muốn.
5. Thiết kế gọn, cân đối, ưu tiên nội dung: mẫu màu nhỏ có tên, dấu chọn tinh tế, khoảng cách hợp lý, phản hồi chạm nhẹ theo quy ước hiện có; không mô phỏng nhãn hiệu hay hứa tuân thủ chứng nhận Apple. Hỗ trợ màn hình hẹp, safe area, chữ hệ thống 200%, điều hướng bàn phím và screen reader; vùng chạm tối thiểu 44×44 logical pixels.
6. Bảo đảm tương phản chữ thông thường tối thiểu 4.5:1 trên nền tương ứng; kiểm tra cả màu từ/cụm được tô, câu đang đọc, liên kết, bản dịch và các trạng thái chọn/khuyết tật. Không vô hiệu hóa tính năng tô màu hay tương tác tra từ. Không tô lại nội dung PDF nguyên gốc một cách phá hỏng bản gốc; khảo sát hành vi PDF và nêu rõ phạm vi hỗ trợ.
7. Dùng cơ chế bản địa hóa hiện hành cho các nhãn mới; kiểm tra các locale được hỗ trợ và fallback. Không sửa chuỗi tạo sinh thay cho nguồn.

## Nghiệm thu

- Widget test: mở Aa, thấy đủ lựa chọn và trạng thái đã chọn; chọn từng nền thấy vùng đọc đổi ngay mà không đóng panel; font và cỡ chữ vẫn hoạt động. Kiểm tra lựa chọn có nhãn semantics và điều hướng được.
- Test preference: lưu/khôi phục qua khởi tạo lại; mặc định an toàn cho người dùng cũ; `system` phản ứng đổi sáng/tối hệ thống. Kiểm tra không làm thay đổi cài đặt Tipiṭaka nếu lựa chọn độc lập.
- Test hồi quy: chữ/tô từ/cụm từ, chọn/tra từ, đoạn dịch, vị trí cuộn và phát đọc; đo tương phản các cặp màu chính. Bổ sung kiểm tra màn hình hẹp và text scale 200%, không overflow.
- Chạy `flutter analyze` và các test liên quan trên CI; báo chính xác lệnh, commit và kết quả. Nếu môi trường thiếu Flutter, ghi **chưa kiểm**, không tuyên bố test đã đạt.
- QA trực quan và thao tác trên máy thật gộp trong bản beta tiếp theo, không build lẻ một nhánh chỉ để QA. Ghi ảnh sáng/sepia/tối, màn hình nhỏ và chữ 200%; cho đến khi có bằng chứng phải ghi **chưa kiểm máy thật**.

## Chuyển giao

Cổng cấp thư vào **hộp thư nội bộ In4Up** `docs/project/MAILBOX.md`, không đưa vào hộp thư liên dự án. Thợ chỉ nhận sau khi đã có thư và kiểm tra chống trùng; ghi dấu nhận việc trong Git trước khi code, tuân thủ nam châm và CI. Không tự sửa hộp thư, KANBAN, README hay dòng AGENT-SYNC có sẵn.

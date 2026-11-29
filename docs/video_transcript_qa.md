# QA thiết bị — tạo lời video local

> Bản checklist để nghiệm thu; **chưa coi là đã chạy**. Mã hiện dùng Whisper
> offline, không dùng remote STT. Không kiểm thử bằng video riêng tư nếu chưa
> được phép. Ghi phiên bản app, OS, model, ngôn ngữ, độ dài file và kết quả.

## Chuẩn bị

- Có ít nhất một model Whisper đa ngữ đã cài; biết đường tới Quản lý Model AI.
- Chuẩn bị video có tiếng, video câm, video có phụ đề ngoài và một video dài.
- Android: có video `content://` từ SAF hoặc MediaStore; thêm hai URI tới cùng
  file nếu thiết bị hỗ trợ. iOS: video local từ picker.
- Dùng EN và một locale ưu tiên khác; đảm bảo chữ giao diện được dịch, nội dung
  lời/phụ đề gốc không bị dịch tự động.

## Kịch bản

| # | Thao tác | Kỳ vọng |
|---|---|---|
| 1 | Mở video có phụ đề ngoài → Phụ đề | Câu hiện hành nổi bật; chạm câu tua; A–B ngoài câu không kéo playhead về đoạn cũ. |
| 2 | Tạo lời, chọn ngôn ngữ + model đã cài | Tách audio và nhận diện có trạng thái; kết quả có mốc start/end hợp lý; video/phụ đề gốc không đổi. Lời có thể sai, phải kiểm bằng tai. |
| 3 | Chỉnh nội dung + mốc một câu; đóng và mở lại video | Bản chỉnh vẫn hiển thị; tua vào câu và lặp câu khớp khoảng đã chỉnh. |
| 4 | Video có phụ đề gốc: đổi qua lại giữa bản gốc và bản tự tạo; mở lại | Nguồn được chọn vẫn giữ; file phụ đề gốc không bị ghi đè. |
| 5 | Tạo lại khi đã có bản tự tạo; hủy xác nhận, rồi xác nhận tạo và dùng Khôi phục lời trước | Hủy xác nhận không bắt đầu tạo; sau thành công có thể hoán đổi giữa bản mới và revision liền trước, kể cả sau mở lại. Nếu tạo thất bại hoặc hủy, bản đang dùng không đổi. |
| 6 | Chọn model chưa cài, model EN với ngôn ngữ không phải English | Báo thiếu model/sai ngôn ngữ, không chạy STT hay ghi lời giả. |
| 7 | Video câm, mất quyền URI, codec không hỗ trợ, thiếu FFmpeg hoặc hết dung lượng | Báo lỗi; không có transcript mới; không xóa video/nguồn cũ. |
| 8 | Hủy khi copy, xuất audio, đang chờ Whisper, đang xử lý | Không lưu kết quả bị hủy; có thể phải đợi thao tác native hiện tại kết thúc; sau đó tệp tạm của job được dọn. |
| 9 | Trong lúc video tạo lời, đồng thời dùng hoặc hủy STT ở Nghe | Các phiên không hủy nhau; Whisper không chạy chồng qua facade; không đổi audio đang nghe. Kiểm thử cả khi đóng player Nghe. |
| 10 | Video local hoặc `content://` bị thay/đổi metadata trong khi STT chạy; rồi mở lại video sau khi đổi | Nếu size hoặc thời gian sửa được provider cung cấp và thay đổi, kết quả bị từ chối hoặc lời cũ không được nạp. Provider thiếu metadata hoặc thay nội dung giữ nguyên metadata vẫn chưa được bảo đảm: xem ADR-0049. |
| 11 | Quét lại thư viện hoặc mở qua URI thứ hai của cùng video | Video giữ ID thư viện thì tìm lại lời đúng; file khác tên giống nhau không dùng nhầm lời. |
| 12 | Video dài, máy ít RAM, thoát app giữa chừng | Không mất dữ liệu gốc; đo thời gian/RAM/nhiệt. Cache có thể còn sau khi app bị kill và được OS dọn sau. |
| 13 | Linux/Windows/Web | Chỉ nghiệm thu chức năng phù hợp backend thực tế; trình phát ngoài không có các điều khiển học trong app. |

## Nhật ký nghiệm thu

Chưa có kết quả trên thiết bị. Không đánh dấu hoàn tất khi mới có CI hoặc test giả.

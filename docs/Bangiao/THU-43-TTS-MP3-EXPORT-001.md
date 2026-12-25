# THƯ 43 — HUB In4Up → agent In4Up: Xuất âm thanh MP3

> CẤP VIỆC: `TTS-MP3-EXPORT-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận

## Yêu cầu của Owner
Owner muốn có thể xuất âm thanh dạng **MP3**, không chỉ định dạng cũ. Đây là thay đổi mới, thử qua beta trước. Chưa có thông tin xác định Owner đang nói riêng màn nào hay định dạng cũ nào: không tự khẳng định hiện chỉ có một loại tệp hoặc MP3 chưa tồn tại. Rà các lối xuất đang dùng để giải quyết trọn nhu cầu, ưu tiên Android và giữ khả năng dùng định dạng hiện có; báo HUB nếu phạm vi thực tế khác hoặc một phần cần quyết định trước khi triển khai.

## Đối chiếu hiện trạng — kiểm lại trên HUB mới nhất trước khi code
- `lib/features/tts/vieneu_render/vieneu_render_service.dart`: «Tạo bản đọc» ghép WAV, `_encode` thử `libmp3lame` khi chọn MP3, có thể rơi về M4A rồi WAV khi FFmpeg/codec thiếu hoặc lỗi. Kiểm UI có thông báo đúng định dạng thực tế hay không; không suy ra MP3 hoạt động trên mọi thiết bị từ tên nút.
- `lib/features/tts/tts_service.dart` `synthesizeToFile`: VieNeu/Piper cho WAV, Edge cho MP3; Web Reader lưu bài đọc qua luồng này. Không giả định đã có chuyển đổi chung.
- `lib/features/media_tools/` đã có preset MP3 `libmp3lame` và hạ tầng FFmpeg/đích xuất; tab Video/Nghe có luồng media riêng. Đối chiếu khả năng codec thực, lời gọi và chính sách cài runtime trên Android/desktop/iOS trước khi tái sử dụng. Có preset không chứng minh encoder tồn tại trong APK.
- Chống trùng theo hộp thư, PR và lịch sử; phối hợp THƯ-38 chọn nhiều tệp Nghe, THƯ-39 lặp A–B và các PR mở liên quan. Không thay đổi phạm vi hoặc làm hỏng các luồng đó.

## Công việc
1. Lập bảng ngắn các lối tạo/lưu/xuất âm thanh thực tế (bản đọc TTS ở Đọc/Nghe, lưu bài đọc Web và xuất/cắt media nếu liên quan): đầu vào, định dạng hiện có, người dùng thấy lựa chọn gì, encoder có sẵn theo nền tảng, nơi lưu và tồn tại của phụ đề. Phân biệt đã xác minh bằng code/test với chưa thử máy thật.
2. Cho người dùng **chủ động chọn MP3** tại các lối tạo/xuất bản đọc phù hợp; tối thiểu xử lý luồng «Tạo bản đọc» và rà đường Web Reader dùng TTS. Tái sử dụng cổng codec/đích xuất nếu phù hợp, không tự tạo pipeline trùng. Khi một lối chưa thể hỗ trợ, chỉ rõ lối/nền tảng và báo HUB, không hứa tất cả đã có MP3. Giữ WAV/M4A hiện có khi cần và không thay ngầm thiết lập giọng/tốc độ/engine.
3. MP3 phải là **âm thanh MP3 được mã hóa thật**, không chỉ đổi đuôi; có tên/đuôi/MIME đúng, file nghe được bằng ứng dụng ngoài và tab Nghe, thời lượng/nội dung đúng, không cắt thiếu hoặc ghép sai thứ tự. Dùng preset giọng nói hợp lý, thông báo chất lượng/ước lượng kích thước khi có; ưu tiên file nhỏ nhưng không đổi bitrate ngầm gây méo. Với MP3 nguồn có sẵn chỉ copy khi hợp lệ, không mã hóa lại vô ích.
4. Nếu thiếu FFmpeg/encoder hoặc không hỗ trợ: thông báo rõ và cho người dùng lựa chọn cài/thiết lập theo luồng an toàn hiện có hoặc chủ động chọn WAV/M4A. **Không báo xuất MP3 thành công khi trả M4A/WAV**, không tự tải/cài runtime hay gửi âm thanh/văn bản lên mạng. Lỗi/thiếu dung lượng/quyền/hủy phải báo đúng, không xuất file rỗng hoặc hỏng làm kết quả thành công; bảo toàn nguồn và kết quả trước, không ghi đè ngoài ý muốn, dọn tệp tạm do job tạo; tiến độ/hủy với bản dài, giới hạn RAM/đĩa và ngăn chạy kép.
5. Nếu có LRC/SRT/đồng bộ từng câu hoặc mốc A–B, giữ tương quan với tệp cuối, kiểm sai lệch thời lượng và tên sidecar khi đổi định dạng; không tự hứa đồng bộ chính xác nếu chưa đo. Kiểm file sau xuất vẫn thêm/mở từ tab Nghe và chia sẻ/lưu qua `ExportDestinationService` khi phù hợp.
6. Không tự thêm dependency lớn/thương mại hay native binary mới nếu chưa có đề xuất HUB về license/phân phối, ABI, dung lượng APK/cài đặt, offline/riêng tư và bảo trì. Ưu tiên runtime hợp lệ đã có, nhưng phải kiểm thực tế có encoder MP3; nếu không có, báo giải pháp và đo lường để HUB quyết, không che bằng fallback giả.

## Nghiệm thu
- Test thực thi encode/decode MP3 trên backend hỗ trợ, kiểm codec/container/đuôi, thời lượng, nội dung có tiếng, file mở được độc lập; test UI→job→đích lưu và mở lại, chứ không chỉ kiểm câu lệnh hoặc mock `success`. Ghi rõ test nào dùng fixture, mock, ffprobe/player và nền tảng nào đã thực sự chạy.
- Fixture có quyền: tiếng Việt/Unicode, đoạn ngắn và bản dài nhiều đoạn, dấu ngắt và khoảng lặng, các engine có/không hỗ trợ; trường hợp codec vắng/hỏng, từ chối cài, hủy ở từng giai đoạn, thiếu quyền/đĩa, lỗi khi ghi, tên trùng, file nguồn nguyên vẹn, không để file rỗng. Kiểm WAV/M4A cũ, LRC/SRT và hồi quy Nghe/A–B/Web.
- CI `flutter analyze` và test liên quan **thực sự chạy** trên đúng SHA cuối, không tắt test/che lỗi; đo kích thước ứng dụng, thời gian, RAM/đĩa và độ lệch thời gian khi có điều kiện. Kiểm Android thật và mở bằng trình phát khác; nếu chưa có thiết bị, ghi **chưa kiểm**, không nói đã QA hay phát hành. Desktop/iOS báo riêng tình trạng hỗ trợ.

## Điều phối
Nhận việc theo `docs/project/MAILBOX.md`: `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-43-TTS-MP3-EXPORT-001.md`, kiểm ba lớp chống trùng và khai AGENT-SYNC/PR trên nhánh session thực. Không sửa README/KANBAN/mailbox hay workflow được bảo vệ khi chưa có ngoại lệ; nếu test chưa nối CI thì đề xuất patch cho HUB. Không force-push, không tự merge/release; báo SHA, CI, codec/giấy phép/dung lượng, các luồng đã/chưa hỗ trợ và QA còn thiếu. Chuẩn bị gom vào **beta**, không tự phát hành chính thức.

# ADR-0049 — Lời thoại video local và phiên Whisper độc lập

- Trạng thái: **đề xuất, chờ code review và QA thiết bị**.
- Phạm vi: video local; không thay engine realtime, player Nghe hay luồng YouTube.

## Bối cảnh

`PlayerProvider.generateLrcForCurrentAudio` gắn với audio đang phát, trạng thái
player và `UnderstandProvider`. Dùng trực tiếp để tạo lời video sẽ thay nguồn
đang nghe và dễ liên kết sai transcript. `SttServiceFacade` là singleton, có cờ
hủy và stream progress dùng chung; hủy video không được hủy việc của tab Nghe.

## Quyết định đề xuất

- Dùng một `SttServiceFacade.fileSession` riêng cho tác vụ file offline Whisper.
  Progress/hủy/cache thuộc phiên, nhưng mutex Whisper dùng chung giữa mọi facade.
  Phiên không khởi tạo native mic, không fallback remote; chỉ dispose sau khi
  công việc kết thúc. Kho model là singleton vòng đời ứng dụng và tự gộp các
  lượt initialize đồng thời, kể cả từ màn quản lý; facade Nghe và phiên file
  không dispose kho, vì các màn khác có thể đang theo dõi hoặc tải model.
- Dùng `MediaExportService` với host thư mục tạm riêng, không đăng ký thư viện,
  không xuất công khai. `content://` được copy vào đường dẫn tạm duy nhất. Dọn
  sau khi công việc kết thúc; hủy đang copy hoặc đang chạy một lượt native là
  hợp tác/best-effort, không tuyên bố dừng tức thời.
- Lưu cue start/end/text ở thư mục app theo SHA-256 của `VideoInfo.id`, xác minh
  lại id và metadata kích thước/ngày sửa khi biết. Mỗi lần tạo/chỉnh ghi revision
  bất biến rồi chuyển con trỏ; video và phụ đề ngoài không bị ghi đè. Người dùng
  có thể chuyển về phụ đề gốc và hoán đổi với revision tự tạo liền trước (không
  phải giao diện duyệt toàn bộ lịch sử). Các revision cũ từ trước phiên bản hỗ
  trợ con trỏ trước đó chưa tự xuất hiện trong nút khôi phục. Khi mở player,
  thử lấy size/ngày sửa hiện thời của URI player thực sự đã mở, hoặc stat file,
  trước khi tải transcript. Với URI Android, thử query provider trước và sau
  tác vụ; nếu giá trị đã biết thay đổi hoặc không còn đọc được sau đó, bỏ kết
  quả. Do MediaStore có độ chính xác giây, chênh lệch timestamp dưới một giây
  được xem là cùng mốc. Provider không bắt buộc trả metadata. Metadata không phải fingerprint
  nội dung đầy đủ: nếu nguồn bị thay thế mà metadata không có hoặc không đổi,
  vẫn có rủi ro nhận nhầm và cần identity mạnh hơn trong giai đoạn sau.
- Kết quả do người dùng chủ động tạo mới, là lời tự động không đảm bảo đúng. UI
  chọn ngôn ngữ và model Whisper; lựa chọn tự động ưu tiên model đã cài phù hợp
  ngôn ngữ. Model Sherpa, remote STT và tạo LRC tương tác Nghe chưa nằm trong
  phạm vi này.

## Rủi ro / cổng phát hành

- Cần review đặc biệt cho lifecycle của model manager dùng chung và mutex giữa
  phiên độc lập với singleton; unit test không thay thế stress test native.
- Không xác nhận sync, độ chính xác STT, cancel, FFmpeg hay memory trên Android/
  iOS nếu chưa chạy thật. Desktop phụ thuộc backend và FFmpeg/Whisper được cài.
- Test lỗi không có model/audio/quyền/dung lượng, hủy khi copy/đang đợi mutex/
  đang chạy native, đóng màn, tạo lại không xóa revision cũ, chỉnh và mở lại,
  quét lại cùng video qua SAF/MediaStore, thay file tại cùng đường dẫn.
- Các file temp chỉ được dọn sau khi native job thực sự dừng; app bị kill giữa
  chừng có thể để cache lại cho hệ điều hành dọn. Bản cũ không tự xóa.

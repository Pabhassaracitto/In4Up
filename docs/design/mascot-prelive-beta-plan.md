# Trò chuyện mặt đối mặt: pre-live → beta → phát hành

## Pre-live hiện tại

Chạy `python3 brand/chatbot-concepts/live-preview/prelive_server.py`, mở cổng 8769. Đây là mô phỏng giao diện web dùng ảnh và rig minh họa; tin nhắn trả lời mẫu, không gọi AI, mic, STT hay TTS. Không lưu dữ liệu người dùng vào backend. Không coi kết quả này là nghiệm thu Flutter hay đồng bộ âm thanh. Các ảnh chọn có thể khác cách renderer Flutter xuất hiện.

Mục tiêu duyệt: chuyển nhóm người/linh vật, ba bản sen, hai dáng cá, ba khung người, mở/thu chat không che nhân vật, giữ bản nháp. Trên màn hình hẹp, kiểm nút và khả năng đọc bằng cách tự cuộn phần tin nhắn. Đầu cá và nhiều rig là thử nghiệm; kiểm `/iː/`, chớp mắt, miệng nghỉ và các hình dạng khuôn mặt. Mầm Nắng và em bé tóc sen hồng đã loại bỏ.

## Tham khảo, không sao chép

Grok từng thử nghiệm trải nghiệm nhân vật, và tài liệu realtime voice của xAI mô tả luồng hai chiều, phát hiện lời nói và ngắt câu ([tài liệu xAI](https://docs.x.ai/developers/model-capabilities/audio/voice-agent)). Có thể học nguyên tắc hiển thị trạng thái nghe/đang trả lời/đang nói, chuyển chữ–giọng tự nhiên, cho phép người dùng chủ động dừng hoặc ngắt. Không suy đoán công nghệ bên trong sản phẩm, dùng nhân vật/giọng của bên khác hay thêm nhà cung cấp vào app chỉ vì tham khảo. Giữ `MascotController`, voice loop và policy hiện có; tính cách chỉ là một cấu hình an toàn, không thay đổi quyền thực thi.

## Bật bản thử nghiệm khi build

Mặc định cờ `IN4UP_FACE_TO_FACE_BETA` là **false**, không có nút bật trong bản đã build. Khi tạo bản thử nội bộ, truyền cờ vào lệnh Flutter, ví dụ:

```bash
flutter build apk --release --dart-define=IN4UP_FACE_TO_FACE_BETA=true
```

Bỏ cờ hoặc đặt `false` để về chat thường; dùng cùng phiên bản/phương pháp ký hợp lệ khi cài đè. Đây là tùy chọn tại thời điểm build, không phải công tắc người dùng cuối. Chỉ xem như bản thử khi CI cây hợp qua; QA máy thật/mic/TTS/chuyển động vẫn chưa kiểm.

## Cổng để mở beta nội bộ — chưa đạt

1. Rà lại thay đổi Flutter, hoàn thiện cơ chế bật tắt riêng **mặc định tắt** trước khi ghép vào nhánh phát hành; chỉ tester tự nguyện bật. Mã có cờ build mặc định tắt; kiểm hồi quy cả hai giá trị trước khi cấp beta.
2. Chạy `flutter analyze`, test unit/widget/integration và build trên môi trường Flutter có đủ dependencies. Kiểm migration ID và khả năng quay về chat thường, không mất draft/lịch sử, không tạo hai controller/voice loop.
3. Thiết bị thật: Android/iOS và màn nhỏ; kiểm cả bàn phím, thu/mở chat, cỡ chữ lớn, screen reader, reduced motion. Xem từng ảnh và khẩu hình khi nghỉ, khi nói, khi ngắt/đổi app; kiểm đầu cá và ba bản sen riêng.
4. Kiểm quyền mic, STT/TTS, dừng/ngắt lời, lỗi offline, tốc độ phản hồi và giải phóng tài nguyên; chỉ chạy chức năng được registry/policy cho phép, yêu cầu xác nhận khi cần. Không thông báo thành công trước kết quả thật.
5. Thu phản hồi tự nguyện tối thiểu, không thu âm hoặc nội dung hội thoại làm telemetry mặc định. Chốt ngưỡng lỗi/độ trễ và nhóm thiết bị trước khi thử; có nút tắt, đường rollback và người chịu trách nhiệm.

## Cổng lên bản chính

Chỉ cân nhắc sau beta khi không còn lỗi chặn, ảnh/âm thanh được duyệt theo từng mẫu, quyền và khả năng tiếp cận đạt, kết quả test/hiệu năng được ghi lại và chủ dự án đồng ý. Không chuyển beta thành mặc định bằng cách chỉ gỡ nhãn “thử nghiệm”.

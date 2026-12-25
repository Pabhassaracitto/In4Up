# THƯ 24 — HUB In4Up → agent In4Up: Sara tiếp tục đọc khi rời In4Up trên Android

> CẤP VIỆC: `SARA-BACKGROUND-READ-001`
> TRẠNG THÁI: 📋 proposed — chưa nhận · chờ Owner chốt hành vi

## Mục tiêu và giới hạn của lần cấp này

Owner muốn khi **chủ động bắt đầu đọc** nội dung trong Web, PDF hoặc chế độ Đọc của In4Up, Sara có thể hiện thành bong bóng nổi trên ứng dụng khác và tiếp tục đọc thành tiếng khi người dùng rời UI In4Up. Pha đầu **Android**. Không hứa iOS có bong bóng ngoài ứng dụng hay hành vi nền tương đương; nếu sau này hỗ trợ phát nền iOS thì đó là luồng/UX riêng, cần quyết định riêng.

Đây là tính năng mới, **không mở rộng PR #353 hay nhánh audit `arena/e646cd32-in4up`**. `docs/reports/SARA-DEVICE-AUDIT-001.md` trên nhánh audit và comment PR #353 chỉ là bối cảnh, không phải nghiệm thu, không là quyền triển khai và có thể chưa có trên nhánh HUB. Đọc nguồn thực khi cần; không nhập nguyên nhánh audit.

**Lần cấp này chỉ cho phép nhận việc, rà code/kiến trúc và soạn phương án; chưa cho phép code, đổi manifest/quyền, cấu hình, SDK, UI hay triển khai.** Trước khi lập trình phải có quyết định Owner về các câu hỏi bên dưới và HUB cho phép bắt đầu sau khi xem phương án. Không tự suy diễn; không chấm ✅ tính năng từ báo cáo khảo sát.

## Ranh giới bảo mật và quyền riêng tư

- Chỉ đọc nội dung đã thuộc luồng Web/PDF/Đọc trong In4Up. Không đọc/chụp màn hình app khác; không dùng MediaProjection, Accessibility, OCR màn hình, camera hay microphone cho yêu cầu này. Không nhầm capture audio của Cabin với dịch vụ phát TTS.
- TTS chỉ bắt đầu sau thao tác người dùng rõ ràng. Kiểm engine đang chọn có gửi nội dung ra mạng không; mô tả và xin đồng ý phù hợp trước khi dùng engine từ xa; không âm thầm chuyển từ local sang remote. Không ghi nội dung đọc vào log hoặc lưu/đưa ra ngoài vượt phạm vi cần thiết; không dùng văn bản bí mật để test.
- Rà các luồng TTS/playback Web, PDF, Đọc, engine, hàng đợi và vòng đời hiện có trước khi chọn kiến trúc; tái sử dụng khi phù hợp, báo giới hạn thực tế từng engine. Không khẳng định service nào có sẵn chỉ vì có Cabin.

## Câu hỏi Owner cần quyết trước khi code

1. **Owner muốn đọc tiếp khi chuyển app và “đóng màn hình”**, hướng trải nghiệm giống phát nền. Cần xác nhận “đóng màn hình” là tắt/khóa màn hình thiết bị hay đóng màn/route đọc, hay cả hai. HUB khuyến nghị đọc tiếp khi chuyển app và khóa màn hình; khi rời route vẫn giữ phiên nếu người dùng không bấm Dừng. Vuốt Recents: khuyến nghị dừng và lưu vị trí có thể khôi phục; OS kill không đảm bảo tiếp tục, force-stop dừng hẳn và không tự phát lại. Đây là **khuyến nghị, chưa phải Owner duyệt**; kiểm các hạn chế Android và engine trước khi hứa.
2. Owner muốn trải nghiệm tương tự phát nền YouTube Premium, chưa chọn rõ xử lý mất quyền overlay. HUB khuyến nghị **tiếp tục đọc qua media notification có điều khiển Pause/Resume/Stop**, thông báo bong bóng không khả dụng; nếu không bảo đảm đường dừng rõ ràng thì tạm dừng an toàn. Chưa xem đây là quyết định đã duyệt; kiểm khả năng notification và hành vi hệ điều hành thực tế.
3. **Owner đã chốt:** giai đoạn thử nghiệm mặc định tắt, người dùng chủ động bật tính năng. Việc bật không tự bắt đầu TTS: vẫn cần thao tác bắt đầu đọc rõ ràng.

## Yêu cầu cho phương án và triển khai sau khi duyệt

1. **Quyền & điều khiển:** `SYSTEM_ALERT_WINDOW` chỉ phục vụ bong bóng, tách biệt quyền/luồng phát; giải thích trước khi mở màn xin quyền, có công tắc tắt và cách dừng dễ thấy. Xử lý từ chối, thu hồi, không hỗ trợ và quay lại app. Không khẳng định quyền overlay là điều kiện của audio trước khi Owner quyết.
2. **Phát nền:** đánh giá foreground media/playback service trên Android, notification và media controls phù hợp API/OS, loại foreground service và các hạn chế khởi chạy/quyền hiện hành. Notification có Pause/Resume/Stop; bong bóng Sara cũng có Pause/Resume/Stop và quay lại đúng nguồn đang đọc. Xử lý notification không khả dụng, lỗi engine/service và bị gián đoạn; không để audio vô hình không có cách dừng. Không khởi phát nền trái quy định Android.
3. **Giữ nguồn:** với từng Web/PDF/Đọc xác định dữ liệu tối thiểu và cách chuyển/khôi phục URL hoặc định danh tài liệu, trang, vị trí/offset, tốc độ, engine và phiên phát; phân biệt phiên sống với state bền vững, URL/tệp không còn truy cập được, văn bản thay đổi. Không lưu nội dung hơn mức cần thiết.
4. **Lifecycle tách biệt:** mô tả và test Home/chuyển app; đóng route/UI; vuốt Recents; OS kill; force-stop; quyền overlay mất; service/engine lỗi. Nêu rõ trạng thái nào còn chạy, trạng thái nào chỉ có thể khôi phục, cần tương tác nào để khôi phục; không hứa chạy xuyên force-stop.
5. **An toàn khi phối hợp:** phân tích xung đột quyền âm thanh, audio focus, ngắt bởi cuộc gọi/ứng dụng khác, tốc độ và thay engine. Không tạo hai phiên đọc song song hoặc phát lại ngoài ý muốn; chính sách cụ thể cần đối chiếu engine và Owner quyết nếu ảnh hưởng trải nghiệm.

## Tiêu chí nghiệm thu

- Có báo cáo rà luồng TTS hiện có và phương án có bằng chứng, phân biệt điều đã chạy với giả định, rủi ro, quyền, chi phí/engine từ xa, API Android và các quyết định Owner; chỉ sau phê duyệt mới code.
- Test tự động/CI hợp đồng nguồn → TTS → service, start do người dùng, dừng/tạm dừng/tiếp tục, đúng nguồn/vị trí/engine, lifecycle, quyền thu hồi, service/engine lỗi, không leak nội dung vào log, không tự chuyển remote; test widget/notification controls nếu khả thi. Báo SHA, lệnh, exit code, số test và run CI đúng head; test giả lập không thay QA thật.
- **Bắt buộc QA trên thiết bị Android thật trước khi tuyên bố đạt:** dùng văn bản mẫu vô hại, kiểm đủ Web/PDF/Đọc, Home/chuyển app, bong bóng/notification Pause/Resume/Stop và quay đúng nguồn, quyền overlay từ chối/thu hồi, đóng route/UI, Recents, OS kill và force-stop; ghi model, Android, phiên bản build, từng bước và kết quả. Chỗ không kiểm ghi **chưa kiểm**; không báo hoàn thành chỉ vì CI xanh.
- iOS không được tuyên bố parity; nếu không có thiết bị thì giữ trạng thái chờ QA, có thể gom kiểm beta theo kế hoạch Owner nhưng không đánh dấu ✅ trước khi QA bắt buộc.

## Nhận việc

Trước khi nhận kiểm thư/card, PR mở và lịch sử chống trùng. Chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-24-SARA-BACKGROUND-READ-001.md`, rồi `python3 tool/hop_thu.py --nhan SARA-BACKGROUND-READ-001 --nhanh` với nhánh session thực; chỉ thêm dòng AGENT-SYNC của mình, commit/push dấu nhận và mở PR sớm. Không sửa tay README/KANBAN/hộp thư, workflow, manifest hay file cổng; không force-push. Gửi một báo cáo gộp và các câu hỏi Owner; **dừng trước code** cho đến khi HUB báo đã duyệt.

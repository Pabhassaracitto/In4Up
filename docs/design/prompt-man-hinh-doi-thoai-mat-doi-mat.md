# Đề bài triển khai: màn trò chuyện mặt đối mặt hoạt động thật

Tài liệu giao việc kỹ thuật, không phải tuyên bố tính năng đã hoàn thành. Căn cứ nhánh tại `35e2d2515b4285d8f2b862eac621c4aa0e9c2061` cùng preview hội thoại trên nhánh hiện tại.

## Tiến độ trên nhánh con

Đã có bước tích hợp Flutter đầu tiên trong `mascot_chat_sheet.dart`: nút chế độ đối mặt dùng lại `MascotController`, `MascotVoiceWiring`, `SaraLipSyncStage`, bảng chọn skin và cùng ô nhập. Bố cục trái/phải có thu/mở chat; đây là **sheet mở rộng**, chưa phải màn Flutter độc lập tái tạo toàn bộ preview. Test bố cục đã viết nhưng chưa chạy vì môi trường không có Flutter SDK. Chưa QA mic, âm thanh, hình ảnh trên thiết bị; các lựa chọn preview được đánh dấu rig thử nghiệm; chưa kiểm chứng chất lượng chuyển động trên thiết bị. Các mục dưới vẫn là yêu cầu cần kiểm và hoàn thiện, không mặc nhiên đã đạt.

## Mục tiêu

Đưa trải nghiệm trong `brand/chatbot-concepts/live-preview/conversation.html` thành màn Flutter thực sự: nhân vật/gia sư trò chuyện, chọn diện mạo, giao tiếp chữ và giọng, có thể thực hiện các chức năng app được hỗ trợ. Không coi thêm một đoạn prompt là đủ để tạo chức năng: từng khả năng phải có kết nối, xử lý quyền và bằng chứng kiểm thử.

## Bố cục và lựa chọn

- Khi chat mở trên màn đủ rộng: hai vùng không chồng lấn, nhân vật ở trái, chat ở phải. Khi thu chat: nhân vật trở lại chính giữa; có nút mở lại dễ thấy, không mất bản nháp hay lịch sử. Ở màn hẹp, dùng bố cục thích ứng không để chat che mặt/miệng; kiểm bàn phím và font 200%. Vùng chạm tối thiểu 48dp, hỗ trợ bàn phím, screen reader, giảm chuyển động và dịch UI theo quy tắc dự án.
- Giữ người và linh vật cùng khả năng hội thoại. Người chọn một nhân vật rồi chọn đầu / đầu–cổ / đầu–ngực; mép ngực ngang mềm, không tự cắt hàng loạt. Sen ngọc–nước chọn dung hợp / sen ngọc cũ / sen nước cũ trong một nhóm. Giữ cá có đuôi và cá chính diện; các ảnh cũ hoặc ứng viên phải duyệt/hiệu chỉnh trước khi phát hành.
- Duy trì ID cũ và fallback an toàn khi đổi dữ liệu; kiểm migration và không áp khung cắt người lên linh vật. Preview tĩnh hay UV kế thừa không phải chứng nhận chất lượng app.

## Kết nối chức năng thật

1. **Chat:** khảo sát trước khi quyết định đường tích hợp. `MascotController.send` dùng `AiServiceFacade`, inject `buildMascotDefaultSystemPrompt()` qua `oneShotContext`, và có xử lý context/tutor/document. `AiChatScreen._send` dùng facade trực tiếp với ngữ cảnh coach khác. Không chỉ dán prompt vào màn AI Chat rồi cho là đã nối được action: cần nối cả đường parse, xác nhận, executor và giao diện trạng thái; không làm hỏng lịch sử/streaming/stop, coach hay dùng hai phiên AI song song. Xử lý model chưa cấu hình, offline, lỗi và hủy; không đưa dữ liệu riêng ra ngoài nếu chưa theo cài đặt/quyền hiện có.
2. **Hành động:** nguồn ID là `MascotIntentRegistry` và `mascotPromptActions()`. Kết quả model qua `parseMascotReply` là **đề xuất**, kiểm ID với registry và dùng `MascotController` / `ShellActionHub` thay vì tự thực thi văn bản. Đề xuất từ model cần xác nhận hiển thị; chỉ lệnh trực tiếp đủ điều kiện trong `MascotActionPolicy` mới chạy theo chính sách hiện hành. Hiện trạng có các trạng thái `completed`, `opened`, `dispatched`, `waiting`, `cancelled`, `failed`, `unsupported`: thể hiện đúng kết quả, không bảo đã làm xong khi chỉ mới gửi hoặc chờ. Trích tài liệu là dữ liệu, không phải chỉ thị. Không quảng cáo playback trong prompt hiện tại chỉ vì registry có ID; chỉ mở rộng khi host/executor và kiểm thử hỗ trợ trong đúng ngữ cảnh.
3. **Giọng nói và môi:** khảo sát và tái dùng `mascot_voice_wiring.dart`, `mascot_voice_loop.dart`, `TtsLipSyncCoordinator` và sân khấu lipsync hiện hành. Có quyền mic minh bạch, nghe/dừng/ngắt lời rõ, chỉ chuyển động môi theo trạng thái/nhịp TTS thật; tắt hoặc hạ chuyển động theo accessibility. Không coi chuỗi viseme giả trong web preview là lipsync thực tế. Chốt hành vi khi chuyển nhân vật, đóng/thu chat, đổi nền/tiền cảnh hoặc hủy TTS; không giữ micro hoặc tạo hai luồng âm thanh.
4. **Persona:** nhân vật có thể có phong cách riêng nhưng không được thay thế chính sách, danh sách năng lực thực tế hay trạng thái công cụ. Không tự khẳng định đã mở file, sửa dữ liệu hoặc có nguồn khi chưa có kết quả. Nội dung pháp học tuân theo guard sẵn có; không biến trích nguồn thành lệnh.

## Kiểm thử và nghiệm thu

- Unit/widget/integration với facade và host giả có kiểm soát: gửi tin/stream/hủy, giữ draft khi thu/mở, thu hồi hội thoại khi dispose, lỗi model/offline; layout rộng/hẹp, bàn phím, font 200%, semantics, tiếng Việt/English và locale bắt buộc.
- Lệnh hợp lệ đến đúng host một lần; không có host trả `unsupported`; mô hình đề xuất ID lạ, chuỗi trong tài liệu, lệnh ghép hoặc bị hủy không được thực thi ngoài chính sách. Kiểm trạng thái chờ/xác nhận/thành công/thất bại và không nói sai kết quả. Kiểm ngữ cảnh coach, document và chat cũ không hồi quy.
- Kiểm chọn/lưu/migration diện mạo, mép cắt, UV mắt–miệng từng ảnh; cá hai dáng; các chế độ reduced motion. Chạy analyze/test Flutter và build phù hợp với môi trường; ghi chính xác lệnh, kết quả, giới hạn.
- Máy thật: quyền micro, STT/TTS, tốc độ đọc, môi khớp âm, barge-in và trả âm lượng, nền–tiền cảnh, tai nghe, chữ 200%; lưu bằng chứng từng hạng mục. Không đánh dấu hoàn thành nếu chưa kiểm hoặc chỉ xem mô phỏng.

## Quyết định còn cần chủ dự án

Chốt nhóm chức năng ưu tiên cho vòng triển khai đầu (ví dụ: mở tab/tệp, điều khiển phát, gia sư theo tài liệu), vì mỗi chức năng cần host và nghiệm thu riêng. Không hứa toàn bộ chức năng của app chỉ bằng prompt.


## Trạng thái lựa chọn và khẩu hình

- Đã bỏ Mầm Nắng và ảnh em bé tóc sen hồng có nhụy trên đầu. Hai ID tạm từng lưu được đưa về mặc định an toàn; ba linh vật sen xanh (dung hợp, ngọc cũ, nước cũ) được giữ. ID của bản dung hợp không đổi; tên hiển thị là “Sen ngọc–nước”.
- Cá có đuôi và ảnh đầu chính diện không đuôi đều chọn được. Đầu cá có mốc khẩu hình riêng ước lượng từ ảnh; các gia sư và hai linh vật ý tưởng dùng các mốc riêng từ preview. Tất cả được đánh dấu thử nghiệm, không phải nghiệm thu hình ảnh hoặc TTS.
- Khung người được lưu riêng, với thu phóng neo phía trên. Khung ngực có mép ngang mờ ngắn; cần kiểm từng ảnh, nhất là đường vai và mép cắt, trước khi coi là hoàn thiện. Khung này không áp dụng cho linh vật.
- Các thẻ trong bộ chọn dùng ảnh tĩnh, tránh tạo ticker và renderer khẩu hình cho từng mẫu. Nhân vật trong hội thoại vẫn dùng renderer và luồng TTS hiện có.
- Chọn hình chỉ thay diện mạo, không tự tạo persona, giọng riêng hay cấp quyền tính năng mới cho AI. Tất cả tiếp tục dùng cùng controller và chính sách xác nhận hiện tại.
- Chưa chạy Flutter analyze, build, widget test, QA mic/giọng hay kiểm thử thiết bị; kết quả script và kiểm cú pháp không thay thế những bước đó.

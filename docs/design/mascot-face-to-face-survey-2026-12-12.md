# Khảo sát & kế hoạch: trò chuyện mặt đối mặt và diện mạo

Ngày 2026-12-12 · Khảo sát trên `35e2d2515b4285d8f2b862eac621c4aa0e9c2061`. Đây là kế hoạch, **chưa phải tính năng đã triển khai hoặc nghiệm thu**.

## Quyết định của chủ dự án

- Cần màn hình chuyên cho trò chuyện mặt đối mặt, không chỉ khung nổi khi đọc.
- Giữ cả người và linh vật, dùng chung chức năng. Giữ cá có đuôi **và** đầu cá chính diện không thấy đuôi để tùy chọn.
- Với hình người: lựa chọn gọn trong cùng một nhân vật gồm **chỉ đầu / đầu và cổ (huy hiệu) / đầu và ngực**; không bày ba thẻ trùng nhau. Mép dưới ngực ngang mềm, hai bên chuyển tiếp nhẹ, không cong thành huy hiệu. Linh vật và cá giữ nguyên, không áp ba kiểu cắt người lên chúng.
- Khảo sát gộp các phiên bản tóc sen vào một khung nhân vật với lựa chọn phiên bản tinh tế; không tự coi các ảnh khác nhau là cùng người nếu chưa đối chiếu và được duyệt.

## Hiện trạng đã kiểm tra

| Thành phần | Đã có | Khoảng cách |
|---|---|---|
| Danh mục app | `lib/features/mascot/mascot_skin_preference.dart` có 4 ID: Sen dung hợp, Sara, Mitta, In4Up. `mascot_avatar.dart` có hai hàng chọn linh vật/người. | Chưa có lựa chọn khung hình người hay nhóm biến thể. Không xóa/đổi ID đã lưu khi làm mới bộ chọn. |
| Cá | Có `mascot_in4up_fish.webp`, `mascot_in4up_fish_body.webp`, `mascot_in4up_fish_tail.webp`; runtime phân biệt ảnh và các lớp cho chuyển động. | Preview `live-selected` chọn cá có đuôi, preview giải phẫu dùng `mascot_in4up_fish.webp`; chưa chứng minh có lựa chọn hai dáng độc lập được lưu trong app. Phải giữ cả hai, kiểm tra ảnh và tọa độ riêng trước khi nối. |
| Các gia sư | Preview giải phẫu `brand/chatbot-concepts/live-preview/index.html` liệt kê 10 mẫu 15–24, trong đó Minh Anh 15 và Bảo Châu 23, với tọa độ mắt/miệng riêng; ảnh nguồn ở `brand/chatbot-concepts/mobile-webp/`. | Đây là ứng viên preview, không phải 10 skin app đã sẵn sàng. Cần duyệt ảnh, kiểm UV, quyền sử dụng và chất lượng trước khi đưa vào app. |
| Sân khấu | `sara_live_stage_sheet.dart` có sheet cận cảnh, văn bản mẫu, X-ray và điều khiển liên quan phát âm; `mascot_bubble.dart` có Streamer Cam. | Sheet cận cảnh phục vụ luyện phát âm, không mặc nhiên là màn hình hội thoại mặt đối mặt hoàn chỉnh. Cần thiết kế luồng hội thoại và kết nối thực tế. |
| Khẩu hình | Có bộ điều phối và vẽ lipsync; preview giải phẫu có mô phỏng riêng. `scripts/mascot/check_preview_calibration.py` kiểm 44 tọa độ của 4 mẫu app so với preview. | Khớp số không chứng minh khớp hình hoặc âm thanh. Đổi crop/asset/biến thể có thể làm lệch mắt, hàm, môi; cần chuyển đổi tọa độ nhất quán và QA trực quan từng ảnh. |

**HUB:** `docs/project/MAILBOX.md`, THU-02 ngày 2026-12-10 nói phần lipsync đã land tại tip HUB khi đó, không merge lại nhánh lịch sử, và nhấn mạnh QA thiết bị thật: khẩu hình/tốc độ TTS, ngắt lời/trả âm lượng, nền–tiền cảnh, giảm chuyển động, thương hiệu ASR và chữ 200%. Thư mô tả sáu skin ở tip cũ; checkout hiện tại có bốn enum, vì vậy không suy diễn mô tả danh mục cũ là trạng thái nhánh này. Chưa rõ đây có phải lời nhắn mới nhất mà chủ dự án muốn chỉ tới.

## Đề xuất trải nghiệm

1. **Một màn đối thoại riêng:** chân dung là trọng tâm; trạng thái nghe/đang nghĩ/đang nói rõ ràng; bản ghi lời nói hoặc câu trả lời có thể cuộn; nút mic, gửi chữ, dừng/ngắt lời và quay lại luôn dễ tìm. Không giả vờ có hội thoại bằng giọng khi STT/TTS chưa kết nối; báo trạng thái, lỗi và quyền micro. Cân nhắc quyền riêng tư và chỉ thu khi người dùng chủ động cho phép.
2. **Một bộ chọn nhiều cấp, không trùng thẻ:** chọn nhóm Người / Linh vật → chọn nhân vật → trong chi tiết người chọn Đầu / Đầu và cổ / Đầu và ngực. Với cá chọn hai dáng Cá có đuôi / Cá chính diện; không thay thế nhau. Với nhóm tóc sen, chỉ thêm lựa chọn phiên bản khi ảnh nguồn và danh tính được duyệt. Nút chọn giữ cùng ngữ nghĩa, trạng thái đã chọn rõ ràng và vùng chạm tối thiểu 48dp.
3. **Cắt không phá ảnh:** trước tiên làm mẫu riêng Minh Anh và Bảo Châu, so sánh mép dưới ngực trên nền sáng/tối; giữ bản gốc. Kiểm tóc, tai nghe, vai, nền alpha; không dùng một mặt nạ chung cho mọi nhân vật. Ba bố cục phải giữ đầu đủ rõ và không xén tai nghe; dùng metadata crop theo ảnh, không đổi UV gốc khi transform. Nếu nguồn không đủ phần ngực/cổ, đánh dấu cần chỉnh ảnh thay vì kéo giãn.
4. **Phiên bản không đồng nghĩa với ba nhân vật:** kiểm lại ảnh gốc tóc sen, tên và quyền sử dụng; nếu đủ giống một nhân vật, dùng biến thể ảnh riêng và UV riêng trong một thẻ. Chưa tự phục hồi các ID cũ đã được ánh xạ về Sen dung hợp hay thay lựa chọn hiện hữu.

## Thứ tự thực hiện đề xuất

1. Làm prototype duyệt hình: màn đối thoại + bộ chọn theo cấp; thử riêng hai gia sư Minh Anh/Bảo Châu và hai dáng cá; chưa thay asset sản xuất. Chủ dự án duyệt mép cắt, bố cục và cách chọn.
2. Thiết kế hợp đồng dữ liệu: ID nhân vật ổn định, biến thể, khung người và cá là các lựa chọn độc lập có khả năng lưu; metadata đường dẫn, crop và UV theo từng asset; tương thích ID cũ và fallback khi tài nguyên thiếu. Chốt phạm vi/migration trước khi sửa kiến trúc.
3. Nối màn đối thoại vào luồng chat/voice hiện có, tái sử dụng một nguồn trạng thái và bộ điều phối TTS/STT; không tạo hai phiên thu hay hai luồng phát. Dừng hủy và giải phóng khi rời màn; bảo toàn chức năng hiện tại. Các điểm nối cụ thể phải xác định qua khảo sát thêm trước khi code.
4. Sau duyệt, xử lý từng chân dung, đưa từng biến thể đã kiểm vào app; tiếp tục giữ cá nguyên vẹn và không cắt hàng loạt tự động. Xác minh môi/mắt/hàm và X-ray theo từng khung, chế độ giảm chuyển động.
5. Kiểm thử persistence/migration, crop và UV, lựa chọn cá/biến thể, widget hẹp/rộng, font 200%, bàn phím/screen reader, bản dịch + fallback English. Test trên thiết bị thật: micro/permission, các tốc độ TTS, ngắt lời/unduck, nền–tiền cảnh, tai nghe, giảm chuyển động; ghi kết quả và bằng chứng từng mục theo HUB.

## Cần làm rõ khi duyệt prototype

- Hai dáng cá nên là hai tùy chọn trong cùng thẻ In4Up (đề xuất) hay hai nhân vật độc lập?
- Xác định chính xác ba ảnh tóc sen định gộp; kiểm có đủ ảnh nguồn và có đúng cùng nhân vật không.
- Chủ dự án muốn ưu tiên hội thoại AI có mic hai chiều hay trước hết giao diện + gõ chữ? Cả hai vẫn là cùng màn, chỉ khác phạm vi kết nối giai đoạn đầu.
- Nếu HUB có thư mới hơn THU-02, cần đường dẫn hoặc nội dung để đối chiếu; không coi bản mirror cũ là lời nhắn mới nhất.

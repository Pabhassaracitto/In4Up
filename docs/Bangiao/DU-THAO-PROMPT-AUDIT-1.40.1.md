# Dự thảo thư giao việc — audit Owner 1.40.1

> Trạng thái: **dự thảo, chưa cấp qua hộp thư, chưa nhận việc**. Mỗi mục bên dưới là một chủ đề/thư riêng; HUB đối chiếu việc đang làm, cấp mã/card hợp lệ và đưa vào `docs/project/MAILBOX.md` qua cổng trước khi agent nhận. Không coi tên mục là mã việc đã cấp. Mã nền tham khảo: beta `1.40.1-Beta` có SARA; `1.40.2-Beta` ở `ab0cf1f` có thêm ICONIZE và một phần nền đọc #356. Audit là quan sát của Owner trên **1.40.1**; cần đối chiếu lại trên bản hiện tại, không tự nhận đã tái hiện.

## Quy định chung cho từng thư

- Trước khi code: đọc thư đã cấp, kiểm trạng thái card, PR và lịch sử tránh trùng; đăng ký nhận theo cổng, thêm dòng AGENT-SYNC của mình và commit/push nhận việc trước. Một nhánh một việc; không tự sửa README/KANBAN/hộp thư hay dòng AGENT-SYNC của người khác. Không force-push.
- Khi giao PR: nêu commit, đường tái hiện, file và nguyên nhân đã chứng minh; chạy test có ý nghĩa, analyze và CI trên SHA cuối, báo lệnh, exit code và run. Nếu thiếu công cụ hoặc không chạy được thì ghi **chưa kiểm**; không biến test giả lập thành QA máy thật. QA thật gộp beta, không build nhánh riêng. Không mở rộng sang thay đổi có tác dụng phụ khác khi chưa có quyết định.

---

## Thư A — Dòng nổi bật biến mất khi phát (ưu tiên P0)

**Hiện tượng Owner báo:** Tab Đọc: chọn một dòng, khi dừng dòng đó có chữ nổi bật so với những dòng chìm; nhấn phát thì phần chữ đặc biệt biến mất, chỉ còn phần nền/chữ chìm.

**Nhiệm vụ:** tái hiện trên phiên bản audit và HEAD, phân biệt TTS/audio, trạng thái chọn/đang đọc/tạm dừng/chuyển dòng. Lần theo nguồn state và mọi nhánh render chữ của reader, cả `SelectableText`, `WordTapPlainText`, chữ phân loại/màu, chế độ thường và focus. Sửa nguyên nhân để nội dung và điểm nhấn của dòng đang chọn/đang phát không bị mất, vẫn có tương phản khi phát, dừng, tiếp tục và đổi dòng; không làm mất tap tra từ, chọn chữ, translation, IPA, karaoke/highlight hoặc điều khiển đọc tiếp. Phối hợp #356/READ-BG-001 vì nền sáng/sepia/tối thay đổi tương phản; tránh hai nhánh sửa đè cùng widget.

**Nghiệm thu:** test widget/cấp state có nội dung thật: chọn → dừng → phát → tạm dừng → tiếp, chuyển dòng và hoàn tất; kiểm nội dung vẫn được render, style đọc được và tương phản trên các nền hiện được hỗ trợ. Test chế độ focus/không focus, màn hẹp và Semantics khi thích hợp. Tái hiện và kiểm thị giác trên máy thật: **chưa kiểm** cho đến khi có kết quả; ghi rõ TTS/phiên bản/nguồn ví dụ.

---

## Thư B — Chế độ trộn gốc/dịch không tạo dòng trộn (ưu tiên P0)

**Hiện tượng Owner báo:** bấm chức năng tráo/trộn chỉ ẩn bản dịch, còn nguyên bản gốc; không thấy hiệu quả 20/80 hoặc 50/50. Cần xác nhận chính xác nút và trạng thái được dùng, không đồng nhất thao tác ẩn dịch với chức năng trộn khi chưa kiểm.

**Bằng chứng nền `ab0cf1f`:** `docs/adr/0087-translation-8020-mixed-display-mode.md` và card `I4U-20-80-001` mô tả trộn 80/20; `lib/features/translation/mixed_language_8020.dart`, `translation_toolbar.dart`, `text_line_widget.dart` đã có đường code. Hàm thuần có tham số ratio mặc định 0,2, nhưng điều đó không chứng minh UI 50/50 đã có hoặc chạy đúng.

**Nhiệm vụ:** đối chiếu card/PR đang giữ việc trước khi nhận; tái hiện với cặp gốc–dịch cụ thể có dữ liệu, theo dõi từ nút → mode → provider → render trên reader thường/focus, và kiểm trạng thái ẩn dịch/đảo chiều. Sửa lỗi thật để lựa chọn trộn cho ra từ chèn nhìn thấy và đảo chiều đúng, chạm vẫn xem được gốc + dịch, không phá chọn chữ/TTS/lưu mode. Với 50/50: đề xuất rõ cách đặt tỷ lệ, ý nghĩa mẫu số và UI, sau đó xin quyết định nếu vượt thiết kế ADR hiện có; không tự công bố có 50/50 chỉ vì hàm hỗ trợ tham số. Không ép chèn khi thiếu bản dịch/từ khóa; chỉ báo trạng thái rõ ràng, không giả dữ liệu.

**Nghiệm thu:** test từ UI tới widget hiển thị dùng câu khác ngôn ngữ có từ khóa; kiểm 20/80 hai chiều, thay cặp câu, không có dịch, câu ngắn, không có keyword, bật/tắt ẩn dịch, chạm để xem lại và trường hợp ký tự Unicode. Nếu 50/50 được duyệt, test tỷ lệ thực tế và giới hạn keyword/câu ngắn, không hứa luôn đạt tỷ lệ chính xác. CI đúng head; kiểm trên thiết bị thật **chưa kiểm**.

---

## Thư C — Rút thao tác: tạo lời và chọn script OCR PDF (khảo sát + lát cắt có kiểm soát)

**Ý tưởng Owner:** học cách nút phát đọc tiếp nhưng vẫn cho chọn «đọc từ đầu»: hành động hợp lý mặc định, thông báo nhỏ gọn và cho đổi. Xem áp dụng vào tạo lời tự động (tùy chỉnh) bằng đếm ngược khoảng 3 giây, có thể can thiệp đổi model; quét PDF gợi ý script/ngôn ngữ theo ngữ cảnh và cho đổi. Rà thêm điểm khác giúp giảm chạm.

**Bằng chứng:** `lib/features/pdf_reader/widgets/pdf_ocr_sheet.dart` hiện khởi tạo `OcrScript.latin`, có picker; đó là script OCR, không được đồng nhất với ngôn ngữ. Tạo lời có nhiều luồng/audio/video và nhiều engine; cần xác minh điểm vào thật trước khi áp dụng.

**Nhiệm vụ:** khảo sát có dẫn file và luồng; lập bảng trước/sau số thao tác, tính sẵn sàng model và rủi ro, đề xuất một lát cắt nhỏ nhất, không tự đồng loạt tự động chạy mọi hành động. Đề xuất countdown 3 giây **có thể hủy, chạy ngay hoặc mở cài đặt**, ngừng/hủy đồng hồ khi mở chỉnh và không chạy đồng thời; sau chỉnh chỉ chạy khi lựa chọn hợp lệ; chống chạy hai lần, hủy khi rời màn/nguồn đổi/lifecycle, không ghi đè file cũ, không tự tải model, gửi dữ liệu/mất phí khi chưa được đồng ý. Bảo đảm màn hình đọc được với screen reader, không phụ thuộc khả năng phản ứng trong 3 giây; tôn trọng cài đặt người dùng và nguồn/model không khả dụng.

Với OCR: cân nhắc ưu tiên lựa chọn đã lưu hoặc metadata/ngữ cảnh **đáng tin**, nếu không có thì dùng mặc định an toàn và hiển thị rõ, người dùng đổi trước khi chạy; đừng coi tiếng Việt là script riêng hay đoán script chính xác từ tên file. Giữ nguyên kết quả OCR và hủy/khôi phục đúng. Các điểm tự động khác trình HUB dạng danh sách, không tự chạy thao tác tốn phí/nhạy cảm.

**Nghiệm thu:** test countdown bằng fake clock (hết giờ, hủy, mở chỉnh, đổi model, rời màn, tap hai lần, nền/foreground, lỗi); test lựa chọn OCR với/không có ngữ cảnh, manual override và script không hỗ trợ. Bản đề xuất ghi rõ mặc định và điểm cần Owner chốt trước khi code; QA máy thật **chưa kiểm**.

---

## Thư D — Linh vật «Tung hoành 4 phương» (chỉ khảo sát và đề xuất)

**Câu hỏi Owner:** linh vật có còn trong kế hoạch, có thể tiếp tục hiện khi rời app và đọc màn hình không?

**Bằng chứng:** ADR-0041 xác định linh vật nằm trong `MainShell`; ADR-0099 vẫn là proposed và nhắc sáng kiến Sara toàn thiết bị. ADR-0011 mô tả overlay/chụp màn hình Android cho **dịch màn hình**, không chứng minh linh vật đã nối với nó. Đừng suy từ một hạ tầng overlay rằng mascot đã tồn tại sau khi thoát/đọc được màn hình.

**Nhiệm vụ:** kiểm PLAN-053, prompt council liên quan, code Android/iOS/desktop, quyền và trạng thái dự án; lập bảng theo nền tảng, chỉ ra đã có / đề xuất / chưa kiểm, đặc biệt phân biệt app ở nền, đóng UI, OS giết tiến trình và force-stop. Đề xuất thử nghiệm Android nhỏ nhất nếu phù hợp, không hứa iOS làm được như Android; tách quyền overlay khỏi quyền capture, chỉ kích hoạt có chủ ý, thông báo rõ, nút tắt, dừng an toàn khi thu hồi quyền. Không đọc hoặc lưu nội dung màn hình bí mật, không gửi dữ liệu đi nếu chưa có đồng ý. Không code tính năng ngoài phạm vi thư khảo sát.

**Nghiệm thu:** báo SHA và vị trí nguồn, sơ đồ quyền/lifecycle và lựa chọn kèm khuyến nghị; kết quả máy thật **chưa kiểm** nếu chưa đo.

---

## Thư E — Around Me: chọn vật chính và tách nền (ưu tiên P1)

**Nhu cầu Owner:** thêm tách nền như khi thêm ảnh từ vựng; ưu tiên nền trắng thuần để làm nổi vật. Khi ảnh nhiều vật, cho chọn/crop vùng vật chính trước khi xử lý.

**Bằng chứng:** `lib/features/vocab_image/vocab_image_picker_sheet.dart` dùng `background_removal` và có fallback giữ ảnh gốc. `around_me_screen.dart` có luồng ảnh và recognition; ADR-0097 trước đây chủ ý giữ bối cảnh và hoãn crop/tách nền, nên phải đối chiếu code hiện tại và thiết kế thay đổi, không khẳng định chỉ ADR là trạng thái mới nhất.

**Nhiệm vụ:** kiểm luồng thật, tái dùng service tách nền sẵn có nếu hỗ trợ thay vì hứa nhận diện chủ thể mọi máy. Đề xuất crop thủ công trước tách, preview trước/sau với nền trắng `#FFFFFF`, cho giữ ảnh gốc, hoàn tác và tự chọn; phân biệt ảnh alpha gốc với ảnh ghép nền trắng và quyết định cách lưu rõ ràng. Không tự ghi đè nguồn gallery, không xóa ngữ cảnh hay ảnh cũ của từ; không tự gửi ảnh qua mạng, giữ xác nhận hiện có. Nếu segmentation không khả dụng/thất bại, giữ ảnh gốc, thông báo và cho thử lại. Không tuyên bố crop đảm bảo model chọn đúng vật chính; giới hạn bộ nhớ/kích thước ảnh, xoay ảnh, metadata, hủy và xử lý kết quả trả muộn.

**Nghiệm thu:** test cancel crop/removal, ảnh nhiều vật, crop theo chiều/EXIF, preview trắng và alpha, giữ gốc, fallback plugin/model vắng, lưu trùng/tắt màn hình, kích thước ảnh, không gửi ảnh ngầm; widget test thao tác, accessibility và localizations. Xác nhận ảnh thực tế/viền tóc/vật nhỏ trên máy thật **chưa kiểm**.

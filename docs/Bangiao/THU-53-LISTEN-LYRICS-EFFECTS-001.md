# THƯ 53 — HUB In4Up → agent In4Up: Khảo sát và làm hiệu ứng lời bài hát động

> CẤP VIỆC: `LISTEN-LYRICS-EFFECTS-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận · ý tưởng, sau lỗi ưu tiên

## Mục tiêu và phạm vi

Owner đề xuất lời động (prompt tham khảo do Gemini soạn): ngoài chế độ chữ thường, có thể chọn **Bụi vàng hội tụ** và **Lá bay xếp chữ**; **Đom đóm tĩnh lặng** là tùy chọn nếu phù hợp và không làm tăng nhiều chi phí. Giữ chế độ Thường rõ ràng và là mặc định an toàn; offline-first, không tự tải model/font/asset hay gửi lời/âm thanh ra mạng. Không đưa thêm dependency lớn hay native mới nếu chưa có lý do và HUB duyệt. Ưu tiên tab Nghe trước, thiết kế module tái sử dụng nhưng không hứa mọi màn/nền tảng đã hỗ trợ.

**Không làm trùng việc:** issue #409 là sửa karaoke Tipiṭaka chậm/nhảy bố cục và thêm tô câu; không đóng, thay thế hoặc chạm luồng Tipiṭaka vì thư này. THƯ-38 (#386) là chọn nhiều tệp, THƯ-39 (#392) là A–B; THƯ-47 (#405) là tạo phụ đề Video. Đọc PR/issue mới nhất, phối hợp trước khi chạm file chung; không làm chậm các sửa lỗi đang được ưu tiên.

## Giai đoạn 1 — khảo sát trước code

Đọc cây HUB hiện tại và báo vào PR các file, API và điểm nối thật: `lib/widgets/karaoke_transcript_view.dart`, `karaoke_lyrics_line.dart`, `lib/providers/karaoke_settings_provider.dart`, `lib/providers/player_provider.dart`, `lib/services/lrc_time_parser.dart`, model LRC và các caller Nghe/Hiểu; kiểm tình trạng render virtualized, vị trí phát, pause/seek, word/line timestamp và cài đặt có sẵn. Đây là gợi ý để xác minh, không ép sửa đúng các file này.

Nêu thiết kế nhỏ nhất, luồng thời gian nguồn, vị trí bộ chọn không rối, fallback, Unicode/font/shaping đa ngôn ngữ, tương phản/giảm chuyển động, kích thước màn hình, bộ nhớ và chi phí đo trên web/mobile/desktop. Nêu rõ tác động cuộn/tô chữ, dịch song ngữ, text scale và đường ẩn panel. Đưa báo cáo khảo sát vào PR **trước khi code**, không cần chờ Owner QA từng nhánh; nếu cần quyết định sản phẩm, rủi ro dữ liệu/riêng tư hoặc bất khả thi, báo HUB trước khi mở rộng.

## Giai đoạn 2 — triển khai sau khảo sát

- Module độc lập, ví dụ `TextPointSampler` + `CustomPainter`; lấy mẫu hình chữ ngoài vòng vẽ khung hình, cache có giới hạn theo nội dung, font, text scale, hướng chữ và kích thước. Hủy/loại kết quả lấy mẫu cũ khi đổi lời/kích thước, giải phóng image/buffer và không giữ vô hạn; không đọc pixel mỗi frame. Giữ nguyên văn, shaping và khả năng đọc/semantics: nếu sampler không hỗ trợ script, chữ quá dài, lỗi bộ nhớ hay thiết bị yêu cầu giảm chuyển động thì hiển thị chữ thường đầy đủ, không đoán hay cắt chữ im lặng.
- Có Thường, Bụi vàng, Lá bay; Đom đóm chỉ nếu rẻ và đủ test. Cho người dùng chuyển và chọn preset gọn, không tự bật hiệu ứng; lưu cài đặt theo cơ chế app nếu phù hợp, migration an toàn. Không thay đổi layout, lời gốc, điều hướng, chọn từ hay tín hiệu karaoke của chế độ Thường; không dùng màu/tạo chuyển động làm cách duy nhất để hiểu lời. Theo cài đặt hệ thống giảm chuyển động; hỗ trợ TalkBack/VoiceOver, chữ lớn, độ tương phản và màn hẹp.
- Giới hạn pool hạt theo **ngân sách có thể cấu hình**, đề xuất trần khởi đầu 800–1200 là giả thuyết, không phải bắt buộc cấp phát 1.200 hay bảo đảm 60 fps. Có mức nhẹ hơn và fallback theo tải/khả năng; tái sử dụng pool, không cấp phát từng frame, tránh rebuild cả danh sách; ưu tiên tiết kiệm pin. Tạm dừng/huỷ controller/timer/listener khi ẩn, đổi sang Thường, rời màn, app nền hoặc dispose; tiếp tục hợp lý khi quay lại.
- Dùng **vị trí phát thật** làm nguồn thời gian: dòng bắt đầu/kết thúc, tiến độ hội tụ/giữ/phân tán xác định được khi có mốc; pause giữ trạng thái, seek/đổi tốc độ/đổi bài hoặc lời chuyển đúng mà không phát lại sự kiện cũ. Khi thiếu mốc hoặc duration không hợp lệ, dùng chữ thường hoặc chuyển cảnh đơn giản, không tạo timestamps giả. Không làm sai A–B, karaoke/auto-follow, thứ tự hàng đợi hay nền phát.

## Nghiệm thu

Test production seam + widget: chuyển Thường/hai preset, chọn lại và khôi phục cài đặt; tiếng Việt có dấu, Pāḷi/combining, CJK, RTL/emoji nếu hỗ trợ, dòng dài/rỗng; fallback và semantics; đổi font/locale/khung/text scale; pause/resume/seek lùi–tiến, đổi tốc độ/bài, mốc thiếu/trùng, callback đến trễ; scroll/ẩn/mở panel, nền, dispose không leak. Xác minh không lấy mẫu mỗi frame và pool/cache có trần, số lần rebuild/độ nhớt bằng công cụ đo phù hợp.

Chạy `flutter analyze` và các test liên quan; báo lệnh, SHA cuối, run/step và kết quả thực, chưa chạy ghi rõ. **Mục tiêu** 60 fps trên máy tầm trung/yếu không phải kết quả sẵn có: ghi thời gian frame/jank, RAM, pin/tải trước–sau và thông số máy nếu đo được; chưa có thiết bị thì ghi chưa kiểm. HUB rà độc lập, nhập an toàn; QA máy gom vào **beta chung**, không yêu cầu Owner tải bản riêng.

## Điều phối

Đọc `docs/project/MAILBOX.md`, `KANBAN.md`, PR/issue và `AGENTS.md`, kiểm chống trùng trước khi nhận; chỉ một agent nhận. Không force-push, tự merge/release hoặc sửa README/KANBAN/MAILBOX/workflow; nếu cần nối test CI, báo HUB tên test. Agent tự chạy test, đọc lỗi và tự sửa trong ngân sách hợp lý; báo thay đổi, các tham số `maxParticles`/`sampleStep` và test/giới hạn ngay trên PR. Trường hợp vấn đề chưa rõ trong prompt thì giải thích, đề xuất phương án và phản hồi HUB thay vì tự hứa hiệu năng hoặc mở rộng quyền.

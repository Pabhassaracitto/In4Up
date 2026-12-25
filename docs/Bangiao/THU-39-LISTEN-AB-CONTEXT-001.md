# THƯ 39 — HUB In4Up → agent In4Up: Lặp A–B tự chọn câu hoặc khoảng

> CẤP VIỆC: `LISTEN-AB-CONTEXT-001`
> TRẠNG THÁI: 🔨 đã nhập PR #392 tại `997501c` — chờ QA Android thật

## Mục tiêu và bằng chứng
Owner đồng ý quy ước chuyển A–B tiếp theo theo ngữ cảnh: mặc định **Tự động**, có mốc câu đồng bộ dùng được thì đi câu tiếp; không có mốc dùng được (kể cả văn bản thuần chưa có thời gian) thì đi khoảng tiếp bằng độ dài B−A. Người dùng phản ánh hiện nay dù đã có lời vẫn chỉ chuyển theo khoảng. Rà/tái hiện production trước khi kết luận nguyên nhân; không giả định mọi bản/nguồn đều hỏng.

Điểm bắt đầu trên HUB: `lib/models/loop_advance.dart` (`computeNextLoopRegion`, `loopRegionAlignsWithLines`), `lib/widgets/ab_loop_controls.dart` (`_advanceToNextSentence` và nhãn), `lib/providers/player/player_loop_mixin.dart`, player/UnderstandProvider và `test/models/loop_advance_test.dart`. Hiện code có nhánh theo dòng nhưng bắt A hoặc B trùng timestamp trong sai số 50 ms; A/B đặt trong câu mà không chạm biên có thể rơi về khoảng dù có lời. Đây là bằng chứng static, không thay test luồng chạy; đối chiếu bản beta và mọi nguồn lặp thực tế.

## Hành vi Owner đã duyệt
- Mặc định **Tự động**: với phụ đề/câu có timestamp hợp lệ thuộc đúng bài đang phát, xác định câu tương ứng với vùng A–B/đang nghe rồi đi sang câu kế tiếp theo mốc câu; không đòi A hoặc B trùng biên trong 50 ms. Dữ liệu không đủ an toàn để xác định câu ⇒ báo rõ và đi theo khoảng B−A, không bịa mốc. Với câu cuối đã nhận diện được mà không có câu tiếp, giữ nguyên vùng và báo đã đến câu cuối, không lặng lẽ đổi sang khoảng.
- Không có mốc câu hợp lệ: A mới = B cũ, B mới = A mới + độ dài A–B cũ; xử lý cận cuối file rõ ràng, không vượt thời lượng và không tạo đoạn 0. Không tùy tiện thay đổi độ dài chỉ vì đoạn dài; nếu giới hạn kỹ thuật hiện có cần giữ thì công khai và báo UI.
- Hiện rõ hành vi **Theo câu** hoặc **Theo khoảng**, có lựa chọn thủ công **Tự động / Theo câu / Theo khoảng**, giữ lựa chọn ổn định trong phiên nghe. Khi người dùng chọn Theo câu nhưng không có dữ liệu hợp lệ, vô hiệu hóa hoặc báo rõ; không âm thầm giả vờ theo câu. Không tự áp đặt lưu vĩnh viễn qua khởi động lại nếu chưa có thỏa thuận.
- Lời có đồng bộ xuất hiện giữa phiên: thông báo ngắn và áp dụng quy tắc mới từ lần bấm tiếp, không tự seek, ngắt phát hay thay vùng A–B đang lặp. Lời được đổi/xóa/thuộc bài khác cũng không khiến phiên cũ ghi đè bài mới.
- Bảo toàn lặp bài/danh sách THƯ-18, lặp số lần, khoảng nghỉ, phát nền, queue và điều khiển hiện có. Không biến văn bản chưa đồng bộ thành timestamp giả; không thay đổi phụ đề hoặc ghi đè dữ liệu gốc. Ưu tiên sửa lỗi trước ý tưởng mới.

## Nghiệm thu
- Test fail-trước/pass-sau qua **đường player + UI production**, không chỉ hàm thuần: A/B nằm trọn giữa câu với mốc hợp lệ → câu kế tiếp; A/B đúng biên và lệch biên; không lời/text thuần → đúng B−A; dòng cuối/cận cuối bài; mốc lặp, sai thứ tự, âm, chồng và ngoài thời lượng; pause/gap; đổi bài, thêm/xóa lời khi phát; ba lựa chọn và nhãn phù hợp thực tế. Xác minh không nhiễm transcript của bài khác; test race callback và độ dài gần cuối.
- Test các bộ lặp/queue/notification và widget/khả năng tiếp cận ở màn hẹp, text lớn, i18n. Ghi lệnh, SHA và CI thực trên cây hợp; test giả không thay QA máy thật. QA Android với file có lời mốc thời gian và file không lời, thay lời giữa phiên; chưa kiểm thì ghi rõ.

## Điều phối và bàn giao
- THƯ-38 `LISTEN-MULTI-FILE-001` / PR #386 đang chạm tab Nghe và playlist: thông báo agent, phối hợp để không trùng/ghi đè, không tự sửa lane đó. Đối chiếu THƯ-18/#362 đã nhập. Không chặn việc độc lập chỉ vì QA của phần khác.
- Kiểm `tool/hop_thu.py --trang-thai`, PR mở và Git log chống trùng; nhận theo `docs/project/MAILBOX.md`, chạy `tool/hop_thu.py --kiem-thu --tep` và khai AGENT-SYNC trên nhánh session thật. Không sửa README/KANBAN/mailbox hoặc dòng người khác; không force-push. Gửi PR, nêu thực trạng, phạm vi, test, phần còn mở; không tự phát hành beta.

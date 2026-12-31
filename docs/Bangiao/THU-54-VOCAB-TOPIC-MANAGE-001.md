# THƯ 54 — HUB In4Up → agent In4Up: Quản lý xóa và gộp chủ đề Wordlist an toàn

> CẤP VIỆC: `VOCAB-TOPIC-MANAGE-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận · sau lỗi ưu tiên

## Bối cảnh và khảo sát bắt buộc

Owner muốn xóa/gộp chủ đề. THƯ-34 (#385, đã nhập `314b5522`) đã có chọn tất cả/một/nhiều chủ đề để ôn Wordlist và Vườn Nhớ; bộ lọc chỉ giữ trong phiên, không mặc định lưu sau khởi động lại. THƯ-35 (#397) học trước kiểm tra còn mở, THƯ-36 (#388) liên kết ngữ cảnh đang sửa cùng khu vực, THƯ-52 (#415) lưu từ Tipiṭaka; rà SHA/PR mới nhất và phối hợp, không nhân đôi hay phá luồng đang làm.

Khảo sát trên HUB: `VocabularyProvider.allTopics` lấy hợp nhãn từ `WordEntry.topics` và `_customTopics`; `removeCustomTopic` chỉ xóa mục tự tạo trong metadata, không xóa nhãn trên từ nên tên vẫn hiện nếu còn từ dùng. `WordEntry.removeTopic` chỉ gỡ nhãn từng từ. Chưa thấy thao tác gộp toàn chủ đề. Kiểm lại code production, lưu trữ Hive, `WordEntry.topic` cũ/tags đa chủ đề, Wordlist, ReviewTab, Vườn Nhớ, đồng bộ/backup/restore và remote client cũ; báo luồng/thứ tự cập nhật và rủi ro trên PR trước khi sửa. Không khẳng định đồng bộ hay rollback an toàn chỉ nhờ UI.

## Phạm vi và an toàn

- Cho xem danh sách chủ đề, số từ chịu tác động; chọn **xóa chủ đề** hoặc **gộp chủ đề nguồn vào chủ đề đích**, xác nhận rõ trước khi ghi, hỗ trợ hủy. Đề xuất mặc định an toàn: xóa nghĩa là gỡ nhãn chủ đề khỏi các từ và metadata tương ứng, **không xóa từ**; gộp nghĩa là thay nhãn nguồn bằng nhãn đích, hợp nhãn khi một từ đã có cả hai, không tạo trùng. Không tự xóa từ, nghĩa, ví dụ, ngữ cảnh, ảnh, ngôn ngữ, thời gian học hay lịch sử SRS. Nếu chưa thể bảo đảm semantics hoặc đụng dữ liệu người dùng theo cách khó phục hồi, báo HUB duyệt thiết kế trước code/ghi thật; không phỏng đoán ý Owner.
- Giữ các chủ đề khác và thứ tự/chủ đề chính `topic` tương thích cũ; xử lý nhãn rỗng, từ đa chủ đề, chủ đề tự tạo không có từ, trùng tên chính xác và chữ hoa/thường/Unicode. Không tự gộp tên gần giống hoặc hai ngôn ngữ; chỉ gộp khi người dùng chọn đích và xem trước. Không reset phạm vi ôn hoặc tiến độ ngoài tác động được thông báo; cập nhật bộ lọc hợp lý khi chủ đề đang chọn bị xóa/gộp.
- Dữ liệu giả độc lập trong test; **không sửa/xóa dữ liệu Dropbox hay dữ liệu người dùng để thử**. Chứng minh quy trình an toàn khi lỗi giữa lô, hủy, app bị kill/restart và thao tác trùng/đồng thời; có khôi phục/rollback bền vững hoặc fail-closed theo thiết kế HUB duyệt. Rà đồng bộ nhiều thiết bị, client cũ, offline/retry và backup/restore; không khẳng định an toàn liên thiết bị nếu chưa có bằng chứng. Không đổi format/migration phá tương thích hoặc cấu hình sync ngầm.

## Nghiệm thu

Test service thật + widget/hàng ôn: xem trước và hủy, xóa chủ đề rỗng/đang dùng, gộp vào mới/có sẵn/cùng tên, trùng/đa ngôn ngữ/multi-topic, id/ảnh/nghĩa/ngữ cảnh/lịch SRS nguyên vẹn, phạm vi ôn và kết quả chấm, restart, sync/offline/restore, failure injection từng bước và hoàn tác/khôi phục nếu cam kết. Kiểm i18n, TalkBack, chữ lớn và màn hẹp. Không thay thuật toán SRS hay xóa dữ liệu gốc.

Chạy analyze + test thực; PR nêu SHA, lệnh/run, kết quả và phần chưa kiểm. HUB rà độc lập, QA thiết bị gộp beta. Agent tự kiểm/sửa trong ngân sách hợp lý; không sửa README/KANBAN/MAILBOX/workflow, force-push, tự merge hay release. Khi có rủi ro dữ liệu, thiếu quyết định sản phẩm, thiếu thiết bị cần thiết hoặc blocker đã thử mà chưa qua, báo HUB thay vì giả định.

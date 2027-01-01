# THƯ 52 — HUB In4Up → agent In4Up: Chạm tra từ Tipiṭaka và thêm Wordlist

> CẤP VIỆC: `TIPI-TAP-WORDLIST-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận; sau lỗi xóa THƯ-51

## Yêu cầu và kiểm kê trước khi code
Owner muốn ngay trong nội dung Tipiṭaka **chạm tra từ và thêm từ vào Wordlist**, giữ ngữ cảnh/nguồn, dùng được với Pāḷi và bản dịch. Theo dõi #413; không nhầm với bong bóng Android THƯ-50 #411, cũng không làm lại tùy tiện các luồng liên quan THƯ-29/THƯ-36 #388.

HUB hiện có `_onPaliSelection` mở sheet lưu Worklist / tra DPD và `_saveSelection` qua `TipitakaWorklistService.saveSelection` kèm đoạn, offset, ngôn ngữ/ngữ cảnh; study mode có chạm đánh giá độ khó. **Không suy rằng đã đáp ứng**: kiểm luồng thực ở Pāḷi, bản dịch, chế độ reader, ngôn ngữ, kết nối kho Wordlist/Worklist, dữ liệu nguồn và tương tác gõ/chọn/đọc. Tận dụng kiến trúc hiện có, nêu chính xác khoảng thiếu, không tạo kho trùng.

## Việc cần làm
- Từ reader, chạm từ mở tra cứu dễ tìm, nhanh, vẫn chọn cụm được; hỗ trợ Pāḷi và các ngôn ngữ bản dịch thực có, Unicode/ranh giới từ, chữ lớn, TalkBack, cuộn, chọn chữ, karaoke và chế độ học. Không làm hỏng hành vi tương tác cũ.
- Dùng nguồn đã cài phù hợp ngôn ngữ: DPD cho Pāḷi và nguồn từ điển sẵn có phù hợp cho ngôn ngữ khác. Không tự đoán nghĩa/ngôn ngữ, không hứa có nguồn mọi thứ tiếng; thiếu nguồn, lỗi và không thấy từ thì nói rõ, vẫn có thể chủ động lưu. Nguồn offline hoạt động offline; không tự tải model/từ điển, gửi nội dung lên mạng hay truy cập clipboard.
- Nút **thêm vào Wordlist thực tế** do người dùng chủ động; cho thấy kết quả và từ có thể tìm lại. Lưu từ gốc, ngôn ngữ, câu/đoạn, sách/trích dẫn/vị trí phù hợp cùng mô hình chung; xử lý trùng không tự xóa/ghi đè nghĩa hay dữ liệu hiện có, giữ ngữ cảnh khi hợp nhất. Lỗi phải báo đúng, hủy không ghi. Đừng giả lập thành công hoặc chỉ lưu vào kho khác không hiện Wordlist.

## Nghiệm thu
Test widget/service hành vi cho Pāḷi và bản dịch, Unicode/chọn cụm, đúng nguồn/ngôn ngữ, có/thiếu từ điển/không tìm thấy/lỗi/offline, lưu mới/trùng/lỗi/hủy, tìm thấy trong Wordlist, ngữ cảnh/trích dẫn/vị trí, cuộn/chọn chữ/karaoke và accessibility. Test thực chạy CI SHA cuối; source-scan không thay hành vi. Ghi rõ Android thật/chế độ/ngôn ngữ chưa QA.

## Điều phối
Đọc AGENTS.md, MAILBOX/KANBAN, issue #413, THƯ-29, THƯ-36/#388, THƯ-50/#411 và PR/histories liên quan, lấy HUB mới. Phối hợp file reader/Wordlist; nếu đang bị agent khác sửa, tránh code song song hoặc thống nhất ranh giới; không thay phạm vi #408/#409/#410/#412. Không sửa README/KANBAN/MAILBOX/workflow/version; cần CI báo HUB tên test. Không force-push, tự merge hay release. Báo SHA, test thực chạy/chưa chạy và QA máy.

Nhận việc qua `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-52-TIPI-TAP-WORDLIST-001.md`, rồi `--nhan TIPI-TAP-WORDLIST-001` với nhánh session thực; ghi AGENT-SYNC và mở PR sớm.

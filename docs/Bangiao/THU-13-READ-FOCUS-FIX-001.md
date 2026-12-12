# THƯ 13 — HUB In4Up → agent In4Up: Sửa dòng nổi bật biến mất khi phát (audit 1.40.1)

> CẤP VIỆC: `READ-FOCUS-FIX-001`
> TRẠNG THÁI: 📋 proposed — chưa nhận · P0

**Hiện tượng Owner báo:** Tab Đọc: chọn một dòng, khi dừng dòng đó có chữ nổi bật so với những dòng chìm; nhấn phát thì phần chữ đặc biệt biến mất, chỉ còn phần nền/chữ chìm.

**Nhiệm vụ:** tái hiện trên phiên bản audit và HEAD, phân biệt TTS/audio, trạng thái chọn/đang đọc/tạm dừng/chuyển dòng. Lần theo nguồn state và mọi nhánh render chữ của reader, cả `SelectableText`, `WordTapPlainText`, chữ phân loại/màu, chế độ thường và focus. Sửa nguyên nhân để nội dung và điểm nhấn của dòng đang chọn/đang phát không bị mất, vẫn có tương phản khi phát, dừng, tiếp tục và đổi dòng; không làm mất tap tra từ, chọn chữ, translation, IPA, karaoke/highlight hoặc điều khiển đọc tiếp. Phối hợp #356/READ-BG-001 vì nền sáng/sepia/tối thay đổi tương phản; tránh hai nhánh sửa đè cùng widget.

**Nghiệm thu:** test widget/cấp state có nội dung thật: chọn → dừng → phát → tạm dừng → tiếp, chuyển dòng và hoàn tất; kiểm nội dung vẫn được render, style đọc được và tương phản trên các nền hiện được hỗ trợ. Test chế độ focus/không focus, màn hẹp và Semantics khi thích hợp. Tái hiện và kiểm thị giác trên máy thật: **chưa kiểm** cho đến khi có kết quả; ghi rõ TTS/phiên bản/nguồn ví dụ.

## Nhận việc và nguyên tắc chung

Trước khi code, kiểm ba lớp chống trùng: trạng thái card trong `tool/hop_thu.py --trang-thai`, PR mở và lịch sử Git; nếu đã có người làm/đã land thì báo HUB, không nhận trùng. Chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-13-READ-FOCUS-FIX-001.md`, tiếp đến `python3 tool/hop_thu.py --nhan READ-FOCUS-FIX-001 --nhanh` với nhánh session thật. Thêm dòng AGENT-SYNC của mình, commit và push dấu nhận trước khi code; mở PR sớm và khai đúng mã/nhánh. Không sửa README, KANBAN, mailbox hoặc dòng AGENT-SYNC của người khác; không force-push. Một nhánh một việc.

Báo lệnh, exit code, SHA cuối và CI; môi trường thiếu công cụ hoặc thiết bị thì ghi **chưa kiểm**. Không build nhánh riêng để QA: gộp vào beta. Khi giao cần test liên quan và tránh thay đổi chức năng không thuộc thư.

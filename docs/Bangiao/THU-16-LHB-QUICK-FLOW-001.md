# THƯ 16 — HUB In4Up → agent In4Up: Khảo sát rút thao tác tạo lời và OCR (audit 1.40.1)

> CẤP VIỆC: `LHB-QUICK-FLOW-001`
> TRẠNG THÁI: 📋 proposed — chưa nhận · P1

**Ý tưởng Owner:** học cách nút phát đọc tiếp nhưng vẫn cho chọn «đọc từ đầu»: hành động hợp lý mặc định, thông báo nhỏ gọn và cho đổi. Xem áp dụng vào tạo lời tự động (tùy chỉnh) bằng đếm ngược khoảng 3 giây, có thể can thiệp đổi model; quét PDF gợi ý script/ngôn ngữ theo ngữ cảnh và cho đổi. Rà thêm điểm khác giúp giảm chạm.

**Bằng chứng:** `lib/features/pdf_reader/widgets/pdf_ocr_sheet.dart` hiện khởi tạo `OcrScript.latin`, có picker; đó là script OCR, không được đồng nhất với ngôn ngữ. Tạo lời có nhiều luồng/audio/video và nhiều engine; cần xác minh điểm vào thật trước khi áp dụng.

**Nhiệm vụ:** khảo sát có dẫn file và luồng; lập bảng trước/sau số thao tác, tính sẵn sàng model và rủi ro, đề xuất một lát cắt nhỏ nhất, không tự đồng loạt tự động chạy mọi hành động. Đề xuất countdown 3 giây **có thể hủy, chạy ngay hoặc mở cài đặt**, ngừng/hủy đồng hồ khi mở chỉnh và không chạy đồng thời; sau chỉnh chỉ chạy khi lựa chọn hợp lệ; chống chạy hai lần, hủy khi rời màn/nguồn đổi/lifecycle, không ghi đè file cũ, không tự tải model, gửi dữ liệu/mất phí khi chưa được đồng ý. Bảo đảm màn hình đọc được với screen reader, không phụ thuộc khả năng phản ứng trong 3 giây; tôn trọng cài đặt người dùng và nguồn/model không khả dụng.

Với OCR: cân nhắc ưu tiên lựa chọn đã lưu hoặc metadata/ngữ cảnh **đáng tin**, nếu không có thì dùng mặc định an toàn và hiển thị rõ, người dùng đổi trước khi chạy; đừng coi tiếng Việt là script riêng hay đoán script chính xác từ tên file. Giữ nguyên kết quả OCR và hủy/khôi phục đúng. Các điểm tự động khác trình HUB dạng danh sách, không tự chạy thao tác tốn phí/nhạy cảm.

**Nghiệm thu:** test countdown bằng fake clock (hết giờ, hủy, mở chỉnh, đổi model, rời màn, tap hai lần, nền/foreground, lỗi); test lựa chọn OCR với/không có ngữ cảnh, manual override và script không hỗ trợ. Bản đề xuất ghi rõ mặc định và điểm cần Owner chốt trước khi code; QA máy thật **chưa kiểm**.

## Nhận việc và nguyên tắc chung

Trước khi code, kiểm ba lớp chống trùng: trạng thái card trong `tool/hop_thu.py --trang-thai`, PR mở và lịch sử Git; nếu đã có người làm/đã land thì báo HUB, không nhận trùng. Chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-16-LHB-QUICK-FLOW-001.md`, tiếp đến `python3 tool/hop_thu.py --nhan LHB-QUICK-FLOW-001 --nhanh` với nhánh session thật. Thêm dòng AGENT-SYNC của mình, commit và push dấu nhận trước khi code; mở PR sớm và khai đúng mã/nhánh. Không sửa README, KANBAN, mailbox hoặc dòng AGENT-SYNC của người khác; không force-push. Một nhánh một việc.

Báo lệnh, exit code, SHA cuối và CI; môi trường thiếu công cụ hoặc thiết bị thì ghi **chưa kiểm**. Không build nhánh riêng để QA: gộp vào beta. Khi giao cần test liên quan và tránh thay đổi chức năng không thuộc thư.

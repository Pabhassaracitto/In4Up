# ADR-0070 — Dịch song ngữ tạm thời cho phụ đề video local

- Trạng thái: **đề xuất, chờ review và QA thiết bị**; bổ sung ADR-0069.

## Quyết định

Kế thừa trải nghiệm YouTube: danh sách có câu gốc, bản dịch bên dưới, câu hiện
hành và tua theo câu. Dùng `TranslationService.translateText` chung với Đọc,
không gọi `YtService.translateLines` vì hàm đó `configure` singleton toàn cục.
Ngôn ngữ nguồn/đích được chụp từ lựa chọn ở Đọc khi mở bảng; truyền vào từng
request, không đổi tài liệu hoặc cấu hình nguồn đang đọc. AUTO là nhận diện
nguồn. Request cùng ngôn ngữ đích không được đưa ra như bản dịch thành công.

Dịch toàn bộ chỉ bắt đầu sau xác nhận có giải thích có thể dùng mạng. Dịch
lần lượt từng cue, không chặn player; kết quả tích luỹ theo chỉ số của snapshot
câu gốc và hiển thị dần. Dòng lỗi không nhận kết quả giả, được báo để thử lại;
các dòng thành công vẫn giữ. Người dùng có thể ẩn/hiện hoặc hủy: hủy không
bắt đầu request tiếp theo và bỏ kết quả đang bay nhưng KHÔNG hứa dừng engine
hay request mạng ngay. Một session không chạy hai request đồng thời.

Bản hiển thị thuộc vòng đời bảng, không lưu vào transcript, không sửa video
hoặc phụ đề; đổi nguồn/nội dung/đích, đóng bảng, chỉnh câu hoặc mở bảng học sẽ
hủy session và xóa kết quả hiển thị. Dịch lại sau đó là chủ động. Tuy vậy,
service dịch chung có cache/chính sách lưu và routing riêng; đây không phải
cam kết dữ liệu không được cache. Không tự gọi dịch khi chỉ mở video/bảng.
Không ghi thêm hoạt động học từ các request nền theo từng câu.

## Cổng nghiệm thu

Chưa có QA trên Android/iOS thật. Cần kiểm tra video dài, ngắt mạng, một phần
thất bại, hủy/đóng khi dịch, đổi phụ đề/nguồn/ngôn ngữ, seek/highlight, dịch
cùng ngôn ngữ, locale RTL, engine offline-only và xác nhận không đổi file nguồn
hay tài liệu Đọc. Unit/widget test không kiểm chứng hoạt động native, chính
sách cache hay độ chính xác bản dịch. Chưa triển khai đồng bộ bản dịch overlay,
đánh dấu từ, shadowing hay lưu bản dịch theo video.

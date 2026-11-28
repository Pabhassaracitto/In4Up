# ADR-0042 — Tập con kiểu chữ CSS từ bộ từ điển

Trạng thái: thử nghiệm, chờ CI/review/kiểm thiết bị và LAAD3 thật.

Theo yêu cầu gần bản gốc hơn, mỗi bài có nút đọc CSS sau thao tác người dùng.
Chỉ đọc các `cssPaths` đã được gắn với chính bộ đó khi import/relink, không
resolve `<link>`, `@import`, URL hay path do nội dung HTML/CSS cung cấp. Mỗi
bộ tối đa 4 file UTF-8, 64 KiB/file; file không đọc được/quá lớn/UTF-8 sai
báo lỗi và không áp dụng. Đóng handle sau mỗi lần đọc. Không bật trên web.

Parser cố ý không phải trình duyệt: chỉ selector một tag, `.class` hoặc `#id`
đơn; cho phép danh sách dấu phẩy và tối đa 256 selector. Chỉ áp dụng
font-weight normal/bold/400/700, font-style normal/italic và text-decoration
none/underline/line-through, theo thứ tự specificity rồi thứ tự khai báo;
inline style ưu tiên hơn. Không thực thi at-rule, tổ hợp selector, pseudo,
font tải ngoài, kích thước, màu, layout, ẩn văn bản, JavaScript hay network.
Không bảo đảm CSS phức tạp hiển thị như gốc; quy tắc không hỗ trợ bị bỏ qua.
Mỗi declaration block tối đa 1024 ký tự/32 khai báo. CSS không thay dữ liệu
nguồn; đổi bộ/reimport/relink/hủy widget bỏ kết quả đọc muộn. Nguồn bị treo có
thể giữ handle tới khi I/O trả về; không chứng minh an toàn trước provider lỗi.

CI synthetic kiểm selector, cascade, bỏ thuộc tính nguy hiểm, bound file/UTF-8
và lifecycle; chưa chứng minh CSS LAAD3, SAF/revoke, đa nền tảng, hiệu năng hay
trợ năng. Âm thanh/bong bóng còn riêng; ảnh inline theo ADR-0041.

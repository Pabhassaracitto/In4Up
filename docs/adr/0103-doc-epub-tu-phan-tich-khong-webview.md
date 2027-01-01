# ADR-0103 — Đọc EPUB: tự đọc ZIP có giới hạn, dựng chữ bằng Flutter, không WebView

- **Status:** Proposed — chờ cổng nghiệm thu PR #387
- **Date:** 2026-12-23
- **Nguồn:** THƯ-37 · `READER-EPUB-001` (`docs/Bangiao/THU-37-READER-EPUB-001.md`)

## Context

Trước việc này repo không có phần nào đọc được EPUB: nút chọn tệp không nhận
`.epub`, «Mở bằng» báo định dạng lạ, và tệp ZIP không rõ đuôi bị đổi thành
`.docx`. EPUB là tệp người dùng nhận từ nơi khác, có thể hỏng, có khoá, chứa
đường dẫn thoát thư mục, bom nén, mã chạy và liên kết theo dõi.

## Decision

1. **Không thêm dependency.** Dùng `html` 0.15.7 (MIT, đã có trong lock) để phân
   tích và `dart:io` để giải nén. Kích thước bản cài chỉ tăng phần mã Dart.
2. **Tự đọc chỉ mục ZIP** (`EpubArchive`) thay cho `ZipDecoder` của `archive`:
   đọc từng mục khi cần, không ghi mục nào ra đĩa, đếm byte thật khi giải nén.
   Một tên thoát thư mục hoặc symlink là từ chối cả gói.
3. **Không WebView.** XHTML được rút thành khối chữ/ảnh (`EpubBlock`) rồi vẽ bằng
   widget Flutter. Không có chỗ nào chạy script, áp CSS hay gọi mạng.
4. **DRM: chỉ nhận diện để báo không hỗ trợ**, không đọc khoá. Che phông chữ
   (IDPF/Adobe) không phải DRM nội dung nên vẫn mở; phông của sách không dùng.
5. **Kiểm tra trước, chép sau.** Sách bị từ chối không để lại bản sao. Tệp gốc
   chỉ được đọc; bản sao nằm ở `in4up_epubs/`.
6. **Vị trí đọc khoá theo dấu vân tay nội dung** (chương + khối + mép khối), nên
   đổi tên, chép hay nhập lại sách vẫn về đúng chỗ. Không lưu chữ của sách.
7. **«Mở bằng» đi qua `IncomingFileRouter.epubOpener`**, không thêm phương thức
   vào `IncomingFileOpenHost`, vì hợp đồng đó buộc sửa `main_shell.dart` là file
   chỉ cổng được sửa.

## Consequences

- Trần an toàn: tệp 300 MB, 10.000 mục, 1 GB khai báo, chương 12 MB, ảnh 24 MB và
  40 triệu điểm ảnh, lồng thẻ 512 (`EpubLimits`). Sách vượt trần bị từ chối.
- Bố cục của nhà xuất bản không được giữ: không CSS, không phông riêng, không
  dàn trang cố định. Hình SVG thuần hiện ô báo thay cho hình.
- Chưa có: tìm trong sách, đánh dấu/ghi chú, đọc thành tiếng, lật trang.
- Danh sách «đọc tiếp» và lối tắt màn hình chính trong `main_shell.dart` mới mở
  được văn bản và PDF; muốn thêm EPUB thì cổng phải sửa file đó.

## Alternatives đã loại

- **Gói đọc EPUB có sẵn + WebView:** thêm dependency phải theo dõi, phải tự chặn
  script và mạng trong WebView, và không có WebView thống nhất trên Linux/Windows.
- **Đổi EPUB thành văn bản rồi nạp vào tab Đọc:** mất ảnh, mục lục và chương; sách
  dài thành hàng chục nghìn dòng.

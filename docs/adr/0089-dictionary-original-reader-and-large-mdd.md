# ADR-0089 — Đọc MDD lớn có chỉ mục che, và chế độ bản gốc có CSS

Trạng thái: thử nghiệm; chờ CI, review và QA với bundle hợp pháp trên thiết bị.
Tiếp nối ADR-0029/0030, 0041–0044 và 0080; không thay pipeline SQLite/MDX.

## Vì sao có quyết định này

Lỗi thực tế trên máy người dùng: bấm phát âm hoặc xem ảnh đều báo MDD hỏng/vượt
giới hạn. Code cũ chỉ chấp nhận MDD engine 2.0 **không che**, đọc toàn bộ bảng
khóa vào RAM và có trần 250.000 khóa/16 MiB. Ba điều này đều có thể làm hỏng một
bộ LAAD3 hợp lệ. Giao diện nguồn cũng chỉ nối văn bản, làm mất bố cục và hầu như
không thấy CSS của từ điển.

## Quyết định

1. **Chỉ mục khóa được che (`Encrypted="2"`)** được giải mã cục bộ bằng
   RIPEMD-128 của 4 byte checksum + `95 36 00 00`, rồi hoán đổi nibble. Đây là
   obfuscation của định dạng MDict, không phải bẻ khóa: file cần mật khẩu
   (`Encrypted` bit 1) vẫn bị từ chối với mã `MDD_PROTECTED`. Không đọc hoặc lưu
   RegCode, email, DeviceID hay bất kỳ định danh người dùng.
2. **Chỉ mục lười**: chỉ bảng mô tả key-block và bảng record-block được nạp khi
   mở. Một key-block được giải nén khi tra; cache đúng block gần nhất. Nhờ vậy
   bộ lớn không cần map toàn bộ khóa trong RAM. Trần được nới thành 5.000.000
   khóa, 64 MiB metadata, 262.144 block; asset vẫn 8 MiB.
3. **Chẩn đoán có mã**: `MddFormatException.code` phân biệt sai phiên bản, có
   mật khẩu, vượt trần, nén không hỗ trợ, hỏng checksum, thiếu dữ liệu; UI hiện
   mã ngắn, không hiện đường dẫn hay nội dung từ điển.
4. **CSS có giới hạn** được mở rộng cho màu chữ/nền, cỡ chữ, font generic,
   line-height, canh lề và lề/padding nhỏ, vẫn chỉ selector tag/class/id và
   descendant. Màu quá tối được làm sáng để đọc trên nền tối; màu nền chỉ còn
   alpha thấp. Không chạy pseudo, at-rule, URL, biểu thức, layout hay font tải
   ngoài. Văn bản được ngắt thành đoạn, tiêu đề, danh sách thụt cấp và bảng.
5. **Chế độ “Bản gốc” trên Android/iOS**: mở một WebView toàn màn hình, tắt
   JavaScript, chặn mọi điều hướng ngoài `about:blank`/tài liệu data, CSP
   `default-src 'none'`, chỉ ảnh `data:` đã kiểm tra PNG/JPEG và CSS đã lọc.
   HTML được dựng lại theo allowlist; script, iframe, form, media, SVG, thuộc
   tính `on*`, link và ảnh ngoài bị bỏ. Đây là cách duy nhất để CSS gốc gần như
   đầy đủ mà không thực thi nội dung từ điển. Không hỗ trợ Linux/web; nút bị ẩn.
6. **Ảnh vẫn theo yêu cầu**: chế độ bản gốc chỉ đọc ảnh sau khi người dùng mở;
   tối đa bốn ảnh, 2 MiB mỗi ảnh, tổng 8 MiB, chỉ từ MDD đã đăng ký.

## Hệ quả và giới hạn

- LZO (comp type 1) và MDX/MDD engine khác 2.0 vẫn chưa hỗ trợ; báo mã rõ thay
  vì lỗi chung. Không tuyên bố đã đọc được LAAD3 khi chưa có bundle/log thật.
- Chỉ mục lười dựa vào first/last key do file cung cấp. Nếu bộ bỏ trống hai
  trường này, tra cứu quét tối đa 256 key-block; quá giới hạn thì trả “không
  thấy”, không treo. Cache một block, không cache toàn bộ asset.
- WebView chỉ Android/iOS; các nền tảng khác dùng bản Flutter rút gọn. CSS gốc
  vẫn có thể khác Eudic/MDict vì engine font/metric khác; không hứa pixel-perfect.
- Chưa đo RAM/jank/cold-warm; chưa thử SAF bị thu hồi; chưa thử bộ thật. Không
  đưa MDX/MDD/nội dung có bản quyền vào Git, log hay PR.

## Kiểm chứng

Test synthetic: vector RIPEMD-128, MDD chỉ mục che, MDD cần mật khẩu, mở không
giải nén key-block, CSS màu/cỡ/font/block, lọc CSS `@import`/`url`/`behavior`,
HTML allowlist/CSP/ảnh data URI, và phân loại lỗi media. CI `app_analyze` là
oracle; sandbox không có Flutter SDK.

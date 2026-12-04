# ADR-0080 — Sửa ghép phần MDD và chẩn đoán tài nguyên từ điển

Trạng thái: thử nghiệm, chờ CI/review và xác nhận với LAAD3 hợp pháp trên thiết bị.
Bổ sung ADR-0030, 0041–0044; không thay quyết định SQLite/MDX.

## Quan sát và thay đổi

Triệu chứng được báo là December/Hurry có nút âm thanh nhưng không phát được,
ảnh và CSS không hiện như nguồn. Không có bundle hay log của người dùng trong
workspace, vì vậy chưa biết nguyên nhân cụ thể của LAAD3 và không tuyên bố đã
khắc phục tất cả. Đã tìm được lỗi chắc chắn của scanner: thư mục một MDX, vừa có
MDD trùng stem vừa có MDD đổi tên thì phần đổi tên bị bỏ khỏi set dù scanner ghi
đã ghép; sau sửa, tất cả MDD được chọn trong thư mục một MDX đều được đăng ký.
Thư mục nhiều MDX vẫn chỉ ghép theo stem để không lấy nhầm. Precedence vẫn theo
thứ tự scanner hiện hữu, không dò file ngoài selection. Manifest cũ không tự
thêm MDD thiếu: chọn lại/import bundle đầy đủ từ bản sao, không xoá bản cũ khi
chưa sao lưu và đối chiếu. Đuôi `.mdd.txt` không còn được nhận là MDD.

Các tham chiếu ảnh/âm thanh trong HTML được giải mã phần trăm đúng một lần,
kiểm tra lại toàn bộ key (không traversal, scheme, dấu `%` lồng, query hay
fragment); chỉ tìm trong MDD đã đăng ký, không truy cập đường dẫn hay mạng.
Bổ sung chẩn đoán phân biệt tài nguyên không tìm thấy, media không hợp lệ,
nguồn mất quyền, MDD hỏng/quá giới hạn/không hỗ trợ và lỗi thiết bị. Thông báo
không chứa đường dẫn hoặc dữ liệu nguồn. Một MDD lỗi vẫn dừng tìm trong các phần
sau, không âm thầm bỏ qua. Key thiếu cũng có thể do thiếu phần, không khẳng định
chỉ có một nguyên nhân.

CSS giữ mô hình an toàn không chạy browser: ngoài selector đơn đã có, hỗ trợ tổ
hợp tag/class/id và descendant tối đa bốn tầng; specificity và thứ tự được bảo
lưu. Không hỗ trợ pseudo, child/sibling, attribute selector, at-rule/nested,
URL, font ngoài, màu, kích thước hay layout; chỉ áp dụng weight/style/decoration.
Tăng trần từ 64 lên 256 KiB/file, 256 lên 512 selector, tối đa 4 file, ancestor
32 tầng; thông báo khi không có quy tắc kiểu chữ được hỗ trợ. Không hứa giống
CSS gốc. Vẫn tải CSS/ảnh theo nút, không tự phát âm thanh; Web chưa hỗ trợ.

Test synthetic cho scanner, key mã hoá, worker MDD ảnh, giới hạn, CSS và loại
lỗi; không chứng minh LAAD3. MDD chỉ engine 2.0 không mã hoá, raw/zlib, 250.000
key/phần, 16 MiB metadata/block; audio PCM WAV/MP3, tối đa 2 MiB/30 giây; ảnh
PNG/JPEG có trần. Các giới hạn này có thể từ chối bộ hợp lệ. Cần QA LAAD3/MDD
chính và mọi phần, SAF/copy, CSS thực, decoder Android và so với Eudic, cùng
RAM/jank/cold-warm. Không lưu định nghĩa/tệp có bản quyền hoặc đường dẫn cá nhân
vào log/PR. Đánh giá MDX trực tiếp tiếp tục hoãn.

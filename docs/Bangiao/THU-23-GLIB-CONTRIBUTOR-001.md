# THƯ 23 — HUB In4Up → cộng tác viên In4Up: Soạn và đưa tài liệu vào Thư Viện Chung

> CẤP VIỆC: `GLIB-CONTRIBUTOR-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận và chờ Owner cung cấp tài liệu

## Vai trò và mục tiêu

Cộng tác viên giúp Owner biến tài liệu từ vựng được giao thành pack Thư Viện Chung: tiếp nhận, đọc và làm sạch, bổ sung thông tin có kiểm chứng, đóng gói, kiểm thử, chuẩn bị công bố vào nguồn GitHub/catalog đang được app sử dụng. Mục tiêu là pack sau khi được công bố có thể được các thiết bị thấy và tải trong Thư Viện Chung, không hứa đồng bộ tự động tiến độ học hay nhập sẵn vào mọi thiết bị. Thực hiện trước với **một tài liệu thật do Owner cung cấp**; sau đó bàn giao quy trình để Owner tiếp tục giao tài liệu. Đây là việc nội dung, không tự thiết kế lại app hay dựng hệ thống thư viện mới.

## Đầu vào và an toàn

Hỏi Owner cung cấp file/vị trí cụ thể, cặp ngôn ngữ, tên/chủ đề mong muốn và xác nhận có quyền chia sẻ công khai nếu nguồn/giấy phép chưa rõ. Xác nhận riêng tài liệu chứa thông tin cá nhân hoặc có thể bị hạn chế bản quyền; không tự gán CC0, không đoán quyền, không đăng dữ liệu riêng/tài liệu chưa được phép. GitHub release/catalog công khai có thể được mọi người tải, không chỉ thiết bị của Owner. Khi Owner giao tài liệu để đưa lên thư viện chung, xem đó là ý định công bố tài liệu đó; nếu phạm vi công khai hoặc quyền còn mơ hồ thì hỏi trước khi xuất bản.

Giữ nội dung gốc và nguồn, không bịa nghĩa, phiên âm, ví dụ, cấp độ hay attribution. Đánh dấu thiếu/chưa chắc, đề nghị Owner quyết nếu cần; cho Owner xem tóm tắt số mục, mục thiếu/trùng, nguồn và metadata trước khi công bố. Không lấy thông tin riêng đưa vào truy vấn, dịch vụ hay kho công khai nếu chưa cần và chưa được phép. Không xin hoặc ghi token/mật khẩu.

## Dựa trên hệ thống hiện có

Đọc và kiểm chứng `docs/great_library/pack_authoring_guide.md`, `tool/pack_builder/build_pack.py`, `lib/features/great_library/` và catalog thực. Dựng `.i4upack` từ dữ liệu Owner đã cho; kiểm schema, media tham chiếu, checksum, kích thước, nội dung và catalog. Dùng ID ổn định/phiên bản, tránh trùng/ghi đè pack cũ, giữ attribution và giấy phép đúng nguồn. Không giả định builder kiểm đủ mọi thứ; chạy validator/test của app khi có thể, ghi rõ phần chưa kiểm.

App code hiện kết hợp catalog tĩnh GitHub và Firestore; release `gl-seed-v1` đang có catalog và pack, nhưng cần xác minh dữ liệu thực, URLs, quyền và đường update trước khi nói thiết bị thấy. Không đẩy thẳng branch khác của repo. **Cảnh báo:** `glib_seed_release.yml` có thể `--clobber` assets và force-push mirror, lại xây lại catalog seed; không tự chạy workflow hay ghi đè release/catalog đang dùng. Khảo sát cách thêm pack mà bảo toàn toàn bộ pack/catalog hiện có, dữ liệu tải và đường dự phòng; báo HUB phương án cụ thể. HUB điều phối thay đổi file cổng/quy trình công bố nếu cần. Không thay rules, thiết lập Firebase hay cấp quyền, không xóa/ghi đè dữ liệu đã công bố.

## Nghiệm thu

1. Có pack thật từ tài liệu đã được phép chia sẻ, manifest/metadata rõ nguồn và giấy phép, thống kê số mục, mục lỗi/thiếu, và file hash; có lệnh build/kiểm kèm exit code. Không cam kết điền đủ các trường không có nguồn tin cậy.
2. Có kế hoạch công bố có thể thực hiện, bảo toàn catalog cũ và cập nhật nhất quán nguồn chính/mirror; chỉ công bố sau khi xác minh quyền và phạm vi. Báo HUB mọi quyền/điểm nghẽn, không tự ý vượt quyền nhánh.
3. Sau công bố, kiểm tải URL/catalog và hash, kiểm pack xuất hiện, tải/nhập vào Thư Viện Chung; kiểm hai thiết bị hoặc ghi **chưa kiểm thiết bị**. Cần nêu độ trễ cache/offline và làm mới, không khẳng định mọi thiết bị tức thời.
4. Ghi hướng dẫn ngắn cho Owner giao tài liệu lần kế tiếp, nơi pack được lưu, cách cập nhật/khôi phục, những gì có thể tự động và những gì cần người xác nhận. Nếu chưa có tài liệu, báo chờ; không tạo nội dung giả hay đánh dấu xong.

## Nhận việc

Kiểm thư/card, PR mở và lịch sử chống trùng. Chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-23-GLIB-CONTRIBUTOR-001.md`, rồi `python3 tool/hop_thu.py --nhan GLIB-CONTRIBUTOR-001 --nhanh` với nhánh session thực; thêm dòng AGENT-SYNC của mình, commit/push dấu nhận, mở PR sớm. Không tự sửa README/KANBAN/hộp thư, workflow hoặc file cổng; không force-push. Chưa có tài liệu thì chuẩn bị kiểm kê và hướng dẫn, sau đó chờ Owner, không đăng công khai bất cứ thứ gì. Báo SHA, test, exit code, CI và phần chưa kiểm; QA máy thật có thể gộp beta.

# THƯ 57 — HUB In4Up → agent In4Up: Tải từ điển Anh–Việt Skypedia dùng offline

> CẤP VIỆC: `DICT-SKYPEDIA-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận, ưu tiên sau lỗi

## Bối cảnh và chống trùng

Owner muốn thêm nguồn https://github.com/skypediacode/english-vietnamese-dictionary vào danh sách tải từ điển, để người dùng chủ động tải và tra offline. Base cổng trước cấp: `d708ccb07b324ce5e5a9662785a7149205087c7d`; card và thư này có ở commit cổng mới hơn. Fetch cổng mới nhất, kiểm validator trên cây có cả thư và card; làm trên nhánh session hiện có, không chuyển nhánh hay force-push. Trước nhận kiểm KANBAN, PR mở và git log theo mã + tên/ý tưởng; nếu đã có agent/PR nhận hoặc nghi tranh chấp thì dừng và báo HUB. Các bước này không phải khóa nguyên tử.

Nguồn khảo sát commit `52c2c5491382eed62338990c6366e8cbf25b8e7b`, không giả định main bất biến: SQLite `dictionary_en_vi.db`, GitHub API báo 50.929.664 byte ở commit khảo sát, `schema.sql` có `words`, `definitions`, `word_definitions`, `pronunciations`. Repo tự công bố CC BY-SA 4.0; `ATTRIBUTION.md` dẫn MinhQND/Wiktionary và nêu OVDP GPLv2 dùng kiểm/sửa headword. Đây là dữ kiện nguồn tự công bố, không phải kết luận pháp lý hoặc đảm bảo mọi nguồn tương thích; xác minh provenance, attribution và nghĩa vụ phân phối cùng HUB trước khi phát hành/đưa bản chuyển đổi lên máy chủ. Không đưa DB 50 MB vào git/APK.

## Việc

1. Rà luồng quản lý/tải/import/tra từ điển hiện có tại `lib/features/dictionary/`, nhất là `dict_manager_screen.dart`, `dict_import_service.dart`, `dict_sqlite_importer.dart` và kho pack; tái sử dụng luồng thay vì dựng hệ song song. Thêm nguồn Skypedia tên dễ nhận biết, Anh → Việt, mô tả nguồn, giấy phép/ghi công, dung lượng và phiên bản đã xác minh; không bịa con số hoặc tuyên bố dữ liệu chính xác tuyệt đối. Hiển thị trước khi người dùng bấm Tải.
2. Tải **chỉ khi người dùng yêu cầu**, hiển thị tiến độ, hủy/thử lại và lỗi trung thực; mạng yếu, hết dung lượng, gián đoạn hay app restart không được báo đã cài. Tệp staging riêng, xác thực kích thước/hash của artifact cố định từ nguồn tin cậy đã đối chiếu (ghi cách xác minh; hash tự tính chỉ chứng minh khớp bản đã pin, không chứng minh tác giả), kiểm định dạng và schema, đóng tài nguyên; cài đặt thành công mới xuất hiện là sẵn dùng. Giữ bản cũ tra được nếu cập nhật thất bại; tải hai lần đồng thời không tạo hỏng/ghi đè bản khác. Không tự xóa từ điển, Wordlist hay dữ liệu user.
3. Schema nguồn chuẩn hóa nhiều bảng: khảo sát adapter/import thực tế, nối `words` → `word_definitions` → `definitions`, `pronunciations` theo schema đúng; không coi auto-map một bảng đơn là đã hỗ trợ. Giữ mọi nghĩa, loại từ, IPA và ví dụ nếu có; xử lý không có IPA/ví dụ và nhiều nghĩa chính xác, Unicode/Pāli không bị ảnh hưởng. Dùng SQLite chỉ đọc hoặc chuyển đổi an toàn; không chạy SQL/script do nguồn cung cấp. Kết quả cài phải hiển thị trong tra cứu từ điển và các entrypoint dùng chung, tra offline sau restart; không phá thứ tự/nguồn của từ điển đã cài. Nếu nền tảng chưa hỗ trợ thì nêu rõ thay vì báo thành công.
4. Pin phiên bản/URL HTTPS có thể tải thực, checksum và xuất xứ chính xác, kiểm redirect, timeout, byte đọc thực và dọn staging; không chạy download khi mở màn. Kiểm việc URL nguồn có thể truy cập trên nền tảng hỗ trợ; nếu sandbox không thể mạng thì tách test giả và nêu chưa kiểm. Không âm thầm thu thập từ được tra, không thêm backend.

## Nghiệm thu

- Fixture SQLite nhỏ tự tạo đúng schema, nhiều nghĩa/IPA/ví dụ, Unicode, mục thiếu và lỗi schema; test đối chiếu các bảng, hiển thị/tra offline sau restart, danh tính riêng, cài trùng/cập nhật, xung đột với dict cũ và failure injection mọi bước. Fixture không cần tải toàn bộ nguồn.
- Test luồng bấm Tải, tiến độ, hủy, retry, sai hash/schema/HTML trả nhầm/timeout/redirect/quá cỡ/hết chỗ, đồng thời và phục hồi bản cũ. Test widget a11y, màn hẹp, trạng thái offline/đã cài, i18n theo quy định (kể cả hi, zh, zh_TW, si). Kiểm một bản nguồn thật ở môi trường được phép khi có thể; nếu chưa, báo chưa kiểm.
- Báo SHA, lệnh, run/step CI và kết quả thật, giấy phép/nguồn/URL/checksum/biến đổi và giới hạn. Nếu cần nguồn pin, quyền phân phối, dependency, i18n hay workflow chưa quyết được, báo HUB một lượt; không giả nhận đã giải quyết. HUB giữ KANBAN, MAILBOX, README, workflow, pubspec và quyết định pháp lý; agent không sửa các file nam châm, không tự merge/release. QA thiết bị gom beta chung, lỗi beta sửa trước stable.

# THƯ 58 — HUB In4Up → agent In4Up: Thừa Tự Pháp trong Web Reader

> CẤP VIỆC: `WEB-THUA-TU-PHAP-001`
> TRẠNG THÁI: 🔨 nhập mã PR #421 `aff94926` vào beta; chờ CI cây hợp và QA chung

## Nhập beta và QA chung

Nhập nhánh PR #421 tại `aff94926928d771c4d411b2d41a113cefa4103bd` để thử trong một APK beta tổng hợp; không đợi QA lẻ, không coi là nghiệm thu main. App Analyze run [53038198869](https://github.com/Pabhassaracitto/In4Up/actions/runs/53038198869) xanh trên head nguồn; CI cây hợp cần xem riêng. Trong lượt QA chung: mở trang chủ và các phân miền, Back, thử tra từ Pāḷi/Việt, chọn/dịch/TTS, ngoại tuyến và mở ngoài; kiểm đăng nhập chỉ bằng tài khoản thử. Chưa kiểm WebView thiết bị, popup/target blank và toàn bộ phân miền; Windows chưa nối overlay lỗi tải. Ghi kết quả theo SHA beta, thiết bị và ảnh, sửa lỗi trước stable.

## Bối cảnh và chống trùng

Owner muốn tích hợp https://thuatuphap-edu.org/ vào Web Reader. Trang công khai tên **Thừa Tự Pháp**, có trang chính và liên kết sang các phân miền Pāḷi, Hán văn, Anh văn, Thái, Myanmar, giáo lý, kinh, luật, Vi Diệu Pháp và các mục khác. Mới kiểm nội dung trang chủ, chưa kiểm vận hành WebView/đăng nhập/quyền trang hay từng phân miền. Không mặc định nội dung là offline hoặc được phép sao chép.

Base cổng trước cấp `d708ccb07b324ce5e5a9662785a7149205087c7d`; card và thư có ở commit cổng mới hơn. Fetch cổng mới nhất, kiểm validator trên cây có cả card/thư, giữ nhánh session hiện có. Kiểm KANBAN, PR mở và git log theo mã + tên/ý tưởng, kể cả việc WEB-001-RECENT-SITES, WEB-TRANSLATION-TARGET-001 (THƯ-49, PR #406); không tạo bản triển khai trùng. Nếu nghi tranh chấp dừng báo HUB; ba bước không phải khóa nguyên tử.

## Việc

1. Rà `lib/features/web_reader/`, cách mở website, lưu trang/yêu thích/bộ sưu tập và WebView đang có. Thêm lối vào rõ tên **Thừa Tự Pháp** trong Web Reader, mở `https://thuatuphap-edu.org/` trong luồng reader hiện có; không thay trang chủ hoặc ghi đè/xóa bộ sưu tập, dấu trang, lịch sử của user. Tận dụng cơ chế sẵn có, không thêm một trình duyệt song song.
2. Trên thiết bị/nền tảng hỗ trợ, điều hướng được từ trang chính sang các phân miền thông thường của site rồi quay lại; tôn trọng liên kết nội/ngoại trang và chính sách mở ngoài sẵn có. Kiểm các luồng Web Reader hiện hữu khi trang cho phép: hiển thị chữ Unicode/Pāḷi, chạm/giữ chọn tra từ, dịch và đọc TTS; không chặn script/trang hoặc hứa mọi nội dung động đều trích được. Báo rõ trang/đường đi nào chưa kiểm và lỗi thực tế, có thông báo thay vì giả thành công.
3. Mạng chỉ phát sinh khi user mở/điều hướng theo luồng Web Reader; không crawl, tải hàng loạt, sao chép hay tích hợp offline nội dung website, không dùng thông tin đăng nhập/clipboard ngầm, không vượt CSP, chặn nhúng hoặc cơ chế site. Xử lý offline/lỗi mạng, back, mở link ngoài và trang không trích được an toàn; không cấp quyền JavaScript bridge mới cho domain tùy ý hoặc nới security cho toàn WebView. Dữ liệu website/user được bảo toàn.
4. Giao diện dùng thiết kế và i18n hiện có, nhãn có ngữ nghĩa, màn hẹp/chữ lớn, không hardcode chrome thiếu bản dịch. Không can thiệp việc THƯ-49 hoặc WEB-001-RECENT-SITES; nếu chạm chung phải phối hợp HUB. Không sửa dữ liệu Dropbox/Tipiṭaka của owner để thử.

## Nghiệm thu

- Test widget/service với fixture/mock offline: lối vào URL đúng, điều hướng/back, liên kết cùng site/phân miền/ngoài site, lỗi/offline, Unicode/Pāḷi, giữ lựa chọn/tra từ/dịch/TTS ở mức có thể mô phỏng, không phá bookmarks/collections, semantics và i18n. Không dùng mạng thật trong test CI mặc định.
- Kiểm thật site và các phân miền trên nền tảng có WebView/mạng khi có thể, ghi URL loại trang, môi trường, kết quả và giới hạn riêng; nếu không có thiết bị/mạng thì báo chưa kiểm. QA thiết bị gom beta chung; không yêu cầu owner thử riêng từng PR. Không khẳng định hỗ trợ khi chỉ test link giả.
- Báo SHA, lệnh, run/step CI thật; test mới cần được nối vào oracle (đề nghị HUB nếu workflow nam châm). HUB giữ KANBAN, MAILBOX, README, workflow, pubspec; agent không sửa các file đó, không tự merge/release. Nếu site có quyền/giấy phép hay kỹ thuật cản trở, nêu rõ và đề xuất hướng không vượt rào cho HUB.

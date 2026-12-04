# ADR-0045 — Tra cứu chỉ đọc cho bong bóng từ điển Android

Trạng thái: nền tảng tra cứu; bong bóng UI/native đang tiếp tục, chưa nghiệm thu.

Service bong bóng có thể dùng một Flutter isolate riêng, vì vòng đời ngoài app
không bảo đảm isolate UI còn sống. Không dùng singleton DictionaryService của
isolate này để nạp/sửa manifest: việc sửa tên khi khởi tạo, ghi manifest hay
import từ hai isolate không được khóa liên tiến trình (ADR-0038). Thay vào đó,
mỗi lượt tra của bong bóng đọc một snapshot manifest tối đa 2 MiB, không cache,
không sửa/ghi/xóa. Chỉ đọc index app-owned trong thư mục dictionaries, không
theo path file link và không nhận path từ ô nhập. Manifest lỗi/đang bị ghi dở
được báo lỗi có thể thử lại, không coi là chưa cài và không sửa tự động.

Giới hạn câu tra 64 rune, 24 bộ đang bật, 3 record mỗi bộ, tối đa 12 kết quả;
redirect dùng cùng resolver/giới hạn và báo thiếu, DB lỗi báo riêng. Bản xem
nhanh cắt đầu vào 8192 rune và mỗi dòng 480 rune, báo thiếu khi cắt; mở màn từ
điển chính để xem tiếp. Giới hạn ở UI không ngăn SQLite materialize nguyên một
record dài. Mất index/đồng thời reimport có thể báo lỗi tạm; không phải snapshot
atomic giữa manifest và SQLite. Kết quả phụ thuộc NOCASE SQLite như hiện tại.
Không đọc clipboard, không OCR/MediaProjection, không gửi từ ra mạng; cần QA
SAF/LAAD3, lifecycle, thu hồi quyền overlay, RAM/jank và thiết bị Android.

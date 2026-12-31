# THƯ 56 — HUB In4Up → agent In4Up: Podcast/RSS P1 clean-room

> CẤP VIỆC: `PODCAST-RSS-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận; ưu tiên sau lỗi

## Nền và chống trùng

- Repo `Pabhassaracitto/In4Up`, nhánh cổng `arena/01a0251e-in4up`; base khảo sát trước khi cấp `3b26520b2cbd5af869a8efca94859088c3d39a56`; card và thư đã có trên cổng từ commit `63bae3452491f4a3e5d612b25c97690e335e6c8d` (dùng commit này hoặc hậu duệ làm nền nhận việc). Trước nhận, fetch cổng mới nhất; làm trên nhánh session In4Up hiện có, ghi chính xác nhánh/base/SHA trong PR; không đổi hoặc force-push nhánh cổng.
- Kiểm cả ba lớp: `python3 tool/hop_thu.py --trang-thai` (mã còn proposed), PR mở tìm mã/ý tưởng liên quan, và `git log --all --grep='PODCAST-RSS-001'`; đối chiếu thêm mã/tên liên quan, nếu đã có agent/PR thì dừng nhận mới và phối hợp HUB, không tạo hai triển khai. Ba lớp thủ công không phải khóa nguyên tử; nghi tranh chấp thì dừng báo HUB.
- Owner đã chọn hướng từ khảo sát AntennaPod: lõi podcast/RSS tích hợp sẵn thuần Dart, stream mặc định, audio chỉ tải khi người dùng bấm Tải. Lưu ý: file được dẫn `docs/reports/ANTENNAPOD-SURVEY-2026-12-31.md` **không có tại base nêu trên**; không khẳng định đã đọc nội dung. Phạm vi và quyết định dùng chính thư này; nếu tìm được báo cáo thì đối chiếu và báo khác biệt, không chờ owner cho bước thông thường.
- AntennaPod GPL-3.0, In4Up source-available non-commercial: chỉ học ý tưởng, thiết kế/viết clean-room; không sao chép, dịch hay link mã AntennaPod, không đưa mã/tài sản GPL vào dự án. Ghi nguồn phụ thuộc và license mới nếu thực sự cần; đề xuất HUB duyệt trước khi HUB sửa `pubspec.yaml`.

## Việc P1

1. Tại `lib/features/podcast/`: đăng ký feed bằng URL, đọc RSS 2.0 và Atom, nhập/xuất OPML, lưu model feed/episode bền qua restart; xử lý feed trùng hợp lý, nhập lại không phá dữ liệu người dùng. Không âm thầm ghi đè/xóa feed, episode, transcript hoặc lịch sử nghe; thiết kế migration, lỗi ghi và rollback/fail-closed, báo HUB trước nếu có rủi ro dữ liệu chưa giải được.
2. Nối episode vào player hiện có bằng URL streaming; khảo sát `lib/audio/audio_player_service.dart`, `lib/providers/player_provider.dart`, `lib/services/source_artifact_store.dart`, `lib/utils/audio_source_identity.dart` để giữ LRC, transcript và vị trí nghe theo episode bền vững. Không sửa `lib/ffi/` hoặc `UltraTimeStretch`, không thêm engine native. Chỉ tải audio nếu chính người dùng bấm Tải; không bật download ngầm. Nếu player hiện tại chưa hỗ trợ streaming an toàn, báo giới hạn và phương án, không giả vờ đã nối.
3. HUB duyệt điểm vào Tab Nghe cho P1: bổ sung lối vào gọn theo UI hiện hành, không thay luồng nghe hiện có. UI mới phải dùng `uiText`/ARB theo quy ước dự án, đủ `hi`, `zh`, `zh_TW`, `si` trong cùng PR; test accessibility, màn hẹp, lỗi và trạng thái rỗng.
4. Feed/episode có khóa bền vững dựa trên feed ID/URL chuẩn và GUID. Không dùng `hashCode`, path tạm hoặc enclosure URL thay đổi làm khóa ổn định. GUID thiếu/trùng phải có chiến lược ổn định, không gộp nhầm hay ghi đè mốc/LRC; trường hợp không phân biệt chắc chắn thì bảo toàn cả hai và thông báo/hạn chế phù hợp, báo rõ đánh đổi cho HUB. Redirect hoặc thay URL feed không tự làm mất danh tính đã lưu; test tình huống thực.

## An toàn mạng và ngoài phạm vi

- Chỉ fetch feed khi người dùng thao tác; không polling/background refresh. Chỉ HTTP/HTTPS, kiểm tra cả redirect và URL tương đối sau resolve; giới hạn bytes đọc thực, thời gian và số redirect, hủy sạch khi lỗi; không log lộ thông tin xác thực/URL nhạy cảm. Không tự tải audio; streaming khi chủ động phát không được ngụy trang thành tải nền.
- XML không xử lý external entities/DTD, không mở file/mạng từ XML; giới hạn kích thước OPML/feed và cấu trúc, báo lỗi XML trung thực. Test bằng fixture giả; không đọc/sửa/xóa dữ liệu Dropbox của người dùng để thử.
- Không marketplace/discovery, gPodder, Cast, Wear OS, background service, auto-download mặc định, plugin tải mã thực thi hay dependency/native nặng. Không mở rộng scope bằng cách động `lib/ffi/`.

## Nghiệm thu

- Test parser RSS/Atom/OPML thực: namespaces, CDATA/entity an toàn, URL tương đối, GUID trùng/thiếu, ngày và duration hợp lệ/sai, XML lỗi, XXE/DTD, size/timeout/redirect; OPML nhập/xuất và import lặp không mất dữ liệu.
- Test stable identity qua restart, thay URL enclosure/feed/redirect, GUID thiếu/trùng, không lẫn transcript/LRC/vị trí; failure injection lưu/đọc và hủy, không phá dữ liệu cũ. Test player stream, resume, network fail và không tải ngầm; test UI/i18n nếu nối.
- Chạy `flutter analyze`, các test liên quan và `size_guard` theo workflow repo; báo lệnh, SHA, run/step thực sự chạy, pass/fail/skipped/queued và đo kích thước. Nếu không có môi trường, ghi chưa chạy, nhờ CI chứ không tự báo pass. HUB rà độc lập code/CI đúng SHA và cây hợp; QA Android/iOS/desktop thật gom vào beta tổng hợp, không yêu cầu Owner thử từng nhánh. Lỗi beta phải sửa và xác minh trước stable.
- HUB giữ `KANBAN.md`, `AGENT-SYNC.md`, `MAILBOX.md`, README, workflow/cổng và `pubspec.yaml`; agent thợ không sửa các file này. Nếu cần dependency hoặc cổng/test CI, nêu chính xác đề nghị HUB xử trên cây hợp. Không force-push, tự merge hay release.
- Nếu cần quyết định sản phẩm ngoài phạm vi đã chốt hoặc gặp rủi ro dữ liệu chưa bảo đảm, ghi **BLOCKED** cùng câu hỏi cụ thể cho HUB; không đoán ý Owner. Nếu không vướng, tự tiếp tục trên nhánh hiện có và báo SHA/kết quả qua PR, không bắt Owner chờ từng bước.

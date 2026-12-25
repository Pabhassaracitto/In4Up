# Kiểm kê sao lưu cục bộ an toàn — BACKUP-LOCAL-SAFE-001 (THƯ-33)

> Ngày: 2026-12-23 · Nhánh `arena/6b0bcdac-in4up` · PR khai báo #384
> Nguồn yêu cầu: `docs/Bangiao/THU-33-BACKUP-LOCAL-SAFE-001.md`
> **Không phải** thư đa-agent số 33 trên Notion (thư đó là thông báo nghiệm thu
> pack của MicroView). Ở đây `THƯ 33` = mã thư NỘI BỘ In4Up `BACKUP-LOCAL-SAFE-001`.

## 1. Kết luận ngắn (đúng phạm vi, không hứa quá)

App **không có** một nút "Sao lưu toàn bộ" trước bản này. Có nhiều đường xuất
từng phần (media, PDF, transcript Cabin) nhưng **không** có đường xuất/ nhập
trọn vững từ/cụm + lịch sử ôn + chủ đề + cài đặt. Vì vậy bản này:

- **Làm được**: xuất một tệp JSON phiên bản hoá (`in4up.local-backup` v1) chứa
  từ/cụm + 3 chiều SM-2 (lịch sử ôn), ngôn ngữ/chủ đề, nút khái niệm, từ đã lưu
  legacy, cài đặt nằm trong danh sách TRẮNG; người dùng chủ động chọn nơi lưu
  qua cổng ADR-0029 (`ExportDestinationService`: `.part` → flush → rename, trùng
  tên thêm ` (2)`, không đè tệp cũ); và **kiểm tra / xem trước** tệp nhập
  (đếm bản ghi mới, trùng khớp, xung đột cùng id/nội dung khác, từ chối tệp hỏng
  / phiên bản lạ / quá 8 MiB / chứa khoá bí mật).
- **Khôi phục thật (đã mở theo yêu cầu HUB 2026-12-25, CHỈ THÊM MỚI)**: sau khi
  xem trước và bấm xác nhận, `LocalBackupService.applyConfirmation` chỉ ghi các
  id **chưa tồn tại** bằng `putIfAbsent` NGUYÊN TỬ qua `LocalBackupWriteGate`
  (cổng khoá chung cho MỌI luồng ghi vào 5 kho `vocabulary_v2`,
  `concept_nodes_v1`, `saved_words`, `vocabulary_meta`, `settings`), không ghi đè,
  ghi nhật ký
  `in4up_restore_journal.json` **chỉ chứa `state`/`section`/`id`/dấu vân tay ngắn**
  trước khi đụng Hive. Nhật ký có trạng thái bền vững `pending → committed`:
  lỗi giữa chừng rollback trong phiên bằng `deleteIfMatches` NGUYÊN TỬ **chỉ
  các khoá chính phiên này đã thêm và còn đúng dấu vân tay**; sau `flush` mới đánh dấu `committed` rồi xoá nhật ký.
  **Fail-closed khi restart**: `committed` không bao giờ rollback (kể cả xoá tệp
  nhật ký lỗi); `pending`/hỏng/lỗi I/O khoá ghi mới và **KHÔNG TỰ XOÁ** bất cứ
  khoá nào — người dùng bấm «Bỏ qua nhật ký (giữ nguyên dữ liệu)» để mở lại.
  `deletions = 0`, `overwrites = 0`; bản trùng/xung đột luôn bỏ qua, không tự
  chọn bản thắng. `LocalBackupPreview.restoreWriteEnabled` vẫn `false` (xem trước
  là read-only); chỉ vé `LocalRestoreConfirmation` mới cho phép ghi.
- **Không tải lên mạng**: toàn bộ luồng là tệp cục bộ; không import `package:http`,
  `HttpClient`, Firebase trong `local_backup_service.dart`.

## 2. Bảng kiểm kê dữ liệu (nguồn sự thật = mã nguồn hiện tại)

| Loại dữ liệu | Nơi lưu thực tế | Định dạng | Đã xuất / nhập thật chưa | Phụ thuộc tệp ngoài / quyền | Giới hạn kích thước | Trường KHÔNG nên sao lưu |
|---|---|---|---|---|---|---|
| Từ/cụm + nghĩa + 3 chiều SM-2 (Hiểu/Nghe/Đọc), tags ngôn ngữ & chủ đề, `conceptId`, anchor nguồn | Hive `vocabulary_v2` (`VocabularyProvider`) | `id → JSON` (`WordEntry.toJson`) | **Xuất: CÓ (bản này)** · **Nhập: CÓ (chỉ thêm id mới)** | Không; đọc được sau `ensureBoxOpen()` | Trần 64 KiB/bản ghi, 50k bản ghi, 8 MiB/tệp | `apiKey`, `token`, `secret`, `auth`, `credential` (bị chặn theo khoá) |
| Ngôn ngữ / chủ đề tuỳ chỉnh | Hive `vocabulary_meta` (`custom_languages`, `custom_topics`) | `key → JSON List<String>` | **Xuất: CÓ (bản này)** · **Nhập: CÓ (chỉ thêm id mới)** | Không | 64 KiB/bản ghi | — |
| Nút khái niệm đa ngữ | Hive `concept_nodes_v1` | `id → JSON` (`ConceptNode.toJson`) | **Xuất: CÓ (bản này)** · **Nhập: CÓ (chỉ thêm id mới)** | Không | 64 KiB/bản ghi | — |
| Từ đã lưu legacy | Hive `saved_words` (`StorageService`) | `word → JSON` | **Xuất: CÓ (bản này)** · **Nhập: CÓ (chỉ thêm id mới)** | Không | 64 KiB/bản ghi | — |
| Cài đặt giao diện / đọc / học (danh sách TRẮNG 30 khoá) | Hive `settings` | `key → value` | **Xuất: CÓ (bản này)** · **Nhập: CÓ (chỉ thêm id mới)** | Không | 64 KiB/bản ghi | Mọi khoá ngoài TRẮNG; đặc biệt `last_audio_path`, `last_text_path` (đường dẫn tệp cá nhân), `api_key`, `token`, `auth`, `password` |
| Cài đặt/chuỗi đã lưu ở SharedPreferences (nhiều tính năng: Cabin, OCR, TTS, Sara, Iconize…) | `SharedPreferences` + nhiều file JSON riêng | key/value phân tán | **KHÔNG** (chưa kiểm chứng đủ phạm vi/merge) | Phụ thuộc nền tảng | — | `api_key`, `auth`, token Firebase, khoá AI BYOK |
| Đồng bộ đám mây từ vựng (`vocab_sync_service.dart`) | Firestore / REST + hàng đợi `vocab_sync_pending` | JSON qua mạng | **KHÔNG** thuộc sao lưu cục bộ (đồng bộ 2 chiều riêng, cần đăng nhập) | Mạng + tài khoản + quyền Firestore | Theo hạn mức Firestore | ID token, refresh token, dữ liệu người dùng khác thiết bị |
| Khoá API / phiên đăng nhập / xác thực | Hive `firebase_rest_auth`, `ai_provider*` / SharedPreferences | JSON / chuỗi | **CẤM sao lưu** | — | — | Refresh token, ID token, `apiKey`, mật khẩu, cookie, client secret |
| Tệp PDF / Web offline / LRC / ảnh đính kèm từ vựng | Hệ thống tệp ngoài (`IncomingFileRouter`, `source_artifact_store.dart`, `vocabulary_images/`, ADR-0003) | PDF, HTML/ZIP, LRC, WebP | **KHÔNG** — chỉ lưu đường dẫn/định danh trong metadata, không copy tệp | Cần quyền đọc tệp gốc / SAF; `PdfFileIdentity = md5(size\|mtime)` | Phụ thuộc dung lượng thiết bị | Đường dẫn tuyệt đối tới tệp cá nhân (`last_audio_path`, `last_text_path`) |
| Thư viện âm thanh / playlist / đoạn / transcript / shadowing / dấu âm | Hive `audio_library`, `audio_playlists`, `audio_segments`, `sound_transcripts`, `shadowing_history`, `sound_marks`… | `id → JSON` | **KHÔNG** (ngoài phạm vi ưu tiên THƯ-33; chưa có thiết kế gộp an toàn) | Phụ thuộc tệp âm thanh gốc trên máy | Có thể rất lớn | Đường dẫn tệp gốc, nội dung ghi âm riêng tư |
| Bộ từ điển đã cài (MDX/MDD/SQLite) | Thư mục riêng + SQLite (`dict_pack_service.dart`, `dict_sqlite_importer.dart`) | MDX/MDD/SQLite | **KHÔNG** (có đường import lại từ tệp nguồn, không phải backup dữ liệu học) | Tệp nguồn MDX/MDD do người dùng cung cấp | Hàng trăm MB | Nội dung bản quyền của bộ từ điển |
| Model AI / giọng clone / TTS cache | Thư mục SAF/riêng (`saf_model_folder_service.dart`, `tts/cache`, `voice_clone_section.dart`) | `.bin`, `.wav`, `.onnx`, audio | **KHÔNG** (tải/cài lại được; không đóng gói giọng thu âm cá nhân) | SAF / quyền lưu trữ, mạng lần tải | Hàng trăm MB | Mẫu giọng thu âm của người dùng |
| Thống kê ngày / lịch sử vị trí / ghi chú PDF | Hive `daily_stats`, `saved_positions`, `pdf_annotations`, `web_reader_history` | JSON | **KHÔNG** (không nằm trong danh sách ưu tiên; chưa kiểm chứng gộp) | Gắn với `PdfFileIdentity` / URL | Nhỏ → trung bình | URL/đường dẫn lịch sử duyệt web |

## 3. Chính sách loại trừ bí mật (máy bắt bằng test)

1. **Danh sách TRẮNG** `kSafeSettingKeys` trong `local_backup_schema.dart`: chỉ 30
   khoá cài đặt giao diện/đọc/học được phép xuất. Mọi khoá khác bị bỏ qua.
2. **Mẫu cấm khoá** `kSecretKeyPattern`: `api_key`, `token`, `secret`, `password`,
   `credential`, `auth`, `refresh`, `private_key`, `bearer`, `cookie`, `session_id`,
   `client_secret` — áp cả khi giải mã tệp nhập (từ chối `secretDetected`).
3. **Mẫu giá trị nhạy cảm** `kSecretValuePattern`: `Bearer …`, `AIza…`, `sk-…`,
   `ghp_…` — kiểm riêng giá trị cài đặt, không từ chối từ vựng có nghĩa là "token".
4. **Không ghi bí mật vào log**: mọi nhánh lỗi I/O chỉ trả mã lỗi/chuỗi mô tả
   tĩnh, không log nội dung tệp hay nội dung Hive.

## 4. Giới hạn & xử lý lỗi đã cài

| Tình huống | Hành vi |
|---|---|
| Chọn nơi lưu | Bắt buộc qua `ExportDestinationPickerCard` (ADR-0029); mặc định `Download/In4Up`; "Đổi…" chỉ áp lần hiện tại trừ khi tick ghi nhớ; trùng tên thêm ` (2)` |
| Tệp tạm an toàn | Ghi `.part` trong thư mục riêng của app → `ExportDestinationService` ghi nguyên tử → xoá `.part` trong `finally` (kể cả lỗi giữa chừng) |
| Tệp > 8 MiB | Từ chối TRƯỚC khi đọc (`file.lengthSync()`), và kiểm lại trong codec (`tooLarge`) |
| JSON hỏng / UTF-8 lỗi / định dạng lạ / phiên bản lạ / phần lạ | Từ chối có mã lỗi, không crash, không ghi |
| Dấu vân tay không khớp | Từ chối (`fingerprintMismatch`) — phát hiện tệp bị sửa sau khi xuất |
| Bản ghi > 64 KiB / quá 50.000 bản ghi | Từ chối (`recordTooLarge` / `tooManyRecords`) |
| Quyền lưu bị từ chối / hết chỗ / huỷ / lỗi giữa chừng | Trả mã `permissionDenied` / `noSpace` / `cancelled` / `writeFailed`; dữ liệu cũ không bị đụng |
| Trùng ID + nội dung khác | Hiện số xung đột trong bảng xem trước; **không** tự chọn bản thắng, **không** ghi đè, **không** xoá; khi áp dụng chỉ thêm id mới, bỏ qua toàn bộ trùng/xung đột |
| Lỗi giữa chừng / restart khi khôi phục | Nhật ký ghi trước khi sửa Hive ⇒ rollback ngược trong phiên bằng `deleteIfMatches` nguyên tử; nếu tiến trình chết, **restart KHÔNG TỰ XOÁ khoá nào** (kể cả nội dung khớp), `pending`/hỏng khoá ghi mới và hiện nút «Bỏ qua nhật ký (giữ nguyên dữ liệu)» |

## 5. Bằng chứng & phần còn thiếu (nói thật)

- **Test thuần VM**: `test/files/local_backup_codec_test.dart` (được CI
  `app_analyze.yml` chạy qua bước `flutter test test/files`) — round-trip, loại
  trừ bí mật, trùng ID + sửa từ, tệp hỏng/lạ/quá lớn, dấu vân tay, idempotency,
  bất biến nguồn không mạng/không ghi Hive, Rule #5 i18n, kiểm chứng toàn bộ
  luồng ghi vào 5 kho đi qua `LocalBackupWriteGate`, và 7 test
  fail-before/pass-after gồm xen kẽ có kiểm soát đúng các khoảng
  `contains→put` / `read→delete`.
- **Cổng tĩnh local**: `python3 scripts/check_commit_ready.py` → `dart_glass_lint`
  0 lỗi, pack i18n 0 lỗi; `python3 tool/design_lint.py` không lỗi mới trên file
  thêm (baseline repo vẫn có các lỗi cũ); `python3 tool/lang_rollout_report.py`
  mọi locale đạt sàn (không thêm key ARB nên không làm tụt sàn T3).
- **Chưa có số liệu máy thật**: sandbox không có Flutter/Dart SDK ⇒ chưa chạy
  được `flutter test`, chưa build APK/IPA, chưa QA trên Android/iOS/Windows/Linux
  thật. Đây là oracle CI + QA thiết bị còn thiếu, **không** tuyên bố đã đạt QA thật.
- **Chưa làm / cần quyết**: gộp hai chiều cho bản trùng/xung đột (hiện chỉ bỏ qua
  và hiển thị, không tự chọn bản thắng), sao lưu SharedPreferences phân tán, tệp
  ngoài (PDF/audio/ảnh/model/từ điển), đồng bộ cloud, QA máy thật. Giới hạn đã
  biết: rollback dựa trên nhật ký bảo đảm toàn vẹn các khoá do chính phiên khôi
  phục thêm; nếu hệ thống mất điện ngay giữa lúc ghi nhiều khoá trước khi kịp
  chạy `recoverInterruptedRestore()`, trạng thái tạm thời có thể còn một phần bản
  ghi MỚI (không bao giờ xoá/ghi đè dữ liệu cũ) và sẽ được dọn ở lần mở tiếp theo.

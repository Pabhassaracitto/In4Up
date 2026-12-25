# OCR-SCAN-MULTIPAGE-001 — camera Android, tab Đọc và hợp đồng PDF

THƯ 40 / PR #393; nhánh `arena/2a482cb7-in4up`. Nhận việc: `bfe1a79`; nền: `c6e03ee59e2b632a3e0e6fb91dec26b47bd7d59e`. HUB `f6b588f` làm rõ “đồng bộ” là đưa kết quả vào tab Đọc, không phải cloud; THƯ 41 phụ trách xuất PDF. Nguồn yêu cầu: `docs/Bangiao/THU-40-OCR-SCAN-MULTIPAGE-001.md`. Không đổi version, không phát hành và không tự upload dữ liệu cá nhân.

## 1. Hành vi camera và giới hạn đã công bố

| Mục | Quyết định / bằng chứng |
|---|---|
| Camera Android | Tối đa **50 trang/tài liệu**, giữ nguyên thứ tự và một script đã chọn. `OcrStudyDocument.maxPages = 1000` là giới hạn dữ liệu khác, không phải giới hạn camera. |
| Số trang native/lượt | **20** nếu RAM tổng được native báo và ≥ **3 GiB**; ngược lại **10** (bao gồm không đo được RAM); không bao giờ vượt số trang còn lại. Precheck sẵn có vẫn chặn khi Google Play services thiếu/tắt hoặc RAM tổng được báo dưới khoảng 1,7 GiB; iOS dùng ảnh có sẵn. |
| Nhiều lượt | Khi lượt chạm giới hạn native và còn dưới 50 trang, hỏi “Tiếp tục quét” hoặc “Nhận dạng chữ”. Preview còn nút “Thêm trang” nếu chưa chạm 50. Từng lượt được copy nguyên vẹn trước khi công bố; lượt sau lỗi/hủy không xóa lượt trước. |
| Lưu và bộ nhớ | Ảnh quét copy vào thư mục cache riêng của phiên, không giữ toàn bộ ảnh gốc trong RAM; OCR chạy tuần tự. Tổng ảnh tối đa **256 MiB** (cả bản copy quét và snapshot đã xác nhận). Tập tạm thuộc phiên được dọn khi kết thúc; không xóa ảnh gốc. Manifest và ảnh đã xác nhận được copy sang app documents bằng rename nguyên thư mục; không ghi đè snapshot cũ. |
| Lỗi và tiến độ | Native Back là hủy, không báo lỗi; phiên bị hệ thống cắt/crash được phân biệt; plugin không trả lời sau **30 phút/lượt** hoặc trả `RESULT_OK` rỗng là lỗi có hướng dẫn. Trang OCR lỗi được giữ đúng slot; có thể sửa hoặc thử lại. Hủy/timeout dừng OCR sau trang đang xử lý; trang đã có chữ và ảnh còn lại có thể được xem/lưu. |
| Lưu khi không có chữ | Chỉ khi **mọi trang** thất bại và có ảnh: nút riêng “Lưu ảnh & trang chưa nhận dạng”; lưu manifest cục bộ, không thay văn bản đang đọc. Khi có chữ, nạp Đọc chỉ sau xác nhận; không nạp rỗng. |
| Bảo vệ job | Chống nhấn kép mở scanner; job mới/đổi tài liệu/dispose làm kết quả cũ không được nạp; hủy tiến độ ngừng yêu cầu OCR tiếp; native inference đang chạy không bị đóng cưỡng bức. |

Nền `c6e03ee` gọi `scanDocumentPages()` với mặc định `10` và không có vòng tiếp tục trong camera. Plugin `google_mlkit_document_scanner` 0.5.0 được pin; [mã Android tại `f29f844e8`](https://github.com/flutter-ml/google_ml_kit_flutter/blob/f29f844e8/packages/google_mlkit_document_scanner/android/src/main/java/com/google_mlkit_document_scanner/DocumentScanner.java) chuyển `pageLimit` thẳng xuống Google, giữ `pendingResult` đơn và có thể không trả lời nếu `RESULT_OK` không phân giải được. [Google issue #782](https://github.com/googlesamples/mlkit/issues/782) có báo cáo chỉ thấy 10 trang dù yêu cầu 50, nhưng không xác lập giới hạn cho mọi máy (maintainer không tái hiện, người báo sau đó nói đã chạy được). Vì vậy dùng nhiều lượt có giới hạn, không tuyên bố native hỗ trợ 50 trang trong một lượt. **QA Android thật / RAM thực / dung lượng / thời gian / Google Play services: chưa kiểm.**

## 2. Đường đi: tab Đọc và hợp đồng nguồn cho THƯ 41

| Đường đi | Hành vi / bằng chứng | Ranh giới |
|---|---|---|
| OCR camera → manifest | `ocr_scan_session.dart`, `ocr_flow.dart`, `ocr_study_store.dart`: giữ thứ tự trang, chữ đã sửa, script, trạng thái lỗi, ảnh copy, đường dẫn manifest; `RecentFilesService` ghi mục gần đây. | Lưu cục bộ; snapshot cũ không bị ghi đè. |
| Mở lại trong thư viện Đọc | `lib/screens/read_mode/widgets/library_screen.dart`: nhận manifest tại đường dẫn gốc, không copy riêng JSON vào `in4up_texts` (làm mất ảnh tương đối). Có chữ → nạp trực tiếp vào `TextProvider`; không có chữ → mở preview ảnh và giữ tài liệu đang đọc nếu người dùng hủy. | Mở lại đúng thứ tự; ảnh mất được báo, không bịa. |
| Tab Đọc: text và trang gốc | `TextProvider.loadTextFile` khôi phục map dòng→trang; `ReadModeScreen` có nút “Mở nguồn trang” cho manifest OCR; `OcrFlow.openCurrentPageSource` mở ảnh của dòng đang đọc, không thay text. Preview cho phép duyệt/sửa từng trang, kể cả trang OCR lỗi. | Chỉ ảnh/tài liệu còn trên thiết bị; không có cloud/cross-device. Nếu không có text, không giả vờ có chữ. |
| Cloud văn bản hiện có | `lib/services/text_library_service.dart`: Firestore `users/{uid}/text_library/{docId}`; `TextLibraryEntry.toFirestore` có title/content/category/wordCount/timestamps và `translations` / `translationMeta` nếu truyền. `TextProvider.saveCurrentTranslationsToCloud` hiện chỉ lưu cục bộ và có TODO. | Không có ảnh, manifest, nguồn trang hoặc script trong payload. Camera không gọi dịch vụ này. |
| PDF | THƯ 41 (`PDF-STUDY-EXPORT-001`) phụ trách bộ xuất. `PdfReaderExportRow`/`pdf_export_service.dart` có snapshot riêng tối đa 24 trang, không là bằng chứng camera xuất 50 trang. | THƯ 40 không thêm writer/UI PDF; không gọi ảnh là searchable. Xuất chỉ khi THƯ 41 nối và kiểm thử riêng. |

**Hợp đồng giao THƯ 41 / #393:** `OcrStudyStore.instance.load(path)` trả `OcrStudyDocument` theo manifest `.i4u-ocr.json`. `title`, `script`, `pages` (thứ tự bất biến), `plannedPages` và `partial`/`isPartial` là dữ liệu có thật. Mỗi `OcrStudyPage` chứa `text` (đã sửa, có thể rỗng), `imagePath` (ảnh camera bền, đặt cạnh manifest), `pdfPath`/`pdfIdentity`/`pdfPageIndex` cho nguồn PDF khác, và `recognitionFailed`. Ảnh camera được lưu `page-$i.image`, không phải đường dẫn cache; `File.exists/length` phải được kiểm trước khi xuất, thiếu ảnh phải báo trang. Đối với trang lỗi, giữ đúng slot; không tự điền chữ, không tự đổi trang thành hoàn chỉnh. Các trường này không đòi hỏi upload hoặc thay đổi mã acquisition/OCR của THƯ 40.

## 3. Kiểm chứng và QA

| Ca | Test / bằng chứng | Trạng thái |
|---|---|---|
| Camera → OCR → preview/sửa → lưu/reopen 11; 20; 21; 50; tiếp tục và thêm | `test/ocr/ocr_camera_multipage_test.dart` | Đã thêm; chưa có kết quả Flutter trong sandbox. |
| Thứ tự, số lượng, script, giữ tài liệu trước, per-page lỗi/retry, hủy, dispose/background, nhấn kép, mất ảnh tạm, lưu ảnh khi OCR thất bại | `test/ocr/ocr_camera_multipage_test.dart`, `ocr_camera_service_test.dart`, `ocr_scan_session_test.dart`, `ocr_study_store_test.dart`, `ocr_study_ui_test.dart` | Đã thêm/cập nhật; chưa có kết quả Flutter trong sandbox. |
| Native timeout/late reply, lỗi, hủy và guard | `test/ocr/ocr_scan_guard_test.dart` | Đã thêm ca silent timeout; chưa có kết quả Flutter trong sandbox. |
| Thư viện Đọc mở manifest đúng đường dẫn; tab Đọc mở ảnh của dòng hiện tại; chỉ ảnh khi OCR thất bại vẫn xem được | `test/ocr/ocr_camera_multipage_test.dart` | Đã thêm test widget cho thư viện/tab và kiểm `FileImage` đúng trang; chưa có kết quả Flutter trong sandbox. |
| Firestore không mang ảnh/manifest | `test/ocr/ocr_camera_service_test.dart` | Đã thêm; chưa có kết quả Flutter trong sandbox. Không fake đồng bộ cloud. |
| Android thật / Google Play services / 11+ / lưu mở lại / RAM-đĩa-thời gian | Cần thiết bị và ứng dụng build từ đúng SHA | **Chưa kiểm**: sandbox không có Flutter/Dart SDK hoặc `adb`/thiết bị. Chưa có phép đo RAM/đĩa/thời gian thực. |

Lệnh liên quan:

```sh
flutter test test/ocr --concurrency=1 -r expanded
flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings
python3 tool/generate_priority_native_pack.py --check
python3 tool/generate_legacy_ui_fallbacks.py
python3 tool/dart_glass_lint.py --quiet
python3 scripts/check_commit_ready.py
git diff --check
```

Kết quả tĩnh tại sandbox: `git diff --check`, generator priority (`4930 entry × 8 locale`), lint kính và parse cú pháp Dart bằng tree-sitter đã chạy; không thay Flutter. `generate_legacy_ui_fallbacks.py` đã báo **1080** override stale so sàn **1068** trên nền `c6e03ee` và trên cây việc (không tăng sàn; đối chiếu tập stale: không có mục mới hoặc được giải quyết). Cổng README tự cập nhật tại `57e4881`; `tool/refresh_readme_stats.py --check` đã xanh sau bot, không sửa README thủ công.

CI `6714bc7`: job `mlkit-language-regressions` đạt preview 50 trang nhưng test hết thời gian chờ save; bộ test PDF thử nghiệm cũng đỏ và đã bỏ theo phân công THƯ 41. CI `1f6c964` sau khi tăng thời gian chờ I/O và kiểm dialog đã đóng: 50 trang không còn có lỗi được ghi; lỗi duy nhất được annotation chỉ ra là fixture widget Đọc chưa mở Hive `settings`. CI `ae2ecad` sau khi mở Hive chỉ báo `MissingPluginException` cho event `connectivity_status` của widget Đọc. Đã mock event và dùng `TranslationService.forTest` trong fixture để tránh dịch thực; job `mlkit-language-regressions` tại `628838b` đã xanh (run `51724589228`). Cây hợp `28e1076` (HUB `6097714`): wide run `51724960590` xanh **8/8**; Nam châm, danh tính PR, Design, Docs stats và Read translation cũng xanh. GitHub báo `MERGEABLE/CLEAN`. Đối chiếu nền tĩnh `c6e03ee`: `scanDocumentPages()` mặc định `10`, không có vòng tiếp tục; cây hiện có `50` tổng, `20/10` mỗi lượt và vòng tiếp tục. Không chạy Flutter ở nền c6e03ee trong sandbox; kết quả pass-sau đến từ CI. Test giả không thay QA thiết bị.

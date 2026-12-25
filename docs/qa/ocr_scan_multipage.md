# OCR-SCAN-MULTIPAGE-001 — camera Android, đồng bộ và PDF

THƯ 40 / PR #393; nhánh `arena/2a482cb7-in4up`. Nhận việc: `bfe1a79`; nền: `c6e03ee59e2b632a3e0e6fb91dec26b47bd7d59e`. Nguồn yêu cầu: `docs/Bangiao/THU-40-OCR-SCAN-MULTIPAGE-001.md`. Không đổi version, không phát hành và không tự upload dữ liệu cá nhân.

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

## 2. Bảng đường đi: đồng bộ và PDF

| Đường đi | Hành vi hiện có / bằng chứng | Ranh giới |
|---|---|---|
| OCR camera → manifest | `lib/features/ocr/ocr_scan_session.dart`, `ocr_flow.dart`, `ocr_study_store.dart`: giữ thứ tự trang, chữ đã sửa, script, trạng thái lỗi, ảnh copy, đường dẫn manifest; `RecentFilesService` ghi vào mục gần đây. `TextProvider.loadTextFile` nhận manifest và khôi phục map dòng→trang. | Lưu cục bộ, không đồng bộ tự động. Snapshot cũ không bị ghi đè. |
| Đồng bộ thư viện văn bản | `lib/services/text_library_service.dart`: Firestore `users/{uid}/text_library/{docId}`; `TextLibraryEntry.toFirestore` có title/content/category/wordCount/timestamps và `translations` / `translationMeta` nếu truyền. `TextProvider.saveCurrentTranslationsToCloud` hiện chỉ lưu cục bộ và có TODO chưa gửi Firestore. | Không có trường ảnh, manifest, nguồn trang hoặc script trong payload; không có chứng cứ ảnh được chuyển sang thiết bị khác. Camera không gọi dịch vụ này. Không tự kết luận “đồng bộ” là cloud. |
| PDF trong OCR | Preview có nút **Xuất PDF ảnh (không có lớp chữ)**. `ocr_scan_pdf.dart`: mỗi trang một JPEG theo thứ tự, metadata EXIF/GPS/ICC bị bỏ, PNG/alpha xử lý tuần tự; share sheet chỉ mở khi người dùng bấm. `share_plus` nhận đường dẫn file; không có upload tự động. | 1–50 trang, tối đa 256 MiB tổng và 16 MiB / 24 megapixel mỗi ảnh đầu vào. Không có lớp chữ, không searchable, không có bản dịch, không tự đồng bộ. Ảnh gốc của mọi trang phải có. |
| PDF export của PDF Reader | `lib/features/pdf_reader/services/pdf_export_service.dart`: chức năng snapshot riêng, giới hạn 24 trang, không phải bằng chứng OCR camera xuất 50 trang. | Không dùng làm đường xuất OCR camera; OCR có writer riêng được kiểm thử. |

Câu hỏi để HUB hỏi Owner nếu cần mở rộng: “Đồng bộ” có nghĩa là (a) chỉ văn bản và bản dịch qua thư viện tài khoản, (b) cả ảnh/manifest để mở lại trên thiết bị khác, hay (c) chỉ giữ thứ tự/nội dung trong cùng tài liệu? Nếu cần (b), phải xác nhận phạm vi và quyền riêng tư trước khi thiết kế upload; không làm trong THƯ 40. PDF ảnh đã có; nếu cần PDF searchable (lớp chữ), cần yêu cầu riêng và không được gọi bản hiện tại là searchable.

## 3. Kiểm chứng và QA

| Ca | Test / bằng chứng | Trạng thái |
|---|---|---|
| Camera → OCR → preview/sửa → lưu/reopen 11; 20; 21; 50; tiếp tục và thêm | `test/ocr/ocr_camera_multipage_test.dart` | Đã thêm; chưa có kết quả Flutter trong sandbox. |
| Thứ tự, số lượng, script, giữ tài liệu trước, per-page lỗi/retry, hủy, dispose/background, nhấn kép, mất ảnh tạm, lưu ảnh khi OCR thất bại | `test/ocr/ocr_camera_multipage_test.dart`, `ocr_camera_service_test.dart`, `ocr_scan_session_test.dart`, `ocr_study_store_test.dart`, `ocr_study_ui_test.dart` | Đã thêm/cập nhật; chưa có kết quả Flutter trong sandbox. |
| Native timeout/late reply, lỗi, hủy và guard | `test/ocr/ocr_scan_guard_test.dart` | Đã thêm ca silent timeout; chưa có kết quả Flutter trong sandbox. |
| PDF 11/21/50, thứ tự/payload/xref/stream lengths, title Unicode, PNG transparency, EXIF/GPS, lỗi/hủy atomic | `test/ocr/ocr_scan_pdf_test.dart` | Đã thêm; chưa có kết quả Flutter trong sandbox. |
| Firestore không mang ảnh/manifest; nút PDF gọi callback rõ | `test/ocr/ocr_camera_service_test.dart`, `ocr_camera_multipage_test.dart` | Đã thêm; chưa có kết quả Flutter trong sandbox. Không fake đồng bộ cloud. |
| Android thật / Google Play services / 11+ / lưu mở lại / PDF | Cần thiết bị và ứng dụng build từ đúng SHA | **Chưa kiểm**: sandbox không có Flutter/Dart SDK hoặc `adb`/thiết bị. Chưa có phép đo RAM/đĩa/thời gian thực. |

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

Kết quả tĩnh tại sandbox: `git diff --check`, generator priority (`4932 entry × 8 locale`), lint kính và parse cú pháp Dart bằng tree-sitter đã chạy; không thay Flutter. `generate_legacy_ui_fallbacks.py` đã báo **1080** override stale so sàn **1068** trên nền `c6e03ee` và trên cây việc (không tăng sàn; đối chiếu tập stale: không có mục mới hoặc được giải quyết). `scripts/check_commit_ready.py` cũng báo số liệu README lệch; THƯ cấm sửa README. CI của PR phải được đối chiếu đúng SHA; test giả không thay QA thiết bị.

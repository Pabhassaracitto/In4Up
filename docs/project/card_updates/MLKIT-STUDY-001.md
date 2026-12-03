# MLKIT-STUDY-001 — Báo cáo triển khai

Ngày 2026-12-03 · nhánh `arena/2e233497-in4up` · **doing**.
Implementation `3008187`, hardening/test I/O `a34c3d5`; CI host đã xanh, còn review/QA native.

## Audit và lỗ hổng đã sửa

Ma trận chi tiết tại ADR-0075. Không xây lại OCR subsystem:

| Đường đi | Giữ lại | Bổ sung/sửa |
|---|---|---|
| Gallery một/nhiều ảnh | picker, ML Kit, timeout/cancel | chọn hệ chữ, tiến độ, partial có nhãn, giữ page→image |
| Android Scanner | precheck, Play services guidance, watchdog | dùng cùng script và snapshot nhiều trang; Gallery fallback cũ giữ nguyên |
| PDF một trang/range/all | scope, BGRA raster, blank/stride guards, text-layer skip, retry render | script snapshot, giữ PDF identity/index, preview theo trang |
| Preview | sửa tay, AI refine/compare | editor từng trang, next/back không mất sửa, AI chỉ trang hiện tại |
| Save/reopen | pipeline TextProvider/Read/Translate/vocab hiện có | immutable manifest + copy ảnh, recent library, mở lại không OCR và không mất sửa |
| PDF TT | applyMergedOcrText hiện có | chỉ áp **bản đã sửa sau xác nhận và lưu thành công**, không áp trước preview |

## Dữ liệu và provenance

- `OcrStudyDocument`/`OcrStudyPage`, schema version 1:
  `study.i4u-ocr.json`, title/script/partial/plannedPages, pages[].text;
  ảnh tương đối nội bộ, hoặc PDF path + `PdfFileIdentity` + pageIndex.
- `OcrStudyStore`: staging cùng filesystem → copy ảnh → flush manifest →
  rename thư mục. Giới hạn manifest 16 MiB, ảnh tổng 256 MiB, 1000 trang;
  version/path traversal validation. Lỗi/cancel không publish manifest dở.
- Không overwrite/GC snapshot cũ, không xóa nguồn từ đã lưu. Bỏ mục recent
  chỉ bỏ metadata, không xóa nguồn. PDF không bị copy ngầm cả cuốn.
- Ref additive `ocrDocument`, `manifest#ocr-page=N`. Mỗi trang được tách dòng
  riêng bằng splitter hiện có; các đường lưu từ dùng line-aware ref.
  Bật/tắt auto-split giữ trang; sửa toàn văn ngoài preview bỏ map thay vì đoán.
- Reopen từ Knowledge mở đúng trang trong preview, vẫn giữ nội dung sửa.
  Nút nguồn mở ảnh zoom hoặc PDF đúng trang sau re-stat identity mới; nguồn
  mất/thay báo rõ nhưng text vẫn còn. Không tạo fake file path/rect;
  không đổi quy ước PDF y-up hoặc dữ liệu PDF cũ.
- `ocrImage` legacy vẫn đi đường quét lại như trước. Library load nhận diện
  manifest, không đọc JSON thành văn bản học.

## Lifecycle / thất bại

- Job guard theo provider + revision: job mới, đổi tài liệu, context dispose
  hoặc PDF controller dispose chặn late result. Progress chỉ gỡ route của nó;
  đóng route hủy token. Native inference chỉ đóng recognizer khi kết thúc.
- Multi-image lỗi/hủy giữ các trang hoàn thành; PDF giữ partial hiện có.
  Preview hiển thị partial và số trang, user chọn Nạp hoặc Hủy; không silently
  coi partial là đủ. Thử lại bằng hành động quét/chọn range hiện có.
- Lưu nguồn và recent metadata strict trước khi nạp/áp PDF text. Storage
  thất bại báo lỗi, không đổi bài đang đọc; staging được dọn. Nếu manifest
  đã publish nhưng ghi recent thất bại, snapshot có thể orphan; cố ý không
  xóa vì tránh hủy evidence không chắc chắn. Chưa có GC/recovery browser.
- Không tự ép ngôn ngữ dịch/TTS từ lựa chọn OCR script hoặc dự đoán.

## Tests và bằng chứng

- `ocr_study_store_test.dart`: restart round-trip bản sửa/script/partial,
  nguồn ảnh gốc bị xóa, immutable old references, missing saved image,
  failure cleanup, stale publication, traversal/version, invalid PDF anchor.
- `ocr_study_ui_test.dart`: provider page→line sau load/re-split, legacy,
  next/back editor, picker, locale, job invalidation; confirmation
  accept/cancel/stale/storage failure và callback PDF apply chỉ sau accept.
- CI host chạy cả `test/ocr` trong job ML Kit cùng language-ID/translation/TTS
  regressions; wide oracle tiếp tục test PDF/OCR guard/Knowledge/Vocabulary/
  Read và compile web. Không thay engine review/SM-2/DSP/FFI.
- `47198188168` bắt test I/O fake-clock sai trong bản đầu; đã sửa ở `a34c3d5`.
  Bản cuối `d3b2f72` đã xanh run **47199882887**; xem bằng chứng bên dưới.
- Priority native pack generator check và `git diff --check`: qua.
- Generator legacy fallback toàn repo hiện báo 1062 override stale ở
  catalog cũ (đã tái hiện cùng số lỗi trên archive baseline `bf64b53`) (ví dụ template giọng mẫu), không tái sinh/xóa catalog hàng loạt.
  Nhãn mới dùng pack priority có English canonical fallback; không nới guard.

## Chưa nghiệm thu / giới hạn công khai

- Chưa QA scanner/Gallery/PDF trên thiết bị Android/iOS, process kill/restart
  OS thật, native model link hoặc đo binary delta; CI file round-trip không
  phải bằng chứng máy thật. Card không chuyển done.
- PDF chuyển đường dẫn được báo mất nguồn; chưa có relink picker/tìm theo
  identity toàn thư viện. Snapshot ảnh lưu app-local, không export/sync ngầm.
- Không có phát hiện hệ chữ tự động, camera live, handwriting, GenAI hoặc
  language-pack download bootstrap. Hệ chữ ngoài Latin/Chinese/Devanagari
  không được quảng cáo là native OCR hỗ trợ.

## Kết quả chốt CI host — 20:57 UTC

- Code `d3b2f72`, [App Analyze run 47199882887](https://github.com/Pabhassaracitto/In4Up/actions/runs/47199882887): **success 6/6**:
  - `analyze-and-locale-test`: full analyzer, locale/Rule 5 và hồi quy rộng OCR/PDF/Read/TTS.
  - `mlkit-language-regressions`: cả thư mục `test/ocr` + Language-ID/source pinning/TTS routing.
  - `web-build-validation`: compile entrypoint web, không publish.
  - `knowledge-regressions`, `vocabulary-tools`, `review-audio-regressions`: success.
- [Docs stats 47199882977](https://github.com/Pabhassaracitto/In4Up/actions/runs/47199882977): success.
- `b830ea2` còn lỗi finder test nút Hủy bị trùng loại với nút AI;
  `d3b2f72` dùng key riêng, giữ nguyên test/các nhánh accept/cancel/stale/failure,
  không skip hoặc nới assertion để làm xanh. Các run cũ được lưu làm lịch sử;
  hai run superseded 47198497637/47198857162 đã hủy để tiết kiệm runner.
- Native build/link, binary delta, QA thiết bị và review ADR vẫn chưa nghiệm thu.
  **Giữ card doing**, không tuyên bố release-ready chỉ vì host CI xanh.

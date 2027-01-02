# THƯ-42 · So sánh backend hiển thị `.docx` trước khi chọn phương án

**Trạng thái (02/01/2027):** *tạm dừng quyết định nhập bộ đọc DOCX riêng*.
PoC bố cục Flutter **giữ nguyên mã + test** nhưng **TẮT mặc định**
(`--dart-define=DOCX_LAYOUT_POC=true` mới bật), dùng làm **dự phòng** và để so sánh.
Phần **xuất `.docx` nội dung học** giữ nguyên (nghiệp vụ riêng, không phụ thuộc cờ).

**Chốt của owner cùng ngày — "Artefact" đã xác định rõ:** đó là repo GitHub
**[`ArtefactApp/Artefact`](https://github.com/ArtefactApp/Artefact)** (engine Rust đọc
Word/Excel/PowerPoint/PDF ở bố cục gốc). In4Up **build engine của nó thành gói riêng**,
ai cần thì tải về rồi **nhập gói** để tích hợp — người không cần thì APK **không nặng thêm**.
Gói đó là **Tầng 2 — Engine pack** của PLAN-065 §13; phần Phase 2–4 (vendor submodule,
shim C-ABI `in4up_doc_ffi`, package `in4up_docs`, corpus đối chiếu) do nhánh
`arena/97d1779c-in4up` (head đã xem: `8b784182`) và các nhánh con sở hữu.
Nhánh THƯ-42 **không** viết lại installer/loader; chỉ sở hữu **điểm quyết định mở tệp**.

## 1. Trước → sau (đối chiếu bắt buộc khi hạ mặc định)

| Hạng mục | Trước THƯ-42 (base `f6b588f7`) | `d50936df` | **`33e402b2`** | **Head này (có thanh ghi engine)** |
|---|---|---|---|---|
| Mở `.docx` ở tab Đọc | nhánh **văn bản** | màn đọc bố cục | cờ TẮT ⇒ văn bản | gói engine đã cài ⇒ **engine**; không gói + cờ BẬT ⇒ **PoC**; còn lại ⇒ **văn bản** |
| Màn đọc gần nguyên bản (PoC) | không có | mặc định | chỉ khi bật cờ | chỉ khi bật cờ **và** chưa có engine |
| Tra từ / đọc to / chọn câu | trên chữ `TextSourceLoader` | như cũ | **không đổi** | **không đổi** (chữ vẫn nạp trước khi mở, cả khi mở bằng engine) |
| Xuất `.docx` nội dung học | không có | có (ADR-0029) | giữ nguyên | **giữ nguyên**, không phụ thuộc cờ/gói |
| Sổ "gần đây" / bản sao app / quyền | tệp văn bản | `.docx` | không đổi | **không đổi** |
| Cờ build | — | không có | `DOCX_LAYOUT_POC` | `DOCX_LAYOUT_POC` (mặc định `false`) |
| Phụ thuộc mới trong APK | — | 0 | 0 | **0** (engine là gói tải riêng) |

## 2. Artefact là gì và được đóng gói thế nào

| Mục | Giá trị | Nguồn |
|---|---|---|
| Repo engine | `ArtefactApp/Artefact` — Rust, `engine/` (WordCraft/DeckCraft/GridCraft/PDF), 157 tool headless | PLAN-065 §2 |
| Rev đã khảo sát / ghim | `da4a92942a02f5716d566e53705bdc7a9a6b213e` (2026-12-29) | `third_party/ARTEFACT_VENDOR.md` (nhánh PLAN-065) |
| Lớp nối | submodule `third_party/artefact` → shim C-ABI `packages/in4up_docs/rust` (`in4up-doc-ffi`) → package Dart `packages/in4up_docs` | PLAN-065 §5.2, §10.1 |
| Dung lượng engine | `libartefact.so` arm64 **strip 36,8 MB** (run `52663011345`); `.so` của shim đo ở workflow `in4up_docs_build.yml` (≈41 MB theo §10.1) | `ARTEFACT_VENDOR.md`, PLAN-065 §10.1 |
| **Cách phân phối (chốt)** | **Gói riêng, tải khi cần**: `.i4upack` (`PackType.nativeEngine`) ở GitHub Release + SHA256SUMS; **nhập từ file cục bộ** là đường chính thức ngang hàng tải trong app | PLAN-065 §13.2, §13.7 điểm 4 |
| Nơi cài | `extension_packs/doc_engine/<engineVersion>/<abi>/`, verify sha256 **trước** khi nạp, đổi tên atomic, registry một bản active | PLAN-065 §13.2, §13.4 |
| Cổng bật/tắt | `DocumentEngineGate.isAvailable()` = đúng nền tảng **và** pack đã cài **và** `apiVersion` khớp (shim báo `in4up_doc_api_version()`) | PLAN-065 §13.2 |
| Nền tảng | Android arm64 + Windows/Linux: nạp bằng đường dẫn tuyệt đối. **iOS: KHÔNG có engine** (chốt (a), §13.7 điểm 3) ⇒ tính năng tự ẩn. Web ngoài phạm vi | PLAN-065 §13.2, §13.7 |
| Giấy phép | Lõi **MIT OR Apache-2.0**; **model OCR của rust-ocrs là CC-BY-SA-4.0** — phải kiểm có nhúng vào `.so` không trước khi phát hành gói (dự kiến OCR qua ML Kit ở tầng trên) | `ARTEFACT_VENDOR.md` §Giấy phép |

**APK không tăng vì engine**: engine là Tầng 2, không bundle; `size_guard.yml` giữ baseline
core. Cái *có* tăng là **dung lượng khi người dùng chọn cài gói** — đo riêng, không cộng baseline.

## 3. Hợp đồng đã nối ở nhánh này (head hiện tại)

`lib/features/docx_reader/docx_layout_backends.dart` — **thanh ghi** để gói engine tự cắm
vào khi nó nạp xong (`registerEngine(DocxLayoutBackend(id, isAvailable, open))`), và
`DocxOpenSeam.layoutRouteFor()` chọn theo thứ tự:

1. **engine** — nếu đã cắm và `isAvailable()` trả `true`;
2. **PoC Flutter** — nếu cờ `DOCX_LAYOUT_POC` bật;
3. **`null`** ⇒ đi đường **văn bản** như trước THƯ-42 (không dựng trình đọc thứ hai).

**Fail-closed**: `isAvailable` ném lỗi, `open` ném lỗi, hay trả `null` ⇒ coi như *không có
engine* và rơi xuống mức kế tiếp; chữ vẫn được nạp vào `TextProvider` **trước** khi mở nên
người dùng luôn đọc được. Test khoá cả 8 ca: `test/docx_reader/docx_open_flow_test.dart`,
nhóm "Engine pack cắm ngoài (Artefact/PLAN-065)".

Việc **chưa** làm ở nhánh này (và **không nên** làm trùng): tải/giải nén/verify `.i4upack`,
nạp `.so`, `DocumentEngineGate`, Extension Centre, sheet "Cần Document Engine (~35–50 MB)
để mở nguyên bản — Tải về" — đều thuộc PLAN-065 (Tầng 2) và Phase 2–4.

## 4. Ma trận 7 tiêu chí HUB yêu cầu (cùng bộ mẫu)

| Tiêu chí | (A) **Engine pack Artefact** | (D) PoC Flutter (hiện có) | Văn bản thuần (đường cũ) |
|---|---|---|---|
| Độ giống Word | Cao nhất về thiết kế: WordCraft render **theo trang** (bảng, ảnh, header/footer, đa cột…) — **chưa đo trên máy thật**, cần ảnh đối chiếu Word/LibreOffice | Trung bình–tốt trong phạm vi kiểm: đoạn/run, tiêu đề, list, bảng, ảnh, header/footer phần đầu; **không** trang cố định, **không** cột, không font nhúng | Không bố cục |
| Tra từ / TTS | **Phải kiểm**: engine vẽ trang; chữ cho tra từ/TTS vẫn lấy từ `TextProvider` (đã nạp song song) — chưa chứng minh trên máy | Có — cùng pipeline `TextSourceLoader` | Có |
| Dung lượng | **+0 cho người không cài**; gói khi cài: `.so` 36,8 MB strip → ZIP ước ~35–50 MB, **chưa đo bản phát hành** | +0 (mã trong APK ≈79 KB nguồn; APK delta chưa đo) | +0 |
| RAM | **Chưa đo** (engine + bitmap trang) | Trần cấu trúc: tệp ≤80 MiB · phần ≤64 MiB · tổng ≤128 MiB · ảnh ≤32 MiB & ≤16 MP/ảnh, ≤64 MP/tài liệu | Thấp nhất |
| Tốc độ | **Chưa đo** trên máy; build release engine ~20 phút (máy tác giả PLAN-065) | CI: mỗi mẫu parse **< 5 s**; số thật in ở `DOCX_METRIC` (step 88) | Nhanh nhất |
| Lỗi / fail-closed | Gate `isAvailable()` + verify sha256 + apiVersion; lệch ⇒ **ẩn tính năng**, không crash. Nhánh này thêm fail-closed ở tầng route | Từ chối tệp hỏng/mật khẩu/`.doc`/quá trần/khai man; có cảnh báo phần bị bỏ | Báo "không đọc được" |
| Không có mạng | Engine **không có quyền INTERNET**; cài gói xong là chạy offline. Nhập từ file cục bộ cũng offline | 100% offline | 100% offline |

**Bộ mẫu chung (không đổi giữa backend)** — `test/docx_reader/docx_fixture.dart`:
`vietnameseRichDocx()`, `tableImageHeaderDocx()`, `complexDocx(paragraphs: 400)`.

```bash
flutter test test/docx_reader/docx_zip_safety_test.dart -r expanded | grep DOCX_METRIC
```

Dòng in: `sample, file_bytes, parse_ms, blocks, chars, images, image_bytes, warnings`.

Đo trên máy thật (Android, cùng tệp, cùng thiết bị): `adb shell dumpsys meminfo <pid>`
trước/sau khi mở, thời gian tới trang đầu, chế độ máy bay bật, logcat; **cả hai backend**
trên **đúng 3 mẫu trên**.

## 5. Cách chọn (gác cứng trước, so sánh sau)

**Gác cứng (một tiêu chí trượt là loại):**
1. Chạy **offline hoàn toàn** trên Android.
2. **Không mất nội dung**, không đổi/ghi tệp nguồn.
3. **Tra từ/đọc to vẫn dùng được** khi đang xem bố cục.
4. Không thêm phụ thuộc/thương mại khi chưa duyệt; **không bundle engine vào APK**.

**So sánh sau gác cứng:** độ giống Word → tốc độ/RAM trên máy yếu → dung lượng gói →
công sức duy trì. Nguyên tắc đã chốt: engine là **Tầng 2 tải khi cần**; PoC là **dự phòng**
cho người không cài gói / nền tảng không nạp được `.so` (iOS, web).

## 6. Còn cần quyết / cần đo

1. **Ai đo trên máy thật** (sandbox không có thiết bị): RAM, tốc độ trang đầu, ảnh đối chiếu
   Word, và câu hỏi "tra từ/TTS khi đang ở chế độ engine".
2. **Bản phát hành gói đầu tiên (S5)**: đo dung lượng ZIP thật, kiểm kê giấy phép
   (đặc biệt model OCR CC-BY-SA-4.0 không được nhúng vào `.so`), rồi mới công bố URL + sha256.
3. **Chỗ đăng ký engine vào thanh ghi này** — khi PLAN-065 merge: gọi
   `DocxLayoutBackends.registerEngine(...)` ngay sau khi `DocumentEngineGate` báo sẵn sàng,
   và `unregisterEngine()` khi người dùng gỡ gói. Không cần sửa nhánh THƯ-42.
4. iOS: engine **không có** (chốt (a)). PoC Flutter là Dart thuần nên **chạy được trên iOS** —
   nếu owner muốn iOS vẫn có bố cục nhẹ thì chỉ cần bật cờ ở build iOS, nhưng đây là quyết
   định riêng (chưa làm, chưa đo).

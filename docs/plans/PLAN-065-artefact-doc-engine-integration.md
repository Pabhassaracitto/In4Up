# PLAN-065 — Tham vấn: tích hợp Artefact (PdfCraft engine) vào In4Up

> Trạng thái: **OWNER ĐÃ DUYỆT HƯỚNG ĐI (2026-12-29)** — "đồng ý các điều
> trên, tiến hành", kèm yêu cầu mindmap bước sau gắn được ảnh/âm thanh và
> ôn Anki ngay trên nút (§14, Phase 4b). Đợt thi công đầu ngay sau duyệt:
> Phase A nhập XFDF, mindmap cơ bản hai chế độ, workflow spike engine —
> cả ba đã vào code và CI đã xanh (App Analyze + spike engine + các lane hồi quy), còn chờ QA máy thật (chi tiết tiến độ ở §10.1).
> Đợt hai (2026-12-30, owner duyệt "thực hiện như khuyến nghị"): S1 vendor
> engine dạng submodule + S3 shim C-ABI `in4up-doc-ffi` và package
> `in4up_docs`, kèm đường **nhập gói engine từ file cục bộ** ngang hàng với
> tải từ mạng (§13.7 điểm 4) — **đợt hai đã xanh trên CI** (shim host test +
> build Android arm64 ra `.so` 41MB, App Analyze wide oracle, lane hồi quy;
> chi tiết §10.1). **Đợt ba (S4+S6) cũng đã xanh** (§10.2): corpus PDF đối
> chiếu pdfrx đạt ngưỡng T1–T6, toạ độ cần lớp chuyển đổi (đã có trong
> package). Còn lại: quyết iOS (§13.7 điểm 3 — S6 đã cho đầu vào), Phase 1.
> ADR chính thức (đề xuất ADR-0103) viết sau khi spike Phase 0 qua cổng.
> Nguồn: owner — *«hãy xem dự án github artefact và suy xét xem chúng ta có
> thể tận dụng gì để tích hợp vô in4up và nó sẽ trở nên ra sao»*.
> Dự án được xác định là **[ArtefactApp/Artefact](https://github.com/ArtefactApp/Artefact)**
> (tên trùng khớp duy nhất trên GitHub ở quy mô này; nếu owner ý chỉ một repo
> "artefact" khác thì cho biết để khảo sát lại).
>
> Số liệu Artefact đo từ bản clone ngày 2026-12-29, commit `da4a929`
> ("Merge pull request #346"). Số liệu In4Up đo từ repo này tại base
> `3cfd6c5`. Mọi con số đều ghi nguồn; chỗ nào là ước lượng sẽ ghi rõ.
>
> **Bổ sung cùng ngày (§13):** owner đề xuất giải bài dung lượng bằng mô
> hình **"Core nhẹ sạch bong + Plug-in tải khi cần"** — phần cơ bản đáp
> ứng chuyên nghiệp ngay khi cài, phần mở rộng nặng tự gắn vào khi người
> dùng cần. Mục 13 biến ý tưởng đó thành thiết kế cụ thể trên hạ tầng
> sẵn có và là hướng khuyến nghị thay cho câu hỏi dung lượng mở ở §11.1.

---

## 1. Tóm tắt kết luận (đọc 30 giây)

1. **Đừng nhúng app Artefact vào In4Up.** UI của nó là Kotlin/Jetpack Compose,
   Android-only, triết lý "không quyền INTERNET" — xung đột trực tiếp với
   In4Up (Flutter đa nền tảng, Firebase sync, BYOK cloud AI). Phần UI chỉ
   đáng *học* (§9), không đáng mang code.
2. **Cái đáng lấy là engine Rust** (`engine/` trong repo Artefact = PdfCraft
   của storytold + WordCraft/DeckCraft/GridCraft/LightCraft): 829 file `.rs`,
   ~446 nghìn dòng, **157 công cụ tài liệu** (gộp/tách/nén/bảo vệ trang,
   sửa chữ trong PDF, điền form, ký số, redact, kiểm tra accessibility,
   xuất PDF/A…), và khả năng *render nguyên bản* Word/Excel/PowerPoint —
   những thứ In4Up hiện **không có** (§3).
3. **Cách lấy đúng đường:** giữ nguyên PDF reader học tập hiện tại
   (pdfrx/PDFium — đã nghiệm thu nhiều wave, có geometry ADR-0003…),
   thêm engine Artefact như một **"Document Engine" headless đứng sau cổng
   tài liệu thống nhất**, nối bằng một lớp **C-ABI/JSON mỏng tự viết**
   (đúng tiền lệ SEA-G2P/UltraTimeStretch trong repo này), KHÔNG sinh
   binding UniFFI cho Dart lúc này vì toolchain chưa sẵn (§5.2).
4. **Lộ trình:** Phase A (tích hợp lỏng, vài ngày) → Phase 0 spike có
   tiêu chí go/no-go → Phase 1 công cụ xử lý PDF → Phase 2 đọc Office
   nguyên bản chảy vào đường ống học sẵn có → Phase 3 sửa/ký/redact.
   Phase "thay pdfrx bằng renderer của Artefact" chỉ xét sau cùng, khi
   Phase 1–2 đã chứng minh giá trị (§7).
5. **In4Up sẽ trở thành:** Artefact cho In4Up *đôi tay* xử lý tài liệu;
   In4Up giữ *bộ não* học tập (IPA/CEFR, TTS + time-stretch, shadowing,
   SM-2/FSRS, Knowledge graph, Evidence neo đúng trang). Kết quả là một
   "study studio" mà **mọi tài liệu đời thật** — PDF, Word, Excel,
   PowerPoint, bản scan, biểu mẫu — đều vào được *cùng một vòng lặp học
   khép kín*. Artefact không có vòng lặp học; các bộ Office không có trí
   nhớ. Đó là hào sâu (chi tiết ở mục 8).

---

## 2. Artefact là gì (số liệu đo thật)

| Mục | Giá trị |
|---|---|
| Repo | `ArtefactApp/Artefact` (trước là ClearPDF), tạo 2026-02-10 |
| Độ sống | 1.194★, 126 fork, 48 issue mở; push mới nhất 2026-12-29 (ngày khảo sát) |
| Bản phát hành | `v3.0.0-beta.13` (2026-12-18), vẫn **beta**; APK arm64-v8a 105.100.153 B (~105 MB), universal 376 MB |
| App (`android/`) | Kotlin + Jetpack Compose, 239 file `.kt`, 56.541 dòng; min Android 10 (API 29), targetSdk 37 |
| Engine (`engine/`) | Rust, 829 file `.rs`, ~446.000 dòng (gồm `vendor/` đã patch); 34 crate `pdfcraft-*` + mobile bridge |
| Bridge (`engine/mobile`) | `artefact-mobile` → `libartefact.so`, UniFFI **ghim cứng `=0.32.2`**; chính bridge ~6.951 dòng/13 file |
| Tool surface | **157 tool** trong `engine/crates/automation/src/tools.rs`, gọi qua `MobileSession.execute(name, args_json)`. Tên tool: `doc_batch, page_rotate/delete/move/insert/extract/duplicate/replace, doc_combine/split/reduce/optimize/flatten, doc_unprotect, doc_watermark/background/remove_marks, redact_*, form_*, sign_*, comment_*, layer_*, accessibility_* (≈20 tool), pdfa_verify/convert, js_run, ocr_recognize*, text_edit, doc_compare, measure_*…` |
| Office | WordCraft (docx/doc/odt/rtf: render trang + sửa đoạn + xuất 8 định dạng), DeckCraft (pptx: slide = trang + present mode), GridCraft (xlsx/xlsb/ods/csv: lưới + công thức + biểu đồ), LightCraft (pipeline sửa ảnh) |
| Nguồn engine | storytold/pdfcraft (+ wordcraft/deckcraft/gridcraft/lightcraft) — cùng một gia đình, cùng giấy phép (§6); crates `hayro` (render PDF) và `lopdf` được vendor kèm patch |
| Triết lý | Offline tuyệt đối: manifest **không khai quyền INTERNET**, không analytics, không tài khoản; OCR bằng bundle ML Kit (app) / model ocrs (engine) |
| Toolchain | Rust **1.99.0** ghim trong `engine/rust-toolchain.toml` (edition 2024, MSRV 1.95), `unsafe_code = forbid` ở workspace lints; build release đầu tiên ~20 phút trên máy PC của họ (HANDOFF.md) |
| Dung lượng engine | `libartefact.so` ≈ 58 MB (arm64) ở mốc đã có WordCraft (HANDOFF.md); APK "fast" tăng 49 MB → 76 MB sau WordCraft |

Điểm mấu chốt về cấu trúc: **engine là headless, tách khỏi UI egui desktop**
gốc của PdfCraft (crate `pdfcraft-automation` build với `default-features =
false`). Phần Android duy nhất trong bridge là `android_logger` (cfg
`target_os = "android"`) và vài đường dẫn font Android trong các crate
vendor của Word/Deck. Tức là engine *vốn đã đa nền tảng* — nó sinh ra cho
desktop trước khi lên điện thoại. Đây là lý do tích hợp khả thi (chi tiết
ở §5.1).

---

## 3. In4Up hiện tại ở mảng tài liệu: có gì, thiếu gì

### 3.1 Đã có (đừng phá)

- **PDF reader học tập** trên pdfrx/PDFium (`lib/features/pdf_reader/`, 49
  file): render + text layer, tap-từ → sheet tra từ, IPA/CEFR tô màu,
  TTS karaoke theo câu/dòng, dịch trang, OCR trang/hàng loạt bằng ML Kit,
  outline, tìm kiếm, thumbnail, theme đọc, annotation sidecar JSON + **xuất**
  XFDF, xuất bản chụp PDF tự viết (giới hạn 24 trang), vị trí đọc bền theo
  `PdfFileIdentity` md5(size|mtime), quy ước rect PDF y-up khoá bởi ADR-0003
  và `pdf_geometry.dart`.
- **Cổng nhập thống nhất**: `IncomingFileClassifier` nhận diện cả chữ ký
  byte OOXML `.docx`; `UnifiedReadImportService` nhận
  `pdf, txt, docx, md, srt, lrc, json`; router chép file vào thư mục bền
  vững trước khi mở (PSRC-222).
- **.docx chỉ trích text** vào Text Studio — mất dàn trang, bảng, hình.
- Hạ tầng phân phối nặng đã có sẵn: Great Library pack (`.i4upack` ZIP +
  manifest + sha256 + tải từ nguồn), model centre tải-khi-dùng (dịch ML Kit,
  Tipiṭaka packs), size guard CI so dung lượng release với baseline.

### 3.2 Chưa có (đo bằng grep trong `lib/` ngày khảo sát)

| Năng lực | In4Up hôm nay | Artefact engine |
|---|---|---|
| Sửa trang PDF (xoá/di chuyển/chèn/xoay/trích trang) | ❌ | ✅ `page_*` |
| Gộp/tách/nén tối ưu/bảo vệ bằng mật khẩu PDF | ❌ | ✅ `doc_combine/split/reduce/optimize/unprotect` |
| Ghi chú **thật trong file** (comment/reply/status/layer) | ⚠️ sidecar ngoài file; XFDF xuất 1 chiều, **không nhập lại** | ✅ comment nằm trong PDF |
| Điền form AcroForm, chữ ký số + xác minh, redact thật | ❌ | ✅ `form_*`, `sign_*`, `redact_*` |
| Sửa chữ sẵn có trong PDF | ❌ (chỉ có snapshot đốt ảnh tự viết) | ✅ `text_edit` (glyph-level, undo/redo) |
| Kiểm tra/khắc phục accessibility, PDF/A | ❌ | ✅ `accessibility_*`, `pdfa_*` |
| Đọc .docx **nguyên dàn trang** (bảng, hình, header) | ❌ chỉ trích text | ✅ WordCraft render → cùng text-layer như PDF |
| Mở .xlsx/.pptx | ❌ không có đường nào | ✅ GridCraft grid; DeckCraft slide + present |
| Sửa ảnh "develop" (exposure/contrast…) | ⚠️ nền-tẩy-nền + ảnh từ vựng | ✅ LightCraft pipeline |
| OCR offline trong engine | ✅ ML Kit (Android/iOS) | ✅ ocrs (model CC-BY-SA — xem §6) |

Và một điểm đau có sẵn: cây pdfrx đang **ghim chặt** `pdfrx 2.2.24` +
`pdfium_flutter` fork 0.1.9 vì nâng lên 2.4.8 đã làm vỡ cả 3 nền tảng ở
BETA-1.29.0 (postmortem trong `docs/project/BETA-1.29.0.md`). Nhu cầu một
engine tài liệu thứ hai độc lập với chuỗi PDFium này là có thật, không
phải sở thích nhất thời.

---

## 4. Đối chiếu năng lực hai bên

| Khía cạnh | In4Up mạnh | Artefact mạnh |
|---|---|---|
| Vòng lặp học (nghe–đọc–nói–nhớ) | ✅ IPA/CEFR, TTS đa engine, UltraTimeStretch, shadowing chấm phát âm, SM-2/FSRS, Knowledge 6-axis, Evidence | ❌ không có khái niệm học; Read Aloud = TTS hệ thống |
| Xử lý tài liệu (sửa trang/form/ký/office) | ❌ | ✅ 157 tool + 4 engine office |
| Nền tảng | ✅ Android/iOS/Windows/Linux (+web core) | App: Android-only. Engine: đa nền tảng về thiết kế |
| Mạng/đồng bộ | ✅ Firebase sync, BYOK cloud, Great Library | ❌ cố ý không có quyền INTERNET |
| UI | ✅ Flutter, design system Apple-HIG riêng (AGENTS.md) | ✅ Liquid Glass/Compose rất trau chuốt — nhưng công nghệ không dùng chung |
| Tư liệu riêng | ✅ Tipiṭaka, MDX/MDD, Cabin, Soundlist, mascot Sara | ❌ (notes/todo/voice memo là productivity chung) |

Kết luận đối chiếu: hai dự án **bổ sung chứ không chồng lấn** — điểm mạnh
của bên này đúng là điểm trống của bên kia. Đó là tình huống hiếm và là
lý do đáng xem xét nghiêm túc thay vì chỉ "học hỏi giao diện".

---

## 5. Rào cản kỹ thuật (nói thẳng, không tô hồng)

### 5.1 Nền tảng: UI không dùng được, engine thì được — nhưng chưa ai chứng minh ngoài Android

- App Kotlin/Compose của Artefact **không tái sử dụng** trong Flutter
  (khác ngôn ngữ, khác vòng đời Activity, xung đột triết lý mạng ở trên).
  Mọi màn hình Office/PDF của In4Up phải viết lại bằng Dart chạy trên
  **bitmap engine trả về + lớp chữ** — engine đã thiết kế đúng kiểu đó:
  `render_page(doc, page, scale, tile) → RGBA`, `reading_blocks`,
  `word_at`, `find_in_page`, `page_plain_text`, `outline`.
- Engine có gốc desktop (PdfCraft egui app của storytold) nên về nguyên
  tắc build được cho Windows/Linux host và iOS bằng cargo — **nhưng**
  Artefact hiện chỉ CI/kiểm chứng đường Android (`cargo-ndk` 4 ABI +
  `android_logger`). Đường iOS (xcframework tĩnh, ký số) và đường font
  ngoài Android (các crate vendor `wordcraft-fonts`/`deckcraft-fonts`
  đang trỏ `/system/fonts`) là việc **chưa ai làm trong repo này** — phải
  nằm trong spike Phase 0 với tiêu chí riêng cho từng nền tảng.
- Web: ngoài phạm vi (PDFium trong In4Up vốn đã native-only, xem
  `docs/web/WEB_CORE_SUPPORT.md`).

### 5.2 Cầu nối Rust → Dart: UniFFI chưa sẵn cho Dart ở bản Artefact ghim

- Artefact ghim UniFFI `=0.32.2` và ghi rõ bindgen phải cùng phiên bản mới
  load được. Toolchain Dart phía UniFFI (uniffi-dart) bản phát hành mới
  nhất hiện nhắm UniFFI 0.31.2, còn ở mức experimental 0.x; hỗ trợ 0.32
  đang là PR mở. Tức là "sinh bindings Dart là xong" **chưa đúng hôm nay**.
- May mắn: seams của `MobileSession` đã language-neutral sẵn —
  `execute(name: String, args_json: String) -> String` (toàn bộ 157 tool
  đi qua đây bằng JSON, đúng thiết kế CLI/MCP của PdfCraft), cộng vài hàm
  typed (`open`, `render_page` trả RGBA, `word_at`, `reading_blocks`,
  `find_in_page`, `outline`, `file_thumbnail`, `export_office`…).
- Ba lựa chọn nối cầu, xếp theo khuyến nghị cho repo này:
  1. **C-ABI mỏng tự viết (khuyến nghị).** Một crate Rust nhỏ bọc
     `artefact-mobile`, xuất ~15–25 hàm C theo khuôn đã có trong repo
     (SEA-G2P C ABI build bằng `cargo ndk` trong
     `build_final_complete.yml`; UltraTimeStretch FFI ở `lib/ffi/`).
     Ưu điểm: không phụ thuộc codegen bên thứ ba, không kéo runtime
     UniFFI (MPL-2.0, §6), một đường duy nhất cho cả 4 nền tảng, test
     được bằng host còn trước khi có thiết bị.
  2. **flutter_rust_bridge.** Codegen Dart trưởng thành hơn, nhưng thêm
     một hệ sinh thái phải ghim phiên bản song song với mọi thứ Rust
     khác trong tương lai; chỉ nên xét nếu C-ABI/JSON trở thành quá thô
     (ví dụ cần API typed cho sửa chữ realtime).
  3. **Chờ uniffi-dart 0.32.** Không nằm trong quyền kiểm soát của ta;
     có thể theo dõi, không đặt lịch trình lên nó.

### 5.3 Dung lượng: đây là cái giá lớn nhất, phải quyết ngân sách trước

- `libartefact.so` arm64 đã ~58 MB ở mốc mới có WordCraft; bản đầy đủ
  (thêm Deck/Grid/Light) sẽ lớn hơn. APK arm64 của Artefact beta.13 là
  ~105 MB. In4Up hiện ~204 MB (APK Android theo số liệu BETA-1.29.0) và
  **có `size_guard.yml` canh baseline ±5%**. Cộng thẳng engine vào APK
  mặc định sẽ phá ngân sách này.
- Giảm thiểu khả dĩ (spike phải đo, không đoán): build cdylib tối thiểu
  chỉ gồm crate thật sự dùng (render + automation subset + office cần
  thiết) thay vì ôm cả workspace; LTO thin đã có sẵn trong profile của
  họ; **đóng gói engine thành "Document Engine Pack" tải khi dùng**
  theo đúng tiền lệ Great Library/model centre (manifest + sha256 đã
  có), giữ APK gốc nhẹ, chỉ người dùng mở tính năng tài liệu mới tải.
  Đánh đổi: người dùng offline lần đầu cần tải một lần — chấp nhận được
  kiểu như gói ngôn ngữ Tipiṭaka.
- Hệ quả quản trị: việc cộng engine phải kèm **quyết định ngân sách dung
  lượng của owner** (nới baseline bao nhiêu, hay bắt buộc dạng pack).
  Đây là câu hỏi mở số 1 ở §11.

### 5.4 Thời gian build & CI

- Build release engine lần đầu ~20 phút (máy của họ); workspace 829 file
  Rust + vendor. CI In4Up đã phải trả tiền cho cargo-ndk (SEA-G2P) nên
  khuôn cache (`Cargo.lock` + rev ghim) tái dùng được, nhưng ma trận
  4 nền tảng × Rust sẽ nhân thời gian. Khuyến nghị spike: **chỉ Android
  arm64 + host test ban đầu**, các nền tảng còn lại vào sau khi qua cổng
  (§10). Rust toolchain 1.99.0 ghim cứng cũng cần kiểm chứng tính sẵn có
  trên runner (họ tự pin trong `rust-toolchain.toml`, nên máy nào cũng
  tự tải đúng bản — tốn thêm phút đầu, nhưng xác định).

### 5.5 Kiểm chứng chất lượng engine trên corpus của In4Up

- Artefact đang beta (3.0.0-beta.13), tốc độ thay đổi nhanh (repo 10
  tháng tuổi, push hằng ngày). Chiến lược phòng thủ của chính họ cũng
  là **ghim revision** (wordcraft `729cd0a`, deckcraft `159ed07`,
  gridcraft `6a8eb4f`, lightcraft `8a0b91a`). Ta phải làm y vậy: vendor
  tại một rev cụ thể, kèm test corpus của In4Up (PDF Tipiṭaka lớn, bản
  scan, PDF mã hoá, PDF form, docx có bảng/chữ Cyrillic…)
  so độ chồng lấp hộp chữ với pdfrx trên cùng file trước khi tin.
- Quy ước toạ độ: engine trả tile pixel + rect theo điểm PDF; phía In4Up
  **mọi** chuyển đổi phải đi qua `pdf_geometry.dart` (ADR-0003, rect lưu
  y-up đã về máy người dùng — quy tắc vàng #3). Điểm này phải audit
  trong spike, không được "sửa chiều ở chỗ lưu".

---

## 6. Giấy phép: tương thích được, nhưng có điều kiện — và hai chỗ phải tránh

In4Up hiện phát hành theo **source-available, phi thương mại**
(`LICENSE`: dùng cá nhân/giáo dục/học thuật phi thương mại, thu hồi được,
cấm thương mại khi chưa được phép bằng văn bản). Artefact và toàn bộ
engine gốc là **MIT OR Apache-2.0** (chọn một trong hai). Đánh giá:

- **Được phép nhúng.** MIT/Apache-2.0 cho phép dùng, chép, sửa, gộp,
  phân phối và cấp phép lại phần mềm; việc In4Up đặt toàn bộ sản phẩm
  dưới giấy phép hạn chế hơn **không** vi phạm — nhưng phần code của
  Artefact/storytold **giữ nguyên** giấy phép gốc của nó, kèm:
  - giữ nguyên thông báo bản quyền + toàn văn giấy phép trong mọi bản
    sao/phần lớn bản sao (MIT §2; Apache §4 giữ NOTICE);
  - không dùng tên tác giả để quảng bá sản phẩm phái sinh (Apache §6);
  - nếu chọn Apache-2.0 cho phần nhúng: hưởng điều khoản cấp bằng sáng
    chế, và phải đánh dấu rõ file đã sửa khác bản gốc (Apache §4b) —
    vendor của họ cũng đang làm vậy.
- **Phải mang theo `NOTICE` + `ATTRIBUTION.md` của Artefact** (87 KB +
  153 KB — danh sách từng file/thư viện) và hiển thị trong app (mục
  "Built with open source" như Artefact làm ở Settings). Đây là công
  việc thật, không phải thủ tục trang trí: đưa vào kèm spike.
- **Tránh hai thành phần:**
  1. **Model OCR `ocrs`** (`engine/assets/models/*.rten`) là
     **CC-BY-SA-4.0** — share-alike. Đóng gói nguyên model chưa sửa
     thường được xem là redistribute tác phẩm gốc (cần giữ giấy phép),
     nhưng ranh giới "tác phẩm phái sinh" quanh ứng dụng nhúng model là
     vùng xám không đáng mang vào một sản phẩm source-available.
     May mắn là engine có sẵn seam `recognize_with_model(doc, reader)`
     cho phép **chính nền tảng** (ML Kit đã có trong In4Up) cung cấp
     chữ — tránh model CC-BY-SA mà vẫn có OCR.
  2. **Runtime UniFFI là MPL-2.0** (file-level copyleft). Đi đường C-ABI
     tự viết (§5.2, khuyến nghị 1) thì tránh được hoàn toàn; nếu sau này
     dùng UniFFI thì phần MPL phải giữ nguồn mở cho đúng file của nó.
     Các thành phần còn lại đều thoải mái: `hayro` MIT/Apache (+ font
     Foxit/CMap BSD-3 trong vendor), `lopdf` MIT, `pulldown-cmark` MIT,
     font OFL-1.1 (Inter, Source Sans/Serif, JetBrains Mono…), icon
     Lucide ISC.
- Hệ quả hai chiều cần owner biết: (a) phần Artefact nhúng vào **không
  thể** bị In4Up "đổi giấy phép" thành source-available — bất kỳ ai cũng
  có thể trích phần đó ra dùng theo MIT/Apache; (b) ngược lại, điều này
  **không** ép In4Up thành mã nguồn mở. Nếu tương lai In4Up muốn thương
  mại hoá, phần engine nhúng vẫn dùng được nhờ tính permissive — chỉ
  cần tiếp tục giữ notices.

---

## 7. Bốn phương án đã xem xét

| Phương án | Ý tưởng | Đánh giá |
|---|---|---|
| **A. Tích hợp lỏng (companion)** | In4Up thêm "mở bằng Artefact" + nhập XFDF Artefact xuất; (tùy chọn) đăng ký mở .pptx/.xlsx để trích text thô | ✅ Rẻ (chủ yếu Dart thuần phía ta: XFDF import hiện đang thiếu đúng một chiều). ⚠️ Phụ thuộc app ngoài; onboard một app thứ hai cho người dùng. Chỉ hợp làm **bước đệm**, không phải đích. |
| **B. Engine headless qua C-ABI/JSON (KHUYẾN NGHỊ)** | Vendor `engine/` tại rev ghim, crate shim C-ABI riêng, Dart package mới (`packages/in4up_docs` theo khuôn `in4up_core/ai/stt`) làm cổng tài liệu; pdfrx giữ nguyên cho reader học tập | ✅ Lợi trọn 157 tool + 4 office engine; đúng tiền lệ FFI của repo; kiểm chứng được từng phase; rủi ro giới hạn trong phase. ⚠️ Giá: dung lượng (§5.3), build CI (§5.4), bảo trì vendor. |
| **C. Thay pdfrx bằng renderer của Artefact** | Bỏ PDFium, dùng `render_page` tile + text layer của PdfCraft cho toàn bộ PDF reader | ❌ Lúc này là big-bang: toàn bộ lớp học-tập (word overlay, TTS cue, geometry, annotation sidecar đã nghiệm thu) đang neo vào pdfrx. Chỉ xét lại **sau** khi Phase 1–2 chứng minh engine qua corpus — và có thể không bao giờ cần nếu hai engine cùng tồn tại êm. |
| **D. Fork nguyên app Artefact** | Mang Kotlin app về, thêm tính năng học vào đó | ❌ Bác dứt khoát: Android-only (mất iOS/Windows/Linux — 3/4 release targets), triết lý no-network xung đột Firebase/sync/BYOK, vứt bỏ 489 nghìn dòng Dart + design system + i18n governance. |

**Kết luận: A ngay (nhanh, rẻ) + B làm đường chính.** C để ngỏ có điều
kiện; D bác.

### Lộ trình khuyến nghị dưới B (mỗi phase có cổng nghiệm thu riêng)

- **Phase A — tích hợp lỏng (vài ngày, Dart thuần).** Nút mở-kệ-bên-ngoài
  cho PDF/Office; **nhập XFDF** (chiều còn thiếu: xuất đã có
  `pdf_xfdf_export.dart`, luật 0-based + y-up đã chốt trong file đó —
  nhập lại phải tôn trọng đúng hai luật ấy); vòng đời file qua router
  PSRC-222 như mọi file đến khác. Không động engine.
- **Phase 0 — spike engine (có go/no-go, §10).** Build host + Android
  arm64, C-ABI shim tối thiểu, đo dung lượng/thời gian/bộ nhớ, đối chiếu
  corpus. Ra quyết định đi tiếp hay dừng — kèm quyết định ngân sách
  dung lượng của owner.
- **Phase 1 — Document Tools headless, không đổi viewer.** Trong PDF
  reader hiện tại, thêm sheet công cụ chạy engine trên file: gộp/tách,
  trang (xoá/sắp xếp/chèn/xoay), nén tối ưu, đặt/bỏ mật khẩu, watermark,
  xuất ảnh/text từng trang, **đốt ghi chú vào PDF thật** (thay/kế thừa
  snapshot writer tự viết đang giới hạn 24 trang), nhập/xuấtcomment
  hai chiều. Tất cả thao tác phá huỷ đều qua xác nhận + undo của engine
  (`edit_undo/redo`, `generation`) — và ghi nhớ quy tắc vàng #3: rect đã
  lưu không đổi quy ước.
- **Phase 2 — Office nguyên bản chảy vào đường ống học.** `.docx` render
  trang như PDF (thay trích-text-thô) nhưng **giữ nguyên** tầng học:
  `reading_blocks` → câu → TTS/IPA/CEFR/lưu từ như Text Studio;
  `.pptx` mở dạng slide + present mode + đọc-aloud; `.xlsx` lưới chỉ-đọc
  (tìm kiếm, trích bảng thành văn bản học). `DocumentInfo.kind`
  (Pdf/Word/Slides/Sheets) mở rộng `Evidence.locator` thêm trục `kind` —
  đúng tinh thần "mở lại đúng vị trí nguồn" của schema MVA, không phá
  locator cũ.
- **Phase 3 — sửa/ký/tiện ích sâu.** Sửa chữ trong PDF (`text_edit`),
  điền form, ký số (kể cả đọc chứng chỉ `.p12` qua `digital_id_info`),
  redact, kiểm tra accessibility/PDF-A, so sánh tài liệu. Gated sau xác
  nhận phá huỷ; redact và ký là tính năng tin cậy nên có cảnh báo riêng.
- **Phase 4 — (tuỳ chọn, quyết sau) học UX từ Artefact.** Quick Preview
  kiểu thẻ kính nổi trên app khác (Android overlay — In4Up đã có hạ tầng
  bong bóng dịch màn hình để tái dùng khuôn), widget màn hình chính vẽ
  từ card thật, LightCraft cho ảnh từ vựng (vocab_image/around-me),
  **mindmap hai chế độ Map ⇄ Outline** (§14 — owner đã ghi nhận thích
  cơ chế này; thuần Flutter, không cần engine pack).
  Không thuộc đường critical của engine.

---

## 8. In4Up sẽ trở nên ra sao nếu đi đường này

Hôm nay In4Up là một *study studio* mạnh quanh **âm thanh và chữ đã trích
xuống**: nghe sâu (UltraTimeStretch), đọc văn bản đã bóc tách (Text
Studio, Web, Tipiṭaka), nói lại, ghi nhớ. PDF nguyên bản là nơi duy nhất
tài liệu được thấy "đúng hình hài", và Word/Excel/PowerPoint — tức phần
lớn tài liệu đời thật của người học — đứng ngoài cửa: .docx bị bóc chữ
mất luôn bảng/hình/bố cục; .xlsx/.pptx không mở được.

Sau khi tích hợp, hình dung mới:

1. **Một thư viện, mọi tài liệu.** Người học ném vào một cổng duy nhất
   (đúng hướng PLAN-056 đang đi): PDF, Word, Excel, PowerPoint, bản
   scan, biểu mẫu có chữ ký. App nhận diện loại, chép bền, và cho hai
   lựa chọn ngang quyền như PDF hiện nay: *mở nguyên bản* hoặc *trích
   thành văn bản học sâu*.
2. **Nguyên bản để tin, trích xuất để học.** Trang Word giữ đúng bảng
   biểu; cùng lúc, `reading_blocks` của engine nuôi thẳng đường ống sẵn
   có: câu → IPA/CEFR → TTS karaoke → tap-từ lưu vào SM-2/FSRS kèm
   Evidence neo đúng trang/vị trí. Slide bài giảng: present toàn màn
   hình để học, nghe đọc-along để ôn. Bảng Excel trích thành dữ liệu
   học được. Đây là điểm Artefact không có và không tham vọng có —
   vòng lặp học khép kín trên tài liệu thật chính là hào.
3. **Tài liệu là vật liệu, không chỉ là vật đọc.** Gộp bài giảng thành
   một PDF học, tách chương, nén để mang đi, đặt mật khẩu cho tài liệu
   riêng, ký vào biểu mẫu, redact thông tin nhạy cảm trước khi chia
   sẻ, kiểm tra accessibility cho tài liệu tự làm — tất cả ngay cạnh
   nút "đọc để học", không cần nhảy sang app văn phòng khác rồi quay
   lại mất vị trí đọc dở.
4. **Định danh giữ nguyên, không trôi thành "Office suite mini".**
   Tiêu đề README hiện tại — *"An offline-first study studio for deep
   listening and language learning"* — vẫn đúng, chỉ cần thêm một mệnh
   đề: *…built around every document you actually meet*. Hai phản-vị
   (anti-goals) cần nói rõ từ đầu:
   - Không cạnh tranh với Artefact ở mảng desk/note/todo/máy tính để
     bàn chung chung — In4Up Home là trung tâm điều khiển học tập, đã
     có whiteboard kiểu riêng; shopping-list không nằm trên đường này.
   - Sửa Office sâu (trình soạn Word/Excel ngang MS Office) là **hố
     thời gian** — Artefact đã mất nhiều tháng cho bản đầu tiên còn
     beta. In4Up chỉ cần đọc nguyên bản + sửa nhẹ có chọn lọc ở Phase 3;
     phần sửa sâu ở lại với công cụ chuyên dụng qua Phase A.

Tóm lại một câu: **Artefact có thể làm cho In4Up biết xử lý mọi tài
liệu; chỉ In4Up mới biến tài liệu thành thứ người học nhớ được.** Nếu
làm, hãy làm như vậy — đôi tay của Artefact, bộ não của In4Up — chứ
đừng làm In4Up thành bản sao của Artefact.

---

## 9. Học gì từ Artefact mà không cần mang code

- **Quick Preview**: thẻ kính nổi hiện trên app khác (WhatsApp/Gmail)
  khi mở file, vuốt lên để vào reader — khuôn Android overlay gần với
  bong bóng dịch màn hình In4Up đã có. UX worth giai đoạn Phase 4.
- **Selection lens**: kính lúp chọn chữ vẽ bằng backdrop khi magnifier
  hệ thống "câm" trên lớp kính — bài học cho word-tap/word-overlay
  phóng lớn màn hình nhỏ.
- **Desk/home cards thật**: widget màn hình chính vẽ từ card thật của
  app (không phải bản dựng tĩnh) — In4Up đã có QuickBar/ContinueLearning
  widget; mẫu "render off-screen đúng kích thước widget" đáng tham khảo
  khi mở rộng.
- **Kỷ luật engine**: `unsafe_code = forbid`, clippy chặn `unwrap/panic`,
  test host (`cargo test -p artefact-mobile`) trước khi sờ điện thoại,
  vendoring có patch-log (`engine/vendor/README.md`). Đây là chuẩn để
  ta đòi khi vendor engine về: test host xanh trước, đã thấy trên máy
  sau — khớp văn hoá "đã thấy trên máy" của repo này.
- **KHÔNG học**: liquid-glass Compose (In4Up có design system Apple-HIG
  riêng, khoá bằng CI — AGENTS.md), JNA/UniFFI runtime, model OCR
  CC-BY-SA, shopping-list/todo productivity.

---

## 10. Spike Phase 0 — việc cụ thể và tiêu chí go/no-go

Ước lượng thô (ghi rõ là ước lượng của người viết khảo sát): **10–15
ngày công** cho một dev quen cả Rust lẫn Flutter FFI, chưa tính QA đa
nền tảng. Nếu owner duyệt hướng B, tài liệu này được thay bằng ADR
chính thức (đề xuất **ADR-0103** — số tiếp sau 0102; lưu ý repo từng có
số trùng nên kiểm tra lại trước khi tạo).

| # | Việc | Xong khi |
|---|---|---|
| S1 | Vendor `engine/` tại rev ghim (đề xuất bắt đầu từ `da4a929` đã khảo sát) vào `third_party/` theo khuôn submodule/path-dep sẵn có (llama.cpp, pdfium_flutter); kèm `NOTICE`/`ATTRIBUTION.md` + mục "Built with open source" trong app | Repo build sạch từ clone mới; notices đầy đủ (§6) |
| S2 | Build host (Linux/Windows) `cargo test -p artefact-mobile` xanh; build Android arm64 bằng `cargo ndk` đúng khuôn bước SEA-G2P trong `build_final_complete.yml` | Host test xanh; `.so` arm64 có mặt trong APK debug thử |
| S3 | Crate shim `in4up-doc-ffi` (C ABI): open/close, thông tin tài liệu, render tile RGBA (protocol copy-buffer + hàm free), text/reading-blocks JSON, find, outline, thumbnail, `execute` JSON whitelist, `export_office`/`export_formats`; Dart: package mới `packages/in4up_docs` nạp thư viện theo nền tảng như `lib/ffi/` hiện nay | Dart gọi được đủ surface trên host test; lỗi engine map về messageKey rõ ràng, không ném chuỗi thô |
| S4 | Corpus đối chiếu: PDF Tipiṭaka lớn, PDF scan, PDF mã hoá, PDF form, PDF nhiều cột/ảnh, .docx (bảng + Cyrillic/Hindi), .xlsx công thức, .pptx | Số trang/khớp chữ đối chiếu pdfrx trên cùng file đạt ngưỡng đã chốt **trước** khi chạy (đề xuất ghi ngưỡng vào ADR); các file engine từ chối đều có lý do đọc được |
| S5 | Đo: kích thước `.so` stripped (đủ và tối thiểu), thời gian mở/render trang đầu, RAM đỉnh khi render tile, phút CI thêm vào (cold + warm cache) | Có bảng số đo trong ADR; đối chiếu ngân sách dung lượng §5.3 |
| S6 | Audit toạ độ/rotation so với `pdf_geometry.dart` (ADR-0003) + kiểm tra đường font ngoài Android (ít nhất host; iOS ghi nhận là chưa làm nếu chưa làm) | Kết luận viết/ghi rõ: tương thích / cần lớp chuyển đổi / chặn nền tảng nào |

**Cổng quyết định sau spike** (thiếu một trong các mục là chưa qua):
(a) dung lượng có đường nằm trong ngân sách owner duyệt (kể cả dạng
pack); (b) corpus đạt ngưỡng; (c) CI thêm vào còn chịu được; (d) notices
đầy đủ; (e) toạ độ tương thích không phải đổi quy ước đã lưu. Qua cổng
mới mở Phase 1; trượt thì dừng ở Phase A và ghi bài học vào ADR.

Rào chắn trong spike: **không** đụng `lib/ffi/` UltraTimeStretch (quy
tắc vàng #1), không đổi `pdf_geometry.dart`, không phá reader pdfrx,
không sửa README/KANBAN/PLAN từ nhánh con (hub giữ độc quyền — AGENTS.md).

### 10.1 Tiến độ đợt thi công đầu (2026-12-29, sau khi owner duyệt)

| Hạng mục | Trạng thái | Bằng chứng / ghi chú |
|---|---|---|
| Phase A — nhập XFDF (một phần) | ✅ code + CI xanh, chờ QA máy | `pdf_xfdf_import.dart` (parser thuần) + `pickAndReadXfdf` trong `pdf_export_service.dart` + nút ở `pdf_export_row.dart`; test `pdf_xfdf_import_test.dart` (kể cả vòng tròn xuất→nhập và luật y-up) chạy qua workflow `plan065_tests.yml`. Phần "mở bằng app ngoài" (intent sang Artefact) chưa làm — chờ Phase 1 có Document Engine thì làm cùng lúc, tránh hai đường mở file |
| Mindmap cơ bản hai chế độ (§14) | ✅ code + CI xanh, chờ QA máy | `lib/features/mindmap/` (model/outline/layout/màn hình) + điểm mở từ menu tuỳ chọn tài liệu trong `library_screen.dart`; test `test/mindmap/` qua cùng workflow `plan065_tests.yml` |
| Spike S2/S5 qua CI | ✅ ĐÃ CHẠY XANH lần đầu (2026-12-30) | Run `52663011345` (14m01s): host `cargo test -p artefact-mobile` xanh (13m22s) + build `libartefact.so` arm64-v8a xanh (11m13s), ghim rev `da4a929…`. Artifact bản đã strip = **36,8 MB**; bộ ba số thô/strip/gzip đầy đủ nằm ở job summary của run. Sandbox phát triển không tải được artifact/log qua blob storage (giới hạn mạng đã biết) nên số gzip chính xác đọc ở summary trên web |
| S1 vendor engine | ✅ CI xanh | Submodule `third_party/artefact` ghim rev `da4a929…` đúng khuôn sea-g2p/llama.cpp; `third_party/ARTEFACT_VENDOR.md` ghi patch-log + cảnh báo model CC-BY-SA phải loại trước khi phát hành gói; màn hình Document Engine có mục "Mã nguồn mở" (dialog giấy phép tự chứa — SDK 3.44 đã gỡ `LicenseWithAuthors`, `LicenseEntry` thành abstract). Bằng chứng build: spike run `52663011345` (engine stripped 36.8MB) + job Android của shim build |
| S3 shim C-ABI + package `in4up_docs` | ✅ CI xanh (2026-12-30) | Crate `packages/in4up_docs/rust` (`in4up-doc-ffi`, C ABI thuần không UniFFI: copy-buffer cho RGBA, chuỗi JSON tự do bằng hàm free, catch_unwind) nối `MobileSession` trực tiếp; package Dart có loader theo đường dẫn tuyệt đối + `DocumentSession` với cổng whitelist hai lớp cho 155 công cụ (48 chỉ-đọc đã duyệt ∧ cờ runtime). Run `52670211573`: host `cargo test` 5/5 pass, Android arm64-v8a build ra `libin4up_doc_ffi.so` artifact **41MB** (digest `sha256:58912183…`, trong ngân sách Tier 2 35–50MB); lane `plan065_tests` job docs-package: analyze sạch + 13/13 test thuần pass. Hai bài học chốt cứng: (1) shim phải **mirror mục `[patch.*]` của engine** (`hayro-syntax` vendored có `TypedIter::committed` mà bản crates.io không có; patch chỉ hiệu lực trong workspace gốc) — ghi trong `rust/Cargo.toml`; (2) hai chỗ gọi `unsafe fn` không bọc (`slice::from_raw_parts_mut`, `CStr::from_ptr`) là lỗi E0133 |
| Nhập gói engine từ cục bộ (owner chốt 2026-12-30) | ✅ CI xanh | `PackType.nativeEngine` (append-only, JSON additive) + `EnginePackInstaller` (verify bằng PackFile.verify: zip-slip/payload sha256, khoá platform/ABI/api, cài atomic vào `extension_packs/doc_engine/<ver>/<abi>/`) — cùng đích đến với đường tải mạng §13. UI nhập/gỡ ở màn hình Document Engine (nút trên thanh app của Home); `DocumentEngineGate` nuốt mọi hụt thành vắng mặt im lặng. Lane `plan065_tests` (installer + gate tests) và App Analyze wide oracle đều xanh; QA máy thật (nhập `.i4upack` từ thiết bị) chờ owner |
| S4 corpus, S6 audit toạ độ | ✅ đạt (2026-12-30) | Phần PDF qua cổng (§10.2, run `53022344655`); nhóm Office của S4 dời sang cửa Phase 2 theo ghi chú ở §10.2 |
| Phase 1 — Document Tools headless | ✅ đóng (2026-12-29) | 12 lát từ runner headless tới comment hai chiều, burn-in B1–B20 trên engine thật qua lane `plan065_corpus`; hồi quy `plan065_tests` xanh tại HEAD `58c97ee` (run `53185641248`); App Analyze chỉ còn cabin date-bomb có từ trước. Sheet công cụ chưa vào checklist QA máy thật THƯ-59 — phát QA cần bổ sung |
| iOS (§13.7 điểm 3) | ✅ chốt (a) 2026-12-29 | Phase 1–2 không Document Engine trên iOS (tính năng tự ẩn); subset tĩnh (b) chỉ khi đủ ba điều kiện kiểm chứng/gate/không đổi Android — owner không lo dung lượng IPA, lo lỗi nặng |
| Phase 2 — Office nguyên bản | 📋 prompt uỷ quyền xong (2026-12-29) | Bộ prompt S1–S5 tại `docs/plans/PLAN-065-phase2-delegation-prompts.md` (đã giao, đang thi công); thứ tự S1 (nền `kind`/locator) tuần tự trước, S2–S4 song song sau S1, S5 cuối |
| Phase 3 — sửa/ký/tiện ích sâu | 📋 prompt uỷ quyền xong (2026-12-29) | Owner duyệt phạm vi đầy đủ (§11 câu 3); bộ prompt S1–S5 tại `docs/plans/PLAN-065-phase3-delegation-prompts.md` — sửa chữ, điền form (song song phần service, tuần tự phần UI sheet), redact + ký số tuần tự với cổng TIN CẬY riêng, kiểm tra/so sánh chỉ-đọc song song bất kỳ lúc nào; burn-in B24–B28 |
| Nghiệm thu vòng 2 phân nhánh con (2026-12-29) | ✅ đã merge 5/6 lát | Trunk: spike B21 `f222fe7c` → P3-S2 điền form `7cf1c8b` → P3-S3 redact `62ad9e5` → P3-S5 kiểm tra/so sánh `0030984` → P2-S3 pptx `aa869b2` → P2-S4 xlsx `91399e7` (+commit sửa hoà giải). Burn-in B21/B22/B23/B25/B26/B28 đã vào lane corpus; bằng chứng xanh từng lát ở tip branch (form `83aeecd`, redact `f1e85e1`, pptx `f23587e`, xlsx code-tip `9a2a4b8`, check tests `410a170`) |
| P3-S1 sửa chữ (`text_edit`) | ✅ merged `d100d468` + sửa hoà giải `69f5e449` (2026-12-29) | Lỗi compile thật của B24: `runReadOnlyTool(filePath: ...)` sai tên tham số (`path:`) và thiếu `argsFor` bắt buộc (`handle.save(path:)` vốn đã đúng — chẩn đoán vòng trước đính chính tại đây). Tip agent `6d638f8` làm mất toàn bộ feature khỏi cây branch (commit trên base thay vì trên tip cũ) → integrator khôi phục lên `2d44f56` + sửa B24 = `1a6801c` (force-with-lease); agent-branch tests `53297992542` + corpus `53297992223` xanh. Trunk sau merge: `69f5e449` tests `53300645550` + corpus `53300647934` xanh (B24 đạt trên engine thật) |
| P3-S4a shim + ký cấp file | ✅ merged `38649393` (2026-12-29) | Branch `arena/3dc73ad4-in4up` @`a1b5f82` (agent sửa đúng hai lỗi Dart: digit-separators + khai báo `digitalIdInfo` trên `DocWriteSession`): tests `53297880793` + corpus `53297880815` xanh ở tip; lane shim `in4up_docs_build` xanh ở `2cec60a` với cây Rust không đổi. Trunk sau merge đủ ba lane: tests `53304044569` + corpus `53304046870` (B27 trên engine thật) + docs-build `53304015683`. Upstream `third_party/artefact` không đụng — ngoại lệ Rust giữ đúng phạm vi shim của ta |
| P4-S1 media trên nút mindmap | ✅ merged `207da340` (2026-12-29) | Branch `arena/e1f2688a-in4up` @`35a45df`: plan065 tests `53298318159` xanh ở `3da82a58`, Design guard xanh ở tip, App Analyze đỏ duy nhất cabin date-bomb có từ trước. Ảnh/âm thanh trên nút cả Map lẫn Outline; round-trip JSON (`img`/`aud`) + outline (`@img`/`@aud`) có test thuần, backward-compat, fake picker/player + ref mất báo lỗi nhẹ. Báo cáo slice kèm nợ QA máy thật (picker/just_audio/render/hit-test/permission/perf) — **chưa tuyên bố đạt trên máy thật** |
| P3-S4 ký số + `.p12` | ⛔ NO-GO gốc → **owner chọn A (2026-12-29)**: lát S4a (shim của ta lộ `digital_id_info` qua C-ABI + ký cấp-file ra bản sao) prompt đã viết trong bộ prompt Phase 3, mục S4a | Engine `da4a929…` **có** đủ tool ký qua `execute` (`sign_list`/`sign_id_create`/`sign_document`/`sign_trust`… trong `tools.rs`, dispatch `signing.rs`). Chặn ở hai điểm: (1) `digital_id_info` chỉ là hàm UniFFI độc lập (`mobile/src/lib.rs:227`), không có trong bảng tool và shim C-ABI hiện tại (chỉ `in4up_doc_tools`/`in4up_doc_execute`) không lộ nó — đọc `.p12` trước khi ký cần sửa Rust, ngoài INV của lát; (2) `sign_document` luôn ghi file ký ra `out` ngay (“signing always saves”) rồi `mark_signed` ⇒ `signed && !dirty && undo trống`, lệch khuôn bẩn-phiên→Lưu + hoàn tác của sheet. Thu hẹp (chỉ `sign_list`, hoặc đọc cert qua `sign_trust` chấp nhận đổi trust store) cần owner chấp nhận tường minh — không tự thay thế phạm vi. Branch agent `arena/3dc73ad4-in4up` dừng sạch ở base `9d0e913`, không có commit nào để merge |
| P2-S1 nền `kind`/locator | ✅ merged `adb84929` (2026-12-29) | Branch `bda09611`: `DocumentKind` enum trong `evidence.dart` + `EvidenceLocator.kind` String? (null=pdf, JSON cũ không đổi) — align đúng hình dạng pptx đã merge, một hình dạng locator duy nhất; tests trunk `53293732271` xanh. Pipeline docx S2 hết bị chặn nền |
| Phase 4 — học UX (tuỳ chọn) | 📋 prompt uỷ quyền xong (2026-12-29) | Bộ prompt S1–S5 tại `docs/plans/PLAN-065-phase4-delegation-prompts.md`: 4b media + ôn tập trên nút mindmap, Quick Preview overlay, home widget thẻ thật, LightCraft ảnh từ vựng (spike schema trước). S3/S4 cổng thật là QA máy thật |
| i18n chuỗi mới | ✅ có một nợ ghi rõ | 15 chuỗi mới đã đăng ký ở `legacy_ui_english_overrides.json` và chèn đúng thứ tự vào `generated_legacy_ui_fallbacks.dart`; **generator hiện hỏng từ trước** (`1081` stale > sàn `1068` ngay trên base, đã kiểm chứng bằng cách chạy thử trên bản sạch) nên không sinh lại được — hub xử lý sàn stale trước, lần sinh lại kế tiếp sẽ tự sắp xếp lại các mục này. Đợt S1/S3 đăng ký thêm 33 chuỗi cùng cơ chế chèn tay (khớp nguyên văn literal từ nguồn; overrides 4715 khóa, catalog 4633 mục) |
| Phase 2 S4 — `.xlsx` lưới chỉ-đọc | 🟡 code + test **xanh CI** trên `arena/c298eada-in4up`, chờ merge | Spike **đo trước** (`PLAN-065-S4-spike-xlsx.md`): engine **không cho Dart đọc ô** — shim 21 hàm C-ABI, 0 hàm `sheet_*` (11 hàm `sheet_*` của `MobileSession` là uniffi); `page_plain_text`/`reading_blocks`/`find_in_page` rỗng với workbook (`page_text()` = `PageText::default()`); `render_page` chỉ thumbnail; 155 tool headless **0** tool sheet ⇒ NO-GO đường engine, dừng báo cáo theo điều khoản spike. Owner chốt **R3**: reader `.xlsx` thuần Dart (`lib/features/sheets/services/xlsx_document.dart`, `package:archive` đã có dep) + màn lưới chỉ-đọc (`sheets_grid_screen.dart`: cuộn dọc/ngang, tìm + nhảy tới ô, trích bảng hàng-một-dòng/ô nối TAB vào clipboard+callback). Ô công thức = **giá trị cache** (không tính lại); locator `kind=sheets` + địa chỉ ô **defer** (schema chưa có khóa, S1 chưa merge). Không đụng Rust/whitelist/`pdf_geometry`. Burn-in **B23** + test thuần `test/sheets/**` trong lane `plan065_tests`; run-id + kết luận ở `PLAN-065-S4-bao-cao-lat.md` §5 (tests ✓ `53204545509`, corpus có FFI thật ✓ `53198845244`, Design guard ✓ `53204625826`; wide oracle đỏ vì nợ `cabin_vocab_bridge_test` ghim `DateTime` — đã đối chứng đỏ y hệt trên ba nhánh anh em) |
| i18n chuỗi mới | ✅ có một nợ ghi rõ | 15 chuỗi mới đã đăng ký ở `legacy_ui_english_overrides.json` và chèn đúng thứ tự vào `generated_legacy_ui_fallbacks.dart`; **generator hiện hỏng từ trước** (`1081` stale > sàn `1068` ngay trên base, đã kiểm chứng bằng cách chạy thử trên bản sạch) nên không sinh lại được — hub xử lý sàn stale trước, lần sinh lại kế tiếp sẽ tự sắp xếp lại các mục này. Đợt S1/S3 đăng ký thêm 33 chuỗi cùng cơ chế chèn tay (khớp nguyên văn literal từ nguồn; overrides 4715 khóa, catalog 4633 mục). Đợt S4 thêm 15 chuỗi lưới `.xlsx` cùng khuôn, kèm máy bắt riêng `test/i18n/sheets_grid_i18n_test.dart` đòi đủ hai file + giá trị khớp nguyên văn |

### 10.2 Đợt ba (2026-12-30): S4 corpus đối chiếu + S6 audit toạ độ/font

Owner duyệt làm bước tiếp theo sau khi S1/S3 xanh. **Ngưỡng chốt TRƯỚC
khi chạy** (ghi ở đây và trong header của
`test/great_library/doc_engine_corpus_test.dart`; lane riêng
`plan065_corpus.yml`: shim build host + PDFium cho pdfrx, cùng file —
pdfrx làm chuẩn tham chiếu, engine qua shim là đối tượng đo):

- **T1** số trang: engine == pdfrx trên mọi fixture.
- **T2** marker `IN4UPMARKER` có trong text cả hai engine trích.
- **T3** IoU của word-rect engine (đã quy đổi qua lớp S6) so với rect của
  pdfrx >= 0.50.
- **T4** kích thước trang hiển thị khớp trong sai số 1.5pt.
- **T5** file mã hoá (RC4 R=4, fixture `corpus_encrypted.pdf` sinh bằng
  `tool/corpus/generate_encrypted_fixture.py`): thiếu mật khẩu cả hai
  cùng từ chối (engine phải báo kind `needsPassword` đọc được); đúng
  mật khẩu cùng mở được và đọc được marker.
- **T6** render trên host: đúng kích thước theo scale + có mực (bằng
  chứng đường font host sống — phần "font ngoài Android" của S6).

Fixture PDF dựng trong code (như tiền lệ `pdf_real_viewer_test`): trang
thường 612×792, xoay 90/270, CropBox nhỏ hơn MediaBox, ba trang nhiều
khổ (rect đo ở trang xoay 180). Lớp chuyển đổi S6 nằm ở
`packages/in4up_docs/lib/src/doc_coordinates.dart`
(`engineDisplayRectToStored`): rect hiển thị của engine (gốc trên-trái,
y xuống, đã áp /Rotate — `crates/render/src/text.rs`) → rect lưu y-up
của In4Up (ADR-0003), có test thuần số đo tay khóa bốn hướng xoay.

Phạm vi đợt ba: phần PDF của S4 (đối chiếu pdfrx chỉ áp cho PDF). Nhóm
Office (.docx bảng + Cyrillic/Hindi, .xlsx công thức, .pptx) của S4 dời
sang cửa Phase 2 — không có pdfrx để đối chiếu, tiêu chí là engine mở
được + trích được text; ghi tại đây để không thất lạc.

Kết quả đo (lane `plan065_corpus` run `53022344655`, xanh toàn bộ 7 test;
trước đó run `53020009798` đo được 5/7 và chỉ ra hai lệch thật của engine
đã sửa ở lớp chuyển đổi/test):
- **T1/T2/T4 đạt**: số trang, marker và khổ trang hiển thị khớp pdfrx trên
  cả năm fixture PDF (thường, xoay 90/270, CropBox, 3 trang nhiều khổ).
- **T3 đạt**: IoU của word-rect sau quy đổi so với pdfrx đều >= ngưỡng
  0.50 đã chốt (kể cả trang xoay 180 sau khi sửa nhánh 180 theo thực
  nghiệm — xem kết luận S6).
- **T5 đạt**: file RC4 R=4 — thiếu mật khẩu cả hai engine cùng từ chối;
  engine báo kind `needsPassword` đọc được qua `DocEngineException`;
  đúng mật khẩu cùng mở và đọc được marker. Phát hiện kèm theo:
  `MobileSession.open()` từ chối đường dẫn TƯƠNG ĐỐI ("the path must be
  absolute") — tầng Dart/gate luôn truyền path tuyệt đối nên không ảnh
  hưởng người dùng, nhưng là ràng buộc API phải nhớ ở Phase 1.
- **T6 đạt**: render host đúng khổ theo scale và có mực với font Type1
  Helvetica không nhúng — đường font ngoài Android (host) sống được.

**Kết luận S6: cần lớp chuyển đổi, không chặn nền tảng.** (1) Engine trả
rect ở không gian hiển thị (gốc trên-trái, y xuống, đã áp /Rotate);
In4Up lưu y-up — lớp chuyển đổi `doc_coordinates.dart` nối hai bên,
quy ước đã lưu không đổi (đạt cổng (e)). (2) Lệch thực nghiệm quan
trọng: với trang `/Rotate 180`, text-space của engine **chỉ lật trục x,
y giữ nguyên** (đo: rect thô dy≈696..718 cho chữ uy≈700..716, trong khi
hiển thị đúng phải dy≈76..92) — khác hình học quay thông thường, đã
khóa trong converter + test thuần + corpus; Phase 1 phải giữ nguyên
nhánh 180 này chừng nào chưa có bằng chứng engine sửa. (3) Font: host
đã kiểm chứng (T6); **iOS ghi nhận là chưa làm** (đúng chữ của S6) —
rào cản iOS còn lại là dlopen/codesign đã biết, không phải hình học hay
font, nên đầu vào cho §13.7 điểm 3 không đổi khuyến nghị hoãn.

Đối chiếu cổng quyết định sau spike (§10): (a) dung lượng ✓ 41MB pack;
(b) corpus ✓ phần PDF (Office dời Phase 2 như trên); (c) CI thêm vào —
lane corpus riêng theo path, chạy lạnh ~15 phút, có cache dùng chung
với lane shim; (d) notices ✓; (e) toạ độ không đổi quy ước đã lưu ✓.
Phần PDF qua cổng; Phase 1 chờ quyết iOS ở §13.7 điểm 3.
(Cập nhật 2026-12-29: iOS đã chốt (a) ở §13.7 điểm 3; Phase 1 hoàn tất
cùng ngày — xem hai dòng cuối bảng §10.1.)

---

## 11. Câu hỏi mở cần owner chốt (trước hoặc ngay sau spike)

1. **Ngân sách dung lượng:** hướng khuyến nghị mới là **engine dạng
   pack tải-khi-dùng làm đường mặc định** (§13) — core giữ nguyên baseline,
   `size_guard` không cần nới. Owner chốt xác nhận hướng này (và nguồn
   phát hành pack ở §13.7) thay vì chọn giữa hai phương án cũ.
2. **Nền tảng tối thiểu của Phase 1:** Android arm64 trước (khuyến
   nghị), hay phải có cả iOS/Windows/Linux ngay từ đầu? iOS là phần
   chưa ai chứng minh (§5.1).
3. **Mức sửa tài liệu:** Phase 3 sửa chữ trong PDF có nằm trong tham
   vọng thật, hay dừng ở "công cụ trang + ký + form điền"? (Quyết định
   này đổi khối lượng UI gấp nhiều lần.)
   → **Owner duyệt phạm vi đầy đủ Phase 3 ngày 2026-12-29** (sửa chữ +
   điền form + ký + redact + kiểm tra/so sánh); bộ prompt uỷ quyền tại
   `docs/plans/PLAN-065-phase3-delegation-prompts.md`.
4. **Tên gọi trong app:** "Công cụ tài liệu" / "Document Engine" — cần
   một tên Dart-side thống nhất khi tạo package (đề xuất trong khám phá
   này: `in4up_docs`, PDF đã có `lib/features/pdf_reader` nên tránh
   đặt tên `pdf` cho cổng chung).

---

## 12. Rủi ro chính và giảm thiểu

| Rủi ro | Mức | Giảm thiểu |
|---|---|---|
| Phình dung lượng APK/IPA phá size_guard | Cao | Đo ở S5; phương án pack; build tối thiểu theo crate; quyết ngân sách trước khi code Phase 1 |
| Engine còn beta, API/backend thay đổi nhanh | Cao | Ghim rev như chính Artefact ghim upstream; vendor + patch-log; không merge nóng theo main của họ |
| Bãi rủi ro bảo mật khi parse tài liệu lạ (engine Rust `unsafe=forbid` giảm, không triệt tiêu) | Trung bình | Giới hạn kích thước/đầu vào ở shim; chạy công cụ phá huỷ trong isolate/tiến trình phụ khi có thể; test corpus file hỏng/mã hoá |
| Hai engine PDF cùng tồn tại → hành vi lệch nhau (render/text) | Trung bình | Phase 1–2 không thay viewer; corpus đối chiếu S4; ghi rõ engine nào chịu trách nhiệm việc gì trong ADR |
| Thời gian CI build Rust nhân ma trận nền tảng | Trung bình | Bắt đầu arm64 + host; cache theo `Cargo.lock`; sccache nếu cần; chỉ mở nền tảng mới qua cổng riêng |
| Trôi định danh thành Office suite | Trung bình | Anti-goals §8; Phase 3 có cổng quyết định riêng; KPI là vòng lặp học, không phải số tính năng văn phòng |
| Nghĩa vụ giấy phép bị quên khi vendor | Thấp–TB | S1 bắt buộc notices + màn hình attribution; checklist trong ADR; tránh OCrs/CC-BY-SA và UniFFI runtime (§6) |

---

## 13. Dung lượng: mô hình "Core nhẹ + Plug-in khi cần" (đề xuất của owner, 2026-12-29)

> Ý của owner: *"flug cần thì mới tải về gắn vào, còn không thì nhẹ sạch
> bong… đáp ứng nhu cầu cơ bản chuyên nghiệp nhất, sau họ thấy có phần mở
> rộng có thể tự plug vào."* Đánh giá của người viết: **đồng ý, và nên
> nâng nó thành chính sách dung lượng cho toàn app** chứ không chỉ là
> cách lách chỗ cho Artefact engine. Lý do: phần lớn hạ tầng đã có sẵn
> trong repo (bằng chứng ở §13.1), điểm yếu "nhiều tính năng người dùng
> không dùng tới vẫn nặng" là có thật, và baseline hiện tại
> (`tool/baseline_app_sizes.json`, REL-1.31.0) đã sát ngưỡng nếu cộng
> thêm ~58 MB `.so` arm64 (Android 205.337.122 B — cộng thẳng là +28%,
> vượt ngân sách +5% của `size_guard.yml`).

### 13.1 Mô hình ba tầng

| Tầng | Đóng gói | Ví dụ | Trạng thái trong repo |
|---|---|---|---|
| **0 — Core** | Bundled trong APK/IPA/binary | Shell + Listen/Read cơ bản, PDF reader pdfrx, Text Studio, từ vựng SRS, TTS hệ thống, offline-first mọi thứ nền | Đã có. Phải đủ chuyên nghiệp để người mới dùng ngay, **không tải gì** |
| **1 — Data/Model pack** | Tải khi cần, chỉ là *dữ liệu* | Model dịch ML Kit, giọng Whisper/Piper, gói ngôn ngữ Tipiṭaka, từ điển, iconize bundle, Great Library pack | **Đã có khắp nơi**: `mlkit_pack_downloads.dart`, model-download trong Cabin/OCR, GLIB-001… |
| **2 — Engine pack** | Tải khi cần, là *code native* (.so/.dll) | **Document Engine (Artefact)**, ONNX background-removal (Phase 2 đã chủ ý "không bundle model" — `docs/background_removal_phase2.md`) | Mới. Đây là tầng §13.2 thiết kế |

Tiêu chí xếp một năng lực vào Tầng 2 (áp cho cả tương lai): dung lượng
lớn **và** tần suất dùng thấp **và** có cổng `isAvailable()` sạch để
tính năng vắng lặng khi chưa gắn (§13.3). Ngược lại, thứ thuộc trải
nghiệm cài-là-dùng-ngay phải ở Tầng 0 dù nặng.

### 13.2 Engine pack xây trên hạ tầng sẵn có

- **Định dạng: tái dùng `.i4upack`.** ZIP + `manifest.json` +
  `payloadSha256` trong manifest + `fileSha256` ở catalog + downloader
  tuần tự có resume/retry/verify + chặn zip-slip (`pack_file.dart`,
  `pack_download_manager.dart`, GLIB-001/002/003) — tất cả đã test.
  Cần mở rộng có kiểm soát: thêm `PackType.nativeEngine` (enum vốn
  append-only theo luật ghi trong `pack_manifest.dart`) và các trường
  manifest mới: `platform`, `abi`, `engineVersion`, `apiVersion`
  (phiên bản C-ABI của shim, §5.2), `minAppVersion`, thư viện entry,
  sha256 từng file. Trần cứng hiện tại 200 MB/pack chứa vừa engine;
  quota mặc định 50 MB cần nâng riêng cho loại này theo tiền lệ
  "moderator nâng quota" đã có.
- **Phân phối pack:** đính kèm release GitHub hiện tại (kênh sẵn có:
  APK arm64 sideload, IPA sideload, ZIP Windows, tar Linux + SHA256SUMS).
  App chỉ tải đúng URL + sha256 **ghim trong bản build đã phát hành** —
  không tin catalog động cho code (khác data pack cộng đồng: engine
  pack chỉ do dự án build/phát hành, không mở upload tự do).
- **Cài đặt:** giải nén vào thư mục tạm trong thư mục riêng của app →
  verify từng file → đổi tên atomic vào
  `extension_packs/doc_engine/<engineVersion>/<abi>/` → ghi registry
  (id, version, apiVersion, đường dẫn, kích thước, thời điểm). Chỉ giữ
  một bản khớp đang active; bản cũ dọn sau khi bản mới nạp thành công.
- **Nạp:** cổng `DocumentEngineGate.isAvailable()` theo đúng khuôn
  `TranslationEngine.isAvailable()` hiện hành (ví dụ `mlkit_engine.dart`
  ẩn tính năng trên nền tảng không hỗ trợ): đúng nền tảng **và** pack đã
  cài **và** `apiVersion` tương thích (shim tự báo qua hàm
  `in4up_doc_api_version()` ngay khi load; lệch thì tính năng tự ẩn kèm
  nút cập nhật pack, không bao giờ crash). Loader dùng đường dẫn tuyệt
  đối — tiền lệ `DynamicLibrary.open(fullPath)` đã có trong
  `packages/in4up_stt` (whisper), thay cho tên trần như các FFI cũ.
- **Theo nền tảng:**
  - *Android:* app vốn chỉ build `arm64-v8a` (`abiFilters` trong
    `android/app/build.gradle.kts`) ⇒ pack chỉ một ABI, không phình ma
    trận. Sideload trực tiếp nên việc nạp `.so` từ thư mục riêng của app
    là hợp lệ kỹ thuật.
  - *Windows/Linux:* pack `.dll`/`.so` theo kiến trúc máy đang dùng,
    nạp bằng đường dẫn tuyệt đối như Android.
  - *iOS — ngoại lệ phải nói thẳng:* iOS buộc code nạp vào phải ký theo
    chính ứng dụng và không có quyền JIT cho bản sideload không codesign
    hiện tại; **dlopen code tải về trên iOS là không khả thi** trong
    cấu hình này. Lựa chọn thật cho iOS là (a) Phase 1 chưa có Document
    Engine trên iOS (tính năng tự ẩn, các nền tảng khác không bị kéo
    theo), hoặc (b) đóng gói tĩnh một subset đã đo thiệt hại dung lượng
    vào IPA. Đã chốt **(a)** tại §13.7 điểm 3 (2026-12-29) kèm điều kiện
   mở lại (b).
  - *Web:* ngoài phạm vi như mọi native khác (PLAN-064 đã chốt khung).

### 13.3 Trải nghiệm "plug" — ba điểm chạm, không một cái nào được là nút chết

1. **Extension Centre** trong Cài đặt: gộp chung với model centre hiện
   có (người dùng chỉ thấy một "kho mở rộng" duy nhất), mỗi pack gồm
   tên, dung lượng, mô tả ngắn, trạng thái, nút Cài/Gỡ/Cập nhật. Nơi
   gỡ pack giải phóng dung lượng ngay lập tức.
2. **Plug đúng lúc cần (quan trọng nhất):** mở `.xlsx`/`.pptx` lần đầu
   khi chưa có pack → sheet *"Cần Document Engine (~35–50 MB, đo ở S5)
   để mở nguyên bản — Tải về"*, thay vì lỗi mơ hồ. Tương tự khi bấm một
   công cụ tài liệu ở Phase 1. Đây là phút người dùng sẵn lòng tải —
   giống cách model dịch ML Kit hiện nay chỉ tải khi người dùng bật
   engine dịch offline.
3. **Vắng lặng khi chưa gắn:** tính năng không hiện nút bấm chết; entry
   chỉ xuất hiện kèm trạng thái pack, đúng nguyên tắc "không hứa suông"
   mà PDF reader đã theo từ Wave 0 (ẩn tuỳ chọn song ngữ khi chưa nối
   được, thay vì bấm vào im lặng).

### 13.4 Bảo mật của code tải về (khác data pack ở mức nào)

Data pack sai thì hỏng dữ liệu; engine pack sai là chạy code lạ. Vì vậy
khung cứng hơn GLIB: chỉ nguồn phát hành chính thức của dự án; sha256
ghim trong app build và verify **trước** khi nạp; nằm trong thư mục
riêng của app (không nằm thư mục dùng chung); lệch checksum/apiVersion
thì từ chối nạp và báo rõ. Đây cũng là lý do format phải có trường
nguyên khối (manifest + catalogue ứng) thay vì tải file lẻ.

### 13.5 Con số kỳ vọng (đo lại ở S5 trước khi chốt)

- Core: **giữ nguyên baseline** — `size_guard.yml` không cần nới,
  artefact phát hành không đổi hình dạng.
- Pack Android: `.so` arm64 sau strip (mốc có WordCraft ~58 MB theo
  HANDOFF của Artefact) nén trong ZIP thường còn ~35–50 MB — **ước
  lượng cần đo**, phụ thuộc tập crate thật sự đóng gói.
- CI: thêm job báo cáo dung lượng pack riêng (không cộng vào baseline
  core); baseline chỉ đổi bằng PR của owner như luật hiện hành.

### 13.6 Áp dụng dần — không cải tạo ngược toàn app trong PLAN này

- Chỉ thành phần mới (Document Engine; sau này ONNX removal) đi đường
  pack ngay từ đầu để rút kinh nghiệm vận hành (phát hành pack, lệch
  phiên bản, gỡ/cài lại).
- Các native nặng đang bundled (PDFium trong core, llama.cpp…) **không**
  di chuyển trong PLAN-065: trích chúng thành pack là dự án riêng, rủi
  ro phá trải nghiệm cài-là-dùng. Sau khi khuôn Tier-2 chạy ổn, mới audit
  xếp tầng theo tiêu chí §13.1 và quyết từng mục.

### 13.7 Chốt của owner (2026-12-29)

1. ✅ **Đồng ý** mô hình 3 tầng + engine pack là đường mặc định cho
   Document Engine (thay câu hỏi nhị phân ở §11.1 cũ).
2. ✅ **Đồng ý** nguồn pack là GitHub Release kèm SHA256SUMS như hiện nay.
3. ✅ **Chốt 2026-12-29 (owner): chọn (a)** — Phase 1 không có Document
   Engine trên iOS (§13.2); tính năng tự ẩn qua gate như hiện hành, các
   nền tảng khác không bị kéo theo. Đóng gói tĩnh subset (b) **không bị
   loại vì dung lượng** — owner ghi rõ không ngại dung lượng IPA, chỉ
   ngại lỗi nặng khó lường. (b) chỉ khởi động khi đủ cả ba: (i) kiểm
   chứng được trước trên iPhone thật (xcframework tĩnh + ký chạy được,
   không chỉ build host); (ii) subset đi qua cùng gate fail-closed
   (engine vắng mặt/lệch apiVersion thì tự ẩn tính năng, không crash);
   (iii) đường Android/engine pack giữ nguyên không đổi. Chưa đủ ba
   điều kiện thì iOS giữ (a) — điều này không chặn Phase 2 trên Android.
   Lịch sử: khuyến nghị (a) sau S6 (2026-12-30, §10.2) nay thành quyết
   định chính thức.
4. ✅ **Bổ sung 2026-12-30**: nhập gói từ **file cục bộ** là đường chính thức
   ngang hàng tải từ mạng — người dùng tải `.i4upack` về máy bằng bất kỳ
   kênh nào rồi nhập trong app (verify sha256 + khoá nền tảng trước khi
   cài, cùng thư mục đích `extension_packs/doc_engine/`). Tải từ mạng trong
   app đấu vào cùng installer khi có bản phát hành.

---

## 14. Mindmap hai chế độ (Map ⇄ Outline) — học UX Artefact, lõi tri thức của In4Up

> Owner ghi nhận (2026-12-29): khá thích phần mindmap của Artefact, đặc
> biệt cơ chế hai chế độ. Khảo sát `ui/notes/MindMap.kt` (2.171 dòng)
> xác nhận cơ chế này gồm ba lớp:
>
> 1. **Hai chế độ xem/sửa qua lại (issue #156 của họ):** *Map* — sơ đồ
>    vẽ trên Canvas, kéo để nhìn, gập/mở nhánh; *Outline* — cùng cây đó
>    hiện thành chữ thụt lề (2 khoảng trắng/mức), sửa bằng bàn phím
>    (Enter thêm ý ngang, phím trên bàn phím ảo để thụt/thò mức).
>    Nguồn dữ liệu hai chiều: outline trong ghi chú (tiêu đề `#`, gạch
>    đầu dòng, thụt lề) được `parseOutline` đọc thành cây; cây ghi lại
>    thành `outline()` làm thân ghi chú (tìm kiếm/chia sẻ được), lưu
>    JSON riêng (`toJson`, có trần `MAX_NODES` chống phình), xuất OPML
>    2.0, nhập OPML và bản vẽ Excalidraw.
> 2. **Sáu bố cục một cây:** Balanced (tâm giữa, nhánh hai phía), Logic
>    (một phía trái→phải), Org (trên→xuống), Tree (cây thụt dòng),
>    Timeline (ý đầu dọc trục, nhánh trên/dưới), Radial (vòng tròn) —
>    kèm hướng đọc Auto/LTR/RTL tự suy từ ký tự (quan trọng với
>    In4Up: tiếng Ả Rập/Hebrew trong 26 locale).
> 3. **Một bản vẽ, nhiều đầu ra:** cùng một đường vẽ Canvas phục vụ màn
>    hình, xuất PNG và xuất PDF — không nhân ba code vẽ.
>
> **Vì sao đáng đưa vào In4Up, và khác gì bản Artefact:**
>
> - Thuần Flutter (`CustomPainter` — `lib/knowledge/visual/` đã có
>   painter cho hexagram/scatter), **không cần engine pack**, thuộc
>   Tầng 0 (Core) theo mô hình §13. Không mang code Kotlin sang: bê
>   *pattern* (cây ⇄ outline hai chiều, gập nhánh, một-code-vẽ) chứ
>   không bê 2.171 dòng Compose.
> - Bản Artefact dừng ở "ghi chú dàn ý thành hình". In4Up đi sâu hơn
>   bằng hạ tầng đã có: nguồn cây tự nhiên là **mục lục PDF**, cấu trúc
>   **Tipiṭaka** (phẩm/chương/mục), và — đúng như hội đồng "Bản đồ Ý
>   nghĩa" (PLAN-043 Pha E) đã thiết kế mà chưa code — **mạng khái niệm**
>   `ConceptNode`/`conceptId` với quan hệ cha–con, màu theo độ thành
>   thạo (hexagram/EMA sẵn có), mỗi nút mở lại đúng nguồn Evidence.
>   Tức là: Artefact cho khuôn giao diện hai chế độ; ngữ nghĩa tri thức
>   là của In4Up.
> - Đề xuất phạm vi tối thiểu khi làm (Phase 4, sau khi cổng Phase 1 ổn):
>   nút chuyển Map ⇄ Outline cho (a) text note/dàn ý markdown, (b) cây
>   mục lục của tài liệu đang đọc; gập/mở nhánh; xuất PNG/OPML. Bố cục
>   chọn 3 trong 6 của họ cho bản đầu: Balanced, Logic, Tree — hai bố
>   cục còn lại (Org/Timeline/Radial) thêm khi có nhu cầu thật. Sửa nút
>   thành thẻ ôn tập (FSRS) theo hướng hội đồng là việc của PLAN-043
>   Pha E, không gộp vào đây.
>
> Chi phí ước lượng (ghi rõ là ước lượng): một widget cây ⇄ outline +
> 3 bố cục + gập nhánh + xuất PNG ≈ 8–12 ngày công gồm test; OPML/PDF
> xuất cộng thêm khi cần.
>
> **Tiến độ đợt đầu (2026-12-29):** bản cơ bản đã vào code —
> `lib/features/mindmap/` (model `MindNode`, parser `parseMindOutline`,
> bố cục Balanced/Logic thuần số học, màn hình hai chế độ chạm-để-gập) +
> điểm mở từ menu tuỳ chọn của tài liệu văn bản trong thư viện Đọc;
> test ở `test/mindmap/`. Bản đầu chọn 2 bố cục (Balanced/Logic) như
> thiết kế rút gọn ở trên. Chờ CI + QA máy thật.
>
> **Phase 4b — owner yêu cầu cho sau (ghi để không quên):** nút mindmap
> gắn được **hình ảnh** và **âm thanh** (nghe đọc từ/nghe lại ngay trên
> nút), tiến tới **kiểm tra ôn tập (Anki/FSRS) ngay trên sơ đồ** — nút
> đổi màu theo trạng thái nhớ, chạm để lật-chấm điểm. Chuẩn bị sẵn từ
> bản đầu: `MindNode.imageRef`/`audioRef` đã có trong schema JSON
> (additive, dữ liệu cũ không có khóa vẫn đọc được). Phần ôn tập nối
> vào `WordEntry`/`LearnByHeart` theo đường ray PLAN-043 (không tạo
> hệ thống từ vựng song song) khi Phase 4b khởi động.

---

## Phụ lục — nguồn số liệu

- Artefact: clone `https://github.com/ArtefactApp/Artefact.git` tại
  `da4a929`; README.md, PLAN.md, HANDOFF.md, CODE.md, NOTICE,
  ATTRIBUTION.md, `engine/Cargo.toml`, `engine/mobile/Cargo.toml`,
  `engine/rust-toolchain.toml`, `engine/mobile/README.md`;
  `gh api repos/ArtefactApp/Artefact` (sao/fork/push, 2026-12-29) và
  danh sách release `v3.0.0-beta.13` (kích thước từng APK).
- UniFFI→Dart: release mới nhất của uniffi-dart nhắm UniFFI 0.31.2
  (experimental); hỗ trợ 0.32 đang mở PR — đối chiếu tại
  <https://github.com/Uniffi-Dart/uniffi-dart> ngày 2026-12-29.
  Artefact ghim `uniffi = "=0.32.2"` trong `engine/mobile/Cargo.toml`.
- In4Up: `tool/baseline_app_sizes.json` + `.github/workflows/size_guard.yml`
  (baseline REL-1.31.0: Android arm64 205.337.122 B, iOS 95.861.545 B,
  Linux 52.121.024 B, Windows 54.760.215 B; ngân sách +5%),
  `lib/features/great_library/services/pack_file.dart` +
  `pack_download_manager.dart` + `models/pack_manifest.dart` (định dạng
  `.i4upack`, trần cứng 200 MB, quota mặc định 50 MB, enum append-only),
  `lib/features/translation/engines/mlkit_engine.dart` (khuôn
  `isAvailable()`), `packages/in4up_stt/lib/stt_engine_whisper.dart`
  (tiền lệ nạp thư viện bằng đường dẫn tuyệt đối),
  `android/app/build.gradle.kts` (`abiFilters` arm64-v8a duy nhất),
  `README.md`/`README.vi.md` (mô tả study studio, waves PDF),
  `docs/pdf_reader_readera_upgrade.md`, `docs/project/BETA-1.29.0.md`
  (postmortem ghim pdfrx + số đo APK 204 MB),
  `lib/features/pdf_reader/`, `lib/core/files/incoming_file_classifier.dart`,
  `lib/screens/read_mode/services/unified_read_import_service.dart`,
  `build_final_complete.yml` (bước cargo-ndk SEA-G2P),
  `docs/plans/PLAN-056-unified-library-import-hub.md`,
  `docs/plans/PLAN-064-chm-offline-web-reader.md` (khuôn tham vấn mẫu),
  `AGENTS.md` (quy tắc vàng, độc quyền README/KANBAN của hub).

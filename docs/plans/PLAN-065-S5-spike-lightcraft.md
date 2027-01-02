# PLAN-065 Phase 4 — S5 SPIKE (go/no-go): LightCraft cho ảnh từ vựng

> Ngày đo: 2027-01-02. Branch: `arena/8d1759a3-in4up` (tên session của lát;
> prompt gốc gọi là `phase4/s5-lightcraft-vocab`), base `95e8418`.
> Rev engine ghim: `third_party/artefact` =
> `da4a92942a02f5716d566e53705bdc7a9a6b213e` (submodule chưa checkout trong
> sandbox — mọi dòng engine dưới đây đọc nguyên văn tại SHA đó từ bản clone
> sparse của `ArtefactApp/Artefact`, cộng `storytold/lightcraft`
> `8a0b91a95c30618b690374dd2db9d0684ebc9b23` cho schema settings; không đoán
> tên tool nào).
>
> **Kết luận: NO-GO cho LightCraft develop qua facade hiện hành.** Pipeline
> LightCraft thật **có** trong engine ghim và **đo được trên host**, nhưng nó
> nằm ở `PhotoEditor` (UniFFI, `engine/mobile/src/photo.rs`) — **không** nằm
> trong bảng 155 tool headless của `tools.rs`, và shim C-ABI của ta (21 hàm)
> không bind hàm photo nào. Từ Dart tới được nó bắt buộc sửa Rust/shim =
> cấm bởi INV-1 trong lát này. Theo đúng điều khoản của prompt (*"Không có
> tool ảnh [develop] trong bảng runtime -> dừng, báo cáo, lát đóng ở mức
> khảo sát"* và *"Thiếu spike xanh = chưa được viết UI"*), lát S5 **dừng ở
> báo cáo này: không UI, không thêm tool nào vào whitelist, không đụng
> Rust**. Đề xuất lát shim tường minh ở §6.

## 0. Vì sao phải đo trước

Giả định của prompt là LightCraft phơi các tool kiểu develop/crop/resize
qua `tools.rs` như các lát Phase 1/3 đã đi (`executeWrite` + whitelist Dart).
Giả định đó **sai một nửa**: bảng runtime có tool ảnh, nhưng toàn bộ là tool
ảnh-trong-trang-PDF (đặt/cắt placement, lưu ảnh nhúng, export trang), còn
develop (exposure/contrast/white-balance/crop-pixel) là một object UniFFI
riêng của mobile crate. Hai đường này khác nhau về ngữ nghĩa và về cổng tới
Dart, nên phải đo cả hai trước khi viết UI.

## 1. Bảng tool ảnh thật trong `tools.rs` @ rev ghim — số đo

`engine/crates/automation/src/tools.rs` (1487 dòng tại rev ghim): **155**
tool (`t("…")`), **49** khai `.ro()`, **26** khai `.destructive()`.
Grep nguyên văn trong file: `develop` **0**, `exposure` **0**, `contrast`
**0**, `brighten` **0**, `lightcraft` **0**, `remove_bg`/`background_removal`
**0**; `resize` 5 lần nhưng cả 5 đều là resize *hộp đặt* (placement rect)
của content/comment/form, không phải resize pixel.

Các tool đụng tới ảnh (đọc nguyên văn schema tại rev ghim):

| Tool | RO? | Schema (bắt buộc in đậm) | Ngữ nghĩa thật | Hợp cho ảnh từ vựng độc lập? |
|---|---|---|---|---|
| `page_render` | ✅ RO | {**doc**, **page**, dpi?≤600, hide_text_block?, hide_added_text?} | Render một trang PDF thành PNG | Cần một PDF trước |
| `page_images` | ✅ RO | {**doc**, **page**} | Liệt kê ảnh/Form mà trang vẽ, kèm rect/visible_rect sau clipping | Chỉ đọc |
| `image_hit` | ✅ RO | {**doc**, **page**, **point**[x,y]} | Hit-test ảnh/Form chứa điểm | Chỉ đọc |
| `photo_find_document` | ✅ RO | {**path**} | Tìm 4 góc tài liệu trong ảnh JPEG/PNG độc lập, trả corners dạng share 0–1 | **Đã whitelist RO sẵn**; chỉ *tìm góc*, không sửa ảnh nào |
| `comment_image_preview` | ✅ RO | comment_ref + {layer?, dpi?} | Preview lớp ký hình ảnh của comment | Không liên quan |
| `image_edit` | — | {**doc**, **page**, **image**(số từ `page_images`), **action**, rect?, quarters?, degrees?, path?}; action ∈ move/crop/rotate/rotate_by/flip_horizontal/flip_vertical/replace/delete | Sửa **placement** của một ảnh trên trang PDF. Nguồn nguyên văn: *"crop (rect: the part to keep …; **the pixels stay in place** and `page_images.visible_rect` shows the result)"* | Không: sửa cách PDF *vẽ* ảnh, không sinh file ảnh đã-sửa-pixel |
| `image_save` | destructive | {**doc**, **page**, **image**, **path**} | *"Write one of a page's raster images to path: **JPEG images unchanged, others as PNG**"* | Không: ghi bytes ảnh nhúng **nguyên gốc** (xem §2.1) |
| `page_enhance_camera` | — | {**doc**, **page**, corners[8]?, level 0–100?, mode ∈ original/colour/greyscale/bw} | *"Straighten a photographed document … level … even lighting so the paper turns white … more contrast … For bw the level is the threshold"* — dọn ảnh **scan tài liệu** bằng `camera_clean`, không phải LightCraft develop | Không: ngữ nghĩa giấy-trắng-scan, lại cần đường vòng qua PDF (§2.2) |
| `doc_create` | — | {**from** ∈ blank/images/text/office, paths?, dpi?, text?, path?, pages?, width?, height?, name?} | Tạo PDF mới; `from:"images"` = mỗi ảnh một trang | Chỉ là cửa ngõ vào đường vòng PDF |
| `doc_export_images` | — | {**doc**, **folder**, format ∈ png/jpeg/tiff?, quality?, dpi?, pages?} | Ghi các trang thành PNG/JPEG/TIFF theo trang (`<name>_page_<n>.*`), gồm edit chưa lưu | Ra file theo **trang** (canvas trang), không phải ảnh đã crop-pixel |
| `doc_export_all_images` | — | {**doc**, **folder**, pages?, min_size?} | Ghi ảnh các trang dùng, mỗi ảnh một lần: *"JPEG images unchanged, others as PNG"* | Byte-gốc như `image_save` |
| `page_add_image` | — | {**doc**, **page**, **path**, rect?} | Thêm file ảnh thành nội dung trang | Thêm vào PDF, không sửa file ảnh |
| `content_update` | — | {**doc**, **page**, **index**, rect?, crop[4] phân số?, rotate?, flip_h/v?, image?} | Sửa item đã thêm (move/resize/rotate/flip/crop-phân-số = tỉ lệ trim của hộp vẽ) | Placement trên trang, như `image_edit` |

⇒ Trong bảng runtime: **không tồn tại** tool develop/exposure/contrast/
white-balance/resize-pixel/remove-bg cho một file ảnh độc lập. Ba tool RO đã
whitelist sẵn (`page_render`, `page_images`, `image_hit`, `photo_find_document`)
không tạo ra file ảnh đã sửa nào.

## 2. Hai ứng viên tools.rs gần nhất — vì sao trượt cổng đo của lát

Cổng đo (prompt Bước 0.2 + nghiệm thu B29): *fixture ảnh → sửa → file đích
khác bytes đầu vào **đúng hướng đo được**, file gốc nguyên vẹn*. Hai ứng
viên còn lại sau bảng trên đều trượt cổng này ở tầng ngữ nghĩa — chứng minh
bằng code nguồn rev ghim, không cần chạy:

### 2.1 `image_edit`(crop) → `image_save`: bytes đích **bằng** bytes đầu vào

* `image_save` chạy `page_image_file(page, index)`
  (`engine/crates/engine/src/lib.rs:573`): lấy `img.object` rồi gọi
  `pdfcraft_create::image_file(&editor.cos, object)` — tức trích **stream
  ảnh đã nhúng trong PDF**, không render lại trang. Mô tả tool cũng nói
  thẳng: *"JPEG images unchanged"*.
* `image_edit` crop/rotate/flip là `Edit::EditPageImage` sửa content stream/
  ma trận đặt ảnh — chính mô tả ghi *"the pixels stay in place"*.
* Hệ quả: crop xong mà `image_save` thì file đích mang **đúng bytes gốc**
  (JPEG) — hướng đo được = *không đổi*, trượt B29 theo thiết kế. Muốn thấy
  crop phải render cả trang (`page_render`/`doc_export_images`): canvas vẫn
  là khổ trang, ảnh bị cắt nằm trong trang với vùng trống — đó là *trang đã
  render*, không phải file ảnh đã crop, và kích thước đích không giảm theo
  vùng crop. Không đáp ứng "sửa ảnh cho ảnh từ vựng".

### 2.2 `page_enhance_camera`: sửa thật, nhưng sai nghề

Tool này có bake pixel thật (`enhance_camera_page_at`,
`engine/crates/engine/src/camera.rs:147`: render trang → warp tứ giác →
`camera_clean::apply` → mã hoá JPEG/PNG thay ảnh trang). Nhưng:

* Ngữ nghĩa là **scan-tài-liệu**: làm giấy trắng đều sáng, tăng tương phản
  chữ, ở `bw` thì `level` là ngưỡng nhị phân. Ảnh từ vựng là *vật thể* (cốc,
  cây, con vật…), không phải tờ giấy chụp nghiêng — "paper turns white" áp
  lên nền ảnh thật sẽ phá nền thay vì sửa sáng.
* Nó sửa **trang PDF**, nên từ một ảnh từ vựng phải đi đường vòng:
  ghi ảnh tạm → `doc_create from:"images"` (tool mới) → corners phải truyền
  đủ 8 số theo khổ trang point → enhance → render/export trang ra PNG →
  đọc bytes đó vào `saveFromBytes`. Bốn tool mới vào whitelist cho một
  thao tác "tăng sáng" mượn danh scanner — và vẫn không có exposure/contrast
  thông thường.
* Đây không phải LightCraft: `camera_clean` thuộc `pdfcraft_engine`, không
  qua `lightcraft_pipeline`/`DevelopSettings` (đối chiếu §3).

⇒ Cả hai ứng viên đều không phải *LightCraft pipeline cho ảnh từ vựng*.
Đưa một trong hai vào whitelist lát này sẽ là tuyên bố sai nghề — đúng loại
lỗi mà các vòng duyệt trước đã chặn.

## 3. LightCraft thật nằm ở đâu — schema nguyên văn

`engine/mobile/src/photo.rs` (rev ghim, 105 dòng), header nguyên văn:
*"Pictures through storytold/lightcraft: a photo decoded into linear light,
developed with LightCraft's own settings (exposure, contrast, white balance,
crop, orientation, … as its `DevelopSettings` JSON, every field optional) by
its CPU pipeline, and saved as a JPEG."*

Object `PhotoEditor` (`#[uniffi::export]`, re-export ở
`engine/mobile/src/lib.rs:31,38`), ba hàm public:

```rust
pub fn new() -> Arc<Self>                       // #[uniffi::constructor]
pub fn render(&self, path: String, settings_json: String, max_side: u32)
    -> Result<RenderedImage, MobileError>        // preview RGBA để vẽ slider
pub fn export_jpeg(&self, path: String, settings_json: String,
                   out_path: String, quality: u8) -> Result<(), MobileError>
pub fn release(&self)                            // bỏ bản decode đã cache
```

Hành vi đọc từ code:

* `settings("")` = `DevelopSettings::default()` (ảnh như chụp); JSON hỏng →
  lỗi `"the develop settings are not valid: …"` — không sửa nửa vời.
* `render`: decode nguồn tối đa 2048px (`PREVIEW_SOURCE`), cache bản decode
  theo `(path, preview)` để kéo slider chỉ develop lại; `max_side` clamp
  16–2048; `RenderRequest::fit(side, side)`.
* `export_jpeg`: decode **toàn bộ** ảnh gốc, render `fit(max(w,h))`, mã hoá
  JPEG (`quality` clamp 1–100), `std::fs::write(out_path, jpeg)` — **ghi file
  đích riêng**, file nguồn không hề bị mở ghi. Đúng hình dạng lát này cần.
* Schema settings (`storytold/lightcraft` @ `8a0b91a`, crate
  `lightcraft-develop`, `crates/develop/src/settings.rs`): mọi field có
  neutral default, thiếu field = mặc định. Phần lát tối thiểu sẽ dùng:

  ```json
  { "light": { "exposure": 1.5, "contrast": 0, "highlights": 0,
               "shadows": 0, "whites": 0, "blacks": 0 } }
  ```

  Các khóa khác đã được upstream test chứng minh parse
  (`the_photo_editors_tools_are_settings_lightcraft_reads`): `geometry.rotate`,
  `light.whites/blacks`, `effects.clarity`, `detail.sharpen_amount`,
  `vignette.amount`, và crop `{"crop":{"geometry":{"rect":{"x0":0.125,"y0":0.0,"x1":0.875,"y1":1.0},"angle":0.0}}}`.

### Vì sao Dart không tới được `PhotoEditor`

1. **Không nằm trong bảng execute.** `MobileSession::tools()`
   (`engine/mobile/src/lib.rs:759`) trả đúng `pdfcraft_automation::tools()`
   (155 tool của `tools.rs`); `MobileSession::execute` (`:717`) dispatch vào
   automation `call()`. `PhotoEditor` không xuất hiện trong dispatch nào —
   gọi `execute("photo_…", …)` chỉ nhận unknown-tool.
2. **Shim không bind.** `packages/in4up_docs/rust/src/lib.rs` export **21**
   hàm `in4up_doc_*` (api_version, engine_version, last_error, free_string,
   free_buffer, create_session, destroy_session, open, close,
   document_info, outline, render_page, file_thumbnail, reading_blocks,
   page_plain_text, find_in_page, tools, execute, export_formats,
   export_office, save_office). Grep `photo|lightcraft|develop|export_jpeg`
   trong shim = **0**. Bindings Dart (`document_engine_bindings.dart`) cũng 0
   symbol photo (chữ "photo" duy nhất trong Dart facade là chuỗi whitelist
   `photo_find_document` có từ trước ở `document_session.dart:52`).
3. ⇒ Muốn dùng phải thêm hàm C-ABI mới vào shim = **sửa Rust**, bị INV-1 của
   lát cấm tuyệt đối ("Không sửa Rust/shim", "S5 dùng engine chỉ qua facade
   whitelist hiện hành"). Đây là điểm chặn duy nhất — không phải pipeline
   hỏng (đo ở §4).

## 4. Đo trên host — số đo thật

Sandbox của lát này không có cargo/flutter (INV-6), nên phép đo engine chạy
trên lane CI sẵn có của repo, đúng tiền lệ B21–B28:

* **Fixture** dựng bằng python3 thuần trong sandbox (không cần thư viện ảnh):
  PNG RGBA 64×48 màu đặc `(90,110,130,255)` — trùng cấu trúc fixture của
  upstream test — đo được **179 bytes** (`89 50 4E 47 …`). Fixture
  dựng-được-tái-lập là điều kiện cần của cổng đo và **đạt** ở tầng file.
* **Pipeline sửa được và đo được bằng bytes đầu ra (ở tầng Rust):** upstream
  test `develops_a_photo_and_saves_it` (`engine/mobile/src/tests.rs:647`,
  tại rev ghim) khẳng định trên chính fixture 64×48 đó:
  `render(path, "", 32)` → **32×24**; `render` với
  `{"light":{"exposure":1.5}}` → **trung bình kênh R cao hơn bản gốc > 10**
  (hướng sáng đo được); settings `"{not json"` → Err;
  `export_jpeg(path, {"light":{"exposure":0.5}}, out, 90)` → file đích bắt
  đầu bằng **`FF D8`** (JPEG magic).
* **Lane đo trên hạ tầng của ta:** job `Host test artefact-mobile` của
  `.github/workflows/artefact_engine_spike.yml`
  (`cargo test -p artefact-mobile --locked` tại đúng `ARTEFACT_REF=da4a929…`,
  checkout repo Artefact ngoài) — chính là phép đo trên. Run riêng của lát
  này: **53290848071** @ HEAD `8f140c6` — **cả hai job success** (`Host test
  artefact-mobile` + `Build libartefact.so arm64-v8a + đo dung lượng`, đo
  bằng `gh` sau khi chạy xong; log job không in tên từng test nhưng job
  `cargo test` xanh trọn bộ tức gồm cả `develops_a_photo_and_saves_it` tại
  rev đó). Đối chiếu: run **53194622421** (15 giờ trước lúc đo, cùng rev +
  cùng lệnh) cũng success cả hai job.
* **Đường tools.rs không đo được theo hướng cần:** §2.1 là suy luận từ code
  nguồn (image stream trích nguyên văn), **không** phải số đo engine — báo
  cáo ghi rõ để hub không đọc nhầm thành "đã chạy thử crop". Đo thật đường
  đó cần whitelist tạm `image_edit`+`image_save` (điều prompt cấm trước khi
  spike xanh) — vòng luẩn quẩn này cũng là lý do spike phải dừng ở đây.

Qua cổng Bước 0.2 theo nghĩa đen của lát (*"sửa được và đo được bằng bytes
đầu ra"* **từ Dart qua facade hiện hành**): **TRƯỢT** — sửa được ở Rust,
không sửa được từ Dart. Thiếu spike xanh ⇒ không viết UI, không thêm
whitelist (đúng điều khoản nghiệm thu của prompt).

## 5. Đường ảnh từ vựng hiện tại — điểm cắm UI (cho lát shim, không làm lát này)

Đọc `lib/features/vocab_image/` tại base `95e8418`:

* `vocab_image_picker_sheet.dart` — luồng device: `_pickDeviceImage`
  (camera/gallery qua `VocabImageService.pickCameraBytes/pickMediaBytes`,
  chỉ giữ bytes trong RAM) → xem trước, tuỳ chọn tách nền ML Kit
  (`BackgroundRemovalService.removeBackground`, nút cạnh preview) →
  `_saveDeviceImage` → `VocabImageService.saveFromBytes`.
  Đây là điểm cắm tự nhiên nhất: cạnh nút tách nền, thêm nút/slider sửa
  sáng **chỉ hiện khi engine available** (khuôn `DocumentEngineGate`/
  tự ẩn INV-2, không nút chết, không xin quyền lúc mở app).
* `around_me_screen.dart` — pick (+`prepareAroundMePhoto`) → overlay crop
  Dart có sẵn (`around_me_capture/cutout`, isolate) → tách nền ML Kit →
  collector lưu qua `saveFromBytes`. Crop Dart **đã có từ trước** ở đây;
  lát này không đụng và không được fork thêm pipeline Dart mới (§INV).
* Phễu lưu chung `VocabImageService.saveFromBytes` → `_saveBytesToAppStorage`:
  chuẩn hoá ≤1024px (JPEG q80 / PNG-alpha) ở isolate
  (`vocab_image_normalize.dart`, giữ nguyên khi không nhỏ hơn) → ghi
  `vocabulary_images/<md5(bytes)[:16]>.<ext>` → trả relative path cho
  `WordEntry.imageUrl`. Adapter của lát shim chỉ cần: ảnh nguồn (đường dẫn
  tạm từ bytes người dùng chọn) → `PhotoEditor.export_jpeg` ra **file đích
  tạm riêng** → đọc bytes đích → đúng phễu `saveFromBytes` sẵn có. File
  gốc của người dùng không bao giờ bị mở ghi.

## 6. Đề xuất tường minh

### 6.1 Whitelist facade: **không thêm tool nào trong lát này**

* Không thêm `image_edit`, `image_save`, `page_enhance_camera`,
  `doc_create`, `doc_export_images`, `doc_export_all_images` cho đường ảnh
  từ vựng — lý do §2 (bytes-gốc / sai nghề / placement).
* `photo_find_document` đã ở `kDocEngineReadOnlyTools` từ trước; lát này
  không dùng tới nó (chỉ tìm góc tài liệu — không có việc trong luồng ảnh
  từ vựng hôm nay).
* Hệ quả: `kDocEngineReadOnlyTools`, `kDocEngineWriteTools`,
  `docToolMayRunReadOnly/Write` không đổi một dòng. `pdf_geometry.dart`,
  `packages/in4up_docs/rust/**` không đổi (INV-1).

### 6.2 Lát shim R-S5 (đề xuất, cần duyệt vì đụng Rust)

> Nếu owner duyệt, đây là lát riêng kiểu R1 của Phase 2 S4 — không làm tiện
> tay trong S5.

1. **Shim** (`packages/in4up_docs/rust/src/lib.rs`): thêm 5 hàm C-ABI bọc
   `artefact::PhotoEditor` (crate đã được shim phụ thuộc sẵn qua
   `artefact-mobile`): `in4up_doc_photo_create`, `in4up_doc_photo_destroy`,
   `in4up_doc_photo_render` (copy-buffer RGBA như `render_page`),
   `in4up_doc_photo_export_jpeg`, `in4up_doc_photo_release`. Tăng
   `IN4UP_DOC_API_VERSION` 1→2 và `DocumentEngine.supportedApiVersion`
   tương ứng (gate từ chối pack lệch — hành vi sẵn có ở
   `document_engine_gate.dart:44`). Ghi nợ: đo lại dung lượng `.so`
   (`size_guard`) — `lightcraft-*` đã kẹt trong `artefact-mobile`
   (`ppt` dùng `lightcraft_codecs`) nên kỳ vọng tăng không đáng kể, nhưng
   phải đo, không tuyên bố trước.
2. **Facade Dart** (`packages/in4up_docs`): bindings 5 symbol + mặt
   `DocumentPhotoEditor` tối thiểu (create/dispose bắt buộc đối xứng vì
   editor cache bản decode; render trả `RenderedDocPage` sẵn có). Nhánh này
   **không** đi qua `execute`/whitelist tool — nó là segment riêng như
   `renderPage`/`fileThumbnail` hiện hành, và phải được ghi rõ như vậy
   trong doc-comment để không ai hiểu lầm là nới cổng execute.
   Lỗi JSON settings hỏng phải map về `DocEngineException` như các đường
   khác; engine vắng mặt ⇒ adapter trả null trong im lặng (kỷ luật Tier 2).
3. **Adapter Dart** (`lib/features/vocab_image/`): interface
   `developToNewFile({srcPath, destPath, settingsJson, quality})` — kiểm
   path tuyệt đối (kỷ luật opener của các lát trước), `settingsJson` dựng từ
   tham số nguyên tử (lát đầu: chỉ `light.exposure`), dest phải khác src
   (chặn ghi đè nguồn tại adapter, không chỉ tin UI).
4. **UI tối thiểu** ở điểm §5: nút "Sửa sáng" + slider exposure ở preview
   device của picker sheet; chỉ render khi engine available (gate), lỗi
   engine ⇒ giữ ảnh gốc và báo bằng `uiText` sẵn có của sheet. Kèm i18n
   hai file + widget test (`scrollUntilVisible`, `vi` + `Global*` delegates).
5. **Burn-in B29** (engine thật, lane corpus): fixture 64×48 PNG như §4 →
   `export_jpeg` exposure 1.5 (và/hoặc crop rect phân số) → file đích:
   JPEG magic `FF D8`, độ sáng trung bình **cao hơn** đầu vào đúng hướng đo
   của upstream test, kích thước đo được; file gốc **nguyên vẹn từng byte**
   (hash trước/sau). Test fake cho adapter + widget test luồng
   chọn→sửa→lưu (fake editor, không cần pack) như tiền lệ các lát.

## 7. Kết luận lát và nợ ghi rõ

* **S5 đóng ở mức khảo sát (spike NO-GO).** Không code UI/adapter/whitelist
  nào; deliverable duy nhất là báo cáo này. Đây là kết quả hợp lệ theo điều
  khoản của chính prompt lát, cùng khuôn với spike S4 Phase 2 trước khi
  owner chốt hướng.
* **Nợ QA máy thật:** không có (không có tính năng mới để nghiệm thu máy).
  Lát shim R-S5 (§6.2) khi làm sẽ có nợ riêng: pack API v2 trên máy thật
  (gate/upgrade pack cũ), slider preview trên ảnh thật >2048px, và kiểm tra
  ảnh hệ màu P3/ICC không bị rửa màu (comment trong `photo.rs` về chuyển
  linear Rec.2020 — engine đã xử lý, app chỉ cần không phá).
* **Run-id đo:** lane `Artefact engine spike (PLAN-065 Phase 0)`
  (`.github/workflows/artefact_engine_spike.yml`), run **53290848071** @
  `8f140c6` — ✓ success cả hai job. Đối chiếu cùng rev/lệnh: run
  **53194622421** ✓. Lát chỉ sửa docs nên các lane `plan065_tests`/
  `plan065_corpus` không kích hoạt theo `paths` của chúng (đúng thiết kế);
  `design_lint` chạy tại máy đo: không tái phát.
* **Không tự merge, không sửa README/KANBAN/PLAN trên nhánh con** — owner
  mở PR từ `arena/8d1759a3-in4up`.

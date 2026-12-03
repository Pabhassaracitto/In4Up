# PLAN-064 — Web Reader offline qua nội dung CHM (import + tải từ nguồn, owner tự update)

> Trạng thái: **PHƯƠNG ÁN ĐẠT CHỨT (owner đồng ý 2026-12-02)** — đã khảo sát codebase, chốt thiết kế, chờ triển khai P0/P1.
> Nguồn: người sở hữu — *«Tôi sở hữu một số web dạng CHM. Liệu tôi có nên tích hợp vô app để có thể import hay tải từ nguồn (tôi sẽ update) để chức năng web reader có thể hoạt động offline được.»*
> Tên mã kỹ thuật: **Offline Web Bundle (OWB)** — bộ sưu tập web offline dạng gói, mở bằng Web Reader hiện có.

---

## 1. Tóm tắt kết luận

**Có, nên tích hợp — nhưng KHÔNG viết bộ giải mã CHM/LZX trong app.**

Phương án tối ưu, chuẩn nhất: **chuyển đổi CHM → «web bundle» (gói HTML + CSS + ảnh, có manifest) ở khâu xuất nội dung** (owner tự làm bằng tool kèm), rồi app chỉ việc:
- **(a) import** gói đó từ file cục bộ, hoặc
- **(b) tải** gói đó từ một nguồn (URL),
- **(c) render** bằng WebView cục bộ đã có.

Lý do cốt lõi: Web Reader hiện tại **đã là một WebView** — nó render HTML/CSS/JS bản địa. Một web bundle là **đúng thứ WebView hiểu**, không cần giải nén LZX, không cần FFI native, không mang rủi ro của fileHelp cổ. Mọi hạ tầng cần thiết (phân loại file đến, lưu trữ bền vững, kiểm tra checksum, tải từ nguồn, update version) **đều có sẵn** trong repo (PSRC-222, READ-IMPORT-001, GLIB-001), chỉ cần thêm một tầng «bundle» nhỏ để nối chúng lại.

**Các quyết định đã chốt với owner:**
1. **Dạng gói**: **ZIP chuẩn**, bên trong là folder web + `manifest.json` ở gốc, đuôi đề xuất **`.i4ubnd`** (hoặc `.zip` cũng nhận).
2. **Vị trí UI**: tích hợp **ngay trong Web Reader home** (mục riêng «Web Offline»), **không** đưa lên Great Library.
3. **Ưu tiên**: **import file cục bộ trước** (P1), **tải từ nguồn sau** (P2). Nguồn tải tạm dùng URL demo; owner sẽ update và gửi link thật sau khi xong.

---

## 2. Khảo sát hiện trạng (cơ sở để lên phương án)

### 2.1 Web Reader hiện tại — chỉ làm được URL online

| Thành phần | Đường dẫn | Hiện trạng |
|---|---|---|
| Màn hình reader | `lib/features/web_reader/web_reader_screen.dart` | WebView (`webview_flutter`) trên mobile, `webview_win_floating` trên Windows, **mở trình duyệt ngoài** trên Linux |
| Điều khiển | `lib/features/web_reader/web_reader_controller.dart` | Lịch sử / bookmark / collection / ghi chú / tiến độ cuộn — **chỉ key bởi URL**, lưu Hive |
| Chuẩn hóa URL | `WebReaderController.normalizeUrl()` | **Bắt buộc http/https**, không nhận `file://`, không nhận đường dẫn cục bộ |
| Tải nội dung | `lib/features/web_core/web_content_fetcher.dart` | Chỉ cho entrypoint Web (`main_web.dart`), qua proxy — **không liên quan đến app native** |
| Giao diện | `web_reader_home_view.dart` | Dashboard: tiếp tục đọc, ghim, ghi chú, collection link |

⇒ **Web Reader chỉ nhận URL online. Không có đường nào để đọc HTML cục bộ offline.**

### 2.2 Luồng import file hiện tại — sẵn sàng nhận thêm loại file

- `lib/core/files/incoming_file_classifier.dart` (PSRC-222): phân loại theo đuôi / MIME / chữ ký đầu tệp. Các category: `pdf, textDocument, audio, video, dictionary(mdx/mdd)`. **Chưa có category cho web/bundle/CHM.**
- `lib/core/files/incoming_file_router.dart`: chép tệp từ ngoài vào thư mục bền vững của app (`in4up_pdfs`, `in4up_texts`…), rồi điều phối mở. Mở rộng bằng **1 enum + 1 case** là đủ.
- `lib/screens/read_mode/services/unified_read_import_service.dart` (READ-IMPORT-001): cổng nhập thống nhất của tab Đọc (`pdf, txt, docx, md, srt, lrc, json`). Cũng chưa có web bundle.

### 2.3 Hệ thống Pack (Great Library) — chính là mô hình «tải từ nguồn + update»

- `lib/features/great_library/services/pack_file.dart`: gói `.i4upack` = **ZIP có `manifest.json` + `data/` + `media/`**, có `payloadSha256` kiểm tra, chống zip-slip, giới hạn dung lượng/entry.
- `lib/features/great_library/services/pack_download_manager.dart` + `pack_download_store_file.dart`: tải gói từ nguồn (Firebase Storage), lưu bền vững, verify checksum.
- `lib/features/great_library/models/pack_manifest.dart`: schema versioned, type/license/status.

⇒ **Mô hình «owner xuất gói → user tải → verify → update version» đã có sẵn.** Đây là nền tảng chuẩn để xây «tải từ nguồn, owner tự update».

### 2.4 CHM — format kỹ thuật (lý do không parse trong app)

- CHM = container **ITSF/ITSP**: header + directory (PMGL/PMGI) + nội dung. Phần nội dung thường **nén LZX** (không phải deflate/ZIP).
- Bên trong là **các trang HTML + CSS + ảnh bình thường**, kèm stream đặc biệt: `#SYSTEM` (tiêu đề + trang mặc định), `.hhc` (thực dụ mục lục — HTML sitemap, thường lỗi ngữ pháp), `.hhk` (điều chỉ mục).
- **Không có package Dart/Flutter trưởng thành nào trên pub.dev đọc CHM/LZX.** Package `archive` (đang dùng) **không hỗ trợ LZX** — LZX là thuật toán riêng (aligned block, x86 filter, reset interval), viết từ scratch ~1000+ dòng, rủi ro cao, thiếu test corpus.
- Các reader lớn (Calibre, KOReader, viewer online) **đều giải nén/chuyển đổi ở khâu ingest**, không render trực tiếp CHM.

⇒ **Parsing CHM trong app = tự mang rủi ro bảo mật + bảo trì. Chuyển đổi ở khâu xuất nội dung là chuẩn mực.**

---

## 3. Các phương án đã xem xét

| Phương án | Ý tưởng | Đánh giá |
|---|---|---|
| **A. Chuyển đổi CHM → web bundle ở khâu xuất (KHUYẾN NGHỊ)** | Owner (hoặc tool kèm)解压 CHM thành folder HTML/CSS/Ảnh, viết `manifest.json` (tiêu đề, trang đầu, version, sha256), gộp thành gói ZIP. App import hoặc tải gói, render qua WebView cục bộ. | ✅ Tận dụng toàn bộ hạ tầng hiện có; WebView render bản địa; update dễ; rủi ro thấp. **Chọn.** |
| B. Parse CHM/LZX trong app (Dart thuần) | Viết decoder ITSF + LZX trong Dart | ❌ Không có package trưởng thành; LZX phức tạp; test corpus khó; bảo trì nặng. Bác. |
| C. FFI gọi native lib (chmlib/libchm) | Gắn lib C/Rust qua FFI để đọc .chm trực tiếp | ❌ Phải ship binary cho 5 nền tảng (Android .so, iOS/macOS framework, Windows .dll, Linux .so), build phức tạp. Chỉ hợp nếu **bắt buộc** drop file .chm nguyên bản vào app — không cần thiết khi owner tự xuất nội dung. Bác. |
| D. Web server cục bộ + WebView | App chạy HttpServer (127.0.0.1, port ngẫu nhiên) phục vụ bundle, WebView load `http://127.0.0.1:<port>/` | ✅ **Là phần render của A** — cách chuẩn để bundle có link tương đối/frame/ảnh hoạt động đúng trên mọi nền tảng. Chọn làm cơ chế render. |

**Kết luận: A + D.** A là mô hình dữ liệu, D là cơ chế render.

---

## 4. Phương án tối ưu (thiết kế chi tiết)

### 4.1 Mô hình dữ liệu: `WebBundle`

Một bundle = **folder các file web** (HTML/CSS/JS/ảnh) + `manifest.json`:

```json
{
  "schema": 1,
  "id": "english-grammar-v3",
  "title": "English Grammar (offline)",
  "entry": "index.html",
  "version": "3.0.0",
  "updatedAt": "2026-12-02T00:00:00Z",
  "sourceUrl": "https://…/english-grammar.i4ubnd",
  "sha256": "<hash toàn bộ gói>",
  "files": [ { "path": "index.html", "sha256": "…" }, … ]
}
```

- Lưu tại app documents: `…/in4up_web_bundles/<id>/…` + `manifest.json` ở gốc thư mục bundle.
- **Key ổn định của bundle là `id + version`**, không phải URL — để update thay thế được mà không mất dữ liệu.

### 4.2 Quy chuẩn gói: ZIP + manifest (đã chốt)

- **Dạng lưu: ZIP chuẩn** (package `archive` đã hỗ trợ, không thêm dependency).
- **Cấu trúc bên trong**: `manifest.json` ở **gốc** ZIP, các file web (HTML/CSS/JS/ảnh) ở bên cạnh hoặc trong folder con tùy ý. Tên entry trong ZIP tuân quy ước tương tự `.i4upack` (manifest ở gốc, nội dung ở các folder).
- **Đuôi file**: đề xuất **`.i4ubnd`** để phân biệt với zip thường; **app cũng nhận `.zip`** (chỉ cần kiểm tra manifest bên trong). Owner tạo gói bằng tool P0, gửi link hay lưu file đều được.
- **Kiểm tra**: verify `sha256` của gói trước khi lưu; chống zip-slip (mẫu có sẵn trong `pack_file.dart`).

### 4.3 Hai luồng vào (import + tải từ nguồn)

**Luồng 1 — Import (dùng PSRC-222, ưu tiên P1):**
1. Người dùng «Mở bằng in4up» / chọn file → `IncomingFileClassifier` nhận đuôi **`.i4ubnd` / `.zip`** (có manifest bên trong) hoặc folder web.
2. Router chép vào app storage, thêm **category `webBundle`** (1 enum + 1 case), mở `WebReaderScreen` với tham số **local bundle** thay vì URL.
3. Nếu đuôi là **`.chm`**: nhận rồi báo «CHM cần chuyển đổi bằng tool P0 trước», hướng dẫn owner chạy tool (không parse trong app).

**Luồng 2 — Tải từ nguồn (dùng mô hình GLIB, P2):**
1. Trong Web Reader home, mục **«Web Offline»**: owner paste URL gói (bất kỳ host tĩnh nào — demo có thể dùng URL tĩnh bất kỳ).
2. `WebBundleDownloader` (mô phỏng `PackDownloadManager`): tải ZIP → verify `sha256` → giải nén vào thư mục bundle → so sánh version với bản đang dùng → **đổi chỗ nguyên tử** (atomic swap) nếu mới hơn.
3. Nút **«Kiểm tra cập nhật»** gọi lại flow này — đây chính là **«tôi sẽ update»** của owner. Khi owner có link thật, chỉ cần đổi URL, code không đổi.

> Không dùng toàn bộ Great Library (luồng kiểm duyệt/catalog cộng đồng quá nặng cho nội dung owner tự quản). Tạo tầng **`web_bundle`** riêng, mô phỏng pack nhưng owner-controlled. Nếu sau này muốn đưa lên Thư Viện Chung, chỉ cần thêm `PackType.web`.

### 4.4 Cơ chế render: local HTTP server + WebView (phương án D)

- Sau khi bundle nằm trong app documents, app khởi động **HttpServer (`dart:io`) trên `127.0.0.1`, port ngẫu nhiên**, phục vụ đúng thư mục bundle.
- `WebViewController.loadRequest(Uri.parse('http://127.0.0.1:<port>/<entry>'))`.
- **Ưu điểm:** link tương đối, frame, ảnh, CSS hoạt động đúng trên cả Android/iOS/Windows; không phụ thuộc `file://` có giới hạn trên từng nền tảng; **không cần thêm dependency** (`dart:io` có sẵn).
- **Bảo mật (bắt buộc):**
  - Server **chỉ bind `127.0.0.1`**, không mở ra mạng.
  - `onNavigationRequest`: chỉ cho phép main-frame navigation **vào origin `127.0.0.1:<port>`**, chặn mọi link ra ngoài (CHM cũ có thể chứa script/ActiveX gọi ra ngoài — chặn ở đây).
  - `JavaScriptMode.unrestricted` vẫn giữ (để word-tap/TTS JS channel hiện có hoạt động), nhưng navigation bị giới hạn ở trên.
- **Fallback:** nếu server khởi động lỗi, dùng `WebViewController.loadFile(entryPath)` (webview_flutter có sẵn API) — nhưng server là path chính.

### 4.5 Tính năng Web Reader hiện có — giữ nguyên trên nội dung offline

- **Word tap / tra từ / trích đoạn batch**: JS channel hiện có chạy sau page load → **vẫn hoạt động** trên bundle (cùng origin localhost).
- **TTS đọc trang**: dùng `flutter_tts` native → hoạt động offline.
- **Dịch trang**: dùng proxy dịch online → **chỉ hoạt động khi có mạng** (ghi rõ trong UI, không hứa offline).
- **Tiến độ cuộn / bookmark / ghi chú**: hiện key theo URL → cần **chuyển key thành `bundleId + pagePath`** để: (a) update bundle không mất tiến độ, (b) nhiều bundle không chồng lấn. Thay đổi nhỏ trong `WebReaderController` (có thể giữ URL key cũ + thêm key bundle, hoặc migration).
- **Linux**: WebReader hiện mở trình duyệt ngoài → cần mặt bằng riêng cho bundle offline (mở `file://` hoặc server localhost trong trình duyệt ngoài; hoặc tạm ghi «chưa hỗ trợ trên Linux»). Đây là platform caveat cần owner biết.

### 4.6 Tool chuyển đổi CHM → bundle (owner-side, P0)

Chuẩn nhất: **1 tool CLI** (Dart hoặc Python, đặt trong `tool/`) để owner tự chạy khi update:

1. Nhận `.chm` (dùng extractor có sẵn như `7z x file.chm` hoặc libchm/chmlib CLI trên máy owner — **không vào app**).
2. Đọc `#SYSTEM` → lấy title + trang mặc định; parse `.hhc` → sinh TOC (có thể để nguyên HTML sitemap, WebView render được).
3. Gộp folder + viết `manifest.json` (version, sha256) → zip thành `.i4ubnd`.

Owner chỉ chạy **1 lệnh** mỗi lần update. Tool này **ngoài app**, không ảnh hưởng build Flutter.

---

## 5. Lộ trình triển khai (chia phase, mỗi phase nghiệm thu riêng)

| Phase | Nội dung | Phát triển | Nghiệm thu |
|---|---|---|---|
| **P0 — Tool xuất gói** | `tool/chm_to_bundle.py` (hoặc Dart CLI): CHM → folder + manifest + ZIP; có unit test cho manifest/checksum | Owner-side, không vào app | Owner chạy trên 1 file CHM thật, mở gói hasil đúng |
| **P1 — Import bundle (ưu tiên đầu)** | `IncomingFileCategory.webBundle` + classifier (`.i4ubnd`/`.zip` nhận, `.chm` hướng dẫn chuyển đổi), `WebBundleStore` (unzip + verify + lưu), mở `WebReaderScreen` local mode, render qua local server | App | Import 1 bundle → đọc offline được, link trong trang nhảy đúng |
| **P2 — Tải từ nguồn + update** | `WebBundleDownloader` (download + sha256 + atomic swap), nút «Kiểm tra cập nhật» + mục «Web Offline» trong Web Reader home | App | Tải từ URL → đọc; owner đổi version → user bấm cập nhật → nội dung mới, tiến độ cũ giữ được |
| **P3 — Tích hợp sâu** | Key tiến độ/bookmark theo `bundleId+pagePath`; word-tap/TTS/trích đoạn trên bundle; i18n đủ 8 locale (ADR-0002); test coverage | App | Toàn bộ tính năng reader hoạt động trên bundle offline; update không mất dữ liệu |

**Ưu tiên theo quyết định owner:** P1 (import) trước, P2 (tải + update) ngay sau. P0 là tiền đề của cả hai.

---

## 6. Rủi ro & lưu ý

1. **LZX không được hỗ trợ bởi `archive`** — nếu owner **tuyệt đối không muốn** chạy tool chuyển đổi và muốn drop `.chm` nguyên bản vào app → phải quay lại phương án C (FFI native), **không khuyến nghị**. Phương án A yêu cầu owner chấp nhận 1 bước chuyển đổi ở khâu xuất.
2. **Script/ActiveX trong CHM cũ** — chặn navigation ra ngoài origin localhost (§4.4) + tool P0 nên strip `<object classid=…>` / script gọi ngoài.
3. **Tiến độ cuộn** hiện key URL — phải migration/key mới để update không mất (§4.5).
4. **Linux** — WebReader mở trình duyệt ngoài; bundle offline cần mặt bằng riêng hoặc ghi limitation.
5. **Web entrypoint (`main_web.dart`)** — Web Core không có WebView, **không áp dụng** bundle offline (giống PDFium/STT: native-only). Ghi vào `docs/web/WEB_CORE_SUPPORT.md`.
6. **Bảo mật** — server localhost chỉ bind `127.0.0.1`; verify sha256 trước khi swap; chống zip-slip (mẫu trong `pack_file.dart`).

---

## 7. Quyết định đã chốt với owner (2026-12-02)

| # | Câu hỏi | Quyết định |
|---|---|---|
| 1 | Dạng lưu gói | **ZIP chuẩn** + `manifest.json` ở gốc; đuôi `.i4ubnd` (hoặc `.zip` cũng nhận) |
| 2 | Vị trí UI | **Tích hợp trong Web Reader home** — mục riêng «Web Offline», không đưa lên Great Library |
| 3 | Luồng vào ưu tiên | **Import file cục bộ trước (P1)**, **tải từ nguồn sau (P2)**; nguồn tải tạm dùng URL demo, owner sẽ gửi link thật sau |

**Khi owner có link thật, chỉ cần thay URL vào flow P2 — code không đổi. Triển khai bắt đầu từ P0 + P1.**

---

## 8. Tài liệu liên quan

- `docs/web/WEB_CORE_SUPPORT.md` — support matrix entrypoint Web
- `lib/core/files/incoming_file_router.dart` / `incoming_file_classifier.dart` — PSRC-222
- `lib/screens/read_mode/services/unified_read_import_service.dart` — READ-IMPORT-001
- `lib/features/great_library/services/pack_file.dart` / `pack_download_manager.dart` — GLIB-001 (mô hình gói + tải)
- `docs/adr/0003-pdf-reader-he-toa-do-va-dinh-danh-file.md` — quy ước key dữ liệu đọc theo file identity (tư tưởng áp dụng cho bundle)

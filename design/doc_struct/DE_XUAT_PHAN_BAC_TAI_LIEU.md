# Đề xuất: giữ phân bậc tiêu đề khi nhập PDF / Word

- **Ngày:** 2026-11-24 · nhánh `arena/a8f06ada-in4up` (đã rebase từ hub 251e, HEAD `07734327`)
- **Trạng thái:** đề xuất để anh duyệt — *chưa sửa một dòng Dart nào*
- **Bằng chứng đo được:** `design/doc_struct/gen_mau_docx.py` + `do_hien_trang.py`

---

## 1. Đo trước, bàn sau

Tôi dựng một `mau.docx` có đủ 4 loại tín hiệu phân bậc, rồi **port nguyên văn**
`docxXmlToPlainText` và `TextSplitterService._splitSmart` từ Dart sang Python
(sandbox không có Flutter SDK) để chạy thật trên file đó.

| Tín hiệu trong `word/document.xml` | Có trong file gốc | Còn sau khi nhập |
|---|---|---|
| `w:pStyle` (Heading 1/2/3) | 4 | **mất** |
| `w:numPr` + `w:ilvl` (danh sách 2 cấp) | 4 | **mất** |
| `w:sz` (cỡ chữ) | 2 | **mất** |
| `w:b` (in đậm) | 2 | **mất** |

Kết quả 12 đoạn đi vào tab Đọc — **đúng thứ tự, nhưng phẳng tuyệt đối**:

```
Chuong 1: Nen mong              ← H1, giờ y hệt thân bài
Doan mo dau cua chuong...
1.1 Khai niem co ban            ← H2, y hệt thân bài
Noi dung cua muc nho thu nhat.
Diem thu nhat                   ← mục danh sách ilvl=0
Diem con cua diem thu nhat      ← mục danh sách ilvl=1, thụt lề đã mất
```

Một đính chính về quy trình: bản port `_splitSmart` **đầu tiên** của tôi tự bịa
thêm luật "gộp câu ngắn vào dòng trước", làm kết quả hiện ra 10 dòng với tiêu đề
bị dán đuôi thân bài (`Noi dung... Diem thu nhat`). Tôi đã đối chiếu lại
`text_splitter_service.dart:87` — Dart chỉ `result.add(trimmed)`, **không có**
luật gộp đó. Đã sửa port, con số đúng là **12 dòng, không dính nhau**. Nêu ra vì
nếu tôi im thì con số sai đó đã thành luận cứ cho đề xuất.

### Ba chỗ làm mất phân bậc

1. **`text_source_loader.dart:570` `docxXmlToPlainText`** — regex chỉ bắt
   `</w:p>`, `</w:tr>`, `<w:br>`, `<w:tab>`, `<w:t>`. Không hề đụng tới
   `w:pStyle` / `w:outlineLvl` / `w:numPr`. Phần còn lại của bộ nạp .docx thì
   **rất tốt** (đọc ZIP từ central directory, 3 tầng dò `word/document.xml`,
   lọc `mc:Fallback` và `w:del`, dọn ZWSP) — hỏng đúng một bước XML→text.
2. **`text_source_loader.dart:171` `markdownToPlainText`** — *chủ động xoá* `#`,
   dấu đầu dòng, blockquote, đậm/nghiêng. Nên file `.md` đã đúng cấu trúc vẫn bị
   làm phẳng lúc mở.
3. **`unified_read_import_service.dart:259`** — văn bản trích từ PDF được ghi ra
   `.txt` phẳng. Cấu trúc chết **trước khi** reader nhìn thấy file.

---

## 2. Ba hướng anh nêu — đối chiếu với mã thật

### Hướng 1 (Markdown làm tầng hiển thị): **tôi đề nghị không làm**

Đây là chỗ duy nhất tôi phản biện anh, và lý do nằm ở chỗ In4Up **không phải
trình đọc tài liệu**. Mỗi dòng là một `TextItem` mang theo: bản dịch, phân tích
từ, IPA từng từ, karaoke TTS, 4 chế độ tô màu (`wordType` / `cefrLevel` /
`difficulty`), và offset ký tự để bôi chọn ghi ngược về provider.

Đoạn render thật nằm ở `colored_text_widget.dart` — nó **không** vẽ một chuỗi,
nó vẽ **từng từ một thành từng ô** rồi `Wrap` lại. Thay nó bằng `MarkdownBody`
nghĩa là vứt bỏ tô màu theo từ, IPA theo từ, karaoke và offset bôi chọn. Đổi một
tính năng đọc-học lấy chữ in đậm thì lỗ.

Kiểm chứng thêm: `pubspec.yaml` **không có gói markdown nào**; chỗ duy nhất
render markdown là `ai_chat_markdown.dart` cho bong bóng chat — nơi không cần
từ-vựng-hoá gì cả.

### Hướng 2 (suy luận phân bậc cho PDF): **đúng, và rẻ hơn anh tưởng**

`pdf_text_extractor.dart` đã giữ sẵn `textPage.charRects` — toạ độ **từng ký
tự**. Thậm chí `_rectPartsFromCharRects:259` đã đang dùng `current.height` để
tách dòng (`(next.top - current.top).abs() < height * 0.6`). Nghĩa là **tín hiệu
cỡ chữ đã nằm trong tay, chỉ đang bị vứt đi sau khi gom dòng**. Không cần thư
viện mới, không cần parse lại PDF.

### Hướng 3 (ưu tiên `pStyle`/`outlineLvl`/`numPr` cho .docx): **đúng hoàn toàn**

Và bảng đo ở trên cho thấy tại sao phải có **cả** nhánh dự phòng: dòng
`PHU LUC A` trong file mẫu là tiêu đề thật nhưng tác giả chỉ bôi đậm + cỡ 20pt,
không gán style. Chỉ đọc `pStyle` sẽ bỏ sót nó; chỉ đoán theo cỡ chữ sẽ bỏ sót
các heading được gán style mà không đổi cỡ. Phải xếp tầng đúng như anh nói.

---

## 3. Đề xuất: tách **Markdown-để-lưu** khỏi **Markdown-để-vẽ**

Ý tưởng Markdown của anh đúng — nhưng đúng ở tầng **lưu trữ/trao đổi**, không
phải tầng vẽ. Cụ thể:

> **Markdown là định dạng chuẩn hoá khi ghi file; `TextItem.level` là thứ tab
> Đọc thực sự dùng để vẽ.**

Như vậy giữ được toàn bộ cái lợi anh nhắm tới (một định dạng duy nhất cho mọi
nguồn, người dùng sửa tay được, xuất/nhập không mất mát) mà **không** phải động
vào renderer.

### Vì sao phần "vẽ" gần như miễn phí

Hai điểm nghẽn hoá ra lại là hai điểm tựa:

- `lib/models/text_item.dart` có **11 chỗ gọi constructor trên 5 file**, và
  **không có `toJson`/`fromJson`**. Thêm `int level` (mặc định 0, body) là thay
  đổi cộng thêm, không phá 225 chỗ đang đọc `.content`.
- **Mọi** cỡ chữ của một dòng đi qua **đúng một hàm**:
  `text_line_widget.dart:71 _fontSizeOf(data)` → `read_focus_policy.dart`. File
  policy đó đã là hàm thuần, và repo đã ghi rõ chủ ý *"tách sang
  `read_focus_policy` để test đo được bằng số (không phải dựng widget tree)"*.

Thêm một bậc thang cỡ chữ theo `level` vào đúng hàm thuần đó là có H1/H2/H3 —
không cần renderer mới, và **test được bằng số** đúng theo quy ước sẵn có của
repo.

### Một cái bẫy phải xử lý trước

Nếu chỉ đổi PDF sang ghi ra `.md` mà không đụng gì khác thì **vô ích**:
`text_provider.dart:758` thấy đuôi `.md` sẽ gọi `markdownToPlainText`, tức là
xoá sạch `#` vừa mới sinh ra. Bất kỳ phương án Markdown nào cũng **bắt buộc**
phải sửa chỗ tiêu thụ này, không chỉ chỗ sản xuất.

### Thứ tự tôi đề nghị làm

| Đợt | Việc | Vì sao xếp trước/sau |
|---|---|---|
| **A** | `TextItem.level` + bậc cỡ chữ trong `read_focus_policy` + parser Markdown giữ `#` | Nền móng. Tự nó đã sửa luôn lỗi "mở file .md bị phẳng" — có giá trị ngay cả khi dừng tại đây |
| **B** | `.docx`: đọc `pStyle`/`outlineLvl`, `numPr`+`ilvl`; dự phòng đậm+cỡ chữ | Tín hiệu tường minh, độ chính xác cao nhất, không phải đoán ngưỡng |
| **C** | PDF: suy luận từ `charRects` (cỡ chữ trung vị + dòng ngắn đứng riêng + tiền tố Chương/I./1.1/A.) | Phải đoán ngưỡng ⇒ cần A+B xong để có chỗ kiểm chứng kết quả |

Làm được từng đợt một, mỗi đợt tự đứng vững — không có đợt nào bắt anh phải nuốt
cả gói mới thấy lợi.

### Thứ tôi muốn nghe anh chốt

1. **Bậc cỡ chữ**: ×1.6 / ×1.35 / ×1.15 cho H1/H2/H3 (so với cỡ thân bài) —
   có hợp mắt anh không? Số này dễ chỉnh, nhưng nó là thứ anh nhìn thấy mỗi ngày.
2. **PDF ghi ra `.md` thay cho `.txt`**: file cũ đã trích rồi vẫn là `.txt` và
   vẫn mở bình thường, nhưng từ giờ file mới đổi đuôi. Anh muốn đổi, hay giữ
   `.txt` và chỉ nhúng cấu trúc vào metadata?
3. **File thật để chỉnh ngưỡng**: anh nói 3–5 file — tôi đang chỉ có file mẫu tự
   sinh. Đợt C cần ít nhất một PDF có mục lục/chương và một PDF trích từ OCR của
   anh thì ngưỡng mới đáng tin; tự tôi bịa file test sẽ ra ngưỡng đẹp trên giấy.

---

## 4. Phụ lục — chạy lại bằng chứng

```bash
python3 design/doc_struct/gen_mau_docx.py   # sinh mau.docx (12 đoạn, 4 loại tín hiệu)
python3 design/doc_struct/do_hien_trang.py  # chạy thuật toán hiện hành, in bảng mất mát
```

`do_hien_trang.py` là bản port *trung thực* của mã Dart hiện tại, không phải mã
đề xuất — mục đích để đo hiện trạng khách quan khi sandbox không có Flutter SDK.

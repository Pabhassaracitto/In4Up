# Góp ý thẳng: lưu trữ, tab Đọc/Hiểu, và chuyện bỏ tab Home

- **Ngày:** 2026-11-24 · nhánh `arena/a8f06ada-in4up`
- **Trạng thái:** góp ý để anh quyết — chưa sửa Dart
- Mọi con số dưới đây đo trực tiếp trên cây mã tại HEAD, không ước lượng.

---

## 1. Lưu trữ Markdown — được gì, và với điều kiện nào

**Điều kiện tiên quyết: `.md` là bản *phái sinh*, không phải bản gốc.** Giữ
nguyên PDF/DOCX gốc trong `in4up_texts/`, `.md` sinh ra cạnh nó. Nếu thiếu điều
kiện này thì mọi lợi ích bên dưới đổi dấu: suy luận sai một tiêu đề là `#` sai
bị đóng đinh vĩnh viễn, không sửa được.

Có điều kiện đó rồi thì được 5 thứ:

| Lợi ích | Hiện tại ra sao |
|---|---|
| **Nhập một lần, không mất lần hai** | PDF → ghi ra `.txt` phẳng (`unified_read_import_service.dart:259`). Cấu trúc chết vĩnh viễn, mở lại 10 lần vẫn phẳng |
| **Sửa tay được** | Máy đoán nhầm "PHỤ LỤC A" không phải tiêu đề → anh gõ thêm `##` là xong. Nếu nhét vào metadata nhị phân thì người dùng bó tay |
| **Đoán sai thì đoán lại được** | Giữ bản gốc ⇒ chỉnh ngưỡng rồi nhập lại, không mất chú thích vì `.md` không phải nguồn sự thật |
| **Mang đi chỗ khác** | Notion, Google Docs, Dropbox, Obsidian đều nuốt Markdown trực tiếp — anh đang bật sẵn cả 4 app đó |
| **Đồng bộ không vỡ** | Text thuần qua Dropbox/Drive không đẻ ra file "conflicted copy" nhị phân |

Thứ **không** được, nói trước để khỏi vỡ mộng: hai cột, bảng, cước chú, công
thức — Markdown không diễn đạt nổi. Với sách giáo trình nhiều bảng thì `.md`
vẫn là bản rút gọn.

Và nhắc lại cái bẫy: chỉ đổi đuôi `.txt` → `.md` mà không sửa
`text_provider.dart:758` thì **công cốc** — `markdownToPlainText` sẽ xoá sạch
`#` vừa sinh ra.

---

## 2. "Chuyển hết cho tab Hiểu, tab Đọc chỉ chuyên đọc" — nửa đúng

### Linh cảm của anh đúng: tab Đọc đang phình bất thường

| Tab | Dòng mã | File | So với Hiểu |
|---|---:|---:|---:|
| **Đọc** | **31.792** | 65 | **6,0×** |
| Nghe | 14.922 | 25 | 2,8× |
| Nhớ | 9.541 | 34 | 1,8× |
| Hiểu | 5.260 | 25 | 1,0× |
| Home | 4.413 | 16 | 0,8× |

Tab Đọc **to hơn cả 3 tab Hiểu + Home + Nhớ cộng lại**. Linh cảm "chỗ này quá
tải" là chính xác.

### Nhưng đích đến anh chọn thì tôi phản đối

**Lý do 1 — tra từ phải nằm ngay chỗ đang đọc.** Nguyên tắc Apple ở đây là
*"đặt hành động tại nơi phát sinh ngữ cảnh"*. Bắt người học chạm từ → nhảy sang
tab Hiểu → tìm lại đúng câu đó, là ba thao tác để làm một việc. Dòng đọc đứt
ngay tại đó. Đây đúng là thứ làm In4Up khác một trình đọc PDF thường, bỏ đi là
bỏ nhầm.

**Lý do 2 — tab Hiểu không phải cái thùng đang trống.** Đọc mã thì tab Hiểu
được dựng quanh **âm thanh**: `understand_waveform_painter`, `speed_chip`,
`loop_control_sheet`, `shadowing_button`, `lyric_line`, `lrc_line`. Đổ bộ công
cụ từ vựng vào đó = tạo ra tab quá tải **thứ hai**, chỉ là dời cục nợ.

**Lý do 3 — hai tab đã dùng chung một nguồn văn bản rồi.**
`understand_tab_connector.dart` đọc thẳng `TextProvider` của tab Đọc
(`text.lines.map((line) => UnderstandLine.fromTextItem(line))`), và tab Hiểu đã
có sẵn chế độ `textOnly` mô tả là *"mở thẳng không gian đọc hiểu từng câu"*.
Tức là **chồng lấn đã tồn tại và chưa ai thiết kế nó**. Chuyển thêm chức năng
sang sẽ làm chồng lấn này rối hơn chứ không gọn đi.

### Thứ thật sự đặt nhầm chỗ: Writing Studio

`lib/screens/read_mode/write_studio_screen.dart` — **3.119 dòng**, mở từ
`main_shell.dart:2578` như chế độ con **thứ hai của tab Đọc**.

Tab tên "Đọc" mà bên trong có "Viết". Đây mới là chỗ sai, và nó sai theo kiểu
tệ nhất: **thanh tab đang nói dối về cấu trúc app.**

| Thanh tab hứa | Thực tế bên trong |
|---|---|
| Nghe | Nghe · **Nói** · Thư viện video |
| Đọc | Đọc · **Viết** |
| Hiểu | Hiểu |
| Nhớ | Nhớ |
| Home | (bảng tin) |

**5 nhãn, 8 điểm đến.** Người học muốn luyện viết sẽ không bao giờ nghĩ tới
việc bấm "Đọc". Bốn kỹ năng ngôn ngữ thì hai cái bị giấu làm chế độ con.

### Tôi đề nghị

Không di chuyển tính năng giữa các tab. **Cắt phần lộ ra, giữ nguyên năng lực.**

Tab Đọc không quá tải vì *có nhiều chức năng* — nó quá tải vì **bày hết ra cùng
lúc**: 12 nút thanh trên + 24 điểm chạm ở dock + 36 ở sheet cài đặt. Câu trả
lời của Apple cho chuyện này là *progressive disclosure*, không phải di dời.

Việc đáng làm, theo thứ tự:

1. **Tách Viết khỏi Đọc.** Hoặc thành tab riêng, hoặc gom vào một chỗ trung
   thực hơn. Ít nhất đừng để nó nấp sau chữ "Đọc".
2. **Thiết kế lại chồng lấn Đọc × Hiểu `textOnly`** cho có chủ ý — quyết định rõ
   "đọc hiểu từng câu" thuộc về ai. Hiện tại nó nằm ở cả hai.
3. **Giảm chrome của tab Đọc** — đây đúng là việc mà `READ-TOOLBAR-001` đã giao
   cho agent khác, hồ sơ ở `design/read_toolbar/`.

---

## 3. Bỏ tab Home? — Với tư cách người theo trường phái Apple: **đừng bỏ, hãy sửa chỗ tiếp đất**

### Trước hết, gỡ một hiểu lầm

"Home là không-Apple" là sai. Apple ship dashboard làm tab đầu ở khắp nơi:
Fitness → *Summary*, Health → *Summary*, News → *Today*, App Store → *Today*,
Music → *Listen Now*. Tab bảng tin đứng đầu là **đúng khuôn Apple**.

Và 5 tab cũng không phạm luật — iPhone chịu được 5 trước khi phải đẻ ra "More".
Bỏ xuống 4 không mua được gì về mặt quy chuẩn.

### Nhưng app đang trả một khoản thuế đo được

`main_shell.dart:263` ghi cứng `_currentTab = _PrimaryTab.home`, và **không hề
có đoạn mã khôi phục tab cũ**. Nghĩa là:

> Mỗi lần mở app từ đầu, người dùng **luôn** đáp xuống Home và **luôn** phải
> chạm thêm một lần nữa mới tới chỗ làm việc.

Đó chính xác là cái mà anh gọi là "tập trung nhanh vào các nút còn lại". Nhưng
thủ phạm không phải sự tồn tại của Home — mà là **chỗ tiếp đất bị ghi cứng**.

Đồng thời tôi xác nhận linh cảm còn lại của anh: toàn bộ thẻ trên Home
(`MemoryGardenCard`, `FocusStreakCard`, `KnowledgeGraphPreview`,
`ContinueLearningCard`, `LearningGoalCard`) **không xuất hiện ở bất kỳ tab nào
khác** — chúng là bản xem trước của nội dung sống ở `memory_mode`. Home đang là
tiền sảnh, không phải phòng làm việc.

Chỗ Apple thật sự khắt khe là: **Summary/Today kiếm được chỗ đứng vì bấm thẳng
vào làm được việc, không phải vì nó soi gương các tab khác.** Home của In4Up
hiện nghiêng về soi gương.

### Việc tôi sẽ làm, xếp theo tỉ lệ lợi/hại

1. **Nhớ tab cuối cùng, hoặc đáp thẳng vào "Tiếp tục học".** Vài chục dòng, xoá
   luôn khoản thuế một-chạm-mỗi-phiên, **không xoá gì của ai**. Làm cái này
   trước và đo lại cảm giác đã.
2. **Bắt Home phải tự nuôi thân.** Mỗi thẻ hoặc hành động được ngay tại chỗ,
   hoặc biến mất. Thẻ chỉ để ngắm thì cắt.
3. **Xoá tab — chỉ sau khi có số.** Xem mục dưới.

### Lý do tôi chưa dám khuyên xoá

Tôi đã tìm `logEvent` / `trackEvent` trong toàn bộ `lib/`: **0 file**. App
không đo hành vi người dùng.

Nên nói thật: **không ai trong chúng ta biết Home đang được dùng nhiều hay ít
— kể cả anh, kể cả tôi.** Xoá một tab dựa trên cảm giác là canh bạc, mà cái giá
phải trả là 4.413 dòng mã và thói quen của người đang dùng. Làm bước 1 trước:
nếu sau khi hết đáp-xuống-Home mà anh thấy cả tuần không chủ động bấm vào Home
lần nào, thì lúc đó xoá là quyết định có căn cứ.

Một ghi chú kỹ thuật nếu sau này xoá thật: Quick Capture (nút mic) gọi từ
`main_shell.dart` và `widget_action_link.dart` nên sống sót; nhưng
`QuickSearchSheet` thì **chỉ có lối vào từ Home** — xoá Home là mất luôn nó.

---

## 4. Tóm tắt ba câu trả lời

| Câu hỏi | Trả lời |
|---|---|
| Lưu `.md` được gì? | Nhập một lần không mất lần hai, sửa tay được, mang sang Notion/Drive được — **với điều kiện `.md` là bản phái sinh, gốc vẫn giữ** |
| Dồn chức năng sang tab Hiểu? | **Không.** Chẩn đoán đúng (Đọc = 6× Hiểu), thuốc sai. Thứ đặt nhầm chỗ là **Writing Studio 3.119 dòng nấp trong tab Đọc** |
| Bỏ tab Home? | **Chưa.** Sửa chỗ tiếp đất ghi cứng trước (rẻ, không phá gì), rồi mới xét — và app chưa có telemetry nên hiện chưa ai đủ căn cứ để quyết |

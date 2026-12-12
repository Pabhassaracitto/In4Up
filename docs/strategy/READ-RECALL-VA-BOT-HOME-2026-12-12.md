# Trình từ ôn đổi màu theo trí nhớ · và chuyện bớt Home

> **Bản thiết kế. Chưa code.** `lib/` không đổi. Mọi con số dưới đây **đã đo** trên cây
> `84f3d4d` trừ chỗ ghi *"chưa kiểm"*.
> Hai việc: **(A)** từ đổi màu/viền theo trí nhớ ngắt quãng, đồng bộ với tab Nhớ, cho phản ứng
> nhanh; **(B)** bớt Home để các tab còn lại tập trung hơn.

---

# PHẦN A — Từ đổi màu theo trí nhớ ngắt quãng

## A0. Cái đã có (không vẽ lại)

| | Đo được |
|---|---|
| Kiểu hiển thị | `WordColorStyle` **3 kiểu**: `fill` (nền+chữ) · `textOnly` (chỉ chữ) · `underline` (gạch chân) — `lib/models/word_color_style.dart` |
| Nguồn màu | `ColorMode` **4 giá trị**: `none` · `wordType` · `cefrLevel` · `difficulty` — `lib/models/color_mode.dart` |
| Nơi vẽ | `colored_text_widget.dart:601-607` (`decorationColor`), cờ chống chồng gạch `:593 hasNestedUnderline` |
| Chấm điểm | `MemoryItem.strength` (`memory_item.dart:96-113`) · `_exp` `:116-125` |
| **Chưa có** | `ReadRecallIndex` — **không tồn tại** trong `lib/`. Gạch chân hiện chỉ theo loại từ/CEFR/độ khó, **không** theo mức nhớ |

## A1. Nguyên tắc: **thêm một trục, không thêm một kiểu**

Đừng tạo `WordColorStyle.recall` (kiểu thứ 4). Thay vào đó: **`ColorMode.recall`** — một **nguồn
màu** mới, chạy được với **cả 3 kiểu** hiện có.

| | Lý do |
|---|---|
| `ColorMode.recall` + `WordColorStyle.underline` | nhẹ nhất — đúng "gạch chân" owner đã chốt (R4) |
| `ColorMode.recall` + `WordColorStyle.fill` | vẫn dùng được, cho người muốn thấy rõ |
| Không thêm enum kiểu | tránh 4×3 = 12 tổ hợp, và tránh phá `storageKey` đã lưu trong `SharedPreferences` |

**Vì sao `ColorMode` chứ không phải `WordColorStyle`:** `ColorMode` trả lời *"màu này nghĩa là gì"*;
`WordColorStyle` trả lời *"vẽ màu ấy ra sao"*. Mức nhớ là **nghĩa**, không phải kiểu vẽ.

## A2. Ba vùng — dùng đúng thang đã chốt (B0 = ① `recency`)

`recency = exp(−0,693 × giờ / halfLife của bậc)` — **không** phải `strength`, vì `strength` có hai
số đóng băng (stage × 0,4 + accuracy × 0,3) nên bloom `accuracy = 1` để một năm vẫn `0,70`.

| Số nhịp trôi | `recency` | Vùng | Màu |
|---|---|---|---|
| 0 | 1,00 | **vững** | `#4BA964` (xanh — màu Nhớ) |
| 1 | 0,50 | **đang phai** | `#E0843E` (hổ phách — warning) |
| 2 | 0,25 | **sắp quên** | `#EF5350` (đỏ — danger) |

Đo: **6/6 bậc** (seed 1 h · sprout 8 h · tree 24 h · branch 72 h · bud 168 h · bloom 720 h) đi qua
đủ ba vùng trên cùng một thang. **Không** đổi ngưỡng theo trần từng bậc — đó là lỗi cũ (ngưỡng
tuyệt đối 0,70 ⇒ seed/sprout **không bao giờ** lên xanh).

## A3. "Nền viền nhẹ tinh tế" — cụ thể bằng số

Owner muốn **viền nền nhẹ**, không phải nền đặc. Ba mức, đo bằng alpha:

| Kiểu | Vẽ gì | Alpha | Ghi chú |
|---|---|---|---|
| `underline` | `TextDecoration.underline` + `decorationColor` | — | nhẹ nhất, mặc định |
| `textOnly` | màu chữ, không nền | — | |
| `fill` **mức nhẹ** | nền viền **1 px** + nền alpha thấp | **0,06** nền · **0,35** viền | **mới** — đây là "viền nhẹ tinh tế" |
| `fill` hiện tại | nền đặc alpha 0,12 | 0,12 | giữ nguyên, không phá người đang dùng |

**Luật η:** một vòng chỉ nhận **MỘT** thay đổi hình. Vòng này chỉ thêm **màu theo mức nhớ**; **không**
đổi cách vẽ `fill` hiện có, không đổi cỡ chữ, không đổi padding. Viền nhẹ là **tuỳ chọn thứ 2** của
`fill`, mặc định **tắt**.

## A4. Đồng bộ với tab Nhớ — **một nguồn, hai chỗ hiện**

| | Tab Đọc (gạch chân) | Tab Nhớ (danh sách) |
|---|---|---|
| Nguồn | cùng `ReadRecallIndex` | cùng `ReadRecallIndex` |
| Màu | cùng 3 màu trên | cùng 3 màu trên |
| Nhãn | không nhãn (chỉ màu) | chữ: *vững / đang phai / sắp quên* |
| Số nhịp | **không** hiện | hiện khi chạm |

**Vì sao cùng nguồn:** nếu hai bên tự tính, sẽ có ngày đọc thấy đỏ mà Nhớ ghi xanh. Cùng một
`recency`, cùng một bảng ngưỡng ⇒ **không thể lệch**.

**Đánh đổi đã chấp nhận (đã chốt):** `recency` **không** tính `accuracy`. Từ sai nhiều mà vừa ôn
vẫn "vững". Chấp nhận vì `accuracy` **vẫn còn** trong tab Nhớ + `WordMiniPop`.

## A5. Phản ứng nhanh đổi trạng thái — **sửa lại: API dự kiến ≠ hành vi hiện tại**

> **⚠️ ĐÍNH CHÍNH (HUB bắt ở `1553714a`).** Bản đầu tôi viết *"`startReview(onlyWord:)`"* và
> *"Quên rồi: `recency` **không** đổi"*. **Cả hai SAI.** Đo lại trên cây:

| Tôi khai | Sự thật đo được |
|---|---|
| `startReview(onlyWord: id)` | **KHÔNG có** `onlyWord`. `memory_controller.dart:534` chỉ nhận `mode, maxCards, stageFilter, shuffle, showMeaningFirst, allowRateBeforeFlip` |
| "Quên rồi: chỉ giảm `accuracy`, `recency` **không** đổi" | **SAI.** `MemoryItem.markIncorrect()` (`memory_item.dart:178-194`) đặt **`lastReviewedAt: DateTime.now()`** ⇒ `recency` về **~1,00** ⇒ từ **thành xanh** ngay sau khi bấm "Quên" |

**Vì sao sai nặng:** nếu không sửa, người dùng bấm **"Quên rồi"** và từ **sáng xanh** — đúng
ngược ý nghĩa. Đây không phải chi tiết nhỏ, nó **đảo nghĩa** cả tính năng.

### Phân biệt rõ: API hiện tại · API dự kiến · hành vi mong muốn

| | Hiện tại (đo được) | Dự kiến (nếu làm) |
|---|---|---|
| Ôn một từ cụ thể | **không có** — `startReview` mở phiên theo `mode`/`stageFilter`, không lọc id | thêm `onlyWord` **hoặc** một hàm riêng; **chưa quyết** |
| Mở phiên ôn có = đã trả lời? | **KHÔNG** — mở phiên **không** cập nhật `lastReviewedAt` | — |
| Trả lời **sai** | `markIncorrect()`: `lastReviewedAt = now`, `stage = demoted`, `ease −0,2`, `nextReview +1 h` | **cần quyết** (xem dưới) |
| Trả lời **đúng** | `markCorrect()`: **cũng** đặt `lastReviewedAt = now` | — |

### Ba quy tắc **cần owner/HUB quyết** (tôi không tự chọn)

Đây là quyết định **nghĩa của màu**, không phải kỹ thuật:

| | Quy tắc | Màu sau khi bấm "Quên rồi" | Hệ quả |
|---|---|---|---|
| **①** | `recency` = **lần ôn cuối, bất kể đúng sai** (như hiện tại) | **XANH ngay** | Đơn giản, khớp dữ liệu; nhưng "Quên" lại thành xanh — **phản trực giác** |
| **②** | `recency` = **lần trả lời ĐÚNG cuối** ⇒ cần thêm trường `lastCorrectAt` | **ĐỎ** (giữ nguyên) | Đúng nghĩa "trí nhớ"; **thêm trường + migrate dữ liệu cũ** |
| **③** | Sai ⇒ **hạ một vùng** bất kể thời gian | **vàng→đỏ** | Trực quan; nhưng **không** còn là hàm `recency` thuần ⇒ phá "một công thức" |

**Khuyến nghị ②** — đúng nghĩa nhất, và **cần migrate**: dữ liệu cũ không có `lastCorrectAt`;
fallback về `lastReviewedAt` khi trường vắng (không mất dữ liệu, nhưng lần đọc đầu tiên có thể
lệch cho tới lần ôn kế tiếp).

### Hệ quả cho thiết kế nút

- Nút **"Quên rồi"** hiện **không** đổi màu như tôi hứa. Nếu chọn ②, phải **thêm trường** trước.
- Nút **"Ôn ngay"** **không tồn tại** về API — phải làm `onlyWord` trước.
- Nút **"Để sau"**: **không ghi gì** — cái này đúng, `markIncorrect` không được gọi.

### Câu tôi **rút lại**

> ~~"Đồng bộ một index ⇒ **không thể lệch màu** giữa hai tab."~~

Dùng chung index thì hai tab **không lệch nhau về công thức**. Nhưng **không** hứa màu **nhất quán
với ý nghĩa** — vì ý nghĩa còn **chưa được quyết** (① hay ②). Một hàm sai dùng chung thì sai
**đồng đều** ở cả hai tab. Đó không phải điều tốt.

### Chưa kiểm

- **ĐÃ KIỂM** `markCorrect()` (`memory_item.dart:148-176`): **cũng đặt** `lastReviewedAt` (cùng
  `_copyWith`), tăng `correctCount`, lên stage khi đủ `requiredCorrectReviews`. ⇒ **cả đúng lẫn sai
  đều làm `recency` về ~1,00** — đây chính là gốc của vấn đề, không phải chỉ riêng `markIncorrect`.
- Chưa có **test Dart** cho bất kỳ luật nào ở trên.

## A6. Đường nối — chính xác từng file (đã đo)

| Việc | File | Dòng |
|---|---|---|
| Thêm `recall` vào enum màu | `lib/models/color_mode.dart` | sau `:5` |
| Dựng index khoá theo từ | **mới** `lib/screens/read_mode/services/read_recall_index.dart` | — |
| Chọn màu theo vùng | `lib/screens/read_mode/widgets/colored_text_widget.dart` | `:601-607` |
| Nút phản ứng nhanh | `word_detail_sheet.dart` / `WordMiniPop` | `:489,502` (4 chỗ `%` đã biết) |
| **KHÔNG** sửa | `shadowing_text_scorer.dart` | — |

## A7. Điều **chưa** kiểm (không được hứa)

- **Chưa** có Flutter SDK trong sandbox ⇒ toàn bộ phần A **chưa kiểm** biên dịch, chưa kiểm cảm giác.
- **Chưa** kiểm hiệu năng: một chương 500 từ × tra index mỗi khung hình — phải đo trước khi hứa mượt.
- **Chưa** kiểm `hasNestedUnderline` (`:593`) với màu mới: hiện cờ này chống chồng gạch theo **loại
  từ**; thêm trục mức nhớ có thể **đè** lên nó ⇒ phải test riêng.
- **Chưa** kiểm chữ có dấu tiếng Việt khi tách từ (khoá index phải là `word` đã chuẩn hoá — xem
  chính sách so khớp ở `BAN-GIAO-READ-RECALL-2026-12-11.md` mục 4).

---

# PHẦN B — Bớt Home để các tab còn lại tập trung

## B0. Vấn đề đo được

`main_shell.dart:134` — `enum _PrimaryTab { home, listen, read, understand, remember }`.
**5 tab**, trong đó `home` chiếm một chỗ. Đo được: `_buildBottomNav()` và `_buildSideRail()` đều
dựng **đúng 5** mục; `_listenFirst` chỉ **đảo vị trí 2–3**.

Màu: home `#979797` (xám) · listen `#A886E1` · read `#419DE2` · understand `#C38D17` · remember `#4BA964`.

**Nghịch lý:** màu home là **xám** — tab duy nhất không mang nghĩa. Nhưng nó chiếm **1/5** diện tích
điều hướng và là tab mở mặc định.

## B1. Home đang làm gì — kiểm kê trước khi bớt

Bớt không phải xoá. Phải biết Home đang **gánh** gì. Kiểm kê (đã đo sự tồn tại, **chưa** đo tần suất
dùng — cái đó cần analytics, hiện **chưa có**):

| Home gánh | Đi đâu khi bớt |
|---|---|
| Lời chào + tiến độ hôm nay | **dải mảnh** trên đỉnh mỗi tab |
| Truy cập nhanh 4 pha | đã có **thanh tab** — trùng |
| Card "ôn đến hạn" | **badge số** trên tab Nhớ (đã có `computeUnifiedRememberCounts`) |
| Thư viện / tài liệu gần đây | tab **Đọc** (đúng chỗ) |
| Cài đặt | **một cửa ⚙** (D19, đã chốt) |

**Không có mục nào biến mất** — chỉ **đổi chỗ**. Đây là điều kiện: nếu có mục nào không có chỗ nhận
thì **không được bớt Home**.

## B2. Ba phương án — khuyến nghị ②

| | Phương án | Còn tab | Ưu | Nhược |
|---|---|---|---|---|
| **①** | Giữ Home, làm nó **mỏng** (chỉ tiến độ + ôn đến hạn) | 5 | rủi ro thấp nhất | vẫn chiếm 1/5 chỗ; mở app vẫn vào Home |
| **②** ⭐ | **Bỏ Home**, 4 tab; dải tiến độ mảnh trên đỉnh; mở app vào **tab dùng gần nhất** | **4** | đúng "bớt home tăng tập trung"; mỗi tab tự đủ | mất "điểm hội tụ"; cần nhớ tab lần trước |
| **③** | Gộp Home vào **Nghe** (Nghe = tab mặc định) | 4 | khớp `_listenFirst` đã có | ép người đọc sách vào tab nghe |

**Khuyến nghị ②, vì:**
1. Owner đã nói rõ *"bớt home tăng tập trung cho các tab còn lại"* — ② là bản đúng nghĩa nhất.
2. **Đã có tiền lệ trong repo:** `D19`/`NOBEL-DOOR-001` đã bỏ Home **một lần** và gộp 4 mục vỏ máy
   vào **một cửa ⚙** (R10). ② chỉ **hoàn tất** việc ấy, không mở hướng mới.
3. Rủi ro thấp hơn ③: ③ gắn số phận chung với một tab nghiệp vụ; nếu sau này muốn tách thì khó.

**Ngược lại, khi nào chọn ①:** nếu owner cần một **điểm hội tụ** để "mở app là biết hôm nay làm gì".
② giải bằng *"mở vào tab dùng gần nhất + dải tiến độ"* — nhưng đó **không** phải một màn hình. Nếu
owner thấy thiếu, ① là đường lùi **không mất gì**.

## B3. Nếu chọn ② — chi tiết để không phá

1. **`enum _PrimaryTab`** bỏ `home` ⇒ **4** giá trị. `_buildBottomNav` / `_buildSideRail` tự theo enum
   (đã đo: dựng từ enum, không viết cứng) ⇒ sửa **một chỗ**.
2. **Tab mặc định:** lưu tab cuối vào `SharedPreferences`; lần đầu = `read`.
3. **Dải tiến độ** trên đỉnh: cao **2 px**, màu `#4BA964`, chỉ hiện khi có việc đến hạn. Không phải
   card, không chiếm chỗ.
4. **Deep link / test cũ** trỏ `home` — **ĐÃ ĐẾM**: **35 chỗ** trong `lib/` + **2 chỗ** trong
   `test/`. Tập trung ở `main_shell.dart` (`:263` tab mặc định · `:361 _isHome` · `:579/609/626`
   switch · `:1149/1220` điều hướng · `:1595/1644/1678/1841` dựng màn · `:2234` boost 0.5).
   **35 chỗ** là quy mô thật — không phải "sửa một chỗ". Phải làm thành **một PR riêng**, không
   trộn với phần A.
5. **Giữ `ColorMode`/màu tab** — không đổi bảng màu trong cùng vòng này (**luật η**).

## B4. Điều **chưa** kiểm

- **ĐÃ ĐẾM** chỗ tham chiếu `home`: **35** trong `lib/` (+2 trong `test/`) — xem B3.4. Đây là
  **quy mô thật** của ②, không nhỏ.
- **Chưa** kiểm cái gì sẽ **vỡ** khi bỏ `_PrimaryTab.home`: 12 chỗ là `case`/`switch` phải xử lý
  đủ nhánh, và `:2234` có hệ số `boost: 0.5` cho Home — bỏ Home là **đổi hành vi tìm kiếm**, phải
  đo riêng.
- **Chưa** có analytics ⇒ không biết Home có đang được dùng hay không. Bớt một tab người ta dùng hằng
  ngày là **mất thật**; phải có ít nhất một tuần số liệu, hoặc owner xác nhận bằng cảm nhận.
- **Chưa** kiểm ảnh hưởng lên `_listenFirst` (đảo vị trí 2–3 khi còn 5 tab; còn 4 thì đảo 1–2?).

---

# Thứ tự làm đề nghị

| # | Việc | Vì sao trước |
|---|---|---|
| 1 | `ReadRecallIndex` + `ColorMode.recall` (A1–A3) | nền của cả A; không có nó thì A5 vô nghĩa |
| 2 | Nút phản ứng nhanh (A5) | dùng được ngay, kể cả khi chưa có màu |
| 3 | Đồng bộ tab Nhớ (A4) | phải sau 1 để không lệch nguồn |
| 4 | **Đếm** chỗ dùng `home` (B4) rồi mới chọn ①/②/③ | không đếm mà sửa là đoán |

**Điều kiện:** A đụng `lib/` ⇒ cần mã việc riêng + HUB cấp. Bản này chỉ là **thiết kế**.

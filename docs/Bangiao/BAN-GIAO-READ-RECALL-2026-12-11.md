# BÀN GIAO — Quãng nhớ trong tab Đọc (`READ-RECALL-001`)

> **Từ:** nhánh `arena/15fe4d7b-in4up` · **Đến:** HUB `arena/01a0251e-in4up` / owner
> **Ngày:** 2026-12-11 · **Trạng thái:** việc **A** đã cấp (`VOCAB-EXP-001`) · việc **B** đã chốt
> thiết kế, chờ A land
> **Tài liệu gốc đầy đủ:** `docs/Bangiao/PROMPT-READ-RECALL-2026-12-11.md` (Phần A–G)
> **PR:** [#357](https://github.com/Pabhassaracitto/In4Up/pull/357)
>
> **Tài liệu này để làm gì:** một trang đọc trong 3 phút, đủ để biết *đang ở đâu*, *cần quyết gì*,
> *đã sai những gì*. Không cần đọc hết 7 phần.

---

## 1. Việc đang chia làm hai, có hai mã

| | Việc | Mã | Trạng thái |
|---|---|---|---|
| **A** | Sửa **hàm mũ** `_exp` trong `memory_item.dart` | **`VOCAB-EXP-001`** | 📋 HUB đã cấp (THƯ-11, `1756b63`). **Chưa có người nhận** |
| **B** | Vẽ **gạch chân 3 vùng** trên chữ tab Đọc | **`READ-RECALL-001`** | ⏸ Thiết kế **đã chốt**. Chờ A land |

**Vì sao tách:** A là **bug đúng nghĩa** (số hiển thị sai, sai ngược chiều) và sửa được độc lập.
B là **tính năng mới**. Gộp lại thì bug phải đợi tính năng — sai thứ tự ưu tiên.

---

## 2. Việc A — sửa hàm mũ (chỉ 1 file + test)

`lib/screens/memory_mode/models/memory_item.dart:116-125` — `_exp` là **chuỗi Taylor 10 số hạng**
thay cho `exp`. Nó chỉ trả `0` khi `x < -10`, nên vùng `[-10, −4]` không bị chặn và chuỗi cộng dồn
rồi bị `clamp` về `1,0`:

| Trôi | `exp` đúng | `_exp` | Sai |
|---|---|---|---|
| 5 half-life | 0,031273 | 0,048008 | 1,5× |
| 6 | 0,015639 | 0,134490 | 8,6× |
| **7** | **0,007821** | **0,628068** | **80,3×** |
| 10 | 0,000978 | 1,000000 | 1 022× |

**Nghĩa:** càng quên lâu máy càng báo **"nhớ tốt"** — ngược chiều. Từ bloom bỏ **một năm** vẫn
hiện **"vững"**.

**Cách sửa:** `import 'dart:math' as math;` → `math.exp(x)`, xoá `_exp`. `x <= -40 → 0`.
Giữ nguyên `-0,693`, trọng số `0,4/0,3/0,3`, half-life, `.inHours`, và **clamp ở CẢ HAI tầng**.

**Test bắt buộc:** 6 ca cho hàm mũ (trong đó **7 half-life = `0,00782`** là ca bắt lỗi) + 3 ca cho
`strength` (`bloom`, `accuracy = 1`): `0 hl → 1,000000` · `1 hl → 0,850022` · `10 hl →` **`0,700293`**
(**không phải `0,60`** — đó là trần của `seed`).

**Sẽ đổi số đang thấy ở 4 chỗ** — đây là **sửa đúng**, không phải hồi quy:
`word_detail_sheet.dart:489,502` · `memory_card_widget.dart:115` · `memory_list_view.dart:208`.

---

## 3. Việc B — đã chốt thang tín hiệu

### Vấn đề
`strength` = `0,4×bậc + 0,3×độ-đúng + 0,3×độ-mới`. Hai số hạng đầu **chỉ đổi khi có lần ôn** —
không ôn thì đứng yên. Nên **không dùng `strength` để chia 3 vùng được**:

> Từ bloom, `accuracy = 1`, **không ôn 1 năm**: `0,4 + 0,3 + 0,3×0,0002 = **0,700065**`
> ⇒ Nếu ngưỡng "vững" là 0,70 thì từ này **xanh mãi mãi**, kể cả 10 năm.

### ✅ Đã chốt: tô gạch chân theo `recency`

```
recency = exp(−0,693 × giờ kể từ lần ôn / halfLife của bậc)
```

`recency` **đã tự chuẩn hoá**: nó so thời gian trôi với **nhịp riêng của bậc đó**
(seed 1 h · sprout 8 h · tree 24 h · branch 72 h · bud 168 h · bloom 720 h).

| Số nhịp trôi | 0 | 1 | 2 |
|---|---|---|---|
| `recency` | 1,00 | 0,50 | 0,25 |
| Vùng | **vững** | **đang phai** | **sắp quên** |

**6/6 bậc đi qua đủ ba vùng, cùng một thang.**

### Vì sao không chọn `0,5×recency + 0,5×accuracy`
Đo được: từ `accuracy = 0,4` (sai 60% số lần) **vừa ôn xong** cho `0,5×1 + 0,5×0,4 = 0,70` =
**"vững"**. Từ vừa ôn thì luôn xanh, bất kể sai bao nhiêu ⇒ **gạch chân gần như một màu**.

### Đánh đổi đã chấp nhận
`recency` **không** tính `accuracy`. Từ sai nhiều mà vừa ôn vẫn "vững".
Chấp nhận được vì `accuracy` **vẫn còn nguyên** trong tab Nhớ và `WordMiniPop` — không mất dữ
liệu, chỉ **không đưa lên gạch chân**.

---

## 4. Chuẩn hoá tiếng Việt: **không phải NFC** — là **chính sách so khớp riêng**

> **⚠️ ĐÍNH CHÍNH LẦN NĂM — HUB bắt được lỗi về CHUẨN, không phải về số.**
> Bốn lần trước tôi sai con số. Lần này tôi gọi sai **tên**: gọi tập 30 cặp là *"sửa NFC"*.
> **Nó không phải NFC.** HUB chỉ đúng: hai thứ tự dấu **không tương đương chuẩn tắc**.

### Đo lại — khẳng định cũ của tôi SAI

```python
unicodedata.normalize('NFC', 'e\u0301\u0302')   # e + sắc + mũ  →  'é\u0302'  ← KHÔNG phải 'ế'
unicodedata.normalize('NFC', 'e\u0302\u0301')   # e + mũ + sắc   →  'ế'
```

Tôi từng viết *"`e` + sắc + mũ → `ế`"*. **Sai.** Chuẩn tắc Unicode **không** gộp trường hợp đó:
sắc (`U+0301`) và mũ (`U+0302`) **cùng ccc = 230** ⇒ chuẩn hoá **giữ nguyên thứ tự gốc**.
`é`+mũ và `ế` là **hai chuỗi khác nhau**, không tương đương chuẩn tắc.

### Vậy 30 cặp là gì — nói cho đúng

| Cách gọi | Đúng? |
|---|---|
| ~~"Sửa chuẩn hoá NFC"~~ | ❌ **SAI** — NFC không gộp hai thứ tự này |
| **"Chính sách so khớp tiếng Việt"** (`vietnameseMatchKey`) | ✅ **ĐÚNG** |

Đây là **quy ước riêng của In4Up**, không phải Unicode, và nó **thay đổi cách so khớp**:

- **Phạm vi hữu hạn:** chỉ `a ă â e ê i o ô ơ u ư y đ` + 5 thanh. Chuỗi khác đi qua **nguyên vẹn**.
- **Hai chuỗi khác nhau về chuẩn tắc sẽ coi là bằng nhau** ⇒ `é`+mũ **so bằng** `ế`.
  Với tìm từ tiếng Việt là đúng ý; với ngữ cảnh cần phân biệt thì **sai**.
- **Ảnh hưởng hàm dùng chung:** `ShadowingTextScorer.composeNfc` đang được shadowing dùng.
  Thêm 30 cặp là **mở rộng hành vi hàm dùng chung**, không phải bản vá cục bộ cho tab Đọc.

**Tên trong mã:** đặt `vietnameseMatchKey()` — **đừng** `normalizeNfc()`. Tên sai làm đời sau
tưởng nó là chuẩn.

### Số đo — và cái số 30 **không** chứng minh điều gì toàn cục

| | |
|---|---|
| Đo được | **30/75** đầu vào hỏng **khi** có "thanh trước, biến âm sau" |
| Gồm | `ằ ắ ẵ ẳ ầ ấ ẫ ẩ ề ế ễ ể ồ ố ỗ ổ ờ ớ ỡ ở ừ ứ ữ ử ợ ự ệ ộ ặ ậ` |
| **KHÔNG chứng minh** | **tính đúng cho toàn bộ Unicode.** 75 ca chỉ phủ **tiếng Việt** |

Bảng cũ **251 cặp** + **30 cặp** dưới ⇒ đo lại **0/75** · **0/146** ký tự Việt hoa/thường ·
**0** từ thật. **Vẫn chỉ là tiếng Việt** — đừng đọc số 0 là "đúng mọi thứ".

### 30 cặp — dạng "thanh trước, biến âm sau"

```dart
// CHÍNH SÁCH SO KHỚP TIẾNG VIỆT — không phải NFC.
// Hai thứ tự dấu có ccc bằng nhau nên Unicode KHÔNG gộp; ta gộp CÓ CHỦ Ý để tìm từ.
'à\u{0302}': 'ầ',  'à\u{0306}': 'ằ',  'á\u{0302}': 'ấ',  'á\u{0306}': 'ắ',
'â\u{0323}': 'ậ',  'ã\u{0302}': 'ẫ',  'ã\u{0306}': 'ẵ',  'è\u{0302}': 'ề',
'é\u{0302}': 'ế',  'ê\u{0323}': 'ệ',  'ò\u{0302}': 'ồ',  'ò\u{031B}': 'ờ',
'ó\u{0302}': 'ố',  'ó\u{031B}': 'ớ',  'ô\u{0323}': 'ộ',  'õ\u{0302}': 'ỗ',
'õ\u{031B}': 'ỡ',  'ù\u{031B}': 'ừ',  'ú\u{031B}': 'ứ',  'ă\u{0323}': 'ặ',
'ũ\u{031B}': 'ữ',  'ả\u{0302}': 'ẩ',  'ả\u{0306}': 'ẳ',  'ẻ\u{0302}': 'ể',
'ẽ\u{0302}': 'ễ',  'ọ\u{031B}': 'ợ',  'ỏ\u{0302}': 'ổ',  'ỏ\u{031B}': 'ở',
'ụ\u{031B}': 'ự',  'ủ\u{031B}': 'ử',
```

### ⚠️ Chưa có trong app — phải nói rõ

| | |
|---|---|
| 30 cặp nằm trong **app**? | **CHƯA.** Chỉ trong tài liệu. `lib/` **0 file** đổi |
| Có **test Dart** tại head này? | **CHƯA.** Viết khi vào `lib/` |
| Test bắt buộc | cả **hai thứ tự** × cả **chữ hoa / thường** |

### Chọn cục bộ hay dùng chung — **chưa chốt, và tôi không tự chốt**

HUB chỉ đúng chỗ tôi mâu thuẫn: tôi vừa nói *"sửa `composeNfc` sẽ đổi hành vi chung"*, vừa bảo
*"thêm 30 cặp"* — mà không nói **thêm vào đâu**. Ba đường, **cần HUB/owner chọn**:

| | Đường | Đổi hành vi chung? | Rủi ro |
|---|---|---|---|
| **A** | Thêm 30 cặp vào `_nfcPairs` của `ShadowingTextScorer` | ⚠️ **CÓ** — shadowing dùng chung | Mọi nơi gọi `composeNfc` đổi cách so khớp. **Phải có test hồi quy shadowing** |
| **B** | Hàm **cục bộ** `vietnameseMatchKey()` trong tab Đọc, **không** đụng `composeNfc` | ✅ KHÔNG | Trùng lặp logic; hai nơi cùng xử lý tiếng Việt theo hai kiểu |
| **C** | Tách lõi: `composeNfc` giữ nguyên + thêm tham số `khopTiengViet` | ⚠️ CÓ (mặc định đổi) hoặc không (mặc định tắt) | Sửa chữ ký hàm dùng chung |

**Khuyến nghị của tôi: B** — làm cục bộ trước, vì:
- Không đổi hành vi shadowing đang chạy ⇒ **không cần test hồi quy** cho phần chưa ai yêu cầu đổi
- Nhánh này là **tài liệu**; quyết định đổi hàm dùng chung là việc của HUB, không phải của tôi
- Nếu sau này cần dùng chung, nâng B → A **có kiểm soát** (lúc đó mới cần test hồi quy shadowing)

**Nhưng nếu làm A**, bắt buộc thêm:
1. **Test hồi quy shadowing** — mọi ca đang dùng `composeNfc` phải cho kết quả **không đổi**
2. Nêu rõ trong PR đổi hành vi chung, không giấu trong "sửa lỗi tab Đọc"

### Không xem 75 ca là bằng chứng đầy đủ

75 ca = 9 chữ nền × 5 thanh × 2 thứ tự, **chỉ chữ thường**, **chỉ tiếng Việt**. Nó chứng minh:
*"30 cặp này vá đúng 30 ca đã biết"*. Nó **không** chứng minh: chữ hoa (chưa quét), chuỗi trộn
ngôn ngữ, Unicode ngoài tiếng Việt, hay tổ hợp 3 dấu trở lên. **Test thật phải rộng hơn 75.**

**Việc của nhánh tài liệu (này):** nói đúng **bản chất** — chính sách so khớp riêng, phạm vi tiếng
Việt, **không** phải NFC. **Việc của người sửa `lib/`:** chọn A/B/C, viết 30 cặp + test Dart
(cả chữ **hoa/thường**, cả **hai thứ tự**).

## 5. Những chỗ tôi đã SAI — ghi lại để không lặp

| # | Tôi từng khai | Thực tế |
|---|---|---|
| 1 | "chỉ cần vẽ, không cần thuật toán mới" | `_exp` sai **80,3×**. Vẽ trước khi sửa = vẽ tín hiệu sai |
| 2 | "ngưỡng vững ≥ 0,70" | 2/6 bậc **không bao giờ** lên xanh (seed trần 0,60 · sprout 0,68) |
| 3 | "chia theo trần từng bậc là đủ" | **Không.** `0,4×bậc + 0,3×độ-đúng` là hằng số ⇒ bloom 3650 ngày vẫn 0,700 |
| 4 | "test A4: bloom sau 10 half-life = **0,60**" | **0,700293**. `0,60` là trần của seed |
| 5 | "`normalize()` để chuẩn hoá NFC" | **Hàm không tồn tại** trong Dart |
| 6 | "`composeNfc` thiếu 4 tổ hợp ⇒ NFC và NFD ra hai khoá" | **Sai cả hai vế.** (a) Không phải 4 — đo được **30/75**. (b) Câu tôi viết sau đó — *"NFD luôn xếp biến âm trước thanh"* — **cũng sai** (HUB bắt ở nghiệm thu `54fa9a5`): NFD sắp theo **ccc tăng dần**, không theo "biến âm trước". `NFD('ệ') = e + U+0323 + U+0302` — **nặng (220) TRƯỚC mũ (230)**. Với `ế` thì `sắc (230)` và `mũ (230)` **bằng nhau** ⇒ NFD **giữ nguyên** thứ tự gốc. Xem mục 4 |
| 7 | "test `.inHours` bị giòn" | **Sai.** Cắt cụt làm test **ổn định**; cái mất là **độ phân giải** |
| 8 | "mã phải là `READ-RECALL-EXP-001`" | HUB đã chốt **`VOCAB-EXP-001`**. Mã cũ là mã chết |
| 9 | "nút **Thêm vào Nhớ** cho từ chưa ôn" | Vô dụng — `addWord` chặn trùng ⇒ `false` im lặng |
| 10 | "đã sửa gốc hộp thư (ưu tiên ô trạng thái)" | vẫn **fallback quét cột Việc** ⇒ vẫn nhận trùng. Phải đọc thẳng `cells[2]` |

---

## 6. Còn treo

| Việc | Ai quyết | Ghi chú |
|---|---|---|
| **Nhãn `nam-cham:owner-duyet`** | owner | ✅ **đã gắn trên PR #357** (2026-12-11) |
| ~~**4 xung đột với HUB**~~ | — | ✅ **ĐÃ HẾT** — Git báo `MERGEABLE`; nhánh đã squash thành **1 commit trên nền HUB** (lịch sử tuyến tính). Prompt: nhánh này giữ **v4** + phụ lục nêu 7 thứ v1 thiếu |
| **README: `1.40.0+45` cạnh `versionCode 44`** | **HUB/cổng** | `refresh_readme_stats.py --check` **vẫn xanh** — guard chỉ kiểm "có mặt", không kiểm mâu thuẫn. **Không sửa README tay**; phải sửa ở cổng. Xem `GHI-NHAN-CONG-README-2026-12-12.md` |
| **`agent-kit/hop_thu.py` hỏng 2/28 ca tại chỗ** | HUB | `REPO = parent.parent` trỏ vào `tool/`. **Có sẵn từ trước.** CI chỉ `diff` nên không lộ |
| **QA máy thật** | owner | Chưa ai bấm thử. Mockup chỉ là bản vẽ |

---

## 7. Đọc gì tiếp

| Muốn | Đọc |
|---|---|
| Toàn bộ chi tiết + nhật ký 3 vòng nghiệm thu | `docs/Bangiao/PROMPT-READ-RECALL-2026-12-11.md` |
| Công thức gốc + luật η | `docs/strategy/NOBEL-G-FORMULA.md` |
| Quyết định kiến trúc | `docs/adr/0101-nobel-g-formula-eta-va-in4up-pipeline.md` (D26–D29g) |
| Bản vẽ bấm thử | `docs/visual/prototype/tabs/index.html` |

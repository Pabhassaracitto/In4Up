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

## 4. Chuẩn hoá tiếng Việt: **phải tách hai loại** — lỗi thật và chính sách

> **⚠️ ĐÍNH CHÍNH LẦN SÁU (HUB bắt ở `1553714a`).** Tôi đã khai ba con số khác nhau, **cả ba
> đều sai**: *"4 tổ hợp"* → *"30/75"* → và phép đếm *"9×5×2=75"* (**phép nhân ra 90**).
> Nguyên nhân gốc: tôi **gộp hai chuyện khác bản chất** vào một con số. Dưới đây tách rõ.

### Phép đếm tái lập được

| Nhóm | Số đầu vào |
|---|---|
| **6 nhóm CÓ biến âm** (`a`+trăng · `a`+mũ · `e`+mũ · `o`+mũ · `o`+móc · `u`+móc) × 5 thanh × **2 thứ tự** | **60** |
| **3 nhóm KHÔNG biến âm** (`i` · `y` · `d`) × 5 thanh × **1** (không có thứ tự thứ hai) | **15** |
| **Tổng** | **75** |

Công thức đúng: **`6×5×2 + 3×5×1 = 75`**. Không phải `9×5×2` (=90). Nhóm không biến âm
**không có** "hai thứ tự".

---

### LOẠI A — `composeNfc` **SAI so với chính NFC** (lỗi thật, 10 ca)

Đây là **bug**, không phải chuyện chính sách. Unicode nói một đằng, hàm làm một nẻo:

| Đầu vào | `composeNfc` cho | NFC đúng |
|---|---|---|
| `o` + móc`U+031B` + huyền`U+0300` | `ơ` + dấu rời | **`ờ`** |
| `u` + móc`U+031B` + sắc`U+0301` | `ư` + dấu rời | **`ứ`** |

**10 ca:** `ờ ớ ỡ ở ợ ừ ứ ữ ử ự`

**Vì sao:** móc ccc **216** < huyền/sắc ccc **230** ⇒ Unicode sắp móc **trước** thanh rồi dựng sẵn.
Bảng 251 cặp **thiếu** khoá cho 10 ca này.

**Sửa lỗi A = thêm đúng 10 cặp** — đây là làm cho hàm **khớp NFC**, không đổi chính sách gì:

```dart
'ơ\u{0300}': 'ờ', 'ơ\u{0301}': 'ớ', 'ơ\u{0303}': 'ỡ', 'ơ\u{0309}': 'ở', 'ơ\u{0323}': 'ợ',
'ư\u{0300}': 'ừ', 'ư\u{0301}': 'ứ', 'ư\u{0303}': 'ữ', 'ư\u{0309}': 'ử', 'ư\u{0323}': 'ự',
```

---

### LOẠI B — hai thứ tự **KHÔNG tương đương chuẩn tắc** (chỉ là **chính sách** nếu gộp, 16 cặp)

Đây **không phải bug**. Unicode nói rõ hai chuỗi **khác nhau**, và hàm đang làm **đúng**:

```
NFC('a' + huyền + trăng) = 'à' + trăng     ← KHÔNG phải 'ằ'
NFC('a' + trăng + huyền) = 'ằ'
```

Vì huyền và trăng **cùng ccc 230** ⇒ Unicode **giữ nguyên** thứ tự ⇒ **hai chuỗi không tương
đương chuẩn tắc**. Muốn gộp chúng thành một khoá tìm từ **là quyết định của In4Up**, không phải
chuẩn Unicode.

**16 cặp** (dạng "thanh trước, biến âm sau"): `ằ ắ ẵ ẳ ầ ấ ẫ ẩ ề ế ễ ể ồ ố ỗ ổ ậ ệ ộ ặ` phối với
`a ă â e ê o ô`

**Nếu chọn gộp** (chính sách so khớp tiếng Việt): thêm 16 cặp dạng `'à\u{0306}': 'ằ'` …
**Nếu không gộp:** không làm gì — hàm vẫn khớp chuẩn NFC sau khi sửa LOẠI A.

| Cách gọi | Đúng? |
|---|---|
| ~~"sửa NFC"~~ cho 16 cặp loại B | ❌ **SAI** — NFC không gộp hai thứ tự này |
| **"chính sách so khớp tiếng Việt"** (`vietnameseMatchKey`) | ✅ đúng — nếu chọn gộp |

---

### Tổng kết — ba con số, không lẫn

| | Số | Bản chất | Có phải sửa? |
|---|---|---|---|
| **Đầu vào đã quét** | **75** | `6×5×2 + 3×5×1` | — |
| **LOẠI A — lỗi thật** | **10** | `composeNfc` ≠ NFC | **Phải** — thêm 10 cặp |
| **LOẠI B — chính sách** | **16 cặp** | Unicode không tương đương | **Tuỳ chọn** của owner |

**Tên trong mã:** nếu làm loại B, đặt `vietnameseMatchKey()` — **không** `normalizeNfc()`.

### ⚠️ Chưa có trong app

| | |
|---|---|
| 10 + 16 cặp nằm trong **app**? | **CHƯA.** Chỉ trong tài liệu. `lib/` **0 file** đổi |
| Có **test Dart**? | **CHƯA** |
| Test bắt buộc | cả **hai thứ tự** × cả **chữ hoa / thường**; quét **đủ 75** ca, không chỉ 4 hay 14 |

**75 ca chỉ phủ tiếng Việt** — **không** chứng minh đúng cho toàn bộ Unicode.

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
| Quyết định kiến trúc | `docs/adr/0102-nobel-g-formula-eta-va-in4up-pipeline.md` (D26–D29g) |
| Bản vẽ bấm thử | `docs/visual/prototype/tabs/index.html` |

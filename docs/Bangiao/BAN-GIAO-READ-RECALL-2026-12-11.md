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

## 4. Chuẩn hoá tiếng Việt — **đo lại bằng script trong Git**, không bằng lời

> **⚠️ ĐÍNH CHÍNH LẦN BẢY (HUB bắt ở `5dba02bb`).** Tôi khai *"thiếu 10 cặp `ơ`/`ư`"*.
> **SAI.** Bảng `_nfcPairs` **đã có đủ** 10 cặp đó ở `shadowing_text_scorer.dart:275–284`:
> `'ơ'+huyền→ờ` … `'ư'+nặng→ự`. Tôi **đọc sai chính tệp mình vừa mở**.
>
> Cũng sai: bảng "16 cặp" của tôi **liệt kê 20 ký tự**, và tôi gộp `ậ ệ ộ ặ` vào nhóm *"chính
> sách"* trong khi chúng là **lỗi canonical reordering** thật (ccc **khác** nhau: nặng 220, mũ 230).
>
> **Nguyên nhân gốc của chuỗi sai này:** tôi đo bằng script chạy tay, **không nằm trong Git**,
> không ai kiểm lại được. Nay đã có script ở Git: **`tool/do_nfc_viet.py`**.

### Chạy lại được ngay

```
python3 tool/do_nfc_viet.py
```

Script đọc `_nfcPairs` **đầy đủ** (251 cặp, giải mã đúng `\u{XXXX}`), mô phỏng `composeNfc`
**1-1**, đối chiếu `unicodedata.normalize('NFC', …)`, và **phân loại ba nhóm** theo đúng thứ tự
HUB yêu cầu.

### Kết quả ĐO ĐƯỢC (tái lập bằng script trên)

**76 đầu vào** (**6 nhóm biến âm** × (5 thanh × 2 thứ tự + 1 biến âm đơn) **+ 2 nhóm i/y** × 5 thanh
= 66+10=**76** — **không** có `d×5` vì `đ` **không
nhận** dấu thanh; đưa vào là làm hỏng phép đếm).

| Loại | Số | Bản chất | Sửa |
|---|---|---|---|
| **(1) Canonical reordering chưa hỗ trợ** | **14** | **Lệch NFC THẬT.** `ậ ặ ệ ộ` (nặng **220** sau mũ/trăng **230**) · `ờ ớ ở ỡ ợ ừ ứ ử ữ ự` (thanh **230** trước móc **216**) | hàm cần **sắp dấu theo ccc** trước khi gộp — **hoặc** thêm cặp; **xem dưới** |
| **(2) Hai dấu CÙNG ccc** | **16 cặp ↔ 16 ký tự** | Unicode **giữ nguyên** thứ tự ⇒ hai thứ tự **không tương đương chuẩn tắc**. Gộp là **CHÍNH SÁCH** của In4Up, **không** phải NFC | tuỳ chọn — **chưa chốt** |
| **(3) Ngoài tiếng Việt** | — | **CHƯA KIỂM** — báo cáo này **không hứa** gì ngoài 8 nhóm trên | — |

**Chi tiết loại (1)** — đầu vào → NFC đúng | composeNfc:

```
[U+0061 U+0306 U+0323] → 'ặ' | 'ă'+nặng rời
[U+0061 U+0302 U+0323] → 'ậ' | 'â'+nặng rời
[U+0065 U+0302 U+0323] → 'ệ' | 'ê'+nặng rời
[U+006F U+0302 U+0323] → 'ộ' | 'ô'+nặng rời
[U+006F U+0300 U+031B] → 'ờ' | 'ò'+móc rời
[U+006F U+0301 U+031B] → 'ớ' | 'ó'+móc rời
[U+006F U+0303 U+031B] → 'ỡ' | 'õ'+móc rời
[U+006F U+0309 U+031B] → 'ở' | 'ỏ'+móc rời
… và 6 ca nữa (ợ ừ ứ ử ữ ự)
```

**Phản ví dụ để phân biệt (1) và (2):**

```
'e' + mũ(230) + nặng(220)  →  composeNfc 'ê'+nặng   | NFC 'ệ'      ← (1) LỖI THẬT
'a' + huyền(230) + trăng(230) →  composeNfc 'à'+trăng | NFC 'à'+trăng  ← (2) hai bên KHỚP
'a' + trăng(230) + huyền(230) →  composeNfc 'ằ'      | NFC 'ằ'      ← (2) thứ tự kia
```

Hai thứ tự ở (2) cho **hai kết quả khác nhau** — và Unicode **nói đúng là khác nhau**.
Nên đây **không phải bug**; gộp là quyết định của In4Up.

### Về đề xuất sửa — **tôi KHÔNG tự đề xuất sửa hàm chung**

HUB đúng: chưa kiểm đủ thì **chỉ ghi ví dụ đã chứng minh**, không đề xuất sửa `composeNfc`.
Điều đã chứng minh: **14 ca ở loại (1) lệch NFC thật**. Điều **chưa** chứng minh: sửa cách nào
đúng cho **mọi** trường hợp — nên đây là **việc của người sửa `lib/`, sau khi HUB cấp mã**.

Cần khi làm: **test Dart thật** + **test hồi quy shadowing** nếu đổi hành vi.

### ⚠️ Chưa nằm trong app

| | |
|---|---|
| Sửa gì trong `lib/`? | **CHƯA.** `lib/` **0 file** đổi trên nhánh này |
| Có **test Dart**? | **CHƯA** |
| Chính sách so khớp cục bộ / migrate Nhớ | **CHƯA CHỐT** — chờ HUB/owner |

## 5. Những chỗ tôi đã SAI — ghi lại để không lặp

| # | Tôi từng khai | Thực tế |
|---|---|---|
| 1 | "chỉ cần vẽ, không cần thuật toán mới" | `_exp` sai **80,3×**. Vẽ trước khi sửa = vẽ tín hiệu sai |
| 2 | "ngưỡng vững ≥ 0,70" | 2/6 bậc **không bao giờ** lên xanh (seed trần 0,60 · sprout 0,68) |
| 3 | "chia theo trần từng bậc là đủ" | **Không.** `0,4×bậc + 0,3×độ-đúng` là hằng số ⇒ bloom 3650 ngày vẫn 0,700 |
| 4 | "test A4: bloom sau 10 half-life = **0,60**" | **0,700293**. `0,60` là trần của seed |
| 5 | "`normalize()` để chuẩn hoá NFC" | **Hàm không tồn tại** trong Dart |
| 6 | "`composeNfc` thiếu 4 tổ hợp ⇒ NFC và NFD ra hai khoá" | **Sai cả hai vế.** (a) Không phải 4 — đo bằng `tool/do_nfc_viet.py`: **14 ca lệch NFC thật** + **16 cặp chính sách** (con số "30/75" tôi khai sau đó **cũng sai**, đã rút). (b) Câu tôi viết sau đó — *"NFD luôn xếp biến âm trước thanh"* — **cũng sai** (HUB bắt ở nghiệm thu `54fa9a5`): NFD sắp theo **ccc tăng dần**, không theo "biến âm trước". `NFD('ệ') = e + U+0323 + U+0302` — **nặng (220) TRƯỚC mũ (230)**. Với `ế` thì `sắc (230)` và `mũ (230)` **bằng nhau** ⇒ NFD **giữ nguyên** thứ tự gốc. Xem mục 4 |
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
| Quyết định kiến trúc | **Bản nháp, CHƯA đánh số ADR** — `docs/Bangiao/nhap/DE-XUAT-ADR-nobel-g-formula.md` (D26–D29g). Số `0102` chưa được cấp |
| Bản vẽ bấm thử | `docs/visual/prototype/tabs/index.html` |

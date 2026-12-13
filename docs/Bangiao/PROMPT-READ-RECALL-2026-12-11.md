# PROMPT v3 — Quãng nhớ trong tab Đọc

> **HUB: tài liệu lịch sử, chưa cấp việc READ-RECALL-001; không dùng nguyên văn để code.** Phải đọc `DINH-CHINH-READ-RECALL-001.md` và THƯ-11 trước. Các tuyên bố số liệu/cấu trúc bên dưới có thể sai hoặc đã cũ; test Python 28 ca chỉ mô phỏng, không phải test Dart; A/B/C NFC chưa chọn.

> **Từ:** nhánh `arena/15fe4d7b-in4up` (nhánh tài liệu/mockup — **không đụng `lib/`**)
> **Đến:** HUB `arena/01a0251e-in4up`
> **Ngày:** 2026-12-11 · **Bản:** **v3** — thay hoàn toàn v1/v2
> **Người thẩm định:** HUB — v1 bắt **3 lỗi**, v2 bắt **3 lỗi nữa**; nhánh tài liệu kiểm lại
> độc lập bằng số, xác nhận **cả 6 đúng**, và **tự thấy thêm 2 lỗi** trong chính prompt của mình.
>
> ## ⚠️ ĐỌC TRƯỚC: v3 TÁCH LÀM HAI VIỆC, KHÔNG GIAO CHUNG
>
> | | Việc | Mã | Trạng thái | Vì sao |
> |---|---|---|---|---|
> | **THƯ A** | Sửa `_exp` + test | **`VOCAB-EXP-001`** | ✅ **SẴN SÀNG GIAO** | Bug đúng nghĩa, độc lập, không phụ thuộc thiết kế |
> | **THƯ B** | Vẽ gạch chân 3 vùng | `READ-RECALL-001` | ⏸ **CHỜ CHỐT** | Còn **1 quyết định thiết kế** chưa ai chốt: ý nghĩa ngưỡng |
>
> **Không giao B khi A chưa xanh.** Và **không giao B khi mục B0 chưa được owner chốt** —
> B0 vạch ra rằng cách sửa ở v2 **không hoạt động**, dù HUB hay nhánh tài liệu đều từng tưởng là được.

---

# THƯ A — `VOCAB-EXP-001`

**Mã việc:** `VOCAB-EXP-001` (hợp lệ với `tool/ma_viec_guard.py` — vùng **`VOCAB`**, không phải `READ`; HUB đã chốt mã này trong THƯ-11 `1756b63`)
**Phạm vi:** **chỉ** `lib/screens/memory_mode/models/memory_item.dart` + `test/`
**Không đụng:** bất kỳ file UI nào. Thư A **không** làm gì hiện lên màn hình khác đi ngoài
**con số `%` đổi cho đúng** ở 4 chỗ (mục A5).

## Bước 0 — KHAI BÁO DANH TÍNH (bắt buộc)

Câu ĐẦU TIÊN trong báo cáo gửi owner:

> **EM NHẬN `VOCAB-EXP-001` — nhánh `{TEN_NHANH}`**

## Bước 0b — khớp lệnh

```bash
grep 'VOCAB-EXP-001' docs/project/AGENT-SYNC.md
git log --oneline --all --grep='VOCAB-EXP-001' | head -5
```

Đã có dòng `⏳ đang làm` / `✅ đã push` ⇒ **DỪNG**, báo owner. Không nhận trùng.

## A1. Lỗi đo được (không phải suy đoán)

`lib/screens/memory_mode/models/memory_item.dart:116-125` — `_exp` là **chuỗi Taylor 10 số
hạng**, không phải `exp`. Nó chỉ trả `0` khi `x < -10`, nên vùng `[-10, −4]` **không ai chặn**;
đa thức Taylor **bị cắt bậc 10** (không phải "bán kính hội tụ hữu hạn" — Taylor của `exp`
có bán kính hội tụ **vô hạn**; sai là do **cắt bậc**) cộng dồn thành giá trị **lớn dần**, rồi bị
`clamp(0,1)` về `1.0`.

| Số half-life trôi | `x` | `exp(x)` đúng | `_exp` hiện tại | Sai |
|---|---|---|---|---|
| 1 | −0,693 | 0,500074 | 0,500074 | 1,0× |
| 3 | −2,079 | 0,125055 | 0,125122 | 1,0× |
| 5 | −3,465 | 0,031273 | 0,048008 | **1,5×** |
| 6 | −4,158 | 0,015639 | 0,134490 | **8,6×** |
| **7** | **−4,851** | **0,007821** | **0,628068** | **80,3×** |
| 8 | −5,544 | 0,003911 | 1,000000 | 255,7× |
| 10 | −6,930 | 0,000978 | 1,000000 | 1 022,5× |
| 14 | −9,702 | 0,000061 | 1,000000 | 16 350× |

Kết quả: **càng quên lâu, tín hiệu càng báo "nhớ tốt"** — đúng chiều ngược.

## A2. Hậu quả — với stage `bloom` (half-life 720 h = 30 ngày), `accuracy = 0,9`

| Đã trôi | `strength` đúng | `_exp` hiện tại | Nghĩa đúng | Nghĩa đang báo |
|---|---|---|---|---|
| 90 ngày | 0,708 | 0,708 | vững | vững |
| **180 ngày** | **0,675** | **0,710** | **đang phai** | **vững** ← sai |
| **365 ngày** | **0,670** | **0,970** | **đang phai** | **vững** ← sai |

Từ bỏ **một năm** vẫn hiện xanh. Đây không phải sai số làm tròn — đây là **tín hiệu ngược chiều**.

## A3. Cách sửa

```dart
import 'dart:math' as math;          // thêm ở đầu file

// XOÁ _exp. Không giữ lại — nó không có ca dùng nào đúng.
double _recency(int hoursSinceReview, double halfLife) {
  if (halfLife <= 0) return 0.0;                       // phòng thủ, không phải bug sống
  final x = -0.693 * hoursSinceReview / halfLife;
  if (x <= -40) return 0.0;                            // exp(-40) ≈ 4e-18, coi như 0
  return math.exp(x).clamp(0.0, 1.0);
}
```

Dùng `math.exp` của Dart core — **không tự viết lại**. `-0.693` **giữ nguyên**: đó là `ln(2)`
viết tắt 3 số (lệch 0,07% so với `ln 2` thật — dưới mọi ngưỡng). Đổi nó là phạm vi khác.

## A4. Test PHẢI có (6 ca cho `_recency` + 3 ca cho `strength`)

**Phần 1 — `_recency`:**

| # | Input | Mong đợi |
|---|---|---|
| 1 | 1 half-life | `0,500 ± 0,001` |
| 2 | 2 half-life | `0,250 ± 0,001` |
| 3 | 3 half-life | `0,125 ± 0,001` |
| 4 | **7 half-life** | **`0,00782 ± 0,0001`** — ca v1 sai **80,3×** |
| 5 | 20 half-life | `≈ 0` (< 1e−6) |
| 6 | `halfLife == 0` | `0.0`, **không** ném `NaN`/`Infinity` |

**Phần 2 — `strength` hồi quy** (`stage = bloom`, `accuracy = 1,0`):

| # | Đã trôi | `strength` | Ghi chú |
|---|---|---|---|
| 7 | 0 half-life | **`1,000000`** | |
| 8 | 1 half-life | **`0,850022`** | |
| 9 | 10 half-life | **`0,700293`** | **KHÔNG phải `0,60`** |

> **⚠️ ĐÍNH CHÍNH v2 (HUB bắt, 2026-12-11):** v2 ghi ca 9 là `≈0,60` — **sai**.
> Tính đúng: `1,0×0,4 + 1,0×0,3 + 0,000978×0,3 = 0,700293`. Số `0,60` là **trần của `seed`**,
> không phải giá trị của `bloom`. Sai số cho phép: `±0,0005`.
>
> **Nhưng chính con số này vạch ra lỗi thiết kế thứ tư** — xem **B0**. Vì vậy nó **phải** là
> `0,700293`, không được "làm tròn cho đẹp" thành `0,70` mà giấu mất việc thang đo không xuống được.

**Cách test `strength` (đọc kỹ — dễ tưởng không test được):** `strength` gọi `DateTime.now()`
nội bộ (**không có** clock injection trong repo — đã `grep`, rỗng). Dựng
`lastReviewedAt = DateTime.now().subtract(Duration(hours: 7200))`, rồi assert theo **khoảng**
(`0,7003 ± 0,001`) để test không giòn theo giờ chạy. Không sửa chữ ký `strength` chỉ để test.

**Test đang thiếu hoàn toàn:** `grep 'strength' test/` = **0 file**. Đây là toàn bộ test của
`strength` trong repo.

## A5. Nói rõ với owner: sửa `_exp` sẽ **ĐỔI SỐ đang thấy** ở 4 chỗ

| File | Dòng | Hiện gì |
|---|---|---|
| `memory_mode/sheets/word_detail_sheet.dart` | 489, 502 | `%` chi tiết từ + thanh strength |
| `memory_mode/widgets/memory_card_widget.dart` | 115 | thanh strength trên thẻ |
| `memory_mode/widgets/memory_list_view.dart` | 208 | `%` trong danh sách |

Số sẽ **giảm** với từ đã lâu không ôn — đó là **sửa đúng**, không phải hồi quy. Phải ghi vào
báo cáo, kèm ảnh trước/sau nếu được, để owner không tưởng app "hỏng thêm".
*(`word_list_controller.dart` có `strength` riêng — **không** bị ảnh hưởng.)*

## A6. Cổng cho THƯ A

```bash
python3 tool/ma_viec_guard.py --check
python3 tool/kanban_index.py --check
python3 tool/test_nam_cham_guard.py
flutter analyze && flutter test        # số test KHÔNG được giảm
```

**Khai việc:** một dòng `VOCAB-EXP-001` vào `docs/project/AGENT-SYNC.md`, **chỉ sau khi
đã push**, kèm SHA ngắn + số CI run.

---

# THƯ B — `READ-RECALL-001` ⏸ **CHƯA GIAO** (B0 đã chốt, còn chờ THƯ A)

> **Trạng thái mở khoá:**
> - ✅ **(2) B0 ĐÃ ĐƯỢC OWNER CHỐT 2026-12-11 — chọn ① `recency`.** Không còn treo quyết định thiết kế.
> - ⏳ **(1) THƯ A (`VOCAB-EXP-001`) chưa land.** Phải đợi — xem lý do bên dưới.
>
> **Vì sao vẫn phải đợi A dù B không dùng `strength`:** B đọc `stage.reviewIntervalHours` và
> `lastReviewedAt` — **hai trường A không sửa**. Về mặt kỹ thuật, B **làm được song song**.
> Nhưng nếu B land trước, người dùng sẽ thấy **gạch chân đúng** trong tab Đọc cạnh **số % sai**
> trong tab Nhớ — hai chỗ nói khác nhau về cùng một từ. **Ưu tiên A trước để tránh mâu thuẫn
> nhìn thấy được.** Nếu owner muốn chạy song song, nói rõ trong PR để người nghiệm thu biết.

## B0. ⚠️ LỖI THIẾT KẾ THỨ TƯ — chuẩn hoá theo trần **KHÔNG tạo đủ ba vùng**

Đây là lỗi **HUB bắt đúng hướng nhưng nặng hơn HUB nói**, và nó là lý do B chưa giao.

**(a) Vì sao nặng hơn:** `stage` **tụt** chỉ khi `markIncorrect()` được gọi
(`memory_item.dart:180` — `stage.demoted`). Không có cơ chế nào hạ stage **theo thời gian**.
`accuracy` cũng chỉ đổi khi có lần ôn mới. ⇒ **`0,4×stage + 0,3×accuracy` là HẰNG SỐ** khi
từ chỉ trôi theo thời gian. Chỉ số hạng `recency` (trọng số **0,3**) cử động.

**(b) Hệ quả đo được** — `bloom`, `accuracy = 1,0`:

| Đã trôi | `strength` | `/recallCeiling` | Vùng theo cách sửa ở v2 |
|---|---|---|---|
| 0 ngày | 1,0000 | 1,0000 | vững |
| 90 ngày | 0,7375 | 0,7375 | vững |
| 180 ngày | 0,7047 | 0,7047 | vững |
| **365 ngày** | **0,7001** | **0,7001** | **vững** ← vẫn xanh |
| 3 650 ngày | 0,7000 | 0,7000 | vững |

**Chuẩn hoá theo trần không cứu được gì** cho `bloom`, vì trần = `1,0` ⇒ chia cho 1.
Và ở stage khác thì hỏng kiểu ngược lại:

| stage | sàn (recency→0) | trần | sàn/trần | Kết cục |
|---|---|---|---|---|
| seed | 0,30 | 0,60 | 0,500 | **kẹt "đang phai"** — không bao giờ xuống đỏ |
| sprout | 0,38 | 0,68 | 0,559 | kẹt "đang phai" |
| tree | 0,46 | 0,76 | 0,605 | kẹt "đang phai" |
| branch | 0,54 | 0,84 | 0,643 | kẹt "đang phai" |
| bud | 0,62 | 0,92 | 0,674 | kẹt "đang phai" |
| bloom | 0,70 | 1,00 | **0,700** | **kẹt "vững"** — không bao giờ xuống |

⇒ **Thang đo không đi qua được ba vùng ở bất kỳ stage nào.** Đó không phải "ngưỡng chưa
chuẩn" — đó là **sai đơn vị đo**.

**(c) ✅ ĐÃ CHỐT (owner duyệt 2026-12-11) — tô gạch chân theo `recency`, không theo `strength`:**

```
recency = exp(−0,693 × giờ kể từ lần ôn / halfLife của stage)
```

`recency` **đã tự chuẩn hoá**: nó so thời gian trôi với **nhịp riêng của chính stage đó**
(seed 1 h · sprout 8 h · tree 24 h · branch 72 h · bud 168 h · bloom 720 h). Vì vậy **mọi
stage đều đi qua đủ ba vùng** — cùng một thang, không cần hệ số:

| Số nhịp trôi | 0 | 0,5 | 1 | 2 | 3 | 5 |
|---|---|---|---|---|---|---|
| `recency` | 1,000 | 0,707 | 0,500 | 0,250 | 0,125 | 0,031 |
| vùng | vững | vững | đang phai | sắp quên | sắp quên | sắp quên |

Điểm mạnh: **"vững/đang phai/sắp quên" trả lời đúng câu người học hỏi** — *"từ này có đang
trễ nhịp ôn của nó không?"* — chứ không phải "điểm tổng hợp của nó là bao nhiêu".

**Cái mất:** `recency` **không** phản ánh `accuracy`. Từ ôn sai 8/10 lần vừa ôn 1 giờ trước
vẫn "vững". Đây là **đánh đổi thật**, không giấu:

| Phương án | Được | Mất |
|---|---|---|
| **① `recency`** (đề xuất) | 3 vùng hoạt động ở 6/6 stage; đơn giản; đúng câu hỏi "trễ nhịp chưa" | bỏ qua `accuracy`; từ hay sai vẫn xanh nếu vừa ôn |
| **② `0,5×recency + 0,5×accuracy`** | tính cả kỹ năng | `accuracy` cũng đứng yên khi không ôn ⇒ vẫn kẹt sàn, chỉ nhẹ hơn |
| **③ sửa thêm `stage` tự tụt theo thời gian** | mô hình tâm lý đúng nhất | **đổi cả tab Nhớ** — ngoài phạm vi thư này, cần ADR riêng |

**✅ ĐÃ CHỐT: ① `recency`.** Owner duyệt 2026-12-11. ② bị loại vì đo được: `accuracy = 0,4`
mà vừa ôn ⇒ `0,70` = "vững" ⇒ gạch chân gần như một màu. Lược đồ đầy đủ ở khối "KHUYẾN NGHỊ"
ngay dưới.

---

### ✅ KHUYẾN NGHỊ CỦA NHÁNH TÀI LIỆU: **chọn ① `recency`**

**Lý do gọn — ba câu:**

1. **① là phương án DUY NHẤT làm gạch chân hoạt động.** Đo trên 6/6 stage: 0 nhịp = **vững**,
   1 nhịp = **đang phai**, 2 nhịp = **sắp quên**. Cả ba vùng đều với tới được, ở mọi bậc.
   ② cho ra đúng một kết quả: từ vừa ôn thì xanh, gần như bất kể đúng sai bao nhiêu lần
   (`accuracy = 0,4` mà vừa ôn ⇒ **0,70 = "vững"**). Nghĩa là **gạch chân gần như không bao giờ
   chuyển màu** — vẽ ra cũng bằng không.
2. **① trả lời đúng câu người học hỏi.** Đang đọc, người ta không hỏi *"điểm tổng hợp của từ này
   là bao nhiêu"*; người ta hỏi *"từ này có đang trễ nhịp ôn của nó không?"*. `recency` **chính
   là câu trả lời đó**, và nó đã đo bằng đúng đơn vị: so thời gian trôi với nhịp riêng của bậc
   (seed 1 h · sprout 8 h · tree 24 h · branch 72 h · bud 168 h · bloom 720 h).
3. **① làm được ngay, không cần đổi gì khác.** Không đổi công thức `0,4/0,3/0,3` (owner đã chốt
   giữ), không đổi tab Nhớ, không cần ADR mới. ② cũng không đổi gì nhưng **không tạo ra tín hiệu**
   (xem lý do 1). ③ thì phải đổi cả tab Nhớ ⇒ ADR riêng.

**Cái mất của ①, nói thẳng:** nó **không** tính `accuracy`. Một từ ôn sai 8/10 lần nhưng vừa ôn
1 giờ trước vẫn hiện **"vững"**. Nhánh tài liệu cho rằng **đánh đổi này chấp nhận được** vì:
- Thứ đang vẽ là **quãng nhớ trên chữ khi đọc**, không phải bảng điểm năng lực. Ở đó, "từ này
  đang trễ nhịp" là thông tin hành động được; "từ này tôi hay sai" là thông tin cho tab Nhớ.
- `accuracy` **vẫn còn nguyên** trong tab Nhớ và trong `WordMiniPop` khi chạm vào từ. Không mất
  dữ liệu, chỉ là **không đưa nó lên gạch chân**.
- Nếu sau này muốn cả hai: đó là **③ mở rộng** (thêm chiều thứ hai cho gạch chân), cần ADR riêng
  vì đụng cách render.

**Nếu owner không đồng ý với đánh đổi trên** ⇒ chọn **②** và chấp nhận gạch chân sẽ **ít đổi
màu**; khi đó nên hạ ngưỡng "vững" xuống **0,85** để bù, nhưng phải nói rõ *"85% của thang trộn"*
chứ không phải "85% nhớ" — và **đó là quyết định thiết kế khác**, không phải hệ quả của ①.

> **Tóm một dòng để quyết:** ① cho **ba màu thật** và bỏ `accuracy` khỏi gạch chân ·
> ② **giữ `accuracy`** nhưng gạch chân gần như **một màu**. ① vẽ được, ② thì không.

### ⏳ Việc chặn thứ hai — phải sửa TRƯỚC khi vẽ (dù chọn ① hay ②)

**Chuẩn hoá tiếng Việt: `normalize()` không tồn tại trong Dart; `composeNfc` đúng khi thứ tự dấu
hợp ccc, hở khi thứ tự dấu nghịch ccc.**

> **⚠️ ĐÍNH CHÍNH LẦN SÁU — phép đếm của tôi KHÔNG tái lập được (HUB bắt ở `1553714a`).**
> Tôi ghi *"9 chữ nền × 5 thanh × 2 thứ tự = 75"*. **Phép nhân đó ra 90, không phải 75.** Và
> *"hở đúng 4 tổ hợp"* ở đầu mục thì **trái** với *"30/75"* ngay bảng dưới. Cả hai đều bị bỏ.
>
> **Phép đếm ĐÚNG (tái lập được):**
>
> | Nhóm | Số đầu vào |
> |---|---|
> | **6 nhóm CÓ biến âm** (`a`+trăng · `a`+mũ · `e`+mũ · `o`+mũ · `o`+móc · `u`+móc) × 5 thanh × **2 thứ tự dấu** | **60** |
> | **3 nhóm KHÔNG biến âm** (`i` · `y` · `d`) × 5 thanh × **1** (không có thứ tự thứ hai) | **15** |
> | **Tổng** | **75** |
>
> Nhóm không biến âm **không có** "hai thứ tự" — nên `9 × 5 × 2` là **sai công thức**. Đúng là
> `6×5×2 + 3×5×1`.
>
> **Kết quả đo lại bằng script độc lập (chạy trên `_nfcPairs` 251 cặp):**
> **ĐÍNH CHÍNH LẦN BẢY:** tôi khai *"thiếu 10 cặp `ơ`/`ư`"* — **SAI**, bảng **đã có đủ** ở
> `shadowing_text_scorer.dart:275–284`. Đo lại bằng script **trong Git**: `tool/do_nfc_viet.py`.
> **76 đầu vào** (8 nhóm chữ Việt hợp lệ, KHÔNG có `d×5` vì `đ` không nhận thanh):
>
> **(1) 14 ca canonical-reordering — LỆCH NFC THẬT:** `ậ ặ ệ ộ` (nặng 220 sau mũ 230) +
> `ờ ớ ở ỡ ợ ừ ứ ử ữ ự` (thanh 230 trước móc 216).
> **(2) 16 cặp hai-dấu-CÙNG-ccc — KHÔNG tương đương chuẩn tắc:** `ằ ắ ẳ ẵ ầ ấ ẩ ẫ ề ế ể ễ ồ ố ổ ỗ`.
> Gộp là **chính sách** của In4Up, **không** phải NFC.
>
> **Đừng lẫn (1) với (2).** `ậ ệ ộ ặ` thuộc **(1)**, không phải chính sách — HUB bắt đúng.
>
> `ậ ặ ệ ộ` (nặng sau mũ/trăng) · `ờ ớ ở ỡ ợ` `ừ ứ ử ữ ự` (thanh/nặng trước móc)
>
> | | |
> |---|---|
> | Prompt cũ (v1/v2/v3) ghi `normalize()` | **Dart core không có hàm này** ⇒ **không biên dịch**. Đã bỏ. |
> | `composeNfc` khi **thứ tự dấu hợp ccc** | **0 hỏng** |
> | `composeNfc` khi **thứ tự dấu nghịch ccc** | **14 ca lệch NFC thật** |
> | `composeNfc` khi **hai dấu CÙNG ccc** | **KHỚP NFC** — hai thứ tự **không tương đương chuẩn tắc**. Gộp là **chính sách**, **không phải lỗi** |

**❌ KHUYẾN NGHỊ CŨ (gọi hai lượt) — ĐÃ BỊ BÁC BỎ BẰNG SỐ.** Lặp lại không tạo ra phép gộp mà
bảng không có: `ê` + `U+0323` vẫn là hai ký tự sau 3 lượt.

**❌ CHỈ DẪN NÀY ĐÃ BỊ THAY THẾ — ĐỪNG LÀM THEO (HUB bắt ở nghiệm thu `1c0cd383`).**
Bản cũ viết: *"KHUYẾN NGHỊ ĐÚNG: bổ sung 30 cặp vào `_nfcPairs` … phải làm ở bảng"*. Câu đó **mâu
thuẫn** với bản bàn giao mục 4: thêm vào `_nfcPairs` là **sửa hàm dùng chung** của shadowing.

**✅ CHỈ DẪN ĐÚNG: A/B/C chưa chốt — HUB/owner chọn. Khuyến nghị B (cục bộ).**

| | Đường | Đổi `ShadowingTextScorer` (dùng chung)? |
|---|---|---|
| **A** | Sửa **14 ca canonical-reordering** trong `_nfcPairs`/logic gộp (+ 16 cặp **nếu** chọn chính sách) | ⚠️ **CÓ** ⇒ **bắt buộc test Dart + hồi quy shadowing** + khai rõ trong PR |
| **B** ⭐ | Hàm **cục bộ** `vietnameseMatchKey()` trong tab Đọc | ✅ **KHÔNG** |
| **C** | Thêm tham số `khopTiengViet` vào `composeNfc` | ⚠️ tuỳ mặc định |

**Lý do khuyến nghị B:** không đổi hành vi shadowing đang chạy ⇒ không cần test hồi quy cho phần
chưa ai yêu cầu đổi. Nhánh này là **tài liệu** — quyết định đổi hàm dùng chung là việc của HUB.
Nếu sau cần dùng chung thì nâng **B → A có kiểm soát**, lúc đó mới cần test hồi quy.

**Đây là CHÍNH SÁCH SO KHỚP TIẾNG VIỆT, KHÔNG phải NFC.** Không khẳng định tương đương chuẩn tắc:
`NFC('e\u0301\u0302') = 'é\u0302'` ≠ `ế` — sắc và mũ cùng ccc 230 nên Unicode **giữ nguyên**
thứ tự. Số ĐO bằng `tool/do_nfc_viet.py`: **14 ca lệch NFC thật · 16 cặp cùng-ccc là chính sách**. Chi tiết: `BAN-GIAO-READ-RECALL-2026-12-11.md` mục 4.

**Test khi làm:** quét **rộng hơn 76 ca** — 76 chỉ phủ **8 nhóm chữ Việt hợp lệ, chữ thường**; phải thêm **chữ
hoa**, **hai thứ tự**, và nêu rõ **chưa** phủ chuỗi trộn ngôn ngữ / Unicode ngoài tiếng Việt.

## B1. Hiện trạng đã ĐO — xác nhận rồi đi tiếp

| Sự thật | Chỗ |
|---|---|
| `ColorMode` có **4** giá trị, chưa có `memory` | `lib/models/color_mode.dart:5` |
| `WordColorStyle.underline` **đã có** | `lib/models/word_color_style.dart:21` |
| Gạch chân đã vẽ, có `decorationColor` | `read_mode/widgets/colored_text_widget.dart:601-607` |
| Cờ chống chồng gạch chân **đã có** | cùng file `:593` — `hasNestedUnderline` |
| Code đã tự tuyên bố không xếp chồng | cùng file `:672` |
| Màu theo chế độ đi qua **một** hàm | `lib/models/word_analysis.dart:203` — `getColor(ColorMode)` |
| **Điểm nối khi chạm một từ là `WordMiniPop`** | `read_mode/widgets/word_mini_pop.dart:96` |
| `read_word_stats_sheet.dart` là **thống kê HÀNG LOẠT** | cùng file, dòng 1–25 |
| `MemoryItem`/`WordEntry` chung khoá `word` | `memory_item.dart:7` · `word_entry.dart:123` |
| `MemoryProvider.controller` singleton | `memory_mode/memory_provider.dart:8-13` |

## B2. `ColorMode.memory` — giá trị thứ 5, **THAY THẾ** không cộng dồn

Bật `memory` ⇒ `wordType`/`cefrLevel`/`difficulty` **tự tắt**: chúng là thuộc tính của **từ**,
quãng nhớ là trạng thái của **người học**. Khác tầng ⇒ không cùng lúc.

`getColor` **không đổi chữ ký** (11 chỗ đang gọi):
```dart
Color getColor(ColorMode mode)      // giữ nguyên
Color recallColor(double v)          // MỚI — tách riêng, v = giá trị theo B0
```
Tách hàm riêng thay vì thêm tham số: 4 chế độ cũ **không thể** vô tình nhận tham số mới,
nên hồi quy là **không thể xảy ra về mặt kiểu** — mạnh hơn một test.

**i18n:** 8 locale qua `context.uiText` (rule vàng #5) → `tool/priority_native_pack.json`
+ `tool/legacy_ui_english_overrides.json` → sinh lại `generated_priority_native_pack.dart`
(`--check` OK). **Không** chạy `generate_arbs.py`.

## B3. Cầu `ReadRecallIndex` — phần dễ hỏng nhất

`lib/screens/read_mode/services/read_recall_index.dart` (mới). Widget là **thuần** ⇒ tra cứu
phải **đồng bộ**, không `await` trong `build`.

```dart
Map<String, double> valueByWord;   // khoá: word ĐÃ CHUẨN HOÁ; value: giá trị chốt ở B0
```

**Bốn luật, sai một cái là hỏng im lặng:**

1. **Chuẩn hoá khoá:** `trim()` → `toLowerCase()` → **khoá so khớp tiếng Việt**
   (`vietnameseMatchKey` — **KHÔNG** phải NFC, **KHÔNG** đặt tên `normalizeNfc`). Tiếng Việt dựng
   sẵn vs tổ hợp là **hai chuỗi khác nhau** trong Dart ⇒ không gộp khoá thì gạch chân **không hiện**
   đúng. Đây là kiểu hỏng tệ nhất: **không có lỗi để đọc**.

   > **⚠️ ĐÍNH CHÍNH v3b — chính mục này của tôi SAI HAI LẦN:**
   >
   > **(a) `String.normalize()` KHÔNG TỒN TẠI trong Dart core.** `pubspec.yaml` **không có**
   > package chuẩn hoá Unicode nào (`grep 'unorm|characters|unicode'` = rỗng). Viết
   > `s.normalize()` ⇒ **không biên dịch**. Tôi đã ghi một API không có thật.
   >
   > ### ⚠️⚠️ ĐÍNH CHÍNH LẦN BỐN — **cả hai khuyến nghị trước của tôi đều SAI**
   >
   > | Tôi từng khai | Thực tế đo được |
   > |---|---|
   > | "thiếu **4** tổ hợp (ặ·ậ·ệ·ộ)" | **SAI.** Đo bằng `tool/do_nfc_viet.py` (**76** đầu vào): **(1) 14 ca lệch NFC thật** (`ậ ặ ệ ộ ớ ờ ở ỡ ợ ứ ừ ử ữ ự`) · **(2) 16 cặp** cùng-ccc **không tương đương chuẩn tắc** — **KHÔNG** phải lỗi, **KHÔNG** phải 16 ký tự trong đó có `ậ ệ ộ ặ` |
   > | "gọi `composeNfc` **hai lượt** là đủ" | **SAI.** Lặp chỉ hiệu quả nếu **bảng có** phép gộp. Bảng không có khoá `ê`+`U+0323` thì lượt 2, 3 **không đổi gì**. HUB dựng ca `e`+mũ+`U+0323` → 3 lượt vẫn ra `ê` + dấu rời |
   > | gọi các cặp dạng "thanh trước, biến âm sau" là **"sửa NFC"** | **SAI — đính chính thứ NĂM.** `NFC('e\u0301\u0302')='é\u0302'`, **không** phải `ế`: sắc và mũ cùng ccc 230 ⇒ **không tương đương chuẩn tắc**. Gộp chúng là **chính sách so khớp tiếng Việt riêng** (16 cặp — đo bằng `tool/do_nfc_viet.py`), **không** phải NFC. Đừng đặt tên `normalizeNfc()` |
   >
   > **Chưa vào `lib/` · chưa có test Dart.** Khi vào phải test **cả hai thứ tự × cả chữ hoa/thường**. **76 ca** chỉ phủ **8 nhóm chữ Việt hợp lệ** — **không** chứng minh đúng cho mọi chữ/mọi ngôn ngữ.
   >
   > **Gốc thật — combining class (ccc):** móc `U+031B` = **216** · nặng `U+0323` = **220** ·
   > **mũ `U+0302`, trăng `U+0306`, huyền `U+0300`, sắc `U+0301`, ngã `U+0303`, hỏi `U+0309` đều = 230**.
   > Mũ và huyền **cùng ccc** ⇒ chuẩn hoá Unicode **giữ nguyên thứ tự gốc** ⇒ **cả hai thứ tự đều là
   > input hợp lệ**. Bảng cũ chỉ có dạng "biến âm trước". Với dạng "thanh trước":
   > · **nặng (220)** ⇒ Unicode tự sắp ccc tăng dần ⇒ **không hỏng**
   > · **cùng ccc 230** (mũ/trăng/móc với thanh) ⇒ Unicode **giữ nguyên** ⇒ `composeNfc`
   >   **KHỚP** NFC của chính đầu vào đó ⇒ **không phải lỗi**, là **chính sách**
   > · **móc (216) sau thanh (230)** ⇒ canonical reordering ⇒ **14 ca lệch NFC thật**
   > ⇒ **không có chỗ nào "hỏng hết"** — câu đó SAI, đã bỏ.
   >
   > **❌ CHỈ DẪN CŨ ĐÃ BỊ THAY THẾ — ĐỪNG LÀM THEO.** Bản cũ viết *"Cách sửa ĐÚNG: bổ sung 30 cặp"*
   > ⇒ hiểu thành **sửa `_nfcPairs` dùng chung**. Nay **A/B/C chưa chốt**, khuyến nghị **B (cục bộ)**
   > — xem §B phía trên và `BAN-GIAO-READ-RECALL-2026-12-11.md` mục 4.
   >
   > **✅ Số đo đúng** (`python3 tool/do_nfc_viet.py`): `_nfcPairs` **251 cặp**; quét **76 đầu vào**
   > (**6 nhóm biến âm** × (5 thanh × 2 thứ tự **+ 1** biến âm đơn) **+ 2 nhóm `i`/`y`** × 5 thanh
   > = 66 + 10 = **76**; **không** `đ×5` — `đ` không nhận thanh; **không** `8×5×2`=80,
   > **không** `9×5×2`=90) ⇒ **(1) 14 ca lệch NFC thật, CHỮ THƯỜNG**
   > (**14 ca nữa ở chữ HOA — cùng nguyên nhân ⇒ 28 ca cả hai kiểu chữ**)
   >
   > ⚠️ **28 ca là trong PHẠM VI MÔ PHỎNG, không phải test Dart.** Con số do bản mô phỏng
   > Python của `composeNfc` tính ra. Nếu mô phỏng sai thì số sai theo, và test Python
   > **không bắt được** vì nó kiểm chính bản mô phỏng. Chỉ tin được khi có **test Dart thật**
   > trên `composeNfc` thật + QA thiết bị. Chưa cấp việc sửa `lib/` thì chưa có test đó.
   > (`ậ ặ ệ ộ ớ ờ ở ỡ ợ ứ ừ ử ữ ự`) · **(2) 16 cặp** cùng-ccc **không tương đương chuẩn tắc**.
   >
   > | Thứ tự dấu đầu vào | Kết quả |
   > |---|---|
   > | **Nặng (ccc 220) trước mũ (230)** — `e`+`U+0323`+`U+0302` | **0 hỏng** ✅ (NFD tự sắp ccc tăng dần) |
   > | **Mũ (230) trước nặng (220)** — `e`+`U+0302`+`U+0323` | **hỏng** ❌ |
   > | **Sắc (230) trước mũ (230)** — `e`+`U+0301`+`U+0302` | **KHÔNG HỎNG** — `composeNfc` **KHỚP** `NFC` = `é`+mũ rời. Hai thứ tự **không tương đương chuẩn tắc** ⇒ gộp là **chính sách** |
   > | **Mũ (230) trước sắc (230)** — `e`+`U+0302`+`U+0301` | **0 hỏng** ✅ (NFC dựng sẵn `ế`) |
   >
   > ⚠️ **NFD xếp theo ccc TĂNG DẦN, không theo "thanh trước biến âm".** Tôi từng viết sai điều này
   > (HUB bắt ở `54fa9a5`): `NFD('ệ') = e + U+0323 + U+0302` — **nặng trước mũ**.
   >
   > **⚠️ ĐÍNH CHÍNH LẦN BA — lời khai trước của tôi SAI:** tôi từng viết *"thiếu 4 tổ hợp ⇒
   > `"đặc biệt"` NFC và NFD ra hai khoá khác nhau"*. **Sai.** Với dạng NFD do Unicode sinh ra,
   > bảng **đi qua đủ** (`e`+nặng→`ẹ`, rồi `ẹ`+mũ→`ệ`). Không hỏng.
   > Rủi ro **thật** hẹp hơn: chỉ khi chuỗi có **hai dấu liền nhau theo thứ tự không chuẩn**
   > (biến âm trước thanh) — hay gặp ở chuỗi **sao chép tay / gõ từ nguồn lạ / chuẩn hoá nửa vời**,
   > và ở chính **test** nếu test viết `'e\u0302\u0323'`.
   >
   > **❌ Khuyến nghị "4 cặp" và "hai lượt" ở dòng này — CẢ HAI SAI.** Đã bị bác bỏ bằng số ở khối
   > **ĐÍNH CHÍNH LẦN BỐN** phía trên: **(1) 14 ca lệch NFC thật**, và lặp lại **không** tạo ra phép gộp
   > mà bảng không có. **Việc phải làm:** sửa **14 ca canonical-reordering** (đo bằng
   > `tool/do_nfc_viet.py`). **Phương án A/B/C CHƯA được chọn** — khuyến nghị của tôi là
   > **B (cục bộ)**, chờ **owner** quyết. **16 cặp**
   > cùng-ccc là **chính sách**, chỉ làm nếu owner chốt. Chi tiết: mục 4 `BAN-GIAO-READ-RECALL-2026-12-11.md`.
   > Bảng còn có cặp rác (`b\u{0323}`, `h\u{0323}`…) — vô hại nhưng chứng tỏ **không tin bằng mắt**.
2. **LOẠI `totalReviews == 0` khỏi index.** `strength` trả `0.0` cho từ chưa ôn — nghĩa là
   **"chưa biết"** bị gộp với **"đã quên"** ⇒ từ mới thêm hiện **ĐỎ y như từ đã quên**, báo sai
   gây lo lắng. Từ chưa ôn: **không gạch chân**; chạm vào ghi *"Chưa ôn lần nào"*.
   *(Sửa ở phía **đọc**, không sửa công thức — `strength` vẫn đúng cho tab Nhớ.)*
3. **Trùng từ:** cùng `word` nhiều `MemoryItem` ⇒ lấy giá trị **CAO NHẤT** (nhớ tốt ở ít nhất
   một ngữ cảnh). Ghi quyết định này vào PR. *(Nếu owner chốt ① `recency`: lấy `recency` cao
   nhất, tức **vừa ôn gần nhất**.)*
4. **Nạp lại:** `initState` + khi quay về từ tab Nhớ. **Không** tính lại mỗi frame.

## B4. Vẽ — ba vùng, độ đậm tăng khi yếu đi

| Vùng | `v` (theo B0) | Màu | Độ dày |
|---|---|---|---|
| vững | ≥ 0,70 | `#4BA964` | 2,0 |
| đang phai | 0,40 – 0,70 | `#C38D17` | 2,5 |
| sắp quên | < 0,40 | `#EF5350` | 3,0 |

Trên nền tối `#090D16` (nền shell hiện tại). **Đậm lên khi yếu đi** — yếu thì phải dễ thấy
hơn, không phải mờ đi.

⚠️ **Bẫy tương phản:** đo **`decorationColor` vs background**, không phải chữ vs nền — gạch
chân là nét 2–3 px, ngưỡng đọc được khác chữ. Nền sáng ⇒ xanh `#4BA964` có thể tụt dưới 3:1.
**Đây là lý do owner chọn gạch chân chứ không đổi nền shell — đừng "cải tiến" thành đổi nền.**

## B5. Số % chỉ hiện KHI CHẠM — đúng chỗ `WordMiniPop`

- Mở rộng **`WordMiniPop`** (`word_mini_pop.dart:96`), **không** mở `read_word_stats_sheet`.
- Thêm một dòng: `Quãng nhớ: 63% — đang phai` + **3 thanh** chiều kỹ năng
  (`lib/models/skill_review_data.dart` — **đọc**, không gộp; golden rule #2).
  *(Chưa có cầu từ-vựng → 3 kỹ năng dùng chung; nếu chưa nối được thì **nói ra**, đừng vẽ số giả.)*
- Từ **chưa ôn** (`totalReviews == 0`): *"Chưa ôn lần nào"* + nút **"Ôn từ này ngay"**.
- Từ **không có** trong sổ nhớ: *"Chưa có trong sổ nhớ"* + nút **"Thêm vào Nhớ"**. **Không** vẽ gạch xám.

### ⚠️ ĐÍNH CHÍNH THỨ NĂM: nút **"Thêm vào Nhớ"** vô dụng với từ đã có trong Nhớ

HUB bắt đúng. Kiểm lại trong code:

- `MemoryController.addWord` (`controllers/memory_controller.dart:204-209`) **chặn trùng**:
  `_allItems.any((i) => i.word.trim().toLowerCase() == wordLower)` ⇒ `return false`.
- Từ **đã có** trong Nhớ mà `totalReviews == 0` là **ca thường gặp** (gieo mầm rồi chưa ôn
  lần nào — `plantOrEnrichWord` gọi `addWord` với `nextReviewAt = now`).
- Vậy bấm **"Thêm vào Nhớ"** ⇒ gọi `addWord` ⇒ `false` ⇒ **không có gì xảy ra**, im lặng.
  Người dùng bấm, không thấy gì, tưởng app treo.

**Sửa: hai nút khác nhau cho hai trạng thái khác nhau.**

| Trạng thái | Nhãn nút | Gọi gì |
|---|---|---|
| **Không có** trong Nhớ | *"Thêm vào Nhớ"* | `MemoryProvider.addWord(...)` — đúng |
| **Có**, `totalReviews == 0` | **"Ôn từ này ngay"** | **`startReview(mode: …)`** lọc đúng từ này |
| **Có**, `totalReviews > 0` | **"Ôn từ này ngay"** | như trên |

**Vướng kỹ thuật phải nói trước:** `startReview` **không** nhận `id`/`word` để lọc một từ
(đã `grep`, không có `startReviewSingle`). Ba lựa chọn:

1. **Thêm tham số `String? onlyWord`** vào `startReview` — gọn nhất, chạm 1 chỗ,
   **không** đổi hành vi các chỗ gọi cũ (tham số optional).
2. `startReview(mode: ReviewMode.cram)` rồi lọc queue sau — **dễ sai**, queue còn từ khác.
3. Chỉ **mở tab Nhớ** (`MemoryStage` filter) — rẻ nhất nhưng không phải "ôn ngay".

**Chọn 1.** Đây là **thay đổi API của `MemoryController`** ⇒ phải có test cho cả 4 mode cũ
(vẫn như trước) và test mới (`onlyWord` lọc còn đúng 1 từ).

## B6. Ba điều **KHÔNG** làm ở Thư B

1. **Không sửa công thức `0,4/0,3/0,3`.** Chỉ **đọc** nó. Muốn đổi trọng số ⇒ ADR riêng.
2. **Không đổi nền shell / `BackgroundDarkness`.** `3 tầng × 5 màu tab × màu phụ` đã có test
   tương phản riêng; thêm tầng thứ tư là đo lại toàn bộ cặp. Nền = **không gian của tab**;
   quãng nhớ = **trạng thái của từng từ**.
3. **Không gộp 3 chiều kỹ năng** thành một điểm trung bình. Hiện 3 thanh. Golden rule #2.

## B7. Cổng cho THƯ B

```bash
python3 tool/ma_viec_guard.py --check
python3 tool/kanban_index.py --check
python3 tool/refresh_readme_stats.py --check
python3 tool/gen_adr_index.py --check
python3 tool/test_nam_cham_guard.py
flutter analyze && flutter test        # số test KHÔNG được giảm
```

**Khai việc:** một dòng `READ-RECALL-001` vào `docs/project/AGENT-SYNC.md` sau khi push.
**Không tự đổi trạng thái thẻ KANBAN** (`CAM|docs/project/KANBAN.md` — cổng đổi khi land).

---

# PHẦN E — SANDBOX KHÔNG CHỨNG MINH ĐƯỢC (nói trước, đừng để owner tự phát hiện)

1. **Cảm giác đọc** ba mức gạch chân — chỉ mắt người trả lời.
2. **Tương phản nét 2–3 px ở nền sáng** — sandbox không có Flutter SDK.
3. **Hiệu năng** khi cuộn 200 từ có quãng nhớ (index nạp lại).
4. **Từ tiếng Việt có dấu** — NFC vs NFD, phải thử tài liệu thật.
5. **Số `%` trong tab Nhớ sẽ đổi** sau khi sửa `_exp` (mục A5) — phải tự tay so trước/sau.
6. **"Vững/đang phai/sắp quên" có đúng cảm giác người học không** — đây là chỗ B0 đề xuất ①
   mà chưa ai thử trên người thật. Sandbox không trả lời được.

---

# PHẦN F — THẨM ĐỊNH THƯ-11 / `VOCAB-EXP-001` (HUB cấp `1756b63`)

> Chạy trên **đúng cây HUB** (`git worktree add --detach /tmp/hubtree 1756b63`), không phải
> cây tài liệu — chạy sai cây cho kết quả sai (xem F1).

## F1. Kết quả: thư **ĐẠT**, các con số HUB khai **đúng cả**

| HUB khai | Kiểm lại | Kết quả |
|---|---|---|
| Kiểm thư + chỉ mục KANBAN: **đạt** | `hop_thu.py --kiem-thu` trên cây HUB | ✅ `OK: thư đúng dạng và mã còn nhận được` |
| Kiểm mã việc: **0 lỗi đỏ** | `ma_viec_guard.py --check` cây HUB | ✅ **0 ĐỎ**, 2 VÀNG (mã mồ côi cũ) |
| README stats **lệch**, không sửa theo luật cổng | `refresh_readme_stats.py --check` | ✅ **đúng là lệch** (`308`/`31` chưa vào README) |
| Thẻ `proposed`, chưa có người nhận | `KANBAN.md` @ `1756b63` | ✅ `📋 proposed — chờ nhận THU-11` |
| QA máy thật **chưa kiểm** | thư ghi rõ trong "Nghiệm thu" | ✅ trung thực |

**Sai của tôi, ghi lại:** lần đầu tôi chạy `hop_thu.py` từ `/tmp` sau khi `git show` ra file rời
⇒ công cụ **không thấy** `KANBAN.md` ⇒ báo **2 ĐỎ giả** ("sai dự án", "mã không có trong KANBAN").
Chạy đúng cây thì **OK**. Đây là bẫy của công cụ: `hop_thu.py` đọc `KANBAN.md` **tương đối với
cwd**. **Luôn `cd` vào cây rồi mới chạy, hoặc dùng `git worktree`.**

## F2. Bốn điểm HUB nên sửa trong thư — không cái nào chặn việc

1. **Ngày trên tiêu đề SAI:** thư đề `(2026-08-21)`; commit là **2026-12-11**. Ngày đó lấy nhầm
   từ `CHUYEN-GIAO-SKILL-2026-08-21.md`. Không ảnh hưởng nội dung, nhưng làm rối truy vết.
2. **"`strength` không tăng khi thời gian trôi" — HUB KHÔNG kiểm được điều này bằng mốc giờ
   nguyên.** `hoursSinceReview` dùng `.inHours` (**cắt cụt**), `seed` có half-life **1 giờ** ⇒ chỉ
   có **2 mức**: `0h → 1,000` · `1h → 0,500`. Không có giá trị nào ở giữa để chứng minh đơn điệu
   **trong** một giờ. Chuỗi bằng nhau ở mức giờ là **không đủ** để nói "không tăng" — nói cách
   khác: test ấy **luôn xanh kể cả khi hàm hỏng trong khoảng hở**. Ghi rõ "kiểm được ở mức giờ
   nguyên", đừng ghi "đã chứng minh đơn điệu".
   > *(Tôi từng kết luận ngược — rằng `.inHours` làm test **giòn**. **Sai.** Cắt cụt làm test
   > **ổn định**; cái mất là **độ phân giải**, không phải tính ổn định. Ghi lại để không lặp.)*
3. **Thư đòi "phân tích đồng hồ tương lai, giữ hành vi an toàn" nhưng không nói mong đợi là gì.**
   Hành vi hiện tại: `_exp(x > 0) → 1.0` (chặn sớm). Nếu thay bằng `math.exp` **mà quên clamp**:
   đồng hồ lùi 100 giờ ⇒ `math.exp(69,3) ≈ 1,3e30` ⇒ `recency` khổng lồ. `strength` có
   `.clamp(0,1)` ở tầng ngoài nên **không** nổ ra `Infinity` — nhưng chỉ vì có **hai** clamp.
   Thư nên nói rõ: **giữ clamp ở CẢ HAI tầng**, và ca test là `lastReviewedAt` ở tương lai ⇒
   `recency == 1.0`, `strength <= 1.0`.
4. **Ví dụ nghiệm thu `0,70029` chỉ đúng cho `bloom` + `accuracy = 1`.** Với `accuracy = 0`,
   `strength` **sàn = 0,40** (bloom) và **0,00** (seed) — thư đòi kiểm `accuracy 0 và 1` cho
   **mọi stage** mà không đưa giá trị mốc nào cho `acc = 0`. Thợ sẽ phải tự suy. Nên chốt bảng.

## F3. Điều quan trọng nhất: **mã việc đã đổi, và prompt của tôi đang trỏ mã chết**

Thư cấp **`VOCAB-EXP-001`**, không phải `VOCAB-EXP-001` mà prompt v3 của tôi ghi.
Trên cây HUB: `RECALL-EXP` = **0 lần**; `VOCAB-EXP-001` = 2 lần (KANBAN + MAILBOX).
⇒ **Prompt v3 mục "Ghi chú cho HUB" #4 của tôi là SAI** — nó bảo "mã phải là
`VOCAB-EXP-001` để khớp cổng". Sai: HUB đã chốt `VOCAB-EXP-001`, và mã đó **hợp lệ**
(`VOCAB` ∈ `VALID_AREAS`). **Mã thật để dùng là `VOCAB-EXP-001`.**
Đính chính dòng đó ngay trong prompt — đã sửa ở mục "Ghi chú" bên dưới.

## F4. Một khác biệt về phạm vi — nêu để owner biết, không phải lỗi

Thư 11 dặn: *"Không sửa ... dòng AGENT-SYNC có sẵn; **chỉ thêm dòng của mình** theo luật"*.
Trên cây HUB `AGENT-SYNC.md` **chưa có dòng `VOCAB-EXP-001`** — đúng, vì chưa có người nhận.
Không có gì để sửa. Nhưng nếu sau này thợ của **phần vẽ** (`READ-RECALL-001`) cũng thêm dòng,
hai dòng sẽ nằm cạnh nhau — **đúng thiết kế** (một việc một mã), không phải trùng.

---

# PHẦN G — NGHIỆM THU CỦA HUB TRÊN `9679896`: **CHƯA ĐẠT ĐỂ HỢP** · đã sửa ở `b6ba518`

> HUB so nhánh tài liệu với HUB `84f3d4d`, bắt **4 lỗi**. Kiểm lại từng cái: **CẢ 4 ĐÚNG.**
> Đã sửa cả 4 và **push**; dưới đây là bằng chứng đo lại trên bản đã push.

## G1. ① Nhận trùng việc đã land — **nặng nhất, HUB đúng**

`tool/hop_thu.py` không biết trạng thái **`⏳`** (thêm từ R17 "tách doing → doing + waiting").
Hệ quả đo được: ô trạng thái của nhóm này ghi `⏳ **đã land 251e** … · trước: 📋 proposed`.
Cổng không hiểu `⏳` ⇒ rơi xuống `📋` **trong phần lịch sử** ⇒ coi là *"còn nhận được"*.

| Mã | Thực tế | `hop_thu` đọc **trước** | Sau khi sửa |
|---|---|---|---|
| `READ-RESUME-002` | đã land `79d6ab64`, chờ máy thật | `proposed` ← **SAI** | `waiting` |
| `READ-FOCUS-003` | đã land `79d6ab64`, chờ máy thật | `proposed` ← **SAI** | `waiting` |
| `--nhan READ-RESUME-002` | phải **từ chối** | **exit 0** ← **SAI** | **exit 1** ✅ |

**Sửa hai chỗ:** (a) tách `_state_of_cell()` — hiểu `⏳ → waiting`, kiểm **trước** `📋`;
(b) `kiem_thu` thêm `waiting` vào nhóm **ĐỎ**.

**Lỗ hổng gốc tìm thêm được khi sửa:** `_card_rows` quét **mọi ô** của hàng, nên một từ khoá
nằm ở **cột Việc** (vd *"có lịch sử proposed"*) **đè lên cột Trạng thái**. Đây mới là lý do
sâu nhất khiến cổng đọc sai — sửa bằng cách **ưu tiên ô trạng thái thật (`cells[2]`)** trước
khi quét rộng. Nếu chỉ thêm `"waiting"` vào danh sách ĐỎ thì **vẫn sai** với card có ghi chú
như thế, và sẽ còn sai với bất kỳ cột nào sau này chứa từ khoá trạng thái.
Test: **20 → 26 ca** (thêm 2 ca `⏳`, thêm card `⏳` vào KANBAN giả).

## G2. ② CI đỏ — **lỗi của tôi, đã sửa**

Nguyên nhân **chính xác**: R19 sửa `tool/nam_cham_guard.py` (thêm `tool/qa_phan_loai.py`
vào `MIEN`) nhưng **không chép** sang `tool/agent-kit/nam_cham_guard.py`. Bước CI
*"Bản sao agent-kit khớp bản thật"* `diff` đúng 15 tệp ⇒ đỏ ở tệp đó.
**Đã chép; 15/15 + `SKILL.md` khớp.** Sáu bộ tự kiểm mà CI chạy đều **exit 0**
(`test_ma_viec_guard` · `test_hop_thu` · `test_ban_giao_guard` · `test_hang_doi` ·
`test_nam_cham_guard` · `test_readme_stats_fix`).

> **Ghi nhận thêm:** `tool/agent-kit/hop_thu.py` có **lỗi đường dẫn có sẵn từ trước**
> (`REPO = parent.parent` trỏ vào `tool/`, nên không thấy `docs/`). CI **không** chạy test
> bản agent-kit nên lỗi này không lộ. **Không sửa ở đây** — nằm ngoài phạm vi nhánh này và
> sửa nó là đổi hợp đồng bản sao. Ghi lại để HUB quyết.

## G3. ③ Báo cáo phân loại kết luận quá mức — **HUB đúng**

`docs/strategy/PHAN-LOAI-CARD.md` gọi 48 card là **"CHẮC DONE"** và viết *"đóng bằng cách
liếc, không cần máy thật"*. Nhưng `tool/qa_phan_loai.py` **chỉ đếm sự xuất hiện của mã việc**
trong `lib/` và `test/`. Nó **không** biết test đã chạy chưa, đã qua chưa, code có đúng thẻ
không, và **không thay được** QA cảm nhận (âm thanh · độ trễ · haptic · bố cục).
**Đã sửa:** nhãn `A · CHẮC DONE` → **`A · CÓ DẤU VẾT`** (giữ chữ cũ gạch ngang để truy vết);
thêm khối **"GIỚI HẠN CỦA CHỨNG CỨ"**; luật đóng đổi thành **đóng phần logic, phần cảm nhận
đẩy sang nhóm B**.

## G4. ④ Xung đột với HUB — merge khô xác nhận **đúng 4 tệp**

| Tệp | Bản chất xung đột | Cách xử lý |
|---|---|---|
| `README.md` · `README.vi.md` | **Không xung đột ngữ nghĩa** — cả hai bên đều để **cổng** ghi số liệu | Ghi bằng `readme_stats_fix.py --ap-dung` (luật nam châm). **Không sửa tay.** |
| `docs/project/KANBAN.md` | HUB thêm 2 thẻ (`VOCAB-EXP-001` `1756b63`, `READ-BG-001` `90fd82f`); tôi có 16 thẻ riêng | **Chép nguyên 2 thẻ HUB** vào bảng (→ **324 card**), giữ phần của tôi |
| `docs/Bangiao/PROMPT-READ-RECALL-2026-12-11.md` | **add/add**: HUB giữ **v1** (`f646210`, 211 dòng); tôi có **v3b** | **KHÔNG tự trộn.** Xem G5. |

## G5. Prompt: bản HUB đang giữ là **v1**, và nó thiếu 6 đính chính

`f646210` chép đúng bản **v1** (tiêu đề `# PROMPT — …`). v1 **chưa có**: sửa `_exp` · điểm nối
`WordMiniPop` · mã việc thống nhất · ngưỡng theo trần · loại `totalReviews == 0` · và toàn bộ
v2/v3b. Nếu merge thô và lấy bản HUB, **6 đính chính biến mất**.
**Đề nghị HUB:** nhận **v3b** làm bản chính (hoặc nếu muốn giữ v1 làm hồ sơ thì đặt v3b thành
tệp mới, đừng để hai bản cùng tên khác nội dung). **Việc này HUB quyết — tôi không tự ghi đè
lên cây HUB.**

## G6. Cổng nam châm: **16 Đỏ** — chia đúng 2 nguồn, và 5 cái là của tôi hôm nay

`python3 tool/nam_cham_guard.py --ci --base c94fdfe` trên nhánh này: **16 lỗi Đỏ**.

| Nguồn | Tệp | Xử lý |
|---|---|---|
| **A · do 2 commit hôm nay** (sửa để HUB nghiệm thu lại) | `tool/hop_thu.py` · `tool/test_hop_thu.py` · `tool/agent-kit/hop_thu.py` · `tool/agent-kit/test_hop_thu.py` · `tool/agent-kit/nam_cham_guard.py` | **Cần nhãn `nam-cham:owner-duyet`.** Đây là **cổng** — mà HUB vừa bắt chính cổng đó hỏng. Sửa cổng là việc **đúng**, nhưng luật nam châm nói agent con **không tự sửa cổng**. ⇒ **Owner quyết**: hoặc gắn nhãn cho lô này, hoặc HUB tự áp bản sửa khi land. |
| **B · có từ trước** (round 15–19), **không phải hôm nay** | `README.md` · `README.vi.md` · `AGENTS.md` · `GOVERNANCE.md` · `KANBAN.md` · `nam_cham_guard.py` · `kanban_index.py` · `gen_adr_index.py` · `refresh_readme_stats.py` · `preview_server.py` · `docs_stats_guard.yml` | **Không phải việc của thư này.** Nhưng phải khai ra: nhánh tài liệu này **đã chạm 11 tệp nam châm từ trước**, nên **PR sẽ Đỏ** cho tới khi owner gắn nhãn. Đây là lý do **không nên** coi "mở PR" là bước tự động. |

> **Điều đáng nói thẳng:** luật nam châm cấm agent con sửa **cổng** — đúng, vì "sửa được là vô
> hiệu hoá cổng". Nhưng khi chính cổng **có lỗi làm nhận trùng việc**, agent sửa cổng **để vá lỗi
> HUB đã bắt** cũng vào đúng ô Đỏ đó. Hai mục tiêu đụng nhau, và **luật hiện tại xử hoà bằng cách
> chặn** — nghĩa là bản vá cổng **không tự land được**. Cần owner hoặc HUB quyết, không thể
> tự khai thông.

## G7. Nghiệm thu vòng 2 (`d80d3bb` → `HEAD`): HUB bắt đúng thêm **2 điểm**, đã sửa

### G7a. "Còn một lỗ hổng cùng gốc" — **đúng, và tôi hiểu sai gốc lần 1**

Bản ở `d80d3bb` tôi tưởng đã sửa gốc bằng cách *"ưu tiên ô trạng thái thật trước"* — nhưng vẫn để
**fallback quét các cột khác**. HUB dựng đúng ca phá:

| Ca | Kết quả ở `d80d3bb` | Kết quả bây giờ |
|---|---|---|
| `🟡 chờ duyệt` + cột Việc ghi *"có lịch sử proposed"* | `proposed` ← **cho nhận** | `unknown` → **1 ĐỎ, CHẶN** ✅ |
| Bảng 3 cột, cột Việc có "proposed", cột Trạng thái `🔨 doing` | `doing` | `doing` ✅ (vẫn đúng) |
| Ô trạng thái rỗng | `proposed` nếu mô tả có chữ đó | `unknown` → **CHẶN** ✅ |

**Sửa đúng gốc:** không fallback. Cột trạng thái là **`cells[2]`** (bảng `| ID | Việc | Trạng thái |`).
Không đọc được ⇒ `unknown`. Và **`unknown` đổi từ VÀNG thành ĐỎ** — *không đoán thì không cho
nhận*. Trước đây VÀNG nghĩa là thư vẫn qua: đúng kiểu **"cổng mù"** (báo có vấn đề nhưng không chặn).

**Đo trên KANBAN thật:** trước `unknown` = **1** card (`LANG-630-01`, trạng thái `🔄 reopened`
— cổng không biết). Đã thêm hiểu `🔄 → reopened` (Đỏ, vì đã từng xong, chưa chắc còn nhận).
Sau: `unknown` = **0**. Chênh lệch chỉ 5 card `doing`/`unknown` → `reopened`, **không mất card nào**:

| | waiting | proposed | done | blocked | doing | reopened | unknown |
|---|---|---|---|---|---|---|---|
| trước | 87 | 34 | 70 | 3 | 7 | 0 | 1 |
| sau | 87 | 34 | 70 | 3 | 3 | 5 | 0 |

Test: **26 → 28 ca** (thêm ca "trạng thái lạ + mô tả proposed" và ca `🔄`).

### G7b. `qa_phan_loai.py` vẫn in "CHẮC DONE" — **đúng, tôi sửa nửa vời**

Lần trước tôi sửa **tài liệu** (`PHAN-LOAI-CARD.md`) mà **quên script**. Đã sửa cả hai chỗ trong
`tool/qa_phan_loai.py`: docstring bảng nhóm + dict `ten` in ra. Nhãn mới: **`A · CÓ DẤU VẾT`** ·
`C · KHÔNG CÓ DẤU VẾT`. Thêm khối **"Giới hạn của chính script này"** ngay trong docstring, và
câu kết ở cuối output cũng đổi: *"rồi đóng phần logic; thẻ còn hạng mục CẢM NHẬN thì giữ lại"*.
**Số không đổi** (48/45/11) — chỉ đổi mức khẳng định.

### G7c. Nam châm: **8 Đỏ thuộc 2 commit hôm nay** — cần owner quyết

`--base 9679896` (chỉ tính 2 commit hôm nay): **8 Đỏ** = `tool/hop_thu.py` · `tool/test_hop_thu.py`
· `tool/agent-kit/{hop_thu,test_hop_thu,nam_cham_guard}.py` · `README.md` · `README.vi.md` ·
`docs/project/KANBAN.md`. Trong đó **5 tệp `tool/*.py` là cổng** — luật `CAM|tool/*.py` cấm agent
con sửa, *"sửa được là vô hiệu hoá cổng"*. **Tôi không tự gắn nhãn.** Cần owner gắn
`nam-cham:owner-duyet`, hoặc HUB áp bản sửa khi land.

### G7d. `qa_phan_loai.py` cũng thuộc `CAM|tool/*.py`

Không chỉ `hop_thu.py`: **mọi** `tool/*.py` là nam châm, nên lượt sửa nhãn ở G7b **cũng** vào ô
Đỏ. Đây là hệ quả chứ không phải lựa chọn — script nằm trong `MIEN` của nam châm (miễn **kiểm
tra**), nhưng `MIEN` **không** miễn **sửa**. Hai thứ khác nhau; dễ nhầm.

### G7e. `agent-kit/hop_thu.py` vẫn hỏng 2/28 ca khi chạy **tại chỗ** — có sẵn từ trước

`REPO = Path(__file__).parent.parent` ⇒ ở `tool/agent-kit/` nó thành `tool/`, nên
`docs/project/KANBAN.md` **không tồn tại** ⇒ 2 ca (`--xem`, `đọc KANBAN thật`) hỏng.
**CI không phát hiện** vì CI **chỉ `diff`** bản sao, không chạy test nó.
Bản sao chỉ đúng khi được copy sang `<dự án khác>/tool/` — đúng hợp đồng dùng chung.
**Tôi không sửa** (ngoài phạm vi, và sửa là đổi hợp đồng bản sao). HUB quyết.

---

# Ghi chú cho HUB (không chép vào prompt)

1. **Thư A giao được ngay.** Nó không phụ thuộc thiết kế nào. Là bug đúng nghĩa: 4 chỗ đang
   hiển thị số sai, và sai **ngược chiều** (quên lâu ⇒ báo nhớ tốt).
2. **Thư B chưa giao được** — không phải vì thiếu công sức, mà vì **còn một quyết định thiết kế
   chưa có người chốt** (B0: `recency` hay `0,5/0,5`). Giao B lúc này = để thợ tự chọn hộ owner.
3. **Điểm tôi thấy HUB nên biết:** cả HUB và tôi, ở v2, đều tưởng "chuẩn hoá theo trần" là đủ.
   Đo lại thì **không**: `stage` không tụt theo thời gian ⇒ `0,4×stage + 0,3×accuracy` là
   **hằng số** ⇒ thang chỉ cử động 0,3 và **không stage nào đi qua đủ ba vùng**. Đây là lỗi
   **đơn vị đo**, không phải lỗi ngưỡng.
4. ~~**Card KANBAN riêng cho lỗi phép mũ:** ... mã thi hành **phải** là `VOCAB-EXP-001`~~
   **❌ SAI — đã bị thực tế bác.** HUB **đã** cấp: **`VOCAB-EXP-001`** (THƯ-11, commit `1756b63`,
   `📋 proposed`). Mã đó **hợp lệ** (`VOCAB` ∈ `VALID_AREAS`). **Mã đúng để dùng là
   `VOCAB-EXP-001`** — bỏ hẳn `VOCAB-EXP-001` khỏi mọi tài liệu. Thẩm định đầy đủ: **Phần F**.
5. `docs/strategy/PHAN-LOAI-CARD.md` — 48/104 card ⏳ **đã có code + test canh** (sổ sách chậm,
   không phải việc còn nợ). Đọc trước khi nhận thêm việc.
6. Bản mẫu bấm thử: `docs/visual/prototype/tabs/index.html` — gạch chân đã dựng bằng HTML/CSS.
   Preview `python3 tool/preview_server.py 8090`.
---

## Phụ lục: quan hệ với bản `f646210` trên HUB

HUB đang giữ một bản **v1** (211 dòng) tại `docs/Bangiao/PROMPT-READ-RECALL-2026-12-11.md`,
từ commit `f646210` (*"HUB: tiếp nhận prompt READ-RECALL-001"*). Bản đó là **bản gốc gửi đi**
— đúng nội dung nhưng **thiếu 8 vòng đính chính** sau đó:

| Bản v1 không có | Vì sao quan trọng |
|---|---|
| Sửa `_exp` (Taylor sai **80,3×** ở 7 half-life) | Vẽ trước khi sửa = vẽ tín hiệu **ngược chiều** |
| Điểm nối `WordMiniPop` | v1 ghi `read_word_stats_sheet` — **sai file**, làm lại từ đầu |
| Ngưỡng theo trần / chốt `recency` | Ngưỡng tuyệt đối 0,70 ⇒ 2/6 bậc không bao giờ xanh |
| Loại `totalReviews == 0` | Từ mới hiện **ĐỎ** y như từ đã quên |
| Nút "Ôn từ này ngay" (thay "Thêm vào Nhớ") | `addWord` chặn trùng ⇒ nút **không làm gì** |
| Phát hiện **14 ca lệch NFC thật** (canonical reordering) | Gạch chân **không hiện** trên 14 tổ hợp tiếng Việt — đo bằng `tool/do_nfc_viet.py` |
| Phần F, G (nhật ký 3 vòng nghiệm thu) | Mất toàn bộ truy vết quyết định |

**Đề nghị:** lấy **bản này** (v4) làm bản chính. Nếu HUB muốn giữ v1 làm hồ sơ lịch sử thì đặt nó
thành tệp **khác tên** (`...-v1-archive.md`), **đừng** để hai bản cùng tên khác nội dung —
lần sau ai đọc sẽ không biết bản nào đúng.

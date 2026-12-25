# PROMPT — Quãng nhớ sống trong tab Đọc (gửi HUB 251e)

> **HUB: tài liệu lịch sử, chưa cấp việc READ-RECALL-001; không dùng nguyên văn để code.** Phải đọc `DINH-CHINH-READ-RECALL-001.md` và THƯ-11 trước. Các tuyên bố số liệu/cấu trúc bên dưới có thể sai hoặc đã cũ; test Python 28 ca chỉ mô phỏng, không phải test Dart; A/B/C NFC chưa chọn.

> **Từ:** nhánh `arena/15fe4d7b-in4up` (nhánh tài liệu/mockup — **không đụng `lib/`**)
> **Đến:** HUB `arena/01a0251e-in4up`
> **Ngày:** 2026-12-11 · **Nguồn:** `NOBEL-READ-001` trong `docs/project/KANBAN.md` mục 12388
> **Trạng thái trước khi gửi:** `📋 proposed` — **0 dòng code**, `0 test`.
>
> File này **chép nguyên vào** `docs/Bangiao/PROMPT-READ-RECALL-2026-12-11.md` của HUB
> rồi `git push`. Không sửa nội dung khi chép — `tool/ma_viec_guard.py` đọc đúng
> ba thứ: tiêu đề `# <MÃ> —`, dòng `**Mã việc:**`, và câu `EM NHẬN`.

---

# READ-RECALL-001 — Quãng nhớ vẽ trên chữ tab Đọc, bằng gạch chân ba vùng

**Mã việc:** `READ-RECALL-001`

## Bước 0 — KHAI BÁO DANH TÍNH (bắt buộc, `ma_viec_guard` đỏ nếu thiếu)

Câu ĐẦU TIÊN trong báo cáo gửi owner:

> **EM NHẬN `READ-RECALL-001` — nhánh `{TEN_NHANH}`**

## Bước 0b — khớp lệnh (chạy trước khi viết dòng code nào)

```bash
grep 'READ-RECALL-001' docs/project/AGENT-SYNC.md
git log --oneline --all --grep='READ-RECALL-001' | head -5
grep -c 'READ-RECALL-001' docs/project/KANBAN.md
```

Nếu `AGENT-SYNC` **đã có** mã này ở trạng thái `⏳ đang làm` hoặc `✅ đã push` ⇒
**DỪNG**, báo owner: việc đã có người nhận. Không nhận trùng.

## 1. Hiện trạng đã ĐO — đừng đo lại, hãy xác nhận rồi đi tiếp

Đo trên `c94fdfe` + nhánh tài liệu `15fe4d7b`. Mọi số dưới đây đều tái lập được.

| Sự thật | Chỗ chính xác |
|---|---|
| **Thuật toán quên ĐÃ CÓ** — không cần viết mới | `lib/screens/memory_mode/models/memory_item.dart:97` — getter `strength` |
| Công thức | `stage.progressRatio×0.4 + accuracy×0.3 + recency×0.3`, clamp 0..1 |
| `recency` | `exp(−0.693 × giờ_từ_lần_ôn / half_life)`; `half_life = stage.reviewIntervalHours` |
| `accuracy` | `correctCount / totalReviews`; `=0` nếu chưa ôn lần nào |
| Có `_exp` tự viết (không import `dart:math`) | cùng file, ngay dưới `strength` |
| **Tab Đọc KHÔNG đọc `strength`** | `grep -rn 'strength' lib/screens/read_mode/` → **0 kết quả** |
| **Không có test nào canh** | `grep -rln 'strength' test/` → **0 file** |
| `ColorMode` có **4** giá trị, không có `memory` | `lib/models/color_mode.dart:5` — `{none, wordType, cefrLevel, difficulty}` |
| `WordColorStyle.underline` **đã có** | `lib/models/word_color_style.dart:21` |
| Gạch chân đã được vẽ | `lib/screens/read_mode/widgets/colored_text_widget.dart:601-607` — `decoration` + `decorationColor` |
| Cờ chống chồng gạch chân **đã có** | cùng file `:593` — `hasNestedUnderline = grammarResolved?.underline != null` |
| **Code đã tự tuyên bố không xếp chồng** | cùng file `:672` — `// A single secondary signal, never recall + difficulty stacks.` |
| Màu theo chế độ đi qua hàm này **cho MỌI chế độ** | `lib/models/word_analysis.dart:203` — `Color getColor(ColorMode mode)` |
| `MemoryItem` và `WordEntry` **có cùng trường `word`** — đây là khoá nối duy nhất đáng tin | `memory_item.dart:7` · `word_entry.dart:123` |
| `MemoryProvider.controller` là **singleton tĩnh** | `lib/screens/memory_mode/memory_provider.dart:8-13` |
| Bảng nhỏ khi chạm từ **đã có** (để hiện %) | `lib/screens/read_mode/sheets/read_word_stats_sheet.dart` |

**Kết luận từ bảng trên:** đây là việc **vẽ thứ đã có**, không phải việc xây thuật toán.
Ước lượng đúng: **nhỏ**. Nếu thấy mình đang viết công thức mới ⇒ đã làm sai đề.

## 2. Việc phải làm — 5 bước, đúng thứ tự

### Bước 1 — `ColorMode.memory` (thêm giá trị thứ 5)

`lib/models/color_mode.dart`: thêm `memory` vào enum + `label` + `icon` (`Icons.radar` hoặc
`Icons.timeline`) + i18n. **Đây là giá trị THAY THẾ, không cộng dồn** — bật `memory` thì
`wordType`/`cefrLevel`/`difficulty` **tự tắt**, vì chúng là thuộc tính của *từ*, còn
quãng nhớ là trạng thái của *người học*. Khác tầng ⇒ không cùng lúc.

- Bộ chọn chế độ đã có nút xoay vòng (`ColorMode.next`) ⇒ thêm giá trị là tự có nút.
- **i18n bắt buộc:** 8 locale qua `context.uiText` (rule vàng #5). Thêm vào
  `tool/priority_native_pack.json` + `tool/legacy_ui_english_overrides.json`, rồi sinh lại
  `generated_priority_native_pack.dart` (`--check` phải OK). **Không** chạy `generate_arbs.py`.

### Bước 2 — `color_mode.dart` trả màu, nhưng **màu do strength lái**, không do hằng số

Cách gọn nhất, **không phá chữ ký cũ**:

```
Color getColor(ColorMode mode)                    // giữ nguyên — 11 chỗ đang gọi
Color getColor(ColorMode mode, {double? strength}) // thêm tham số có tên, mặc định null
```

- Khi `mode == ColorMode.memory`: `strength` **bắt buộc**; `null` ⇒ trả màu `none` và
  **ghi log debug** — đừng ném exception (một từ chưa có trong `MemoryItem` là
  chuyện **bình thường**, không phải lỗi).
- Khi `mode != memory`: `strength` bị **bỏ qua hoàn toàn** ⇒ 4 chế độ cũ hành xử y hệt.
  Đây là điều kiện để **không hồi quy** — test cũ phải xanh mà không sửa một dòng.

### Bước 3 — cầu `ReadRecallIndex` (phần **rủi ro nhất**, làm đúng như dưới)

`colored_text_widget.dart` là widget **thuần**: không được để nó `await` SharedPreferences
trong `build`. Mọi phép tra phải **đồng bộ**.

`lib/screens/read_mode/services/read_recall_index.dart` (mới):

- `Map<String, double> strengthByWord` — khoá là `word` **đã chuẩn hoá**.
- **Chuẩn hoá khoá — bắt buộc, nếu không sẽ trượt hàng loạt:**
  `trim()` → `toLowerCase()` → `normalize()` Unicode. Không dùng NFC/NFD lẫn lộn:
  tiếng Việt dựng sẵn (NFC) vs tổ hợp (NFD) là **hai chuỗi khác nhau** trong Dart.
- Nguồn: `MemoryProvider.controller` (singleton đã có) → `items` → `item.strength` + `item.word`.
- **Trùng từ:** cùng `word` xuất hiện nhiều `MemoryItem` ⇒ **lấy `strength` CAO NHẤT**
  (người học đã nhớ tốt ở ít nhất một ngữ cảnh). Ghi rõ quyết định này trong PR.
- **Nạp lại:** nghe stream hoặc gọi lại ở `initState` màn Đọc + khi quay về từ tab Nhớ.
  Không tính lại mỗi frame (100 từ × phép `exp` mỗi frame = tụt khung).

### Bước 4 — truyền `strength` xuống chỗ vẽ

`colored_text_widget.dart:584-607`. Hiện `decorationColor` chỉ có 2 nhánh
(`hasNestedUnderline` → màu ngữ pháp; `underlined` → `baseForeground`). Thêm nhánh thứ ba
**trước hai nhánh kia**:

```
colorMode == ColorMode.memory && strength != null
    ⇒ decoration = underline LUÔN BẬT
    ⇒ decorationColor = _recallColor(strength)
    ⇒ hasNestedUnderline bị BỎ QUA (quãng nhớ thắng lượt — đúng luật đã chốt)
```

**Ba vùng — độ đậm tăng khi yếu đi** (owner đã chốt `2026-12-11`):

| Vùng | `strength` | Màu | Nhãn |
|---|---|---|---|
| vững | `≥ 0.70` | xanh `#4BA964` (**mảnh**, `w≈2`) | đã nhớ |
| đang phai | `0.40 – 0.70` | vàng `#C38D17` (`w≈2.5`) | đang phai |
| sắp quên | `< 0.40` | đỏ `#EF5350` (**đậm hơn**, `w≈3`) | sắp quên |

⚠️ **Bẫy tương phản:** ba màu trên đúng trên **nền tối** (`bgBase #090D16`). Phải thử **cả
nền sáng** — nếu `BackgroundDarkness` cho nền sáng, xanh `#4BA964` có thể tụt dưới 3:1.
Đo **`decorationColor` vs `background`**, không phải chữ vs nền: gạch chân là nét 2–3 px,
ngưỡng đọc được của nó **khác** ngưỡng của chữ. Đây là lý do owner chọn gạch chân chứ
không đổi nền shell — đừng "cải tiến" thành đổi nền.

### Bước 5 — số % chỉ hiện KHI CHẠM

Không hiện % trên từng từ. **100 con số cùng lúc là nhiễu, phá chánh định** — và biến
việc đọc thành việc đọc số.

- Chạm từ → sheet nhỏ đã có (`read_word_stats_sheet.dart`) → thêm dòng
  `Quãng nhớ: 63% — đang phai` + 3 thanh chiều kỹ năng (hiểu/nghe/đọc) từ
  `lib/models/skill_review_data.dart` (**đọc**, không gộp — golden rule #2).
- Từ **không có** trong `MemoryItem` ⇒ gạch chân **không vẽ**, và sheet ghi
  *"Chưa có trong sổ nhớ"* + nút **"Thêm vào Nhớ"**. Đừng vẽ gạch xám cho từ lạ —
  xám là tín hiệu thứ tư, sẽ thành nhiễu.

## 3. Ba điều **KHÔNG** được làm

1. **Không sửa công thức `strength`.** Nó đã đúng và đã có người dùng. Muốn đổi ⇒ ADR riêng.
2. **Không đổi nền shell / `BackgroundDarkness`.** `3 tầng × 5 màu tab × màu phụ` đã có
   test tương phản riêng; thêm tầng thứ tư là phải đo lại toàn bộ cặp (nền × tín hiệu) —
   đúng kiểu "tham" làm η tụt. Nền là **không gian của tab**; quãng nhớ là **trạng thái của từng từ**.
3. **Không gộp 3 chiều kỹ năng** (hiểu/nghe/đọc) thành một điểm. Hiện 3 thanh, đừng lấy trung bình.
   Golden rule #2 vẫn nguyên: gộp *điều hướng* ≠ gộp *điểm*.

## 4. Test phải thêm — tối thiểu 6, không có test thì không tính là xong

| # | Test | Canh cái gì |
|---|---|---|
| 1 | `getColor(difficulty)` **không truyền** `strength` = `getColor(difficulty, strength: 0.1)` | 4 chế độ cũ **không hồi quy** |
| 2 | `strength` 0.70 / 0.40 — **biên chính xác** | off-by-one ở ngưỡng, chỗ dễ sai nhất |
| 3 | `strength = 0` và `= 1` | clamp, không crash, không chia 0 |
| 4 | từ **vắng** trong index ⇒ `mode.memory` **không** vẽ gạch, không ném lỗi | đường "từ lạ" |
| 5 | hai `MemoryItem` cùng `word` ⇒ lấy **max** | quyết định đã chốt ở Bước 3 |
| 6 | `ColorMode.memory` + ngữ pháp cùng bật ⇒ **gạch chân quãng nhớ thắng** | luật thứ tự lượt |

Test canh **công thức** riêng: `strength` với `lastReviewedAt` = bây giờ, = 1 half-life,
= 100 giờ ⇒ so với giá trị tính tay. Đây là test **đang thiếu hoàn toàn** (0 file trong `test/`).

## 5. Cổng phải xanh trước khi báo xong

```bash
python3 tool/ma_viec_guard.py --check          # mã việc + EM NHẬN
python3 tool/kanban_index.py --check           # 322 card
python3 tool/refresh_readme_stats.py --check   # số liệu README
python3 tool/gen_adr_index.py --check          # 126 ADR / 101 số
python3 tool/test_nam_cham_guard.py            # 13 ca
```

Cộng thêm: `flutter analyze` sạch · `flutter test` **không giảm** số test hiện có (575 file).

## 6. KANBAN — cách khai khi xong

`NOBEL-READ-001` đang `📋 proposed`. **Agent con không đổi trạng thái card** —
`tool/nam_cham.txt` ghi `CAM|docs/project/KANBAN.md`. Khai theo luật:

1. Thêm **một dòng mới** vào `docs/project/AGENT-SYNC.md` (chỉ THÊM, không sửa dòng người khác).
2. Ghi **SHA ngắn** + **số CI run** vào dòng đó — chỉ sau khi **đã push**.
3. Cổng đổi card KANBAN khi land.

## 7. Nghiệm thu — sandbox **không chứng minh được** mấy điều này

Nói thẳng ngay trong báo cáo, đừng để owner tự phát hiện:

1. **Cảm giác đọc.** Ba mức gạch chân trên nền tối có làm chữ rối không — chỉ mắt người trả lời được.
2. **Tương phản 2–3 px ở nền sáng** (Bước 4). Sandbox không có Flutter SDK ⇒ không đo được.
3. **Hiệu năng trên máy thật** khi cuộn 200 từ có quãng nhớ (bước 3 nạp lại index).
4. **Từ tiếng Việt có dấu** — NFC vs NFD. Phải thử với tài liệu thật có dấu, không phải
   chuỗi ASCII. Đây là chỗ dễ "đã làm đúng mà vẫn không hiện".

## 8. Vì sao việc này đáng làm trước 104 card còn lại

Công thức **đã có**, chỗ vẽ **đã có** (`WordColorStyle.underline`), cờ chống chồng
**đã có** (`hasNestedUnderline`). Việc còn lại là **nối ba thứ đã có** — không phải xây mới.

Theo `docs/strategy/NOBEL-G-FORMULA.md` §… : đây là loại việc **"tham" đúng cách** —
thuật toán đã có, chỉ chưa vẽ. Nó **đổi trạng thái hiểu biết thật** (mắt thấy cái gì đang
phai trước khi nó phai hẳn), chứ không phải tạo nhiệt.

Ngược lại: thêm tab thứ năm, hay đổi nền shell để "cho đẹp", là **tạo nhiệt** — η tụt.

---

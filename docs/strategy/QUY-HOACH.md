# QUY HOẠCH PHÁT TRIỂN — In4Up sau 1.40.0

> **Loại:** chiến lược dài hạn · **Ngày:** 2026-12-11 · **Nhánh:** `arena/15fe4d7b-in4up`
> **Trạng thái:** đề xuất cho owner chốt. **Không đụng mã nguồn.**
> **Nguồn số liệu:** đo trực tiếp trên cây `c94fdfe` (1.40.0+45). Mọi con số đều tái lập được bằng lệnh ghi kèm.

---

## 0. Một câu

> **In4Up không thiếu tính năng. Nó thiếu một cửa ra cho những thứ đã làm xong.**

Ba năm qua, dự án đã xây một khối lượng rất lớn — và đúng hướng. Nhưng **dòng chảy đang bị chặn ở một chỗ duy nhất**, và chỗ đó không nằm trong code.

---

## 1. Toàn cảnh — đo được

| Chỉ số | Số đo | Ý nghĩa |
|---|---|---|
| Dòng Dart trong `lib/` | **476 069** | gấp ~4× test (116 976) |
| Số màn hình (`*Screen`) | **68** | nhưng chỉ **4** có nút ở thanh dưới |
| File trong `lib/` | **1 131** | trung bình ~421 dòng/file |
| File lớn nhất (code tay) | `main_shell.dart` **3 991** · `reader_screen.dart` 3 859 · `listen_mode_screen.dart` 3 764 | 3 file > 3 700 dòng |
| Dependencies (runtime) | **65** | trên một app offline-first |
| Locale | **26** | 4 097 điểm gọi `uiText(` |
| ADR | **126** | + 31 plan + 40 tài liệu trong `docs/project/` |
| TODO / FIXME trong `lib/` | **10** | **rất thấp** — code sạch |
| Màn hình mồ côi | **1** (`providers/in4up_main_screen.dart`) | gần như không có code chết |
| Card KANBAN | **317** | 117 doing · 40 proposed · 5 blocked · 154 done |

**Điều đáng nói nhất:** TODO thấp, code chết gần như bằng không, 586 file test cho 476k dòng. **Đây không phải một repo ẩu.** Kỷ luật kỹ thuật đang rất tốt.

---

## 2. Phát hiện trung tâm — nút thắt là **QA**, không phải code

Tôi đếm phần đuôi trạng thái của từng card đang `doing`:

| | Số | Tỉ lệ |
|---|---|---|
| Card `doing` ở bảng tổng quan | **97** | |
| Trong đó có chữ **"chờ"** hoặc **"còn …"** | **86** | **89 %** |
| Card đang ở danh sách **"Chờ nghiệm thu máy thật"** | **101** | |
| Card có ghi **"CI 🟢"** | **158** | |

> **89 % việc "đang làm" thật ra là việc "đã code xong, đang chờ một người bấm thử trên máy thật".**

Ví dụ đọc được trong KANBAN:

- `🔨 doing — code + test thuần xong; **CHỜ logcat + nghiệm thu máy thật** — sandbox không có thiết bị/adb`
- `🔨 doing — **kéo-xuống-để-đóng đã xong ở tag 1.37.0**; còn CI/QA và P2–P3`
- `🔨 doing — code nghiệm thu vào 251e, 7/7 job App Analyze 🟢; còn **QA máy thật** (EN/VI/JA, 320px, dock…)`

**Hệ quả về mặt tổ chức:** trạng thái `doing` đã **mất nghĩa**. Nó không còn nói "ai đó đang gõ phím" — nó nói "xong rồi, chưa ai xác nhận". Vì thế:

- Bảng việc **không còn phân biệt** "đang xây" với "đang chờ".
- Không ai biết **cái gì sẽ vào bản tiếp theo**.
- Thêm tính năng mới **không làm con số đó nhỏ đi** — nó làm to ra.

Và đây là **cùng một lỗi** mà ta vừa gặp ở UI, chỉ khác tầng:

| Tầng | Lỗi | Triệu chứng |
|---|---|---|
| **UI** | Home là **phòng không có việc làm ngay** | người dùng phải bấm thêm |
| **Quy trình** | `doing` là **trạng thái không có chủ** | việc phải chờ thêm |

> **Cùng một bệnh: một chỗ đứng không dẫn tới hành động.**

---

## 3. Ba điều đang kéo ngược

### 3.1. Tài liệu đã vượt quá khả năng đọc của một người

**126 ADR + 31 plan + 40 file project + 350 file docs.** Không ai đọc hết. Nhưng nghịch lý là: **càng nhiều tài liệu, càng dễ mất sự thật** — vì mỗi tài liệu là một chỗ có thể lệch.

Bằng chứng ngay trong phiên này: tôi đã ghi `Home giữ 4 công cụ` và phải **tự sửa** thành `9 khối`. Tài liệu sai không phải vì ai dốt — mà vì **số chỗ phải đồng bộ đã vượt số chỗ một người kiểm nổi**.

### 3.2. 68 màn hình, 4 nút

Mỗi màn hình là một **bề mặt phải dịch (26 locale), phải test, phải QA trên máy thật**. 68 bề mặt với một người QA là **tỉ lệ nghẽn 17:1**.

Đây không phải lời kêu gọi xoá tính năng. Đây là: **cửa vào phải ít, còn hơn nội dung phải nhiều.** `tools_overlay.dart` (631 dòng) đã chết và không ai gọi — đó là ví dụ lành mạnh: nó chết mà không gây hại. Nhưng nó cho thấy **chi phí của việc mở một bề mặt mới** chưa được tính vào quyết định.

### 3.3. Mọi thứ đều "gần xong"

`doing` = 97 thẻ, trong đó 86 thẻ gần xong. Đây là trạng thái tệ nhất để ra quyết định, vì:

- Không thứ nào **đủ chín** để ban.
- Không thứ nào **đủ non** để bỏ.
- Nên mỗi tuần đều có lý do để **bắt đầu thêm một cái mới** thay vì đóng cái cũ.

---

## 4. Phương châm — năm câu để tự quyết

Đây là phần "kiến thức hữu ích" bạn cần: **không phải danh sách việc, mà là bộ lọc**.

### 4.1. Một câu gốc

> **"Cái này làm con số *chờ* nhỏ đi, hay làm nó to ra?"**

Mọi đề xuất, mọi tính năng, mọi ý tưởng mới đều đi qua câu này trước. Nếu làm số chờ **to ra**, nó phải chứng minh được vì sao.

### 4.2. Năm luật

| # | Luật | Vì sao |
|---|---|---|
| **1** | **Đóng trước, mở sau.** Mỗi tính năng mới phải trả bằng **một tính năng cũ được đóng** (ban hoặc bỏ). | Dòng chảy chỉ sạch khi cửa **vào = cửa ra**. Hiện tại vào ≫ ra. |
| **2** | **`doing` phải có chủ.** Một card chỉ được `doing` nếu có **người + ngày + việc kế tiếp cụ thể**. Còn lại là `chờ QA`. | 89 % `doing` hiện là `chờ`. Đổi tên là **thấy ngay** nút thắt. |
| **3** | **Bề mặt mới phải trả giá.** Thêm một màn hình = mất một màn hình. Trần: **không quá 4 cửa** ở thanh dưới; số màn hình không tăng trong một quý. | 68 màn hình / 1 người QA = 17:1. |
| **4** | **Tài liệu phải gộp, không phải thêm.** Mỗi ADR mới phải **sửa hoặc thay** một ADR cũ, hoặc ghi rõ nó là **lớp trên** của cái cũ. Trần: **một tài liệu "sự thật hiện tại"** luôn đúng. | 126 ADR ⇒ tài liệu lệch code đã xảy ra (D19 → D21). |
| **5** | **Một tuần = một vòng.** Mỗi tuần chọn **một** trong bốn phòng (Đọc · Nghe · Hiểu · Nhớ), đưa nó từ "gần xong" tới "đã ban". Không chuyển giữa tuần. | Chống phân tán; khớp luật η của công thức g. |

### 4.3. Ba câu hỏi cho mọi quyết định

1. **Nó đóng hay mở?** (mở ⇒ phải trả giá)
2. **Nó phục vụ phòng nào trong bốn?** (không thuộc phòng nào ⇒ là **cửa** hoặc **lớp nền** — xem D20)
3. **Ai xác nhận nó xong?** (không có ai ⇒ chưa xong)

---

## 5. Chiều dài phát triển — ba chặng

### Chặng A — **Làm sạch dòng chảy** (2–3 tuần)

**Mục tiêu duy nhất:** 101 card "chờ nghiệm thu" → **< 60**.

Không viết tính năng mới. Chỉ:

1. **Đổi tên trạng thái:** `doing` → tách thành `building` (có chủ) và `waiting-qa`. Dùng `tool/kanban_index.py` để đếm.
2. **Chọn 20 card chờ rẻ nhất** (CI xanh, chỉ cần mở app bấm) → QA theo lô, ghi một report.
3. **Ban 1.41.0** từ những card đó.
4. **Đo lại:** nếu số chờ giảm ≥ 30 %, quy trình đúng.

> **Thành công của chặng A không phải "thêm được gì" — mà là "bảng việc nói đúng sự thật".**

### Chặng B — **Siết bề mặt** (4–6 tuần)

1. Chốt **D20/D21**: 4 tab, cửa ⚙, gương vào Nhớ. Đây là đợt **giảm 68 → ít hơn** về mặt *cửa vào*, không phải xoá tính năng.
2. **Gộp tài liệu:** một file `docs/strategy/TRUTH.md` — sự thật hiện tại, ≤ 300 dòng, mọi ADR trỏ về đây.
3. **Đóng `tools_overlay.dart` v1** và bất kỳ file chết nào (đã tìm: 1 màn hình mồ côi).
4. **Trần mới:** không quá 20 bề mặt "cấp 1" (mở từ cửa hoặc tab).

### Chặng C — **Đo để biết mình đúng** (liên tục)

1. **Instrument η thật:** tỉ lệ phiên có thay đổi trạng thái hiểu biết / tổng phiên. Không phải KPI marketing — là **một con số để tự phán**.
2. **Gương vào Nhớ** (D21) — chỉ khi chặng A xong, vì gương đo bằng dữ liệu thật.
3. **Mỗi quý một lần đọc lại năm luật.** Không sửa luật giữa quý — sửa luật là cách trì hoãn tinh vi nhất.

---

## 6. Điều tôi khuyên **đừng** làm

| Đừng | Vì sao |
|---|---|
| Mở tính năng mới khi 101 card còn chờ | Mỗi cái mới làm số chờ to ra; không có cơ chế nào rút nó xuống |
| Thêm màn hình để "giải quyết" sự phân tán | Đây là dùng thêm lửa để chữa cháy |
| Cố gắng đưa mọi thứ vào một tài liệu khổng lồ | Nó sẽ lệch y như 126 ADR hiện tại |
| Đo bằng số người dùng trước khi η ổn định | Sẽ tối ưu cho "mở app nhiều" — đúng thứ công thức g gọi là n nhiệt |
| Bỏ QA máy thật để "đi nhanh" | 89 % nút thắt nằm ở đó; bỏ nó là bỏ đúng chỗ đang tắc |

---

## 7. Rủi ro của chính bản quy hoạch này

| Rủi ro | Cách nhận ra | Đối trị |
|---|---|---|
| **Chặng A biến thành "dọn dẹp vô tận"** | 3 tuần trôi qua, số chờ không giảm | Mốc cứng: **20 card đầu trong 3 ngày** |
| **Luật 1 bị dùng để cấm mọi thứ mới** | Không có gì được ban trong 2 tháng | Luật 1 chỉ áp cho **bề mặt mới**, không áp cho **sửa lỗi trong bề mặt cũ** |
| **Đổi tên trạng thái mà không ai QA** | `waiting-qa` cũng tăng đều | Phải có **một người + một ngày** mỗi tuần cho QA, ghi vào lịch |
| **Gộp tài liệu thành một file khổng lồ mới** | `TRUTH.md` > 1000 dòng | Trần cứng 300 dòng; phần còn lại phải là bảng trỏ |

---

## 8. Việc kế tiếp — cụ thể, làm được ngay

| # | Việc | Ai | Xong khi |
|---|---|---|---|
| 1 | Tách `doing` → `building` / `waiting-qa` trong KANBAN | agent | `kanban_index.py --check` xanh, bảng tổng quan có 5 trạng thái |
| 2 | Chọn 20 card chờ rẻ nhất, ghi danh sách | agent | danh sách ≤ 20 dòng, mỗi dòng có mã card + điều kiện QA |
| 3 | Chốt D20/D21 (4 tab · cửa ⚙ · gương vào Nhớ) | **owner** | owner trả lời tên tab + "tra từ" là sheet hay phòng |
| 4 | Viết `TRUTH.md` ≤ 300 dòng | agent | mọi câu đều trỏ được về code hoặc ADR |
| 5 | Lịch QA: 1 buổi/tuần cố định | **owner** | có ngày trong lịch |

---

## 9. Tóm tắt một trang

```
In4Up đang khoẻ về kỹ thuật (476k dòng, TODO thấp, test dày)
        ↓
Nhưng 101 card chờ QA, 89% "doing" thật ra là "chờ"
        ↓
Nút thắt KHÔNG phải code — là cửa ra
        ↓
Phương châm: "Cái này làm số chờ nhỏ đi, hay to ra?"
        ↓
Ba chặng: A. làm sạch dòng chảy · B. siết bề mặt · C. đo lại
        ↓
Không mở tính năng mới cho tới khi số chờ < 60
```

> **Câu cuối:** dự án này đã chứng minh nó **xây được**. Giai đoạn này cần chứng minh nó **đóng được**. Hai kỹ năng khác nhau, và cái thứ hai mới quyết định sản phẩm có tới tay người học hay không.

---

*Số liệu đo trên `c94fdfe` (1.40.0+45). Lệnh tái lập: xem `docs/strategy/QUY-HOACH.md` §10.*

---

## 10. Lệnh tái lập số liệu

Mọi con số trong tài liệu này đều đo lại được. Chạy trong gốc repo:

```bash
# quy mô
find lib -name '*.dart' | wc -l
find lib -name '*.dart' -exec cat {} + | wc -l
find test -name '*.dart' -exec cat {} + | wc -l

# dependency runtime (không tính dev)
sed -n '/^dependencies:/,/^dev_dependencies:/p' pubspec.yaml | grep -cE '^  [a-z_]+:'

# 20 file lớn nhất
find lib -name '*.dart' -exec wc -l {} + | sort -rn | head -21

# độ sạch
grep -rn "TODO\|FIXME\|HACK" lib/ --include=*.dart | wc -l

# màn hình mồ côi
for f in $(find lib -name '*_screen.dart'); do
  b=$(basename $f); r=$(grep -rl "import.*$b" lib/ --include=*.dart | grep -v "^$f$" | wc -l)
  [ "$r" -eq 0 ] && echo "MỒ CÔI: $f"
done

# nút thắt QA
grep -E "^\| [A-Z][A-Z0-9-]+ \|" docs/project/KANBAN.md | grep "🔨 doing" | wc -l
grep -E "^\| [A-Z][A-Z0-9-]+ \|" docs/project/KANBAN.md | grep "🔨 doing" | grep -cE "chờ|Chờ|CHỜ|còn"
grep -oE "Chờ nghiệm thu máy thật \([0-9]+\)" docs/project/KANBAN.md

# i18n
grep -oE "^\s+'[a-z]{2}(_[A-Z]{2})?':" lib/core/language/generated_ui_translations.dart \
  | sed "s/[ ':]//g" | sort -u | wc -l
grep -rc "context.uiText(" lib/ --include=*.dart | awk -F: '{s+=$2} END {print s}'
```

**Kết quả tham chiếu (cây `c94fdfe`):** 1131 file · 476 069 dòng · test 116 976 dòng · TODO 10 · mồ côi 1 · doing 97 (86 có "chờ") · chờ QA 101 · CI 🟢 158 · 26 locale · 4 097 `uiText(` · 65 dependency runtime · 68 màn hình · 126 ADR.

---

## 11. Liên hệ với các quyết định khác

| Tài liệu | Liên quan |
|---|---|
| `NOBEL-G-FORMULA.md` | công thức g · §10 bốn lớp nền · §12 quạt gấp · §15b/c/d mặt bằng |
| `ADR-0101` D19–D21 | bỏ Home · từ vựng phòng/cửa · gương vào Nhớ |
| `KANBAN.md` | 317 card, nguồn sự thật về trạng thái |
| `GOVERNANCE.md` | luật cập nhật KANBAN (chỉ đổi trạng thái + append lịch sử) |

**Nguyên tắc chung:** bản quy hoạch này **không thay** ADR nào. Nó là **lớp trên** — trả lời câu "làm gì tiếp", trong khi ADR trả lời "vì sao như thế".

---

## 12. Hai điều tôi muốn nói thẳng, không phải số liệu

**① Dự án này đang được xây bởi một người rất kỷ luật.** 10 TODO trên 476 000 dòng là con số mà nhiều repo thương mại không đạt được. Điều đó có nghĩa: **vấn đề không phải năng lực** — nên đừng sửa bằng cách "làm chăm hơn".

**② Rủi ro lớn nhất không phải là app hỏng.** App đang chạy, 1.40.0 vừa được ban. Rủi ro là **những thứ tốt đã xong nhưng không ai biết** — 101 card nằm trong bóng tối, mỗi card là một tính năng người học không bao giờ gặp.

> Với một sản phẩm học tập, **một tính năng chưa QA = một tính năng chưa tồn tại**. Và 101 tính năng chưa tồn tại là một con số đáng lo hơn mọi lỗi biên dịch.

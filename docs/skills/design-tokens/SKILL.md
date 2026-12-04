---
name: design-tokens
description: "Bắt buộc đọc trước khi đổi màu, chữ, khoảng cách hoặc bố cục trong In4Up. Nối hai skill nền (ui-ux-pro-max, frontend-design) với bộ token Flutter thật của repo, và nêu cổng kiểm tra phải xanh trước khi commit."
---

# Design tokens — bộ não thiết kế của In4Up

File này **không phải** lý thuyết. Nó là cầu nối giữa hai skill nền và
`lib/core/theme/design_tokens.dart`, để mọi thay đổi giao diện đi qua một
nguồn sự thật.

## Hai skill nền nằm ở đâu

| Skill | Vị trí | Vai trò |
|---|---|---|
| `ui-ux-pro-max` | `docs/skills/ui-ux-pro-max/` | Kho tra cứu: 141 UX guideline, 194 palette, 74 cặp font, nghịch lý bố cục, `stacks/flutter.csv` |
| `frontend-design` (Anthropic) | `docs/skills/frontend-design/SKILL.md` | Tư duy: chọn có chủ đích, tránh mặc định "trông như AI sinh" |

Tra cứu:

```bash
cd docs/skills/ui-ux-pro-max
python3 scripts/search.py "dark reading app line length" --domain ux
python3 scripts/search.py "mobile type scale" --domain typography
python3 scripts/search.py "tablet navigation rail" --domain ux
```

## ⚠ Bài học bắt buộc: skill KHÔNG phải mệnh lệnh

`scripts/design_system.py` sinh palette cho **landing page**, và trả về
**khác nhau mỗi lần chạy**. Ví dụ thật với chính repo này:

```
lần 1 → Primary #4F46E5 (indigo) · Claymorphism · Baloo 2 + Comic Neue
lần 2 → Primary #F97316 (orange) · nền #1F2937
```

Nếu làm theo, app sẽ thành landing page giáo dục nền sáng với font thiếu nhi
— trong khi In4Up là app đọc chữ **tối, tĩnh, dày nội dung**. Vì vậy:

- **Màu**: lấy từ `AppColors` (Sara Jade). Skill dùng để **kiểm** màu, không
  để **chọn** màu.
- **Font**: lấy từ `DesignTokens.typeScale`. `NotoSerifTipitaka` đã đóng gói
  sẵn cho tiếng Pali — không thêm font mới nếu chưa cân dung lượng APK.
- **Bố cục / UX rule**: đây là phần skill có giá trị thật, dùng tự do.

## Bộ token — dùng cái nào, khi nào

```
lib/core/theme/design_tokens.dart
├─ Màu         canvas · surfaceRaised · surfaceOverlay
│              textPrimary · textSecondary · textTertiary
│              accent (jade — ĐIỂM NHẤN DUY NHẤT)
├─ Chữ         typeScale (15 slot) · lineHeight (theo vai) · weight
│              readingMeasure = 680pt  (≈68ch)
├─ Khoảng      space1..space6 · sectionGap
├─ Bo góc      radiusControl · radiusCard · radiusSheet
└─ Bố cục      DeviceClass.compact/regular/large
               gutter() · gridColumns() · usesNavigationRail() · contentWidth()
```

### Quy tắc chọn màu

1. **Nền** → `AppColors.bgBase` / `surfaceElevated` / `surfaceModal`. Ba bậc,
   hết. Không thêm bậc thứ tư.
2. **Chữ** → `textPrimary` / `textSecondary` / `textMuted`. Cả ba đã đo đạt
   AA ≥ 4.5:1 trên cả ba bậc nền.
3. **Điểm nhấn** → jade. Một mình. Màn càng nhiều nút thì càng ít quyền
   dùng màu nhấn: ở trình AB loop hay màn vừa đọc vừa tra từ điển, chỉ **một**
   phần tử được tô jade — thứ đang hoạt động.
4. **Màu chữ đặt trên nền màu** → luôn dùng `TokenColor(x).onColor`, **không**
   hard-code `Colors.white`. Nền vàng `#F4C95D` với chữ trắng chỉ 1.57:1.
5. **Màu trạng thái**: `accentListen` (3.49:1) và `danger` (4.32:1) **không
   đủ** để làm chữ trên `surfaceModal` — chỉ dùng icon/viền, hoặc làm chữ trên
   nền tối hơn.

### Quy tắc chọn cỡ chữ

Lấy theo **vai**, không theo cảm hứng:

| Vai | Slot | Giãn dòng | Dùng ở |
|---|---|---|---|
| Tiêu đề màn | `headlineMedium/Large` | 1.20 | AppBar, màn hình |
| Tiêu đề khối | `titleLarge/Medium` | 1.25 | Card, section |
| Nội dung đọc | `bodyLarge` | 1.55 | Dòng văn bản chính |
| Nhãn phụ | `bodySmall` / `labelSmall` | 1.35 | Chú thích, meta |

Sàn tuyệt đối **11sp** (có ratchet CI riêng chặn `< 11`).

### Quy tắc bố cục thiết bị

```dart
final cls = context.deviceClass;          // compact / regular / large
padding: EdgeInsets.symmetric(horizontal: context.deviceGutter),
```

- `compact` (<600): 1 cột, lề 16, bottom nav.
- `regular` (600–1023): 2 cột, lề 24, bottom nav.
- `large` (≥1024): 3 cột, lề 32, **nav rail dọc** (ngón cái ở cạnh nội dung
  thay vì phải với xuống đáy).

Chữ đọc luôn bị chặn ở `contentWidth(cls)` — nếu không, ở tablet dòng chữ
dài 1024pt làm mắt mất dấu khi nhảy dòng.

## Tư duy frontend-design áp vào màn nhiều nút

Hai màn dày đặc nhất của app là **trình phát AB loop** và **màn vừa đọc vừa
tra từ điển**. Ba luật rút từ `frontend-design`:

1. **"Spend your boldness in one place."** Mỗi màn chỉ một phần tử mang màu
   nhấn. Còn lại là ba mức xám đã kiểm tương phản. Nếu 5 nút đều jade thì
   không nút nào là trung tâm.
2. **"Structural devices encode information, not decoration."** Trong màn đọc
   + tra từ, đường kẻ ngăn cách phải nói điều gì đó (ranh giới vùng tra cứu),
   không phải để trang trí. Đừng bọc mỗi khối trong một card bo góc — đó là
   "SaaS-card kit", dấu hiệu của giao diện sinh tự động.
3. **"Motion that answers a person's action is welcome."** AB loop chuyển
   trạng thái thì được animate (nói rõ cái gì vừa đổi). Không animate
   entrance của từng section.

## Cổng kiểm tra (bắt buộc trước commit)

```bash
python3 tool/design_lint.py        # 0 = xanh; exit 1 = tái phát
python3 tool/design_lint.py --report   # xem chi tiết, không fail
flutter test test/theme/design_tokens_test.dart
```

`design_lint.py` kiểm ba thứ **bằng số**, không bằng mắt:

1. Tương phản thật của bảng màu (>4.5 chữ, >3.0 hình).
2. Màu Material ngoài bảng màu, dạng **ratchet**: `tool/design_lint_baseline.json`
   chốt số hiện tại, thêm chỗ mới là đỏ, dọn được thì con số phải giảm.
3. `TextTheme` đủ 15 slot.

### Trạng thái ratchet hiện tại

| Nhóm | Baseline | Ý nghĩa |
|---|---|---|
| `grey_dark` | 238 | `Colors.grey[600-900]` trên nền tối |
| `black` | 71 | `Colors.black` trần |
| `red` | 141 | `Colors.red` — chưa về `AppColors.danger` |
| `green` | 79 | |
| `amber` | 60 | |
| `blue` | 48 | |

Đã dọn **108 chỗ ở 45 file** trong lần đầu (DESIGN-TOKENS-001).
Chỗ nào là *dữ liệu tài liệu* (in tên token cũ để so sánh, không vẽ) thì
đánh dấu `// design-lint:ignore` kèm lý do ngay trên dòng. Phần còn lại
nằm ở các màn chưa rà; dọn dần theo từng PR, không sửa mù cả trăm file mà
không có thiết bị để nhìn.

## Khi nào được thêm màu / font mới

Chỉ khi có **ADR** giải thích vì sao bảng hiện tại không đủ. Lý do thường gặp
là "màu này đẹp hơn" — không đủ. Thêm một màu là thêm một bậc thị giác phải
nhớ, và làm yếu màu đang là điểm nhấn.

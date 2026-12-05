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
5. **Màu trạng thái**: `danger` (4.32:1) **không đủ** để làm chữ trên
   `surfaceModal` — chỉ dùng icon/viền, hoặc làm chữ trên nền tối hơn.
   (`accentListen` `#6C63FF` cũng chỉ 3.49:1 — xem mục 6.)
6. **Màu 5 tab** → `lib/core/theme/tab_palette.dart`, không chép hex vào màn:

   | Tab | Color | Glow (chế độ con) | OKLCH hue | Trên `surfaceModal` |
   |---|---|---|---|---|
   | Home | `#979797` | `#B7B7B7` | trung tính | 5.16:1 |
   | Nghe | `#A886E1` | `#BFACE6` | 300° | 5.14:1 |
   | Đọc | `#419DE2` | `#8ABEEA` | 245° | 5.12:1 |
   | Hiểu | `#C38D17` | `#D4B279` | 80° | 5.12:1 |
   | Nhớ | `#4BA964` | `#91C79B` | 150° | 5.13:1 |

   Năm màu là **một họ**: cùng chroma OKLCH 0.135, cùng mục tiêu tương phản
   5.1:1, hue tách nhau ≥ 55° (ngưỡng test 40°). Sinh bằng
   `tool/gen_tab_palette.py` — sửa tay mã hex là `--check` đỏ.
   Bảng cũ (`6C63FF` · `2196F3` · `FFB300` · `4CAF50` + `B388FF` · `26C6DA`)
   vẫn giữ **hue**, nhưng `#6C63FF` của tab Nghe chỉ đạt 3.49:1 nên hex được
   dẫn lại trong OKLCH — đây là lần duy nhất ngoại lệ "giữ nguyên hex" của
   rule #2 được phép diễn giải lại, và lý do là **đo được**, không phải gu.
7. **Màu phụ KHÔNG được gào to hơn tab.** Bốn cơ chế trỗi, cả bốn đã khoá:
   - **Chroma.** Chroma OKLCH quyết định "to hay nhỏ" trong mắt. Bảng tab là
     **0.135**; cấm mọi màu giao diện vượt **0.16** (cổng
     `check_screaming`). Lỗi cũ: `#6C63FF` chroma **0.224**, gấp 1.7 lần tab
     — nút «Tạo tự động» và FAB micro lấy màu này qua `ColorScheme.fromSeed`.
   - **Hue.** Màu phụ phải cách **mọi** tab ≥ 20°. Lỗi cũ: `success`
     `#66BB6A` cách tab Nhớ **5°**; `warning` `#FFB300` cách tab Hiểu **2°**;
     `#00E676` cách tab Nhớ **2°**. Đó không phải xấu — đó là **mất tín
     hiệu**: dấu "trả lời đúng" trùng màu tab.
   - **Seed theme.** `ColorScheme.fromSeed` **phải** là jade. Nếu seed là một
     accent khác, mọi nút không style riêng đều nhận màu đó.
   - **Độ sáng (tương phản).** Cơ chế thứ tư, dễ bỏ sót nhất vì ba cổng kia
     đều "đạt" khi nó lỗi. Một màu có thể đúng hue (cách mọi tab ≥20°), đúng
     chroma (≤ .16) mà vẫn gào — vì nó **sáng hơn** cả bảng. Lỗi thật: `success
     #43CFE5` đạt L=.790 trong khi dải tab là L=.660–.688 ⇒ tương phản
     **8.10:1**, gấp **1.59×** trung vị tab (5.13:1). Đặt cạnh «Tạo tự động»
     hay nhãn "Đang nghe trực tiếp", mắt đọc nó là *màu thứ sáu nổi hơn cả
     năm tab* — đúng cảm giác "xanh lạc quẻ" người dùng báo, dù mọi cổng sắc
     đều xanh.
     Nay `success #14A9CA`: H=219° (cách jade 41°, cách tab Đọc 26°), L=.680
     đúng dải tab, C=.120 đúng chroma jade ⇒ **5.42:1 = 1.06×** trung vị tab.
     Cổng: `tab_harmony_no_shout_test.dart` nhóm «CƠ CHẾ TRỖI THỨ 4» — tỉ lệ
     tương phản ≤ 1.15× trung vị tab, và |L − dải tab| ≤ .06.
   - **Vùng chết 188°–206°.** Khe giữa jade `H=178°` và tab Đọc `H=245°` trông
     như còn chỗ, nhưng mọi màu đặt vào đó đều **kế thừa chroma của tab Đọc**
     nên đọc thành "tab Đọc sai tông". Cấm tuyệt đối; `success` đã dời ra
     H=219° (ngoài vùng). Cổng: quét `lib/` (trừ `core/theme/`) tìm hex rơi
     vào 188°–206°.

   | Vai | Token | Hex | Cách tab gần nhất |
   |---|---|---|---|
   | Thành công | `AppColors.success` | `#14A9CA` | 26° (Đọc) · 41° jade |
   | Cảnh báo | `AppColors.warning` | `#E0843E` | 25° (Hiểu) |
   | Nguy hiểm | `AppColors.danger` | `#EF5350` | 55° — chỉ icon (4.32:1) |
   | Nhãn ngữ pháp | `categoryGrammar` | `#D48490` | 70° |
   | Nhãn âm vị | `categoryPhoneme` | `#A99A90` | 24° |
   | Nhãn video | `categoryVideo` | `#CD8D6D` | 33° |

   `gold` `#F4C95D` là **nợ đã biết**: chỉ cách tab Hiểu 7.4°, nhưng là màu
   thương hiệu từ trước và chỉ dùng cho biểu tượng trang trí — không làm nền,
   không làm chữ cạnh tab Hiểu.

7b. **Độ đậm NỀN được đổi — màu TAB thì KHÔNG.** (GLASS-TAB-003)

   Hai thứ khác nhau về bản chất và phải đối xử khác nhau:

   | | Màu tab | Độ đậm nền |
   |---|---|---|
   | Là gì | **Tín hiệu điều hướng** — thấy tím là ở tab Nghe | **Sở thích thị giác** |
   | Đổi được? | **KHÔNG** | Có (3 mức) |
   | Vì sao | Đổi là mất ngôn ngữ đã xây | Đổi chỉ là nền tối bao nhiêu |

   Ba mức (`BackgroundDarkness`):

   | Mức | canvas | card | modal | ΔL |
   |---|---|---|---|---|
   | **Đậm** | `#00040D` | `#000A19` | `#021629` | −0.075 |
   | **Vừa** | `#06121E` | `#0B1B2B` | `#12283C` | 0 (mặc định) |
   | **Nhẹ** | `#1A2734` | `#203142` | `#293F55` | +0.090 |

   Cách dẫn xuất: hạ/nâng **L** cả ba tầng trong OKLCH, **giữ nguyên C và H**.
   Không chọn tay bằng mắt. Biên độ KHÔNG đối xứng vì trần AA hai phía khác
   nhau — đó là kết quả đo, không phải sở thích.

   **Ràng buộc thật là tab trên CARD, không phải trên modal.** Thanh tab của
   shell dùng `AppSurfaceTone.elevated` (tầng 1); modal (tầng 2) chỉ chứa chữ
   thường. Đo nhầm tầng này từng làm trần sáng co xuống +0.035 — chặt hơn
   thực tế 2.5 lần.

   | | tab trên card | trần |
   |---|---|---|
   | ΔL +0.090 | **4.52:1** ✓ | mức "Nhẹ" hiện tại |
   | ΔL +0.105 | 4.27:1 ✗ | vượt AA |

   **Đừng làm nhạt lại.** Bản đầu dùng ±0.030 và cho canvas tương phản chỉ
   **1.05×** giữa các mức — người dùng phản hồi đúng: "chỉ thay đổi một xíu".
   Test `hai mức kề nhau tách biệt ≥1.08×` khoá điều này lại: ±0.030 sẽ đỏ.

   Đọc nền qua `AppSurfaceTone.base/elevated/modal/glass*`. Token tĩnh
   `AppColors.bgBase` vẫn còn — dùng khi màu phải là **hằng** (trong `const`).
   Quy tắc: cần màu phản ứng theo lựa chọn người dùng → `AppSurfaceTone`;
   cần hằng số → `AppColors`.

   Cổng: `test/theme/background_darkness_test.dart` — 5 tab ≥4.5:1 trên
   **cả ba mức** (cả modal lẫn canvas), màu phụ ≥4.5, danger ≥3.0, ivory ≥7,
   các mức cùng hue (≤3°), không mức nào có L nền > .03.

8. **Jade "có chừng mực"** — jade không biến mất, nhưng không tràn:
   - Bề mặt **của Sara** (chat sheet, cài đặt, About, hộp thoại hệ thống) →
     jade **độc quyền**: `TabAccentScope(accent: null)`.
   - Bề mặt **của tab** → accent của tab đó, chỉ trên chính bề mặt ấy.
   - **Vân gương / quầng / tay nắm** → `TabAccentScope.glowTintOf(context)` =
     màu tab pha 45% jade. Đây là chỗ "Sara có mặt" trên mọi tab mà không
     chiếm mất bản sắc tab. 45% là điểm cân bằng đo được (30% ⇒ màu lạnh đọc
     thành jade; 60% ⇒ năm tab đều thành ngọc).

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

## Cổng kiểm tra

### Cổng TỰ ĐỘNG trong CI — `.github/workflows/design_guard.yml`

Từ GLASS-TAB-003, mọi PR đụng `lib/**`, `test/theme/**`, `tool/*.py` sinh
hoặc README sẽ chạy **Design guard**. Hai job:

| Job | Bắt được gì | Cần Flutter? |
|---|---|---|
| `guard` | design_lint, bảng tab lệch, preview lệch, README stats lệch, test bảo vệ bị xoá | Không (~2 s) |
| `flutter-theme-tests` | chạy THẬT 3 bộ test hoà sắc | Có |

Job tách riêng khỏi matrix `listen_queue_tests.yml` là **có chủ đích**: ở đó
một test theme đỏ trông giống "test nghe nhạc flaky" và người ta rerun cho
qua, thay vì đọc vì sao bảng màu hỏng.

> Vì sao có workflow này: trước nó, `grep -r design_lint
> .github/workflows/` ra **rỗng**. Cổng đã tồn tại nhưng chỉ chạy khi ai đó
> tự nhớ chạy tay. Ba tầng phòng vệ (CI / test / tài liệu) phải cùng tồn tại
> thì một nhánh cũ rebase vào mới không làm bảng màu trôi ngược.

### Chạy tay trước khi commit

```bash
python3 tool/design_lint.py               # 0 = xanh; exit 1 = tái phát
python3 tool/design_lint.py --report      # xem chi tiết, không fail
python3 tool/gen_tab_palette.py --check   # bảng tab lệch khỏi công cụ sinh?
python3 tool/dart_glass_lint.py           # lớp kính hợp lệ
python3 tool/gen_design_preview.py --check
flutter test test/theme/design_tokens_test.dart
flutter test test/theme/glass_tab_harmony_test.dart
flutter test test/theme/tab_harmony_no_shout_test.dart
flutter test test/glass_sync_sara_jade_test.dart

python3 scripts/check_commit_ready.py    # gộp TẤT CẢ cổng trên
```

**Nếu bạn là agent: đọc `AGENT-BRIEF.md` cùng thư mục trước khi sửa màu.**
Đó là bản ngắn 2 phút của file này, gồm sáu dạng `const` giết build và bảng
"cấm tuyệt đối".

`design_lint.py` kiểm ba thứ **bằng số**, không bằng mắt:

1. Tương phản thật của bảng màu (>4.5 chữ, >3.0 hình).
2. Màu Material ngoài bảng màu, dạng **ratchet**: `tool/design_lint_baseline.json`
   chốt số hiện tại, thêm chỗ mới là đỏ, dọn được thì con số phải giảm.
3. `TextTheme` đủ 15 slot.

`tool/migrate_tab_colors.py` — công cụ di cư khi cần đổi màu tab lần nữa.
Nó ánh xạ theo **chủ sở hữu thư mục**, không theo mã hex trần, vì sáu mã cũ
mang nhiều nghĩa khác nhau (`#6C63FF` vừa là màu tab Nghe, vừa là màu nút
hành động chung, vừa là màu "đang chọn").

`tab_harmony_no_shout_test.dart` kiểm chống trỗi: chroma ≤ 0.20, màu phụ cách
mọi tab ≥ 20°, seed theme là jade, không còn `#00E676`.

`glass_tab_harmony_test.dart` kiểm hệ 5 tab bằng số: AA 4.5:1 trên **cả ba**
bậc nền, cùng chroma (lệch < 0.02), hue tách ≥ 40°, không tab nào trùng jade,
vân gương là hỗn hợp (không trùng tab, không trùng jade), và `main_shell.dart`
không còn mã hex tab chép tay.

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

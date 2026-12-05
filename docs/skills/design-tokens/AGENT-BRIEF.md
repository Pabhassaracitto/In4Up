# AGENT-BRIEF — Đọc trước khi đụng màu, chữ hoặc bố cục

> File này ngắn có chủ đích. Nếu bạn là agent (Arena/Claude Code/Cursor/…)
> và bạn sắp sửa **một mã màu, một `TextStyle`, một `Color`, một theme** —
> đọc hết file này trước. Mất 2 phút; bỏ qua thì PR của bạn sẽ đỏ CI, hoặc
> tệ hơn: merge được và làm bảng màu trôi.

## 1. Ba câu bạn phải trả lời được trước khi viết dòng màu nào

1. **Bề mặt này thuộc TAB nào?** → dùng `TabPalette.<tab>.color`.
2. **Bề mặt này thuộc Sara** (chat, cài đặt, About, hộp thoại hệ thống)?
   → dùng `AppColors.jade`.
3. **Đây là màu TRẠNG THÁI** (thành công/cảnh báo/nguy hiểm) hay **phân loại**
   (từ loại, âm vị, video)? → dùng token trong `AppColors`, **không** tự pha.

Nếu bạn không trả lời được câu nào: **dừng lại, đọc `SKILL.md` quy tắc #7/#8.**
Không được "tạm thời hard-code hex rồi sửa sau". Người sửa sau không biết bạn
định làm gì.

## 2. Cấm tuyệt đối

| Cấm | Vì sao (đo được, không phải gu) |
|---|---|
| Viết lại `#6C63FF`, `#2196F3`, `#FFB300`, `#4CAF50`, `#B388FF`, `#26C6DA`, `#9C27B0`, `#66BB6A`, `#00E676` | Bảng cũ đã bị thay. `#6C63FF` chỉ 3.49:1 (dưới AA); `#66BB6A` cách tab Nhớ 5°; `#FFB300` cách tab Hiểu 2° |
| Thêm hex rơi vào **Hue 188°–206°** (OKLCH) | Vùng chết giữa jade 178° và tab Đọc 245°. Mọi màu ở đó thừa hưởng chroma tab Đọc ⇒ đọc thành "tab Đọc sai tông". Người dùng gọi đây là **"xanh lạc quẻ"** |
| Bọc `TabPalette.x.color` trong `const` | Truy cập **trường instance**, không phải biểu thức hằng ⇒ **lỗi biên dịch**. Chỉ lộ khi build, không lộ khi phân tích cú pháp |
| `ColorScheme.fromSeed(seedColor: <không phải jade>)` | Seed quyết định màu mọi nút không style riêng: «Tạo tự động», FAB mic… là cơ chế trỗi dễ bỏ sót |
| Màu phụ có chroma > **0.16** hoặc tương phản > **1.15×** trung vị tab | Trỗi về sắc **hoặc** về sáng. Màu quá sáng cũng "gào" dù hue đúng |

## 2b. Nền đổi được, màu tab thì không

| | Đổi được? |
|---|---|
| **Độ đậm nền** (3 mức: Đậm/Vừa/Nhẹ) | ✅ — là sở thích thị giác |
| **Màu 5 tab** | ❌ — là tín hiệu điều hướng |

Khi cần một màu NỀN:

```dart
// Phản ứng theo mức người dùng chọn:
color: AppSurfaceTone.base,      // canvas
color: AppSurfaceTone.elevated,  // card / dock
color: AppSurfaceTone.modal,     // sheet / dialog

// Phải là HẰNG (trong const constructor):
color: AppColors.bgBase,         // vẫn hợp lệ và đúng
```

Dùng `AppColors.bgBase` trong chỗ cần const là ĐÚNG, không phải nợ kỹ thuật.
Nhưng nếu bề mặt đó phải đổi theo lựa chọn người dùng thì phải dùng
`AppSurfaceTone` — nếu không, người chọn "Đậm" vẫn thấy mảng nền cũ.

Ba mức: Đậm `#00040D/#000A19/#021629` · Vừa `#06121E/#0B1B2B/#12283C` ·
Nhẹ `#1A2734/#203142/#1E354A`.

Đừng làm chúng GIỐNG NHAU. Bản đầu dùng ±0.030 và canvas chỉ khác 1.05× giữa
các mức — mắt không thấy, người dùng báo "chọn rồi mà chẳng đổi gì". Test
`hai mức kề nhau tách biệt ≥1.08×` giờ chặn việc đó.

Đừng thêm mức thứ tư mà không đo: sáng hơn "Nhẹ" thì tab trên card rơi dưới
AA (4.27:1 ở ΔL +0.105). Ràng buộc là tab trên **card** (tầng 1) — thanh tab
dùng `elevated`, không dùng `modal`.

## 3. Sáu dạng `const` giết build (đã sập CI thật, cả 6)

`TabPalette.<tab>.color` / `.glow` là **trường instance** trên `static const`.
Nó **không** phải biểu thức hằng. Sáu dạng dưới đây đều từng làm đỏ CI:

```dart
// 1. tham số trong const constructor
const Icon(Icons.add, color: TabPalette.read.color);        // ✗
// 2. generic
const AlwaysStoppedAnimation<Color>(TabPalette.read.color); // ✗
// 3. literal const ngầm
const cs = [TabPalette.listen.color, AppColors.danger];      // ✗
// 4. khai báo const có kiểu
static const Color _accent = TabPalette.read.color;          // ✗
// 5. giá trị MẶC ĐỊNH của tham số (có và không có `this.`)
Foo({this.accent = TabPalette.read.color});                  // ✗
Foo({Color accent = TabPalette.read.color});                 // ✗
// 6. biến `final` có gốc token, rồi dùng trong const
static final _accent = TabPalette.read.color;
const Icon(Icons.tune, color: _accent);                      // ✗
```

Sửa: bỏ `const`, hoặc đổi khai báo sang `final`, hoặc cho tham số `Color?` +
gán `?? TabPalette.x.color` trong initializer.

**`AppColors.X` thì NGƯỢC LẠI** — nó là `static const`, dùng trong `const` là
hợp lệ. Đừng "sửa" nó.

## 4. Lệnh phải chạy trước khi commit

```bash
python3 tool/design_lint.py            # exit 0 mới được commit
python3 tool/gen_tab_palette.py --check
python3 tool/gen_design_preview.py --check
python3 tool/refresh_readme_stats.py --check
python3 scripts/check_commit_ready.py  # gộp cả 4 cái trên + i18n + stats
```

CI `Design guard` chạy đúng bốn lệnh này trên mọi PR đụng `lib/**`. Nếu local
xanh mà CI đỏ, gần như chắc chắn bạn quên commit một file sinh ra
(`docs/design/preview.html`, README stats) — chạy lại script sinh, đừng sửa tay.

## 5. Bốn cơ chế trỗi — cái nào bạn cũng có thể tái phạm

Khi ai đó nói "màu này trông lạc", họ đang chỉ một trong bốn thứ:

1. **Chroma** — màu "to" hơn bảng tab (tab C≈.135; cấm > .16).
2. **Hue** — gần một tab (phải cách **mọi** tab ≥ 20°).
3. **Seed** — theme đang lấy màu khác jade.
4. **Độ sáng** — tương phản cao hơn hẳn tab (tab ~5.1:1; cấm > 1.15× trung vị).

Cơ chế 4 là cái **ba cổng kia đều cho qua**. `#43CFE5` đúng hue (26°), đúng
chroma (.120), đạt AA (8.10:1) — mà vẫn gào, vì tương phản gấp **1.59×** tab.

## 6. Nhánh khác merge vào thì sao?

Git **không** trả nội dung đã sửa về cũ. Nhưng nếu nhánh kia **thêm** dòng mới
có hex cũ, nó sẽ nằm đó — trừ khi có cổng chặn. Đó là lý do tồn tại:
- `.github/workflows/design_guard.yml` (chặn ở CI, không cần ai nhớ)
- `test/theme/tab_harmony_no_shout_test.dart` (khoá bằng số, không bằng mắt)

Nếu bạn đang rebase một nhánh cũ (viết trước GLASS-TAB), **chạy
`python3 tool/migrate_tab_colors.py --dry-run`** để xem chỗ nào sẽ chèn màu cũ
trước khi merge. Chạy `--report` để xem chi tiết từng điểm.

## 7. Nếu bạn phải thêm một màu hoàn toàn mới

Đừng. Thật. Nhưng nếu thực sự cần (ví dụ tính năng mới cần phân biệt 4 loại
thẻ), trình tự là:

1. Đo hue trên OKLCH: phải cách **mọi** tab ≥ 20° và ra khỏi vùng 188–206°.
2. Đo chroma: ≤ .16.
3. Đo độ sáng: |L − dải tab| ≤ .06; tương phản ≤ 1.15× trung vị tab.
4. Đo AA: ≥ 4.5:1 trên `AppColors.surfaceModal`.
5. Thêm token vào `AppColors` **kèm comment ghi các số đo**.
6. Thêm vào danh sách `_interfaceColors()` trong
   `test/theme/tab_harmony_no_shout_test.dart` để nó được kiểm luôn.

Bỏ bước 6 là mở đường cho chính bạn tái phạm sau 3 tháng.

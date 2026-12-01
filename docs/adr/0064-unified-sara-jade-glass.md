# ADR-0064 — Hợp nhất «Hiệu ứng gương» về một bảng màu Sara (Jade · Deep Ocean)

- **Trạng thái**: Chấp thuận (`Accepted`)
- **Ngày**: 2026-11-24
- **Tham chiếu**: `docs/plans/PLAN-059-unified-sara-jade-glass.md`, ADR-0055 (`PLAN-057`), ADR-0062 (`PLAN-058`), `READ-TOOLBAR-001`

---

## Bối cảnh

`HIG-SPRINT-5A/5C` đưa «Hiệu ứng gương» (Liquid Glass) vào app, nhưng chỉ **6 file** dùng
`AppleGlassSurface` / `AppleBentoCard`: thanh AppBar, bottom nav, mode switch, 4 card Home và
khung chat Sara. Mọi bề mặt còn lại — **drawer Thư viện**, **~160 bảng trượt**, **Tools overlay**,
**MiniPlayer**, **3 bong bóng nổi**, các **trang cài đặt** — vẫn là khối màu đặc `AppColors.surfaceModal`
hoặc gradient riêng (indigo `#6C63FF`, sky `#7DD3FC`, xanh lá `#4CAF50`…). Người dùng bật gương
thấy app «nửa gương nửa đặc», và mỗi nơi một tông màu.

Đồng thời, `app_glass.dart` bản cũ có hai lỗi tương phản:

1. `glassAlpha` chỉ `0.34–0.44` trong khi `solidColor` của card Home là
   `Colors.white.withValues(alpha: 0.05)` ⇒ mặt kính gần như **trong suốt**; nội dung sáng
   phía sau (trang PDF trắng, ảnh, avatar) lọt thẳng qua dưới chữ trắng.
2. `foregroundDecoration` phủ `Colors.white.withValues(alpha: 0.18)` **lên trên** `child`
   ⇒ tiêu đề trắng bị một lớp sương trắng, đúng hiện tượng «gương sáng trùng chữ trắng»
   mà chủ nhân nêu.

Trong khi đó khung chat Sara (`mascot_chat_sheet.dart`) lại rất hài hoà: nền đại dương sâu
`#0B1B2B`, card `#12283C`, vân/viền ngọc bích `#53D6BD`, chữ ngà `#F8F4EA`, điểm nhấn vàng
Bodhi `#F4C95D`.

## Quyết định

### 1. Sara là nguồn chuẩn màu duy nhất (`AppColors`)

`lib/core/theme/app_colors.dart` trở thành **bảng màu Sara**:

| Token | Mã | Vai trò |
| --- | --- | --- |
| `bgBase` / `glassDeep` | `#06121E` | đáy canvas & đáy gradient kính |
| `surfaceElevated` / `glassSheet` | `#0B1B2B` | kính chìm: AppBar, dock, drawer, header |
| `surfaceModal` / `glassCard` | `#12283C` | kính nổi: sheet, dialog, card, bubble |
| `glassOceanMid` | `#163148` | tầng trung gian (avatar Sara) |
| `jade` / `jadeSoft` | `#53D6BD` / `#8FE6D4` | vân phản chiếu, viền, con trỏ |
| `ivory` | `#F8F4EA` | chữ chính (`textPrimary`) |
| `gold` | `#F4C95D` | điểm nhấn thứ cấp |
| `borderJade` | `#4753D6BD` | viền kính 1px (alpha 0.28) |

`mascot_chat_sheet.dart` và `mascot_palette.dart` **alias** các hằng `_kSheetBg`, `_kCardBg`,
`_kJade`, `_kIvory`, `_kGold` về `AppColors` ⇒ không còn mã màu chép tay nào có thể lệch.

### 2. Sàn tối tuyệt đối — "gương sáng không trùng chữ trắng"

`AppGlassTokens` (trong `app_glass.dart`) áp ba ràng buộc **ở tầng thư viện**, không phụ thuộc
call-site:

- `minAlpha = 0.84`, `maxAlpha = 0.96`; `clampAlpha()` kẹp mọi `glassAlpha` truyền vào.
  Call-site cũ còn `glassAlpha: 0.34` cũng bị nâng lên 0.84.
- `maxLuminance = 0.06`; `darken()` tự hạ sáng màu nền (kể cả `Colors.white.withValues(alpha: 0.05)`
  hay accent sáng) về đại dương tối trước khi vẽ.
- Vân sheen `specularSheen()` nằm trong `Stack` **dưới** `Padding(child)`; không còn
  `foregroundDecoration`. Mép gương 1px chỉ vẽ ở rìa, `IgnorePointer`, không phủ chữ.

Bằng chứng tương phản (đo trong `test/glass_sync_sara_jade_test.dart`, nền xấu nhất = trang giấy
trắng `#FFFFFF`, chữ ngà `#F8F4EA`, alpha 0.84):

| Base | Nền hiệu dụng | Tương phản |
| --- | --- | --- |
| `#0B1B2B` | `#28353F`… | **9.79 : 1** |
| `#12283C` | `#323F4F`… | **8.32 : 1** |
| `#06121E` | `#252E33`… | **10.86 : 1** |

WCAG AA cần 4.5 : 1 cho chữ thường, AAA cần 7 : 1 — cả ba tầng đều vượt AAA trên nền trắng tinh.

### 3. Tầng bề mặt khai báo (`AppGlassLayer`)

`AppleGlassSurface` nhận `layer` ∈ `{bar, card, sheet, pill, bubble}` để mỗi tầng có base / alpha /
blur / bo góc mặc định. Thêm `glassBorder` (viền khi bật gương) tách khỏi `border` (viền khi tắt)
⇒ **giao diện lúc tắt gương không đổi một pixel**.

### 4. Đồng bộ bằng lớp hạ tầng, không sửa 160 call-site

- `showModalBottomSheet` → **`showAppGlassModalSheet`**, re-export qua
  `core/language/localized_material.dart` (file mà ~110 màn hình đã import). Đổi tên hàm là đủ:
  mép sheet tự thành kính Sara, `backgroundColor`/`shape` cũ vẫn được tôn trọng ở nhánh **tắt**
  gương nên hành vi cũ giữ nguyên.
- `AppGlassDrawerSurface`, `AppGlassWorkspaceHeader`, `AppGlassOverlaySurface`,
  `AppGlassBubbleSurface`, `MiniPlayerGlassBackdrop` (`glass_scaffold_surface.dart`) cho
  drawer / header / Tools overlay / bubble / MiniPlayer.
- `AppTheme.dark({bool glass})` + `_GlassFlagNotifier` trong `main.dart`: theme-level
  (Scaffold, AppBar, Drawer, BottomSheet, Dialog, SnackBar, Card, Chip, Switch, cuộn văn bản)
  đổi sang Sara ngay khi bật công tắc, không cần khởi động lại.

### 5. Giữ nguyên các luật an toàn GPU/pin

- `READ-TOOLBAR-001`: **không** `BackdropFilter` trong `ReadBottomDock`,
  `CollapsibleBottomControls`, cây `ReadSettingsGroup`.
- **Không** blur trên `yt_player_screen.dart` (Android platform view).
- `MiniPlayer` tắt toàn bộ blur khi `_isAppVisible == false` (EGL/GPU context).
- Không blur trong dòng của danh sách cuộn dày đặc.
- `MediaQuery.disableAnimationsOf(context)` (giảm chuyển động/độ trong suốt) ⇒ mọi bề mặt
  trả về nền đặc.

## Hệ quả

- **Tích cực**: một công tắc, một chất gương, một bảng màu; chữ trắng/ngà không bao giờ chạm
  vùng sáng chói; 0 package mới, 0 asset mới (chỉ `BackdropFilter` + gradient).
- **Trung tính**: mặc định công tắc vẫn **TẮT** ⇒ người dùng hiện tại không thấy thay đổi nào
  ngoài 4 màu token nền (vốn đã tối tương đương).
- **Tiêu cực/đánh đổi**: khi bật gương, `BackdropFilter` tốn GPU hơn; đã có sẵn nút tắt và
  luật `disableAnimations` để giảm tải.
- **Kiểm thử**: `test/glass_sync_sara_jade_test.dart` khoá toàn bộ hợp đồng trên (màu, sàn tối,
  đường đi của sheet, an toàn GPU) bằng phân tích mã nguồn + số học tương phản.

## Bài học vận hành: thay đổi diện rộng cần máy bắt biên dịch

Đợt này chạm ~140 file mà môi trường soạn không có Flutter SDK; trình kiểm cú
pháp (tree-sitter) báo 0 lỗi, nhưng CI analyze vẫn đỏ vì **5 lỗi chỉ tồn tại ở
mức ngữ nghĩa** (tham số constructor thiếu, import sai độ sâu, gọi hàm qua
thư viện không re-export). Bài học:

1. **Khai báo field ≠ khai báo tham số constructor.** Khi thêm field cho widget
   theme, thêm luôn vào danh sách `{…}` của constructor.
2. **Đổi `Container` → widget khác phải đối chiếu từng thuộc tính** (`width`,
   `height`, `constraints`, `padding`) — thuộc tính không tồn tại bị bỏ ÂM THẦM,
   cú pháp vẫn hợp lệ, chỉ bố cục sai (hoặc ném lúc chạy).
3. **`Material` là hợp đồng của `ListTile`/`InkWell`** — bọc kính phải dùng
   `Material(type: transparency)` chứ không chỉ `ColoredBox`.
4. **Thêm máy bắt**: `tool/dart_glass_lint.py` (import + tham số + token) và
   `scripts/check_commit_ready.py` (gom mọi guard, kể cả số liệu README vốn
   lệch ngay khi thêm dòng `lib/`). Chi phí ~7 s, không cần SDK.

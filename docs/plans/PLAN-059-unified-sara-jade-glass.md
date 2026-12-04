# PLAN-059 — Đồng bộ «Hiệu ứng gương» về bảng màu Sara (Jade · Deep Ocean)

- **Nguồn**: người sở hữu, 2026-11-24 (agent `arena/a8f06ada-in4up`):
  *«Hiện trạng tôi thấy hiệu ứng gương có nhiều chỗ chưa được áp dụng. Và hãy tránh trường hợp
  gương sáng trùng chữ trắng. Khung chat Sara tôi thấy gương xanh rất hài hoà, bạn có thể giúp
  tôi đồng bộ dạng này được không (Kiểu chọn hiệu ứng gương sẽ được áp dụng đồng bộ dạng này)»*
- **ADR**: [ADR-0064](../adr/0064-unified-sara-jade-glass.md)
- **Trạng thái**: done (2026-11-24) — chờ nghiệm thu trên máy thật
- **Tiền đề**: `HIG-SPRINT-5A/5C` (Liquid Glass V2), ADR-0055 (PLAN-057), ADR-0062 (PLAN-058)

---

## 1. Vấn đề

| # | Hiện trạng | Hậu quả |
| --- | --- | --- |
| 1 | Chỉ **6 file** dùng `AppleGlassSurface`; drawer, ~160 bottom sheet, Tools overlay, MiniPlayer, 3 bong bóng nổi, các trang cài đặt vẫn đặc/gradient riêng | Bật gương thấy app «nửa gương nửa đặc», mỗi nơi một tông |
| 2 | `glassAlpha` 0.34–0.44 + `solidColor` = `Colors.white.withValues(alpha: 0.05)` | Mặt kính gần như trong suốt, nội dung sáng lọt qua dưới chữ trắng |
| 3 | `foregroundDecoration` phủ `Colors.white.withValues(alpha: 0.18)` **lên trên** `child` | Tiêu đề trắng bị sương trắng — đúng lỗi «gương sáng trùng chữ trắng» |
| 4 | Khung chat Sara dùng bộ `#0B1B2B / #12283C / #53D6BD / #F8F4EA` rất hài hoà nhưng chép tay | Không thể tái dùng, dễ lệch màu |

## 2. Nguyên tắc thi công

1. **Một nguồn màu**: Sara được đưa vào `AppColors`; mọi nơi khác alias về đó.
2. **Sàn tối ở tầng thư viện**, không phụ thuộc call-site: `minAlpha`, `darken()`, sheen dưới child.
3. **Đồng bộ bằng hạ tầng**: đổi tên hàm/import một lần cho mọi call-site, không sửa 160 chỗ bằng tay.
4. **Tắt gương = giao diện cũ nguyên vẹn** (mỗi widget đều có nhánh đặc).
5. **Không hy sinh luật GPU/pin** đã nghiệm thu.

## 3. Hạng mục đã làm

### 3.1 Lõi (`lib/core/theme/`)

- `app_colors.dart` — bảng Sara: `bgBase/glassDeep #06121E`, `surfaceElevated/glassSheet #0B1B2B`,
  `surfaceModal/glassCard #12283C`, `glassOceanMid #163148`, `jade #53D6BD`, `jadeSoft #8FE6D4`,
  `ivory #F8F4EA`, `gold #F4C95D`, `borderJade #4753D6BD`; `textPrimary` → ngà.
- `app_glass.dart` — viết lại: `AppGlassLayer`, `AppGlassTokens` (`minAlpha 0.84`,
  `maxAlpha 0.96`, `maxLuminance 0.06`, `darken`, `clampAlpha`, `specularSheen`),
  `AppleGlassSurface` (thêm `layer`, `glassBorder`), `AppGlassSheet`, `AppGlassDialog`,
  `AppleGlassAmbientBackdrop` (quầng ngọc bích), `AppleBentoCard`, `AppGlassPageBackdrop`.
- `glass_modal.dart` (mới) — `showAppGlassModalSheet<T>` (thay `showModalBottomSheet`),
  `showAppGlassDialog<T>`.
- `glass_scaffold_surface.dart` (mới) — `AppGlassDrawerSurface`, `AppGlassWorkspaceHeader`,
  `AppGlassOverlaySurface`, `AppGlassBubbleSurface`, `MiniPlayerGlassBackdrop`.
- `app_theme.dart` — `AppTheme.dark({bool glass})`: scheme/AppBar/Drawer/Card/BottomSheet/Dialog/
  SnackBar/Chip/Divider/Icon/TextSelection/Progress/Switch/FAB theo Sara khi bật.
- `localized_material.dart` — re-export `showAppGlassModalSheet`.

### 3.2 Điểm áp dụng

| Khu vực | Thay đổi |
| --- | --- |
| AppBar / BottomNav / Mode switch / Workspace header | `AppGlassLayer.bar`, viền jade qua `glassBorder` |
| Drawer Thư viện văn bản & âm thanh | `AppGlassDrawerSurface`, `Drawer(backgroundColor: transparent)` |
| ~160 bottom sheet | `showAppGlassModalSheet` (110 file), giữ `backgroundColor`/`shape` cho nhánh tắt |
| Sheet tự vẽ nền (`quick_audio`, `quick_library`, `library_add`, `cloud_picker`, `youglish`, `pdf_import_intent`, `voice_recitation`) | `AppleGlassSurface(layer: sheet)` |
| Tools overlay | `AppGlassOverlaySurface` |
| MiniPlayer | `MiniPlayerGlassBackdrop`, blur 22 khi gương + app hiển thị |
| Wordlist / Live caption / Sara bubble | `AppGlassBubbleSurface`, `AppColors.jade` thay xanh dương |
| Home (AI card, studio pills, 4 card Bento, nền aurora) | jade + `glassCard`, hết nền trắng mờ |
| Giọng đọc & engine / Nhà cung cấp AI / Quản lý Model AI / AI Chat | AppBar kính + `AppGlassPageBackdrop` |
| Mascot palette & chat Sara | alias token; palette thành kính thật |
| Bảng chọn hiệu ứng gương | xem trước nền đại dương + vầng ngọc, chữ mô tả đồng bộ mới |

### 3.3 i18n & tài liệu

- `tool/priority_native_pack.json`: đổi khoá `Hiệu ứng kính mờ Apple (Liquid Glass)` →
  `Hiệu ứng gương Sara (Liquid Glass)`, thêm mô tả mới; sinh lại
  `generated_priority_native_pack.dart` (4233 × 8 ngôn ngữ, `--check` OK).
- `README.md` / `README.vi.md`: refresh số liệu (`refresh_readme_stats.py --check` OK).
- `docs/project/PLAN.md` + `docs/adr/0064-unified-sara-jade-glass.md`.

## 4. Kiểm thử

`test/glass_sync_sara_jade_test.dart`:

- 3 nhóm: *một nguồn màu* · *chống gương sáng trùng chữ trắng* · *đồng bộ bề mặt* + *an toàn GPU*.
- Khẳng định token, alias Sara, `minAlpha/darken/clampAlpha`, không `foregroundDecoration`,
  sheen trước child, alpha mọi tầng ≥ 0.84.
- **Số học tương phản**: nền trắng tinh + kính 0.84 + chữ ngà ⇒ ≥ 7 : 1 (đo thực 8.3–10.9 : 1).
- Không còn `showModalBottomSheet` thô ngoài lớp hạ tầng.
- `ReadBottomDock`/`CollapsibleBottomControls`/`yt_player_screen` không `BackdropFilter`;
  MiniPlayer giữ guard `_isAppVisible`.

Cập nhật test cũ theo tên hàm mới: `test/read_mode/psrc_237_role_swap_test.dart`,
`test/read_mode/apple_hig_voice_engine_studio_test.dart`.

### 4.1 Vòng sửa lỗi biên dịch (2026-11-24, sau CI đầu tiên)

CI của PR #252 bắt 5 lỗi mà trình kiểm cú pháp (tree-sitter) không thấy —
chỉ `flutter analyze` mới phát hiện. Ghi lại đủ để không tái phạm:

| Lỗi | Nguyên nhân | Sửa |
|---|---|---|
| `No named parameter 'glassBorder'` + `Final field not initialized` | Field khai báo nhưng THIẾU trong danh sách tham số constructor | Thêm `this.glassBorder` |
| `No named parameter 'constraints'` | `voice_recitation_sheet` dùng `maxHeight: 0.85·screen` trước khi API có | Thêm field, áp vào CẢ hai nhánh |
| `Error when reading 'lib/features/core/theme/…'` | `mascot_palette` import thiếu một cấp `../` | `../../../core/theme/…` |
| `Method not found: material.showAppGlassModalSheet` | Hàm re-export qua `localized_material.dart`, KHÔNG thuộc thư viện `material` | Bỏ tiền tố `material.` |
| `No such file: ../../../../providers/…` | Import SAI ĐỘ SÂU có từ trước ở `mascot_chat_sheet` + `services/youtube_sheet` — chưa job nào biên dịch hai file này | Sửa về đúng cấp |

Kèm 3 hao hụt giao diện do đổi `Container` → `AppleGlassSurface` (thuộc tính
không tồn tại trên widget mới nên bị rơi âm thầm): `minHeight: 78` của bong
bóng phụ đề, `height: 0.75·screen` của `cloud_picker_sheet`, `width:
double.infinity` của header không gian làm việc. Đã khôi phục đủ.

`AppGlassDrawerSurface` chuyển sang bọc `Material` — `ListTile` có
`selectedTileColor` nằm dưới một lớp `ColoredBox` ở giữa sẽ ném
*"ListTile needs a Material widget ancestor"* (job `listen_queue_widget_test`).

### 4.2 Máy bắt mới (chống tái phát không cần Flutter SDK)

- **`tool/dart_glass_lint.py`** — 984 file `lib/`, 13 lớp theme, 0 lỗi:
  import tương đối trỏ hộp không tồn tại · tham số named không có trong
  constructor · dùng token theme mà thiếu import.
- **`scripts/check_commit_ready.py`** — gom lint trên + `refresh_readme_stats
  --check` + `generate_priority_native_pack --check` thành một cửa duy nhất
  (`--fix` tự sửa tài liệu). Dùng được làm pre-commit hook.

### 4.3 Đợt bổ sung: màn còn "mù" với công tắc + hộp thoại

Owner nhắc lại «nhiều chỗ chưa được áp dụng» — rà lại thì đúng: **5 màn
nội dung** đặt `backgroundColor` hex cứng cho cả `Scaffold` lẫn `AppBar` nên
bật gương cũng không thấy gì, và **toàn bộ hộp thoại** nằm ngoài hệ thống
(`showAppGlassDialog` có sẵn nhưng **0 call-site**).

| Màn | Trước | Sau |
|---|---|---|
| Công cụ media | `0xFF0D1520` / `surfaceModal` | backdrop + AppBar kính, nền phân nhánh |
| Phiên Cabin đã lưu | `0xFF0A0E21` / `0xFF141A32` | backdrop + AppBar kính |
| Từ điển | `_bg` đặc / `0xFF0B1120` | backdrop + AppBar kính, nền phân nhánh |
| Thuộc lòng (Active recall) | `bgBase` đặc / `surfaceElevated` | backdrop + AppBar kính |
| AI Chat | `bgBase` đặc | backdrop + nền phân nhánh |

**Hộp thoại** — `showAppGlassDialog` viết lại:
- Tắt gương ⇒ `showDialog` nguyên bản (không đổi hành vi).
- Bật gương ⇒ hộp thoại dùng **thẻ kính đặc Sara** (`glassCard` + viền
  `borderJade`, bỏ đổ bóng). Cố ý KHÔNG dùng nền trong suốt: `AlertDialog`
  tự vẽ `Material`; nếu transparent mà không có kính ở dưới thì hộp thoại
  **vô hình** — đây là bẫy của bản cũ (đặt transparent nhưng không bọc gì).
- Re-export qua `localized_material.dart` ⇒ **7 file** chỉ đổi tên hàm
  (`showDialog` → `showAppGlassDialog`), 5 dialog nền hex `0xFF1E293B` /
  `0xFF1A2235` / `0xFF131D2A` chuyển sang `AppColors.glassCard`.
- 2 file giữ `showDialog` vì truyền tham số `showAppGlassDialog` không có
  (`traversalEdgeBehavior`, …) — ghi lại để lần sau khỏi thắc mắc.

**Công cụ**: `tool/wrap_glass_body.py` bọc đối số `body:` bằng khớp ngoặc
thật (xử lý được cả `body: cond ? A() : B()` — ternary từng làm script bản
đầu cắt sai và gây lỗi cú pháp).

### 4.4 Đợt 3: dẹp nốt nền chép tay + menu ngữ cảnh

Sau #254, rà lại toàn bộ thì còn 3 loại "lệch tông" nữa:

1. **16 trong 156 bảng trượt** còn `backgroundColor: const Color(0x…)`:
   - 12 chỗ là `#12283C` — **đúng bằng** `surfaceModal`, chỉ là chép tay
     nên có thể lệch nếu token đổi;
   - 4 chỗ lệch tông thật: `#161B22` ×2 (YouTube), `#1A2235`
     (yt_tab_audio), `#111827` (web_reader).
   Nay **100 % bảng trượt** dùng token; đã thêm test quét 6 dòng quanh mỗi
   `showAppGlassModalSheet` để không tái phát.

2. **`PopupMenu` (menu ngữ cảnh) chưa hề có theme** ⇒ dùng nền mặc định của
   Material, lệch hẳn bảng Sara. Thêm `popupMenuTheme`:
   `glassCard` + `surfaceTintColor` trong suốt + viền ngọc bích khi bật gương.

3. **`live_cabin_screen`** (phiên Cabin trực tiếp) là màn lớn duy nhất còn
   ghim `#0A0E21` / `#141A32` cho Scaffold + AppBar — nay đã phân nhánh theo
   công tắc, AppBar kính, body có nền thủy triều.

**Hai chỗ cố ý KHÔNG làm kính**: panel trong `video_library_screen` và
`video_player_screen` nằm cạnh platform view của trình phát video — blur ở đây
sẽ gây lỗi EGL như `yt_player_screen`. Chỉ chuẩn hoá màu `#111827` →
`surfaceElevated`.

### 4.5 Đợt 4: tooltip — bẫy "nền sáng + chữ trắng" còn sót

`ThemeData` **không có `tooltipTheme`** ⇒ toàn bộ **324 chỗ** dùng
`tooltip:` (và 45 `Tooltip` widget) lấy mặc định của Material: nền xám **sáng**
với chữ trắng — đúng nguyên văn cái owner muốn dẹp («gương sáng trùng chữ
trắng»), chỉ là ở kích thước nhỏ nên dễ bỏ qua.

Thêm `tooltipTheme`:
- nền `AppColors.glassCard` (bề mặt **đặc**, không blur — tooltip hiện ở lớp
  overlay trên cùng, blur ở đây vừa tốn GPU vừa dễ chồng lên platform view);
- viền `borderJade` khi bật gương, `borderStrong` khi tắt;
- chữ `ivory` 12px ⇒ tương phản 8.3 : 1.

**Ghi chú phạm vi**: còn 26 màn đặt `backgroundColor: AppColors.bgBase` mà
chưa có `AppGlassPageBackdrop`. Chúng **đã đúng bảng Sara** (không lệch tông,
không phải «mù với công tắc») — chỉ thiếu lớp ánh thủy triều. Đây là bóng bẩy
thuần túy, không phải lỗi; để dành cho đợt sau nếu owner muốn.

## 5. Không làm (ngoài phạm vi)

- Không blur trong từng dòng danh sách dày (giữ luật GPU).
- Không đổi API công khai `AppGlassSettings` (khoá `ui_liquid_glass_enabled` giữ nguyên).
- Không đổi mặc định: công tắc vẫn **TẮT** sau khi cài mới.

## 6. Nghiệm thu trên máy thật

1. Bật «Hiệu ứng gương Sara» trong *Tùy chỉnh giao diện shell*.
2. Kiểm: AppBar, BottomNav, mode switch, 2 drawer, mở 5–7 bảng trượt bất kỳ, Tools overlay,
   MiniPlayer, bong bóng Sara/wordlist/phụ đề, trang Giọng đọc & engine, AI Chat.
3. Mở một PDF nền trắng rồi mở sheet/AppBar ⇒ chữ phải sạch, không sương.
4. Bật «Giảm chuyển động/độ trong suốt» của hệ điều hành ⇒ mọi bề mặt trở về đặc.
5. Máy GPU Mali/Adreno: cuộn tab Đọc (ReadBottomDock) không khối đen; phát YouTube không nhấp nháy.

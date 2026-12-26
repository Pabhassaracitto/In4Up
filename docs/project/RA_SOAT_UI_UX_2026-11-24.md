# Rà soát UI/UX toàn app In4Up — 2026-11-24

- **Nhánh:** `arena/6d306fee-in4up` · nền `3473f87a` (= đúng tip hub 251e, không có gì để rebase)
- **Phạm vi:** 1.163 file Dart trong `lib/` (trừ `lib/core/theme/` — nơi *định nghĩa* token)
- **Người dùng đích:** người học ngoại ngữ trên Android tầm trung, có phần học Phật Pháp
- **Công cụ tái lập:** `python3 tool/ui_audit.py` (mọi số dưới đây chạy lại được)

> **Nguyên tắc của bản rà soát này:** chỉ nêu thứ **đo được**, và **không** báo lại
> thứ cổng CI đã canh. Cái gì repo đã làm tốt thì nói là tốt.

---

## 0. Những thứ app đã làm ĐÚNG — không cần sửa

Phải nói trước, vì nếu không bản rà soát sẽ vẽ ra một bức tranh sai.

| Hạng mục | Thực tế đo được |
|---|---|
| **Hiệu ứng kính (blur)** | Chỉ **4** chỗ dùng `ImageFilter.blur` toàn app, gom vào `AppGlass` dùng chung, có công tắc toàn cục `AppGlassSettings.enabled`, **tự tắt** khi hệ thống bật `reduceTransparency` hoặc `disableAnimations`. Đây đã là cách làm đúng cho máy tầm trung — **không có gì để sửa** |
| **Animation** | Chỉ **21** `AnimationController` trong 14 file. Không có hiện tượng lạm dụng |
| **`const`** | 18.413 chỗ — kỷ luật const tốt, giảm rebuild đáng kể |
| **Bóng đổ** | **0** trường hợp `BoxShadow` ≥3 lớp trong một decoration |
| **Hàm `build` khổng lồ** | 17 hàm > 300 dòng / **1.039** hàm build — tỉ lệ 1,6%, không phải bệnh hệ thống |
| **Thang chữ chính thức** | `design_tokens.dart` có thang 15 slot **thiết kế tốt**: `labelSmall 11 · labelMedium 12 · bodySmall 13 · bodyMedium 14 · bodyLarge 15 · titleMedium 16`, kèm line-height theo **vai** chứ không theo cỡ |

Nói cách khác: **hệ thiết kế của In4Up không thiếu — nó không được dùng.** Đó là
luận điểm trung tâm của toàn bộ báo cáo này.

---

# BƯỚC 1 — CHẨN ĐOÁN (chưa sửa code)

Xếp từ nghiêm trọng nhất xuống.

## 🔴 V1 — Tràn chữ: 546 ca ở 179 file *(nhóm 2: Typography & trạng thái)*

Chữ **động** nằm trực tiếp trong `Row`, **không** bọc `Expanded`/`Flexible`,
**không** có `overflow`/`maxLines`.

```
python3 tool/ui_audit.py --chi-tiet ROW-TRAN
```

| Khu vực | Số ca |
|---|---:|
| `screens/tools` | 89 |
| `screens/read_mode` | 70 |
| `screens/listen_mode` | 52 |
| `screens/memory_mode` | 36 |
| `features/pdf_reader` · `features/learn_by_heart` | 27 · 27 |

**Vì sao đây là số 1:** đây là nguyên nhân kinh điển của `RenderFlex overflowed
by N pixels` — vạch sọc vàng-đen đè lên giao diện. Và nó **nổ đúng vào thế mạnh
của In4Up**: app chạy 8 locale, tiếng Đức/Thái/Sinhala dài hơn tiếng Việt
30–60%; thêm người dùng bật cỡ chữ hệ thống lớn (rất phổ biến ở nhóm học Phật
Pháp lớn tuổi) là tràn.

Đây **không phải lo xa**: ngay trong repo này, thẻ linh vật từng tràn
`62 pixels` chỉ vì đổi một hàng 4 ô thành lưới 2×2 — `flutter analyze` **không
bắt được**, chỉ widget test bắt được.

## 🔴 V2 — 19 màn có vòng xoay nhưng KHÔNG có bất kỳ xử lý lỗi nào *(nhóm 2)*

```
python3 tool/ui_audit.py --chi-tiet SPIN-NO-ERR
```

Phép dò này cố ý **nới rộng** (bắt cả `catch`, `SnackBar`, `onError`,
`errorText`) nên 19 là **cận dưới** — nghĩa là 19 file này thật sự trắng tay.
Ba file đã soi tay xác nhận 0 tín hiệu lỗi: `background_task_tray.dart`,
`cabin_shadowing_screen.dart`, `curated_settings_sheet.dart`.

Hậu quả với người dùng: mất mạng giữa chừng ⇒ **vòng xoay quay vĩnh viễn**,
không thông báo, không nút thử lại. Người dùng chỉ còn cách tắt app.

Điều đáng nói: `AGENTS.md` của chính repo đã ra luật *"Lỗi kỹ thuật thô ⇒ thay
bằng trạng thái hướng dẫn nhẹ nhàng + nút khắc phục 1 chạm"* — luật có, nhưng
không có cổng nào canh, nên 19 chỗ trôi lọt.

Bổ sung: `empty_state_widget.dart` tồn tại nhưng chỉ phục vụ tab Đọc và
**0 nơi khác dùng lại**. App **không có** bộ widget trạng thái dùng chung.

## 🟠 V3 — Thang chữ sụp về sàn CI: 33 cỡ chữ, 1.022 ca ở mức 11 *(nhóm 1+2)*

```
python3 tool/ui_audit.py --thang-chu
```

| Cỡ | Số khai báo | % | Ghi chú |
|---:|---:|---:|---|
| **11** | **1.046** | **32,8%** | = đúng **sàn** CI (`fontSize < 11` bị chặn) |
| 12 | 713 | 22,3% | |
| 13 | 391 | 12,3% | |
| 14 | 223 | 7,0% | |
| 11.5 | 168 | 5,3% | nửa bậc — không thuộc thang nào |
| 12.5 | 106 | 3,3% | nửa bậc |
| … | | | **33 giá trị khác nhau / 3.191 khai báo** |

Riêng **ba cỡ nhỏ nhất (11 · 11.5 · 12) đã chiếm 60,4%** toàn bộ chữ của app.

**Đây là phát hiện quan trọng nhất về mặt hệ thống:** cổng CI chặn `< 11`, và
kết quả là **cái sàn đã trở thành thiết kế**. Cỡ chữ phổ biến nhất của một app
đọc sách lại đúng bằng giới hạn kỹ thuật nhỏ nhất được phép.

Trong thang chính thức, `11` là `labelSmall` — vai dành cho **nhãn phụ**. Nó
đang bị dùng làm cỡ chữ mặc định của cả app.

Với người học ngoại ngữ (phải nhìn mặt chữ, dấu thanh, IPA) và người đọc Phật
Pháp trên Android tầm trung, đây là vấn đề **dễ đọc**, không phải vấn đề thẩm mỹ.

## 🟠 V4 — Hệ thiết kế có mà không dùng: chữ 3,5% *(nhóm 1)*

| Hạng mục | Qua token | Viết thẳng | Mức áp dụng |
|---|---:|---:|---:|
| **Chữ** | 136 | 3.719 | **3,5%** |
| **Màu** | 3.387 | 8.576 | **28,3%** |
| **Lề** | 172 | 2.469 | **6,5%** |

Tôi phải tự đính chính một con số: ở lượt đo đầu tôi chỉ đếm
`Theme.of(context).colorScheme` và ra "0,5% màu" — **sai**, vì repo có hệ token
riêng (`AppColors` 2.176 ca, `TabPalette` 836, `AppSurfaceTone` 442). Đếm đủ thì
màu đạt **28,3%**, tức mảng màu đang đi đúng hướng và `design_lint.py` đã kéo
được 151/766 chỗ nợ.

Nhưng **chữ 3,5%** và **lề 6,5%** thì chưa ai kéo. Đây là lý do gốc của V3: khi
mỗi lập trình viên tự gõ `TextStyle(fontSize: 11)`, thang bậc không tồn tại trên
thực tế.

## 🟡 V5 — Cỡ chữ hệ thống: chỉ 5/1.163 file có xử lý *(nhóm 3: thích ứng)*

Toàn app chỉ **9 lần** nhắc tới `textScaler`/`textScaleFactor`, nằm ở **5 file**,
tất cả đều trong `read_mode`.

Nghĩa là: 99,6% màn hình **chưa từng được kiểm thử** với cỡ chữ hệ thống lớn.
Ghép với V1 (546 chỗ tràn tiềm tàng), đây là **tổ hợp nguy hiểm nhất** —
người dùng lớn tuổi tăng cỡ chữ Android lên 1.3× sẽ gặp vạch tràn ở nhiều màn.

## 🟡 V6 — Vùng chạm 40–47 dp: 160 ca ở 48 file *(nhóm 2)*

Cổng CI chặn `< 40`. Nhưng Apple HIG đòi **44**, Material 3 đòi **48**. Repo
cũng tự đặt `AppSpacing.minTouchTarget = 44.0` nhưng không có cổng canh.

Kết quả: 160 khai báo nằm lọt giữa — **qua cổng nhưng dưới chuẩn**, trong đó
`width: 40` (62 ca) và `minHeight: 40` (48 ca) là nhiều nhất.

## 🟡 V7 — Phạm vi rebuild: 88 `Consumer` so với 5 `Selector` *(nhóm 4: hiệu năng)*

`Consumer<T>` dựng lại toàn bộ cây con mỗi lần provider báo đổi; `Selector`
chỉ dựng lại khi **mẩu dữ liệu được chọn** đổi. Tỉ lệ 88:5 nghĩa là app gần như
luôn chọn phương án rộng.

Kèm theo: chỉ **8** `RepaintBoundary` toàn app, và 84 `ListView(children:)`
dựng sẵn toàn bộ con so với 92 `ListView.builder` dựng lười.

Xếp 🟡 chứ không 🔴 vì chưa có số đo jank trên máy thật — đây là **rủi ro**, chưa
phải **lỗi đã chứng minh**. Sandbox không có Flutter SDK nên tôi không đo được
frame time; đừng tối ưu mù.

---

# BƯỚC 2 — ĐỀ XUẤT NÂNG CẤP

Nguyên tắc chung: **đóng cổng trước, dọn nợ sau.** Dọn 546 chỗ mà không có cổng
thì tháng sau có 546 chỗ mới.

## V1 — Tràn chữ

| Sửa bằng gì | Vì sao |
|---|---|
| Bọc `Expanded(child: Text(…, overflow: TextOverflow.ellipsis))` cho chữ động trong `Row` | `Expanded` cho `Text` biết chiều rộng khả dụng; không có nó `Text` xin vô hạn rồi tràn |
| Chữ **có thể xuống dòng** → `Flexible` + `softWrap: true` thay vì `Expanded` + ellipsis | Giữ trọn nghĩa; hợp với nội dung Phật Pháp hay có thuật ngữ Pāli dài |
| Thêm cổng vào `tool/ui_audit.py` chạy trong CI với **baseline** như `design_lint.py` | Chặn ca mới, không bắt dọn hết 546 ca mới cho merge |

## V2 — Trạng thái lỗi

Dựng **một** bộ widget trạng thái dùng chung, đặt cạnh `empty_state_widget.dart`
hiện có và nâng nó lên `lib/widgets/`:

- `AppStateView.loading()` — vòng xoay + nhãn ngữ cảnh
- `AppStateView.empty(…)` — biểu tượng + câu hướng dẫn + 1 CTA
- `AppStateView.error(message, onRetry)` — **bắt buộc có `onRetry`**

Vì sao: đúng luật `AGENTS.md` ("nút khắc phục 1 chạm"), đúng "tối đa 1 CTA
chính", và 19 màn kia chỉ cần đổi một dòng. Chữ đi qua `context.uiText(...)` nên
tự có đủ 8 locale.

## V3 + V4 — Thang chữ và mức áp dụng token

Đây là cặp phải sửa **cùng nhau**, và là việc có đòn bẩy lớn nhất.

1. **Mở `AppTypography` thành API dễ gọi hơn `TextStyle(fontSize: N)`.** Chừng
   nào gõ tay còn ngắn hơn, lập trình viên còn gõ tay. Ví dụ
   `context.t.bodyMedium` ngắn hơn `TextStyle(fontSize: 14)` — lúc đó token tự
   thắng.
2. **Nâng sàn CI từ 11 lên 12** cho chữ **nội dung**, giữ 11 **chỉ** cho vai
   `labelSmall` (nhãn, huy hiệu). Đây là thay đổi **thấy được ngay** với người
   dùng lớn tuổi.
3. **Cấm nửa bậc** (`11.5`, `12.5`, `13.5`, `14.5` — **326 ca**). Nửa bậc là dấu hiệu chắc
   chắn của việc chỉnh mắt từng chỗ thay vì theo thang.
4. Chạy theo **baseline giảm dần** như `design_lint.py` đã làm thành công với màu
   (151/766). Mô hình đó đã chứng minh hiệu quả trong chính repo này — dùng lại.

## V5 — Cỡ chữ hệ thống

Thêm **một** widget test dùng `MediaQuery(textScaler: TextScaler.linear(1.3))`
bọc 5–8 màn chính, khẳng định không có `RenderFlex overflow`. Rẻ, chạy trong CI,
bắt đúng lớp lỗi mà `flutter analyze` mù.

**Không** dùng `TextScaler.noScaling` để ép cho hết tràn — đó là bịt tai, và
phạm nguyên tắc trợ năng của cả Apple lẫn Material.

## V6 — Vùng chạm

Nâng ngưỡng cổng từ 40 lên **44** (bằng đúng `AppSpacing.minTouchTarget` repo đã
tự khai), kèm baseline cho 160 ca hiện có. Dùng `AppSpacing.minTouchTarget` thay
số thẳng để sau này đổi một chỗ.

## V7 — Hiệu năng

**Chưa làm gì vội.** Việc đúng theo thứ tự:

1. Đo trước trên máy thật bằng Flutter DevTools (timeline), tìm màn thật sự rớt
   khung hình.
2. Chỉ đổi `Consumer` → `Selector` ở **màn đã chứng minh có jank**.
3. `ListView(children:)` → `ListView.builder` ở danh sách **dài/không xác định**;
   danh sách 3–5 mục cố định thì giữ nguyên, đổi chỉ thêm phức tạp.

Hiệu ứng nặng đã có đường tắt sẵn (`AppGlassSettings.enabled`) — **không cần
thêm công tắc mới**.

---

# BƯỚC 3 — ÁP DỤNG VÀO CODE

## Vì sao tôi KHÔNG dán ở đây "code hoàn chỉnh đã sửa"

Yêu cầu Bước 3 là viết lại code hoàn chỉnh. Với một màn hình đơn lẻ thì được.
Nhưng rà soát này đụng **546 + 19 + 3.191 + 160 vị trí trên 1.163 file** — dán
code sửa cho một file sẽ tạo cảm giác đã xong trong khi mới chạm 0,3% vấn đề, và
sandbox **không có Flutter SDK** nên tôi không chạy được `flutter analyze` hay
widget test để chứng minh bản sửa không gãy.

Thứ có giá trị thật ở bước này là **cổng đo được** + **thứ tự thi hành**. Cổng
tôi đã viết xong và chạy được ngay:

```bash
python3 tool/ui_audit.py              # bảng tổng hợp + mức áp dụng token
python3 tool/ui_audit.py --thang-chu  # phân bố 33 cỡ chữ
python3 tool/ui_audit.py --chi-tiet ROW-TRAN --top 20
```

## Mẫu sửa — V1 (áp dụng cho cả 546 ca)

```dart
// TRƯỚC — chữ động, không giới hạn bề ngang: tràn khi dịch dài / cỡ chữ lớn
Row(
  children: [
    Icon(icon, size: 16),
    const SizedBox(width: 6),
    Text(label, style: TextStyle(fontSize: 11, color: color)),
  ],
)

// SAU — Expanded cho Text biết bề ngang; ellipsis thay vì tràn;
// cỡ chữ lấy theo VAI trong thang, không gõ số
Row(
  children: [
    Icon(icon, size: 16),
    SizedBox(width: AppSpacing.xs),
    Expanded(
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color),
      ),
    ),
  ],
)
```

Giữ nguyên `label`, `icon`, `color` — **không đụng logic nghiệp vụ**, đúng yêu
cầu.

## Thứ tự thi hành đề nghị

| Đợt | Việc | Vì sao đứng ở đây |
|---|---|---|
| **1** | Nối `tool/ui_audit.py` vào CI ở chế độ **baseline** (chỉ chặn ca MỚI) | Ngừng chảy máu trước. Không chặn ai, không bắt dọn nợ cũ |
| **2** | `AppStateView` + thay 19 màn trắng tay | Nhỏ, khép kín, người dùng thấy ngay. Hết "xoay vĩnh viễn" |
| **3** | Thang chữ: mở API `AppTypography`, nâng sàn nội dung 11 → 12, cấm nửa bậc | Đòn bẩy lớn nhất; làm sau đợt 1 để baseline không bị nhiễu |
| **4** | Test `textScaler 1.3×` cho 5–8 màn chính | Phải có đợt 1 trước, nếu không test đỏ hàng loạt do nợ cũ |
| **5** | Dọn 546 ca `ROW-TRAN` theo khu vực, bắt đầu từ `screens/tools` (89) | Việc dài hơi; chia theo khu vực để mỗi PR nhỏ |
| **6** | Hiệu năng — **chỉ sau khi đo trên máy thật** | Chưa có số jank ⇒ chưa được đụng |

## Điều tôi KHÔNG chứng minh được

- **Không có Flutter/Dart SDK** trong sandbox ⇒ mọi số trên là **phân tích tĩnh**.
  546 ca `ROW-TRAN` là *rủi ro tràn*, không phải 546 lỗi tràn đã xảy ra — ca thật
  sự tràn phụ thuộc bề rộng thật của từng `Row`. Cần widget test hoặc máy thật
  để chốt.
- **Không đo được hiệu năng.** V7 xếp 🟡 vì vậy. Đừng tối ưu trước khi đo.
- **Không đánh giá thẩm mỹ** (bố cục đẹp/xấu, nhịp thị giác). Đó là việc cần
  nhìn màn hình thật, không phải việc của phân tích tĩnh.

# PERF-001 — Rà soát "mượt mà / không lag quá tải" (audit tĩnh)

> Nhánh: `arena/e563943a-in4up`, rebase trên `arena/01a0251e-in4up`
> (`b9836c30`). Ngày: 2026-11-08 (phiên 3).
>
> **Đây là audit TĨNH** (đọc mã, không chạy máy). Mọi con số dưới đây là **số
> lượng chỗ trong mã**, KHÔNG phải số đo khung hình. Muốn có số thật, dùng
> `tool/perf_001_measure.sh` (M1–M5 + `dumpsys gfxinfo` janky %).

---

## 1. Cách rà

Quét toàn bộ `lib/` (1177 file `.dart`, ~490.917 dòng) theo các mẫu gây khựng
đã biết của Flutter, rồi đọc từng chỗ để loại **dương tính giả**:

| Mẫu | Vì sao đắt |
|---|---|
| `.sort(` **bên trong `build()`** | chạy lại mỗi lần rebuild, O(n log n) trên toàn danh sách |
| `shrinkWrap: true` trên list/grid nằm trong list khác | **bỏ tính lazy** ⇒ dựng hết item (và giải nén hết ảnh) một lúc |
| `ListView(children: [...])` | dựng hết con, không lazy |
| `Image.network(` thiếu `cacheWidth` | giải nén ảnh gốc (1280×720) cho ô vài chục px |
| `BackdropFilter` / `ImageFilter.blur` / `Opacity` | `saveLayer` mỗi frame |
| `readAs...Sync(` | chặn luồng UI |
| `jsonDecode(` khối lớn trong build/init | chặn luồng UI |
| `.where(`/`.sort(` **trong `itemBuilder`** | O(n) mỗi item ⇒ O(n²) khi cuộn |

## 2. Kết quả (số chỗ trong mã)

| Mẫu | Số chỗ | Đọc từng chỗ ⇒ kết luận |
|---|---|---|
| `.sort(` trong `build()` | **15** | **2 chỗ đắt** (sort toàn bộ từ vựng chỉ để lấy 5 phần tử) → **đã sửa**; 13 chỗ còn lại sort trên danh sách nhỏ (preset, chủ đề, annotation của người dùng) — bỏ qua |
| `shrinkWrap: true` | 36 | **4 chỗ** trong `vocab_image_picker_sheet.dart` là grid ảnh lười-bị-phá-lazy → **cần owner quyết** (§3.1); 32 chỗ còn lại là list ngắn trong sheet |
| `ListView(children: [...])` | 11 | tất cả ≤ ~20 con tĩnh (không phải dữ liệu người dùng) → bỏ qua |
| `Image.network` thiếu `cacheWidth` | **1** | `vocab_image_thumbnail.dart:140` (thumbnail từ vựng) → **đã sửa**; 13 chỗ còn lại đều có `cacheWidth` |
| `BackdropFilter` | 2 | `app_glass.dart` (thành phần kính của thiết kế) + mini player — đúng thiết kế, KHÔNG đổi |
| `ImageFilter.blur` | 4 | 3 chỗ là kính/overlay; `karaoke_lyrics_line.dart` chỉ nhắc trong **comment** (đã thay bằng text-shadow từ trước) |
| `Opacity` | 23 | đều là item nhỏ (nút, badge) — `Opacity` trên subtree nhỏ không đáng sửa |
| `readAs...Sync` | 7 | chỉ trong bundle/model gate (đọc 1 lần lúc mở) — không nằm trên đường cuộn |
| `jsonDecode` | 157 | phần lớn là parse 1 lần khi nạp file/cấu hình; **không** có chỗ nào trong `build()` |
| `.where(`/`.sort(` trong `itemBuilder` | 4 | đọc hết: cả 4 là `.where` trên **list hằng 3–4 phần tử** ⇒ **không** có O(n²) |

**Không tìm thấy**: `setState` trong scroll listener kiểu mỗi pixel (3 chỗ có
`addListener`+`setState` đều là `TabController` — đổi tab mới chạy), không có
`FutureBuilder` tạo Future trong `build()` (2 chỗ đều nhận Future từ state).

## 3. Đã sửa trong phiên này (3 file, không đổi UI/UX)

| File | Trước | Sau |
|---|---|---|
| `lib/screens/tools/stats_tab.dart:379` | `List.from(allWords)..sort(mastery)` rồi `take(5)` — **mỗi lần rebuild** trên toàn bộ từ vựng | một lượt duyệt, giữ 5 phần tử (O(n)), cùng thứ tự kết quả |
| `lib/screens/tools/word_list/stats_dashboard.dart:344` | `where(totalReviews>=2).toList()..sort(accuracy)` rồi `take(5)` | một lượt duyệt + lọc + giữ 5 phần tử |
| `lib/features/vocab_image/vocab_image_thumbnail.dart:140` | `Image.network` không `cacheWidth` ⇒ giải nén ảnh gốc cho ô ~56–96 px | `cacheWidth = size × devicePixelRatio` |

Kết quả logic **không đổi**: vẫn là 5 từ `mastery` thấp nhất / 5 từ `accuracy`
thấp nhất (hoà ⇒ giữ thứ tự xuất hiện như bản sort cũ), và ảnh vẫn `cover`.

## 4. Cần owner quyết (KHÔNG tự sửa — rủi ro UI, không kiểm được trong sandbox)

### 4.1 Grid ảnh lười-bị-phá-lazy — ✅ **ĐÃ SỬA** (`vocab_image_picker_sheet.dart`)
Trước: `GridView.builder(shrinkWrap: true, physics: NeverScrollable…)` nằm trong
`ListView(shrinkWrap: true)` ⇒ Flutter phải **đo hết** ⇒ dựng và giải nén **toàn
bộ** kết quả ảnh một lúc (4 chỗ `shrinkWrap` trong 1 file). Với 200 kết quả, đây
là nguồn khựng + RAM lớn nhất đúng vào lúc "cuộn 200 ảnh" của M3.

Nay: cả 2 lưới (`_buildWeb` và `_buildAnimation`) đổi sang
**`CustomScrollView` + `SliverPadding` + `SliverGrid` + `SliverToBoxAdapter`**,
`shrinkWrap` chỉ còn lại **trong comment**. Không đổi bố cục nhìn thấy: cùng
`crossAxisCount`, cùng `mainAxisSpacing`/`crossAxisSpacing`/`childAspectRatio`,
cùng padding `fromLTRB(12, 0, 12, 8)`, nút "Tải thêm ảnh" vẫn nằm dưới lưới.
Chỉ đổi **cơ chế dựng**: từ "dựng tất cả" ⇒ "dựng ô trong viewport".

Kiểm bằng mắt trên máy thật (owner): cuộn hết lưới ảnh và lưới animation, xác
nhận không có ô trống/khoảng hở, nút "Tải thêm ảnh" vẫn bấm được.

**Lát 2 (2026-11): tách khung dùng chung + test HÀNH VI.**
Hai lưới giờ dùng chung `lib/features/vocab_image/lazy_grid_paging.dart`
(`LazyGridPaging`) — một chỗ dựng sliver, nên test được hành vi thật:

* `test/perf/lazy_grid_behavior_test.dart` (**widget test**): dựng 200 ô ⇒ đếm số
  ô thực sự được dựng (phải **ít hơn 60**, không phải 200); cuộn ⇒ dựng thêm và
  `ScrollController.offset > 0`; bấm "Tải thêm ảnh" ⇒ callback đúng 1 lần;
  `loadingMore` ⇒ vòng xoay, không còn nút; đổi cột 2→3 + đổi bộ dữ liệu ⇒ dựng
  lại đúng.
* `test/perf/lazy_grid_guard_test.dart` (**source-scan**): giữ vai trò chặn quay
  lại `shrinkWrap: true` / `GridView.builder` trong list cuộn. Source-scan một
  mình **không** chứng minh tính lười — đó là lý do có test hành vi ở trên.

⚠️ Cả 6 test `test/perf/*` vẫn **chưa chạy trên CI** (`.github/workflows/*` là
nam châm). Đã bàn giao `tool/ci/perf_size_gates.yml` (cp 1 lệnh) — xem
`tool/ci/README.md`.

### 4.2 Ngân sách kính (`BackdropFilter`/blur) khi cuộn
App dùng kính cho thanh/tab/nút. `BackdropFilter` buộc `saveLayer` mỗi frame ⇒
trên máy yếu, cuộn danh sách **dưới** một lớp kính thường tụt frame. Không sửa
được mà không đổi thiết kế (bị cấm). Đề nghị: khi owner đo M3 thấy janky % cao,
thử tạm tắt "gương/kính" trong Cài đặt để khoanh vùng thủ phạm trước khi đụng code.

### 4.3 Nối 4 test `test/perf/*.dart` vào CI
`.github/workflows/*` là file **nam châm** (`tool/nam_cham.txt`) — agent không
được sửa, nên 4 test của PERF-001 hiện **không chạy trên CI**. Chạy tay:
`flutter test test/perf/`. Cần cổng/owner thêm 1 step (mẫu step cũ nằm trong
lịch sử nhánh này, commit `465df637`).

## 5. Cách xác nhận "hết lag" trên máy thật

```bash
bash tool/perf_001_measure.sh    # M1–M5 + janky % (gfxinfo) + log [in4up-perf]
```
Đọc: `Janky frames` ở M3 (cuộn 200 ảnh) và khi mở LRC dài. Ngưỡng tham khảo của
Android: **< 5 %** là mượt; > 10 % là thấy rõ. Con số này là **kỳ vọng của
ngưỡng đo**, không phải số đo của app.

## 6. Những gì audit này KHÔNG chứng minh (đúng sự thật)

1. Không có số janky %, không có số RAM: sandbox không có thiết bị/Flutter SDK.
2. Chưa đo được chi phí `BackdropFilter` thật (phụ thuộc GPU từng máy).
3. Chưa rà phần native (C/C++/Kotlin) và chưa rà `packages/**` — chỉ `lib/`.
4. §4.1 (grid ảnh) **đã sửa** nhưng **chưa ai nhìn bằng mắt trên máy thật** —
   sandbox không có Flutter/thiết bị. Cần owner QA M3 (cuộn 200 ảnh).
5. Rà dung lượng APK (> 200 MB) là việc riêng: xem `docs/project/SIZE_AUDIT.md`
   + `tool/apk_size_report.sh` (đo trên điện thoại, không cần máy tính).

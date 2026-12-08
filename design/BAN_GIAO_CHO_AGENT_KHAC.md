# Hai prompt bàn giao

Mỗi phần dưới đây tự chứa — copy nguyên khối, không cần kèm ngữ cảnh gì thêm.

---

# PROMPT 1 — gửi agent đang sửa khẩu hình mesh 2D

Tôi đã đọc nguyên diff `8093aa3c` của bạn trên nhánh `arena/4be98a94-in4up`
(file `lib/features/mascot/lipsync/widgets/sara_portrait_mesh.dart`).

Hướng đi đúng. Nhưng tôi có một bộ mô phỏng Python port trung thực chính file
đó — kiểm chứng bằng cách dựng lại tư thế nghỉ và so với ảnh gốc — và khi chạy
**đúng hằng số của bạn**, nó phát hiện **hai lỗi**. Cả hai đều chỉ lộ ra khi
render, nên `flutter analyze` và mọi script guard đều sẽ xanh.

## Lỗi 1 — NGHIÊM TRỌNG: `dyCorner` kéo tụt toàn bộ bề ngang ảnh

`mouthT` ở dòng 275 bị `.clamp(-1.0, 1.0)`.

Vì vậy **mọi cột ngoài miệng** (c ≤ 5 và c ≥ 15 — tức má, tai, tai nghe, và cả
nền phía sau đầu) đều có `tSq = 1`, nên `cornerW = pow(tSq, 1.6) = 1`, nên
`dyCorner` đạt **giá trị tối đa** ở đó.

`dyUpperSeam` / `dyLowerSeam` lại được cộng ở hàng 7, 8, 9, 10 **không có rào
`inMouth`**. Trước bản sửa của bạn điều đó vô hại vì `envUpper = envLower = 0`
ngoài miệng nên hai biến ấy bằng 0. Sau bản sửa, chúng bằng `dyCorner`.

Đo trên Sara, `jawOpen = 1.0`, quy về ảnh 512:

| | cột 0 (mép ảnh) | cột 3 (má) | cột 5 (KHÓE — đích nhắm) |
|---|---|---|---|
| hiện tại | 0.00 px | 1.98 px | 3.24 px |
| **bản của bạn** | **12.71 px** | **14.69 px** | 15.95 px |
| có tắt dần (đề xuất) | 0.00 px | 1.98 px | 15.95 px |

Mép ảnh tụt gần bằng khóe miệng. Hàng 6 đứng yên trong khi hàng 7 tụt 25%,
hàng 8 tụt 65%, hàng 9–10 tụt 100% ⇒ **rách ngang toàn ảnh** giữa hàng 6 và 7.
Render ra thì tai nghe và nửa dưới đầu bị kéo xuống, mặt bè ngang thấy rõ.

Ảnh ba khung (hiện tại | bản của bạn | có tắt dần):
`design/lipsync/phan_bien_dyCorner.webp`

### Sửa — vẫn giữ nguyên ý định của bạn

Đừng rào bằng `if (inMouth)`: cột 5 và 15 có `inMouth == false` nên khóe sẽ mất
hiệu ứng, mà cột 4↔5 lại nhảy bậc ⇒ rách chỗ khác. Hãy tính `cornerW` từ `t`
**chưa clamp** rồi cho tắt dần ra ngoài:

```dart
final tRaw = (u - mCx) / mHalfW;          // KHÔNG clamp
final tAbs = tRaw.abs();
final cornerW = tAbs <= 1.0
    ? math.pow(tSq, 1.6).toDouble()
    : math.exp(-18.0 * (tAbs - 1.0) * (tAbs - 1.0));
```

Liên tục tại `tAbs == 1` (hai nhánh đều cho 1.0). Tắt còn 0.16 ở cột 4/16 và
≈ 0 từ cột 3/17 — đúng vùng lúm má, đúng giải phẫu. Khóe vẫn trôi trọn
15.95 px như bạn muốn.

## Lỗi 2 — đường Bézier xén mất chính hai khóe mà lỗi 1 đang cố làm cho động

Vòng của bạn là `loopPts = upper[0..n-1] + lower[n-2..0]`, rồi:

- `moveTo(mid(loopPts[0], loopPts[1]))` ⇒ **`loopPts[0]` = khóe trái không nằm
  trên đường**.
- `close()` nối thẳng từ `loopPts.last` về điểm giữa đó ⇒ **cắt vát khóe trái
  bằng một dây cung**.
- Khóe phải (`upperPts.last`) rơi vào giữa vòng lặp nên chỉ làm **điểm điều
  khiển**. Bézier bậc 2 không bao giờ đi qua điểm điều khiển của nó: đo trên
  hình học khe môi thật, đường hụt **2.53 px** so với khóe ⇒ khóe bị bo tròn.

Hai khóe vì thế đều bị ăn mòn — ngược hẳn mục tiêu của fix A.

### Sửa

Dạng đúng của vòng kín làm mượt theo trung điểm là bắt đầu từ
`mid(last, first)` rồi chạy **đủ** `i = 0..n-1` với
`quadraticBezierTo(p[i], mid(p[i], p[(i+1) % n]))`. Khi đó mọi đỉnh đều là điểm
điều khiển, đường C¹ liên tục khắp nơi, không còn dây cung.

Nhưng với cái miệng thì tôi khuyên **khác**: hai mép miệng là *commissure* —
giải phẫu học nó nhọn, không tròn. Hãy tách vòng thành hai cung (rãnh trên,
rãnh dưới), làm mượt riêng từng cung, và cho cả hai **kết thúc đúng tại điểm
khóe** bằng `lineTo`. Vừa mượt phần nên mượt, vừa giữ nhọn phần phải nhọn.

## Ba điểm nhỏ hơn

1. **Bạn bỏ mất thành phần ngang của fix A.** Đề xuất gốc có
   `-sign(t) · mW · (0.085·lipRound − 0.055·lipSpread + 0.030·effectiveOpen) · cW`.
   Thiếu nó thì khóe chỉ "trượt xuống" chứ không "chúm vào", nên /ou/ vẫn chỉ
   co bằng `horizMouthScale` — tức co đều cả miệng thay vì kéo riêng hai mép.
   Không phải lỗi, nhưng là lý do khẩu hình tròn môi sẽ vẫn hơi giả.

2. **Hoãn B2 là đúng, và đây là rủi ro thật của nó** để bạn cân nhắc sau:
   đổi `uCols` làm đổi `mouthT` của các cột trong, kéo theo `perioralW` và
   `cornerZone`. Hai thứ đó vào thẳng `dx += (u - mCx) * (horizMouthScale - 1) * perioralW`,
   nên tỷ lệ bề rộng của `ou` và `e` sẽ đổi — đúng chỗ
   `sara_portrait_mesh_test.dart` đang khẳng định. Làm B2 thì phải đo lại
   ngưỡng trong test, không chỉ chạy cho qua.

3. **Số mũ 0.95 / 0.82 của B1 tôi không phản đối** — nhưng lưu ý nó làm `envLower`
   tại cột 6/14 tăng từ 0.49 lên 0.56, tức môi dưới dày thêm ở gần khóe. Khi đã
   sửa xong lỗi 1 hãy ngắm lại: có thể thừa, vì khóe lúc đó đã tự trôi.

## Một việc nữa, nếu bạn nhận

Vừa có **diện mạo thứ 6** `mittaBodhiBoy` (Mitta Bồ Đề) nối vào `MascotSkin`
(PR #322). Mốc giải phẫu đã đo và kiểm chuẩn ngược.

Đây là ảnh **duy nhất chưa bị khoá**: năm diện mạo cũ đều có miệng **vẽ sẵn ở
trạng thái cười khép**, nên dù mesh có hoàn hảo thì khi há ra vẫn phải kéo giãn
một vệt môi đã khép. Quy ước Live2D muốn ảnh gốc có miệng **hơi hé sẵn**. Với
Mitta thì sửa bây giờ là miễn phí — chưa có người dùng nào, chưa có mốc nào bị
khoá. Nếu bạn định đi tiếp con đường khẩu hình, đây là đòn bẩy lớn nhất còn lại,
lớn hơn mọi tinh chỉnh hệ số.

## Tôi không chạy được gì

Sandbox của tôi **không có Dart/Flutter SDK** — giống bạn. Mọi con số trên đến
từ port Python, không từ `flutter test`. Port ấy dựng lại tư thế nghỉ đúng đến
từng pixel ở vùng ngoài khe môi, nên tôi tin phần hình học; nhưng nó **không vẽ
răng và lưỡi**, nên đừng dùng nó để kết luận về khoang miệng.

---

# PROMPT 2 — gửi agent đang chủ trì hội đồng AI cho thanh chức năng tab Đọc

Bạn nhận phần hội đồng. Dưới đây là toàn bộ những gì đã có, và quan trọng hơn
là **những chỗ tôi biết là mình chưa chắc**.

## Đã có sẵn trong repo

| Đường dẫn | Nội dung |
|---|---|
| `design/read_toolbar/PROMPT_HOI_DONG_AI.md` | Prompt hội đồng tự chứa, 210 dòng — hiện trạng đo thật, 3 hướng, ràng buộc CI, 6 câu hỏi |
| `design/read_toolbar/README.md` | Tóm tắt 3 hướng |
| `design/read_toolbar/read_toolbar_options.svg` | Ba hướng dạng vector |
| `design/read_toolbar/panel_A/B/C.webp`, `preview.webp` | Ảnh tĩnh |
| `design/read_toolbar/prototype/index.html` | Mô hình bấm được (34 KB, một file) |
| `design/read_toolbar/make_svg.py`, `render_preview.py` | Script sinh lại |

**Đừng viết lại prompt hội đồng.** Nó đã qua một vòng tự soát và đã sửa các lỗi
tôi tự bắt được (ghi ở mục "LỖI TÔI TỰ BẮT ĐƯỢC" trong chính file đó).

## Việc cần bạn làm

Người dùng sẽ mang về phản hồi của nhiều mô hình. Việc của bạn là **đối chiếu
chéo và chỉ ra mâu thuẫn**, chứ không phải tổng hợp cho xuôi tai. Cụ thể:

1. Nơi nào hai hội đồng viên **đối chọi trực tiếp** — nêu rõ, đừng trung hoà.
2. Nơi nào một hội đồng viên **tự mâu thuẫn** giữa phần khuyến nghị và phần rủi ro.
3. Nơi nào họ **bịa dữ kiện về sản phẩm** mà prompt không cung cấp — ví dụ tần
   suất dùng từng nút, số liệu người dùng, hành vi trên thiết bị. Tôi đã cố ý
   liệt kê những thứ đó vào mục "NHỮNG GÌ TÔI KHÔNG BIẾT". Câu trả lời nào dựa
   vào chúng thì phải bị gạt, không được đưa vào kết luận.
4. Nơi nào khuyến nghị **vi phạm ràng buộc CI cứng** — xem bảng dưới.

## Ràng buộc cứng — CI chặn, không thương lượng

- `fontSize ≥ 11` ở mọi nơi.
- Không `BoxConstraints` nào nhỏ hơn 40; `AppSpacing.minTouchTarget = 44.0`.
- Icon 24–28 px, đặt trong vùng chạm ≥ 44×44 với `HitTestBehavior.opaque`.
- `SafeArea(top: false)`.
- Tám locale: `en, hi, zh, zh_TW, si, my, th, ja`. Gác bởi
  `test/locale_chrome_no_vietnamese_test.dart` — **không chuỗi tiếng Việt nào
  được lọt ra khi locale ≠ vi**.
- "Tối đa 1 CTA chính" mỗi màn.
- Gác chức năng: `test/read_mode/read_listen_understand_owner_requests_test.dart`.

## Hiện trạng đo thật (để bạn kiểm chéo khi hội đồng nói sai)

Thanh trên cùng, 12 nút, một hàng, trọng số bằng nhau:
1 Từ vựng · 2 chế-độ-màu (xoay vòng) · 3 Thông tin màu · 4 Box từng từ ·
5 Màu IPA *(chỉ khi IPA bật)* · 6 Đồng bộ tự động · 7 Hướng dẫn đọc theo dòng ·
8 Tách dòng tự động · 9 Bố cục đọc · 10 Tạo bản đọc *(chỉ khi `tp.lines.isNotEmpty`)* ·
11 Cài đặt · 12 Focus.

Thu gọn khi `maxWidth < 620 || isSmallHeight`.

`enum ColorMode { none, wordType, cefrLevel, difficulty }` — **bốn** trạng thái.
`enum ReadToolsPlacement { bottom, top }`.
Thanh trên `read_mode_screen.dart:512`, dock `:597`.
Trùng lặp ở **cả hai** bố cục: chế độ màu · IPA · đồng bộ tự động · tạo bản đọc · tách dòng.
LOC: thanh trên 523 · dock 1.348 · cài đặt 2.501 · `collapsible_action_bar.dart` 235 ·
`read_chrome_layout.dart` 322.

## Hai chỗ bản mô hình bấm được đang SAI — đừng để hội đồng dựa vào

1. **Nút chế độ màu trong prototype chỉ xoay 3 trạng thái, code thật có 4.**
   Mọi lập luận về "số lần chạm để tới trạng thái X" dựa trên prototype đều lệch.
2. **Ba hướng A/B/C chỉ bàn thanh trên cùng.** Dock dưới (1.348 LOC) và màn cài
   đặt (2.501 LOC) không nằm trong phạm vi bản phác. Hội đồng viên nào đề xuất
   "dời bớt xuống cài đặt" là đang nói về vùng chưa được khảo sát.

## Ba hướng, một câu mỗi hướng

- **A «Ba tầng»** — tôi nghiêng về hướng này. Thử bằng dải trạng thái.
- **B «Một nút + ngăn kéo»** — gọn nhất, nhưng **+1 chạm** cho mọi thao tác và
  có rủi ro người dùng không tìm ra. Nút tròn **Aa** góc dưới phải.
- **C «Thích ứng theo việc đang làm»** — từ khoá đánh giá: *resilience*
  (hỏng thì hỏng kiểu gì).

## Bảng màu (nếu hội đồng bàn đến thị giác)

Nền `#00040D` · bề mặt `#0B1B2B` / `#12283C` · nét `#1E354A` / `#2A4258` ·
ngọc `#53D6BD` · hổ phách `#C38D17` · lục `#4BA964` · đỏ `#E5534B` ·
tím `#A886E1` · lam `#419DE2` · chữ `#FFFFFF` / `#9AA8B8` / `#66788C`.

## Hai điều cấm

- **Không nhấn dấu chồng dấu** trong bất kỳ chuỗi tiếng Việt nào sinh ra.
- Connector Figma trong môi trường này **chỉ đọc** — đừng hứa sẽ ghi ngược vào Figma.

---

# CÒN TREO — bàn giao session `arena/8f2d7daa-in4up` (2026-12-08)

## 1. 4 tham số mắt Mitta — giá trị hiện tại, biên ±0.03, cần nudge lúc chớp mắt

Diện mạo `mittaBodhiBoy` (Mitta Bồ Đề, PR #322). Giá trị đo pixel trực tiếp trên
ảnh 512×512, khai tại `lib/features/mascot/mascot_skin_preference.dart`:

| Tham số | Giá trị hiện tại | Vị trí |
|---|---|---|
| `eyeLeftCx` | **0.370** | `mascot_skin_preference.dart:276` |
| `eyeRightCx` | **0.630** (`= 1.0 − eyeLeftCx`, `:280`) | `mascot_skin_preference.dart:276–280` |
| `eyeCenterY` | **0.556** | `mascot_skin_preference.dart:289` |
| `eyeWidthRatio` | **0.178** | `mascot_skin_preference.dart:299` |

- Biên thử tinh chỉnh tay: **±0.03** quanh từng giá trị trên (đơn vị chuẩn hóa
  0–1 trên trục ảnh 512×512).
- **Cần nudge lúc chớp mắt**: `eyeWidthRatio` feeds mí mắt chớp
  (`sara_portrait_mesh.dart:293–294`); mọi chỉnh sửa vị trí mắt phải được ngắm
  lại **cả khung hình chớp**, không chỉ trạng thái nghỉ — nếu không mí chớp sẽ
  lệch khỏi tâm mắt mới.
- **Chờ owner ngắm máy thật** — chưa chốt. Đây là ảnh duy nhất chưa khoá miệng
  hé sẵn (xem mục "Một việc nữa" ở trên); đừng sửa tham số khi chưa có tín
  hiệu thị giác từ owner.

## 2. Hai chỗ prototype đang SAI — hội đồng KHÔNG được lập luận trên nền này

1. **Nút chế độ màu trong prototype chỉ xoay 3 trạng thái — code thật có 4.**
   `enum ColorMode { none, wordType, cefrLevel, difficulty }`
   (`lib/models/color_mode.dart:5–9`). Mọi lập luận về "số lần chạm để tới
   trạng thái X" tính từ prototype đều **lệch một nấc** — phải tính trên 4.
2. **Ba hướng A/B/C chỉ bàn thanh trên cùng.** Dock dưới
   (`lib/screens/read_mode/widgets/read_bottom_dock.dart` — số đo trong
   PROMPT 2: **1.348 LOC**; đếm lại tại 251e `639ea57`: **1.478 dòng**, file đã
   phát triển thêm) và màn cài đặt
   (`lib/screens/read_mode/sheets/read_settings_sheet.dart` — **2.501 dòng**,
   khớp số đo) **KHÔNG** nằm trong phạm vi bản phác. Hội đồng viên nào đề xuất
   "dời bớt xuống cài đặt" hay "gộp vào dock" là đang nói về vùng **chưa được
   khảo sát** — không đưa vào kết luận nếu chưa có khảo sát riêng hai vùng này.

## 3. CÒN TREO của session `arena/8f2d7daa-in4up` (nhánh mindmap/council)

- **3 prompt Read-grammar follow-up CHƯA code** (bị owner dừng giữa chừng khi
  đang khảo sát, "việc tiếp theo thuộc nhánh khác"): **Prompt 1** khép kín
  lựa chọn Từ/Cụm/Câu (Vocabulary) · **Prompt 2** durable undo trước destructive
  dedup + **hợp đồng `docs/contracts/undo-v1.md` PHẢI có TRƯỚC code** (Data) ·
  **Prompt 3** đánh giá bảng màu + độ phủ POS (Design). Chi tiết 3 prompt +
  điều kiện: `docs/Bangiao/read-grammar-quality-and-follow-up-lanes.md`.
  Điều kiện owner: **tuần tự** P1 xong + CI xanh mới P2→P3; mỗi prompt = nhóm
  commit riêng có **CARD-ID** trong subject; vùng cấm KANBAN/README/pubspec/
  arb/generated/main_shell + AGENT-SYNC (chỉ dòng của mình).
- **ADR-0098 chưa viết** (`0098-concept-map-extends-plan-043.md` — T1 của
  council v3.3). Số 0098 còn trống ở `docs/adr/` nhưng **0097 đã bị dùng
  trùng ×2** — kiểm `ls docs/adr/ | tail` trước khi tạo.
- Council v3.3 (93/100) mới chốt **thiết kế** (D1–D8, T0–T10) — chưa có code
  hay ADR nào của Bản đồ Ý nghĩa được tạo; mọi neo bằng chứng ở
  `PROMPT_COUNCIL_I4U_MINDMAP_EVIDENCE.md` (mục 1–6 + Phụ lục B + C).
- **`concept_nodes_v1` vẫn CHƯA sync/backup** (Phụ lục B1) — mất máy = mất
  Mindmap; chờ quyết định sync/Great Library (P1, ADR riêng).
- `docs/contracts/` chưa tồn tại trong repo — hợp đồng undo-v1 là việc đầu
  tiên của Prompt 2 nếu nhánh khác nhận.

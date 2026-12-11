# Test tự động thay QA máy thật — làm được tới đâu

> **Ngày:** 2026-12-11 · **Trạng thái:** đề xuất, chưa code
> **Câu hỏi của owner:** *"Có cách nào để test thay tôi bằng giả lập hay máy thật tự động không?"*

---

## 0. Trả lời ngắn

**Có — nhưng không thay được 100 %.** Chia được thành bốn tầng:

| Tầng | Test được không? | Bao nhiêu trong 104 card chờ QA |
|---|---|---|
| **Logic thuần** (parser, công thức, SM-2) | ✅ **đã có** — **470** file không dùng `testWidgets` | đã xong, không nằm trong số chờ |
| **Widget** (bố cục, tràn, cỡ chữ) | ✅ **đã có** — 106 file `testWidgets` | **~35 card** tự động được ngay |
| **Golden / ảnh chụp màn hình** | ⚠️ **chưa có file golden nào** — đây là chỗ thiếu lớn nhất | **~30 card** nếu thêm |
| **Thiết bị thật** (audio, quyền, pin, TTS giọng máy) | ❌ **không thể** — phải có máy | **~39 card** — không có cách nào thay |

> **Kết luận thật:** ~65/104 card chờ QA **có thể** được xác nhận tự động. 39 card còn lại — chủ yếu audio/TTS/quyền hệ điều hành — **không thể**, và cần một buổi mỗi tuần với máy thật.

---

## 1. Vì sao hiện tại không chạy được — và điều này quan trọng

| Sự thật đo được | Hệ quả |
|---|---|
| Sandbox **không có Flutter SDK** (`which flutter` trống) | Agent không chạy được `flutter test` — nên **mọi** thẻ đều ghi "chờ nghiệm thu máy" thay vì "chờ CI" |
| `.github/workflows/` có **22 file** — `app_analyze.yml` có chạy | CI **có** chạy analyze + test. Nhưng kết quả chỉ là **xanh/đỏ**, không nói **"màn hình trông thế nào"** |
| `test/` có **106 file `testWidgets`** (trên tổng **575** file test) | Năng lực test đã có sẵn — **chưa khai thác** |
| `test/` có **0 file golden `.png`** | Không ai biết bố cục có vỡ không cho tới khi mở máy |

> **Đây là mắt xích thiếu:** CI trả lời *"code có biên dịch và test có pass không"*. Nó **không** trả lời *"màn hình còn đúng không"*. Và câu thứ hai chính là 90 % việc bạn đang phải làm bằng mắt.

---

## 2. Bốn tầng test — làm theo thứ tự này

### Tầng 1 — Golden test (ảnh chụp màn hình) ⭐ **thiếu nhất, lợi nhất**

**Là gì:** render một màn hình ở kích thước cố định, **chụp ảnh**, so với ảnh đã duyệt. Nếu pixel đổi ⇒ CI đỏ.

```dart
// test/golden/shell_narrow_test.dart  (đề xuất)
testWidgets('shell ở 320px không tràn', (tester) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1.0;
  await tester.pumpWidget(const MaterialApp(home: MainShell()));
  await expectLater(
    find.byType(MainShell),
    matchesGoldenFile('goldens/shell_320.png'),
  );
});
```

**Trả lời được:** tràn ngang · tab bị cắt · cỡ chữ · khoảng cách · bố cục 5 tab trên Windows (đúng `WIN-SHELL-001`, `NARROW-OVERFLOW-001`).

**Trả lời KHÔNG được:** âm thanh, độ mượt, cảm giác chạm.

**Chi phí:** ~1–2 ngày cho 8 màn hình chính (4 tab × 2 cỡ màn). **Đây là việc nên làm nhất.**

> ⚠️ Golden test cần **một lần duyệt ảnh bằng mắt** của owner. Sau đó nó chạy mãi. Đó chính xác là "ôm đồ ăn vào tủ một lần, rồi tủ tự báo khi có gì đổi".

---

### Tầng 2 — Widget test có sẵn: khai thác 106 file đang ngủ

Đã có 106 file `testWidgets`. Nhưng **chưa có test nào kiểm tra điều kiện nghiệm thu** mà KANBAN ghi. Ví dụ thẻ `READ-FOCUS-003` ("chế độ một dòng chưa tập trung") — có thể viết:

```dart
testWidgets('một dòng: cỡ chữ + bố cục phải đổi, không chỉ tắt auto-scroll', (t) async {
  // đây CHÍNH LÀ điều kiện nghiệm thu của READ-FOCUS-003
});
```

> **Luật đề xuất:** khi một card vào `⏳ waiting`, **phải** kèm một test chứng minh điều kiện nghiệm thu — hoặc ghi rõ **vì sao không thể** (audio/quyền).

---

### Tầng 3 — Máy ảo (emulator) tự động trong CI

**Được:** chạy app thật trên Android emulator trong GitHub Actions → bấm được nút, chụp ảnh, kiểm logcat.
**Không được:** âm thanh thật, TTS giọng máy, cảm giác chạm.
**Giá:** build chậm (10–20 phút/lần), và emulator tốn tài nguyên. **Chưa nên làm** cho tới khi có golden test.

---

### Tầng 4 — Thiết bị thật: **chỉ thu hẹp, không thay được**

Ba mươi chín card cần thứ mà không giả lập nào có:

| Loại | Ví dụ card | Vì sao không tự động được |
|---|---|---|
| **Audio** | TTS-001 · TTS-EDGE-001 · WORDLIST-TTS-001 | Phải **nghe** để biết giọng đúng/giật/nhiễu |
| **Quyền & hệ điều hành** | CABIN-NATIVE-FGS · MLKIT-* | Foreground service, quyền micro, camera |
| **Hiệu năng thật** | TIPI-PERF-01 · size_guard | Nhiệt, pin, RAM thật |
| **Cảm giác** | READ-HAPTIC-CRASH-001 | Rung, độ trễ chạm |

> **Không có cách nào thay.** Nhưng có cách **làm nó rẻ hơn 5 lần** — xem §4.

---

## 3. Ba thứ tôi khuyên làm, theo thứ tự

| # | Việc | Thời gian | Trả được gì |
|---|---|---|---|
| **1** | 8 golden test cho 4 tab × (320px, 1200px) | 1–2 ngày | đóng được `WIN-SHELL-001`, `NARROW-OVERFLOW-001` + chặn mọi lỗi bố cục về sau |
| **2** | Luật: card `⏳` phải có test nghiệm thu (hoặc lý do "không thể") | 0 (chỉ là luật) | 104 → **~65** card tự chứng minh |
| **3** | **Buổi QA 45 phút/tuần** với máy thật, chỉ cho 39 card không tự động được | 45 phút/tuần | 39 card còn lại, ~8 card/buổi ⇒ **5 tuần** là sạch |

> **Ước tính thật:** 1–2 ngày code + 5 buổi 45 phút ⇒ **104 card chờ QA về gần 0**. Đó là con số hữu ích nhất trong tài liệu này.

---

## 4. Làm buổi QA rẻ hơn: chuẩn bị sẵn "bộ thử"

Buổi QA hiện tại tốn thời gian vì mỗi card phải **nhớ lại** cần bấm gì. Có thể cắt bằng:

**① Mỗi card `⏳` phải có một dòng "cách nghiệm thu":**
```
Cách nghiệm thu: Mở Đọc → chọn văn bản dài → bật chế độ một dòng →
                 chụp màn hình. ĐẠT nếu cỡ chữ và khoảng dòng đổi.
```

**② Nhóm card theo màn hình, không theo ID.** Một buổi = một tab, không phải một danh sách ID.

**③ Ghi kết quả bằng một lệnh, không bằng cách sửa markdown:**
```bash
# đề xuất: tool/qa_pass.py QA-2026-12-18 READ-FOCUS-003 READ-RESUME-002
```
→ tự đổi `⏳ waiting` → `✅ done` + append lịch sử + chạy lại hai cổng.

> Hiện tại đổi trạng thái phải sửa tay markdown rồi chạy 2 tool. Đó là ma sát thật, và ma sát là lý do 104 card nằm im.

---

## 5. Điều **không** nên làm

| Đừng | Vì sao |
|---|---|
| Dựng emulator CI **trước** golden test | Đắt gấp 10, trả lời ít hơn |
| Cố tự động hoá kiểm tra âm thanh | Cần tai người. Tự động chỉ được "có phát hay không", không được "nghe có đúng không" |
| Bỏ QA máy thật vì "đã có test tự động" | 39 card sẽ lọt lỗi ra bản phát hành |
| Viết test cho **mọi** card | 60 % card sửa trong 1 dòng không cần test riêng — golden test đã phủ |

---

## 6. Về chuyện **"nhiều cái đã done mà chưa cập nhật"**

Bạn nói: *"Do tôi chưa có thời gian cập nhật chứ nhiều cái đã done."*

**Đây là điều quan trọng nhất trong cả câu trả lời này.** Vì:

- Nếu nhiều card `⏳` **thật ra đã done** ⇒ con số 104 **không phải nút thắt**, chỉ là **sổ sách chậm**.
- Cách phân biệt, rẻ nhất: **chạy `flutter test` trong CI một lần** (đã có workflow). Card nào có test xanh + code đã merge ⇒ **gần như chắc là done**.
- Rồi chỉ cần **owner xác nhận theo lô**, không cần bấm từng cái.

> **Đề xuất cụ thể:** một script đọc KANBAN, lấy mọi card `⏳`, đối chiếu: card đó có test? test có xanh trên `main`? có commit/PR merge? → in ra ba nhóm **"chắc done" / "cần bấm thử" / "chắc chưa done"**. Buổi QA chỉ cần xử nhóm giữa.

Đây chính là **tự động hoá việc cập nhật sổ sách** — không phải test thay bạn, mà là **báo cáo thay bạn**.

---

*Mọi con số: **575** file test · **106** file `testWidgets` · **470** file không dùng widget test · **0** file golden · **22** workflow · 39/104 card không tự động được. Tái lập bằng lệnh trong `docs/strategy/INVENTORY.md`.*

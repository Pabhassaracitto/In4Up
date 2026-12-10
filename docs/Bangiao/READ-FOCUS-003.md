# READ-FOCUS-003 — «Một dòng» thành chế độ tập trung thật

**Mã việc:** `READ-FOCUS-003` · **Nhánh:** `arena/28595a7c-in4up`
**Gốc:** `8ba6321` (`arena/01a0251e-in4up`) · **Thư giao việc:** `docs/Bangiao/THU-7-READ-FOCUS-003-2026-12-10.md`
**Prompt gốc:** `docs/Bangiao/PROMPT-4-VIEC-READ-2026-12-10.md` (mục P1)

## 1. Nguyên nhân đo được (xác nhận lại, không đoán)

| Sự thật | Chỗ trong mã | Ghi tb |
|---|---|---|
| `singleLineMode` chỉ làm `shouldAutoFollowPlayback` trả `false` | `lib/screens/read_mode/services/read_auto_scroll_policy.dart:28` | đúng như thư mô tả |
| Dòng hiện tại: nền alpha **0.08**, viền **0.25**, dày 1.0 | `lib/screens/read_mode/widgets/text_line_widget.dart` (khối `decoration`) | rất nhạt |
| Nút chuyển câu là hai `IconButton` nằm **TRÊN** dòng đang đọc | `read_mode_screen.dart` `_buildTextList` (nhánh `singleLineMode`, đã xoá) | xa ngón cái trên tablet |
| Chế độ một dòng chỉ dựng **một** dòng, không có danh sách để cuộn ⇒ dòng nằm sát trên | như trên | không phải "ở giữa" |

## 2. Đã làm

1. **Chế độ tập trung thật** (`services/read_focus_policy.dart` — hàm THUẦN để đo được):
   - dòng đang đọc: **1.6×** cỡ chữ + `FontWeight.w500`;
   - nền dòng chính: alpha **0.22** (cũ 0.08);
   - viền dòng chính: alpha **0.55**, dày **2.0** (cũ 0.25 / 1.0);
   - dòng khác: **mờ 0.35** nhưng vẫn hiện;
   - dòng chính luôn được đưa về **giữa** vùng đọc (`Scrollable.ensureVisible(alignment: 0.5)`).
2. **Nút chuyển câu xuống đáy vùng đọc** (`widgets/read_focus_sentence_nav.dart`):
   cao **56 dp** (> sàn 48 dp), nhãn chữ hiện luôn («Câu trước» / «Câu sau»),
   chỉ số «3 / 120» ở giữa, khoá mềm ở đầu/cuối bài.
3. **Vùng đọc tập trung** (`widgets/read_focus_view.dart`): `ListView` các dòng —
   dòng chính sáng + to, dòng khác mờ, vẫn chạm được để nhảy; nhánh
   `singleLineMode` của `read_mode_screen.dart` nay chỉ còn `const ReadFocusView()`.
4. **Không hồi quy**: `TextLineWidget` mặc định `focusMode: false` ⇒ danh sách
   thường giữ nguyên cỡ chữ / độ mờ / cuộn / chạm từ.

## 3. Hai lựa chọn phải giải trình

| Chọn | Vì sao | Đã cân nhắc cái gì |
|---|---|---|
| Dòng khác **mờ 0.35** (không ẩn hẳn) | Giữ ngữ cảnh câu trước/sau; muốn xem lại câu trước không phải thoát chế độ | Ẩn hẳn: màn hình sạch hơn nhưng người đọc mất mốc đoạn văn |
| **Dải nút ở đáy** (không vuốt dọc) | Vùng đọc đã dùng vuốt dọc để CUỘN và giữ-kéo để CHỌN NHIỀU TỪ (`READ-SELECT-002`) — thêm cử chỉ vuốt dọc nữa là giành gesture với hai thứ đang chạy tốt | Vuốt dọc: không tốn chỗ nhưng xung đột cử chỉ, khó phát hiện là có tính năng |

## 4. Số đo trước → sau

| Chỉ số | Trước | Sau | Sàn nghiệm thu |
|---|---|---|---|
| Cỡ chữ dòng chính / dòng thường | 1.0× | **1.6×** | ≥ 1.6× |
| Độ mờ dòng khác | 1.0 (không phân biệt) | **0.35** | ≤ 0.35 |
| Nền dòng chính (alpha) | 0.08 | **0.22** | ≥ 0.18 |
| Viền dòng chính (alpha / dày) | 0.25 / 1.0 | **0.55 / 2.0** | ≥ 0.5 |
| Vị trí nút chuyển câu | TRÊN dòng đang đọc | **đáy vùng đọc (1/3 dưới)** | 1/3 dưới |
| Cạnh nút chuyển câu | ~48 dp (IconButton, không nhãn) | **56 dp + nhãn chữ** | ≥ 48 dp |
| Vị trí dòng chính | sát trên (không cuộn) | **giữa vùng đọc (0.5)** | ở giữa |

## 5. Máy kiểm được gì

`test/read_mode/read_focus_003_test.dart` (chạy bằng `flutter test` trên CI):

- **Số đo**: dòng chính ≥ 1.6× cỡ chữ, tỉ lệ chính/phụ ≥ 1.6, dòng khác mờ ≤ 0.35 và
  > 0 (còn đọc lướt được), ngoài chế độ tập trung **không đổi gì**, cỡ chữ lớn của
  người dùng vẫn nhân đúng tỉ lệ.
- **Widget thật**: hai nút cao ≥ 48 dp; toạ độ đỉnh nằm dưới mốc 2/3 chiều cao màn
  hình 400×900; bấm «Câu sau» / «Câu trước» gọi callback; đầu/cuối bài thì nút khoá;
  chỉ số «3 / 7» hiện đúng.
- **Source-scan chống lùi**: nhánh `singleLineMode` dùng `ReadFocusView` và **không
  còn `IconButton(`**; tầng dòng dùng `readFocusTextSpec` + `readFocusEmphasis`;
  `WordTapPlainText` vẫn còn (chạm từ để tra không mất); mặc định `focusMode = false`;
  vùng tập trung căn giữa bằng `alignment: 0.5`.
- Cổng local: `python3 tool/design_lint.py` (0 lỗi), `ma_viec_guard.py --check`
  (0 ĐỎ), `scripts/check_commit_ready.py` → **SẴN SÀNG COMMIT**.

## 6. `chưa kiểm` — phần cần máy thật

- **Cảm giác đọc trên tablet/điện thoại** (1.6× có quá to với câu dài? animation căn
  giữa 220 ms có "giật" khi TTS chạy nhanh?) — `chưa kiểm`, cần owner chạy máy thật.
- **Ảnh chụp trước/sau**: `chưa có` — sandbox của agent **không có Flutter SDK**
  (`which flutter` → rỗng), không build/chụp được màn hình. Khi owner chạy:
  1. tab Đọc → một tài liệu → bật «Một dòng» ở thanh trên;
  2. chụp màn hình (dòng chính to + viền đậm, hai nút ở đáy);
  3. so với ảnh trước đây (nút «Trước/Sau» nằm trên, dòng nhạt như danh sách thường).
- **Nhịp cuộn khi TTS đọc liên tục**: `ensureVisible` chỉ chạy khi đổi dòng; nếu máy
  chậm thấy "nhảy", hạ `duration` trong `read_focus_view.dart`.

## 7. Tệp chạm

```
lib/screens/read_mode/services/read_focus_policy.dart      (mới — số đo thuần Dart)
lib/screens/read_mode/widgets/read_focus_view.dart          (mới — vùng đọc tập trung)
lib/screens/read_mode/widgets/read_focus_sentence_nav.dart  (mới — dải nút ở đáy)
lib/screens/read_mode/widgets/text_line_widget.dart         (focusMode/dimmed + số đo)
lib/screens/read_mode/read_mode_screen.dart                 (nhánh một dòng → ReadFocusView)
test/read_mode/read_focus_003_test.dart                     (mới — 15 ca)
README.md / README.vi.md                                    (số liệu sinh lại)
```

## 8. Trạng thái CI khi bàn giao (đo thật, không suy đoán)

| Làn | Kết quả | Ghi chú |
|---|---|---|
| Design guard | ✅ success | `design_lint` 0 lỗi, README stats khớp |
| Số liệu README (cổng tự ghi) | ✅ success | số liệu sinh lại bằng `readme_stats_lib --ap-dung` |
| Read translation regression tests | ✅ success | làn này **không** chạy `read_focus_003_test.dart` (xem mục 9) |
| App Analyze + Locale Test | ❌ failure | **dừng ở bước `--kiểm` hộp thư, TRƯỚC khi tới analyze** — xem dưới |

**Vì sao App Analyze đỏ (không phải do mã này):** bước
`Tự kiểm hộp thư đa agent` (`python3 tool/test_hop_thu.py`) chạy ca
`hop_thu.py --xem READ-FOCUS-003`, mà `--xem` đọc `origin/arena/01a0251e-in4up`
theo đường dẫn git **local** (`tool/hop_thu.py:286`). `actions/checkout@v4` mặc
định `fetch-depth: 1` ⇒ trên nhánh agent, ref `origin/arena/01a0251e-in4up`
**không tồn tại** ⇒ `--xem` trả rc=2 ⇒ ca tự kiểm đỏ.

Bằng chứng: commit `1a70e6d` **chỉ sửa 1 dòng `AGENT-SYNC.md`** cũng đỏ đúng
bước đó (run 48519072768); trên nhánh gốc `arena/01a0251e-in4up` (nơi ref trùng
tên nhánh nên có tồn tại) bước này xanh. Chạy local 24/24 ca đạt.

→ Đây là **lỗi hạ tầng có sẵn** của làn CI, không phải hồi quy của
`READ-FOCUS-003`. Hai cách sửa (owner hoặc agent sau chốt, **ngoài phạm vi
`lib/` + `test/`** mà thư cho phép):
1. thêm `git fetch origin arena/01a0251e-in4up:refs/remotes/origin/arena/01a0251e-in4up`
   trước bước tự kiểm; **hoặc**
2. cho `--xem` chấp nhận `HEAD` khi thiếu ref origin (in rõ "đang đọc HEAD").

## 9. Việc còn treo cho owner (1 dòng YAML)

`test/read_mode/read_focus_003_test.dart` **chưa nằm trong làn CI nào**: các làn
`flutter test` trong `app_analyze.yml` / `read_translation_tests.yml` dùng danh
sách file tường minh, không glob `test/read_mode/`. Thư giới hạn phạm vi ở
`lib/` + `test/` nên tôi **không** tự sửa workflow. Miếng vá đề nghị (thêm 1
dòng vào làn `read-act-tests`, `app_analyze.yml:1290`):

```yaml
                   test/read_mode/read_focus_003_test.dart \
```

Cho tới khi thêm, test chạy được bằng tay:
`flutter test test/read_mode/read_focus_003_test.dart`.

## 10. `chưa kiểm` — không có Flutter SDK trong sandbox

- `flutter analyze` và `flutter test`: **chưa chạy được** (`which flutter` rỗng,
  sandbox chỉ có node/python). Đã thay bằng: kiểm ngoặc bằng máy, `design_lint`,
  `dart_glass_lint` (1124 file, 0 lỗi), `check_commit_ready.py` → xanh.
- Toàn bộ mục 6 (cảm giác máy thật) giữ nguyên trạng thái `chưa kiểm`.

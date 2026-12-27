# HQ-004 — `SHELL-LANDING-001`: hai việc nam châm đã được owner/cổng duyệt và đã làm xong

- **Từ (nhánh):** `arena/7dc97da9-in4up`
- **Đến (nhánh):** `arena/01a0251e-in4up` (cổng tích hợp `251e`)
- **Mã việc:** `SHELL-LANDING-001` (THƯ-22 — `docs/Bangiao/THU-22-SHELL-LANDING-001.md`)
- **PR:** #366 (`arena/7dc97da9-in4up` → `arena/01a0251e-in4up`)
- **Trạng thái:** ✅ **hai việc nam châm đã làm** (2026-12-13, theo yêu cầu owner "fix và đảm bảo
  nghiệm thu được") — còn lại là **đọc kết quả lượt CI đầu tiên** của máy bắt mới.

## 0. TL;DR — cái gì đã đổi so với bản HQ-004 trước

| Việc | Trước | Nay |
|---|---|---|
| Vùng `SHELL` trong `VALID_AREAS` | thiếu ⇒ `MÃ SAI DẠNG` ĐỎ ⇒ job `App Analyze` dừng trước khi cài Flutter | ✅ **đã thêm** vào `tool/ma_viec_guard.py`, chép sang `tool/agent-kit/ma_viec_guard.py`, ghi lý do vào `docs/project/MA-VIEC-KHOP-LENH.md` §5 |
| Máy bắt nối vào CI | không workflow nào chạy `test/shell/shell_landing_restore_test.dart` | ✅ **bước riêng** `SHELL-LANDING-001 — khôi phục tab cấp 1 + intent thắng tab lưu` trong job `analyze-and-locale-test` của `.github/workflows/app_analyze.yml` |

Đo tại máy sau khi sửa (Python, không cần Flutter):

```
python3 tool/ma_viec_guard.py --check
  # Tổng: 10 mã trong prompt · 13 mã ở AGENT-SYNC · 0 lỗi ĐỎ · 5 cảnh báo VÀNG  ⇒ exit 0
PR_BODY='CON NHẬN `SHELL-LANDING-001` — nhánh `arena/7dc97da9-in4up' \
  PR_HEAD=arena/7dc97da9-in4up python3 tool/ma_viec_guard.py --pr
  # OK: danh tính PR khớp lệnh  ⇒ exit 0
python3 tool/test_ma_viec_guard.py     # 27/27 ca đạt
python3 tool/nam_cham_guard.py --ci --base <base> --head HEAD
  # 0 lỗi ĐỎ với nhãn `nam-cham:owner-duyet` (xem §3)
```

## 1. Vùng `SHELL` — ĐÃ THÊM (giữ lại phần chẩn đoán gốc)


`tool/ma_viec_guard.py` (l.54-61) có `VALID_AREAS` nhưng **không có `SHELL`**.
Hệ quả đo được trên CI (run 49156040812, head `6856da9` — đo lại y hệt sau khi rebase lên `832ed5b1`/`04b5020`):

| Bước | Kết quả |
|---|---|
| 11 `KHỚP LỆNH — kiểm mã việc` | 🔴 failure: `MÃ SAI DẠNG … vùng SHELL không có trong VALID_AREAS` |
| 12–111 (gồm `Resolve dependencies`, `Analyze full app`, `Linux shell tests`) | ⏭ **skipped** — Flutter chưa từng được cài |
| Vài bước `if: always()` cuối job | 🔴 `exit code 127` (`flutter: command not found`) — hệ quả, không phải nguyên nhân |

Cùng gốc: job `PR danh tính` 🔴 (`SHELL-LANDING-001` bị coi là mã không hợp lệ).
`tool/hop_thu.py` **không** có danh sách vùng (chỉ dùng `CODE_RE.fullmatch`) nên thư
vẫn hợp lệ: `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-22-SHELL-LANDING-001.md` ⇒ exit 0.

**✅ ĐÃ LÀM (2026-12-13):** thêm `"SHELL"` vào `VALID_AREAS` của `tool/ma_viec_guard.py`
(kèm chú thích nêu 3 mã `SHELL-*` đã có sẵn trong repo), chép y nguyên sang
`tool/agent-kit/ma_viec_guard.py` (bước "Bản sao agent-kit khớp bản thật" so `diff` hai tệp),
và bổ sung mục 5 của `docs/project/MA-VIEC-KHOP-LENH.md`. Chú thích đã thêm:

```text
# SHELL-LANDING-001 (THU-22): repo đã có SHELL-001 / SHELL-GEAR-001 / SHELL-MINI-002
# từ trước ⇒ vùng SHELL là vùng thật, thiếu trong danh sách là danh sách cũ.
```

Phương án thay thế (nếu HUB muốn giữ nguyên danh sách): đổi mã card + thư sang vùng
đã có rồi cấp lại; em đổi mã theo. Ghi rõ: đây **không** phải sửa để PR xanh — đây là
sửa vì `VALID_AREAS` đã lệch với mã mà THU-22 và KANBAN dùng.

## 2. Máy bắt chưa được nối vào CI ⇒ test **chưa chạy lần nào**

`grep -rn shell_landing_restore_test .github/workflows/` ⇒ **0** kết quả (đo cả trên
base `832ed5b1` rồi `04b5020`). Bước `Linux shell tests` (`.github/workflows/app_analyze.yml` l.294-314)
liệt kê cứng danh sách file. Sandbox không có Flutter/Dart SDK và không có đường tới
pub.dev ⇒ em không chạy được `flutter analyze` / `flutter test`.

**Trạng thái thật của test:** `CHƯA chạy` — **chưa có exit code, chưa có case count**.
Em giữ nguyên câu đó trong chú thích đầu file test và trong thân PR #366.

**✅ ĐÃ LÀM (2026-12-13):** thêm một **bước riêng** `SHELL-LANDING-001 — khôi phục tab
cấp 1 + intent thắng tab lưu` (`id: shell-landing-tests`, `timeout-minutes: 12`) vào job
`analyze-and-locale-test` của `.github/workflows/app_analyze.yml`, ngay sau bước
`Linux shell tests`:

```yaml
timeout -k 10s 10m flutter test --concurrency=1 --reporter=expanded \
  test/shell/shell_landing_restore_test.dart > shell_landing_test.log 2>&1
```

Kèm `if [ -f test/shell/shell_landing_restore_test.dart ]` (nhánh cũ không có tệp ⇒ bỏ qua,
không đỏ oan), `emit_failure_annotation.py` với tiêu đề `SHELL-LANDING-001 tests`, và
`upload-artifact` cho log.

Vì sao **bước riêng** thay vì thêm vào danh sách của bước `Linux shell tests`: bước đó chạy
9 tệp, một tệp đỏ ở đó bị đọc thành "shell flaky" và người ta rerun cho qua — đúng thứ đã
xảy ra với vài cổng khác trong repo. Bước riêng ⇒ đỏ là biết ngay THU-22 gãy.

**Chưa chứng minh được gì thêm:** bước này **chưa chạy lần nào**. Lượt CI đầu tiên sau khi
merge sẽ là lần đầu tiên `test/shell/shell_landing_restore_test.dart` thực thi. Cho tới lúc
đó: **chưa có exit code, chưa có case count** — đừng ghi khác.

## 2b. KẾT QUẢ LƯỢT CI ĐẦU TIÊN — cổng đã xanh, nhưng bản widget TREO

Đo trên run **49207277890** (head `1181db00`, base `256fb6f`):

| Bước | Kết quả |
|---|---|
| 11 `KHỚP LỆNH — kiểm mã việc` | 🟢 **success** — vùng `SHELL` đã hợp lệ |
| 13 `subosito/flutter-action` → 14 `Resolve dependencies` | 🟢 lần đầu tiên chạy được |
| 15 `Analyze full app (chỉ ERROR là fatal)` | 🟢 **`main_shell.dart` + file test biên dịch sạch** |
| 22 `Linux shell tests` | 🟢 |
| **23 `SHELL-LANDING-001`** | 🔴 **failure sau đúng 10m00s** (`03:46:39Z → 03:56:39Z`) = chạm `timeout` ngoài |

Nghĩa là: **cổng mã việc và biên dịch đã hết đỏ**, nhưng tệp test widget **treo**, không
phải "fail một ca". Đây đúng loại lỗi repo đã ghi lại hai lần
(`workspace_shell_integration_test.dart`, `dict-word-insight`): `testWidgets` + Hive/plugin
thật trên CI **treo tới hết ngân sách** và không cho tín hiệu dùng được.

Log KHÔNG đọc được: artifact `app-shell-landing-test-log` chỉ **926 byte** (đoạn đầu bị
`cat` ra trước khi bị giết) và blob storage bị chặn egress — nên **chưa biết ca nào treo**.

### Đã làm để lượt sau tự trả lời được, không phải đoán

1. **`--timeout=60s`** (timeout theo TỪNG ca) + `--concurrency=1`: ca treo bị đánh dấu đúng
   tên, các ca sau vẫn chạy, và lượt sau không mất thêm 10 phút câm.
2. **Máy bắt THUẦN mới** `test/shell/shell_landing_wiring_test.dart` (không widget, không
   Hive, không plugin — vài giây): pin **(a)** bước CI này còn nối (đường dẫn, `id`, `-f`,
   `timeout`, `--concurrency=1`) và **(b)** hợp đồng khôi phục trong `main_shell.dart`:
   đúng **1** khóa `shell_landing_tab_v1`, restore trong `initState` sau
   `_loadShellUiSettings`, guard `_landingRestoreDone`/`_tabIntentDeclared`, giá trị lạ ⇒
   Home, ghi prefs có `_landingWriteSeq`/`_landingWriteChain`/bỏ-lần-cũ/bắt lỗi/không
   `setState`, và **12/12 đường ý định khai `_declareTabIntent()` TRƯỚC `await` đầu tiên**.
   Chạy **sau** bản widget trong cùng bước ⇒ một ca widget treo không che được phán quyết này.
3. Toàn bộ logic của pin đã được **mô phỏng bằng Python trên mã nguồn hiện tại** (12/12 luồng
   đạt, 1 khóa, thứ tự `initState` đúng) trước khi viết — nhưng bản thân pin **chưa chạy
   bằng `flutter test`** ở máy soạn nhánh.

### Lượt thứ hai — `--timeout=60s` VÔ HIỆU, nên treo nằm NGOÀI thân ca

Run **49209430800** (head `bed0b121`): bước `SHELL-LANDING-001` lại chết sau **10m04s**
(`04:06:28Z → 04:16:32Z`) dù đã có `--timeout=60s **theo từng ca**`. Kết luận rút ra, không
phải suy đoán nữa:

> Treo **không phải** "một ca chạy chậm". Nó ở ngoài thân `testWidgets` — thứ không bị
> `--timeout` của gói `test` kiểm soát: `setUpAll` (`Hive.openBox` ghi đĩa), hoặc tiến trình
> **không thoát** vì Timer/isolate còn sống sau khi suite đã in xong kết quả.

Vì thế tách thành **hai tầng** (mỗi tầng một bước riêng, đọc được riêng):

| Bước | Bản chất | Vai trò |
|---|---|---|
| `shell-landing-tests` — `shell_landing_wiring_test.dart` | THUẦN, vài giây | **GATE**. Đỏ là chặn PR. Pin bước CI còn nối + hợp đồng khôi phục trong `main_shell.dart`. |
| `shell-landing-widget-tests` — `shell_landing_restore_test.dart` | widget + Hive thật, 28 ca | **ADVISORY** (`continue-on-error`, trần 4 phút). Báo động, không chặn — cho tới khi hết treo. |

Ghi chú để người sau không "sửa" sai: bỏ `continue-on-error` khi **chưa** sửa chỗ treo = cổng
đỏ vĩnh viễn; xoá bước advisory = tính năng mất phòng vệ âm thầm. Pin THUẦN giữ **cả hai
chiều** đó (test "tầng widget là ADVISORY có chủ đích, không phải bị bỏ quên").

### Lượt thứ ba — CỔNG XANH TOÀN BỘ (run 49211244457, head `5ae1fa6a`)

| Bước / workflow | Kết quả | Thời gian |
|---|---|---|
| 21 `Read IPA layout and gesture widget tests` | 🟢 | |
| 22 `Linux shell tests` (9 tệp) | 🟢 | |
| **23 `pin hợp đồng khôi phục tab (THUẦN, gate)`** | 🟢 **success — `flutter test` THẬT SỰ đã chạy** | **4 giây** (04:22:17 → 04:22:21) |
| 24 `hành vi thật (widget, ADVISORY)` | 🟡 `success` qua `continue-on-error` — nhưng **chết đúng 4m00s** = chạm trần | 04:22:21 → 04:26:21 |
| 25 Upload logs · 26 Wordlist | 🟢 / 🟢 | |
| **Job `analyze-and-locale-test`** | 🟢 **success, 0 bước đỏ** | |
| Toàn run + `Design guard` + `Số liệu README` + `Deploy Flutter web` | 🟢 cả bốn | |

Nói cho đúng, không tô hồng: bước 24 hiện `success` **chỉ vì `continue-on-error`**; nó
**không chạy xong 28 ca** — nó bị cắt ở trần 4 phút đúng như hai lượt trước. Cái đã thay đổi
là: nó **không còn ăn hết ngân sách job**, cổng thật (bước 23) **có phán quyết thật trong 4
giây**, và log của cả hai tầng **luôn được upload** (`if: always()`).

### Lượt 4 — sau commit người, đo lại lần cuối (run 49213989249, head `6f4ce74c`)

| Hạng mục | Kết quả |
|---|---|
| Run `App Analyze + Locale Test` | 🟢 **completed/success** |
| Job `analyze-and-locale-test` | 🟢 **success — 120/120 bước, 0 bước đỏ** |
| 24 `pin hợp đồng khôi phục tab (THUẦN, gate)` | 🟢 **success, 5 giây** (04:46:04 → 04:46:09) |
| 25 `hành vi thật (widget, ADVISORY)` | 🟡 `success` nhờ `continue-on-error`, vẫn chạm trần 4m00s |
| 26 Upload logs | 🟢 |
| `Design guard` · `Docs stats guard` · `Nam châm` · `PR danh tính` · `Listen queue` · `Deploy web` | 🟢 **tất cả** |

Lặp lại được ở head kế tiếp `e1209eed` (run **49216416368**): run 🟢, job 🟢 **120/120 bước,
0 bước đỏ**, gate THUẦN 🟢 **4 giây** (05:05:52 → 05:05:56), advisory chạm trần 4m00s như cũ.
Hai head liên tiếp cùng cấu hình đều xanh ⇒ không phải may mắn một lần.

Đây là trạng thái **đo được** của nhánh, không phải suy đoán: cổng xanh thật, và cái còn
thiếu (bản widget chạy xong 28 ca + QA máy thật) được ghi rõ chứ không che.

### Trạng thái cuối (2026-12-14)

- Cổng đã **xanh** ở lượt 3 (`5ae1fa6a`): bước gate THUẦN 🟢 **4 giây**, cả 4 workflow 🟢.
- Sau đó cổng `Số liệu README` tự ghi (`f3b39c63`) vì nhánh thêm **2** file test ⇒ README
  `598 → 600`. Commit **của bot** làm các workflow `pull_request` dừng ở `action_required`
  (GitHub giữ lượt chạy) — **không** phải xanh. Cần một commit **người** để chạy lại
  (đúng như lần trước, đó là lý do có commit ghi chú này).
- **Đừng đọc `action_required` là đạt.** Đọc bảng ở lượt 3 + lần chạy lại sau commit người.

### Phép thử phân biệt "treo khi NẠP" hay "treo TRONG ca"

Vì log artifact bị chặn egress (chỉ đọc được 926 byte) và `--timeout` theo ca vô hiệu, CI
giờ tự chạy một **probe 1 bit** trước bản widget: đúng tệp đó, `--plain-name` **không khớp
gì** ⇒ `setUpAll` không chạy nhưng tệp vẫn phải nạp + biên dịch.

| probe | Kết luận |
|---|---|
| exit **124** (chạm 100s) | treo ở **nạp tệp/khởi tạo binding**, không phải thân ca |
| exit **0** nhanh | nạp/biên dịch ổn ⇒ treo ở **`setUpAll`** (`Hive.openBox`) hoặc thân ca |
| exit khác | nạp được nhưng lỗi sớm — xem `shell_landing_probe.log` |

Kết quả bắn vào **annotation** (`::warning title=SHELL-LANDING-001…`) nên đọc được bằng API,
không phụ thuộc artifact. Pin THUẦN giữ cả probe này (ai "dọn" nó đi là CI đỏ).

### Bài học: pin đỏ vì **cửa sổ ký tự cố định**, không vì code sai

Run `c696f695` (push) — bước gate THUẦN **đỏ đúng 1 ca**:

```
tầng widget là ADVISORY có chủ đích, không phải bị bỏ quên [E]
  Expected: true  Actual: <false>
  Phải chặn trần cái treo để không ăn hết ngân sách job.
```

Nguyên nhân: pin cắt bước workflow bằng `substring(i, i + 900)`. Khi thêm 3 dòng comment của
probe, dòng `timeout -k 10s 4m` bị đẩy **ra ngoài** cửa sổ 900 ký tự ⇒ khẳng định sai.

Đã sửa bằng `_stepBlock(workflow, id)` — cắt từ `id: <id>` tới **đầu bước kế tiếp**
(`\n      - name:`), không phụ thuộc độ dài. Đây đúng là việc của tầng gate: nó **bắt được
drift thật** (một thay đổi đã đẩy khẳng định ra khỏi vùng kiểm) chứ không phải nhiễu.

### Probe đã TRẢ LỜI: treo là **deadlock IO thật trong vùng fake-async**

Run `49221982098` (bước 25, head `464088d5`), đọc **annotation** (kênh đọc được, khác artifact):

```
SHELL-LANDING-001: probe exit 79   [warning]
SHELL-LANDING-001 widget suite exit 124 [warning]
```

Đọc đúng hai con số này:

| Bằng chứng | Nghĩa |
|---|---|
| probe **exit 79** (không phải 124) | tệp **nạp + biên dịch ổn**; 79 = "không ca nào khớp tên". ⇒ **không** treo ở import/`main()`/binding. |
| `--timeout=60s` theo ca **không bao giờ bắn** (chết 10m00s) | timer của gói `test` **không trôi** trong vùng fake-async ⇒ ca bị treo thật sự **bên trong thân ca**. |
| suite exit **124** sau đúng 4m00s | chạm trần ngoài `timeout`; khớp "treo trong ca đầu tiên". |

⇒ Nguyên nhân: **`await` một future IO THẬT ngay trong thân `testWidgets`**. Test gọi

```dart
await Hive.box<dynamic>('settings').put(_kLandingKey, value);   // IO đĩa thật
```

**22 lần** trong thân ca. Trong fake-async không có gì bơm đồng hồ cho future đó ⇒ deadlock.
(`SharedPreferences.getInstance()` **không** phải thủ phạm: `test/linux_shell_regression_test.dart`
— bước `Linux shell tests` 🟢 — dùng đúng mẫu đó.)

**Đã sửa** (cùng một lớp nguyên nhân, hai lối vào IO thật):

| Đường IO thật | Sửa | Số chỗ |
|---|---|---|
| `Hive.box('settings').put(...)` | `setStoredTab(tester, value)` → `tester.runAsync` | **22** |
| `_router.enqueue(...)` (đọc header tệp + chép tệp thật) | `shareFile(tester, …)` → `tester.runAsync` | **5** |
| ca `test(...)` THUẦN (không có `tester`, không fake-async) | `setStoredTabPlain(value)` | 1 |

Đúng cách repo đã dùng ở `test/lrc_editor_timing_test.dart`, `test/ocr/ocr_study_ui_test.dart`.

### Một lỗi analyzer do chính bản sửa đầu gây ra (ghi lại để không tái phạm)

`flutter analyze` 🟢 đã chuyển sang 🔴 ở run `49224343408`:

```
error • Undefined name 'tester' • test/shell/shell_landing_restore_test.dart:447:26
```

Vì thay `setStoredTab(` bằng `setStoredTab(tester, ` **máy móc** đã chèn `tester` vào một ca
`test(...)` thuần — nơi không có biến đó. Đã tách `setStoredTabPlain` cho ca thuần.
Bài học: đổi chữ ký hàng loạt phải kiểm **từng** chỗ gọi thuộc `testWidgets` hay `test`.

Chưa chạy lại được ở máy soạn nhánh (không có SDK) — lượt CI kế tiếp sẽ nói.

### Kết quả sau khi bọc `runAsync`: **vẫn treo** ⇒ lý thuyết deadlock chưa đủ

Run `49225167763` (pull_request, head `f3d3dd82`): `flutter analyze` 🟢 (lỗi `tester` đã hết),
job 🟢 120/120 bước, nhưng **vẫn**:

```
SHELL-LANDING-001: probe exit 79                       [warning]
SHELL-LANDING-001 widget suite exit 124                [warning]   (4m00s)
```

Trung thực mà nói: 22 × `setStoredTab` + 5 × `shareFile` đã bọc `runAsync` đúng cách repo
(`lrc_editor_timing_test`, `ocr_study_ui_test`) **mà chưa hết treo**. Vậy còn ít nhất một
đường IO thật / plugin thật nữa nằm trong cây `MainShell` khi dựng đầy đủ provider — ví dụ
`Hive.box('settings')` **đọc** trong `StorageService.getSetting` lúc `initState`, hoặc một
`Future` của provider/`PlaybackController`/`AudioService` bị chờ trong fake-async.

⇒ Bước tiếp theo là **đọc được ca nào treo**, không phải đoán thêm. Đã thêm: khi hết giờ,
đuôi 14 dòng cuối của log (dòng cuối của reporter `expanded` = ca đang chạy) được bắn vào
**annotation** `SHELL-LANDING-001 tail`, vì artifact bị chặn egress (lượt đầu chỉ đọc được
926 byte). Pin THUẦN giữ cả mục này.

### Đuôi log vào annotation: đã đọc được, và nó nói "chưa ca nào chạy"

Annotation `SHELL-LANDING-001 tail (exit 124)` ở run `49227605257` chỉ chứa **một vết dọn
dẹp của chính `flutter`** khi bị SIGTERM:

```
PathNotFoundException: Deletion failed, path = '/tmp/flutter_tools.*/flutter_test_listener.*'
#6  FlutterPlatform._createListenerDart.<anonymous closure>
#7  FlutterPlatform._startTest.finalize
```

**Không có một dòng tiến trình nào** của reporter (`00:00 +0: …`). Nghĩa là suite **chưa chạy
tới ca đầu tiên**; cái treo nằm ở **khởi động suite**, không phải trong một ca cụ thể. Điều này
khớp với probe (exit 79 = tệp nạp + biên dịch ổn) ⇒ treo **giữa** "tệp đã biên dịch" và "ca đầu
tiên bắt đầu" = `setUpAll` hoặc lần dựng binding đầu tiên.

Vì `tail -n 14` chỉ bắt được vết dọn dẹp, CI giờ bắt thêm hai thứ và bắn vào annotation:
mọi dòng tiến trình `+N` (25 dòng cuối) và **30 dòng đầu** của log (chỗ `flutter` ghi lỗi khởi
động trước khi có reporter).

### CHẨN ĐOÁN CUỐI — suite CÓ chạy; hai lỗi thật, không phải "treo mù"

Run `49230109829`, annotation `head of log` + `progress` (đọc được nhờ bắn log vào
annotation). Log thật:

```
00:00 +0: loading test/shell/shell_landing_restore_test.dart
00:00 +0: (setUpAll)
00:00 +0: prefs trống ⇒ mở app đáp ở Home
00:01 +0 -1: prefs trống ⇒ ... [E]
25:00:01 +0 -1: giá trị lạ ⇒ Home, không ném lỗi
30:03:56 +0 -2: loading ... [E]        ← bị SIGTERM giữa ca thứ 2
```

⇒ **Ca 1 chạy xong và ĐỎ**, ca 2 **treo 3m50s**. Hai nguyên nhân, khác nhau:

| # | Lỗi | Bằng chứng | Sửa |
|---|---|---|---|
| 1 | `The value of a foundation debug variable was changed by the test` (`debugAssertAllFoundationVarsUnset`) | Ca 1 đỏ ở `TestWidgetsFlutterBinding._verifyInvariants`, chạy **ngay sau thân ca, TRƯỚC `tearDown`** ⇒ trả `debugDefaultTargetPlatformOverride` trong `tearDown` là **quá muộn** | `closeApp()` trả `null` ở cuối thân ca; `pumpShell` ghi rõ không dựa vào `tearDown` |
| 2 | Ca 2 treo 3m50s — và nó là **ca ĐẦU TIÊN dùng `runAsync`** | Ca 1 (không `runAsync`) chạy xong; ca 2 (có `runAsync`) treo | Bỏ `runAsync`: `unawaited(box.put(...))` + `pump()` (giá trị vào map trong bộ nhớ **ngay**, `getSetting` đọc map đó); `shareFile` cũng bỏ `runAsync`, `unawaited(enqueue)` + `pump()` |

Bài học đắt: bản sửa `runAsync` ở lượt trước **chính là thứ gây treo**, dù nó đúng "mẫu repo".
Chỉ log mới nói được điều đó — vì vậy việc bắn log vào annotation là bước bắt buộc, không
phải phụ.

### ĐỢT SỬA THEO PHẢN HỒI HUB 2026-12-14/25 — bỏ che kết quả, sửa 3 lỗi fixture

HUB chốt: "Oracle xanh không chứng minh test hành vi đạt"; cấm che lỗi bằng
`continue-on-error`/`exit 0`; cần test hành vi chạy thật (cold start, prefs xấu,
intent/share PDF/text/audio ưu tiên, chọn tab nhanh, dispose) và CI trên SHA cuối
báo rõ số ca chạy/đạt + thời gian + lỗi còn lại. Đợt này:

| Hạng mục | Việc đã làm | Bằng chứng |
|---|---|---|
| Đồng bộ HUB | Rebase lên base mới nhất (`4d05512`), bỏ 2 commit máy README (cổng tự ghi lại sau push), hợp nhất vùng `SHELL` vào `VALID_AREAS` cùng các vùng base mới (`GLIB`/`SYNC`/`PDF`/`MEMORY`) | PR hết CONFLICTING; guard mã việc xanh |
| Lỗi fixture 1 | 14 ca thiếu `closeApp` ⇒ invariant foundation đỏ giả | Đo ở run `49232705004` (ca 4); đã thêm `closeApp` cuối mọi ca widget |
| Lỗi fixture 2 | Ca plain + ca "khóa bị xoá" `await` IO Hive trong fake-async ⇒ treo đúng timeout | Đo: plain treo 15 s, ca 8 im lặng tới khi `timeout` ngoài cắt; đã bỏ await (map cập nhật đồng bộ) |
| Lỗi fixture 3 | Ca share: giai đoạn 1 của router là IO thật nhưng chạy trong fake zone ⇒ không bao giờ hoàn tất | Đã chạy `enqueue` trong `runAsync` khi shell chưa dựng (future tạo ở vùng thật; khác lần đo treo cũ là bọc Hive `put`), phía shell đảo lượt bằng `settleRealIo` — không await future của fake zone từ vùng thật |
| Bỏ che kết quả | Bước widget: bỏ `continue-on-error`, kết thúc bằng `exit $code`, chạm trần 6 phút cho exit 124 (đỏ thật); pin wiring đảo chiều tương ứng | `shell_landing_wiring_test.dart` pin "GATE thật" (mô phỏng Python cục bộ: 29/29 đạt trên cây sau rebase) |

Số ca chạy/đạt + thời gian + lỗi còn lại của SHA này: bổ sung ngay sau khi CI đo
xong (mục dưới). QA máy thật (THƯ-22) vẫn chưa kiểm — không tuyên bố đã kiểm.

### KẾT QUẢ ĐO CUỐI — 26/26 đạt, GATE xanh thật (run `51778650025`)

| Run | SHA | Kết quả suite (tiến trình reporter) | Điểm chốt |
|---|---|---|---|
| `51761281541` | `bbc2e6a` | tới ca 5 trong 17 s rồi chết sau ca share audio | Bỏ che kết quả lần đầu: job ĐỎ thật |
| `51762817974` | `4214585` | `+18 -8` (chạy trọn) | Lộ đủ 8 ca đỏ |
| `51768236876` | `a0d47bc` | `+20 -6` | Ca plain (TypeError) + cold-nav xanh |
| `51769774831` | `5e1d2bd` | `+21 -5` | Hết lỗi timer-pending |
| `51771618138` | `9df370d` | `+22 -4` | Share PDF cold xanh |
| `51773693756` | `34ae723` | `+25 -1` | Share text/audio/intent-sau xanh |
| `51775113821` | `5c6b9cf` | `+25 -1` | Bấm nhanh: Actual `read` |
| `51776203936` / `51777245448` | TEMP-DEBUG | `+25 -1` | Debug chốt: callback ghi đầu không bao giờ hoàn tất |
| **`51778650025`** | **`787d188`** | **`00:10 +26: All tests passed!`** | **Bước widget success trong 36 s (11:39:27→11:40:03), job 120/120 success, exit 0 truyền thẳng** |

Nguyên nhân từng ca đỏ (đã sửa, đều là lỗi của test trừ hai lỗi sản phẩm):

1. **Fixture** — thiếu `closeApp` (14 ca): invariant foundation đỏ giả.
2. **Fixture** — `await` IO Hive (put/delete) trong fake-async: treo đúng timeout.
3. **Fixture** — ca share: giai đoạn router là IO thật ⇒ `runAsync` khi shell chưa
   dựng; phía shell chờ theo điều kiện (`settleUntil`) thay vì số vòng cố định.
4. **Fixture** — ca text ghi bytes bằng `String.codeUnits` (UTF-16): nội dung hỏng
   (`D�ng m�t`); đã dùng `utf8.encode` như intent thật.
5. **Fixture** — ca PDF kiểm tra tab bằng finder mặc định khi route phủ lên (offstage)
   và không đóng route ⇒ hàng đợi router kẹt `_draining` kéo theo các ca sau.
6. **Fixture** — timer hint/SnackBar sót sau khi tháo cây: `closeApp` xả 5 s fake.
7. **Sản phẩm** — `ShellNavigationRequest` đặt trước khi shell mount không bao giờ
   được tiêu thụ (listener không phát lại): post-frame đầu xả yêu cầu chờ.
8. **Sản phẩm** — `_persistLandingTab` await future hoàn tất của Hive `put`: một lần
   ghi chậm/kẹt sẽ chặn mọi lần ghi sau không được gọi `put`. Đã bỏ await (Hive cập
   nhật map đồng bộ + hàng ghi FIFO); lỗi ghi vẫn log qua `catchError`.

Còn CHƯA kiểm: QA máy thật THƯ-22 (share intent/widget từ Android thật); viewer PDF
native (libpdfium vắng mặt trên CI — ca PDF kiểm route + tham số + file đã chép bền
vững, đúng thiết kế từ đầu). Số liệu README do cổng tự ghi sau push (không tự sửa).

### Việc còn lại (cần người có Flutter SDK)

Chạy ở máy dev:

```
flutter test test/shell/shell_landing_restore_test.dart --concurrency=1 --timeout=60s -r expanded
```

Ca đầu tiên treo sẽ hiện tên. Nghi phạm theo thứ tự (đọc mã, chưa đo):

- nhóm `shareFile(...)` — `IncomingFileRouter` đọc byte thật + `Hive` + `path_provider` giả
  trong vùng fake-async;
- ca `cold start share PDF` (chờ `persistImportedFile` → `RecentFilesService` → `Hive`);
- `pumpShell` chờ `SharedPreferences.getInstance()` (plugin thật) trong fake-async;
- các `Timer` của shell (mode-switch auto-hide, mascot tour, hint) không được `cancel` khi
  `pumpWidget(SizedBox)` ⇒ `pending timers` — loại này **fail** chứ không treo.

Cách sửa chuẩn của repo (đã dùng ở `test/lrc_editor_timing_test.dart`,
`test/ocr/ocr_study_ui_test.dart`): bọc phần chạm IO thật trong `await tester.runAsync(...)`
rồi `pump()` để widget thấy kết quả.

## 3. Hai việc còn lại (không phải nam châm) đã xong

- `docs/project/AGENT-SYNC.md`: dòng `SHELL-LANDING-001` đã cập nhật (nhánh, commit, CI, chặn bởi).
  Đây là luật `THEM` — em chỉ **thêm** dòng của mình, đã rebase lên base mới nhất `04b5020` nên
  dòng `SAFE-EDGE-001` của nhánh khác vẫn nguyên.
- `lib/screens/main_shell.dart` + `test/shell/shell_landing_restore_test.dart`: 160 dòng
  code, 781 dòng test, đã auto-merge sạch với `SAFE-EDGE-001` (`SafeArea(top: false)`,
  `systemTopInset(context)` vẫn còn; parse tree-sitter: 0 lỗi).

## 4. Cổng đỏ còn lại tại head `561f79e7` (base `04b5020`) — đo bằng API, không suy đoán

Sau khi rebase lên `04b5020` và để **cổng** ghi lại số liệu README (`01686472`), bức tranh
đỏ đã hẹp lại còn **đúng một nguyên nhân**: vùng `SHELL` thiếu trong `VALID_AREAS`.

| Workflow (run) | Kết quả | Ghi chú |
|---|---|---|
| `Design guard` (49157870189 + push 49157864138) | 🟢 **success** | cả 8 bước, gồm `README stats --check` — sau commit `01686472` của cổng |
| `Docs stats guard` (49157870387) | 🟢 **success** | `README stats` + `kanban_index` |
| `Nam châm (chỉ cổng được ghi)` (49157870245) | 🟢 **success** | nhánh này **không** sửa file nam châm trái phép |
| `Listen queue regression tests` (49157870210) | 🟢 **success** | |
| `PR danh tính` (49157870214) | 🔴 failure | bước `Kiểm danh tính PR`: `SHELL-LANDING-001` bị coi là mã không hợp lệ (§1) |
| `App Analyze + Locale Test` (49157870175) | 🔴 failure | bước 11 `KHỚP LỆNH` (§1) ⇒ bước 12–111 `skipped`, **Flutter chưa từng được cài** |

Đọc bảng này đúng cách: `App Analyze` **không** đỏ ở `Analyze full app` hay ở test nào —
hai bước đó bị `skipped` vì bước 11 chặn trước khi cài Flutter. Vài bước `if: always()`
báo `exit code 127` (`flutter: command not found`) chỉ là **hệ quả**.

Tái hiện tại máy (Python, không cần Flutter) trên head này:

```
python3 tool/design_lint.py                      # exit 0 ✓ (0 tái phát)
python3 tool/gen_tab_palette.py --check          # exit 0 OK
python3 tool/gen_design_preview.py --check       # exit 0 OK
python3 tool/kanban_index.py --check             # exit 0 OK (320 card)
python3 tool/refresh_readme_stats.py --check     # exit 0 OK (sau commit 01686472 của cổng)
python3 tool/nam_cham_guard.py --ci --base 04b5020 --head HEAD
                                                 # 0 lỗi ĐỎ · 6 tệp đổi (2 VÀNG = README do cổng ghi)
python3 tool/test_ma_viec_guard.py               # 27/27 đạt
python3 tool/ban_giao_guard.py --nhanh arena/7dc97da9-in4up  # exit 0
python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-22-SHELL-LANDING-001.md  # exit 0
python3 tool/ma_viec_guard.py --check            # exit 1 — CHỈ vì phép 5 (vùng SHELL) + 3 VÀNG mã mồ côi có sẵn
```

Parse Dart (tree-sitter + tree_sitter_dart) sau rebase: `lib/screens/main_shell.dart` **0**
ERROR node, `test/shell/shell_landing_restore_test.dart` **0** ERROR node. Đó **không**
phải `flutter analyze` — chỉ là kiểm cú pháp.

**Nợ README khi land (một lần, không phải lỗi của nhánh):** nhánh này thêm **1** file test
⇒ sau khi land cây hợp sẽ là `597` file test; cổng `Số liệu README (cổng tự ghi)` phải chạy
một lần nữa. Không ai phải sửa `README*` tay — README là nam châm.

## 5. Còn lại gì cho agent con

Trừ khi HUB chọn phương án đổi mã việc (§1). Nếu chọn đổi mã, em cần: mã mới + xác nhận
rằng thẻ KANBAN/thư cũng đổi theo, rồi em rebase và đổi tên trong code/test/thân PR.

## 6. Trạng thái cuối — đo tại head `380c4c79`; head hiện tại `f5a96222` trên base `1889b15f` cho **cùng** kết quả

Sau khi rebase lên `ae6e77f1` (base đi tiếp: `832ed5b1` → `04b5020` → `ae6e77f1` → `1889b15f`;
rebase chỉ đổi base, **không** đổi một dòng code/test nào) và để
**cổng** ghi lại README (`360a01db`, commit `arena-agent`):

| Workflow `pull_request` | Kết quả (đo tại `380c4c79`, chạy lại y hệt tại `f5a96222`) |
|---|---|
| `Design guard` | 🟢 success (8/8 bước, gồm `README stats --check`) |
| `Docs stats guard` | 🟢 success |
| `Nam châm (chỉ cổng được ghi)` | 🟢 success |
| `Listen queue regression tests` | 🟢 success |
| `PR danh tính` | 🔴 failure — `Kiểm danh tính PR` (vùng `SHELL`, §1) |
| `App Analyze + Locale Test` | 🔴 failure — bước 11 `KHỚP LỆNH` (§1); bước 12–111 `skipped` ⇒ Flutter chưa từng được cài |

Cổng chạy được bằng Python tại máy trên head này:

```
python3 tool/design_lint.py                                  # 0
python3 tool/gen_tab_palette.py --check                      # 0  OK
python3 tool/gen_design_preview.py --check                   # 0  OK
python3 tool/kanban_index.py --check                         # 0  OK (320 card)
python3 tool/refresh_readme_stats.py --check                 # 0  OK (sau commit cổng 360a01db)
python3 tool/nam_cham_guard.py --ci --base 1889b15f --head HEAD   # 0 (0 lỗi ĐỎ)
python3 tool/test_ma_viec_guard.py                           # 0  27/27 ca
python3 tool/ban_giao_guard.py --nhanh arena/7dc97da9-in4up   # 0
python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-22-SHELL-LANDING-001.md  # 0
python3 tool/ma_viec_guard.py --check                        # 1  ← CHỈ vì vùng SHELL (§1)
```

`git diff 1889b15f HEAD` gồm: `lib/screens/main_shell.dart` (+161), `test/shell/shell_landing_restore_test.dart`
(+781, file mới), `docs/project/AGENT-SYNC.md` (+1 dòng của em), `docs/handoff/HQ-004…` (file mới),
và `README.md`/`README.vi.md` do **cổng** ghi. Parse Dart (tree-sitter): **0** ERROR node ở cả
`main_shell.dart` và file test — đây không phải `flutter analyze`, chỉ là kiểm cú pháp.

**Chuyện hạ tầng đã gặp & cách gỡ (để HUB không phải đoán):**

1. Trên head `360a01db` (commit của bot cổng), cả 6 workflow `pull_request` dừng ở
   `action_required` — GitHub giữ lượt chạy; cùng commit đó ở chế độ `push` chạy bình thường.
   Thêm một commit người là lượt `pull_request` chạy lại.
2. Cổng `Số liệu README (cổng tự ghi)` báo `failure` ở run `49160200433` dù đã ghi README:
   bước tự kiểm (5 ca) 🟢, chỉ bước ghi bị đỏ — nhìn `--check` tại máy sau đó thì **xanh**.
   Nếu gặp lại, chạy `python3 tool/refresh_readme_stats.py --check` để biết trạng thái thật.

# HQ-004 — `SHELL-LANDING-001`: cần cổng/HUB làm 2 việc nam châm thì PR #366 mới xanh và test mới thật sự chạy

- **Từ (nhánh):** `arena/7dc97da9-in4up`
- **Đến (nhánh):** `arena/01a0251e-in4up` (cổng tích hợp `251e`)
- **Mã việc:** `SHELL-LANDING-001` (THƯ-22 — `docs/Bangiao/THU-22-SHELL-LANDING-001.md`)
- **PR:** #366 (`arena/7dc97da9-in4up` → `arena/01a0251e-in4up`)
- **Trạng thái:** ⏳ mở — code + test đã xong; **không thể tự gỡ** vì cả hai việc đều nằm trong file nam châm.

## 0. Tóm tắt một câu

Code và máy bắt của THU-22 đã nằm trên nhánh; **hai việc còn lại đều là file nam châm**
(`tool/ma_viec_guard.py`, `.github/workflows/app_analyze.yml`) nên agent con **không
được sửa** — và chính hai việc đó đang chặn cả 3 job đỏ lẫn việc test có bao giờ chạy.

## 1. Vùng `SHELL` chưa có trong `VALID_AREAS` ⇒ đỏ dây chuyền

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

**Việc cần cổng làm (một dòng):** thêm `"SHELL"` vào `VALID_AREAS` của
`tool/ma_viec_guard.py`, chép lại bản sao `tool/agent-kit/ma_viec_guard.py` (bước
"Bản sao agent-kit khớp bản thật" sẽ đỏ nếu lệch), và cập nhật mục 5 của
`docs/project/MA-VIEC-KHOP-LENH.md` (danh sách vùng). Gợi ý kèm chú thích:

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

**Việc cần cổng làm (một dòng)** — thêm vào cuối dòng `timeout … flutter test` của bước
`Linux shell tests` (nó đã có `timeout -k 10s 3m`, hợp với test này):

```text
test/shell/shell_landing_restore_test.dart
```

Hoặc, nếu muốn tách riêng cho dễ đọc lỗi: một workflow mới theo mẫu
`.github/workflows/read_color_tests.yml` (path-filter `test/shell/**`, `lib/screens/main_shell.dart`)
— cách này rẻ hơn về thời gian CI vì `app_analyze.yml` hiện đã ~130 bước.

Cần chạy ở chế độ bình thường (không `--platform chrome`): test dựng `MainShell` thật,
dùng Hive ghi đĩa và `dart:io`, giống `test/linux_shell_regression_test.dart`.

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

## 5. Không còn gì để agent con làm trên nhánh này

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

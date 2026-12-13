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

## 4. Hai cổng đỏ **có sẵn trên base**, không phải hồi quy của nhánh này

| Cổng | Trên base `832ed5b1` | Trên nhánh này (rebase lên `04b5020`) |
|---|---|---|
| `README stats --check` | 🔴 (base `832ed5b1`: `['**481,628** lines', '**596** *_test.dart files']`) | 🔴 do nhánh thêm **1** file test + 796 dòng: `['**482,626** lines', '**597** *_test.dart files']`. Đây là **cửa sổ hẹp**: commit `9e788cd` của **cổng** đã ghi đúng số của cây hợp tại thời điểm đó (Design guard **xanh** ở run 49156806375), nhưng base đổi tiếp (`04b5020`) và nhánh này thêm file test ⇒ lệch lại. Cổng `Số liệu README (cổng tự ghi)` sẽ ghi lại sau khi land ⇒ không cần ai sửa README tay. |
| `Design guard` | 🟢 trên base | 🔴 **cùng bước `README stats --check`** (design_lint / tab palette / preview đều 🟢). Không phải lỗi thiết kế. |

Tái hiện tại máy trên nhánh này:

```
python3 tool/refresh_readme_stats.py --check     # exit 1 (đo: lib 481,628 dòng · 596 test)
python3 tool/design_lint.py                      # exit 0 ✓ (0 tái phát)
python3 tool/gen_tab_palette.py --check          # exit 0 OK
python3 tool/gen_design_preview.py --check       # exit 0 OK
python3 tool/kanban_index.py --check             # exit 0 OK (320 card)
python3 tool/nam_cham_guard.py --ci --base 04b5020 --head HEAD
                                                 # 0 lỗi ĐỎ (2 VÀNG = commit README của cổng)
python3 tool/ma_viec_guard.py --check            # exit 1 — chỉ vì phép 5 (vùng SHELL) + 3 VÀNG mã mồ côi có sẵn
python3 tool/test_ma_viec_guard.py               # 27/27 đạt
python3 tool/ban_giao_guard.py                   # exit 0
```

Đề nghị: cổng `Số liệu README (cổng tự ghi)` chạy lại **sau khi** hai việc ở §1–§2
vào `251e` — khi đó `README stats` tự xanh, không cần ai sửa README tay.

## 5. Không còn gì để agent con làm trên nhánh này

Trừ khi HUB chọn phương án đổi mã việc (§1). Nếu chọn đổi mã, em cần: mã mới + xác nhận
rằng thẻ KANBAN/thư cũng đổi theo, rồi em rebase và đổi tên trong code/test/thân PR.

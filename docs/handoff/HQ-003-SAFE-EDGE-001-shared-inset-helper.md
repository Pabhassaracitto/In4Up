# HQ-003 — `SAFE-EDGE-001`: bàn giao phần cổng/README cho nhánh tích hợp

- **Từ (nhánh):** `arena/7f4a4c37-in4up` (SAFE-EDGE-001, THƯ 19)
- **Đến (nhánh):** `arena/01a0251e-in4up` (cổng tích hợp `251e`)
- **Mã việc:** `SAFE-EDGE-001`
- **Trạng thái:** ⏳ mở (2 việc còn nợ, xem §2–§3)

## 1. Cổng `ma_viec_guard.py` — KHÔNG còn cần nhánh con sửa (đã tự xong ở base)

Lần nhận việc đầu tiên (2026-12-12), `VALID_AREAS` chưa có vùng `SAFE` nên dòng
`AGENT-SYNC` bắt buộc để nhận `SAFE-EDGE-001` bị **ĐỎ** ngay ở phép 5 — và cách
"sửa" duy nhất khi đó là đổi mã lệch khỏi THU-19/KANBAN, đúng thứ cổng sinh ra
để chặn. Nhánh con đã thêm `"SAFE"` (kèm chú thích) để gỡ chặn.

**Nay không cần nữa:** base `da360f4` (`fix(gate): công nhận vùng LISTEN và
SAFE đã được cấp việc`) đã tự thêm `SAFE`. Nhánh này đã **rebase lên `da360f4`
và bỏ hẳn phần sửa `tool/` của mình**:

```
git diff origin/arena/01a0251e-in4up HEAD -- tool/     # ⇒ rỗng
```

Hệ quả: không còn xung đột nam châm (`tool/*.py` = `CAM`) và không cần nhãn
`nam-cham:owner-duyet` cho nhánh này.

```
BASE_SHA=origin/arena/01a0251e-in4up HEAD_SHA=HEAD \
  PR_HEAD=arena/7f4a4c37-in4up python3 tool/nam_cham_guard.py --ci
# 18 tệp đổi · 0 lỗi ĐỎ (2 VÀNG README = cổng README tự ghi, không tính agent con)  ⇒ exit 0
python3 tool/ma_viec_guard.py --check    # exit 0, 0 Đỏ, 3 Vàng "mã mồ côi" có sẵn
python3 tool/test_ma_viec_guard.py       # 27/27 ca đạt (base đã nâng 25 → 27)
```

## 2. README stats — nợ CÓ SẴN trên base, nhánh con không tự sửa

`tool/refresh_readme_stats.py --check` **đỏ y hệt trên `origin/arena/01a0251e-in4up`
(`da360f4`)** khi chưa có commit nào của nhánh này:

```
[FAIL] README.md: thiếu/sai số liệu -> ['1.40.2+47']
```

Đo trên `da360f4`: `pubspec.yaml` = `1.40.2+47`, nhưng README chỉ có
`1.39.0+44` (badge dòng 29 + bảng dòng 89) và không có chuỗi `1.40.2+47`.
Cổng `Số liệu README (cổng tự ghi)` tự bổ sung dòng/file nhưng **không** cập
nhật số version ⇒ tự nó không gỡ được. README là nam châm ⇒ nhánh con không
sửa; đề nghị cổng sửa (`refresh_readme_stats.py` nên ghi cả version từ
`pubspec.yaml`).

Vì vậy `Docs stats guard` / `Design guard` (bước `README stats --check`) đỏ ở
**cả base lẫn nhánh** — không phải hồi quy của `SAFE-EDGE-001`.

## 3. `lib/screens/main_shell.dart` — ĐÃ sửa (khác bản bàn giao trước)

Bản HQ-003 trước ghi "shell không cần sửa". **Sai**, đã sửa lại sau khi đọc mã
nguồn `Scaffold` (fetch `packages/flutter/lib/src/material/scaffold.dart`):

- `Scaffold` chỉ `removeTopPadding: widget.appBar != null`. Shell **không** dùng
  `Scaffold.appBar:` (thanh trên là hàng tự dựng trong `body`) ⇒ `padding.top`
  vẫn còn, `SafeArea` của body chừa đỉnh, còn thanh tự dựng thì **không** ⇒
  thanh nằm dưới vùng giờ/pin/tai thỏ, đồng thời có dải trống thừa phía trên.
- Nay: `SafeArea(top: false, bottom: false)` cho body + thanh trên cộng
  `systemTopInset(context)` (`MediaQuery.viewPaddingOf.top`, hàm mới trong
  `lib/utils/system_insets.dart`).

## 4. Việc của cổng khi hấp thụ

1. Chạy `python3 tool/refresh_readme_stats.py` (và sửa để ghi cả version) — §2.
2. Không cần áp lại gì từ `tool/` của nhánh (đã bỏ) — §1.
3. QA máy thật vẫn là hạng mục **chưa kiểm** (sandbox không có Flutter SDK/thiết
   bị): xoay ngang, tai thỏ, gesture + 3 nút, iOS home indicator, bàn phím,
   fullscreen video.

## 5. Vì sao cổng README tự sửa vẫn để đỏ (đo được, không suy đoán)

Ba workflow cùng đỏ trên mọi nhánh, kể cả base:

| workflow | bước đỏ | đo được |
|---|---|---|
| `Docs stats guard` | `Check README stats` | `refresh_readme_stats.py --check` → `[FAIL] README.md: thiếu/sai số liệu -> ['1.40.2+47']` |
| `Design guard` | `README stats --check` | cùng phép kiểm trên |
| `Số liệu README (cổng tự ghi)` | `Ghi số liệu nếu lệch` | `readme_stats_fix.py --ap-dung` trên cây sạch `da360f4`: **0 tệp đổi**, chỉ in 4+3 cảnh báo "dòng đã đổi câu chữ" |

Nguyên nhân gốc (2 lỗi trong cổng, KHÔNG phải do nhánh con):

1. `readme_stats_fix.py` chỉ thay các mẫu **đã có sẵn trong README**; mẫu cũ
   (`**31** self-contained`, `**665 files**`, `**118** cards in flight, **34**
   proposed`) đã bị đổi câu chữ trong README ⇒ không mẫu nào khớp ⇒ cổng in cảnh
   báo và **không ghi gì** ⇒ `--check` vẫn đỏ vĩnh viễn.
2. Chuỗi version: `check()` đòi `f"{s['version']}"` = `1.40.2+47`, nhưng README
   ghi version dạng `1.39.0+44` trong câu văn (`pubspec-1.39.0+44`, bảng dòng 89)
   — không có mẫu thay ⇒ kể cả khi (1) được sửa, version vẫn đỏ.

Đề nghị (thuộc `tool/*.py` + `README*` = nam châm, cổng phải tự làm): cho
`readme_stats_fix.py` thay theo **số liệu đo được** thay vì theo câu, và thêm
mẫu version hiện hành; hoặc hạ `version` khỏi `check()` nếu README cố ý chỉ ghi
version phát hành gần nhất.

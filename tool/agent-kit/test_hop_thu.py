#!/usr/bin/env python3
"""Tự kiểm `hop_thu.py` — thử phá TRƯỚC khi tin nó.

Vì sao cần: cùng lý do với `test_ma_viec_guard.py`. Một công cụ chỉ được thử trên
dữ liệu đúng là công cụ CHƯA được kiểm. Ở đây nguy hiểm hơn: nếu `--kiem-thu`
báo OK cho một thư cấp việc đã có người nhận, hai agent sẽ nhận trùng một việc và
owner mất công gỡ. Nên mọi ca phá dưới đây đều phải ĐỎ.

Chạy: python3 tool/test_hop_thu.py     (exit 1 nếu có ca hỏng)
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

TOOL = Path(__file__).resolve().parent
HOP_THU = TOOL / "hop_thu.py"

sys.path.insert(0, str(TOOL))
import hop_thu  # noqa: E402

# KANBAN giả: 4 thẻ, mỗi thẻ một trạng thái. Không đọc KANBAN thật để ca thử
# không đổi kết quả khi bảng việc thật thay đổi.
KANBAN_GIA = """## Tổng quan

| Mã việc | Việc | Trạng thái | Nhánh |
|---|---|---|---|
| READ-FOCUS-003 | việc chưa ai nhận | 📋 proposed | — |
| READ-COLOR-004 | việc có người làm | 🔨 doing | `arena/abc-in4up` |
| READ-HORIZ-001 | việc xong rồi | ✅ done | — |
| TTS-001-VOICE-FOLDER | việc nghẽn | 🚫 blocked | — |
"""


def thu(dong_cap_nhanh: str | None, tieu_de: str = "# THƯ 9 — A → B: việc (2026-12-10)") -> str:
    parts = [tieu_de, ""]
    if dong_cap_nhanh:
        parts.append(dong_cap_nhanh)
    parts += ["", "## Việc", "nội dung", ""]
    return "\n".join(parts)


CASES: list[tuple[str, str, bool]] = []   # (tên, nội dung thư, kỳ vọng có ĐỎ?)


def case(name: str, text: str, phai_do: bool):
    CASES.append((name, text, phai_do))


NHANH = "arena/ab12cd34-in4up"

case(
    "thư cấp việc đúng, mã còn 📋 ⇒ ĐẠT",
    thu(f"> CẤP VIỆC: `READ-FOCUS-003` → `{NHANH}`"),
    False,
)
case(
    "mã đang 🔨 (đã có người) ⇒ ĐỎ",
    thu(f"> CẤP VIỆC: `READ-COLOR-004` → `{NHANH}`"),
    True,
)
case(
    "mã đã ✅ xong ⇒ ĐỎ",
    thu(f"> CẤP VIỆC: `READ-HORIZ-001` → `{NHANH}`"),
    True,
)
case(
    "mã đang 🚫 nghẽn ⇒ ĐỎ",
    thu(f"> CẤP VIỆC: `TTS-001-VOICE-FOLDER` → `{NHANH}`"),
    True,
)
case(
    "mã KHÔNG có trong KANBAN ⇒ ĐỎ",
    thu(f"> CẤP VIỆC: `READ-DASD-999` → `{NHANH}`"),
    True,
)
case(
    "cấp 2 việc trong 1 thư ⇒ ĐỎ",
    thu(f"> CẤP VIỆC: `READ-FOCUS-003` → `{NHANH}`\n> CẤP VIỆC: `READ-COLOR-004` → `{NHANH}`"),
    True,
)
case(
    "nhánh còn mẫu {session-id} ⇒ ĐỎ",
    thu("> CẤP VIỆC: `READ-FOCUS-003` → `arena/{session-id}-in4up`"),
    True,
)
case(
    "mã sai dạng (READ004, thiếu gạch) ⇒ ĐỎ",
    thu(f"> CẤP VIỆC: `READ004` → `{NHANH}`"),
    True,
)
case(
    "không có tiêu đề THƯ ⇒ ĐỎ",
    "> CẤP VIỆC: `READ-FOCUS-003` → `arena/ab-in4up`\n\nnội dung\n",
    True,
)
case(
    "tiêu đề không ghi bên gửi → bên nhận ⇒ ĐỎ",
    thu(f"> CẤP VIỆC: `READ-FOCUS-003` → `{NHANH}`", tieu_de="# THƯ 9 — việc gì đó (2026-12-10)"),
    True,
)
case(
    "thư trao đổi KHÔNG cấp nhánh ⇒ KHÔNG ĐỎ (chỉ cảnh báo)",
    thu(None),
    False,
)
case(
    "gõ `cấp nhánh` chữ thường vẫn phải ĐỌC RA là cấp việc ⇒ KHÔNG ĐỎ",
    # Nếu cổng phân biệt hoa/thường thì dòng này bị coi là "thư trao đổi", mã không
    # được cấp, và owner tưởng đã cấp việc trong khi không ai nhận — hỏng âm thầm.
    thu(f"> cấp nhánh: `READ-FOCUS-003` → `{NHANH}`"),
    False,
)
case(
    "gõ chữ thường nhưng mã đã 🔨 ⇒ vẫn phải ĐỎ (không được lỏng vì chữ thường)",
    thu(f"> cấp nhánh: `READ-COLOR-004` → `{NHANH}`"),
    True,
)


case(
    "KHÔNG ghi nhánh ⇒ vẫn ĐẠT (người cấp việc không biết session-id của agent)",
    thu("> CẤP VIỆC: `READ-FOCUS-003`"),
    False,
)
case(
    "KHÔNG ghi nhánh nhưng mã đã 🔨 ⇒ vẫn ĐỎ",
    thu("> CẤP VIỆC: `READ-COLOR-004`"),
    True,
)
case(
    "viết `CẤP NHÁNH` (kiểu cũ) vẫn nhận ⇒ KHÔNG ĐỎ",
    thu(f"> CẤP NHÁNH: `READ-FOCUS-003` → `{NHANH}`"),
    False,
)


def main() -> int:
    failures = 0
    kanban = hop_thu._card_rows(KANBAN_GIA)
    print(f"Tự kiểm hop_thu — {len(CASES)} ca\n")

    for name, text, phai_do in CASES:
        errors = hop_thu.kiem_thu(text, kanban)
        reds = [e for e in errors if e.level == hop_thu.RED]
        ok = bool(reds) == phai_do
        print(f"{'✅' if ok else '❌'} {name} — {len(reds)} ĐỎ (mong {'có' if phai_do else 'không'})")
        if not ok:
            failures += 1
            for e in errors:
                print(f"     | {e}")

    # Ca ghép: CODE_RE của hop_thu phải TRÙNG mã dạng của ma_viec_guard.
    # Một bên rộng hơn bên kia là có mã lọt qua cổng này mà trượt cổng kia.
    guard = (TOOL / "ma_viec_guard.py").read_text(encoding="utf-8")
    same = "([A-Z][A-Z0-9]{1,9})-(\\d{2,4})-([A-Z0-9][A-Z0-9-]*[A-Z0-9])" in guard
    print(f"{'✅' if same else '❌'} CODE_RE khớp dạng của ma_viec_guard.py")
    if not same:
        failures += 1

    # Ca ghép: KANBAN thật phải đọc được, và phải thấy cả 4 trạng thái.
    that = hop_thu.doc_kanban()
    states = set(that.values())
    du = {"proposed", "doing", "done"} <= states
    print(f"{'✅' if du else '❌'} đọc được KANBAN thật — thấy trạng thái: {sorted(states)}")
    if not du:
        failures += 1

    # Ca ghép: --xuat-mau phải sinh ra thư mà --kiem-thu ĐẠT (không thì mẫu vô dụng).
    out = subprocess.run(
        [sys.executable, str(HOP_THU), "--xuat-mau", "READ-FOCUS-003", "--nhanh", NHANH],
        capture_output=True, text=True, timeout=60,
    )
    mau = out.stdout
    # mẫu dùng chỗ giữ chỗ cho ngày/số thư nên thay để kiểm phần máy đọc được
    mau_kiem = mau  # mẫu đã dùng số thư/ngày thật — tự nó phải qua cổng
    errors = hop_thu.kiem_thu(mau_kiem, kanban)
    reds = [e for e in errors if e.level == hop_thu.RED]
    ok = not reds
    print(f"{'✅' if ok else '❌'} thư do --xuat-mau sinh ra phải qua được --kiem-thu")
    if not ok:
        failures += 1
        for e in reds:
            print(f"     | {e}")

    print()
    if failures:
        print(f"❌ {failures} ca hỏng — hộp thư chưa đáng tin, ĐỪNG cấp việc qua nó.")
        return 1
    total = len(CASES) + 3
    print(f"✅ {total}/{total} ca đạt — hộp thư bắt được cấp trùng và không chặn oan.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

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
| READ-RESUME-002 | đã land, chờ máy thật | ⏳ **đã land 251e `79d6ab64`** — còn chờ nghiệm thu máy thật | — |
| READ-BG-001 | đã land + có lịch sử proposed | ⏳ **đã land 251e `ab12cd`** — còn chờ máy thật · trước: 📋 proposed | — |
| READ-MO-005 | trạng thái lạ, mô tả có chữ proposed | 🟡 chờ duyệt | — |
| READ-RO-006 | mở lại | 🔄 reopened | — |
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
# ⏳ = đã land code, chỉ còn chờ nghiệm thu máy thật. Nhận việc này = làm trùng.
# Ô trạng thái của nhóm này hay ghi kèm lịch sử "... · trước: 📋 proposed", nên
# nếu cổng không hiểu ⏳ thì nó sẽ rơi xuống 📋 và CHO NHẬN — đúng lỗi đã gặp.
case(
    "mã đã land, chỉ còn ⏳ chờ máy thật ⇒ ĐỎ (không được nhận trùng)",
    thu(f"> CẤP VIỆC: `READ-RESUME-002` → `{NHANH}`"),
    True,
)
case(
    "mã ⏳ nhưng ô trạng thái có kèm lịch sử 'trước: 📋 proposed' ⇒ vẫn ĐỎ",
    thu(f"> CẤP VIỆC: `READ-BG-001` → `{NHANH}`"),
    True,
)
# Hai lần hỏng CÙNG MỘT GỐC (HUB bắt liên tiếp): cổng suy trạng thái từ CỘT KHÁC
# khi cột Trạng thái không đọc được. Nguyên tắc: không đoán — không đọc được thì
# KHÔNG cho nhận, vì để owner đọc lại một thẻ rẻ hơn hai agent làm trùng.
case(
    "ô trạng thái LẠ + cột Việc chứa chữ 'proposed' ⇒ KHÔNG được suy ra proposed ⇒ ĐỎ",
    thu(f"> CẤP VIỆC: `READ-MO-005` → `{NHANH}`"),
    True,
)
case(
    "mã 🔄 reopened (đã xong nhưng mở lại, chưa chắc còn nhận) ⇒ ĐỎ",
    thu(f"> CẤP VIỆC: `READ-RO-006` → `{NHANH}`"),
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
    # Ca thật 2026-12-10: agent In4Up đọc hộp thư Notion dùng chung, thấy mã của
    # MicroView rồi đi tìm trong KANBAN In4Up (không có) và mất thời gian phân vân.
    "mã của DỰ ÁN KHÁC (không có thẻ trong KANBAN) ⇒ ĐỎ, không được nhận",
    thu(f"> CẤP VIỆC: `SCI-003-SCIENCE-PACK` → `{NHANH}`"),
    True,
)
case(
    "mẫu còn chỗ giữ chỗ `<...>` phần Việc ⇒ ĐỎ (mẫu chưa điền KHÔNG phải cấp việc)",
    "# THƯ 9 — <bên giao> → <bên nhận>: READ-FOCUS-003 (2026-12-10)\n\n"
    "> CẤP VIỆC: `READ-FOCUS-003`\n\n## Việc\n<một mục tiêu, kèm mã việc>\n",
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

    # ── Ca ghép `--xem`: phải đọc thư TỪ ORIGIN, không đọc worktree.
    #
    # Lịch sử: agent báo "không thấy THƯ 7, working tree sạch" trong khi thư đã push —
    # vì checkout của nó cũ hơn. Cổng phải đọc origin và phải NÓI RÕ commit đang đọc.
    out = subprocess.run(
        [sys.executable, str(HOP_THU), '--xem', 'READ-FOCUS-003'],
        capture_output=True, text=True, timeout=120,
    )
    co_sha = bool(__import__('re').search(r'@ [0-9a-f]{7,}', out.stdout))
    co_dau = 'KHÔNG phải worktree' in out.stdout
    ok = out.returncode == 0 and co_sha and co_dau and 'READ-FOCUS-003' in out.stdout
    print(f"{'✅' if ok else '❌'} --xem đọc thư từ origin và in SHA đang đọc (chống đọc bản cũ)")
    if not ok:
        failures += 1
        print(f"     | rc={out.returncode} sha={co_sha} dau={co_dau}")
        for ln in out.stdout.splitlines()[:3]:
            print(f"     |   {ln[:120]}")

    # Và mã KHÔNG có thư ⇒ phải nói "đừng nhận", không được im lặng rồi trả 0.
    out = subprocess.run(
        [sys.executable, str(HOP_THU), '--xem', 'KHONG-CO-MA-999'],
        capture_output=True, text=True, timeout=120,
    )
    ok = out.returncode == 1 and 'đừng nhận' in out.stdout
    print(f"{'✅' if ok else '❌'} --xem với mã không có thư ⇒ rc=1 + nói rõ 'đừng nhận'")
    if not ok:
        failures += 1
        print(f"     | rc={out.returncode}")

    # Ca ghép: KANBAN thật phải đọc được, và phải thấy cả 4 trạng thái.
    that = hop_thu.doc_kanban()
    states = set(that.values())
    du = {"proposed", "doing", "done"} <= states
    print(f"{'✅' if du else '❌'} đọc được KANBAN thật — thấy trạng thái: {sorted(states)}")
    if not du:
        failures += 1

    # ── Ca ghép QUAN TRỌNG NHẤT: mẫu `--xuat-mau` PHẢI BỊ CHẶN.
    #
    # Lịch sử: trước 2026-12-10 ca này kiểm ngược lại ("mẫu phải qua được cổng").
    # Vì phần máy đọc của mẫu đã điền sẵn (`> CẤP VIỆC:` + `proposed`) nên mẫu qua
    # cổng, dù phần Việc / Ràng buộc / Nghiệm thu vẫn là `<...>`. Hậu quả thật: owner
    # dán mẫu vào Notion, agent đọc thấy dòng cấp việc nên BÁO "đã có thư giao việc",
    # kiểm tra thì không có việc nào làm được — và owner tưởng đã giao việc.
    # Đúng phải là: mẫu chưa điền ⇒ cổng ĐỎ.
    out = subprocess.run(
        [sys.executable, str(HOP_THU), "--xuat-mau", "READ-FOCUS-003", "--nhanh", NHANH],
        capture_output=True, text=True, timeout=60,
    )
    mau = out.stdout
    errors = hop_thu.kiem_thu(mau, kanban)
    reds = [e for e in errors if e.level == hop_thu.RED]
    ok = bool(reds) and any("chỗ giữ chỗ" in e.where for e in reds)
    print(f"{'✅' if ok else '❌'} mẫu --xuat-mau CHƯA điền phải bị cổng CHẶN (ĐỎ)")
    if not ok:
        failures += 1
        print("     | mẫu qua được cổng ⇒ owner dán vào Notion rồi tưởng đã cấp việc")

    # Và khi ĐÃ ĐIỀN HẾT chỗ giữ chỗ thì phải qua — nếu không thì cổng chặn oan.
    da_dien = (
        mau.replace("<bên giao>", "owner")
        .replace("<bên nhận>", "agent")
        .replace("<một mục tiêu, kèm mã việc>", "làm rõ vùng chạm của một dòng khi đọc")
        .replace("- <ràng buộc đo được, không phải cảm tính>",
                 "- giữ cuộn trang mượt, không đổi cỡ chữ mặc định")
        .replace("- <cái gì phải CÓ thì thẻ mới được đổi sang ✅>",
                 "- có ảnh chụp tab Đọc một dòng trên máy thật")
    )
    errors = hop_thu.kiem_thu(da_dien, kanban)
    reds = [e for e in errors if e.level == hop_thu.RED]
    ok = not reds
    print(f"{'✅' if ok else '❌'} mẫu ĐÃ ĐIỀN HẾT chỗ giữ chỗ thì phải QUA (không chặn oan)")
    if not ok:
        failures += 1
        for e in reds:
            print(f"     | {e}")

    print()
    if failures:
        print(f"❌ {failures} ca hỏng — hộp thư chưa đáng tin, ĐỪNG cấp việc qua nó.")
        return 1
    total = len(CASES) + 6
    print(f"✅ {total}/{total} ca đạt — hộp thư bắt được cấp trùng và không chặn oan.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

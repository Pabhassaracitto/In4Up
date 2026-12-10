#!/usr/bin/env python3
"""Tự kiểm HÀNG ĐỢI VIỆC (`tool/hang_doi.py`).

Điều quan trọng nhất phải kiểm KHÔNG phải "in ra danh sách", mà là:
**mã bị khoá và mã đang có người giữ KHÔNG được lọt vào danh sách nhận được.**
Nếu lọt, agent xong P1 sẽ nhận luôn READ-HORIZ-001 và phá fence của owner — im lặng.

Chạy:  python3 tool/test_hang_doi.py
"""

from __future__ import annotations

import sys
from pathlib import Path

TOOL = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOL))
sys.modules.pop("hang_doi", None)

import hang_doi as hd  # noqa: E402

CASES = []
failures = [0]


def case(name, kanban, chan, giu, phai_co, phai_khong_co):
    CASES.append((name, kanban, chan, giu, phai_co, phai_khong_co))


# ── Ca 1: trạng thái KANBAN quyết định. Chỉ proposed mới vào hàng đợi.
case(
    "chỉ `proposed` vào hàng đợi; `doing`/`done`/`blocked` bị loại",
    {"A-001": "proposed", "B-002": "doing", "C-003": "done", "D-004": "blocked"},
    {}, {},
    {"A-001"}, {"B-002", "C-003", "D-004"},
)

# ── Ca 2: khoá trong hang_doi.txt thắng KANBAN. Đây là ca bảo vệ fence owner.
case(
    "mã bị KHOÁ trong hang_doi.txt KHÔNG được vào hàng đợi (bảo vệ fence thứ tự)",
    {"READ-FOCUS-003": "proposed", "READ-HORIZ-001": "proposed"},
    {"READ-HORIZ-001": "chỉ khảo sát, chưa code"},
    {},
    {"READ-FOCUS-003"}, {"READ-HORIZ-001"},
)

# ── Ca 3: đang có người giữ cũng bị loại. Nhận chồng = hai thợ một việc.
case(
    "mã đang có NGƯỜI GIỮ (dòng AGENT-SYNC) KHÔNG được vào hàng đợi",
    {"X-001": "proposed", "Y-002": "proposed"},
    {}, {"X-001": "arena/ab12cd34-in4up"},
    {"Y-002"}, {"X-001"},
)

# ── Ca 4: khoá áp cho mã đang giữ vẫn là bị loại, không nhân đôi lý do.
case(
    "mã vừa CÓ NGƯỜI GIỮ vừa BỊ KHOÁ ⇒ vẫn bị loại (một lý do là đủ)",
    {"Z-001": "proposed"},
    {"Z-001": "khoá"}, {"Z-001": "arena/x-in4up"},
    set(), {"Z-001"},
)

# ── Ca 5: nhiều việc cùng nhận được ⇒ thứ tự phải ổn định (không nhảy lung tung).
case(
    "nhiều mã cùng nhận được ⇒ danh sách ổn định, không rỗng",
    {"M-001": "proposed", "N-002": "proposed", "O-003": "proposed"},
    {}, {},
    {"M-001", "N-002", "O-003"}, set(),
)

# ── Ca 6: hết việc ⇒ danh sách RỖNG (agent phải dừng).
case(
    "hết việc proposed ⇒ danh sách RỖNG (agent dừng, không bịa việc)",
    {"A-001": "done", "B-002": "doing"},
    {}, {},
    set(), {"A-001", "B-002"},
)


def main() -> int:
    print(f"Tự kiểm hàng đợi việc — {len(CASES) + 2} ca\n")

    goc = (hd.hop_thu.doc_kanban, hd.doc_chan, hd.dang_bi_giu)
    for name, kanban, chan, giu, phai_co, phai_khong_co in CASES:
        hd.hop_thu.doc_kanban = lambda k=kanban: dict(k)
        hd.doc_chan = lambda c=chan: dict(c)
        hd.dang_bi_giu = lambda g=giu: dict(g)

        duoc, loai = hd.hang_doi(so_luong=50)
        got = set(duoc)
        ok = phai_co <= got and not (phai_khong_co & got)
        if not ok:
            failures[0] += 1
        print(f"{'✅' if ok else '❌'} {name}")
        if not ok:
            print(f"     | phải có {sorted(phai_co)} · phải KHÔNG có {sorted(phai_khong_co)}")
            print(f"     | nhận được: {sorted(got)}")

    hd.hop_thu.doc_kanban, hd.doc_chan, hd.dang_bi_giu = goc

    # ── Ca ghép A: tệp khoá THẬT của repo không được rỗng-nghĩa.
    # Nếu ai xoá hết khoá thì READ-HORIZ-001 sẽ lọt vào hàng đợi và fence bị phá
    # trong im lặng. Ca này khoá lại điều đó.
    chan_that = hd.doc_chan()
    ok = "READ-HORIZ-001" in chan_that and chan_that["READ-HORIZ-001"].strip() != ""
    if not ok:
        failures[0] += 1
    print(f"{'✅' if ok else '❌'} tool/hang_doi.txt có khoá READ-HORIZ-001 kèm lý do")
    if not ok:
        print("     | mất khoá ⇒ agent xong P1 sẽ nhận READ-HORIZ-001 và phá fence")

    # ── Ca ghép B: trên repo thật, hàng đợi phải trả về thứ tự P1→P2→P3 và
    # KHÔNG được có READ-HORIZ-001.
    duoc, _loai = hd.hang_doi(so_luong=50)
    ok = (
        "READ-FOCUS-003" in duoc
        and "READ-RESUME-002" in duoc
        and "READ-HORIZ-001" not in duoc
        and duoc.index("READ-FOCUS-003") < duoc.index("READ-RESUME-002")
    )
    if not ok:
        failures[0] += 1
    print(f"{'✅' if ok else '❌'} repo thật: thứ tự READ-FOCUS-003 → READ-RESUME-002, không có READ-HORIZ-001")
    if not ok:
        print(f"     | nhận được: {duoc[:6]}")

    print()
    if failures[0]:
        print(f"❌ {failures[0]} ca hỏng — hàng đợi chưa đáng tin, ĐỪNG để agent tự đòi việc.")
        return 1
    total = len(CASES) + 2
    print(f"✅ {total}/{total} ca đạt — hàng đợi tôn trọng fence và không nhận trùng.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

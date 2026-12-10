#!/usr/bin/env python3
"""HÀNG ĐỢI VIỆC — agent xong việc thì tự đòi việc kế, hết thì dừng.

Vì sao có tệp này
-----------------
Owner chốt 2026-12-10: *"agent cứ đăng ký và làm trọn vẹn prompt, nhưng khi xong có
thể đòi thêm, khi hết thì ngừng"* — để không lãng phí thời gian giữa các lượt.

Nhưng "cứ nhận thêm" có một cái bẫy chết người, và owner đã tự đặt fence cho nó:
`READ-GRAMMAR-001` **P1 → P2 → P3 tuần tự**, `READ-HORIZ-001` là **khảo sát trước,
CHƯA code**. Nếu agent xong P1 rồi "tiện tay" nhận READ-HORIZ-001 thì nó phá fence —
mà phá fence thì im lặng, không ai thấy cho tới lúc nghiệm thu.

Vì vậy hàng đợi KHÔNG trả về "mã proposed đầu tiên". Nó trả về mã **được phép nhận
ngay bây giờ**, sau khi loại:

1. **Đang bị giữ** — dòng AGENT-SYNC đã có người nhận (đọc qua `ban_giao_guard`).
2. **Đang bị chặn** — có khoá `CHAN|...` trong `tool/hang_doi.txt`, kèm lý do.
3. **Của dự án khác** — không có thẻ trong `KANBAN.md`.

Cách dùng
---------
    python3 tool/hang_doi.py                 # in việc kế tiếp + lý do các mã bị loại
    python3 tool/hang_doi.py --so 3          # in 3 việc kế tiếp
    python3 tool/hang_doi.py --kiem          # exit 1 nếu không còn việc nào (agent dừng)

Exit 0 = còn việc để nhận. Exit 1 = hết việc ⇒ agent DỪNG và im lặng (luật "no news").
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

TOOL = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOL))
sys.modules.pop("hop_thu", None)

import hop_thu  # noqa: E402

REPO = TOOL.parent
CHAN = REPO / "tool/hang_doi.txt"


def doc_chan() -> dict[str, str]:
    """Đọc khoá: mã → lý do. Định dạng `<MÃ>|<lý do>` một dòng, `#` là chú thích."""
    if not CHAN.exists():
        return {}
    ra: dict[str, str] = {}
    for line in CHAN.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if "|" not in line:
            continue
        ma, ly_do = line.split("|", 1)
        ma = ma.strip()
        if ma:
            ra[ma] = ly_do.strip()
    return ra


def dang_bi_giu() -> dict[str, str]:
    """Mã đã có người nhận: đọc dòng AGENT-SYNC đang giữ việc.

    Dùng chính luật của `ban_giao_guard` để hai cổng không nói hai kiểu.
    """
    try:
        import ban_giao_guard as bg
    except ImportError:
        return {}
    if not bg.SYNC.exists():
        return {}
    ra: dict[str, str] = {}
    for _so, ma, _tt, line in bg.doc_sync(bg.SYNC.read_text(encoding="utf-8")):
        m = bg.NHANH_RE.search(line)
        ra[ma] = m.group(0) if m else "(không rõ nhánh)"
    return ra


def hang_doi(so_luong: int = 3) -> tuple[list[str], dict[str, str]]:
    """Trả về ([mã nhận được ngay], {mã bị loại: lý do})."""
    kanban = hop_thu.doc_kanban()
    chan = doc_chan()
    giu = dang_bi_giu()

    duoc: list[str] = []
    loai: dict[str, str] = {}
    for ma, trang_thai in kanban.items():
        if trang_thai != "proposed":
            continue
        if ma in giu:
            loai[ma] = f"đang có người nhận — `{giu[ma]}` (xem AGENT-SYNC)"
            continue
        if ma in chan:
            loai[ma] = f"bị khoá trong `tool/hang_doi.txt` — {chan[ma]}"
            continue
        duoc.append(ma)
    return duoc[:so_luong], loai


def main(argv: list[str]) -> int:
    so = 3
    if "--so" in argv:
        i = argv.index("--so")
        if i + 1 < len(argv) and argv[i + 1].isdigit():
            so = int(argv[i + 1])
    chi_kiem = "--kiem" in argv

    duoc, loai = hang_doi(so)

    if not duoc:
        # Hết việc ⇒ agent DỪNG, và theo luật "no news" thì không báo.
        if not chi_kiem:
            print("HẾT VIỆC — không còn mã proposed nào nhận được ngay.")
            if loai:
                print("\nBị loại (đừng nhận, đừng hỏi lại):")
                for ma, ly_do in sorted(loai.items()):
                    print(f"  · {ma}: {ly_do}")
            print("\n⇒ Theo luật: DỪNG và im lặng, không báo \"không có việc\".")
        return 1

    if not chi_kiem:
        print(f"CÒN {len(duoc)} việc nhận được NGAY (đã trừ việc có người giữ + việc bị khoá):\n")
        for i, ma in enumerate(duoc, 1):
            print(f"  {i}. {ma}")
            print(f"     đọc thư:     python3 tool/hop_thu.py --xem {ma}")
            print(f"     đăng ký:     python3 tool/hop_thu.py --nhan {ma} --nhanh <nhánh>")
            print(f"     làm xong:    python3 tool/hang_doi.py      # đòi việc kế")
        if loai:
            print(f"\nBị loại {len(loai)} mã — KHÔNG nhận:")
            for ma, ly_do in sorted(loai.items()):
                print(f"  · {ma}: {ly_do}")
        print("\nLuật: xong MỘT việc trọn vẹn (có nghiệm thu, không phải \"xong nửa\") "
              "rồi mới đòi việc kế. Không nhận chồng.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

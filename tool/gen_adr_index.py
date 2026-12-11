#!/usr/bin/env python3
"""gen_adr_index.py — sinh `docs/adr/INDEX.md`: bảng số → file.

Vì sao cần: đo 2026-12-11, `docs/adr/` có **126 file nhưng chỉ 101 số** —
**23 số bị dùng 2–3 lần** (25 file dư). Trích dẫn `ADR-0005` một mình thì
không biết trỏ về file nào. Chỉ mục này trả lời được, và đánh dấu ⚠️ số trùng.

Chế độ:
  python3 tool/gen_adr_index.py            # sinh lại INDEX.md
  python3 tool/gen_adr_index.py --check    # exit 1 nếu INDEX.md lệch/cũ
"""

from __future__ import annotations

import argparse
import collections
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ADR = ROOT / "docs" / "adr"
INDEX = ADR / "INDEX.md"
NAME_RE = re.compile(r"^(\d{4})-(.+)\.md$")


def scan() -> dict[str, list[tuple[str, str]]]:
    """{số: [(tên file, tiêu đề H1)]} — chỉ đọc các file có tên dạng NNNN-*.md."""
    by_num: dict[str, list[tuple[str, str]]] = collections.defaultdict(list)
    for f in sorted(ADR.glob("*.md")):
        if f.name == "INDEX.md":
            continue
        m = NAME_RE.match(f.name)
        if not m:
            continue
        title = ""
        try:
            for line in f.read_text(encoding="utf-8", errors="ignore").splitlines()[:14]:
                if line.startswith("# "):
                    title = line[2:].strip()
                    break
        except OSError:
            pass
        by_num[m.group(1)].append((f.name, title))
    return by_num


def render(by_num: dict[str, list[tuple[str, str]]]) -> str:
    dups = {n: v for n, v in by_num.items() if len(v) > 1}
    total_files = sum(len(v) for v in by_num.values())
    out = ["# Chỉ mục ADR — số → file (sinh tự động)", ""]
    out.append("> **Sinh bởi** `tool/gen_adr_index.py` — **đừng sửa tay**.")
    out.append("> Chạy lại sau mỗi ADR mới: `python3 tool/gen_adr_index.py`.")
    out.append(
        f"> **Vì sao có file này:** {total_files} ADR nhưng **{len(dups)} số bị dùng "
        f"nhiều lần** ({sum(len(v) - 1 for v in dups.values())} file dư). "
        "Trích một số ADR là **không đủ** — phải dùng **đường dẫn file**."
    )
    out.append("")
    out.append(f"**Tổng:** {total_files} file · {len(by_num)} số · {len(dups)} số trùng")
    out.append("")

    if dups:
        out.append(f"## Số bị trùng ({len(dups)})")
        out.append("")
        out.append("| Số | Các file cùng số |")
        out.append("|---|---|")
        for n in sorted(dups):
            cells = " · ".join(f"`{fn}`" for fn, _ in dups[n])
            out.append(f"| **{n}** | {cells} |")
        out.append("")

    out.append("## Toàn bộ — số → file")
    out.append("")
    out.append("| Số | File | Tiêu đề |")
    out.append("|---|---|---|")
    for n in sorted(by_num):
        for fn, title in by_num[n]:
            warn = " ⚠️" if len(by_num[n]) > 1 else ""
            safe = title.replace("|", "\\|")[:90]
            out.append(f"| {n}{warn} | `{fn}` | {safe} |")
    out.append("")
    return "\n".join(out)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="chỉ kiểm tra, không ghi")
    args = ap.parse_args()

    body = render(scan())
    if args.check:
        current = INDEX.read_text(encoding="utf-8") if INDEX.exists() else ""
        if current != body:
            print("[FAIL] docs/adr/INDEX.md lệch với thư mục adr/. "
                  "Chạy: python3 tool/gen_adr_index.py", file=sys.stderr)
            return 1
        print("[OK] docs/adr/INDEX.md khớp thư mục adr/")
        return 0

    INDEX.write_text(body, encoding="utf-8")
    n_files = body.count("\n") + 1
    print(f"Đã ghi docs/adr/INDEX.md ({n_files} dòng)")
    return 0


if __name__ == "__main__":
    sys.exit(main())

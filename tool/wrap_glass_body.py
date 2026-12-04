#!/usr/bin/env python3
"""Wrap a Scaffold `body:` argument in a glass backdrop without breaking parens.

Dùng cho đợt GLASS-SYNC-001: nhiều màn còn `body: SafeArea(...)` / `body:
ListView(...)` đặc, không theo công tắc gương. Script này:

  1. tìm `body:` bên trong `Scaffold(` (khớp ngoặc thật, bỏ qua chuỗi),
  2. chèn `AppGlassPageBackdrop(accentColor: AppColors.jade, child: ` ngay sau
     `body:`,
  3. chèn `)` đóng tương ứng SAU khi đối số body kết thúc,
  4. thụt lề lại phần body +2 space.

An toàn: nếu `body:` đã nằm trong `AppGlassPageBackdrop(` thì bỏ qua file đó.
Không sửa gì nếu không tìm thấy mẫu (báo "skip").

    python3 tool/wrap_glass_body.py lib/path/a.dart lib/path/b.dart
    python3 tool/wrap_glass_body.py --dry lib/path/a.dart
"""
from __future__ import annotations

import sys
from pathlib import Path

OPEN = {"(": ")", "[": "]", "{": "}"}


def match_close(text: str, open_idx: int) -> int:
    """Vị trí ngoặc đóng khớp với ngoặc mở tại `open_idx` (bỏ qua chuỗi)."""
    stack = []
    i = open_idx
    quote = None
    while i < len(text):
        ch = text[i]
        if quote:
            if ch == "\\":
                i += 2
                continue
            if ch == quote:
                quote = None
        elif ch in "'\"":
            quote = ch
        elif ch in OPEN:
            stack.append(OPEN[ch])
        elif ch in ")]}":
            if not stack or stack[-1] != ch:
                return -1
            stack.pop()
            if not stack:
                return i
        i += 1
    return -1


def expr_end(text: str, start: int, limit: int) -> int:
    """Kết thúc của một biểu thức đối số (dừng ở dấu phẩy mức 0).

    Xử lý cả `body: SafeArea(...)` lẫn `body: cond ? A() : B()` — với ternary
    thì dấu phẩy kết thúc đối số nằm SAU nhánh cuối, không phải sau `A()`.
    """
    depth = 0
    i = start
    quote = None
    while i < limit:
        ch = text[i]
        if quote:
            if ch == "\\":
                i += 2
                continue
            if ch == quote:
                quote = None
        elif ch in "'\"":
            quote = ch
        elif ch in OPEN:
            depth += 1
        elif ch in ")]}":
            depth -= 1
        elif ch == "," and depth == 0:
            return i
        i += 1
    return limit


def find_body_arg(text: str, scaffold_idx: int) -> tuple[int, int] | None:
    """Trả về (đầu đối số body, chỉ số kết thúc) trong Scaffold(...)."""
    call_open = text.index("(", scaffold_idx)
    call_close = match_close(text, call_open)
    if call_close < 0:
        return None
    depth = 0
    i = call_open + 1
    quote = None
    while i < call_close:
        ch = text[i]
        if quote:
            if ch == "\\":
                i += 2
                continue
            if ch == quote:
                quote = None
        elif ch in "'\"":
            quote = ch
        elif ch in OPEN:
            depth += 1
        elif ch in ")]}":
            depth -= 1
        elif ch == "b" and depth == 0 and text.startswith("body:", i):
            start = i + len("body:")
            while text[start] in " \n":
                start += 1
            return start, expr_end(text, start, call_close)
        i += 1
    return None


def wrap(path: Path, dry: bool) -> str:
    src = path.read_text(encoding="utf-8")
    if "AppGlassPageBackdrop(" in src:
        return "skip (đã có backdrop)"
    idx = src.find("Scaffold(")
    if idx < 0:
        return "skip (không có Scaffold)"
    found = find_body_arg(src, idx)
    if not found:
        return "skip (không thấy đối số body)"
    start, end = found

    # Mở rộng vùng thụt lề: từ đầu dòng chứa `body:` tới `end`.
    line_start = src.rindex("\n", 0, start) + 1
    indent = len(src[line_start:start]) - len(src[line_start:start].lstrip())
    pad = " " * indent

    body = src[start:end]
    inner = body.split("\n")
    # Giữ dòng đầu, thụt +2 cho các dòng sau (chỉ dòng có nội dung).
    inner = [inner[0]] + [
        ("  " + line if line.strip() else line) for line in inner[1:]
    ]
    rebuilt = "\n".join(inner)
    wrapped = (
        "AppGlassPageBackdrop(\n"
        f"{pad}  accentColor: AppColors.jade,\n"
        f"{pad}  child: {rebuilt},\n"
        f"{pad})"
    )
    out = src[:start] + wrapped + src[end:]

    if not dry:
        path.write_text(out, encoding="utf-8")
    return f"ok (body {start}→{end}, +{len(out) - len(src)} ký tự)"


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    dry = "--dry" in sys.argv
    if not args:
        print(__doc__)
        return 2
    for name in args:
        p = Path(name)
        if not p.exists():
            print(f"{name}: KHÔNG TỒN TẠI")
            continue
        print(f"{name}: {wrap(p, dry)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

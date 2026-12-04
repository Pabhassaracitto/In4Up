#!/usr/bin/env python3
"""Sinh bảng màu 5 tab trong OKLCH (GLASS-TAB-001).

Vì sao sinh bằng máy: năm màu phải cùng chroma và cùng độ tương phản trên
`surfaceModal`, chỉ khác hue. Sửa tay từng mã hex gần như chắc chắn làm lệch
một trong hai đại lượng — và lệch độ tương phản nghĩa là có tab chữ không đọc
được. Script này là nguồn: đổi HUE/CONTRAST bên dưới rồi chạy lại, dán kết quả
vào `lib/core/theme/tab_palette.dart`.

Dùng:
    python3 tool/gen_tab_palette.py
    python3 tool/gen_tab_palette.py --check   # xác nhận file Dart khớp
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

#: Nền kiểm tệp nhất mà bề mặt kính có thể nằm trên (surfaceModal).
SURFACE = "#12283C"

#: Contrast đích — 5.1 để có biên trên AA 4.5 (màn AMOLED thực tế thấp hơn).
TARGET = 5.1

#: Chroma chung — cùng "độ đậm" thì 5 màu đọc như một họ.
CHROMA = 0.135

#: (tên, hue). Home = None ⇒ trung tính (chroma 0).
TABS = [
    ("home", None),
    ("listen", 300),
    ("read", 245),
    ("understand", 80),
    ("remember", 150),
]

#: Glow = cùng hue, sáng hơn — dùng cho quầng sheen.
GLOW_L = 0.78


def _s2l(c: float) -> float:
    c /= 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _l2s(c: float) -> float:
    return 12.92 * c if c <= 0.0031308 else 1.055 * (c ** (1 / 2.4)) - 0.055


def _hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))  # type: ignore


def _rgb_to_hex(rgb) -> str:
    return "#%02X%02X%02X" % tuple(max(0, min(255, round(x))) for x in rgb)


def luminance(h: str) -> float:
    r, g, b = (_s2l(v) for v in _hex_to_rgb(h))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a: str, b: str) -> float:
    la, lb = luminance(a), luminance(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def from_oklch(L: float, C: float, H: float) -> str:
    a = C * math.cos(math.radians(H))
    b = C * math.sin(math.radians(H))
    l = L + 0.3963377774 * a + 0.2158037573 * b
    m = L - 0.1055613458 * a - 0.0638541728 * b
    s = L - 0.0894841775 * a - 1.2914855480 * b
    l, m, s = (x ** 3 for x in (l, m, s))
    r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
    g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
    bb = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    return _rgb_to_hex([255 * _l2s(max(0.0, min(1.0, v))) for v in (r, g, bb)])


def to_oklch(h: str) -> tuple[float, float, float]:
    r, g, b = (_s2l(v) for v in _hex_to_rgb(h))
    l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
    l, m, s = (math.copysign(abs(x) ** (1 / 3), x) for x in (l, m, s))
    L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    bb = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    return L, math.hypot(a, bb), math.degrees(math.atan2(bb, a)) % 360


def solve_L(H: float, C: float, target: float) -> float:
    """Độ sáng L nhỏ nhất (tối nhất) vẫn đạt contrast target trên SURFACE."""
    lo, hi = 0.30, 0.995
    for _ in range(60):
        mid = (lo + hi) / 2
        if contrast(from_oklch(mid, C, H), SURFACE) >= target:
            hi = mid
        else:
            lo = mid
    return hi


def build() -> list[dict]:
    out = []
    for name, hue in TABS:
        if hue is None:
            main = from_oklch(solve_L(0, 0.0, TARGET), 0.0, 0)
            glow = from_oklch(GLOW_L, 0.0, 0)
            out.append({"name": name, "color": main, "glow": glow,
                        "hue": 0.0, "chroma": 0.0})
            continue
        L = solve_L(hue, CHROMA, TARGET)
        main = from_oklch(L, CHROMA, hue)
        glow = from_oklch(GLOW_L, CHROMA * 0.62, hue)
        out.append({"name": name, "color": main, "glow": glow,
                    "hue": float(hue), "chroma": CHROMA})
    return out


def main() -> int:
    rows = build()
    lines = []
    for r in rows:
        c = r["color"]
        g = r["glow"]
        lines.append(
            f'  static const TabAccent {r["name"]} = TabAccent(\n'
            f'    name: \'{r["name"]}\',\n'
            f'    color: Color(0xFF{c[1:].upper()}),\n'
            f'    glow: Color(0xFF{g[1:].upper()}),\n'
            f'    hue: {r["hue"]:g},\n'
            f'    chroma: {r["chroma"]:g},\n'
            f'  );'
        )

    if "--check" in sys.argv:
        dart = (ROOT / "lib/core/theme/tab_palette.dart").read_text()
        bad = []
        for r in rows:
            for key in ("color", "glow"):
                hexv = r[key][1:].upper()
                if f"0xFF{hexv}" not in dart:
                    bad.append(f'{r["name"]}.{key} = {r[key]}')
        if bad:
            print("LỆCH giữa tool và tab_palette.dart:")
            for b in bad:
                print("   ", b)
            return 1
        print(f"OK — {len(rows)} màu tab khớp tab_palette.dart")
        return 0

    print("\n".join(lines))
    print()
    print(f"{'tab':12}{'hex':10}{'→modal':>8}{'→bgBase':>9}{'→white':>8}")
    for r in rows:
        print(f'{r["name"]:12}{r["color"]:10}{contrast(r["color"], SURFACE):>8.2f}'
              f'{contrast(r["color"], "#06121E"):>9.2f}'
              f'{contrast(r["color"], "#FFFFFF"):>8.2f}')
    hues = [r["hue"] for r in rows[1:]]
    worst = min(
        min(abs(hues[i] - hues[j]), 360 - abs(hues[i] - hues[j]))
        for i in range(len(hues)) for j in range(i + 1, len(hues))
    )
    print(f"\nΔH nhỏ nhất giữa các tab: {worst:.1f}° (cần ≥ 40)")
    return 0


if __name__ == "__main__":
    sys.exit(main())

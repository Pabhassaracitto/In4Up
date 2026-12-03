#!/usr/bin/env python3
"""Sinh preview thiết kế từ chính code Dart (DESIGN-TOKENS-001).

Vì sao sinh từ code chứ không viết tay: một trang preview gõ tay sẽ lệch
khỏi app ngay lần đổi màu đầu tiên, và trở thành lời nói dối. Script này
đọc `lib/core/theme/app_colors.dart` + `design_tokens.dart`, tính tương
phản bằng cùng công thức WCAG, và xuất một trang HTML tĩnh.

Dùng:
    python3 tool/gen_design_preview.py           # ghi docs/design/preview.html
    python3 tool/gen_design_preview.py --check   # chỉ kiểm file có khớp code
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "design" / "preview.html"


# ── Đọc hằng màu từ Dart ────────────────────────────────────────────────────
def read_colors() -> dict[str, str]:
    src = (ROOT / "lib/core/theme/app_colors.dart").read_text()
    out: dict[str, str] = {}
    for m in re.finditer(r"static const Color (\w+) = Color\(0x([0-9A-Fa-f]{8})\);", src):
        name, argb = m.group(1), m.group(2)
        out[name] = "#" + argb[2:].upper()
    return out


def read_type_scale() -> dict[str, int]:
    src = (ROOT / "lib/core/theme/design_tokens.dart").read_text()
    block = src.split("typeScale = {")[1].split("};")[0]
    return {k: int(v) for k, v in re.findall(r"'(\w+)': (\d+)", block)}


def read_line_height() -> dict[str, float]:
    src = (ROOT / "lib/core/theme/design_tokens.dart").read_text()
    block = src.split("lineHeight = {")[1].split("};")[0]
    return {k: float(v) for k, v in re.findall(r"'(\w+)': ([\d.]+)", block)}


# ── WCAG ────────────────────────────────────────────────────────────────────
def lum(hex_color: str) -> float:
    h = hex_color.lstrip("#")
    if len(h) == 8:
        h = h[2:]
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))

    def ch(c: float) -> float:
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)


def contrast(a: str, b: str) -> float:
    la, lb = lum(a), lum(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def main() -> int:
    C = read_colors()
    TS = read_type_scale()
    LH = read_line_height()

    surfaces = [
        ("canvas", C["bgBase"], "bgBase — nền gốc"),
        ("surfaceRaised", C["surfaceElevated"], "surfaceElevated — thanh / card"),
        ("surfaceOverlay", C["surfaceModal"], "surfaceModal — sheet / modal"),
    ]
    tones = [
        ("textPrimary", C["textPrimary"]),
        ("textSecondary", C["textSecondary"]),
        ("textTertiary", C["textMuted"]),
    ]
    accents = [
        ("jade (điểm nhấn)", C["jade"]),
        ("gold", C["gold"]),
        ("accentListen", C["accentListen"]),
        ("accentRead", C["accentRead"]),
        ("accentWrite", C["accentWrite"]),
        ("accentUnderstand", C["accentUnderstand"]),
        ("accentRemember", C["accentRemember"]),
        ("danger", C["danger"]),
        ("success", C["success"]),
    ]

    # ── Bảng tương phản ────────────────────────────────────────────────────
    matrix_rows = ""
    for tname, thex in tones:
        cells = ""
        for _, shex, _ in surfaces:
            r = contrast(thex, shex)
            cls = "ok" if r >= 4.5 else ("warn" if r >= 3 else "bad")
            cells += f'<td class="{cls}">{r:.2f}</td>'
        matrix_rows += (
            f'<tr><th><span class="sw" style="background:{thex}"></span>{tname}</th>'
            f"{cells}</tr>"
        )

    accent_rows = ""
    worst = max(surfaces, key=lambda s: lum(s[1]))[1]
    for aname, ahex in accents:
        r = contrast(ahex, worst)
        verdict = ("Dùng được cho cả chữ" if r >= 4.5
                   else ("Chỉ icon / viền" if r >= 3 else "KHÔNG đạt"))
        cls = "ok" if r >= 4.5 else ("warn" if r >= 3 else "bad")
        on = "#000000" if contrast("#000000", ahex) >= contrast("#FFFFFF", ahex) else "#FFFFFF"
        accent_rows += (
            f'<tr><th><span class="sw" style="background:{ahex}"></span>{aname}</th>'
            f'<td>{ahex}</td>'
            f'<td class="{cls}">{r:.2f}</td>'
            f'<td>{verdict}</td>'
            f'<td><span class="btn" style="background:{ahex};color:{on}">Aa</span></td></tr>'
        )

    # ── Trước / sau ────────────────────────────────────────────────────────
    pairs = [("#424242", "Colors.grey[800]"),
             ("#616161", "Colors.grey[700]"),
             ("#212121", "Colors.grey[900]")]
    before_after = ""
    for bad_hex, bad_name in pairs:
        r_bad = contrast(bad_hex, C["bgBase"])
        r_good = contrast(C["textMuted"], C["bgBase"])
        before_after += f"""
        <div class="ba">
          <div><div class="lbl">TRƯỚC</div>
            <div style="color:{bad_hex};font-size:15px">Chưa lưu từ nào</div>
            <code>{bad_name}</code>
            <div class="ratio bad">{r_bad:.2f}:1</div></div>
          <div><div class="lbl">SAU</div>
            <div style="color:{C['textMuted']};font-size:15px">Chưa lưu từ nào</div>
            <code>AppColors.textMuted</code>
            <div class="ratio ok">{r_good:.2f}:1</div></div>
        </div>"""

    # ── Thang chữ ──────────────────────────────────────────────────────────
    type_rows = ""
    for slot, size in TS.items():
        role = ("display" if slot.startswith("display") else
                "headline" if slot.startswith("headline") else
                "title" if slot.startswith("title") else
                "body" if slot.startswith("body") else "label")
        color = C["textPrimary"] if role in ("display", "headline", "title") else C["textSecondary"]
        type_rows += (
            f'<div class="type-row"><span style="font-size:{size}px;line-height:{LH[role]};'
            f'color:{color}">Aa · {slot}</span>'
            f'<span class="meta">{size}pt · lh {LH[role]}</span></div>'
        )

    html = f"""<!doctype html>
<html lang="vi"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>In4Up · Design tokens</title>
<style>
  :root {{
    --bg: {C['bgBase']}; --raised: {C['surfaceElevated']}; --overlay: {C['surfaceModal']};
    --ivory: {C['textPrimary']}; --muted: {C['textMuted']}; --jade: {C['jade']};
    --gold: {C['gold']}; --danger: {C['danger']};
  }}
  * {{ box-sizing: border-box; }}
  body {{ margin:0; background:var(--bg); color:var(--ivory);
         font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
         line-height:1.5; -webkit-font-smoothing:antialiased; }}
  .wrap {{ max-width: 900px; margin: 0 auto; padding: 32px 20px 80px; }}
  header {{ border-bottom:1px solid rgba(255,255,255,.07); padding-bottom:20px; margin-bottom:28px; }}
  h1 {{ font-size:26px; margin:0 0 6px; letter-spacing:-.5px; font-weight:800; }}
  .sub {{ color:var(--muted); font-size:13px; }}
  .sub code {{ color:var(--jade); }}
  h2 {{ font-size:15px; font-weight:700; margin:34px 0 12px; color:var(--ivory); }}
  h2:first-of-type {{ margin-top:0; }}
  table {{ width:100%; border-collapse:collapse; font-size:12.5px; }}
  th,td {{ text-align:left; padding:8px 8px; border-bottom:1px solid rgba(255,255,255,.06); }}
  th {{ font-weight:600; color:var(--muted); font-size:11.5px; }}
  td.ok {{ color:var(--jade); font-weight:700; }}
  td.warn {{ color:var(--gold); font-weight:700; }}
  td.bad {{ color:var(--danger); font-weight:700; }}
  .sw {{ display:inline-block; width:11px; height:11px; border-radius:3px;
         margin-right:7px; vertical-align:-1px; border:1px solid rgba(255,255,255,.18); }}
  .btn {{ display:inline-block; padding:3px 10px; border-radius:6px; font-weight:700; font-size:11.5px; }}
  .ba {{ display:grid; grid-template-columns:1fr 1fr; gap:14px; background:var(--bg);
         border:1px solid rgba(255,255,255,.07); border-radius:10px; padding:12px; margin-bottom:10px; }}
  .lbl {{ font-size:10.5px; letter-spacing:.5px; color:var(--muted); margin-bottom:5px; }}
  .ba code {{ font-size:10.5px; color:var(--muted); display:block; margin-top:4px; }}
  .ratio {{ font-size:11px; font-weight:700; margin-top:5px; }}
  .ratio.ok {{ color:var(--jade); }} .ratio.bad {{ color:var(--danger); }}
  .type-row {{ display:flex; align-items:baseline; justify-content:space-between;
               padding:7px 0; border-bottom:1px solid rgba(255,255,255,.05); }}
  .meta {{ font-size:11px; color:var(--muted); flex:none; margin-left:12px; }}
  .ladder {{ border-radius:10px; padding:16px; margin-bottom:9px;
             display:flex; justify-content:space-between; align-items:center; }}
  .dev {{ display:flex; gap:10px; font-size:12px; padding:10px 12px; border-radius:8px;
          border:1px solid rgba(255,255,255,.07); margin-bottom:7px; }}
  .dev.cur {{ border-color:{C['borderJade']}; background:rgba(83,214,189,.08); }}
  .dev b {{ width:70px; flex:none; }}
  .dev span {{ color:var(--muted); }}
  footer {{ margin-top:40px; padding-top:16px; border-top:1px solid rgba(255,255,255,.07);
            color:var(--muted); font-size:11px; }}
  .note {{ background:var(--raised); border-left:2px solid var(--gold); padding:11px 13px;
           border-radius:0 8px 8px 0; font-size:12.5px; color:{C['textSecondary']}; margin:14px 0; }}
</style></head><body><div class="wrap">

<header>
  <h1>In4Up · Design tokens</h1>
  <div class="sub">Sinh tự động từ <code>lib/core/theme/design_tokens.dart</code>
  + <code>app_colors.dart</code> — không gõ tay, nên không lệch khỏi app.</div>
</header>

<h2>Ba bậc nền — đây là “bậc thang thị giác”</h2>
{"".join(f'<div class="ladder" style="background:{h};color:{("#FFFFFF" if lum(h)<0.3 else "#000000")}"><b>{n}</b><span style="opacity:.6">{label}</span></div>' for n, h, label in surfaces)}

<h2>Chữ trên nền — đo bằng WCAG, không ước lượng</h2>
<table>
  <tr><th>Mức chữ</th>{"".join(f"<th>{n}</th>" for n, _, _ in surfaces)}</tr>
  {matrix_rows}
</table>
<div class="note">Cả ba mức chữ đạt AA (≥ 4.5:1) trên cả ba bậc nền. Nếu ai đổi màu,
con số này đổi theo và <code>tool/design_lint.py</code> sẽ đỏ.</div>

<h2>Điểm nhấn — trên nền sáng nhất ({worst})</h2>
<table>
  <tr><th>Màu</th><th>Hex</th><th>Tương phản</th><th>Kết luận</th><th>Chữ đi kèm</th></tr>
  {accent_rows}
</table>
<div class="note"><b>jade là điểm nhấn duy nhất.</b> frontend-design: “spend your
boldness in one place” — mỗi màn chỉ một phần tử mang màu nhấn, còn lại là ba mức
ngà/xám đã kiểm tương phản. Màn càng nhiều nút (AB loop, đọc + tra từ điển) thì
càng ít quyền dùng accent.</div>

<h2>Lỗi đã sửa: xám Material trên nền tối</h2>
{before_after}

<h2>Thang chữ — 15 slot, không slot nào rơi về mặc định Material</h2>
{type_rows}

<h2>Lớp thiết bị (Apple HIG)</h2>
<div class="dev"><b>compact</b><span>&lt; 600pt · lề 16pt · 1 cột · bottom nav</span></div>
<div class="dev"><b>regular</b><span>600–1023pt · lề 24pt · 2 cột · bottom nav</span></div>
<div class="dev cur"><b>large</b><span>≥ 1024pt · lề 32pt · 3 cột · <b style="width:auto;color:var(--jade)">rail dọc</b></span></div>
<div class="note">Trên 1024pt, 5 tab ở đáy buộc ngón cái đi xa nhất có thể. Rail dọc
đặt điều hướng ngay cạnh nội dung. Dưới ngưỡng đó giữ nguyên bottom nav — đổi bố cục
là đổi thói quen, chỉ đáng làm khi có chỗ thật để đổi lấy.</div>

<footer>
  Cổng CI: <code>python3 tool/design_lint.py</code> ·
  test: <code>test/theme/design_tokens_test.dart</code><br>
  Quy tắc: <code>docs/skills/design-tokens/SKILL.md</code> ·
  tra cứu: <code>docs/skills/ui-ux-pro-max</code> ·
  tư duy: <code>docs/skills/frontend-design/SKILL.md</code>
</footer>
</div></body></html>
"""

    if "--check" in sys.argv:
        if not OUT.exists():
            print(f"thiếu {OUT.relative_to(ROOT)} — chạy tool/gen_design_preview.py")
            return 1
        if OUT.read_text() != html:
            print(f"{OUT.relative_to(ROOT)} lệch code — chạy lại tool/gen_design_preview.py")
            return 1
        print("OK — preview khớp code")
        return 0

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(html)
    print(f"Wrote {OUT.relative_to(ROOT)} — {len(html)} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())

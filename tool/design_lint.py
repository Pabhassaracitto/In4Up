#!/usr/bin/env python3
"""Design lint — chặn tái phát "màu/font có vấn đề" (DESIGN-TOKENS-001).

Vì sao cần: đã đo được 333 chỗ `Colors.grey[600..900]` nằm trên nền
`#06121E`. Trong đó `grey[800]` chỉ đạt 1.88:1 và `grey[900]` 1.17:1 —
dưới ngưỡng đọc được (WCAG AA cần 4.5:1 cho chữ, 3:1 cho icon). Không có
gì bắt lỗi này vì nó vẫn là Dart hợp lệ.

Script này là cổng CI: sai màu ⇒ đỏ, chứ không phải "trông hơi tối".

Dùng:
    python3 tool/design_lint.py            # chế độ CI (exit 1 nếu có lỗi)
    python3 tool/design_lint.py --report   # chỉ in báo cáo
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

# ── Bảng màu thật của app (đồng bộ với lib/core/theme/app_colors.dart) ──────
BG_BASE = "#06121E"
SURFACE_ELEVATED = "#0B1B2B"
SURFACE_MODAL = "#12283C"

#: Ngưỡng WCAG. Chữ cần 4.5; icon/viền cần 3.0.
TEXT_MIN = 4.5
GRAPHIC_MIN = 3.0

#: Màu Material không thuộc bảng màu app — cấm dùng trực tiếp.
#: Mỗi mục kèm lý do để thông báo lỗi tự giải thích được.
FORBIDDEN = [
    (re.compile(r"Colors\.grey\[\s*[6-9]00\s*\]"),
     "Colors.grey[600-900] tối trên nền tối — dùng AppColors.textMuted"),
    (re.compile(r"Colors\.grey\.shade[6-9]00"),
     "Colors.grey.shade600-900 — dùng AppColors.textMuted"),
    (re.compile(r"Colors\.black(?!\d)(?!54)"),
     "Colors.black trần — dùng AppColors.bgBase / glassDeep"),
    (re.compile(r"Colors\.red\b"),
     "Colors.red trần — dùng AppColors.danger"),
    (re.compile(r"Colors\.green\b"),
     "Colors.green trần — dùng AppColors.success"),
    (re.compile(r"Colors\.blue\b"),
     "Colors.blue trần — dùng AppColors.accentRead"),
    (re.compile(r"Colors\.amber\b"),
     "Colors.amber trần — dùng AppColors.gold / warning"),
]

#: File được miễn: chính bảng màu, và các file đang trong lộ trình dọn.
ALLOW = {
    "lib/core/theme/app_colors.dart",
    "lib/core/theme/design_tokens.dart",
}

#: ── Baseline (ratchet) ───────────────────────────────────────────────────
#: DESIGN-TOKENS-001 đã sửa 108 chỗ grey tối ở 45 file. 239 + 73 chỗ còn lại
#: nằm trong ~150 màn chưa rà — không thể sửa mù trong một PR mà không có
#: thiết bị để nhìn. Baseline chặn SỐ LƯỢNG TĂNG LÊN: mỗi chỗ mới thêm là
#: đỏ, còn dọn được chỗ cũ thì con số này chỉ được phép giảm.
BASELINE_FILE = ROOT / "tool" / "design_lint_baseline.json"


def _luminance(hex_color: str) -> float:
    h = hex_color.lstrip("#")
    if len(h) == 8:
        h = h[2:]
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))

    def ch(c: float) -> float:
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)


def contrast(a: str, b: str) -> float:
    la, lb = _luminance(a), _luminance(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


#: Cặp (màu chữ, nền) BẮT BUỘC đạt ngưỡng — kiểm bằng số, không bằng mắt.
PALETTE = {
    "textPrimary": "#F8F4EA",
    "textSecondary": "#CBD5E1",
    "textMuted": "#94A3B8",
    "jade": "#53D6BD",
    "gold": "#F4C95D",
    "accentListen": "#6C63FF",
    "accentRead": "#2196F3",
    "accentUnderstand": "#FFB300",
    "accentRemember": "#4CAF50",
    "danger": "#EF5350",
}


def check_palette() -> list[str]:
    """Kiểm tương phản thật của bảng màu hiện tại."""
    problems: list[str] = []
    surfaces = {"bgBase": BG_BASE, "surfaceElevated": SURFACE_ELEVATED,
                "surfaceModal": SURFACE_MODAL}

    # 3 mức chữ phải đạt AA trên MỌI bậc nền.
    for tone in ("textPrimary", "textSecondary", "textMuted"):
        for sname, s in surfaces.items():
            r = contrast(PALETTE[tone], s)
            if r < TEXT_MIN:
                problems.append(
                    f"tương phản: {tone} trên {sname} chỉ {r:.2f}:1 (cần {TEXT_MIN})")

    # Accent dùng làm chữ phải đạt AA trên nền THẤP NHẤT.
    worst = max(surfaces.values(), key=lambda s: _luminance(s))
    for name, hexv in PALETTE.items():
        if name.startswith("text"):
            continue
        r = contrast(hexv, worst)
        if r < TEXT_MIN:
            level = "graphic" if r >= GRAPHIC_MIN else "KHÔNG ĐẠT CẢ HÌNH"
            problems.append(
                f"tương phản: {name} trên nền sáng nhất chỉ {r:.2f}:1 "
                f"({level}) — chỉ dùng làm icon/viền, không làm chữ")

    return problems


def check_sources() -> list[str]:
    """Tìm màu Material ngoài bảng màu trong toàn bộ lib/."""
    problems: list[str] = []
    for f in sorted((ROOT / "lib").rglob("*.dart")):
        rel = f.relative_to(ROOT).as_posix()
        if rel in ALLOW:
            continue
        text = f.read_text(errors="ignore")
        for i, line in enumerate(text.splitlines(), 1):
            if line.lstrip().startswith("//"):
                continue
            # Opt-out minh bạch: dùng khi chuỗi màu là DỮ LIỆU tài liệu
            # (trang preview in ra tên token cũ để so sánh), không phải
            # màu được vẽ. Mỗi chỗ opt-out phải nêu lý do ngay trên dòng.
            if "design-lint:ignore" in line:
                continue
            for rx, why in FORBIDDEN:
                if rx.search(line):
                    problems.append(f"{rel}:{i}: {why}")
                    break
    return problems


def check_symbols_exist() -> list[str]:
    """Bắt lỗi "Member not found" trước khi CI biên dịch.

    Đã từng lọt: design_tokens.dart dùng `AppColors.textTertiary` nhưng
    AppColors chỉ có `textMuted` — Dart hợp lệ về cú pháp, chỉ đỏ khi biên
    dịch. Kiểm ở đây thì biết ngay, không phải chờ 6 phút CI.
    """
    problems: list[str] = []
    colors = (ROOT / "lib/core/theme/app_colors.dart").read_text()
    have = set(re.findall(r"static const Color (\w+)", colors))
    for rel in ("lib/core/theme/design_tokens.dart",
                "lib/core/theme/app_theme.dart",
                "lib/screens/main_shell.dart",
                "lib/main_ui_gallery.dart"):
        f = ROOT / rel
        if not f.exists():
            continue
        used = set(re.findall(r"AppColors\.(\w+)", f.read_text()))
        missing = sorted(used - have)
        if missing:
            problems.append(f"{rel}: AppColors không có {', '.join(missing)}")
    return problems


def check_text_theme() -> list[str]:
    """TextTheme phải đủ 15 slot — thiếu slot nào là slot đó rơi về Material."""
    src = (ROOT / "lib/core/theme/design_tokens.dart").read_text()
    slots = ["displayLarge", "displayMedium", "displaySmall",
             "headlineLarge", "headlineMedium", "headlineSmall",
             "titleLarge", "titleMedium", "titleSmall",
             "bodyLarge", "bodyMedium", "bodySmall",
             "labelLarge", "labelMedium", "labelSmall"]
    missing = [s for s in slots if f"{s}:" not in src]
    return [f"TextTheme thiếu slot: {', '.join(missing)}"] if missing else []


def load_baseline() -> dict[str, int]:
    import json
    if not BASELINE_FILE.exists():
        return {}
    return json.loads(BASELINE_FILE.read_text())


def count_by_kind(problems: list[str]) -> dict[str, int]:
    """Đếm vi phạm theo NHÓM, không theo dòng — để sửa 1 chỗ không làm lệch."""
    out: dict[str, int] = {}
    for p in problems:
        if "grey" in p:
            kind = "grey_dark"
        elif "Colors.black" in p:
            kind = "black"
        elif "Colors.amber" in p:
            kind = "amber"
        elif "Colors.green" in p:
            kind = "green"
        elif "Colors.blue" in p:
            kind = "blue"
        elif "Colors.red" in p:
            kind = "red"
        else:
            kind = "other"
        out[kind] = out.get(kind, 0) + 1
    return out


def main() -> int:
    report = "--report" in sys.argv
    write_baseline = "--write-baseline" in sys.argv
    groups = {
        "bảng màu (tương phản đo bằng số)": check_palette(),
        "màu Material ngoài bảng màu": check_sources(),
        "TextTheme đủ 15 slot": check_text_theme(),
        "symbol màu có tồn tại": check_symbols_exist(),
    }

    # Ratchet: chỉ báo lỗi khi số vi phạm TĂNG so với baseline đã chốt.
    counts = count_by_kind(groups["màu Material ngoài bảng màu"])
    base = load_baseline()
    if write_baseline:
        import json
        BASELINE_FILE.write_text(json.dumps(counts, indent=2, sort_keys=True) + "\n")
        print(f"đã ghi baseline: {counts} → {BASELINE_FILE.relative_to(ROOT)}")
        return 0

    regressions = []
    for kind, n in counts.items():
        allowed = base.get(kind, 0)
        if n > allowed:
            regressions.append(f"{kind}: {n} chỗ, baseline cho phép {allowed} (+{n - allowed})")

    total = sum(len(v) for v in groups.values())
    for title, items in groups.items():
        mark = "✓" if not items else "✗"
        print(f"{mark} {title}: {len(items)} lỗi")
        for it in items[:40]:
            print(f"    {it}")
        if len(items) > 40:
            print(f"    … và {len(items) - 40} mục nữa")

    if regressions:
        print("\n✗ TÁI PHÁT (nhiều hơn baseline):")
        for r in regressions:
            print(f"    {r}")

    if report:
        return 0
    if regressions:
        print("\nSửa về token trong lib/core/theme/design_tokens.dart, "
              "hoặc giải thích vì sao cần ngoại lệ.")
        return 1
    if base:
        done = sum(base.values()) - sum(counts.values())
        print(f"\ndesign_lint: không tái phát. "
              f"(đã dọn {done}/{sum(base.values())} chỗ so với baseline)"
              if done else "\ndesign_lint: không tái phát")
    return 0


if __name__ == "__main__":
    sys.exit(main())

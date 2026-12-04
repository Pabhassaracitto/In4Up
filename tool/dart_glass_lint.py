#!/usr/bin/env python3
"""dart_glass_lint.py — chặn 3 lỗi biên dịch đã từng lọt qua CI analyze.

Bối cảnh (GLASS-SYNC-001, 2026-11-24): đợt đồng bộ «hiệu ứng gương Sara» sửa
~140 file nên 3 dạng lỗi chỉ xuất hiện khi `flutter analyze` chạy:

1. **Tên tham số không tồn tại** — ví dụ gọi `AppleGlassSurface(height: …)`
   trong khi constructor chỉ nhận `width/height` qua `SizedBox`. Dart coi đây
   là lỗi *compile*, không phải warning.
2. **Đường dẫn import sai độ sâu** — `import '../../core/theme/app_glass.dart'`
   trong `lib/features/mascot/widgets/` trỏ tới `lib/features/core/…` (không
   tồn tại). Lỗi này chỉ nổ khi file được biên dịch (CI test từng file).
3. **Thiếu `import` cho token mới** — dùng `AppColors.jade` mà không import
   `core/theme/app_colors.dart`.

Công cụ đọc mã nguồn, KHÔNG cần Dart SDK/Flutter:

    python3 tool/dart_glass_lint.py            # in + exit 1 nếu có lỗi
    python3 tool/dart_glass_lint.py --quiet    # chỉ in tổng kết

Không phụ thuộc gói ngoài. Có thể chạy trong workflow `guard` (vài giây).
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIB = ROOT / "lib"

# ── Lớp tiện ích Dart trong theme (constructor lấy tham số named) ────────────
THEME_DIRS = [LIB / "core" / "theme"]

# Tên symbol → module khai báo (để kiểm tra thiếu import)
SYMBOL_HOME = {
    "AppColors": "core/theme/app_colors.dart",
    "AppGlassSettings": "core/theme/app_glass.dart",
    "AppGlassLayer": "core/theme/app_glass.dart",
    "AppGlassTokens": "core/theme/app_glass.dart",
    "AppleGlassSurface": "core/theme/app_glass.dart",
    "AppGlassSheet": "core/theme/app_glass.dart",
    "AppGlassDialog": "core/theme/app_glass.dart",
    "AppleGlassAmbientBackdrop": "core/theme/app_glass.dart",
    "AppleBentoCard": "core/theme/app_glass.dart",
    "AppGlassPageBackdrop": "core/theme/app_glass.dart",
    "AppGlassDrawerSurface": "core/theme/glass_scaffold_surface.dart",
    "AppGlassWorkspaceHeader": "core/theme/glass_scaffold_surface.dart",
    "AppGlassOverlaySurface": "core/theme/glass_scaffold_surface.dart",
    "AppGlassBubbleSurface": "core/theme/glass_scaffold_surface.dart",
    "MiniPlayerGlassBackdrop": "core/theme/glass_scaffold_surface.dart",
    "showAppGlassModalSheet": "core/theme/glass_modal.dart",
    "showAppGlassDialog": "core/theme/glass_modal.dart",
}

# Re-export qua localized_material.dart (file UI chỉ import shim này) — không
# cần import trực tiếp glass_modal.dart.
REEXPORTED = {
    "showAppGlassModalSheet",
    "showAppGlassDialog",
}

# Bản thân các module hạ tầng/khoá thử thách được miễn luật "thiếu import".
IMPORT_EXEMPT = {
    "core/language/localized_material.dart",
    "core/theme/app_theme.dart",
}

# ── 1. Đọc constructor của các widget công khai trong theme ─────────────────
CLASS_RE = re.compile(r"class\s+(\w+)\s+extends\s+(?:Stateless|Stateful)Widget")
THIS_RE = re.compile(r"(?:super\.)?this\.(\w+)")


def match_parens(text: str, idx: int) -> int:
    """Trả về vị trí dấu ')' khớp với '(' tại `idx` (bỏ qua string)."""
    depth = 0
    i = idx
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
        elif ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return -1


def top_level_named_args(body: str) -> list[str]:
    """Liệt kê tên tham số named ở mức ngoài cùng của một call."""
    parts, depth, cur = [], 0, ""
    for ch in body:
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
        if ch == "," and depth == 0:
            parts.append(cur)
            cur = ""
        else:
            cur += ch
    if cur.strip():
        parts.append(cur)
    names = []
    for part in parts:
        m = re.match(r"\s*(\w+)\s*:", part)
        if m:
            names.append(m.group(1))
    return names


def collect_constructors() -> dict[str, set[str]]:
    sigs: dict[str, set[str]] = {}
    for folder in THEME_DIRS:
        for path in folder.glob("*.dart"):
            src = path.read_text(encoding="utf-8")
            for m in CLASS_RE.finditer(src):
                name = m.group(1)
                seg = src[m.start():]
                cm = re.search(
                    r"const\s+" + name + r"\(\{(.*?)\}\)", seg, re.S
                )
                params = set(THIS_RE.findall(cm.group(1))) if cm else set()
                sigs[name] = params | {"key"}
    return sigs


# ── 2. Kiểm tra ─────────────────────────────────────────────────────────────
def check_imports() -> list[str]:
    problems = []
    for path in LIB.rglob("*.dart"):
        src = path.read_text(encoding="utf-8")
        for m in re.finditer(
            r"""^\s*(?:import|export|part)\s+['"]([^'"]+)['"]""", src, re.M
        ):
            uri = m.group(1)
            if uri.startswith(("dart:", "package:")):
                continue
            target = (path.parent / uri).resolve()
            if not target.exists():
                line = src[: m.start()].count("\n") + 1
                problems.append(
                    f"{path.relative_to(ROOT)}:{line} import không tồn tại: {uri}"
                )
    return problems


def check_named_args(sigs: dict[str, set[str]]) -> list[str]:
    problems = []
    for path in LIB.rglob("*.dart"):
        src = path.read_text(encoding="utf-8")
        for name, allowed in sigs.items():
            for m in re.finditer(r"\b" + re.escape(name) + r"\(", src):
                end = match_parens(src, m.end() - 1)
                if end < 0:
                    continue
                for arg in top_level_named_args(src[m.end(): end]):
                    if arg not in allowed:
                        line = src[: m.start()].count("\n") + 1
                        problems.append(
                            f"{path.relative_to(ROOT)}:{line} "
                            f"{name}({arg}: …) — tham số không tồn tại"
                        )
    return problems


def check_missing_imports() -> list[str]:
    problems = []
    for path in LIB.rglob("*.dart"):
        rel = path.relative_to(LIB).as_posix()
        if rel.startswith("core/theme/") or rel in IMPORT_EXEMPT:
            continue
        src = path.read_text(encoding="utf-8")
        imports = " ".join(
            re.findall(r"""^\s*import\s+['"]([^'"]+)['"]""", src, re.M)
        )
        for symbol, home in SYMBOL_HOME.items():
            if not re.search(r"\b" + symbol + r"\b", src):
                continue
            exported_here = symbol in REEXPORTED and (
                "localized_material.dart" in imports
            )
            if home in imports or exported_here or "app_theme.dart" in imports:
                continue
            problems.append(
                f"{rel} dùng {symbol} nhưng không import {home}"
            )
    return problems


def main() -> int:
    quiet = "--quiet" in sys.argv
    sigs = collect_constructors()
    groups = [
        ("import sai đường dẫn", check_imports()),
        ("tham số constructor không tồn tại", check_named_args(sigs)),
        ("thiếu import token theme", check_missing_imports()),
    ]
    total = 0
    for label, items in groups:
        total += len(items)
        if items and not quiet:
            print(f"\n✗ {label}: {len(items)}")
            for item in items[:60]:
                print("   ", item)
            if len(items) > 60:
                print(f"    … và {len(items) - 60} mục nữa")
    checked = len(list(LIB.rglob("*.dart")))
    print(
        f"\ndart_glass_lint: {checked} file lib/ · "
        f"{len(sigs)} lớp theme · {total} lỗi"
    )
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())

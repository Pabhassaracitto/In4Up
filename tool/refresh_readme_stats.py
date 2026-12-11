#!/usr/bin/env python3
"""refresh_readme_stats.py — đo lại các số liệu README theo công thức trong
mục "How these numbers are produced" và dùng nó làm máy bắt (guard).

Chế độ:
  python3 tool/refresh_readme_stats.py            # in báo cáo số liệu hiện tại
  python3 tool/refresh_readme_stats.py --check    # kiểm tra README.md + README.vi.md
                                                 # có còn số liệu đúng; exit 1 nếu sai

Số liệu này là **đo thực tế**, không ước lượng — khớp với luật của README.
"""
import json
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def measure():
    """Return dict of repo stats, computed with the README's own formulas."""
    pubspec = (ROOT / "pubspec.yaml").read_text(encoding="utf-8", errors="ignore")
    m = re.search(r"^version:\s*(\S+)", pubspec, re.M)
    version = m.group(1) if m else "?"

    arb = sorted((ROOT / "lib" / "l10n").glob("app_*.arb"))
    arbs = len(arb)
    en = ROOT / "lib" / "l10n" / "app_en.arb"
    en_keys = 0
    if en.exists():
        d = json.loads(en.read_text(encoding="utf-8"))
        en_keys = len([k for k in d if not k.startswith("@")])

    lib_files = [p for p in (ROOT / "lib").rglob("*.dart")]
    # wc -l semantics: số ký tự newline (khớp công thức trong README)
    lib_lines = sum(p.read_bytes().count(b"\n") for p in lib_files)
    test_files = [p for p in (ROOT / "test").rglob("*_test.dart")]
    features_modules = len(list((ROOT / "lib" / "features").glob("*/")))
    features_files = len([p for p in (ROOT / "lib" / "features").rglob("*.dart")])
    adr = len([p for p in (ROOT / "docs" / "adr").glob("*.md")
               if p.name[0].isdigit()])
    plan = len(re.findall(r"^###\s+PLAN-", (ROOT / "docs" / "project" / "PLAN.md")
                          .read_text(encoding="utf-8"), re.M))
    native = 0
    # Công thức README: find native packages/*/native -name '*.cpp' -o -name '*.h'
    # | grep -vE 'llama\.cpp|audio\.cpp' | xargs wc -l
    native_roots = [ROOT / "native"] + [p for p in (ROOT / "packages").glob("*/native")]
    for root in native_roots:
        if not root.exists():
            continue
        for p in root.rglob("*"):
            if p.suffix not in (".cpp", ".h"):
                continue
            if "llama.cpp" in p.parts or "audio.cpp" in p.parts:
                continue
            native += p.read_bytes().count(b"\n")
    workflows = len(list((ROOT / ".github" / "workflows").glob("*.yml")))

    kanban_rows, kanban_status = 0, Counter()
    kb = (ROOT / "docs" / "project" / "KANBAN.md").read_text(
        encoding="utf-8").splitlines()
    try:
        start = next(i for i, l in enumerate(kb) if l.strip() == "## Tổng quan")
        end = next((i for i in range(start + 1, len(kb)) if kb[i].startswith("## ")),
                   len(kb))
        for l in kb[start:end]:
            if not l.startswith("| ") or l.startswith("| ID") or l.startswith("|---"):
                continue
            kanban_rows += 1
            cells = [x.strip() for x in l.split("|")[1:-1]]
            st = cells[2] if len(cells) >= 3 else ""
            # Marker QUYẾT ĐỊNH = marker xuất hiện SỚM NHẤT trong ô (đúng nghĩa
            # "emoji đầu tiên"). Phải khớp y hệt tool/kanban_index.py:classify.
            best, best_pos = None, None
            for e, name in [("⏳", "waiting"), ("✅", "done"), ("🔨", "doing"),
                            ("🔄", "doing"), ("📋", "proposed"), ("🚫", "blocked")]:
                pos = st.find(e)
                if pos < 0:
                    continue
                if best_pos is None or pos < best_pos:
                    best, best_pos = name, pos
            if best is not None:
                kanban_status[best] += 1
    except StopIteration:
        pass

    return {
        "version": version,
        "arb_catalogues": arbs,
        "en_keys": en_keys,
        "lib_files": len(lib_files),
        "lib_lines": lib_lines,
        "test_files": len(test_files),
        "features_modules": features_modules,
        "features_files": features_files,
        "adr_files": adr,
        "plans": plan,
        "native_lines": native,
        "workflows": workflows,
        "kanban_rows": kanban_rows,
        "kanban_status": dict(kanban_status),
    }


def fmt_en(n):
    return f"{n:,}"


def fmt_vi(n):
    return f"{n:,}".replace(",", ".")


def check(s, text, label):
    """Kiểm tra README chứa đúng giá trị đo thực tế (không chỉ có mặt)."""
    k = s["kanban_status"]
    expected = {
        "version": f"{s['version']}",
        "kanban rows": f"**{s['kanban_rows']}** rows",
        "kanban done": f"**{k.get('done', 0)}** done",
        "kanban in flight": f"**{k.get('doing', 0)}** in flight",
        "kanban waiting": f"**{k.get('waiting', 0)}** awaiting QA",
        "kanban proposed": f"**{k.get('proposed', 0)}** proposed",
        "kanban blocked": f"**{k.get('blocked', 0)}** blocked",
        "lib files": f"**{s['lib_files']}** Dart files",
        "lib lines": f"**{fmt_en(s['lib_lines'])}** lines",
        "test files": f"**{s['test_files']}** `*_test.dart` files",
        "arb catalogues": f"**{s['arb_catalogues']}** ARB catalogues",
        "en keys": f"**{s['en_keys']}** message keys",
        "adr files": f"**{s['adr_files']}** ADR files",
        "plans": f"**{s['plans']}** PLAN entries",
        "features modules": f"**{s['features_modules']}** self-contained domain modules",
        "features files": f"**{s['features_files']} files**",
        "native lines": f"**{fmt_en(s['native_lines'])}** lines",
        "workflows": f"{s['workflows']} workflows",
        "roadmap in flight": f"**{k.get('doing', 0)}** cards in flight",
        "measure date": "2026-11-29",
    }
    missing = [val for val in expected.values() if val not in text]
    if missing:
        print(f"[FAIL] {label}: thiếu/sai số liệu -> {missing}")
        return False
    return True


def check_vi(s, text, label):
    k = s["kanban_status"]
    expected = {
        "kanban rows": f"**{s['kanban_rows']}** dòng",
        "kanban done": f"**{k.get('done', 0)}** xong",
        "kanban in flight": f"**{k.get('doing', 0)}** đang làm",
        "kanban proposed": f"**{k.get('proposed', 0)}** đề xuất",
        "kanban blocked": f"**{k.get('blocked', 0)}** nghẽn",
        "lib files": f"**{s['lib_files']}** file Dart",
        "lib lines": f"**{fmt_vi(s['lib_lines'])}** dòng",
        "test files": f"**{s['test_files']}** file `*_test.dart`",
        "arb catalogues": f"**{s['arb_catalogues']}** bộ ARB",
        "en keys": f"**{s['en_keys']}** key",
        "adr files": f"**{s['adr_files']}** file ADR",
        "plans": f"**{s['plans']}** mục",
        "features modules": f"**{s['features_modules']}** module nghiệp vụ",
        "features files": f"**{s['features_files']} file**",
        "native lines": f"**{fmt_vi(s['native_lines'])}** dòng",
        "workflows": f"{s['workflows']} workflow",
        "roadmap in flight": f"**{k.get('doing', 0)}** thẻ đang làm",
        "measure date": "29-11-2026",
    }
    missing = [val for val in expected.values() if val not in text]
    if missing:
        print(f"[FAIL] {label}: thiếu/sai số liệu -> {missing}")
        return False
    return True


def main():
    s = measure()
    print("=== I4U repo stats (2026-11-29, measured) ===")
    print(f"version            : {s['version']}")
    print(f"arb catalogues     : {s['arb_catalogues']}")
    print(f"app_en keys        : {s['en_keys']}")
    print(f"lib dart files     : {s['lib_files']}")
    print(f"lib lines          : {s['lib_lines']}")
    print(f"test files         : {s['test_files']}")
    print(f"features modules   : {s['features_modules']}")
    print(f"adr files          : {s['adr_files']}")
    print(f"plans              : {s['plans']}")
    print(f"native C/C++ lines : {s['native_lines']}")
    print(f"workflows          : {s['workflows']}")
    print(f"kanban rows        : {s['kanban_rows']}  {s['kanban_status']}")

    if "--check" in sys.argv:
        print("\n=== check README numbers ===")
        ok = True
        en = (ROOT / "README.md").read_text(encoding="utf-8")
        vi = (ROOT / "README.vi.md").read_text(encoding="utf-8")
        ok &= check(s, en, "README.md")
        ok &= check_vi(s, vi, "README.vi.md")
        if ok:
            print("OK: README.md và README.vi.md khớp số liệu đo thực tế.")
            return 0
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())

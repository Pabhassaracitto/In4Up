#!/usr/bin/env python3
"""size_guard.py — bảo vệ kích thước artefact phát hành (APK/IPA/Linux/Windows).

Dùng baseline ở tool/baseline_app_sizes.json (nguồn: KANBAN card REL-1.31.0).
Quá ngân sách ⇒ exit 1 (CI đỏ), báo từng artefact chênh bao nhiêu %.

Chế độ:
  python3 tool/size_guard.py --list                     # in baseline
  python3 tool/size_guard.py <file1> <file2> ...        # so sánh với baseline
  python3 tool/size_guard.py --dir build/output         # so sánh toàn bộ file trong thư mục
  python3 tool/size_guard.py --budget-pct 10 a.apk ... # thay đổi % cho phép
"""
import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASELINE = ROOT / "tool" / "baseline_app_sizes.json"


def load_baseline():
    return json.loads(BASELINE.read_text(encoding="utf-8"))


def find_files(entries, files):
    """Gán mỗi baseline entry cho file có filename chứa token match (không phân biệt hoa/thường)."""
    found = {}
    for entry in entries:
        key = entry["key"]
        token = entry.get("match", key).lower()
        for f in files:
            if token in f.name.lower():
                found[key] = f
                break
    return found


def main():
    ap = argparse.ArgumentParser(description="size guard for release artefacts")
    ap.add_argument("files", nargs="*", help="artefact file(s) hoặc --dir")
    ap.add_argument("--dir", help="tìm artefact trong thư mục này")
    ap.add_argument("--budget-pct", type=float, default=None,
                    help="% tăng cho phép so baseline (mặc định từ baseline.json)")
    ap.add_argument("--list", action="store_true", help="in baseline rồi ra")
    args = ap.parse_args()

    data = load_baseline()
    budget = args.budget_pct if args.budget_pct is not None else data.get("budget_pct", 5.0)
    entries = data["artifacts"]

    if args.list:
        print("baseline (từ KANBAN REL-1.31.0):")
        for e in entries.values():
            print(f"  {e['key']:28s} {e['bytes']:>12,} B  ({e['bytes']/1024/1024:.1f} MB)")
        return 0

    files = []
    if args.dir:
        files = [p for p in Path(args.dir).iterdir() if p.is_file()]
    files += [Path(f) for f in args.files]

    found = find_files(list(entries.values()), files)
    missing = [e["key"] for e in entries.values() if e["key"] not in found]

    print(f"budget: +{budget:.0f}% so baseline 1.31.0")
    print(f"{'artefact':28s} {'baseline':>14s} {'actual':>14s} {'delta':>8s}  status")
    over = []
    for e in entries.values():
        key = e["key"]
        if key not in found:
            print(f"{key:28s} {e['bytes']:>14,} {'-':>14s} {'-':>8s}  MISSING (chưa tìm thấy file)")
            continue
        f = found[key]
        actual = f.stat().st_size
        delta_pct = (actual - e["bytes"]) / e["bytes"] * 100.0
        limit = budget
        status = "OK" if delta_pct <= limit else "OVER BUDGET"
        if delta_pct > limit:
            over.append((key, delta_pct))
        print(f"{key:28s} {e['bytes']:>14,} {actual:>14,} {delta_pct:+7.1f}%  {status}")

    if missing:
        print(f"\n[WARN] baseline entry chưa có file tương ứng: {missing}")
    if over:
        print(f"\n[FAIL] {len(over)} artefact vượt ngân sách:")
        for k, d in over:
            print(f"  - {k}: +{d:.1f}% (cho phép +{budget:.0f}%)")
        return 1
    print("\nOK: không có artefact nào vượt ngân sách.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

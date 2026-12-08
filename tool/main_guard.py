#!/usr/bin/env python3
"""main_guard.py — cổng chặn: `main` không được đi trước bản đã build & phát hành.

Vì sao có script này (owner 2026-08-21):

`main` là nhánh chuẩn. Nhưng từ 2026-08-21, `main` chỉ nhận **fast-forward**
từ `arena/01a0251e-in4up` — nghĩa là mọi commit vào 251e **tự động** vào `main`
mà không có bước kiểm thử build nào ở giữa. CI `App Analyze` chỉ chứng minh
**biên dịch + test**, KHÔNG chứng minh bản cài trên máy chạy được: thiếu DLL,
thiếu model, vỡ IPA, sai asset — những thứ đó chỉ lộ ra khi
`build_final_complete` đóng gói thật và người dùng cài thật.

Vì vậy luật: **`main` được đi trước tag phát hành gần nhất tối đa `max_ahead`
commit**. Vượt ngưỡng ⇒ phải tag một bản (beta cũng được) trước khi đẩy tiếp
vào `main`. Cổng này không cấm làm việc nhanh; nó chỉ cấm **tích lũy** mã chưa
từng được đóng gói và cài thử.

Chế độ:
  python3 tool/main_guard.py            # báo cáo, exit 1 nếu vượt ngưỡng
  python3 tool/main_guard.py --report   # chỉ in, luôn exit 0
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
POLICY = ROOT / "tool" / "main_guard_policy.json"


def sh(*args: str) -> str:
    return subprocess.run(
        args, cwd=ROOT, capture_output=True, text=True, check=False
    ).stdout.strip()


def load_policy() -> dict:
    if not POLICY.exists():
        return {"max_ahead": 0, "prerelease_prefix": "Beta"}
    data = json.loads(POLICY.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError(f"{POLICY.name} phải là JSON object")
    return data


def latest_release_tag() -> str | None:
    """Tag phát hành gần nhất trên `main` — chỉ đếm tag đã PUSH lên origin.

    Dùng `git describe` để lấy tag gần nhất NẰM TRONG lịch sử `main`, nên tag
    của nhánh khác không làm sai kết quả.
    """
    out = sh(
        "git", "describe", "--tags", "--abbrev=0",
        "--match", "[0-9]*", "--match", "v*",
        "origin/main",
    )
    return out or None


def ahead_count(tag: str) -> int:
    out = sh("git", "rev-list", "--count", f"{tag}..origin/main")
    return int(out) if out.isdigit() else 0


def substance(ahead: int) -> dict:
    """Đếm commit 'có chất' (feat/fix) so với chỉ docs/test/ci trong khoảng."""
    rng = f"origin/main~{ahead}..origin/main" if ahead else ""
    if not ahead or not rng:
        return {"feat": 0, "fix": 0, "docs": 0, "other": 0}
    log = sh("git", "log", "--format=%s", rng)
    counts = {"feat": 0, "fix": 0, "docs": 0, "other": 0}
    for line in log.splitlines():
        m = re.match(r"^(feat|fix|docs)\b", line)
        counts[m.group(1) if m else "other"] += 1
    return counts


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--report", action="store_true", help="chỉ in, luôn exit 0")
    args = ap.parse_args()

    policy = load_policy()
    max_ahead = int(policy.get("max_ahead", 0))

    sh("git", "fetch", "origin", "--tags", "--quiet")

    tag = latest_release_tag()
    if tag is None:
        print("[main_guard] chưa có tag phát hành nào trong lịch sử main.")
        print("[main_guard] => mọi commit trên main đều CHƯA từng được build.")
        return 0 if args.report else 1

    ahead = ahead_count(tag)
    c = substance(ahead)
    code_ahead = c["feat"] + c["fix"]

    print(f"[main_guard] tag phát hành gần nhất : {tag}")
    print(f"[main_guard] main đi trước tag      : {ahead} commit "
          f"(ngưỡng {max_ahead})")
    print(f"[main_guard] trong đó              : {c['feat']} feat · {c['fix']} fix "
          f"· {c['docs']} docs · {c['other']} khác")
    print(f"[main_guard] => commit 'có chất' chưa từng build: {code_ahead}")

    if ahead > max_ahead:
        print()
        print(f"❌ VƯỢT NGƯỠNG: main đi trước bản phát hành {ahead} commit "
              f"(tối đa {max_ahead}).")
        print("   Ý nghĩa: mã trên main đã đi xa hơn thứ từng được ĐÓNG GÓI và")
        print("   CÀI THỬ. App Analyze chỉ chứng minh biên dịch + test, KHÔNG")
        print("   chứng minh bản cài chạy được (DLL/model/IPA/asset).")
        print()
        print("   Cách xử lý — chọn một:")
        print("   a) Tag một bản beta để đóng gói thật:")
        print("        git tag -a 1.37.1-Beta <sha> -m 'beta kiểm thử'")
        print("        git push origin 1.37.1-Beta")
        print("      rồi cài thử trên máy thật trước khi đi tiếp.")
        print("   b) Hoãn không đẩy thêm vào main cho tới khi có bản build.")
        print()
        print("   KHÔNG được nâng `max_ahead` trong tool/main_guard_policy.json")
        print("   để 'cho qua' — đó là tự tắt cổng.")
        return 0 if args.report else 1

    print(f"✓ OK: main chỉ đi trước bản phát hành {ahead}/{max_ahead} commit.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

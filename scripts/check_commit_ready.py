#!/usr/bin/env python3
"""check_commit_ready.py — chạy TOÀN BỘ máy bắt cục bộ trước khi commit/push.

GLASS-SYNC-001 để lọt 5 lỗi biên dịch lên CI vì ở máy không có Flutter SDK:
các máy bắt hiện có (refresh_readme_stats, priority pack) chỉ kiểm tài liệu.
Script này gom mọi kiểm tra tĩnh chạy được bằng Python thuần:

  1. `dart_glass_lint.py`      — import sai đường dẫn, tham số constructor
                                 không tồn tại, thiếu import token theme.
  2. `refresh_readme_stats.py` — số liệu README khớp đo thực tế (dễ lệch
                                 đúng lúc thêm code: số dòng `lib/`).
  3. `generate_priority_native_pack.py --check` — pack i18n khớp file sinh.

Cách dùng:
    python3 scripts/check_commit_ready.py           # chạy tất cả
    python3 scripts/check_commit_ready.py --fix     # tự sửa README nếu lệch
                                                    # (KHÔNG tự sửa mã Dart)

Luôn exit != 0 khi còn lỗi ⇒ dùng được trong CI lẫn pre-commit hook:

    ln -sf ../../scripts/check_commit_ready.py .git/hooks/pre-commit
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PY = sys.executable


def run(label: str, cmd: list[str], fix_cmd: list[str] | None = None) -> bool:
    print(f"\n── {label} " + "─" * max(0, 58 - len(label)))
    result = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    tail = (result.stdout + result.stderr).strip().splitlines()
    for line in tail[-12:]:
        print("   ", line)
    if result.returncode == 0:
        print("    ✓ OK")
        return True
    if fix_cmd:
        print("    → tự sửa và chạy lại…")
        subprocess.run(fix_cmd, cwd=ROOT, capture_output=True, text=True)
        again = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
        if again.returncode == 0:
            print("    ✓ OK (sau khi sửa)")
            return True
    print("    ✗ FAIL")
    return False


def main() -> int:
    fix = "--fix" in sys.argv

    checks = [
        (
            "lint kính (import / tham số / token)",
            [PY, "tool/dart_glass_lint.py", "--quiet"],
            None,
        ),
        (
            "số liệu README",
            [PY, "tool/refresh_readme_stats.py", "--check"],
            [PY, "tool/refresh_readme_stats.py"] if fix else None,
        ),
        (
            "pack i18n ưu tiên",
            [PY, "tool/generate_priority_native_pack.py", "--check"],
            [PY, "tool/generate_priority_native_pack.py"] if fix else None,
        ),
    ]

    ok = True
    for label, cmd, fix_cmd in checks:
        ok = run(label, cmd, fix_cmd) and ok

    print("\n" + "=" * 62)
    if ok:
        print("SẴN SÀNG COMMIT — mọi máy bắt cục bộ đều xanh.")
        return 0
    print("CHƯA SẴN SÀNG — xem lỗi ở trên.")
    if fix:
        print("Gợi ý: `python3 scripts/check_commit_ready.py --fix` chỉ tự sửa "
              "tài liệu; lỗi mã Dart phải sửa tay.")
    return 1


if __name__ == "__main__":
    sys.exit(main())

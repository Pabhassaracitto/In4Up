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
import os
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


def announce(line: str, title: str = "main_guard") -> None:
    """In ra stdout VÀ (khi chạy trong GitHub Actions) phát ::error annotation.

    Vì sao cần: log job của GitHub Actions nằm trên blob.core.windows.net và
    thường KHÔNG tải được từ môi trường agent — chỉ annotation qua check-runs
    API là đọc được. Nếu cổng chỉ in ra stdout thì người sửa ở xa chỉ thấy
    "exit code 1" mà không biết cổng đỏ vì LÝ DO GÌ (từng xảy ra: đỏ vì clone
    nông nhưng đọc thành "main đi trước 51 commit").
    """
    print(line)
    if os.environ.get("GITHUB_ACTIONS") == "true":
        safe = line.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
        print(f"::error title={title}::{safe}")


def load_policy() -> dict:
    if not POLICY.exists():
        return {"max_ahead": 0, "prerelease_prefix": "Beta"}
    data = json.loads(POLICY.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError(f"{POLICY.name} phải là JSON object")
    return data


def is_shallow() -> bool:
    """Clone nông? Trong clone nông `git describe` mù tag vì lịch sử bị cắt."""
    return sh("git", "rev-parse", "--is-shallow-repository") == "true"


def known_release_tags() -> list[str]:
    """Tag phát hành CÓ TỒN TẠI trong clone (bất kể có nối vào main hay không)."""
    out = sh("git", "tag", "--list", "--sort=-v:refname", "[0-9]*", "v*")
    return [t for t in out.splitlines() if t.strip()]


def shipped_ancestor_match() -> tuple[str, str, int] | None:
    """(tag, commit tổ tiên, số commit đi sau) khi cây của một tổ tiên của
    `origin/main` trùng khít cây của tag phát hành đó.

    Vì sao cần: đợt content-sync nhóm-commit (vd 1.38–1.41 về main thành
    17 commit theo chức năng, 2026-12-25) tạo ra các commit MỚI với hash
    khác commit được tag — `git describe` không thấy tag 1.41.0 trong lịch
    sử main nên đếm main "đi trước 1.37.0 tới 73 commit chưa từng build",
    trong khi nội dung chính là bản 1.41.0 ĐÃ đóng gói và phát hành thật
    (cây trùng khít từng byte). Luật của cổng là "không tích lũy mã chưa
    từng được đóng gói" — mã ở đây đã được đóng gói, chỉ khác cách chia
    commit. Nhận diện bằng tree của tổ tiên gần nhất, không nâng ngưỡng.
    Kiểm tra kèm số commit đi sau tổ tiên đó so với `max_ahead` ở caller:
    chính commit sửa cổng này cũng nằm trên mốc trùng cây, nên mốc là
    tổ tiên chứ không bắt buộc là HEAD.
    """
    tag_by_tree: dict[str, str] = {}
    for t in known_release_tags():
        tree = sh("git", "rev-parse", f"{t}^{{tree}}")
        if tree and tree not in tag_by_tree:
            tag_by_tree[tree] = t
    if not tag_by_tree:
        return None
    log = sh("git", "log", "--format=%H %T", "origin/main")
    for line in log.splitlines():
        parts = line.split()
        if len(parts) != 2:
            continue
        commit, tree = parts
        tag = tag_by_tree.get(tree)
        if tag:
            out = sh("git", "rev-list", "--count", f"{commit}..origin/main")
            return tag, commit, int(out) if out.isdigit() else 0
    return None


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


def diagnose_no_tag() -> str:
    """Vì sao `git describe` không ra tag? Trả về mã chẩn đoán.

    Ba nguyên nhân KHÁC NHAU, không được gộp thành "chưa có tag phát hành":
      shallow  — clone nông, `git describe` không thấy tag (lỗi của CỔNG)
      tags     — clone có tag nhưng KHÔNG tag nào nối vào main (lỗi THẬT)
      none     — clone không có tag phát hành nào (lỗi THẬT)
    """
    if is_shallow():
        return "shallow"
    if known_release_tags():
        return "tags"
    return "none"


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

    match = shipped_ancestor_match()
    if match:
        m_tag, m_commit, m_ahead = match
        c = substance(m_ahead)
        code_ahead = c["feat"] + c["fix"]
        print(f"[main_guard] mốc đã đóng gói gần nhất theo cây: tag "
              f"{m_tag} (commit mốc {m_commit[:8]} trên main — cây trùng khít, "
              f"lịch sử khác cách chia commit do content-sync nhóm).")
        print(f"[main_guard] main đi trước mốc đó: {m_ahead} commit "
              f"(ngưỡng {max_ahead}); trong đó {c['feat']} feat · "
              f"{c['fix']} fix · {c['docs']} docs · {c['other']} khác")
        if m_ahead <= max_ahead:
            print("[main_guard] => main không đi trước bản đã đóng gói. ✓")
            return 0
        announce(
            f"main đi trước bản phát hành '{m_tag}' {m_ahead} commit "
            f"(ngưỡng {max_ahead}); {code_ahead} feat+fix chưa từng được "
            f"đóng gói. Cần tag một bản (beta cũng được) rồi cài thử máy thật.",
            title="main_guard (đỏ ĐÚNG lý do)",
        )
        return 0 if args.report else 1

    tag = latest_release_tag()
    if tag is None:
        cause = diagnose_no_tag()
        print("[main_guard] KHÔNG xác định được tag phát hành gần nhất.")
        if cause == "shallow":
            # CỔNG TỰ MÙ — không phải lỗi của repo. Báo đỏ vì lý do SAI
            # (từng xảy ra: actions/checkout mặc định fetch-depth 1 nên
            # `git describe` không thấy tag nào, cổng in "chưa có tag phát
            # hành nào trong lịch sử main" — mệnh đề sai, repository hoàn
            # toàn bình thường).
            print("[main_guard] NGUYÊN NHÂN: clone NÔNG (shallow) — cổng bị mù,")
            print("[main_guard] KHÔNG phải repository thiếu tag. Sửa bằng cách")
            print("[main_guard] lấy đủ lịch sử + tag trước khi chạy cổng:")
            print("[main_guard]     git fetch --unshallow --tags origin")
            print("[main_guard] Trong CI: actions/checkout phải có")
            print("[main_guard]     with: { fetch-depth: 0, fetch-tags: true }")
            print("[main_guard] => KHÔNG KẾT LUẬN được gì về main. exit 1 để")
            print("[main_guard]    buộc sửa cấu hình, không im lặng cho qua.")
            announce(
                "main_guard MÙ: clone nông (shallow) nên không thấy tag nào. "
                "Đây KHÔNG phải lỗi của main. Sửa: actions/checkout cần "
                "fetch-depth: 0 + fetch-tags: true.",
                title="main_guard (cổng bị mù, không phải repo hỏng)",
            )
            return 0 if args.report else 1
        if cause == "tags":
            print("[main_guard] NGUYÊN NHÂN: clone CÓ tag phát hành, nhưng KHÔNG")
            print("[main_guard] tag nào nằm trong lịch sử `origin/main`:")
            for t in known_release_tags()[:5]:
                print(f"[main_guard]     - {t}")
            print("[main_guard] => mọi commit trên main đều CHƯA từng được build.")
        else:
            print("[main_guard] NGUYÊN NHÂN: clone không có tag phát hành nào.")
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
        announce(
            f"main đi trước bản phát hành '{tag}' {ahead} commit "
            f"(ngưỡng {max_ahead}); {code_ahead} feat+fix chưa từng được "
            f"đóng gói. Cần tag một bản (beta cũng được) rồi cài thử máy thật.",
            title="main_guard (đỏ ĐÚNG lý do)",
        )
        return 0 if args.report else 1

    print(f"✓ OK: main chỉ đi trước bản phát hành {ahead}/{max_ahead} commit.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

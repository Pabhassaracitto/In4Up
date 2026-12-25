#!/usr/bin/env python3
"""Dọn nhánh đã hấp thụ — MẶC ĐỊNH CHỈ LIỆT KÊ, không xoá gì.

Học từ MicroGems (2026-08-21), port sang In4Up. Bài toán thật: **305 nhánh
`arena/*`** trên origin, phần lớn đã hấp thụ vào `251e`, không ai dọn vì không
ai chắc nhánh nào còn việc thật.

Một nhánh được coi là **đã hấp thụ** khi thoả MỘT trong ba tiêu chí:

1. **Tổ tiên** — `git merge-base --is-ancestor <nhánh> <HUB>`: land bằng ff/merge.
2. **Patch-id** — `git cherry <HUB> <nhánh>` không còn commit `+` **có nội dung**.
   Bắt được land bằng rebase (đổi SHA, giữ patch-id). Commit rỗng (kiểu "nhận
   việc") luôn hiện `+` nên phải bỏ qua, nếu không sẽ không bao giờ sạch.
3. **File khớp** — mọi file nhánh đã đổi so với merge-base đều **giống tuyệt đối**
   bản trên HUB (`git diff --quiet`). Bắt được land bằng squash hoặc
   path-checkout — chính là cách In4Up đang nghiệm thu.

**Chỉ ĐỀ XUẤT XOÁ khi** đã hấp thụ + **không còn PR mở** + im lặng ≥ N ngày
(mặc định 3). Không bao giờ đụng `main` hay chính HUB.

Ai dọn: **cổng liệt kê, owner bấm `--xoa`** sau khi xem bảng.

Cách dùng:
    python3 tool/don_nhanh.py                    # liệt kê (an toàn)
    python3 tool/don_nhanh.py --hub <nhánh>      # đổi nhánh cổng (mặc định 251e)
    python3 tool/don_nhanh.py --ngay 7           # ngưỡng im lặng
    python3 tool/don_nhanh.py --xoa              # XOÁ THẬT (chỉ owner chạy)
    python3 tool/don_nhanh.py --xoa --gioi-han 5 # xoá thử 5 nhánh trước
"""

from __future__ import annotations

import argparse
import subprocess
import sys
from dataclasses import dataclass, field

HUB_DEFAULT = "arena/01a0251e-in4up"
PREFIX = "arena/"
PROTECTED = {"main", HUB_DEFAULT}


def git(*args: str, check: bool = False) -> subprocess.CompletedProcess:
    return subprocess.run(["git", *args], capture_output=True, text=True, check=check)


def run_out(*args: str) -> str:
    return git(*args).stdout.strip()


@dataclass
class Branch:
    name: str
    sha: str
    days_idle: int
    absorbed_by: str | None = None      # "tổ tiên" | "patch-id" | "file khớp"
    open_pr: str | None = None
    reason_keep: list[str] = field(default_factory=list)

    @property
    def deletable(self) -> bool:
        return (self.absorbed_by is not None
                and self.open_pr is None
                and not self.reason_keep)


def object_present(sha: str) -> bool:
    """Object có trong repo cục bộ không? Nhánh chỉ có trên origin thì KHÔNG có.

    Đây là lỗi chết người nếu bỏ qua: `git log -1 <sha>` hỏng ⇒ trả rỗng ⇒ mọi
    phép đo (tuổi, ancestor, cherry, diff) đều sai theo hướng "trông như đã hấp
    thụ" ⇒ CỔNG ĐỀ XUẤT XOÁ NHẦM NHÁNH CÒN VIỆC. Nguyên tắc: không đo được thì
    GIỮ.
    """
    return git("cat-file", "-e", f"{sha}^{{commit}}").returncode == 0


def is_ancestor(branch: str, hub: str) -> bool:
    return git("merge-base", "--is-ancestor", branch, hub).returncode == 0


def has_content_commits(branch: str, hub: str) -> bool | None:
    """`git cherry` còn commit '+' nào có nội dung thật (không phải rỗng)?

    Trả **None** khi lệnh git lỗi (ref không phân giải được). Lỗi này từng gây
    thảm hoạ: `git cherry` hỏng ⇒ stdout rỗng ⇒ tưởng "không còn commit" ⇒ cổng
    đề xuất xoá 280 nhánh còn 234–1545 commit thật. Người gọi PHẢI coi None là
    "giữ lại".
    """
    proc = git("cherry", hub, branch)
    if proc.returncode != 0:
        return None
    out = proc.stdout.strip()
    for line in out.splitlines():
        if not line.startswith("+"):
            continue
        sha = line[1:].strip().split()[0]
        # commit rỗng (--allow-empty, kiểu "nhận việc") không tính
        stat = run_out("show", "--stat", "--format=", sha)
        if stat.strip():
            return True
    return False


def files_identical(branch: str, hub: str) -> bool | None:
    base = run_out("merge-base", hub, branch)
    if not base:
        return None                      # không đo được ⇒ giữ
    changed = run_out("diff", "--name-only", base, branch).splitlines()
    if not changed:
        return True                      # nhánh không đổi gì
    proc = git("diff", "--quiet", hub, branch, "--", *changed)
    return proc.returncode == 0


def open_pr_branches() -> dict[str, str] | None:
    """headRefName → số PR. None nếu không tra được (⇒ giữ tất cả)."""
    proc = subprocess.run(
        ["gh", "pr", "list", "--state", "open", "--limit", "200",
         "--json", "number,headRefName"],
        capture_output=True, text=True,
    )
    if proc.returncode != 0:
        return None
    import json
    try:
        return {p["headRefName"]: f"#{p['number']}" for p in json.loads(proc.stdout)}
    except (ValueError, KeyError):
        return None


def last_commit_days(sha: str) -> int:
    raw = run_out("log", "-1", "--format=%ct", sha)
    if not raw:
        return 0
    import time
    return max(0, int((time.time() - int(raw)) / 86400))


def main() -> int:
    ap = argparse.ArgumentParser(description="Dọn nhánh arena/* đã hấp thụ (mặc định chỉ liệt kê).")
    ap.add_argument("--hub", default=HUB_DEFAULT, help=f"nhánh cổng (mặc định {HUB_DEFAULT})")
    ap.add_argument("--ngay", type=int, default=3, help="ngưỡng im lặng, ngày (mặc định 3)")
    ap.add_argument("--xoa", action="store_true", help="XOÁ THẬT — chỉ owner chạy")
    ap.add_argument("--gioi-han", type=int, default=0, help="chỉ xoá N nhánh đầu (0 = không giới hạn)")
    ap.add_argument("--nghiem-ngat", action="store_true",
                    help="đòi thêm điều kiện file khớp tuyệt đối (chậm hơn, chắc hơn)")
    args = ap.parse_args()

    hub = args.hub
    if git("rev-parse", "--verify", hub).returncode != 0:
        print(f"❌ Không thấy nhánh cổng `{hub}`. `git fetch` trước rồi chạy lại.")
        return 2

    # ────────────────────────────────────────────────────────────────────────
    # CHẶN BẮT BUỘC: repo SHALLOW thì mọi phép đo "đã hấp thụ" đều VÔ NGHĨA.
    #
    # Đã xảy ra thật (2026-08-21): sandbox là shallow clone (`.git/shallow`),
    # 251e chỉ có 56 commit. `git merge-base` hỏng ⇒ `files_identical` trả None,
    # còn một bản lỗi trước đó còn tệ hơn: `git cherry` lỗi ⇒ stdout rỗng ⇒
    # tưởng "không còn commit chưa hấp thụ" ⇒ **đề xuất xoá 280/305 nhánh**,
    # trong khi mẫu kiểm cho thấy các nhánh đó còn 234–1545 commit thật.
    #
    # Nguyên tắc: KHÔNG đo được thì KHÔNG kết luận, và phải NÓI RÕ vì sao.
    # ────────────────────────────────────────────────────────────────────────
    if git("rev-parse", "--is-shallow-repository").stdout.strip() == "true":
        print("❌ Repo này là SHALLOW CLONE — không đo được 'đã hấp thụ'.")
        print("   Triệu chứng: `git merge-base` hỏng cho gần hết nhánh (thiếu lịch sử),")
        print("   `git cherry` có thể trả rỗng ⇒ dễ kết luận sai là đã hấp thụ.")
        print()
        print("   Chạy lần lượt rồi thử lại:")
        print("     git fetch --unshallow origin    (hoặc: git fetch --depth=100000 origin)")
        print("     git fetch origin '+refs/heads/arena/*:refs/remotes/origin/arena/*'")
        print()
        print("   KHÔNG xoá nhánh nào dựa trên kết quả của repo shallow.")
        return 3

    remote = run_out("ls-remote", "--heads", "origin", f"refs/heads/{PREFIX}*")
    names = []
    for line in remote.splitlines():
        sha, ref = line.split("\t", 1)
        name = ref.replace("refs/heads/", "")
        names.append((name, sha))
    if not names:
        print("Không có nhánh nào trên origin.")
        return 0

    print(f"Hub: {hub} · quét {len(names)} nhánh `{PREFIX}*` · ngưỡng im lặng {args.ngay} ngày\n")

    prs = open_pr_branches()
    if prs is None:
        print("⚠️  Không tra được PR mở (gh lỗi) ⇒ GIỮ TẤT CẢ, không đề xuất xoá.\n")

    branches: list[Branch] = []
    for name, sha in names:
        if name in PROTECTED:
            continue
        b = Branch(name=name, sha=sha[:8], days_idle=last_commit_days(sha))

        if not object_present(sha):
            b.reason_keep.append("chưa có dữ liệu cục bộ — chạy `git fetch origin` rồi quét lại")
            branches.append(b)
            continue

        # PHẢI dùng ref đầy đủ: `arena/x` không phân giải được trong repo này
        # (chỉ có `refs/remotes/origin/arena/x`) ⇒ git lỗi ⇒ mọi phép đo sai.
        ref = f"refs/remotes/origin/{name}"
        if git("rev-parse", "--verify", ref).returncode != 0:
            b.reason_keep.append("không phân giải được ref cục bộ")
            branches.append(b)
            continue

        if is_ancestor(sha, hub):
            b.absorbed_by = "tổ tiên"
        else:
            pending = has_content_commits(ref, hub)
            if pending is None:
                b.reason_keep.append("git cherry lỗi — không đo được")
            elif not pending:
                # Lỗ hổng đã biết của `git cherry`: nó thấy commit cùng patch-id ở
                # BẤT KỲ đâu trong lịch sử hub, kể cả khi về sau đã bị REVERT.
                # Ở chế độ nghiêm ngặt, đòi thêm bằng chứng nội dung file khớp.
                if args.nghiem_ngat:
                    same = files_identical(ref, hub)
                    if same is True:
                        b.absorbed_by = "patch-id + file khớp"
                    else:
                        b.reason_keep.append("patch-id khớp nhưng file còn khác hub "
                                             "(có thể đã bị revert) — cần người xem")
                else:
                    b.absorbed_by = "patch-id"
            else:
                same = files_identical(ref, hub)
                if same is None:
                    b.reason_keep.append("không đo được diff")
                elif same:
                    b.absorbed_by = "file khớp"
                else:
                    b.reason_keep.append("còn thay đổi chưa hấp thụ")

        b.open_pr = (prs or {}).get(name)
        if b.open_pr:
            b.reason_keep.append(f"PR mở {b.open_pr}")
        if b.days_idle < args.ngay:
            b.reason_keep.append(f"mới commit {b.days_idle} ngày")
        branches.append(b)

    dele = [b for b in branches if b.deletable]
    keep = [b for b in branches if not b.deletable]

    print(f"## Đề xuất XOÁ ({len(dele)})\n")
    if dele:
        print("| Nhánh | Hấp thụ bởi | Im lặng |")
        print("|---|---|---|")
        for b in dele:
            print(f"| `{b.name}` | {b.absorbed_by} | {b.days_idle} ngày |")
    else:
        print("_(không có)_")

    print(f"\n## Giữ lại ({len(keep)})\n")
    if keep:
        print("| Nhánh | Lý do giữ |")
        print("|---|---|")
        for b in keep[:60]:
            print(f"| `{b.name}` | {'; '.join(b.reason_keep)} |")
        if len(keep) > 60:
            print(f"| … | còn {len(keep) - 60} nhánh nữa |")

    if not args.xoa:
        print(f"\n**Chỉ liệt kê. Không xoá gì.** Owner xem bảng rồi chạy "
              f"`python3 tool/don_nhanh.py --xoa` (thêm `--gioi-han 5` để thử trước).")
        return 0

    targets = dele[: args.gioi_han] if args.gioi_han else dele
    if not targets:
        print("\nKhông có nhánh nào để xoá.")
        return 0

    print(f"\n=== XOÁ THẬT {len(targets)} nhánh ===")
    ok = fail = 0
    for b in targets:
        proc = subprocess.run(["git", "push", "origin", "--delete", b.name],
                              capture_output=True, text=True)
        if proc.returncode == 0:
            ok += 1
            print(f"  ✓ {b.name}")
        else:
            fail += 1
            print(f"  ✗ {b.name}: {proc.stderr.strip().splitlines()[:1]}")
    print(f"\nĐã xoá {ok}, lỗi {fail}. Còn {len(dele) - len(targets)} nhánh trong danh sách đề xuất.")
    print("⚠️  Nhớ ghi trạng thái vào AGENT-SYNC TRƯỚC khi xoá (đã làm ở bước liệt kê).")
    return 0 if fail == 0 else 1


if __name__ == "__main__":
    sys.exit(main())

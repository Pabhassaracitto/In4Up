#!/usr/bin/env python3
"""Tự kiểm `nam_cham_guard.py` — phải chứng minh cổng ĐỎ ĐƯỢC.

Vì sao cần, hơn mọi cổng khác: cổng này sinh ra để chặn chính người viết nó. Nếu nó
im lặng báo xanh khi không đọc được dữ liệu, thì nó không phải cổng mà là đồ trang
trí — và cả bộ luật "chỉ cổng được ghi" thành vô nghĩa. Ca số 1 dưới đây chính là
lỗi đã mắc thật khi viết cổng này.

Cách làm: dựng repo git giả trong thư mục tạm, tạo commit thật, chạy cổng như tiến
trình con. Không đụng repo thật.

Chạy: python3 tool/test_nam_cham_guard.py
"""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

GUARD = Path(__file__).resolve().parent / "nam_cham_guard.py"
RULES = Path(__file__).resolve().parent / "nam_cham.txt"

HUB = "arena/01a0251e-in4up"


def git(cwd: Path, *args: str) -> None:
    subprocess.run(
        ["git", *args],
        cwd=str(cwd),
        check=True,
        capture_output=True,
        text=True,
        env={**os.environ, "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@t",
             "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@t"},
    )


def dung_repo(tmp: Path) -> None:
    """Repo giả: có sẵn bản sao cổng + luật + các file nam châm."""
    (tmp / "tool").mkdir(parents=True, exist_ok=True)
    shutil.copy(GUARD, tmp / "tool/nam_cham_guard.py")
    shutil.copy(RULES, tmp / "tool/nam_cham.txt")
    (tmp / "README.md").write_text("số liệu cũ\n", encoding="utf-8")
    (tmp / "docs/project").mkdir(parents=True, exist_ok=True)
    (tmp / "docs/project/AGENT-SYNC.md").write_text(
        "| Mã việc | Nhánh | Việc |\n|---|---|---|\n| `READ-FOCUS-003` | `arena/a` | việc A |\n",
        encoding="utf-8",
    )
    (tmp / "lib").mkdir(parents=True, exist_ok=True)
    (tmp / "lib/main.dart").write_text("void main() {}\n", encoding="utf-8")
    git(tmp, "init", "-q", "-b", "base")
    git(tmp, "add", "-A")
    git(tmp, "commit", "-q", "-m", "base")


def chay(tmp: Path, *args: str) -> tuple[int, str]:
    env = {k: v for k, v in os.environ.items()
           if k not in {"BASE_SHA", "HEAD_SHA", "PR_HEAD", "PR_LABELS", "GITHUB_REF_NAME",
                        "GITHUB_EVENT_BEFORE", "NAM_CHAM_HUB_BRANCH"}}
    proc = subprocess.run(
        [sys.executable, str(tmp / "tool/nam_cham_guard.py"), "--ci", *args],
        cwd=str(tmp), capture_output=True, text=True, env=env, timeout=120,
    )
    return proc.returncode, proc.stdout + proc.stderr


def ca(ten: str, sua, ky_vong: int, *args: str, nhan: str = "") -> bool:
    """Dựng repo, áp `sua`, chạy cổng trên nhánh `arena/agent-x`, so mã thoát."""
    tmp = Path(tempfile.mkdtemp(prefix="namcham-"))
    ok = True
    try:
        dung_repo(tmp)
        git(tmp, "checkout", "-q", "-b", "arena/agent-x")
        sua(tmp)
        git(tmp, "add", "-A")
        git(tmp, "commit", "-q", "-m", "thay doi")
        # Mô phỏng bước CI "khôi phục cổng từ nhánh nền": lấy bản tool/ của base,
        # nếu không thì agent chỉ cần sửa nam_cham_guard.py là cổng tự tắt.
        for ten_cong in ("nam_cham_guard.py", "nam_cham.txt"):
            goc = subprocess.run(
                ["git", "show", f"base:tool/{ten_cong}"], cwd=str(tmp),
                capture_output=True, text=True,
            )
            if goc.returncode == 0:
                (tmp / "tool" / ten_cong).write_text(goc.stdout, encoding="utf-8")
        code, out = chay(
            tmp, "--base", "base", "--head", "HEAD",
            "--nhanh", args[0] if args else "arena/agent-x",
            "--nhan", nhan,
        )
        ok = code == ky_vong
        mark = "✅" if ok else "❌"
        print(f"{mark} {ten} — exit {code} (mong {ky_vong})")
        if not ok:
            for line in out.strip().splitlines()[-6:]:
                print(f"     | {line}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    return ok


def sua_readme(tmp: Path) -> None:
    (tmp / "README.md").write_text("số liệu MỚI\n", encoding="utf-8")


def sua_code(tmp: Path) -> None:
    (tmp / "lib/main.dart").write_text("void main() { print(1); }\n", encoding="utf-8")


def sua_cong(tmp: Path) -> None:
    (tmp / "tool/nam_cham_guard.py").write_text("# bị sửa\n", encoding="utf-8")


def sua_luat(tmp: Path) -> None:
    """Agent nới lỏng luật (chỉ còn 1 dòng) RỒI sửa README để lách cổng."""
    (tmp / "tool/nam_cham.txt").write_text("CAM|khong-lien-quan.txt|x\n", encoding="utf-8")
    (tmp / "README.md").write_text("số liệu MỚI\n", encoding="utf-8")


def sua_agent_sync_them(tmp: Path) -> None:
    with (tmp / "docs/project/AGENT-SYNC.md").open("a", encoding="utf-8") as fh:
        fh.write("| `READ-COLOR-004` | `arena/b` | việc B |\n")


def sua_agent_sync_xoa(tmp: Path) -> None:
    p = tmp / "docs/project/AGENT-SYNC.md"
    dong = p.read_text(encoding="utf-8").splitlines(keepends=True)
    p.write_text("".join(d for d in dong if "READ-FOCUS-003" not in d), encoding="utf-8")


def sua_workflow(tmp: Path) -> None:
    wf = tmp / ".github/workflows"
    wf.mkdir(parents=True, exist_ok=True)
    (wf / "app_analyze.yml").write_text("on: push\n", encoding="utf-8")


def sua_workflow_da_co(tmp: Path) -> None:
    wf = tmp / ".github/workflows"
    wf.mkdir(parents=True, exist_ok=True)
    (wf / "app_analyze.yml").write_text("on: push\n", encoding="utf-8")


def main() -> int:
    failures = 0
    print("Tự kiểm cổng NAM CHÂM\n")

    # ── Ca 1 (quan trọng nhất): ref không tồn tại ⇒ phải ĐỎ, không được "0 tệp · OK"
    tmp = Path(tempfile.mkdtemp(prefix="namcham-"))
    try:
        dung_repo(tmp)
        code, out = chay(tmp, "--base", "khong-co-ref-nay", "--head", "HEAD", "--nhanh", "arena/agent-x")
        ok = code == 1 and "KHÔNG đọc được diff" in out
        print(f"{'✅' if ok else '❌'} ref không tồn tại ⇒ ĐỎ, không báo xanh — exit {code} (mong 1)")
        if not ok:
            failures += 1
            for line in out.strip().splitlines()[-5:]:
                print(f"     | {line}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    # ── Ca 2: không có luật nào ⇒ phải ĐỎ (cổng không kiểm gì)
    tmp = Path(tempfile.mkdtemp(prefix="namcham-"))
    try:
        dung_repo(tmp)
        (tmp / "tool/nam_cham.txt").write_text("# rỗng\n", encoding="utf-8")
        git(tmp, "checkout", "-q", "-b", "arena/agent-x")
        sua_code(tmp)
        git(tmp, "add", "-A")
        git(tmp, "commit", "-q", "-m", "x")
        code, out = chay(tmp, "--base", "base", "--head", "HEAD", "--nhanh", "arena/agent-x")
        ok = code == 1
        print(f"{'✅' if ok else '❌'} danh sách luật rỗng ⇒ ĐỎ (cổng mù phải tự báo) — exit {code} (mong 1)")
        if not ok:
            failures += 1
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    # ── Các ca hành vi
    ket_qua = [
        ("sửa README.md (nam châm) ⇒ ĐỎ", sua_readme, 1, "arena/agent-x"),
        ("sửa code thường (lib/…) ⇒ XANH", sua_code, 0, "arena/agent-x"),
        # Hai ca dưới đây KHÔNG chạy bản cổng bị sửa (bản đó là comment, Python chạy
        # xong thoát 0 — đúng cách một agent sẽ vô hiệu hoá cổng). Chúng mô phỏng
        # đúng việc CI làm: khôi phục cổng từ NHÁNH NỀN rồi mới chạy.
        ("sửa CHÍNH cổng tool/*.py ⇒ cổng chạy từ nhánh nền vẫn ĐỎ", sua_cong, 1, "arena/agent-x"),
        ("sửa danh sách luật nam_cham.txt ⇒ cổng chạy từ nhánh nền vẫn ĐỎ", sua_luat, 1, "arena/agent-x"),
        ("thêm file workflow mới ⇒ ĐỎ", sua_workflow, 1, "arena/agent-x"),
        ("AGENT-SYNC: chỉ THÊM dòng ⇒ XANH", sua_agent_sync_them, 0, "arena/agent-x"),
        ("AGENT-SYNC: XOÁ dòng người khác ⇒ ĐỎ", sua_agent_sync_xoa, 1, "arena/agent-x"),
        ("sửa README trên NHÁNH CỔNG ⇒ XANH (cổng được ghi)", sua_readme, 0, HUB),
    ]
    for ten, sua, ky_vong, nhanh in ket_qua:
        if not ca(ten, sua, ky_vong, nhanh):
            failures += 1

    # ── Nhãn tin cậy: đỏ thành VÀNG (owner duyệt tường minh)
    if not ca("sửa README + nhãn `nam-cham:owner-duyet` ⇒ chỉ VÀNG, exit 0",
              sua_readme, 0, "arena/agent-x", nhan="nam-cham:owner-duyet"):
        failures += 1

    # ── Ca cổng tự chặn mình (lỗ hổng đo được 2026-12-10, PR #346/#347) ─────────
    # Workflow "Số liệu README (cổng tự ghi)" ghi README rồi push thẳng lên nhánh
    # arena/*. Nếu cổng nam châm vẫn ĐỎ thì agent không có đường nào để PR xanh:
    # sửa README thì bị chặn, không sửa thì `--check` đỏ. Cổng tự chặn cổng = hỏng.
    def _ca_bot_ghi(ten: str, email: str, ky_vong: int) -> bool:
        tmp = Path(tempfile.mkdtemp(prefix="namcham-"))
        ok = True
        try:
            dung_repo(tmp)
            git(tmp, "checkout", "-q", "-b", "arena/agent-x")
            sua_readme(tmp)
            git(tmp, "add", "-A")
            # KHÔNG dùng git(): hàm đó ép GIT_AUTHOR_EMAIL=t@t qua env, đè mọi
            # `-c user.email`. Ca này cần tác giả THẬT để kiểm miễn trừ bot.
            subprocess.run(
                ["git", "commit", "-q", "-m", "docs(readme): cap nhat so lieu"],
                cwd=str(tmp), check=True, capture_output=True, text=True,
                env={**os.environ,
                     "GIT_AUTHOR_NAME": "tac-gia", "GIT_AUTHOR_EMAIL": email,
                     "GIT_COMMITTER_NAME": "tac-gia", "GIT_COMMITTER_EMAIL": email},
            )
            # KHÔNG khôi phục nam_cham_guard.py ở đây: ca này kiểm HÀNH VI của bản
            # cổng hiện tại (miễn trừ commit bot), không kiểm việc chống sửa cổng —
            # việc đó đã có 2 ca riêng phía trên.
            goc = subprocess.run(
                ["git", "show", "base:tool/nam_cham.txt"], cwd=str(tmp),
                capture_output=True, text=True,
            )
            if goc.returncode == 0:
                (tmp / "tool" / "nam_cham.txt").write_text(goc.stdout, encoding="utf-8")
            code, out = chay(
                tmp, "--base", "base", "--head", "HEAD",
                "--nhanh", "arena/agent-x", "--nhan", "",
            )
            ok = code == ky_vong
            print(f"{'✅' if ok else '❌'} {ten} — exit {code} (mong {ky_vong})")
        finally:
            shutil.rmtree(tmp, ignore_errors=True)
        return ok

    if not _ca_bot_ghi(
        "README chỉ do BOT CỔNG ghi ⇒ VÀNG, KHÔNG ĐỎ (cổng không tự chặn mình)",
        "297053741+arena-agent@users.noreply.github.com", 0,
    ):
        failures += 1
    if not _ca_bot_ghi(
        "README do AGENT khác ghi ⇒ vẫn ĐỎ (không được lợi dụng miễn trừ bot)",
        "agent-khac@example.com", 1,
    ):
        failures += 1

    print()
    total = 2 + len(ket_qua) + 1 + 2
    if failures:
        print(f"❌ {failures}/{total} ca hỏng — cổng nam châm chưa đáng tin, ĐỪNG bật CI.")
        return 1
    print(f"✅ {total}/{total} ca đạt — cổng đỏ được với đúng loại vi phạm, và không đỏ oan với code thường.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

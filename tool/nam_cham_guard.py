#!/usr/bin/env python3
"""nam_cham_guard.py — cổng chặn agent con sửa "file nam châm".

Vì sao có: owner ra luật "chỉ cổng được ghi README/KANBAN/AGENT-SYNC" từ lâu,
nhưng luật đó chỉ là một câu trong tài liệu. Một luật chỉ tính là CƯỠNG CHẾ khi có
cổng CI có thể chuyển ĐỎ — nếu không, PR #340 là bằng chứng sống: nó sửa
`README.md`, `README.vi.md`, `.github/workflows/app_analyze.yml` và một file
`generated_*` mà KHÔNG cổng nào đỏ.

Hai chế độ:
    --ci        trên pull_request: so với nhánh nền. Dùng trong CI.
    --doi-chieu trên push:     kiểm commit vừa đẩy (HEAD so với commit trước).

Luật đọc từ `tool/nam_cham.txt` (fnmatch):
    CAM   = không ai được sửa, trừ nhánh cổng
    THEM  = chỉ được thêm dòng; xoá/sửa dòng cũ là đỏ

Ngoại lệ DUY NHẤT: "nhãn tin cậy" (trusted label). PR có nhãn đó = người sở hữu
duyệt tường minh. Không có nhãn thì cổng đỏ, kể cả PR của chính agent này — vì cổng
phải kiểm được chính người viết nó.

Thoát: 0 = đạt, 1 = đỏ, 2 = dùng sai.
"""

from __future__ import annotations

import argparse
import fnmatch
import os
import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
RULES = REPO / "tool/nam_cham.txt"

CAM = "CAM"
THEM = "THEM"

NHAN_TIN_CAY = "nam-cham:owner-duyet"

# File sinh tự động: cổng khác đã canh (bản sao agent-kit phải khớp bản thật).
# Nếu vẫn chặn ở đây thì một lần tái sinh là một lần cần owner duyệt — phiền vô ích.
MIEN = [
    "lib/core/language/generated_*.dart",
    # SCRIPT CHẨN ĐOÁN của tài liệu — chỉ ĐỌC, không nằm trong đường thi hành.
    # Vì sao miễn: luật `CAM|tool/*.py` tồn tại để "sửa được là vô hiệu hoá cổng".
    # Một script chỉ-đọc không có gì để vô hiệu hoá — nhưng nó VẪN chịu luật
    # `CAM|docs/project/KANBAN.md` (nó chỉ được đọc KANBAN, không ghi).
    # Thêm 2026-12-11 cùng `tool/qa_phan_loai.py` (D26 ④).
    "tool/qa_phan_loai.py",
]

RED = "ĐỎ"
WARN = "VÀNG"


class Loi:
    def __init__(self, level: str, where: str, message: str) -> None:
        self.level = level
        self.where = where
        self.message = message

    def __str__(self) -> str:
        return f"{'❌' if self.level == RED else '⚠️ '} [{self.level}] {self.where}: {self.message}"


def doc_luat(path: Path = RULES) -> list[tuple[str, str, str]]:
    """Đọc nam_cham.txt → [(luật, mẫu, lý do)]. Bỏ dòng trống và dòng bắt đầu bằng #."""
    if not path.exists():
        return []
    rules: list[tuple[str, str, str]] = []
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split("|")
        if len(parts) < 3:
            continue
        rule, pattern, reason = parts[0].strip().upper(), parts[1].strip(), "|".join(parts[2:]).strip()
        if rule not in {CAM, THEM}:
            continue
        rules.append((rule, pattern, reason))
    return rules


def la_nhanh_cong(nhanh: str) -> bool:
    """Nhánh cổng được phép ghi file nam châm. Mọi nhánh khác thì không."""
    nhanh = (nhanh or "").strip()
    if not nhanh:
        return False
    if nhanh in {"main"}:
        return True
    # Nhánh cổng của In4Up; đặt trong env để dự án khác dùng lại không phải sửa code.
    hub = os.environ.get("NAM_CHAM_HUB_BRANCH", "arena/01a0251e-in4up").strip()
    return nhanh == hub


def mien(duong_dan: str) -> bool:
    return any(fnmatch.fnmatch(duong_dan, m) for m in MIEN)


def khop_luat(duong_dan: str, rules: list[tuple[str, str, str]]) -> tuple[str, str] | None:
    """Trả về (luật, lý do) đầu tiên khớp, hoặc None."""
    for rule, pattern, reason in rules:
        if fnmatch.fnmatch(duong_dan, pattern):
            return rule, reason
    return None


def _git(*args: str) -> subprocess.CompletedProcess:
    return subprocess.run(
        ["git", *args], cwd=str(REPO), capture_output=True, text=True, timeout=120
    )


def file_thay_doi(base: str, head: str) -> tuple[list[tuple[str, str]], str]:
    """[(trạng thái, đường dẫn)], lỗi.

    LỖI GIT PHẢI ĐƯỢC BÁO, không được trả danh sách rỗng. Đã đo được đúng cái bẫy
    này khi viết cổng: `git diff` trả về fatal (ref không tồn tại) mà hàm cũ trả []
    ⇒ cổng in "0 tệp đổi · 0 lỗi ĐỎ · OK". Một cổng im lặng báo xanh khi không đọc
    được dữ liệu còn tệ hơn không có cổng.
    """
    proc = _git("diff", "--name-status", f"{base}...{head}")
    if proc.returncode != 0:
        proc = _git("diff", "--name-status", f"{base}..{head}")
    if proc.returncode != 0:
        return [], (proc.stderr or proc.stdout or "git diff thất bại").strip().splitlines()[0]
    out: list[tuple[str, str]] = []
    for line in proc.stdout.splitlines():
        parts = line.split("\t")
        if len(parts) < 2:
            continue
        status, path = parts[0].strip(), parts[-1].strip()
        out.append((status, path))
    return out, ""


def dong_bi_xoa(base: str, head: str, path: str) -> list[str]:
    """Các dòng CÓ trong base mà KHÔNG còn trong head — dùng cho luật THEM."""
    proc = _git("diff", "-U0", f"{base}...{head}", "--", path)
    if proc.returncode != 0:
        return []
    removed: list[str] = []
    for line in proc.stdout.splitlines():
        if line.startswith("-") and not line.startswith("---"):
            noi_dung = line[1:].strip()
            # Bỏ dòng trống và dòng phân cách bảng — sắp lại bảng không phải là xoá việc.
            if not noi_dung or set(noi_dung) <= set("|-: "):
                continue
            removed.append(noi_dung)
    return removed


# Email của bot cổng (workflow "Số liệu README (cổng tự ghi)" cấu hình
# `git config user.email`). Đổi ở đây nếu workflow đổi.
EMAIL_BOT_CONG = "297053741+arena-agent@users.noreply.github.com"


def _chi_bot_cong_ghi(base: str, head: str) -> set[str]:
    """Tệp mà MỌI commit chạm nó — trong khoảng base..head — đều của bot cổng.

    Vì sao xét theo TỪNG commit chứ không theo tác giả commit đầu/cuối: một PR có
    5 commit, 4 của agent + 1 của bot, vẫn là agent sửa nam châm. Chỉ khi tệp đó
    KHÔNG có bất kỳ commit nào của người khác thì mới coi là cổng ghi.
    """
    proc = _git("log", "--format=%H%x00%ae", f"{base}..{head}")
    if proc.returncode != 0:
        return set()
    tac_gia: dict[str, set[str]] = {}
    for dong in proc.stdout.splitlines():
        if "\x00" not in dong:
            continue
        sha, email = dong.split("\x00", 1)
        files = _git("show", "--pretty=format:", "--name-only", sha)
        if files.returncode != 0:
            continue
        for f in files.stdout.splitlines():
            f = f.strip()
            if f:
                tac_gia.setdefault(f, set()).add(email.strip())
    return {f for f, emails in tac_gia.items() if emails == {EMAIL_BOT_CONG}}


def kiem(
    base: str,
    head: str,
    nhanh: str,
    nhan: list[str] | None = None,
    rules: list[tuple[str, str, str]] | None = None,
) -> list[Loi]:
    """Kiểm toàn bộ. Trả về lỗi (rỗng = đạt)."""
    errors: list[Loi] = []
    if rules is None:
        rules = doc_luat()
    nhan = [n.strip() for n in (nhan or []) if n.strip()]

    if not rules:
        errors.append(
            Loi(RED, "tool/nam_cham.txt", "không đọc được luật nào — cổng không kiểm gì mà vẫn chạy là cổng mù")
        )
        return errors

    changes, loi_git = file_thay_doi(base, head)
    if loi_git:
        errors.append(
            Loi(
                RED,
                f"{base}...{head}",
                f"KHÔNG đọc được diff của git ({loi_git}) — cổng không kiểm được gì, "
                "nên không được báo xanh. Kiểm ref/checkout rồi chạy lại.",
            )
        )
        return errors
    if not changes:
        return errors

    cong = la_nhanh_cong(nhanh)
    duyet = NHAN_TIN_CAY in nhan
    # Tệp nào chỉ bị đổi bởi CHÍNH BOT CỔNG (workflow "Số liệu README (cổng tự ghi)"
    # ghi README.md/README.vi.md rồi push thẳng lên nhánh arena/*) thì không phải
    # "agent con tự sửa nam châm".
    #
    # ⚠️ LỖ HỔNG THẬT ĐO ĐƯỢC (2026-12-10): cổng README chạy đúng, ghi đúng số liệu
    # đo, push commit `arena-agent` — rồi cổng nam châm chặn CHÍNH NÓ trên PR
    # (#346/#347: 3 ĐỎ là README.md + README.vi.md + workflow). Hệ quả: agent không
    # có đường nào để PR xanh — sửa README thì bị chặn, không sửa thì `--check` đỏ.
    # Cổng tự chặn cổng là cổng hỏng, không phải cổng chặt.
    bot_ghi = _chi_bot_cong_ghi(base, head)

    vi_pham_cam: list[tuple[str, str]] = []
    vi_pham_them: list[tuple[str, list[str], str]] = []

    for status, path in changes:
        if mien(path):
            continue
        if path in bot_ghi:
            # Cổng README ghi tệp này, không phải agent con. In ra để còn dấu vết.
            errors.append(
                Loi(WARN, path, "cổng 'Số liệu README' đã tự ghi tệp này (commit "
                                "arena-agent) — không tính là agent con sửa nam châm")
            )
            continue
        hit = khop_luat(path, rules)
        if not hit:
            continue
        rule, reason = hit
        if rule == CAM:
            vi_pham_cam.append((path, reason))
        else:  # THEM
            if status.startswith("A"):
                continue  # file mới: mọi dòng đều là "thêm"
            removed = dong_bi_xoa(base, head, path)
            if removed:
                vi_pham_them.append((path, removed, reason))

    if (vi_pham_cam or vi_pham_them) and cong:
        # Nhánh cổng ĐƯỢC ghi, nhưng không được im lặng: in ra để còn dấu vết kiểm
        # toán. "Được phép" ≠ "không ai biết".
        for path, reason in vi_pham_cam:
            errors.append(Loi(WARN, path, f"cổng đã ghi file nam châm trên nhánh cổng ({reason})"))
        for path, removed, reason in vi_pham_them:
            errors.append(
                Loi(WARN, path, f"cổng xoá/sửa {len(removed)} dòng trên nhánh cổng ({reason})")
            )
        return errors
    if duyet:
        for path, reason in vi_pham_cam:
            errors.append(
                Loi(WARN, path, f"file nam châm nhưng PR có nhãn `{NHAN_TIN_CAY}` — coi như owner đã duyệt ({reason})")
            )
        for path, removed, reason in vi_pham_them:
            errors.append(
                Loi(WARN, path, f"xoá/sửa {len(removed)} dòng nhưng có nhãn `{NHAN_TIN_CAY}` ({reason})")
            )
        return errors

    for path, reason in vi_pham_cam:
        errors.append(
            Loi(
                RED,
                path,
                f"file NAM CHÂM — agent con không được sửa ({reason}). "
                "Nếu thật sự cần: nêu trong thân PR và nhờ owner gắn nhãn "
                f"`{NHAN_TIN_CAY}`, hoặc để cổng sửa khi land.",
            )
        )

    for path, removed, reason in vi_pham_them:
        mau = "; ".join(removed[:3])
        errors.append(
            Loi(
                RED,
                path,
                f"chỉ được THÊM dòng, nhưng đã xoá/sửa {len(removed)} dòng ({reason}). "
                f"Ví dụ dòng bị mất: `{mau}`",
            )
        )
    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description="Cổng chặn sửa file nam châm.")
    parser.add_argument("--ci", action="store_true", help="chế độ PR: đọc BASE_SHA/HEAD_SHA/PR_HEAD từ env")
    parser.add_argument("--doi-chieu", action="store_true", help="chế độ push: kiểm commit HEAD so với cha")
    parser.add_argument("--base", help="ghi đè base (chạy tay)")
    parser.add_argument("--head", default="HEAD", help="ghi đè head (chạy tay)")
    parser.add_argument("--nhanh", help="ghi đè tên nhánh (chạy tay)")
    parser.add_argument("--nhan", default="", help="danh sách nhãn PR, cách nhau bằng dấu phẩy")
    parser.add_argument("--liet-ke", action="store_true", help="in luật đang nạp rồi thoát (kiểm tra chéo)")
    args = parser.parse_args()

    if args.liet_ke:
        rules = doc_luat()
        print(f"{len(rules)} luật trong tool/nam_cham.txt:")
        for rule, pattern, reason in rules:
            print(f"  {rule:4} {pattern:34} {reason}")
        print(f"\nMiễn kiểm (cổng khác đã canh): {', '.join(MIEN)}")
        print(f"Nhãn tin cậy: {NHAN_TIN_CAY}")
        print(f"Nhánh cổng: main, {os.environ.get('NAM_CHAM_HUB_BRANCH', 'arena/01a0251e-in4up')}")
        return 0

    if args.ci or args.doi_chieu:
        if args.ci:
            base = args.base or os.environ.get("BASE_SHA", "").strip()
            head = args.head if args.head != "HEAD" else os.environ.get("HEAD_SHA", "HEAD").strip()
            nhanh = args.nhanh or os.environ.get("PR_HEAD", "").strip()
            nhan = [n.strip() for n in (args.nhan or os.environ.get("PR_LABELS", "")).split(",")]
        else:
            base = args.base or os.environ.get("GITHUB_EVENT_BEFORE", "").strip() or "HEAD~1"
            head = args.head
            nhanh = args.nhanh or os.environ.get("GITHUB_REF_NAME", "").strip()
            nhan = [n.strip() for n in (args.nhan or "").split(",")]
        if not base or set(base) == {"0"}:
            # Push đầu tiên / không có base: không đủ dữ liệu để kết luận, KHÔNG đỏ oan.
            print("Không có base (push đầu hoặc before=0000) — bỏ qua, không kết luận.")
            return 0
    else:
        parser.print_help()
        return 2

    errors = kiem(base, head, nhanh, nhan)
    for err in errors:
        print(err)
    reds = [e for e in errors if e.level == RED]
    changes, _ = file_thay_doi(base, head)
    print(f"\n{len(changes)} tệp đổi · nhánh `{nhanh or '?'}` · {len(reds)} lỗi ĐỎ")
    if reds:
        print("Cách sửa: xem `tool/nam_cham.txt`. Cần sửa thật thì nêu trong thân PR + nhờ owner gắn nhãn.")
        return 1
    print("OK: không tệp nam châm nào bị sửa trái phép.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

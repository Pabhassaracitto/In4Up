#!/usr/bin/env python3
"""Cổng BÀN GIAO — bắt việc bị "gãy giữa đường" không để lại dấu vết.

Vì sao có tệp này
-----------------
Owner chốt (THƯ 8, 2026-12-10): agent nhận việc liên tục, xong việc thì tự hỏi
"còn việc không?" thay vì nghỉ. Nhưng câu hỏi kèm theo là: *"làm tới prompt thứ 3
đã xong, sang prompt thứ 4 làm giữa chừng thì hết hạn mức — sao?"*

Trả lời đúng phải là **cơ chế**, không phải lời hứa. Một việc chỉ bàn giao được khi
người khác ĐỌC RA được 2 thứ trong Git:

1. **Ai đang giữ việc này** — dòng trong `AGENT-SYNC.md` có mã việc + nhánh.
2. **Nhánh đó còn sống và còn tiến** — nhánh tồn tại trên remote và có commit mang
   mã việc, kể cả `wip(...)`.

Thiếu (1) ⇒ không ai biết phải tiếp quản cái gì. Thiếu (2) ⇒ "đã nhận" là lời nói
suông, agent sau không có chỗ bám vào. Đây đúng là kiểu hỏng âm thầm mà dự án đã gặp
nhiều lần: dấu nhận việc nằm trong đầu agent, hết hạn mức là bốc hơi.

Cách kiểm
---------
    python3 tool/ban_giao_guard.py            # kiểm mọi dòng đang giữ việc
    python3 tool/ban_giao_guard.py --nhanh X  # chỉ kiểm một nhánh (agent tự kiểm)

Đọc `AGENT-SYNC.md`, lấy các dòng có mã việc dạng `ABC-123` và trạng thái đang giữ
(`🟡` mới nhận / `⏳` đang làm / `🔴` CI đỏ). Với mỗi dòng:

- phải có tên nhánh `arena/...` (hoặc ghi rõ `🚫` có lý do chặn);
- nhánh phải tồn tại trên `origin`;
- nhánh phải có ≥1 commit chứa mã việc đó (kể cả `wip`).

Exit 0 = mọi việc đang giữ đều bàn giao được. Exit 1 = có dòng treo.
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SYNC = REPO / "docs/project/AGENT-SYNC.md"

# Mã việc: chữ in hoa + số, có thể nhiều đoạn. Khớp CODE_RE của ma_viec_guard.py.
CODE_RE = re.compile(r"\b[A-Z][A-Z0-9]*(?:-[A-Z0-9]+)*-\d{2,}[A-Z0-9-]*\b")

# Trạng thái "đang giữ việc" — agent còn nợ owner một kết quả.
#
# ⚠️ BẪY ĐÃ SẬP (2026-12-10, lần viết đầu của chính cổng này): bảng AGENT-SYNC có
# 7 dòng ghi `🟡 **chờ nhận**` — nghĩa là CHƯA AI NHẬN. Nếu coi mọi `🟡` là "đang
# giữ việc" thì cổng đỏ oan 7 dòng đúng, và cổng thành đồ trang trí (agent thấy đỏ
# vô lý rồi bỏ qua cả cổng). Đây đúng câu mà `tool/nam_cham.txt` tự cảnh báo:
# "có thể chặn oan một agent đang làm đúng."
#
# Luật: CHỜ NHẬN thì không phải đang giữ. ĐANG GIỮ là có chữ "đã nhận"/"mới nhận"/
# "đang làm", hoặc ⏳ / 🔴 (hai ký hiệu này chỉ dùng khi đã có người làm).
DANG_GIU = ("⏳", "🔴")
CHUA_NHAN = ("chờ nhận", "chưa nhận", "chưa cấp", "chờ giao")
DA_NHAN = ("đã nhận", "mới nhận", "đang làm", "đang giữ")

NHANH_RE = re.compile(r"arena/[A-Za-z0-9._/-]+")


def doc_sync(text: str) -> list[tuple[int, str, str, str]]:
    """Trả về [(số dòng, mã việc, trạng thái, cả dòng)] cho các dòng đang giữ việc."""
    ra = []
    for i, line in enumerate(text.splitlines(), 1):
        if not line.lstrip().startswith("|"):
            continue
        low = line.lower()
        # ⏳/🔴 chỉ được dùng khi ĐÃ CÓ NGƯỜI LÀM ⇒ luôn tính là đang giữ, kể cả khi
        # dòng còn sót `*(chưa cấp)*` (mâu thuẫn đó tự nó là lỗi, phải ĐỎ).
        tt = next((k for k in DANG_GIU if k in line), "")
        if not tt:
            # Với 🟡 phải phân biệt: cùng một ký hiệu, hai nghĩa trái ngược.
            # "đã nhận" THẮNG "chưa cấp": nếu ô Trạng thái nói đã nhận mà ô Nhánh còn
            # sót *(chưa cấp)* thì đó là dòng mâu thuẫn — phải ĐỎ, không được bỏ qua.
            if "🟡" in line and any(k in low for k in DA_NHAN):
                tt = "🟡 đã nhận"
            elif any(k in low for k in CHUA_NHAN):
                continue                  # chờ nhận ⇒ chưa ai giữ ⇒ không phải treo
            else:
                continue
        ma = CODE_RE.search(line)
        if not ma:
            continue
        ra.append((i, ma.group(0), tt, line))
    return ra


def nhanh_tren_remote() -> set[str]:
    """Tên nhánh đầy đủ đang có trên origin (rỗng nếu không gọi được git)."""
    try:
        out = subprocess.run(
            ["git", "ls-remote", "--heads", "origin"],
            cwd=REPO, capture_output=True, text=True, timeout=120,
        )
    except (OSError, subprocess.SubprocessError):
        return set()
    if out.returncode != 0:
        return set()
    names = set()
    for line in out.stdout.splitlines():
        parts = line.split()
        if len(parts) == 2 and parts[1].startswith("refs/heads/"):
            names.add(parts[1][len("refs/heads/"):])
    return names


def _history_san_sang(nhanh: str) -> bool:
    """Bảo đảm có lịch sử của `nhanh` để `git log --grep` tìm được.

    ⚠️ BẪY CI THẬT (2026-12-10): `actions/checkout` mặc định fetch **depth=1**, nên
    `git ls-remote` thấy nhánh (nó chỉ hỏi server) nhưng `git log origin/<nhánh>`
    KHÔNG có commit nào để tìm ⇒ cổng báo ĐỎ oan "nhánh không có commit mang mã",
    trong khi commit đó có thật. Cổng đỏ oan là cổng bị bỏ qua — đúng cái phải tránh.
    """
    # ⚠️ BẪY THỨ HAI, CÙNG HỌ (2026-12-10, sập thật trên CI): ref CÓ TỒN TẠI không
    # có nghĩa là có ĐỦ lịch sử. Trong clone nông (`--depth 1`), `origin/<nhánh>`
    # vẫn tồn tại nhưng chỉ trỏ đúng 1 commit. Hàm cũ thấy ref là `return True`,
    # không fetch gì ⇒ `git log --grep` soi 1 commit ⇒ không thấy commit mang mã
    # (commit đó nằm sâu hơn) ⇒ cổng báo ĐỎ OAN. Đo thật: nhánh đích `251e` xanh ở
    # `33eb1801`, đỏ từ `b465059e` dù `AGENT-SYNC.md` không đổi một byte — vì
    # `READ-GRAM-001` đang `⏳` mà commit mang mã nằm quá `depth`.
    # Luật: repo nông thì phải làm sâu TRƯỚC khi soi lịch sử.
    if _la_clone_nong():
        _lam_sau()
    for ref in (f"origin/{nhanh}", nhanh):
        r = subprocess.run(["git", "rev-parse", "--verify", "--quiet", ref],
                           cwd=REPO, capture_output=True, text=True, timeout=60)
        if r.returncode == 0:
            return True
    # Chưa có ref ⇒ fetch đúng một nhánh (không --depth ⇒ lấy đủ lịch sử).
    r = subprocess.run(["git", "fetch", "--no-tags", "origin",
                        f"+refs/heads/{nhanh}:refs/remotes/origin/{nhanh}"],
                       cwd=REPO, capture_output=True, text=True, timeout=300)
    return r.returncode == 0


def _la_clone_nong() -> bool:
    """Repo hiện tại có phải clone nông (`--depth`) không."""
    try:
        r = subprocess.run(["git", "rev-parse", "--is-shallow-repository"],
                           cwd=REPO, capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.SubprocessError):
        return False
    return r.returncode == 0 and r.stdout.strip() == "true"


def _lam_sau() -> bool:
    """Bỏ giới hạn `--depth` để `git log --grep` soi được cả lịch sử.

    `--unshallow` hỏng khi repo đã đủ sâu, nên thử nó trước rồi lùi về `--deepen`.
    Không làm sâu được (mạng, quyền) thì trả False — hàm gọi vẫn soi tiếp phần
    lịch sử đang có, nhưng KHÔNG được coi là "đã đủ" (xem `_history_san_sang`).
    """
    for lenh in (["--unshallow"], ["--deepen=500"]):
        try:
            r = subprocess.run(["git", "fetch", "--no-tags", *lenh, "origin"],
                               cwd=REPO, capture_output=True, text=True, timeout=600)
        except (OSError, subprocess.SubprocessError):
            continue
        if r.returncode == 0 and not _la_clone_nong():
            return True
    return False


def co_commit_mang_ma(nhanh: str, ma: str) -> bool | None:
    """Nhánh có ≥1 commit nhắc tới mã việc (kể cả `wip(<MÃ>)`).

    Trả `None` khi KHÔNG KẾT LUẬN ĐƯỢC: repo vẫn là clone nông sau khi đã cố làm
    sâu ⇒ `git log --grep` chỉ soi được phần đỉnh, "không thấy commit" không có
    nghĩa là "không có commit". Trả False lúc đó là bịa ra bằng chứng — cổng đỏ
    oan đúng kiểu đã sập ngày 2026-12-10 (xem `_history_san_sang`).
    """
    _history_san_sang(nhanh)
    for ref in (f"origin/{nhanh}", nhanh):
        try:
            out = subprocess.run(
                ["git", "log", "--oneline", "-i", "--grep", ma, ref, "-n", "1"],
                cwd=REPO, capture_output=True, text=True, timeout=120,
            )
        except (OSError, subprocess.SubprocessError):
            continue
        if out.returncode == 0 and out.stdout.strip():
            return True
    # Không thấy commit: chỉ kết luận ĐỎ khi chắc chắn đã soi cả lịch sử.
    if _la_clone_nong():
        return None
    return False


def kiem(nhanh_loc: str = "") -> tuple[list[str], int]:
    errors: list[str] = []
    if not SYNC.exists():
        try:
            ten = SYNC.relative_to(REPO)
        except ValueError:
            ten = SYNC
        return ([f"không thấy tệp {ten} ⇒ cổng không có dữ liệu để kết luận"], 0)

    dong = doc_sync(SYNC.read_text(encoding="utf-8"))
    if nhanh_loc:
        dong = [d for d in dong if nhanh_loc in d[3]]
    if not dong:
        return ([], 0)

    remote = nhanh_tren_remote()
    if not remote:
        # Không đọc được remote ⇒ KHÔNG được in OK (bài học đã ghi trong dự án:
        # một cổng đọc rỗng mà vẫn xanh là cổng hỏng).
        return (["không đọc được danh sách nhánh trên origin (git ls-remote lỗi) — "
                 "cổng không có dữ liệu để kết luận"], len(dong))

    for so_dong, ma, tt, line in dong:
        m = NHANH_RE.search(line)
        if not m:
            # 🚫 phải ghi rõ bị chặn bởi cái gì — khi đó không cần nhánh.
            if tt == "🚫" or "bị chặn" in line.lower() or "chặn bởi" in line.lower():
                continue
            errors.append(
                f"dòng {so_dong} · `{ma}` đang `{tt}` nhưng KHÔNG ghi tên nhánh ⇒ "
                "agent sau không biết tiếp quản ở đâu. Ghi `arena/<session-id>-in4up` "
                "hoặc đổi sang `🚫` + lý do chặn."
            )
            continue
        nhanh = m.group(0).rstrip("/.,")
        if nhanh not in remote:
            errors.append(
                f"dòng {so_dong} · `{ma}` trỏ nhánh `{nhanh}` nhưng nhánh KHÔNG có trên "
                "origin ⇒ dấu nhận việc là lời nói suông, chưa push được gì. Push nhánh "
                "(kể cả `wip(<MÃ>): ...`) hoặc sửa lại tên nhánh."
            )
            continue
        co_commit = co_commit_mang_ma(nhanh, ma)
        if co_commit is None:
            # Repo nông, không làm sâu được ⇒ không được đoán. Im lặng cũng sai
            # (cổng mù), nên in cảnh báo để người đọc biết cổng đã bỏ qua dòng này.
            print(f"CẢNH BÁO: dòng {so_dong} · `{ma}` — repo là clone NÔNG và không làm "
                  f"sâu được ⇒ không soi được lịch sử nhánh `{nhanh}`. Bỏ qua dòng này "
                  "thay vì báo ĐỎ oan (xem ban_giao_guard.py:_history_san_sang).")
            continue
        if not co_commit:
            errors.append(
                f"dòng {so_dong} · `{ma}` đang `{tt}`, nhánh `{nhanh}` có trên origin "
                f"nhưng KHÔNG có commit nào nhắc `{ma}` ⇒ người tiếp quản không tìm được "
                "việc bằng mã. Commit đầu tiên phải mang mã việc (được phép `wip(<MÃ>): ...`)."
            )
    return errors, len(dong)


def main(argv: list[str]) -> int:
    nhanh_loc = ""
    if "--nhanh" in argv:
        i = argv.index("--nhanh")
        if i + 1 >= len(argv):
            print("DỪNG: --nhanh cần tên nhánh.")
            return 2
        nhanh_loc = argv[i + 1]

    errors, so_dong = kiem(nhanh_loc)
    if so_dong == 0:
        print("OK: không có việc nào đang bị giữ ở dòng AGENT-SYNC nào để kiểm.")
        return 0
    if not errors:
        print(f"OK: {so_dong} dòng đang giữ việc — dòng nào cũng có nhánh trên origin "
              "và có commit mang mã việc ⇒ bàn giao được.")
        return 0

    print(f"{len(errors)} việc CHƯA bàn giao được:")
    for e in errors:
        print(f"  ❌ {e}")
    print("\nLuật THƯ 8: việc đang giở phải để lại dấu ĐỌC ĐƯỢC trong Git. "
          "Hết hạn mức giữa chừng thì `wip(<MÃ>): còn <việc còn lại>` rồi push ngay.")
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

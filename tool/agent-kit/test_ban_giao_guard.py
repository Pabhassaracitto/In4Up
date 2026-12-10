#!/usr/bin/env python3
"""Tự kiểm cổng BÀN GIAO (`tool/ban_giao_guard.py`).

Vì sao cần: lần chạy đầu tiên của cổng này trên repo thật in **OK** — nhưng OK đó
đến từ "không có dòng nào để kiểm", không phải từ "mọi dòng đều tốt". Một cổng đọc
rỗng mà vẫn xanh là cổng hỏng (bài học đã ghi trong dự án). Vì vậy phải có ca ĐỎ.

Chạy:  python3 tool/test_ban_giao_guard.py
"""

from __future__ import annotations

import sys
from pathlib import Path

TOOL = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOL))
sys.modules.pop("ban_giao_guard", None)

import ban_giao_guard as g  # noqa: E402

CASES: list[tuple[str, str, set[str], dict[str, bool], bool]] = []
# (tên, nội dung AGENT-SYNC, nhánh có trên origin, {nhánh: có commit mã}, kỳ vọng ĐỎ?)


def case(name, sync, remote, commits, phai_do):
    CASES.append((name, sync, remote, commits, phai_do))


HEADER = """| Mã việc | Nhánh | Việc | Trạng thái | Commit | CI | Chặn bởi |
|---|---|---|---|---|---|---|
"""

NHANH = "arena/ab12cd34-in4up"
NHANH2 = "arena/cd56ef78-in4up"

case(
    "dòng `🟡 chờ nhận` (chưa ai nhận) KHÔNG phải treo ⇒ KHÔNG ĐỎ",
    HEADER + "| `READ-FOCUS-003` | *(chưa cấp)* | việc | 🟡 **chờ nhận** — prompt | — | — | — |\n",
    {NHANH}, {}, False,
)

case(
    "`⏳` mà KHÔNG ghi nhánh ⇒ ĐỎ (agent sau không biết tiếp quản ở đâu)",
    HEADER + "| `READ-FOCUS-003` | *(chưa cấp)* | việc | ⏳ đang làm 40% | — | — | — |\n",
    {NHANH}, {}, True,
)

case(
    "`🟡 **đã nhận**` mà không có nhánh ⇒ ĐỎ (đã nhận là đang giữ)",
    HEADER + "| `READ-FOCUS-003` | *(chưa cấp)* | việc | 🟡 **đã nhận** | — | — | — |\n",
    {NHANH}, {}, True,
)

case(
    "`⏳` trỏ nhánh KHÔNG có trên origin ⇒ ĐỎ (dấu nhận là lời nói suông)",
    HEADER + f"| `READ-FOCUS-003` | `{NHANH}` | việc | ⏳ đang làm | — | — | — |\n",
    set(), {}, True,
)

case(
    "`⏳` nhánh có trên origin nhưng KHÔNG commit nào mang mã ⇒ ĐỎ (không tìm được việc)",
    HEADER + f"| `READ-FOCUS-003` | `{NHANH}` | việc | ⏳ đang làm | — | — | — |\n",
    {NHANH}, {NHANH: False}, True,
)

case(
    "`⏳` nhánh có trên origin + có commit mang mã ⇒ KHÔNG ĐỎ (bàn giao được)",
    HEADER + f"| `READ-FOCUS-003` | `{NHANH}` | việc | ⏳ đang làm | `abc1234` | 🟢 | — |\n",
    {NHANH}, {NHANH: True}, False,
)

case(
    "`🔴 CI đỏ` cũng là đang giữ ⇒ phải có nhánh, thiếu là ĐỎ",
    HEADER + "| `READ-COLOR-004` | *(chưa cấp)* | việc | 🔴 CI đỏ | — | 🔴 | — |\n",
    {NHANH}, {}, True,
)

case(
    "`🚫` có lý do chặn, không cần nhánh ⇒ KHÔNG ĐỎ (đang chờ owner, không phải bỏ dở)",
    HEADER + "| `TTS-001-VOICE-FOLDER` | *(chưa cấp)* | việc | 🚫 bị chặn bởi owner chưa chọn | — | — | owner chưa quyết |\n",
    {NHANH}, {}, False,
)

case(
    "dòng ✅ đã push ⇒ không tính là đang giữ ⇒ KHÔNG ĐỎ",
    HEADER + f"| `X-001` | `{NHANH}` | việc | ✅ đã push | `abc1234` | 🟢 | — |\n",
    {NHANH}, {NHANH: True}, False,
)

case(
    "NHIỀU dòng: 1 tốt + 1 treo ⇒ vẫn phải ĐỎ (không được bỏ qua vì đa số tốt)",
    HEADER
    + f"| `READ-FOCUS-003` | `{NHANH}` | việc | ⏳ đang làm | `abc1234` | 🟢 | — |\n"
    + "| `READ-COLOR-004` | *(chưa cấp)* | việc | ⏳ đang làm | — | — | — |\n",
    {NHANH}, {NHANH: True}, True,
)

case(
    "hai nhánh khác nhau, mỗi nhánh có commit riêng ⇒ KHÔNG ĐỎ",
    HEADER
    + f"| `READ-FOCUS-003` | `{NHANH}` | việc | ⏳ | `abc1234` | 🟢 | — |\n"
    + f"| `READ-COLOR-004` | `{NHANH2}` | việc | ⏳ | `def5678` | 🟢 | — |\n",
    {NHANH, NHANH2}, {NHANH: True, NHANH2: True}, False,
)


def main() -> int:
    print(f"Tự kiểm cổng bàn giao — {len(CASES) + 2} ca\n")
    failures = 0

    # Ca 1..N — dùng hàm thuần với remote/commit giả (không gọi git thật).
    goc_remote, goc_commit = g.nhanh_tren_remote, g.co_commit_mang_ma
    for name, sync, remote, commits, phai_do in CASES:
        g.nhanh_tren_remote = lambda r=remote: set(r)
        g.co_commit_mang_ma = lambda n, m, c=commits: bool(c.get(n, False))

        tmp = Path("/tmp/__bg_test_sync.md")
        tmp.write_text(sync, encoding="utf-8")
        goc_sync = g.SYNC
        g.SYNC = tmp
        try:
            errors, so_dong = g.kiem()
        finally:
            g.SYNC = goc_sync

        co_do = bool(errors)
        ok = co_do == phai_do
        if not ok:
            failures += 1
        print(f"{'✅' if ok else '❌'} {name}")
        if not ok:
            print(f"     | kỳ vọng {'ĐỎ' if phai_do else 'KHÔNG ĐỎ'}, "
                  f"nhận {len(errors)} lỗi (đã kiểm {so_dong} dòng)")
            for e in errors[:2]:
                print(f"     |   {e[:150]}")

    # Ca ghép A: KHÔNG đọc được remote ⇒ phải ĐỎ, không được in OK.
    g.nhanh_tren_remote = lambda: set()
    g.co_commit_mang_ma = lambda n, m: True
    tmp = Path("/tmp/__bg_test_sync2.md")
    tmp.write_text(
        HEADER + f"| `READ-FOCUS-003` | `{NHANH}` | việc | ⏳ đang làm | — | — | — |\n",
        encoding="utf-8",
    )
    goc_sync = g.SYNC
    g.SYNC = tmp
    try:
        errors, _ = g.kiem()
    finally:
        g.SYNC = goc_sync
    ok = bool(errors) and any("ls-remote" in e or "origin" in e for e in errors)
    if not ok:
        failures += 1
    print(f"{'✅' if ok else '❌'} đọc rỗng remote ⇒ phải ĐỎ, KHÔNG được in OK")

    # Ca ghép C — BẪY CI THẬT (2026-12-10): clone shallow.
    # `ls-remote` thấy nhánh, nhưng lịch sử chưa fetch ⇒ `git log --grep` không tìm
    # thấy gì ⇒ cổng ĐỎ oan. Cổng phải tự fetch rồi mới kết luận.
    goi_fetch = []
    goc_run = g.subprocess.run

    class _Gia:
        returncode = 1
        stdout = ""
        stderr = ""

    def _run_gia(cmd, **kw):
        if cmd[:3] == ["git", "rev-parse", "--is-shallow-repository"]:
            return _Gia()                      # gia lap: repo day du, khong nong
        if cmd[:3] == ["git", "rev-parse", "--verify"]:
            return _Gia()                      # gia lap: chua co ref
        if cmd[:2] == ["git", "fetch"]:
            goi_fetch.append(cmd[-1])
            return _Gia()                      # fetch "thanh cong"
        return goc_run(cmd, **kw)

    g.subprocess.run = _run_gia
    try:
        g._history_san_sang("arena/abc123-in4up")
    finally:
        g.subprocess.run = goc_run
    ok = len(goi_fetch) == 1 and "arena/abc123-in4up" in goi_fetch[0]
    if not ok:
        failures += 1
    print(f"{'✅' if ok else '❌'} chưa có ref nhánh ⇒ cổng TỰ FETCH nhánh đó (chống đỏ oan do clone shallow)")
    if not ok:
        print(f"     | lệnh fetch đã gọi: {goi_fetch}")

    # Ca ghép D — BẪY CI THẬT (2026-12-10, sập lần hai): repo NÔNG.
    # `origin/<nhánh>` VẪN tồn tại trong clone `--depth 1` nhưng chỉ trỏ 1 commit.
    # Cổng cũ thấy ref là tưởng đủ lịch sử ⇒ không fetch ⇒ `git log --grep` soi 1
    # commit ⇒ báo ĐỎ oan. Cổng phải gọi `--unshallow` (hoặc `--deepen`) TRƯỚC.
    goi_sau = []
    goc_run2 = g.subprocess.run

    class _Nong:
        returncode = 0
        stdout = "true"                        # repo nong
        stderr = ""

    class _Sau:
        returncode = 0
        stdout = "false"                       # da lam sau xong
        stderr = ""

    def _run_nong(cmd, **kw):
        if cmd[:3] == ["git", "rev-parse", "--is-shallow-repository"]:
            return _Nong()
        if cmd[:2] == ["git", "fetch"]:
            goi_sau.append(cmd)
            return _Sau()
        return goc_run2(cmd, **kw)

    g.subprocess.run = _run_nong
    try:
        g._history_san_sang("arena/abc123-in4up")
    finally:
        g.subprocess.run = goc_run2
    da_lam_sau = any("--unshallow" in c or any(x.startswith("--deepen") for x in c)
                     for c in goi_sau)
    ok = da_lam_sau
    if not ok:
        failures += 1
    print(f"{'✅' if ok else '❌'} repo NÔNG ⇒ cổng phải LÀM SÂU trước khi soi lịch sử")
    if not ok:
        print(f"     | lệnh fetch đã gọi: {goi_sau}")

    # Ca ghép B: thiếu hẳn AGENT-SYNC.md ⇒ phải ĐỎ.
    g.SYNC = Path("/tmp/__khong_ton_tai__.md")
    try:
        errors, _ = g.kiem()
    finally:
        g.SYNC = goc_sync
    ok = bool(errors)
    if not ok:
        failures += 1
    print(f"{'✅' if ok else '❌'} thiếu AGENT-SYNC.md ⇒ phải ĐỎ")

    g.nhanh_tren_remote, g.co_commit_mang_ma = goc_remote, goc_commit

    print()
    if failures:
        print(f"❌ {failures} ca hỏng — cổng bàn giao chưa đáng tin.")
        return 1
    total = len(CASES) + 4
    print(f"✅ {total}/{total} ca đạt — cổng bắt được việc bỏ dở và không chặn oan.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

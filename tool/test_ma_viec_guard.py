#!/usr/bin/env python3
"""Tự kiểm cho cổng KHỚP LỆNH — thử phá `ma_viec_guard.py` trước khi tin nó.

Học từ MicroGems (2026-08-21): họ đặt `test_ma_viec_guard.py` chạy **ngay trước**
cổng trong CI. Lý do: một cổng chỉ được thử trên bản sạch là cổng **chưa được
kiểm** — nó có thể xanh vì không kiểm gì cả.

Cách làm: dựng một repo giả trong thư mục tạm, ghi file, chạy cổng như tiến trình
con, rồi khẳng định ĐỎ/XANH + mã thoát. Không đụng file thật của repo.

Chạy:  python3 tool/test_ma_viec_guard.py        (exit 1 nếu có ca hỏng)
"""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

GUARD = Path(__file__).resolve().parent / "ma_viec_guard.py"

HEADER = "| Mã việc | Nhánh | Việc (1 mục tiêu) | Trạng thái | Commit đã push | CI | Chặn bởi |\n|---|---|---|---|---|---|---|\n"


def row(code: str, branch: str = "*(chưa cấp)*", name: str = "việc thử") -> str:
    return f"| `{code}` | {branch} | **{name}** | 🟡 chờ | — | — | — |\n"


PROMPT_OK = """# TTS-001-VOICE-FOLDER — việc thử

**Mã việc:** `TTS-001-VOICE-FOLDER`

> **EM NHẬN `TTS-001-VOICE-FOLDER` — nhánh `{TEN_NHANH}`**

Nội dung.
"""


def build(root: Path, *, sync: str, prompt: str = PROMPT_OK, kanban: str = "") -> None:
    (root / "docs/project").mkdir(parents=True, exist_ok=True)
    (root / "docs/Bangiao").mkdir(parents=True, exist_ok=True)
    (root / "tool").mkdir(parents=True, exist_ok=True)
    (root / "docs/project/AGENT-SYNC.md").write_text(sync, encoding="utf-8")
    (root / "docs/Bangiao/PROMPT-THU.md").write_text(prompt, encoding="utf-8")
    (root / "docs/project/KANBAN.md").write_text(kanban, encoding="utf-8")
    shutil.copy2(GUARD, root / "tool/ma_viec_guard.py")


def run_guard(root: Path, env_extra: dict[str, str] | None = None) -> tuple[int, str]:
    env = {k: v for k, v in os.environ.items()
           if k not in {"GITHUB_HEAD_REF", "GITHUB_REF_NAME"}}
    if env_extra:
        env.update(env_extra)
    proc = subprocess.run(
        [sys.executable, str(root / "tool/ma_viec_guard.py"), "--check"],
        capture_output=True, text=True, cwd=str(root), env=env, timeout=120,
    )
    return proc.returncode, proc.stdout + proc.stderr


CASES: list[tuple[str, callable, int]] = []


def case(name: str, expect_exit: int):
    def deco(fn):
        CASES.append((name, fn, expect_exit))
        return fn
    return deco


@case("bản sạch ⇒ XANH", 0)
def _(root: Path):
    build(root, sync=HEADER + row("TTS-001-VOICE-FOLDER"))
    return {}


@case("thiếu file AGENT-SYNC ⇒ vẫn XANH (không đỏ oan)", 0)
def _(root: Path):
    build(root, sync="")
    (root / "docs/project/AGENT-SYNC.md").unlink()
    return {}


@case("thiếu file prompt ⇒ vẫn XANH", 0)
def _(root: Path):
    build(root, sync=HEADER + row("TTS-001-VOICE-FOLDER"))
    (root / "docs/Bangiao/PROMPT-THU.md").unlink()
    return {}


@case("phá 1: nhân đôi dòng bảng ⇒ ĐỎ", 1)
def _(root: Path):
    r = row("TTS-001-VOICE-FOLDER")
    build(root, sync=HEADER + r + r)
    return {}


@case("phá 2: prompt khai lệch 1 ký tự ⇒ ĐỎ", 1)
def _(root: Path):
    bad = PROMPT_OK.replace("**Mã việc:** `TTS-001-VOICE-FOLDER`",
                            "**Mã việc:** `TTS-001-VOICE-FOLDE`")
    build(root, sync=HEADER + row("TTS-001-VOICE-FOLDER"), prompt=bad)
    return {}


@case("phá 3: xoá câu xưng danh ⇒ ĐỎ", 1)
def _(root: Path):
    build(root, sync=HEADER + row("TTS-001-VOICE-FOLDER"),
          prompt=PROMPT_OK.replace("EM NHẬN", "EM NHAN"))
    return {}


@case("phá 4: mã rác vùng lạ ⇒ ĐỎ", 1)
def _(root: Path):
    build(root, sync=HEADER + row("FIX1-001-XYZ"))
    return {}


@case("phá 5: prompt mồ côi (mã không có trong prompt) ⇒ VÀNG, vẫn XANH", 0)
def _(root: Path):
    build(root, sync=HEADER + row("TTS-001-VOICE-FOLDER") + row("AI-001-CHAT-DEPTH"))
    return {}


@case("phá 6: khai sai nhánh so với nhánh CI ⇒ ĐỎ", 1)
def _(root: Path):
    build(root, sync=HEADER + row("TTS-001-VOICE-FOLDER", branch="`arena/deadbeef-in4up`"))
    return {"GITHUB_HEAD_REF": "arena/2950fe23-in4up"}


@case("phá 6b: khai ĐÚNG nhánh ⇒ XANH", 0)
def _(root: Path):
    build(root, sync=HEADER + row("TTS-001-VOICE-FOLDER", branch="`arena/2950fe23-in4up`"))
    return {"GITHUB_HEAD_REF": "arena/2950fe23-in4up"}


@case("phá 6c: dòng `*(chưa cấp)*` + có nhánh CI ⇒ XANH (chưa cấp là hợp lệ)", 0)
def _(root: Path):
    build(root, sync=HEADER + row("TTS-001-VOICE-FOLDER"))
    return {"GITHUB_HEAD_REF": "arena/2950fe23-in4up"}


@case("cổng KHÔNG tự tạo file khi thiếu", 0)
def _(root: Path):
    build(root, sync="")
    (root / "docs/project/AGENT-SYNC.md").unlink()
    return {}


# ── Dạng mã (2): <VÙNG>-<CHỮ>-<SỐ> ─────────────────────────────────────────
# Cổng từng "mù" với dạng này: nó bỏ qua im lặng, báo "0 lỗi" trong khi KHÔNG
# kiểm gì. Bốn ca dưới khoá lại để không tái phát.

PROMPT_DASH = """# READ-FOCUS-003 — việc thử

**Mã việc:** `READ-FOCUS-003`

> **EM NHẬN `READ-FOCUS-003` — nhánh `{TEN_NHANH}`**

Nội dung.
"""


@case("dạng 2 (READ-FOCUS-003) hợp lệ ⇒ XANH", 0)
def _(root: Path):
    build(root, sync=HEADER + row("READ-FOCUS-003"), prompt=PROMPT_DASH)
    return {}


@case("dạng 2: thiếu câu xưng danh vẫn phải ĐỎ (không được 'mù')", 1)
def _(root: Path):
    build(root, sync=HEADER + row("READ-FOCUS-003"),
          prompt=PROMPT_DASH.replace("EM NHẬN", "EM NHAN"))
    return {}


@case("dạng 2: khai lệch số vẫn phải ĐỎ", 1)
def _(root: Path):
    build(root, sync=HEADER + row("READ-FOCUS-003"),
          prompt=PROMPT_DASH.replace("**Mã việc:** `READ-FOCUS-003`",
                                     "**Mã việc:** `READ-FOCUS-004`"))
    return {}


@case("ô '—' (chưa có mã) KHÔNG bị coi là mã sai dạng ⇒ XANH", 0)
def _(root: Path):
    build(root, sync=HEADER + "| — | `arena/x-in4up` | việc cũ | ✅ | — | — | — |\n"
          + row("TTS-001-VOICE-FOLDER"))
    return {}


def main() -> int:
    failures = 0
    print(f"Tự kiểm cổng KHỚP LỆNH — {len(CASES)} ca\n")
    for name, fn, expect in CASES:
        tmp = Path(tempfile.mkdtemp(prefix="guard-test-"))
        try:
            env_extra = fn(tmp)
            code, out = run_guard(tmp, env_extra)
            ok = code == expect
            mark = "✅" if ok else "❌"
            print(f"{mark} {name} — exit {code} (mong {expect})")
            if not ok:
                failures += 1
                for line in out.strip().splitlines()[-8:]:
                    print(f"     | {line}")
            # cổng không được tạo file mới ngoài 3 file đã dựng
            created = sorted(
                str(p.relative_to(tmp)) for p in tmp.rglob("*") if p.is_file()
            )
            unexpected = [c for c in created
                          if c not in {"docs/project/AGENT-SYNC.md",
                                       "docs/project/KANBAN.md",
                                       "docs/Bangiao/PROMPT-THU.md",
                                       "tool/ma_viec_guard.py"}]
            if unexpected:
                print(f"     ❌ cổng đã TẠO file lạ: {unexpected}")
                failures += 1
        finally:
            shutil.rmtree(tmp, ignore_errors=True)

    print()
    if failures:
        print(f"❌ {failures} ca hỏng — cổng chưa đáng tin, ĐỪNG dựa vào nó.")
        return 1
    print(f"✅ {len(CASES)}/{len(CASES)} ca đạt — cổng bắt được lỗi thật và không đỏ oan.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

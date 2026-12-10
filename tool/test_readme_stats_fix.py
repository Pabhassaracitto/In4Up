#!/usr/bin/env python3
"""Tự kiểm `readme_stats_fix.py` — cổng tự cập nhật số liệu README.

Vì sao cần, và vì sao phải có ca về LỖ HỔNG CỦA CỔNG CŨ:

    `refresh_readme_stats.py --check` chỉ đòi con số **xuất hiện ở đâu đó** trong tệp.
    Đã đo được (2026-12-10): đổi dòng 12 của README thành `**999** rows` mà vẫn OK,
    vì số `313` còn nằm ở dòng 87 và 90. Tức cổng cũ KHÔNG bắt được số sai ở đúng
    chỗ — nó chỉ bắt được "số đúng không còn ở đâu cả".

    Cổng mới (`--ap-dung`) ghi lại đúng số dòng, nên nó sửa được cả trường hợp đó.

Bài học đã trả giá, ghi lại để không ai lặp: bản đầu của cổng dùng
`re.subn(mẫu, thay, toàn_tệp, count=1)` ⇒ khớp nhầm vào phần tài liệu nhúng ở cuối
README, thay số vào đó, để nguyên văn bản thật ở trên ⇒ README thành hai bản chồng
nhau (diff 657 dòng). Phải `git checkout` huỷ. Vì vậy cổng hiện tại:
  * sửa THEO SỐ DÒNG, không dò mẫu toàn tệp;
  * dùng `str.replace`, không regex;
  * dòng nào không khớp thì BÁO, không đoán.

Chạy: python3 tool/test_readme_stats_fix.py
"""

from __future__ import annotations

import importlib.util
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

TOOL = Path(__file__).resolve().parent
REPO = TOOL.parent


def nap_module(tmp: Path):
    """Nạp `readme_stats_fix` nhưng trỏ ROOT vào thư mục tạm.

    Phải XOÁ `refresh_readme_stats` khỏi `sys.modules` và đặt `tmp/tool` lên đầu
    `sys.path`: `readme_stats_fix` import `measure` từ đó, và `ROOT` của nó được tính
    lúc import. Không xoá thì ca thứ hai dùng lại module của ca thứ nhất — trỏ vào
    thư mục đã bị xoá, và lỗi hiện ra là "không thấy pubspec.yaml", rất khó đoán.
    """
    shutil.copy(TOOL / "refresh_readme_stats.py", tmp / "tool/refresh_readme_stats.py")
    shutil.copy(TOOL / "readme_stats_fix.py", tmp / "tool/readme_stats_fix.py")
    sys.modules.pop("refresh_readme_stats", None)
    sys.modules.pop("fix_tmp", None)
    for cu in [p for p in sys.path if p.endswith("/tool")]:
        sys.path.remove(cu)
    sys.path.insert(0, str(tmp / "tool"))
    spec = importlib.util.spec_from_file_location("fix_tmp", tmp / "tool/readme_stats_fix.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)          # type: ignore[union-attr]
    mod.REPO = tmp
    mod.README_EN = tmp / "README.md"
    mod.README_VI = tmp / "README.vi.md"
    return mod


def dung_repo(tmp: Path) -> None:
    """Repo tối thiểu đủ để `measure()` chạy: pubspec, lib, test, docs, workflows."""
    (tmp / "tool").mkdir(parents=True)
    (tmp / "pubspec.yaml").write_text("name: x\nversion: 1.2.3+4\n", encoding="utf-8")
    for d in ("lib/l10n", "lib/features/a", "test", "docs/adr", "docs/project",
              ".github/workflows"):
        (tmp / d).mkdir(parents=True, exist_ok=True)
    (tmp / "lib/main.dart").write_text("a\nb\nc\n", encoding="utf-8")
    (tmp / "lib/features/a/x.dart").write_text("x\n", encoding="utf-8")
    (tmp / "test/a_test.dart").write_text("t\n", encoding="utf-8")
    (tmp / "lib/l10n/app_en.arb").write_text('{"@x":{},"k":""}', encoding="utf-8")
    (tmp / "docs/adr/0001-x.md").write_text("a\n", encoding="utf-8")
    (tmp / "docs/project/PLAN.md").write_text("### PLAN-001 — x\n", encoding="utf-8")
    (tmp / ".github/workflows/a.yml").write_text("on: push\n", encoding="utf-8")
    (tmp / "docs/project/KANBAN.md").write_text(
        "## Tổng quan\n\n| ID | Việc | Trạng thái |\n|---|---|---|\n"
        "| A-001-X | việc | ✅ done |\n| B-001-Y | việc | 🔨 doing |\n\n## Khác\n",
        encoding="utf-8",
    )
    # README tối thiểu, ĐÚNG số dòng mà bảng của cổng nhắm tới
    en = ["x"] * 1000
    en[11] = "- Kanban: **2** rows; **1** done, **1** in flight, **0** proposed, **0** blocked (**0** cards await on-device acceptance)."
    en[12] = "- **1** Dart files; **4** lines in `lib/`; **1** `*_test.dart` files."
    en[13] = "- **1** ADR files; **1** PLAN entries; **1** ARB catalogues; **1** message keys."
    en[14] = "- **1** self-contained domain modules; **1 files** in features; **0** lines native; 1 workflows."
    en[86] = "| Work cards on the board | **2** rows — ✅ **1** done · 🔨 **1** in flight · 📋 **0** proposed · 🚫 **0** blocked · ⏳ **0** awaiting device |"
    en[88] = "| Architecture decisions | **1** ADR files in [`docs/adr/`](docs/adr) — ADR-0001 → ADR-0100 |"
    en[89] = "| Accepted plans | **1** PLAN entries in [`docs/project/PLAN.md`](docs/project/PLAN.md) |"
    en[90] = "| Code size | **1** Dart files · **4** lines in `lib/` · **1** `*_test.dart` files |"
    en[92] = "| UI locales | **1** ARB catalogues · **1** message keys in `app_en.arb` |"
    en[92] = en[92]
    en[451] = "| `lib/l10n/` | 1 ARB catalogues × **1** keys + generated localisations |"
    en[457] = "| `docs/` | Governance, Kanban (+ self-generated status index), **1** plans, **1** ADR files, agent skills, handovers, user guide |"
    en[458] = "| `test/`, `tool/`, `scripts/` | **1** `*_test.dart` files, i18n tooling, CI helpers, importers |"
    (tmp / "README.md").write_text("\n".join(en), encoding="utf-8")
    (tmp / "README.vi.md").write_text("\n".join(["x"] * 1000), encoding="utf-8")


def main() -> int:
    failures = 0
    total = 0
    print("Tự kiểm cổng CẬP NHẬT SỐ LIỆU README\n")

    # ── Ca 1: sửa đúng số dòng, không lan sang chỗ khác
    tmp = Path(tempfile.mkdtemp(prefix="statsfix-"))
    try:
        dung_repo(tmp)
        mod = nap_module(tmp)
        truoc = (tmp / "README.md").read_text(encoding="utf-8").split("\n")
        s = mod.measure()
        canh_bao = mod.ap_dung(s, tmp / "README.md", mod.DONG_EN, mod.THAY_SO_EN, mod._so_trong_dong(s))
        sau = (tmp / "README.md").read_text(encoding="utf-8").split("\n")
        total += 1
        # dòng 12 phải đúng số đo thật (2 rows, 1 done, 1 doing)
        ok = "**2** rows" in sau[11] and "**1** done" in sau[11] and "**1** in flight" in sau[11]
        # số dòng KHÔNG được đổi
        ok = ok and len(truoc) == len(sau)
        print(f"{'✅' if ok else '❌'} sửa đúng dòng 12, KHÔNG đổi số dòng của tệp — {len(sau)} dòng")
        if not ok:
            failures += 1
            print(f"     truoc[11]: {truoc[11][:90]}")
            print(f"     sau[11]  : {sau[11][:90]}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    # ── Ca 2: ĐÂY LÀ CA CỦA LỖ HỔNG CỔNG CŨ
    # Làm dòng 12 sai trong khi số đúng vẫn còn ở dòng khác ⇒ --check cũ báo OK,
    # còn cổng mới phải ghi lại đúng.
    tmp = Path(tempfile.mkdtemp(prefix="statsfix-"))
    try:
        dung_repo(tmp)
        mod = nap_module(tmp)
        p = tmp / "README.md"
        t = p.read_text(encoding="utf-8")
        p.write_text(t.replace("- Kanban: **2** rows", "- Kanban: **999** rows", 1), encoding="utf-8")
        s = mod.measure()
        mod.ap_dung(s, p, mod.DONG_EN, mod.THAY_SO_EN, mod._so_trong_dong(s))
        sau = p.read_text(encoding="utf-8").split("\n")
        total += 1
        ok = "**2** rows" in sau[11] and "999" not in sau[11]
        print(f"{'✅' if ok else '❌'} số SAI ở dòng 12 được ghi lại đúng (cổng cũ bỏ sót ca này)")
        if not ok:
            failures += 1
            print(f"     sau[11]: {sau[11][:100]}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    # ── Ca 3: dòng đã đổi câu chữ ⇒ phải BÁO, không được im lặng sửa bừa
    tmp = Path(tempfile.mkdtemp(prefix="statsfix-"))
    try:
        dung_repo(tmp)
        mod = nap_module(tmp)
        p = tmp / "README.md"
        t = p.read_text(encoding="utf-8")
        p.write_text(t.replace("| `lib/l10n/` | 1 ARB catalogues ×", "| `lib/l10n/` | BỊ ĐỔI CÂU ×", 1), encoding="utf-8")
        s = mod.measure()
        canh_bao = mod.ap_dung(s, p, mod.DONG_EN, mod.THAY_SO_EN, mod._so_trong_dong(s))
        total += 1
        # Các dòng khác của README giả còn lệch số thật nên cũng báo — chỉ cần chắc
        # rằng dòng 452 (dòng duy nhất bị đổi câu chữ) CÓ trong cảnh báo.
        ok = any("dòng 452" in m for m in canh_bao)
        print(f"{'✅' if ok else '❌'} dòng đổi câu chữ bị BÁO ({len(canh_bao)} cảnh báo), không đoán")
        if not ok:
            failures += 1
            for m in canh_bao:
                print(f"     | {m}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    # ── Ca 4: dấu "đang sửa" còn sót ⇒ phải TỪ CHỐI (không ghi tiếp lên tệp nửa vời)
    tmp = Path(tempfile.mkdtemp(prefix="statsfix-"))
    try:
        dung_repo(tmp)
        mod = nap_module(tmp)
        p = tmp / "README.md"
        p.write_text(mod.DA_SUA + "\n" + p.read_text(encoding="utf-8"), encoding="utf-8")
        subprocess.run(["git", "init", "-q"], cwd=str(tmp), check=True)
        total += 1
        try:
            mod.ci("arena/test-in4up")
            ok = False
        except mod.KhongChapNhanDuoc:
            ok = True
        print(f"{'✅' if ok else '❌'} còn dấu `da-sua` ⇒ TỪ CHỐI ghi tiếp")
        if not ok:
            failures += 1
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    # ── Ca 5: từ chối chạy trên `main` — GOVERNANCE §4b không được dựng lại main
    tmp = Path(tempfile.mkdtemp(prefix="statsfix-"))
    try:
        dung_repo(tmp)
        mod = nap_module(tmp)
        subprocess.run(["git", "init", "-q"], cwd=str(tmp), check=True)
        total += 1
        try:
            mod.ci("main")
            ok = False
        except mod.KhongChapNhanDuoc as exc:
            ok = "main" in str(exc)
        print(f"{'✅' if ok else '❌'} TỪ CHỐI chạy trên nhánh `main` (bảo vệ lịch sử)")
        if not ok:
            failures += 1
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    print()
    if failures:
        print(f"❌ {failures}/{total} ca hỏng — cổng cập nhật số liệu chưa đáng tin.")
        return 1
    print(f"✅ {total}/{total} ca đạt — ghi đúng dòng, báo khi lệch, từ chối khi nguy hiểm.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

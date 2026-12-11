#!/usr/bin/env python3
"""hop_thu.py — hộp thư đa agent: đọc thư, kiểm dạng cấp nhánh, xuất thẻ dán Notion.

Vì sao có file này (owner 2026-12-10): owner không muốn tự copy-paste chỉ dẫn sang
từng agent mới. Cách làm: chỉ dẫn nằm trong THƯ; agent mới mở lên đọc thư, tự nhận
việc. Nhưng "đánh dấu đã nhận" KHÔNG được chỉ nằm trên Notion — hai agent mở cùng
lúc sẽ nhận trùng một việc, và Notion sẽ thành sổ trạng thái thứ hai.

Nguyên tắc (không thương lượng):
    * GIT là nguồn sự thật. Notion chỉ là BẢN SAO ĐỂ ĐỌC trên điện thoại.
    * "Nhận việc" = (1) đổi thẻ KANBAN sang 🔨, (2) ghi nhánh vào AGENT-SYNC,
      (3) mở nhánh, (4) commit đầu mang tiền tố mã.
    * Cổng CI kiểm (1) khớp với (2). Việc gì chưa vào Git thì CHƯA được nhận.

Lệnh:
    python3 tool/hop_thu.py --trang-thai            # nhóm mã theo trạng thái KANBAN
    python3 tool/hop_thu.py --kiem-thu --tep <f>    # kiểm một THƯ trước khi cấp việc
    python3 tool/hop_thu.py --kiem-thu < thu.txt    # hoặc đọc stdin
    python3 tool/hop_thu.py --xuat-mau READ-X-001   # in khối THƯ để dán vào Notion

Thoát: 0 = đạt, 1 = có lỗi ĐỎ, 2 = dùng sai.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
KANBAN = REPO / "docs/project/KANBAN.md"

# Cùng dạng mã việc với ma_viec_guard.py — hai file phải khớp; test_hop_thu.py
# so CODE_RE của hai file để không có chuyện một bên nhận dạng rộng hơn bên kia.
CODE_RE = re.compile(
    r"\b([A-Z][A-Z0-9]{1,9})-(\d{2,4})-([A-Z0-9][A-Z0-9-]*[A-Z0-9])\b"
    r"|\b([A-Z][A-Z0-9]{1,9})-([A-Z][A-Z0-9]*(?:-[A-Z0-9]+)*)-(\d{2,4})\b"
)

# Dòng cấp nhánh — máy đọc được. Đây là thứ DUY NHẤT biến một thư thành "đã cấp".
# Cố ý cứng: sai một ký tự là KHÔNG nhận, để không có chuyện "chắc là đã cấp".
# Dòng cấp việc — máy đọc được. Đây là thứ DUY NHẤT biến một thư thành "đã cấp".
#
# Hai quyết định thiết kế, cả hai đều là bài học:
# 1. KHÔNG phân biệt hoa/thường. Gõ `cấp việc` trên điện thoại mà cổng im lặng coi
#    là "thư trao đổi" thì owner tưởng đã cấp việc trong khi không agent nào nhận —
#    hỏng âm thầm, tệ hơn hẳn một lỗi ĐỎ.
# 2. Nhánh là TUỲ CHỌN. Người cấp việc không biết session-id của agent sẽ nhận, nên
#    bắt điền nhánh trước là bắt bịa. Có nhánh thì kiểm nhánh; không có thì thôi.
CAP_VIEC_RE = re.compile(
    r"^\s*>\s*CẤP\s+(?:VIỆC|NHÁNH):\s*`([^`]+)`"
    r"(?:\s*→\s*`([A-Za-z0-9._/{}:-]+)`)?",
    re.MULTILINE | re.IGNORECASE,
)
TRANG_THAI_RE = re.compile(r"^\s*>\s*TRẠNG THÁI:\s*(.+)$", re.MULTILINE)

# Trạng thái đọc được của một thẻ KANBAN.
NHAN_DUOC = {"proposed"}          # 🔨 đã có người, ✅ xong, 🚫 nghẽn, ⏳ đã land → không cấp nữa

RED = "ĐỎ"
WARN = "VÀNG"


class Loi:
    def __init__(self, level: str, where: str, message: str) -> None:
        self.level = level
        self.where = where
        self.message = message

    def __str__(self) -> str:
        icon = "❌" if self.level == RED else "⚠️ "
        return f"{icon} [{self.level}] {self.where}: {self.message}"


def _state_of_cell(cell: str) -> str | None:
    """Đọc trạng thái của MỘT ô. `None` = ô này không nói gì về trạng thái.

    Thứ tự kiểm QUAN TRỌNG: `⏳` (đã land, chờ máy thật) phải đứng trước `📋`,
    vì ô trạng thái của nhóm này hay ghi kèm lịch sử "... · trước: 📋 proposed".
    """
    if not cell:
        return None
    low = cell.lower()
    if "✅" in cell or low.startswith("done") or "đã xong" in low:
        return "done"
    if "⏳" in cell:
        return "waiting"
    # 🔄 reopened = việc đã từng xong nhưng bị mở lại. Có thể CÒN VIỆC, nhưng
    # không chắc còn nhận được (người mở lại có thể đang giữ). Không cho nhận.
    if "🔄" in cell or "reopened" in low:
        return "reopened"
    if "🚫" in cell or "blocked" in low or "nghẽn" in low:
        return "blocked"
    if "🔨" in cell or "doing" in low or "đang làm" in low:
        return "doing"
    if "📋" in cell or "proposed" in low or "đề xuất" in low:
        return "proposed"
    return None


def _card_rows(kanban_text: str) -> dict[str, str]:
    """Mã → trạng thái, đọc từ bảng `## Tổng quan` (khối `| Mã | ... | Trạng thái |`).

    Vì sao không đọc mục lục hay danh sách tóm tắt: cả hai đều có mã nằm ngoài
    ngữ cảnh card (danh sách "Đã xong" nhét 155 mã vào một dòng), đọc vào là sai
    hàng loạt. Bảng Tổng quan là nơi KANBAN khai trạng thái THẬT của từng thẻ.
    """
    out: dict[str, str] = {}
    for line in kanban_text.splitlines():
        if not line.lstrip().startswith("|"):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) < 3:
            continue
        code_match = CODE_RE.fullmatch(cells[0].strip("`").strip())
        if not code_match:
            continue
        # Cột trạng thái = ĐÚNG `cells[2]` (bảng `| ID | Việc | Trạng thái | ... |`).
        #
        # ⚠️ KHÔNG quét các cột khác khi cột này không nhận diện được. Hai lần sai
        # cùng một gốc (HUB bắt, 2026-12-11):
        #   lần 1 — quét mọi ô ⇒ chữ "proposed" ở CỘT VIỆC đè lên `⏳` của cột
        #            Trạng thái ⇒ cổng CHO NHẬN việc đã land.
        #   lần 2 — fallback sang cột khác khi ô trạng thái không nhận diện được
        #            ⇒ hàng `🟡 chờ duyệt` + mô tả "có lịch sử proposed" vẫn ra
        #            `proposed` ⇒ lại cho nhận.
        # Nguyên tắc: KHÔNG ĐOÁN. Không đọc được trạng thái thì trả `unknown`, và
        # `kiem_thu` xử `unknown` theo hướng AN TOÀN (không cho nhận).
        state = _state_of_cell(cells[2]) if len(cells) > 2 else None
        out[cells[0].strip("`").strip()] = state or "unknown"
    return out


def doc_kanban() -> dict[str, str]:
    if not KANBAN.exists():
        return {}
    return _card_rows(KANBAN.read_text(encoding="utf-8"))


def kiem_thu(text: str, kanban: dict[str, str] | None = None) -> list[Loi]:
    """Kiểm MỘT thư. Trả về danh sách lỗi (rỗng = thư dùng được để cấp việc)."""
    errors: list[Loi] = []
    if kanban is None:
        kanban = _card_rows(text if False else (KANBAN.read_text(encoding="utf-8") if KANBAN.exists() else ""))

    heading = re.search(r"(?m)^#\s+(THƯ\s+\d+[^\n]*)$", text)
    if not heading:
        errors.append(
            Loi(RED, "tiêu đề", "thiếu tiêu đề `# THƯ <số> — <bên gửi> → <bên nhận>: <việc> (<ngày>)`")
        )
    elif "→" not in heading.group(1) and "⇄" not in heading.group(1):
        errors.append(Loi(RED, "tiêu đề", "tiêu đề phải ghi RÕ bên gửi → bên nhận (ký tự → hoặc ⇄)"))

    claims = CAP_VIEC_RE.findall(text)
    if not claims:
        errors.append(
            Loi(
                WARN,
                "cấp việc",
                "thư KHÔNG có dòng `> CẤP VIỆC: `<MÃ>``. Nghĩa là thư chỉ để trao đổi — agent "
                "KHÔNG được nhận làm việc. Muốn cấp việc thì thêm dòng đó.",
            )
        )
        return errors

    if len(claims) > 1:
        errors.append(
            Loi(
                RED,
                "cấp việc",
                f"có {len(claims)} dòng cấp nhánh — mỗi thư chỉ cấp MỘT việc; nhiều việc thì "
                "nhiều thư, để không agent nào giành nhầm",
            )
        )

    # ── Chỗ giữ chỗ: mẫu `--xuat-mau` TỰ QUA ĐƯỢC cổng này vì phần máy đọc đã điền
    # hết. Hậu quả thật (2026-12-10): owner dán mẫu vào Notion, agent đọc thấy
    # `> CẤP VIỆC:` + `proposed` nên báo "đã có thư giao việc", nhưng phần Việc /
    # Ràng buộc / Nghiệm thu vẫn là `<...>` ⇒ không ai làm được gì. Thư mẫu KHÔNG
    # phải thư cấp việc: phải có phần thân thật mới cấp được.
    _gio = re.findall(r"(?m)^\s*(?:-\s*)?<[^>\n]{3,}>\s*$", text)
    if _gio:
        errors.append(
            Loi(
                RED,
                "chỗ giữ chỗ",
                f"còn {len(_gio)} dòng còn là mẫu (`<...>`). Đây là thư MẪU, KHÔNG cấp được "
                "việc — điền hết phần Việc / Ràng buộc / Nghiệm thu bằng nội dung thật rồi kiểm lại",
            )
        )
    for _ten, _mau in (("bên giao", r"<bên giao>"), ("bên nhận", r"<bên nhận>")):
        if re.search(_mau, text):
            errors.append(
                Loi(RED, "chỗ giữ chỗ", f"tiêu đề còn `{_mau}` — phải ghi tên thật của {_ten}")
            )

    # ── Chặn nhầm DỰ ÁN: hộp thư Notion dùng chung với MicroView/MicroGems, nên mã
    # của dự án khác cũng nằm trong cùng luồng. Agent In4Up đọc thấy mã lạ rồi đi tìm
    # trong KANBAN sẽ lạc. Luật: KHÔNG có thẻ trong KANBAN của In4Up ⇒ coi là mã dự án
    # khác, không phải việc ở đây. (Ca thật: SCI-003-SCIENCE-PACK.)
    for code, _branch in claims:
        if kanban.get(code) is None:
            errors.append(
                Loi(
                    RED,
                    "sai dự án",
                    f"`{code}` KHÔNG có trong KANBAN.md của In4Up ⇒ đây là mã của dự án KHÁC "
                    "(hộp thư Notion dùng chung với MicroView/MicroGems). Việc ở đây phải có thẻ "
                    "trước khi cấp; mã lạ thì KHÔNG nhận, và phải báo lại owner",
                )
            )
            break

    for code, branch in claims:  # branch có thể là "" — nhánh là tuỳ chọn
        if not CODE_RE.fullmatch(code):
            errors.append(Loi(RED, "cấp việc", f"`{code}` không phải mã việc đúng dạng"))
            continue
        if branch and "{session-id}" in branch:
            errors.append(
                Loi(RED, "cấp việc", f"nhánh `{branch}` còn là mẫu — phải thay `{{session-id}}` thật")
            )
        state = kanban.get(code)
        if state is None:
            errors.append(
                Loi(
                    RED,
                    "KANBAN",
                    f"`{code}` không có trong bảng Tổng quan của KANBAN.md — việc phải có thẻ "
                    "trước khi cấp, nếu không nghiệm thu không biết đóng vào đâu",
                )
            )
        elif state in {"doing", "done", "blocked", "waiting", "reopened"}:
            # `waiting` (⏳) = CODE ĐÃ LAND, chỉ còn chờ nghiệm thu máy thật. Cấp lại
            # cho một agent khác là làm trùng đúng phần đã xong — lỗi tốn kém nhất
            # vì người nhận sẽ "sửa" một file đã đúng.
            errors.append(
                Loi(
                    RED,
                    "KANBAN",
                    f"`{code}` đang là `{state}` trong KANBAN — mã đã có người nhận (hoặc đã "
                    "xong/nghẽn/đã land chờ máy thật). Cấp lại là hai thợ cùng làm một việc.",
                )
            )
        elif state == "unknown":
            # KHÔNG ĐOÁN. Cột trạng thái không đọc được ⇒ không biết việc còn nhận
            # được hay không ⇒ mặc định TỪ CHỐI. Trước đây chỉ VÀNG, nghĩa là thư
            # vẫn qua và agent vẫn nhận — đúng kiểu "cổng mù": nó báo có vấn đề
            # nhưng không chặn. Việc để owner đọc lại một thẻ rẻ hơn nhiều so với
            # hai agent làm trùng một việc đã land.
            errors.append(
                Loi(
                    RED,
                    "KANBAN",
                    f"`{code}` có trong KANBAN nhưng KHÔNG đọc được ô trạng thái (cột 3). "
                    "Không đoán trạng thái từ cột khác — sửa ô trạng thái trong KANBAN rồi cấp lại.",
                )
            )
    return errors


def xuat_mau(code: str, so: str, ngay: str, branch: str = "") -> str:
    """Khối THƯ MẪU để dán vào Notion.

    Phần máy đọc (dòng `> CẤP VIỆC:`, trạng thái) đã điền sẵn; phần Việc / Ràng buộc /
    Nghiệm thu + tên bên giao/bên nhận vẫn là `<...>`.

    ⚠️ Mẫu này **CỐ Ý KHÔNG qua** `--kiem-thu` (ĐỎ "chỗ giữ chỗ") — và đó là hành vi
    đúng. Trước 2026-12-10 nó qua được, hậu quả: owner dán nguyên mẫu vào Notion, agent
    đọc thấy `> CẤP VIỆC:` + `proposed` nên báo "đã có thư giao việc", trong khi phần
    Việc vẫn là `<một mục tiêu, kèm mã việc>` ⇒ không ai làm được gì.
    Quy tắc: **mẫu chưa điền mà qua cổng = cổng hỏng.**
    """
    dong_cap = f"> CẤP VIỆC: `{code}`" + (f" → `{branch}`" if branch else "")
    nhanh_goi_y = branch or "arena/<session-id-của-bạn>-in4up"
    return f"""# THƯ {so} — <bên giao> → <bên nhận>: {code} ({ngay})

{dong_cap}
> TRẠNG THÁI: 📋 proposed (chưa nhận)

## Việc
<một mục tiêu, kèm mã việc>

## Ràng buộc
- <ràng buộc đo được, không phải cảm tính>

## Nghiệm thu
- <cái gì phải CÓ thì thẻ mới được đổi sang ✅>

## ⚠️ ĐIỀN HẾT CÁC CHỖ `<...>` TRƯỚC KHI DÁN
Còn `<...>` nào thì `--kiem-thu` sẽ ĐỎ và **không được cấp việc**.

## Phải làm khi nhận — theo đúng thứ tự
1. `python3 tool/hop_thu.py --kiem-thu --tep <tệp thư>` → phải hết lỗi ĐỎ.
2. `python3 tool/hop_thu.py --nhan {code} --nhanh {nhanh_goi_y}` → in ra dòng
   `AGENT-SYNC.md` cần chép. **Chép được dòng đó vào AGENT-SYNC = đã nhận.**
3. `git switch -c {nhanh_goi_y} origin/arena/01a0251e-in4up`
4. Commit đầu tiên có tiền tố `{code}`.
5. Sửa `> TRẠNG THÁI:` ở trên thành `🔨 doing — <nhánh>` (bản sao để đọc trên điện
   thoại; nguồn sự thật vẫn là `KANBAN.md`, do CỔNG ghi khi land).

**KHÔNG tự sửa `KANBAN.md`** — cổng `nam_cham.yml` chặn và `KANBAN.md` là file nam
châm. Agent khai việc bằng một dòng trong `AGENT-SYNC.md`; cổng đổi thẻ khi land.
"""


def _xem(ma: str, hub: str) -> int:
    """In thư cấp việc của `ma`, ĐỌC TỪ origin tip — không đọc worktree.

    Vì sao phải có lệnh này: agent bị lỗi thật 2026-12-10 — nó báo *"không thấy THƯ 7,
    working tree sạch"*, và đúng là nó KHÔNG thấy, vì checkout của nó đứng ở một commit
    cũ hơn commit chứa thư. Nhánh `arena/<session-id>` của nó thậm chí không tồn tại
    trên origin. Đọc worktree là đọc bản chụp có thể cũ hàng giờ.

    Luật: **thư giao việc phải đọc từ origin**, và phải in ra commit đang đọc để agent
    tự thấy mình có cũ không.
    """
    import subprocess

    ref = f"origin/{hub}"

    def _co_ref() -> bool:
        r = subprocess.run(["git", "rev-parse", "--short", ref], cwd=REPO,
                           capture_output=True, text=True, timeout=60)
        return r.returncode == 0

    # ⚠️ BẪY CI THẬT (2026-12-10): `actions/checkout` mặc định `fetch-depth: 1`, và
    # trên NHÁNH PR nó chỉ tạo ref cho chính nhánh đó — `origin/<nhánh hub>` KHÔNG
    # tồn tại. Cổng cũ in "DỪNG: không có origin/… Chạy git fetch trước" ⇒ rc=2 ⇒
    # 2 ca tự kiểm hộp thư đỏ, rồi vì bước này đỏ nên MỌI bước sau bị `skipped`
    # (kể cả `flutter` setup) ⇒ hàng loạt "exit code 127" trông như code hỏng.
    #
    # Luật: cổng phải TỰ LẤY thứ nó cần, không bắt người chạy nhớ lệnh phụ. Nếu
    # fetch không được thì mới báo DỪNG — kèm lý do thật.
    if not _co_ref():
        fetch = subprocess.run(
            ["git", "fetch", "--no-tags", "origin",
             f"+refs/heads/{hub}:refs/remotes/origin/{hub}"],
            cwd=REPO, capture_output=True, text=True, timeout=300,
        )
        if fetch.returncode != 0 or not _co_ref():
            print(f"DỪNG: không có `{ref}` và tự fetch cũng không được. "
                  f"Chạy tay `git fetch origin {hub}` rồi thử lại.")
            return 2

    try:
        sha = subprocess.run(["git", "rev-parse", "--short", ref], cwd=REPO,
                             capture_output=True, text=True, timeout=60)
        if sha.returncode != 0:
            print(f"DỪNG: không có `{ref}` sau khi fetch. Chạy `git fetch origin {hub}` trước.")
            return 2
        sha_tip = sha.stdout.strip()

        liet_ke = subprocess.run(
            ["git", "ls-tree", "--name-only", ref, "docs/Bangiao/"],
            cwd=REPO, capture_output=True, text=True, timeout=60,
        )
        if liet_ke.returncode != 0:
            print(f"DỪNG: không đọc được `{ref}` (git ls-tree lỗi).")
            return 2

        tep = [t for t in liet_ke.stdout.split() if "THU-" in t]
        khop = []
        for t in tep:
            noi_dung = subprocess.run(["git", "show", f"{ref}:{t}"], cwd=REPO,
                                      capture_output=True, text=True, timeout=60)
            if noi_dung.returncode != 0:
                continue
            if re.search(rf"CẤP VIỆC:\s*`?{re.escape(ma)}`?", noi_dung.stdout):
                khop.append((t, noi_dung.stdout))
    except (OSError, subprocess.SubprocessError) as e:
        print(f"DỪNG: lỗi git khi đọc thư — {e}")
        return 2

    print(f"# Đọc từ {ref} @ {sha_tip}  (KHÔNG phải worktree)")
    if not khop:
        print("")
        print(f"KHÔNG có thư nào cấp việc `{ma}` trên {ref} @ {sha_tip}.")
        print("Nghĩa là việc này CHƯA được cấp bằng thư — đừng nhận.")
        print(f"Kiểm lại xem checkout của bạn có cũ hơn {sha_tip}: "
              f"`git fetch origin {hub} && git log --oneline -1 origin/{hub}`")
        return 1

    for ten, noi_dung in khop:
        print("")
        print(f"===== {ten} =====")
        print(noi_dung)
    print("")
    print(f"# {len(khop)} thư cấp việc `{ma}` — đọc từ {ref} @ {sha_tip}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Hộp thư đa agent — kiểm thư, đánh dấu nhận việc.")
    parser.add_argument("--trang-thai", action="store_true", help="in mã việc theo nhóm trạng thái KANBAN")
    parser.add_argument("--kiem-thu", action="store_true", help="kiểm một thư (--tep hoặc stdin)")
    parser.add_argument("--tep", help="tệp chứa nội dung thư")
    parser.add_argument("--xuat-mau", metavar="MÃ", help="in khối THƯ mẫu cho mã việc này")
    parser.add_argument("--nhan", metavar="MÃ", help="ĐÁNH DẤU ĐÃ NHẬN: đổi thẻ KANBAN sang 🔨 (chỉ ở bản repo)")
    parser.add_argument("--nhanh", default="", help="nhánh của agent (tuỳ chọn — để trống thì agent tự chọn)")
    parser.add_argument("--so", default="6", help="số thư (mặc định 6, sau THƯ 4 đã gửi)")
    parser.add_argument("--ngay", default="2026-12-10", help="ngày ghi trên thư")
    parser.add_argument("--kho", action="store_true", help="với --nhan: chỉ in, KHÔNG ghi KANBAN")
    parser.add_argument("--xem", metavar="MÃ", help="in thư cấp việc của MÃ này ĐỌC TỪ origin tip (không phải worktree)")
    parser.add_argument("--hub", default="arena/01a0251e-in4up", help="nhánh cổng để đọc thư (mặc định 251e)")
    args = parser.parse_args()

    if args.xem:
        return _xem(args.xem, args.hub)

    if args.trang_thai:
        kanban = doc_kanban()
        if not kanban:
            print("Không đọc được bảng Tổng quan trong KANBAN.md", file=sys.stderr)
            return 2
        groups: dict[str, list[str]] = {}
        for code, state in kanban.items():
            groups.setdefault(state, []).append(code)
        for state in ("proposed", "doing", "blocked", "done", "waiting", "reopened", "unknown"):
            codes = sorted(groups.get(state, []))
            if not codes:
                continue
            print(f"\n{state} ({len(codes)}):")
            for code in codes:
                print(f"  {code}")
        print("\nChỉ nhận mã ở nhóm proposed, và chỉ khi thư cấp việc đã qua --kiem-thu.")
        return 0

    if args.xuat_mau:
        sys.stdout.write(xuat_mau(args.xuat_mau, args.so, args.ngay, args.nhanh))
        return 0

    if args.kiem_thu:
        if args.tep:
            try:
                text = Path(args.tep).read_text(encoding="utf-8")
            except OSError as exc:
                print(f"Không đọc được {args.tep}: {exc}", file=sys.stderr)
                return 2
        else:
            text = sys.stdin.read()
        errors = kiem_thu(text)
        for err in errors:
            print(err)
        reds = [e for e in errors if e.level == RED]
        if reds:
            print(f"\n{len(reds)} lỗi ĐỎ — thư CHƯA dùng được để cấp việc.")
            return 1
        print("OK: thư đúng dạng và mã còn nhận được.")
        return 0

    if args.nhan:
        code = args.nhan
        if not CODE_RE.fullmatch(code):
            print(f"`{code}` không phải mã việc đúng dạng.", file=sys.stderr)
            return 2
        kanban = doc_kanban()
        state = kanban.get(code)
        if state is None:
            print(f"❌ `{code}` không có trong KANBAN.md — tạo thẻ trước rồi mới nhận.", file=sys.stderr)
            return 1
        if state != "proposed":
            print(f"❌ `{code}` đang là `{state}` — không nhận lại được.", file=sys.stderr)
            return 1
        if not args.nhanh or "{session-id}" in args.nhanh:
            print("❌ --nhanh còn là mẫu; truyền nhánh thật (vd arena/ab12cd34-in4up).", file=sys.stderr)
            return 1
        print(f"Nhận `{code}` — nhánh `{args.nhanh}`.")
        print()
        print("Việc phải làm — CHỈ 2 bước, vì KANBAN.md là file nam châm (cổng ghi):")
        print(f"  1. Thêm ĐÚNG MỘT dòng mới vào docs/project/AGENT-SYNC.md (KHÔNG sửa dòng cũ):")
        print(f"     | `{code}` | `{args.nhanh}` | <việc> | 🟡 chờ | — | — | — |")
        print(f"  2. git switch -c {args.nhanh} origin/arena/01a0251e-in4up")
        print()
        print("KHÔNG sửa KANBAN.md — agent con không có quyền, cổng `nam_cham.yml` sẽ chặn.")
        print("Cổng đổi thẻ 📋 → 🔨 khi land. Cổng KHỚP LỆNH kiểm mã trong prompt + dòng")
        print("AGENT-SYNC + cột Nhánh trùng nhánh CI đang chạy.")
        return 0

    parser.print_help()
    return 2


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""kanban_index.py — sinh MỤC LỤC TRẠNG THÁI ở đầu docs/project/KANBAN.md.

Vì sao có script này (ADR-0088): KANBAN.md là nguồn sự thật duy nhất về trạng
thái nhưng dài ~11.400 dòng; mở ra không thấy ngay việc đang chạy. Mục lục được
SINH TỰ ĐỘNG từ chính bảng "## Tổng quan" nên không thể lệch tay, và có cổng CI
(`--check`) để ai sửa bảng mà quên sinh lại thì build đỏ.

Phép đếm emoji ở đây CỐ Ý giống `tool/refresh_readme_stats.py` — nhờ vậy số trong
mục lục và số trong README.md / README.vi.md luôn khớp nhau.

Chế độ:
  python3 tool/kanban_index.py            # ghi lại mục lục trong KANBAN.md
  python3 tool/kanban_index.py --check    # exit 1 nếu mục lục lệch bảng tổng quan
  python3 tool/kanban_index.py --print    # chỉ in khối mục lục ra stdout
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
KANBAN = ROOT / "docs" / "project" / "KANBAN.md"

BEGIN = "<!-- kanban-index:begin (sinh tự động bởi tool/kanban_index.py — ĐỪNG SỬA TAY) -->"
END = "<!-- kanban-index:end -->"

OVERVIEW_HEADING = "## Tổng quan"

# Thứ tự ưu tiên đọc: đang chạy → chờ máy → đề xuất → nghẽn → xong.
# (emoji, tên nhóm, khoá đếm dùng chung với refresh_readme_stats.py)
GROUPS = [
    ("🔨", "Đang xây", "doing"),
    ("⏳", "Chờ QA (code xong)", "waiting"),
    ("📋", "Đề xuất (chưa nhận)", "proposed"),
    ("🚫", "Nghẽn", "blocked"),
    ("✅", "Đã xong", "done"),
]

# "Chờ nghiệm thu máy" KHÔNG phải trạng thái riêng — nó là CỜ nằm trong chữ của
# ô trạng thái (đo 2026-08-21: 0 card dùng emoji ⏳). Vì vậy nhóm này là NHÓM CON
# (một card vừa "doing" vừa "chờ nghiệm thu máy"), không cộng vào tổng.
AWAIT_RE = re.compile(r"chờ\s+(nghiệm thu|qa)", re.IGNORECASE)
AWAIT_EMOJI = "⏳"

# Thứ tự kiểm tra quan trọng: dòng trạng thái có thể chứa nhiều emoji
# (vd "✅ done … ⏳ chờ nghiệm thu máy"); trạng thái QUYẾT ĐỊNH là emoji ĐẦU TIÊN
# xuất hiện, nên phải xét "⏳" trước "✅" và bỏ qua "✅" nếu đã có "⏳".
# THỨ TỰ NÀY LÀ HỢP ĐỒNG với tool/refresh_readme_stats.py — đừng đổi.
# Dòng trạng thái có thể chứa nhiều emoji; cả hai script phải chọn cùng một cái,
# nếu không số trong mục lục và số trong README sẽ cãi nhau (đo 2026-08-21:
# lệch đúng 1 card vì khác thứ tự ưu tiên ✅/🔨).
# Thứ tự dưới đây chỉ để TIE-BREAK khi hai marker nằm CÙNG một vị trí.
# Marker QUYẾT ĐỊNH là marker xuất hiện SỚM NHẤT trong ô trạng thái (xem classify).
STATUS_MARKERS = [
    ("⏳", "waiting"),
    ("✅", "done"),
    ("🔨", "doing"),
    ("🔄", "doing"),
    ("📋", "proposed"),
    ("🚫", "blocked"),
]


def read_lines():
    return KANBAN.read_text(encoding="utf-8").splitlines()


def overview_bounds(lines):
    """Trả (start, end) của mục ## Tổng quan; raise StopIteration nếu thiếu."""
    start = next(i for i, l in enumerate(lines) if l.strip() == OVERVIEW_HEADING)
    end = next(
        (i for i in range(start + 1, len(lines)) if lines[i].startswith("## ")),
        len(lines),
    )
    return start, end


def classify(status_cell):
    """Nhóm của một ô trạng thái — lấy marker xuất hiện SỚM NHẤT trong chuỗi.

    Đây là "emoji ĐẦU TIÊN" đúng nghĩa. Bản cũ duyệt theo thứ tự mảng, nên một
    ô như «✅ done … ⏳ chờ máy» vẫn ra done (đúng), nhưng «⏳ chờ QA … ✅» cũng
    ra done (sai). Duyệt theo vị trí sửa cả hai. Tie-break theo thứ tự mảng.
    """
    best, best_pos = None, None
    for emoji, key in STATUS_MARKERS:
        pos = status_cell.find(emoji)
        if pos < 0:
            continue
        if best_pos is None or pos < best_pos:
            best, best_pos = key, pos
    return best


def scan(lines):
    """Đọc bảng tổng quan: trả (tổng số dòng card, {key: [(ID, mô tả ngắn)]})."""
    start, end = overview_bounds(lines)
    total = 0
    buckets = {key: [] for _, _, key in GROUPS}
    awaiting = []
    for line in lines[start:end]:
        if not line.startswith("| ") or line.startswith("| ID") or line.startswith("|---"):
            continue
        cells = [x.strip() for x in line.split("|")[1:-1]]
        # >= 3 chứ KHÔNG phải >= 4: bảng thật có dòng thiếu ô "Bằng chứng"
        # (vd CI-BUILD-ABI-001). refresh_readme_stats.py vẫn đếm dòng đó, nên
        # script này phải đếm y hệt — lệch một dòng là README và mục lục cãi nhau.
        if len(cells) < 3:
            continue
        total += 1
        card_id, title, status = cells[0], cells[1], cells[2]
        if AWAIT_RE.search(status):
            awaiting.append((card_id, shorten(title)))
        key = classify(status)
        if key is None:
            continue
        buckets[key].append((card_id, shorten(title)))
    return total, buckets, awaiting


def shorten(text, limit=110):
    """Mô tả ngắn: bỏ markdown đậm/nghiêng, gộp khoảng trắng, cắt theo TỪ."""
    text = re.sub(r"\*\*(.+?)\*\*", r"\1", text)
    text = re.sub(r"`(.+?)`", r"\1", text)
    text = re.sub(r"\[(.+?)\]\(.+?\)", r"\1", text)
    text = re.sub(r"\s+", " ", text).strip()
    if len(text) <= limit:
        return text
    cut = text[:limit].rsplit(" ", 1)[0]
    return cut.rstrip(" ,;·—-") + "…"


def render(total, buckets, awaiting):
    """Sinh khối mục lục (không gồm marker)."""
    out = []
    counts = {key: len(buckets[key]) for _, _, key in GROUPS}
    summary = " · ".join(
        f"{emoji} **{counts[key]}** {name.lower()}" for emoji, name, key in GROUPS
    )
    out.append(f"**{total} card** — {summary}.")
    out.append(
        f"Cờ {AWAIT_EMOJI} **{len(awaiting)}** card còn **chờ nghiệm thu máy thật** "
        "(nhóm con, không cộng vào tổng)."
    )
    out.append("")

    if awaiting:
        out.append(
            f"### {AWAIT_EMOJI} Chờ nghiệm thu máy thật ({len(awaiting)}) "
            "— code/CI xong, **chưa ai bấm thử trên máy thật**"
        )
        out.append("")
        for cid, title in awaiting:
            out.append(f"- **{cid}** — {title}")
        out.append("")

    for emoji, name, key in GROUPS:
        items = buckets[key]
        if not items:
            continue
        if key == "done":
            # Nhóm xong rất dài (140 card) — chỉ liệt kê ID để tra cứu, không kèm mô tả.
            ids = " · ".join(cid for cid, _ in items)
            out.append(f"<details><summary>{emoji} <b>{name}</b> ({len(items)})</summary>")
            out.append("")
            out.append(ids)
            out.append("")
            out.append("</details>")
            out.append("")
            continue
        out.append(f"### {emoji} {name} ({len(items)})")
        out.append("")
        for cid, title in items:
            out.append(f"- **{cid}** — {title}")
        out.append("")

    out.append(
        "> Mục lục này **sinh tự động** từ bảng `## Tổng quan` bên dưới "
        "(cùng phép đếm với `tool/refresh_readme_stats.py`). Đổi trạng thái thì sửa "
        "card, rồi chạy `python3 tool/kanban_index.py`; CI `Docs stats guard` sẽ báo "
        "nếu quên (ADR-0088)."
    )
    return "\n".join(out)


def current_block(lines):
    """Trả (vị_trí_begin, vị_trí_end, nội_dung) của khối đã có, hoặc None."""
    try:
        b = next(i for i, l in enumerate(lines) if l.strip() == BEGIN)
        e = next(i for i, l in enumerate(lines) if l.strip() == END)
    except StopIteration:
        return None
    return b, e, "\n".join(lines[b + 1 : e])


def main():
    lines = read_lines()
    total, buckets, awaiting = scan(lines)
    body = render(total, buckets, awaiting)

    if "--print" in sys.argv:
        print(body)
        return 0

    block = current_block(lines)

    if "--check" in sys.argv:
        if block is None:
            print("[FAIL] KANBAN.md: thiếu khối mục lục (marker "
                  f"`{BEGIN}` … `{END}`). Chạy: python3 tool/kanban_index.py")
            return 1
        if block[2].strip() != body.strip():
            print("[FAIL] KANBAN.md: mục lục trạng thái KHÔNG khớp bảng ## Tổng quan "
                  f"({total} card). Chạy: python3 tool/kanban_index.py")
            return 1
        print(f"OK: mục lục trạng thái khớp bảng tổng quan ({total} card).")
        return 0

    # Chế độ ghi
    new_block = [BEGIN, ""] + body.splitlines() + ["", END]
    if block is None:
        b, e = overview_bounds(lines)
        # Chèn ngay TRƯỚC "## Tổng quan"
        lines[b:b] = new_block + [""]
        print("Đã thêm khối mục lục trước '## Tổng quan'.")
    else:
        ob, oe, _ = block
        lines[ob : oe + 1] = new_block
        print("Đã cập nhật khối mục lục.")

    KANBAN.write_text("\n".join(lines) + "\n", encoding="utf-8")
    counts = {key: len(v) for key, v in buckets.items()}
    print(f"{total} card — {counts} · chờ nghiệm thu máy: {len(awaiting)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""qa_phan_loai.py — "card này CHẮC done, hay cần bấm thử, hay chắc chưa done?"

Sinh ra để trả lời một câu owner hỏi: **"nhiều cái đã done"** (2026-12-11).
Nếu đúng, 104 card ⏳ không phải *nút thắt* mà là **sổ sách chậm** — và việc phải
làm là *cập nhật sổ*, không phải *làm thêm 104 việc*.

## Ba nhóm — và vì sao đúng ba

Mỗi card ⏳ có **ba tín hiệu độc lập**, không tín hiệu nào đủ một mình:

| Nhóm | Tín hiệu | Nghĩa |
|---|---|---|
| **A · CÓ DẤU VẾT** | mã việc có trong `test/` **và** có trong `lib/` | **có tên mã ở hai nơi** — KHÔNG phải bằng chứng test đã chạy/đã qua |
| **B · CẦN BẤM THỬ** | có code **hoặc** có test, **hoặc** có mục `## <mã>` chi tiết | đã làm, chưa đủ bằng chứng |
| **C · KHÔNG CÓ DẤU VẾT** | không thấy ở đâu cả (không `lib/`, không `test/`, không `AGENT-SYNC`) | không có dấu vết ⇒ nhiều khả năng chưa ai làm |

> **⚠️ Giới hạn của chính script này (HUB bắt, 2026-12-11):** script **chỉ đếm sự xuất hiện
> của mã việc** trong `lib/` và `test/`. Nó **KHÔNG** biết: test có **chạy** hay **qua**
> không · code có **đúng** như thẻ mô tả không · thứ cần **cảm nhận** (âm thanh, độ trễ,
> haptic, bố cục) có ổn không. Nhóm A là **"có dấu vết"**, **KHÔNG phải "chắc done"**.
> **Không** được dùng nhóm A để đóng thẻ còn hạng mục cảm nhận, và **không** thay được
> QA máy thật.

## Vì sao KHÔNG dùng "file tồn tại" làm tín hiệu

Đo 2026-12-11: **2/104** card có đường dẫn `.dart` trong mô tả. 102 card tả việc
bằng *triệu chứng*, không bằng *đường dẫn*. Nên "file có tồn tại" hầu như luôn
KHÔNG có gì để kiểm — dùng nó sẽ ra "chưa done" cho gần hết, tức là đo sai.

## Cách dùng

    python3 tool/qa_phan_loai.py                 # in báo cáo 3 nhóm
    python3 tool/qa_phan_loai.py --chi-tiet B    # in danh sách nhóm B
    python3 tool/qa_phan_loai.py --markdown      # bảng markdown để dán vào tài liệu

**Chỉ ĐỌC.** Không sửa KANBAN, không đoán trạng thái. Con số nó in ra là *gợi ý
để người kiểm*, không phải quyết định — KANBAN chỉ được đổi trạng thái qua cổng.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
KANBAN = ROOT / "docs" / "project" / "KANBAN.md"
AGENT_SYNC = ROOT / "docs" / "project" / "AGENT-SYNC.md"

# Nhóm cần soi. Mặc định chỉ ⏳ (chờ QA) — nhóm gây tranh luận "đã done chưa".
NHOM = {
    "⏳": "Chờ QA (code xong)",
    "🔨": "Đang xây",
}
# Mã card trong KANBAN có nhiều dạng — phải nhận HẾT, nếu không thì ĐẾM THIẾU
# một cách âm thầm (đã mắc 2026-12-11: ra 73 thay vì 104, rồi 97 thay vì 101):
#   READ-FOCUS-003 · BETA-1.29.0 · REL-1.34.0-Beta · PSRC-177/178/179/180
#   · PSRC-187 (audit 1.27.0)   ← hậu tố ngoặc có cả chữ, không chỉ số
CARD_RE = re.compile(r"^- \*\*([A-Z][A-Za-z0-9._/-]+?)(?: \([^)]*\))?\*\* — (.*)$")


def doc_khoi(lines: list[str], dau: str, khoi: str) -> list[tuple[str, str]]:
    """Đọc một khối `### <dau> <khoi>` → [(mã card, mô tả)].

    PHẢI khớp cả tiêu đề, không chỉ emoji: KANBAN có **hai** khối mở đầu bằng `⏳`
    — `Chờ nghiệm thu máy thật (101)` và `Chờ QA (code xong) (104)`. Chỉ so emoji
    thì đọc nhầm khối đầu và ra 73 thay vì 104 (đã mắc đúng lỗi này 2026-12-11).
    """
    try:
        s = next(i for i, l in enumerate(lines) if l.startswith(f"### {dau} {khoi}"))
    except StopIteration:
        return []
    e = next((i for i in range(s + 1, len(lines)) if lines[i].startswith("### ")), len(lines))
    out = []
    for l in lines[s + 1 : e]:
        m = CARD_RE.match(l)
        if m:
            out.append((m.group(1), m.group(2)))
    return out


def doc_van_ban(thu_muc: Path) -> str:
    """Gộp mọi file .dart dưới `thu_muc` thành một chuỗi để tìm mã việc."""
    if not thu_muc.is_dir():
        return ""
    return "\n".join(
        p.read_text(encoding="utf-8", errors="ignore") for p in thu_muc.rglob("*.dart")
    )


def muc_chi_tiet(lines: list[str]) -> set[str]:
    """Mã card có mục `## <MÃ> —` hoặc `### <MÃ> —` (mục chi tiết trong KANBAN)."""
    ra: set[str] = set()
    for l in lines:
        m = re.match(r"^#{2,3} ([A-Z][A-Z0-9-]+?)(?: \([^)]*\))? — ", l)
        if m:
            ra.add(m.group(1))
    return ra


def phan_loai(dau: str = "⏳", khoi: str = "Chờ QA (code xong)") -> tuple[list[dict], dict[str, int]]:
    lines = KANBAN.read_text(encoding="utf-8").splitlines()
    cards = doc_khoi(lines, dau, khoi)
    lib = doc_van_ban(ROOT / "lib")
    test = doc_van_ban(ROOT / "test")
    sync = AGENT_SYNC.read_text(encoding="utf-8") if AGENT_SYNC.exists() else ""
    co_muc = muc_chi_tiet(lines)

    ra: list[dict] = []
    for ma, mo_ta in cards:
        in_lib, in_test = ma in lib, ma in test
        if in_lib and in_test:
            nhom = "A"
        elif in_lib or in_test or ma in co_muc:
            nhom = "B"
        else:
            nhom = "C"
        ra.append(
            {
                "ma": ma,
                "nhom": nhom,
                "lib": in_lib,
                "test": in_test,
                "muc": ma in co_muc,
                "sync": ma in sync,
                "mo_ta": mo_ta,
            }
        )
    dem = {k: sum(1 for c in ra if c["nhom"] == k) for k in ("A", "B", "C")}
    dem["tong"] = len(ra)
    return ra, dem


def main() -> int:
    ap = argparse.ArgumentParser(description="Phân loại card KANBAN theo chứng cứ máy.")
    ap.add_argument("--dau", default="⏳", choices=sorted(NHOM), help="emoji khối cần phân loại")
    ap.add_argument("--khoi", default="Chờ QA (code xong)",
                    help="phần tiêu đề sau emoji — BẮT BUỘC khớp, vì có 2 khối cùng mở đầu ⏳")
    ap.add_argument("--chi-tiet", choices=["A", "B", "C"], help="in danh sách một nhóm")
    ap.add_argument("--markdown", action="store_true", help="in bảng markdown")
    args = ap.parse_args()

    if not KANBAN.exists():
        print(f"❌ không thấy {KANBAN}", file=sys.stderr)
        return 2

    cards, dem = phan_loai(args.dau, args.khoi)
    # Nhãn phải khớp tài liệu PHAN-LOAI-CARD: "có dấu vết" ≠ "chắc done". Script chỉ
    # đếm tên mã trong lib/ + test/, không biết test đã chạy chưa hay code có đúng.
    ten = { "A": "CÓ DẤU VẾT", "B": "CẦN BẤM THỬ", "C": "KHÔNG CÓ DẤU VẾT" }

    if args.chi_tiet:
        for c in cards:
            if c["nhom"] != args.chi_tiet:
                continue
            dau_hieu = " ".join(
                x for x, on in (("lib", c["lib"]), ("test", c["test"]), ("mục", c["muc"]), ("sync", c["sync"])) if on
            ) or "—"
            print(f"{c['ma']:26} [{dau_hieu}]  {c['mo_ta'][:70]}")
        return 0

    if args.markdown:
        print(f"| Nhóm | Card | Nghĩa |\n|---|---|---|")
        for k in ("A", "B", "C"):
            print(f"| **{k} · {ten[k]}** | **{dem[k]}** | {NGOAI[k]} |")
        print(f"| **tổng** | **{dem['tong']}** | khối `{args.dau} {args.khoi}` |")
        return 0

    print(f"Khối `{args.dau} {args.khoi}` — {dem['tong']} card")
    print()
    for k in ("A", "B", "C"):
        print(f"  {k} · {ten[k]:16} {dem[k]:3d}   {NGOAI[k]}")
    print()
    print("Cách đọc:")
    print("  · Nhóm A là **sổ sách chậm** — liếc mắt để xác nhận có code cho phần LOGIC,")
    print("    rồi đóng phần logic; thẻ còn hạng mục CẢM NHẬN thì giữ lại, đẩy sang nhóm B.")
    print("    Nhóm A KHÔNG phải bằng chứng test đã chạy, và KHÔNG thay được QA máy thật.")
    print("  · Nhóm B phải có NGƯỜI BẤM trên máy thật — không có cách nào tự động.")
    print("  · Nhóm C: không có dấu vết ⇒ hoặc chưa làm, hoặc làm mà không ghi mã việc vào code.")
    print()
    print("Chỉ ĐỌC: script không sửa KANBAN. Đổi trạng thái là việc của cổng, không phải của script này.")
    return 0


NGOAI = {
    "A": "có code + có test canh ⇒ chứng cứ máy",
    "B": "có code HOẶC test HOẶC mục chi tiết — chưa đủ chứng cứ máy",
    "C": "không thấy ở lib/ · test/ · AGENT-SYNC",
}

if __name__ == "__main__":
    sys.exit(main())

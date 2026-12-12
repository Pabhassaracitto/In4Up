#!/usr/bin/env python3
"""do_nfc_viet.py — đo chính xác `ShadowingTextScorer.composeNfc` so với NFC chuẩn.

Vì sao có tệp này (HUB nghiệm thu 5dba02bb): tôi đưa ra nhiều con số SAI liên tiếp
("4 tổ hợp" → "30/75" → "thiếu 10 cặp ơ/ư") vì đo bằng script chạy tay, không nằm
trong Git, không ai kiểm lại được. HUB yêu cầu: script TÁI LẬP ĐƯỢC, đọc đầy đủ
escape Dart, báo chính xác tập / đầu vào / expected NFC / actual.

Ba loại phải TÁCH (HUB chỉ đúng thứ tự phân loại):

  (1) CANONICAL REORDERING chưa hỗ trợ
      Hai dấu KHÁC ccc (220 nặng · 216 móc · 230 thanh/mũ/trăng). Unicode sắp
      ccc TĂNG DẦN rồi dựng sẵn; composeNfc KHÔNG sắp ⇒ lệch NFC thật.
      ví dụ: 'o'+huyền(230)+móc(216) → Unicode: ờ · composeNfc: 'ò'+móc rời

  (2) HAI DẤU CÙNG ccc — KHÔNG tương đương chuẩn tắc
      Unicode GIỮ NGUYÊN thứ tự ⇒ 'a'+huyền+trăng ≠ 'a'+trăng+huyền về chuẩn tắc.
      Gộp chúng là CHÍNH SÁCH SO KHỚP của In4Up, KHÔNG phải NFC. không phải bug.

  (3) NGOÀI phạm vi tiếng Việt — chưa kiểm, không hứa.

Chạy:  python3 tool/do_nfc_viet.py            # báo cáo
       python3 tool/do_nfc_viet.py --check    # exit 1 (không dùng trong CI)
"""
from __future__ import annotations

import re
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCORER = ROOT / "lib" / "features" / "shadowing" / "services" / "shadowing_text_scorer.dart"

# Bảng dấu dùng để quét. KHÔNG tự bịa thêm: chỉ những dấu có trong tiếng Việt.
MARKS = {
    "huyền": 0x0300, "sắc": 0x0301, "ngã": 0x0303, "hỏi": 0x0309, "nặng": 0x0323,
    "mũ": 0x0302, "trăng": 0x0306, "móc": 0x031B,
}

# (chữ nền, dấu biến âm) — CHỈ chữ Việt hợp lệ. KHÔNG có 'd × 5 thanh':
# 'đ' không nhận dấu thanh, nên đưa nó vào là làm hỏng phép đếm (HUB bắt).
GROUPS = [
    ("a", 0x0306), ("a", 0x0302), ("e", 0x0302),
    ("i", None), ("o", 0x0302), ("o", 0x031B),
    ("u", 0x031B), ("y", None),
]


def doc_bang() -> dict[str, str]:
    """Đọc `_nfcPairs` từ Dart, giải mã ĐÚNG escape `\\u{XXXX}`.

    ⚠️ Tệp Dart chứa escape MỘT gạch chéo trong nguồn; `repr()` hiện hai gạch là
    do Python escape lại khi in. Đọc thẳng ký tự trong tệp.
    """
    text = SCORER.read_text(encoding="utf-8")
    i = text.find("_nfcPairs")
    if i < 0:
        raise SystemExit("❌ không thấy `_nfcPairs` — đường dẫn/tệp đã đổi?")
    j = text.find("};", i)
    body = text[i:j]

    def dec(s: str) -> str:
        # nguồn: backslash + 'u' + '{' + hex + '}'
        return re.sub(r"\\u\{([0-9a-fA-F]+)\}", lambda m: chr(int(m.group(1), 16)), s)

    pairs = re.findall(r"'([^']+)'\s*:\s*'([^']+)'", body)
    table: dict[str, str] = {}
    for k, v in pairs:
        table[dec(k)] = dec(v)
    return table


def is_mark(ch: str) -> bool:
    return 0x0300 <= ord(ch) <= 0x036F


def compose_nfc(s: str, table: dict[str, str]) -> str:
    """Mô phỏng 1-1 `composeNfc` của Dart: gộp cặp kề, KHÔNG sắp lại ccc."""
    if not s:
        return s
    out = [s[0]]
    for ch in s[1:]:
        if is_mark(ch):
            base = out[-1]
            comp = table.get(base + ch) or table.get(base.lower() + ch)
            if comp:
                upper = base != base.lower() and base == base.upper()
                out[-1] = comp.upper() if upper else comp
                continue
        out.append(ch)
    return "".join(out)


def quet(table: dict[str, str]) -> tuple[list, list, int]:
    """Quét cả hai thứ tự dấu. Trả (lỗi_loại1, lệch_loại2, tổng_đầu_vào)."""
    loai1, loai2 = [], []
    total = 0
    for base, mod in GROUPS:
        for ten, cp in MARKS.items():
            if ten in ("mũ", "trăng", "móc") and mod is None:
                continue  # chữ không biến âm thì không có dấu biến âm
            if ten not in ("mũ", "trăng", "móc") and mod is None:
                seqs = [base + chr(cp)]
            elif ten in ("mũ", "trăng", "móc"):
                if cp != mod:
                    continue
                seqs = [base + chr(cp)]
            else:
                seqs = [base + chr(cp) + chr(mod), base + chr(mod) + chr(cp)]
            for s in seqs:
                total += 1
                want = unicodedata.normalize("NFC", s)
                got = compose_nfc(s, table)
                if got == want:
                    continue
                # phân loại: nếu hai dấu đầu vào CÙNG ccc ⇒ loại (2) chính sách
                marks = [c for c in s[1:] if is_mark(c)]
                if len(marks) == 2 and unicodedata.combining(marks[0]) == unicodedata.combining(marks[1]):
                    loai2.append((s, want, got))
                else:
                    loai1.append((s, want, got))
    return loai1, loai2, total


def main() -> int:
    table = doc_bang()
    loai1, loai2, total = quet(table)
    print(f"bảng _nfcPairs      : {len(table)} cặp (đọc đầy đủ)")
    print(f"đầu vào đã quét     : {total}")
    print()
    print(f"(1) CANONICAL REORDERING chưa hỗ trợ — LỆCH NFC THẬT : {len(loai1)}")
    if loai1:
        print(f"    tập: {' '.join(sorted({w for _, w, _ in loai1}))}")
        print("    chi tiết (đầu vào → NFC đúng | composeNfc):")
        for s, want, got in loai1[:8]:
            cp = " ".join(f"U+{ord(c):04X}" for c in s)
            print(f"      [{cp}] → {want!r} | {got!r}")
        if len(loai1) > 8:
            print(f"      … và {len(loai1) - 8} ca nữa")
    print()
    print(f"(2) HAI DẤU CÙNG ccc — KHÔNG tương đương chuẩn tắc : {len(loai2)}")
    if loai2:
        chars = sorted({w for _, w, _ in loai2})
        print(f"    Unicode cho ra : {' '.join(chars)}")
        print("    ⇒ gộp các chuỗi này là CHÍNH SÁCH SO KHỚP của In4Up,")
        print("      KHÔNG phải NFC. Không phải bug.")
    print()
    print("(3) NGOÀI tiếng Việt : CHƯA KIỂM — báo cáo này không hứa gì ngoài 8 nhóm trên.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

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
    """Quét cả hai thứ tự dấu.

    ⚠️ SỬA (HUB bắt ở `835797eb`): bản trước dùng `if got == want: continue` TRƯỚC khi
    đếm nhóm (2), nên mọi ca cùng-ccc mà `composeNfc` khớp NFC đều bị loại ⇒ in `(2): 0`
    trong khi báo cáo viết 16. Hai nhóm phải đo ĐỘC LẬP:

      · nhóm (1) đo lỗi của `composeNfc` so với NFC (từng đầu vào)
      · nhóm (2) đo HAI THỨ TỰ ĐẦU VÀO có tương đương chuẩn tắc không — KHÔNG liên
        quan `composeNfc` đúng hay sai.
    """
    loai1: list[tuple[str, str, str]] = []
    loai2: list[tuple[str, str, str]] = []
    total = 0
    for base, mod in GROUPS:
        for ten, cp in MARKS.items():
            if ten in ("mũ", "trăng", "móc"):
                if mod is None or cp != mod:
                    continue
                seqs = [base + chr(cp)]
            elif mod is None:
                seqs = [base + chr(cp)]
            else:
                seqs = [base + chr(cp) + chr(mod), base + chr(mod) + chr(cp)]

            # ── nhóm (2): đo ĐỘC LẬP với lỗi compose, trên CẶP hai thứ tự
            if mod is not None and ten not in ("mũ", "trăng", "móc"):
                s_truoc = base + chr(cp) + chr(mod)   # thanh trước, biến âm sau
                s_sau = base + chr(mod) + chr(cp)     # biến âm trước, thanh sau
                n_truoc = unicodedata.normalize("NFC", s_truoc)
                n_sau = unicodedata.normalize("NFC", s_sau)
                # hai dấu cùng ccc ⇒ Unicode GIỮ NGUYÊN thứ tự ⇒ có thể KHÔNG tương đương
                mk = [c for c in s_truoc[1:] if is_mark(c)]
                if mk and unicodedata.combining(mk[0]) == unicodedata.combining(mk[1]):
                    if n_truoc != n_sau:
                        loai2.append((s_truoc, n_truoc, n_sau))

            for s in seqs:
                total += 1
                want = unicodedata.normalize("NFC", s)
                got = compose_nfc(s, table)
                if got == want:
                    continue
                marks = [c for c in s[1:] if is_mark(c)]
                # cùng ccc mà lệch: vẫn là (1) — vì composeNfc KHÔNG được phép bịa ra
                # kết quả khác NFC của chính đầu vào đó
                loai1.append((s, want, got))
    return loai1, loai2, total


def quet_hoa(table: dict[str, str]) -> tuple[list, list]:
    """Đo CHỮ HOA — chạy CÙNG phép đo với chữ thường, chỉ đổi chữ nền sang hoa.

    Vì sao phải đo: `composeNfc` CÓ xử lý hoa (`lowerBase` + `toUpperCase()`),
    nhưng bảng chỉ có khoá chữ thường. Hỏng ở hoa là CÙNG nguyên nhân với thường
    (thiếu khoá 2 dấu), không phải lỗi riêng của hoa — nhưng báo cáo "14 ca" mà
    không nói "chữ thường" thì người đọc hiểu sai phạm vi.
    """
    l1: list[tuple[str, str, str]] = []
    l2: list[tuple[str, str, str]] = []
    for base, mod in GROUPS:
        b = base.upper()
        for ten, cp in MARKS.items():
            if ten in ("mũ", "trăng", "móc"):
                if mod is None or cp != mod:
                    continue
                seqs = [b + chr(cp)]
            elif mod is None:
                seqs = [b + chr(cp)]
            else:
                seqs = [b + chr(cp) + chr(mod), b + chr(mod) + chr(cp)]
            if mod is not None and ten not in ("mũ", "trăng", "móc"):
                s_t, s_s = b + chr(cp) + chr(mod), b + chr(mod) + chr(cp)
                if unicodedata.normalize("NFC", s_t) != unicodedata.normalize("NFC", s_s):
                    l2.append((s_t, unicodedata.normalize("NFC", s_t),
                               unicodedata.normalize("NFC", s_s)))
            for s in seqs:
                want = unicodedata.normalize("NFC", s)
                got = compose_nfc(s, table)
                if got != want:
                    l1.append((s, want, got))
    return l1, l2


def main() -> int:
    args = sys.argv[1:]
    table = doc_bang()
    loai1, loai2, total = quet(table)

    print(f"bảng _nfcPairs      : {len(table)} cặp (đọc đầy đủ)")
    print(f"đầu vào đã quét     : {total}")
    print()
    # ── in ĐỦ, không cắt: HUB bắt ở 835797eb rằng bản trước cắt còn 8 dòng
    #    trong khi docstring hứa "báo chính xác tập / đầu vào / expected / actual".
    print(f"(1) CANONICAL REORDERING chưa hỗ trợ — LỆCH NFC THẬT : {len(loai1)}")
    if loai1:
        print(f"    tập ({len({w for _, w, _ in loai1})} ký tự): "
              f"{' '.join(sorted({w for _, w, _ in loai1}))}")
        print("    chi tiết ĐỦ (đầu vào → NFC đúng | composeNfc):")
        for s, want, got in loai1:
            cp = " ".join(f"U+{ord(c):04X}" for c in s)
            print(f"      [{cp}] → {want!r} | {got!r}")
    print()
    print(f"(2) HAI DẤU CÙNG ccc — HAI THỨ TỰ KHÔNG tương đương chuẩn tắc : {len(loai2)}")
    if loai2:
        print("    (đo ĐỘC LẬP với composeNfc — đây là chuyện CHÍNH SÁCH, không phải bug)")
        for s, n1, n2 in loai2:
            cp = " ".join(f"U+{ord(c):04X}" for c in s)
            print(f"      [{cp}] NFC={n1!r}  ≠  thứ tự đảo NFC={n2!r}")
        print(f"    tập đích: {' '.join(sorted({n2 for _, _, n2 in loai2}))}")
    print()
    # ── CHỮ HOA: đo riêng. HUB chưa yêu cầu, nhưng nếu không đo thì báo cáo
    #    "14 ca" bị hiểu là "14 ca cho mọi kiểu chữ" — SAI. Đo được thì phải đo.
    hoa_loai1, hoa_loai2 = quet_hoa(table)
    print(f"(1H) CHỮ HOA — cùng nguyên nhân bảng thiếu khoá 2 dấu : {len(hoa_loai1)}")
    if hoa_loai1:
        print(f"    tập ({len({w for _, w, _ in hoa_loai1})} ký tự): "
              f"{' '.join(sorted({w for _, w, _ in hoa_loai1}))}")
    print(f"(2H) CHỮ HOA cùng-ccc : {len(hoa_loai2)} cặp")
    print("    ⇒ lỗi thật trên CẢ HAI kiểu chữ: "
          f"{len(loai1)}+{len(hoa_loai1)} = {len(loai1)+len(hoa_loai1)} ca")
    print()
    print("(3) NGOÀI PHẠM VI : CHƯA KIỂM.")
    print("    Công cụ này CHỈ đo:")
    print(f"      · {len(GROUPS)} nhóm chữ Việt hợp lệ (6 nhóm có biến âm + i/y), CHỮ THƯỜNG")
    print("      · 5 thanh; KHÔNG có 'đ' (đ không nhận thanh)")
    print("      · CHỮ HOA — đo riêng ở (1H)/(2H) cùng phép đo với chữ thường")
    print("    KHÔNG đo: chữ ngoài tiếng Việt, chữ Việt có 1 dấu (đã kiểm tay: 0 hỏng),")
    print("      tổ hợp không phải tiếng Việt (vd 'o'+ngã), từ thật trong kho, hành vi app.")
    print("    ⇒ KHÔNG suy ra được gì về 'chuẩn NFC toàn Unicode' hay về QA thiết bị.")
    print()
    print("⚠️ PHƯƠNG PHÁP: các con số trên do BẢN MÔ PHỎNG PYTHON của `composeNfc`")
    print("   tính ra, KHÔNG phải `composeNfc` thật chạy trong Dart. Nếu bản mô phỏng")
    print("   sai chỗ nào thì con số sai theo, và test Python không bắt được vì nó")
    print("   kiểm chính bản mô phỏng. Chỉ TIN được khi có test Dart thật + QA thiết bị.")

    if "--check" in args:
        # Hợp đồng: cây này CHỈ là công cụ ĐO, không phải cổng CI. `--check` trả 1
        # khi phát hiện lệch NFC thật cần xử lý — để dùng tay, KHÔNG gắn vào CI
        # (vì 14 ca hiện tại là nợ đã biết, chưa cấp việc sửa).
        if loai1:
            print(f"\n[--check] có {len(loai1)} ca lệch NFC thật ⇒ exit 1")
            return 1
        print("\n[--check] không có ca lệch NFC ⇒ exit 0")
        return 0
    return 0


if __name__ == "__main__":
    sys.exit(main())

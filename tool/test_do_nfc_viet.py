#!/usr/bin/env python3
"""test_do_nfc_viet.py — khoá các CON SỐ của công cụ đo NFC.

Vì sao có tệp này (HUB nghiệm thu `835797eb`): công cụ in `(2): 0` trong khi báo cáo
viết 16, vì `quet()` loại ca khớp trước khi đếm nhóm (2). Không có test thì không ai
biết con số nào mới đúng. Test này khoá ĐÚNG ba số đã kiểm:

    (1) 14 ca canonical-reordering lệch NFC thật
    (2) 16 cặp hai-dấu-cùng-ccc KHÔNG tương đương chuẩn tắc
    tổng 76 đầu vào

Và khoá hợp đồng `--check`: exit 1 khi có ca (1).

Chạy: python3 tool/test_do_nfc_viet.py
"""
from __future__ import annotations

import subprocess
import sys
import unicodedata
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import do_nfc_viet as d  # noqa: E402

loi = 0


def kiem(dieu: str, thuc: object, mong: object) -> None:
    global loi
    ok = thuc == mong
    print(f"  {'✅' if ok else '❌'} {dieu}: {thuc!r}" + ("" if ok else f" (mong {mong!r})"))
    if not ok:
        loi += 1


def main() -> int:
    global loi
    table = d.doc_bang()
    loai1, loai2, total = d.quet(table)

    print("1. bảng đọc đầy đủ")
    kiem("số cặp _nfcPairs", len(table), 251)

    print("2. phép quét")
    kiem("tổng đầu vào", total, 76)
    kiem("(1) ca lệch NFC thật", len(loai1), 14)
    kiem("(2) cặp cùng-ccc không tương đương", len(loai2), 16)

    print("2b. CHỮ HOA — phạm vi thật là 28, không phải 14")
    h1, h2 = d.quet_hoa(table)
    kiem("(1H) ca lệch NFC chữ HOA", len(h1), 14)
    kiem("(2H) cặp cùng-ccc chữ HOA", len(h2), 16)
    kiem("tổng lỗi thật cả hai kiểu chữ", len(loai1) + len(h1), 28)
    kiem("tập HOA = tập thường viết hoa",
         {w for _, w, _ in h1}, {w.upper() for _, w, _ in loai1})

    print("3. tập ký tự của (1)")
    kiem("14 ký tự đích", "".join(sorted({w for _, w, _ in loai1})),
         "".join(sorted("ậ ặ ệ ộ ớ ờ ở ỡ ợ ứ ừ ử ữ ự".split())))

    print("4. (2) là hai thứ tự KHÁC NHAU về NFC (đo độc lập với composeNfc)")
    for s, n1, n2 in loai2:
        if n1 == n2:
            print(f"  ❌ cặp {s!r} có NFC bằng nhau — không thuộc nhóm (2)")
            loi += 1
    print(f"  ✅ mọi cặp (2) đều có NFC thứ tự thuận ≠ NFC thứ tự đảo ({len(loai2)} cặp)")

    print("5. (1) là lỗi THẬT của composeNfc, không phải chính sách")
    # phản ví dụ HUB nêu: khác ccc ⇒ canonical reordering ⇒ composeNfc phải khớp NFC
    s = "e\u0302\u0323"          # e + mũ(230) + nặng(220)
    kiem("composeNfc('e'+mũ+nặng) KHÁC NFC (đây là lỗi)", d.compose_nfc(s, table) != unicodedata.normalize("NFC", s), True)
    kiem("NFD('ệ') sắp ccc tăng dần (nặng trước mũ)",
         [f"U+{ord(c):04X}" for c in unicodedata.normalize("NFD", "ệ")],
         ["U+0065", "U+0323", "U+0302"])

    print("6. CLI: mỗi con số phải nằm ở ĐÚNG dòng của nó")
    # HUB nghiệm thu eda29ba0: test cũ dùng `"{nhan}" in out and ": {val}" in out`
    # trên TOÀN output ⇒ nếu một dòng đổi số mà giá trị đó còn xuất hiện ở dòng khác,
    # test vẫn xanh. Nay: regex NEO TỪNG DÒNG, và có TEST ÂM chứng minh nó thật sự bắt.
    import re
    r = subprocess.run([sys.executable, str(HERE / "do_nfc_viet.py")],
                       capture_output=True, text=True)
    out, lines = r.stdout, r.stdout.splitlines()
    kiem("CLI exit 0 khi không --check", r.returncode, 0)

    # mỗi mẫu = (nhãn, regex NEO cả dòng)
    MAU = [
        ("bảng _nfcPairs", re.compile(r"^bảng _nfcPairs\s*: 251 cặp")),
        ("đầu vào đã quét", re.compile(r"^đầu vào đã quét\s*: 76$")),
        ("(1) lệch NFC thật", re.compile(r"^\(1\) .*: 14$")),
        ("(2) cùng ccc", re.compile(r"^\(2\) .*: 16$")),
        ("(1H) chữ HOA", re.compile(r"^\(1H\) .*: 14$")),
        ("(2H) chữ HOA", re.compile(r"^\(2H\) .*: 16 cặp$")),
    ]
    kiem("mỗi nhãn khớp ĐÚNG MỘT dòng", [sum(1 for ln in lines if rx.match(ln)) for _, rx in MAU], [1] * len(MAU))
    for nhan, rx in MAU:
        hit = [ln for ln in lines if rx.match(ln)]
        kiem(f"dòng '{nhan}' đúng số", len(hit) == 1, True)

    kiem("CLI KHÔNG in '30/75'", "30/75" in out, False)
    kiem("CLI KHÔNG in 'LOẠI A'", "LOẠI A" in out, False)
    kiem("CLI KHÔNG dùng công thức sai 8×5×2", "8×5×2" in out, False)
    kiem("CLI nói rõ là MÔ PHỎNG, không phải test Dart", "MÔ PHỎNG PYTHON" in out, True)

    # ── TEST ÂM: chứng minh regex THẬT SỰ bắt được lỗi, không phải xanh cho có.
    gia = out.replace(": 14", ": 13", 1)
    fail1 = not any(rx.match(ln) for ln in gia.splitlines()
                    for _, rx in MAU if rx.pattern.startswith("^\\(1\\)"))
    kiem("TEST ÂM: đổi 14→13 thì (1) KHÔNG còn khớp", fail1, True)
    gia2 = out.replace(": 76", ": 75", 1)
    fail2 = not any(rx.match(ln) for ln in gia2.splitlines()
                    for _, rx in MAU if "đầu vào" in rx.pattern)
    kiem("TEST ÂM: đổi 76→75 thì 'đầu vào' KHÔNG còn khớp", fail2, True)

    # ── Công thức đếm: phải đúng 76, KHÔNG phải 8×5×2=80
    kiem("công thức đếm thật = 76", 6 * (5 * 2 + 1) + 2 * 5, 76)
    kiem("'8×5×2' cho 80 ≠ 76 (nên cấm dùng)", 8 * 5 * 2 == 76, False)

    print("7. TÀI LIỆU: không còn chỉ dẫn sống với số cũ")
    # Không cấm nhắc số cũ trong câu ĐÍNH CHÍNH — chỉ cấm trình bày như số ĐÚNG.
    # Nhãn LỊCH SỬ (nói về số cũ) và PHỦ ĐỊNH (cấm dùng số sai) đều được phép.
    nhan_lich_su = ("Bản cũ", "ĐỪNG LÀM", "bị bỏ", "khai sai", "đính chính",
                    "ĐÍNH CHÍNH", "Sai cả", "SAI", "cũ", "đã bị rút", "không dùng",
                    "không", "KHÔNG", "≠", "thay cho")
    docs = HERE.parent / "docs"
    xau: list[str] = []
    for md in docs.rglob("*.md"):
        for i, dong in enumerate(md.read_text(encoding="utf-8").splitlines(), 1):
            # thêm công thức SAI: 8×5×2 = 80 (HUB bắt ở eda29ba0) và 9×5×2 = 90
            if any(m in dong for m in ("30 cặp", "75 ca", "LOẠI A", "75 đầu vào",
                                       "8×5×2", "8 nhóm × 5 thanh", "9×5×2")):
                if not any(k in dong for k in nhan_lich_su):
                    xau.append(f"{md.relative_to(HERE.parent)}:{i}")
    kiem("không chỉ dẫn sống dùng số cũ/công thức sai", xau, [])

    print("8. hợp đồng --check")
    r = subprocess.run([sys.executable, str(HERE / "do_nfc_viet.py"), "--check"],
                       capture_output=True, text=True)
    kiem("--check exit 1 khi còn 14 ca lệch", r.returncode, 1)

    print()
    if loi:
        print(f"❌ {loi} ca hỏng")
        return 1
    print("✅ tất cả đạt — khoá 251 / 76 / (1) thường 14 · HOA 14 = 28 / (2) 16 cặp")
    return 0


if __name__ == "__main__":
    sys.exit(main())

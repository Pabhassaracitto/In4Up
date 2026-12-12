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

    print("6. CLI: OUTPUT thật phải khớp số, không chỉ hàm")
    # HUB nghiệm thu a9fe770b: "tránh chỉ test hàm đo" — phải assert cả CLI output.
    # Đây là lá chắn chống "báo cáo sai im lặng": script chạy exit 0 nhưng in số khác
    # với số mình viết trong báo cáo (chính lỗi HUB bắt hai lần).
    r = subprocess.run([sys.executable, str(HERE / "do_nfc_viet.py")],
                       capture_output=True, text=True)
    out = r.stdout
    kiem("CLI exit 0 khi không --check", r.returncode, 0)
    for nhan, val in [("bảng _nfcPairs", "251 cặp"), ("đầu vào đã quét", "76"),
                      ("LỆCH NFC THẬT", "14"), ("KHÔNG tương đương chuẩn tắc", "16")]:
        kiem(f"CLI in '{nhan}' = {val}", f"{nhan}" in out and f": {val}" in out, True)
    kiem("CLI KHÔNG in số sai '30/75'", "30/75" in out, False)
    kiem("CLI KHÔNG in số sai 'LOẠI A'", "LOẠI A" in out, False)

    print("7. TÀI LIỆU: không còn chỉ dẫn sống với số cũ")
    # Không cấm nhắc số cũ trong câu ĐÍNH CHÍNH — chỉ cấm trình bày như số ĐÚNG.
    nhan_lich_su = ("Bản cũ", "ĐỪNG LÀM", "bị bỏ", "khai sai", "đính chính",
                    "ĐÍNH CHÍNH", "Sai cả", "SAI", "cũ", "đã bị rút", "không dùng")
    docs = HERE.parent / "docs"
    xau: list[str] = []
    for md in docs.rglob("*.md"):
        for i, dong in enumerate(md.read_text(encoding="utf-8").splitlines(), 1):
            if any(m in dong for m in ("30 cặp", "75 ca", "LOẠI A", "75 đầu vào")):
                if not any(k in dong for k in nhan_lich_su):
                    xau.append(f"{md.relative_to(HERE.parent)}:{i}")
    kiem("không chỉ dẫn sống dùng số cũ", xau, [])

    print("8. hợp đồng --check")
    r = subprocess.run([sys.executable, str(HERE / "do_nfc_viet.py"), "--check"],
                       capture_output=True, text=True)
    kiem("--check exit 1 khi còn 14 ca lệch", r.returncode, 1)

    print()
    if loi:
        print(f"❌ {loi} ca hỏng")
        return 1
    print("✅ tất cả đạt — ba con số 251 / 76 / 14 / 16 đã được khoá")
    return 0


if __name__ == "__main__":
    sys.exit(main())

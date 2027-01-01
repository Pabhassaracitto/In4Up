#!/usr/bin/env python3
"""Sinh fixture corpus S4 (PLAN-065): PDF mã hoá RC4 R=4, 1 trang.

File đích: test/great_library/fixtures/corpus_encrypted.pdf
Mật khẩu: user='in4up', owner='in4up-owner'. Nội dung trang chứa marker
'IN4UPMARKER encrypted' ở (70, 700) trên khổ 612x792 — corpus test
(test/great_library/doc_engine_corpus_test.dart) mở bằng mật khẩu user.

Cần pikepdf:  pip install pikepdf

Chạy:  python3 tool/corpus/generate_encrypted_fixture.py
Lưu ý: pikepdf ghi thời gian sinh file vào trailer nên đầu ra không
byte-reproducible; fixture đã commit trong repo là chuẩn khi test.
"""
import io
import pathlib

import pikepdf

CONTENT = "BT /F1 22 Tf 70 700 Td (IN4UPMARKER encrypted) Tj ET"
OBJECTS = [
    "<< /Type /Catalog /Pages 2 0 R >>",
    "<< /Type /Pages /Kids [4 0 R] /Count 1 >>",
    "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
    "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] "
    "/Resources << /Font << /F1 3 0 R >> >> /Contents 5 0 R >>",
    f"<< /Length {len(CONTENT)} >>\nstream\n{CONTENT}\nendstream",
]


def build_plain() -> bytes:
    pdf = "%PDF-1.4\n"
    offsets = []
    for i, obj in enumerate(OBJECTS):
        offsets.append(len(pdf.encode("latin1")))
        pdf += f"{i + 1} 0 obj\n{obj}\nendobj\n"
    xref = len(pdf.encode("latin1"))
    pdf += f"xref\n0 {len(OBJECTS) + 1}\n0000000000 65535 f \n"
    for off in offsets:
        pdf += f"{off:010d} 00000 n \n"
    pdf += (
        f"trailer\n<< /Size {len(OBJECTS) + 1} /Root 1 0 R >>\n"
        f"startxref\n{xref}\n%%EOF\n"
    )
    return pdf.encode("latin1")


def main() -> None:
    src = pikepdf.open(io.BytesIO(build_plain()))
    encryption = pikepdf.Encryption(
        owner="in4up-owner", user="in4up", R=4, aes=False, metadata=False
    )
    dest = (
        pathlib.Path(__file__).resolve().parents[2]
        / "test/great_library/fixtures/corpus_encrypted.pdf"
    )
    dest.parent.mkdir(parents=True, exist_ok=True)
    src.save(dest, encryption=encryption)
    check = pikepdf.open(dest, password="in4up")
    print(
        f"đã ghi {dest} (V={check.encryption.V} R={check.encryption.R}, "
        f"{len(check.pages)} trang)"
    )


if __name__ == "__main__":
    main()

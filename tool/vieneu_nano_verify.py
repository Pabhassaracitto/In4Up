#!/usr/bin/env python3
"""Kiểm tra cục bộ bộ tệp VieNeu Nano (release hieuka001/sachnoi-offline vieneu-nano-v1).

Script chỉ đọc thư mục do bạn chỉ định. Không mạng, không ghi tệp.
Dùng:  python3 tool/vieneu_nano_verify.py <thư_mục_chứa_7_tệp>

Digest và kích thước lấy từ GitHub API của release (chưa đối chiếu với
byte tải từ nguồn chính thức; đó là việc của người chạy script).
Thoát mã 0 chỉ khi đủ 7 tệp, kích thước và SHA-256 khớp.
"""
import hashlib
import os
import sys

RELEASE_TAG = "hieuka001/sachnoi-offline@vieneu-nano-v1"

# (tên tệp, kích thước byte, sha256)
MANIFEST = [
    ("codec_decoder.onnx", 99319941,
     "b0ab15e7828a39d53679e25b1ba4ba415a61311307202a6323130b9e1cc3029d"),
    ("config.json", 2927,
     "3762f1716fd8d7a1451ddf2e051c03b0a341e8adda4f1dbd0db0ae9777514e56"),
    ("constants.json", 135153,
     "6f4b9a4964bd6c939a3355a4d871c2a9128f12940881c15f5373f3bd787a0683"),
    ("duration_predictor.onnx", 727809,
     "20fd7fa60006d0a48ee82e0451b3f920d2052588c083c756cce669f3947c0a68"),
    ("text_encoder.onnx", 26519943,
     "204f02cccae1f16ccb2d3840f05721a37fe250b82cbd456337a0ccb49615e4bf"),
    ("vector_estimator.onnx", 155132418,
     "c6c1d4398ca35d3ad1bd3f0459413d1b975d09e7f2f3a2b4493a7b92bbf6ce93"),
    ("voices_v3_nano.json", 2316799,
     "2ca4cbf475409e61fda662fbd3fb3a3ac3e980bbc3925fedb4d1199c4ccac3e7"),
]


def sha256_of(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def check_dir(directory, manifest=MANIFEST):
    """Trả về danh sách (tên, trạng thái, chi tiết). Trạng thái: OK / THIẾU / SAI_KÍCH_THƯỚC / SAI_SHA."""
    rows = []
    for name, size, digest in manifest:
        path = os.path.join(directory, name)
        if not os.path.isfile(path):
            rows.append((name, "THIẾU", ""))
            continue
        actual_size = os.path.getsize(path)
        if actual_size != size:
            rows.append((name, "SAI_KÍCH_THƯỚC", f"{actual_size} != {size}"))
            continue
        actual = sha256_of(path)
        if actual != digest:
            rows.append((name, "SAI_SHA", actual))
            continue
        rows.append((name, "OK", actual))
    return rows


def main(argv):
    if len(argv) != 2:
        print(__doc__.strip())
        return 2
    directory = argv[1]
    if not os.path.isdir(directory):
        print(f"Không tìm thấy thư mục: {directory}")
        return 2
    rows = check_dir(directory)
    print(f"Nguồn so khớp: {RELEASE_TAG}")
    print(f"{'Tệp':<26}{'Trạng thái':<18}SHA-256 / chi tiết")
    for name, status, detail in rows:
        print(f"{name:<26}{status:<18}{detail}")
    ok = all(status == "OK" for _, status, _ in rows)
    total = sum(size for _, size, _ in MANIFEST)
    print(f"Kết luận: {'ĐẠT' if ok else 'KHÔNG ĐẠT'} ({sum(1 for r in rows if r[1] == 'OK')}/{len(MANIFEST)} tệp; tổng {total} byte theo manifest)")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))

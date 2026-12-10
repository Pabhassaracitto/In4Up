#!/usr/bin/env python3
"""XLAT-SCR-WIN-001 — spike W0: đo Tesseract trên chữ kiểu màn hình (EN / VI / Pāḷi).

Vì sao có file này: bản thảo ADR phải chọn backend OCR cho Linux (không có OCR hệ
thống) và cần biết Tesseract có giữ được dấu tiếng Việt + ký tự Pāḷi Roman không.
Thay vì đoán, script dựng một "ảnh màn hình" tổng hợp mà ĐÁP ÁN ĐÃ BIẾT, chạy
Tesseract rồi đo:

  * CER  — tỉ lệ ký tự sai (Levenshtein / độ dài đáp án, sau khi chuẩn hoá NFC);
  * dòng đúng tuyệt đối;
  * IoU  — hộp dòng Tesseract trả về so với hộp mực thật lúc vẽ;
  * thời gian nhận dạng cả ảnh 1920×1080.

GIỚI HẠN — đọc trước khi tin con số:
  * Ảnh TỔNG HỢP do Pillow vẽ: nền phẳng, một phông (DejaVu Sans), khử răng cưa
    xám. Màn hình thật có ClearType/subpixel, phông khác, nền ảnh, chữ đè lên hình.
    Con số ở đây là CẬN TRÊN dễ chịu, không phải chất lượng trên máy người dùng.
  * Không đo việc chụp màn hình. Không đo Windows OCR.

Cách chạy (Linux/macOS/Windows đều được, không cần Flutter):

    python3 -m venv /tmp/ocr && /tmp/ocr/bin/pip install tesserocr pillow
    git clone --depth 1 --filter=blob:none --no-checkout \\
        https://github.com/tesseract-ocr/tessdata_fast.git /tmp/tessdata_fast
    cd /tmp/tessdata_fast && git sparse-checkout init --no-cone && \\
        git sparse-checkout set /eng.traineddata /vie.traineddata \\
            /script/Latin.traineddata /script/Vietnamese.traineddata && git checkout
    /tmp/ocr/bin/python scripts/qa/screen_translate_tesseract_spike.py \\
        --tessdata /tmp/tessdata_fast --font /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf

Exit 0 = đo xong (KHÔNG có nghĩa là "đạt": script chỉ đo, không phán).
Exit 2 = thiếu thư viện / phông / dữ liệu.
"""

from __future__ import annotations

import argparse
import os
import sys
import time
import unicodedata

try:
    import tesserocr
    from PIL import Image, ImageDraw, ImageFont
    from tesserocr import RIL, PyTessBaseAPI
except ImportError as exc:  # pragma: no cover - thông báo cho người chạy tay
    print(f"DỪNG: thiếu thư viện ({exc}). Chạy: pip install tesserocr pillow")
    sys.exit(2)

WIDTH, HEIGHT = 1920, 1080

# Đáp án. Ba nhóm ngôn ngữ, mỗi nhóm 3 dòng kiểu giao diện/đoạn văn thật, + 1 ca khó.
LINES = {
    "en": [
        "The quick brown fox jumps over the lazy dog.",
        "Settings File Edit View Help",
        "Download complete: 42 files (1.3 GB) in 5 minutes",
    ],
    "vi": [
        "Trời hôm nay đẹp quá, chúng ta đi dạo nhé.",
        "Người dùng kéo chọn một vùng trên màn hình để dịch.",
        "Hãy lưu từ vựng này vào sổ tay rồi ôn lại vào buổi tối.",
    ],
    # Ca KHÓ có chủ đích: chữ cái có dấu đứng RỜI, không có ngữ cảnh từ — model ngôn
    # ngữ không cứu được. Tách nhóm riêng để nó không kéo lệch điểm của câu thật.
    "vi*": [
        "ắ ằ ẳ ẵ ặ ế ề ể ễ ệ ố ồ ổ ỗ ộ ứ ừ ử ữ ự đ Đ",
    ],
    "pi": [
        "Namo tassa bhagavato arahato sammāsambuddhassa",
        "Evaṃ me sutaṃ ekaṃ samayaṃ bhagavā Sāvatthiyaṃ viharati",
        "Sabbe saṅkhārā aniccā ñāṇa ṭhāna ḍayhati paṇḍita cūḷa",
    ],
}
SIZES = (12, 14, 16, 20, 28)  # px — 12/14 là cỡ chữ giao diện ở scale 100%
THEMES = {
    "sáng": ((255, 255, 255), (20, 20, 20)),
    "tối": ((30, 30, 30), (220, 220, 220)),
}
# Chỉ đo những tổ hợp dữ liệu thật sự có thể đóng gói.
MODELS = ("eng", "vie", "eng+vie", "script/Vietnamese", "script/Latin")


def nfc(text: str) -> str:
    return " ".join(unicodedata.normalize("NFC", text).split())


def levenshtein(a: str, b: str) -> int:
    if a == b:
        return 0
    prev = list(range(len(b) + 1))
    for i, ca in enumerate(a, start=1):
        cur = [i]
        for j, cb in enumerate(b, start=1):
            cur.append(min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (ca != cb)))
        prev = cur
    return prev[-1]


def iou(a: tuple[int, int, int, int], b: tuple[int, int, int, int]) -> float:
    left, top = max(a[0], b[0]), max(a[1], b[1])
    right, bottom = min(a[2], b[2]), min(a[3], b[3])
    inter = max(0, right - left) * max(0, bottom - top)
    union = (a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - inter
    return inter / union if union > 0 else 0.0


def render(theme: str, font_path: str):
    """Vẽ ảnh và trả về (ảnh, [(nhóm, cỡ, đáp án, hộp mực)])."""
    background, ink = THEMES[theme]
    image = Image.new("RGB", (WIDTH, HEIGHT), background)
    draw = ImageDraw.Draw(image)
    truth = []
    # Hai cột để 5 cỡ chữ × 9 dòng vừa một màn hình 1080p: cỡ nhỏ bên trái, cỡ lớn bên phải.
    for x, sizes in ((40, SIZES[:3]), (1000, SIZES[3:])):
        y = 24
        for size in sizes:
            font = ImageFont.truetype(font_path, size)
            for group, lines in LINES.items():
                for text in lines:
                    draw.text((x, y), text, font=font, fill=ink)
                    box = draw.textbbox((x, y), text, font=font)
                    if box[2] > WIDTH or box[3] > HEIGHT:
                        raise SystemExit(f"DỪNG: dòng tràn ảnh {box} — giảm cỡ chữ/số dòng.")
                    truth.append((group, size, text, box))
                    y += int(size * 1.9)
            y += 10
    return image, truth


def recognise(image, tessdata: str, model: str, psm: int):
    """[(chữ, hộp)] theo DÒNG + số giây."""
    with PyTessBaseAPI(path=tessdata, lang=model, psm=psm) as api:
        api.SetImage(image)
        started = time.perf_counter()
        api.Recognize()
        elapsed = time.perf_counter() - started
        found = []
        iterator = api.GetIterator()
        while iterator is not None:
            text = iterator.GetUTF8Text(RIL.TEXTLINE)
            box = iterator.BoundingBox(RIL.TEXTLINE)
            if text and text.strip() and box:
                found.append((nfc(text), box))
            if not iterator.Next(RIL.TEXTLINE):
                break
    return found, elapsed


def score(truth, found, verbose: bool = False):
    """Ghép dòng OCR vào dòng đáp án theo tâm hộp, rồi tính CER/IoU theo (nhóm, cỡ)."""
    table: dict[tuple[str, int], dict[str, float]] = {}
    for group, size, text, box in truth:
        # Tâm hộp OCR phải nằm TRONG hộp đáp án (cả ngang lẫn dọc) — ảnh có hai cột.
        hits = [f for f in found
                if box[1] <= (f[1][1] + f[1][3]) / 2 <= box[3]
                and box[0] - 8 <= (f[1][0] + f[1][2]) / 2 <= box[2] + 8]
        hits.sort(key=lambda f: f[1][0])
        got = nfc(" ".join(f[0] for f in hits))
        want = nfc(text)
        cell = table.setdefault((group, size), {"err": 0, "len": 0, "exact": 0, "n": 0, "iou": 0.0})
        cell["err"] += min(levenshtein(want, got), len(want))
        cell["len"] += len(want)
        cell["exact"] += int(want == got)
        if verbose and want != got:
            print(f"     ✗ {group} {size}px\n       muốn: {want}\n       được: {got}")
        cell["n"] += 1
        if hits:
            merged = (
                min(f[1][0] for f in hits), min(f[1][1] for f in hits),
                max(f[1][2] for f in hits), max(f[1][3] for f in hits),
            )
            cell["iou"] += iou(tuple(box), merged)
    return table


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--tessdata", required=True, help="thư mục chứa *.traineddata")
    parser.add_argument("--font", required=True, help="tệp .ttf dùng để vẽ ảnh thử")
    parser.add_argument("--scale", type=int, default=1, help="phóng ảnh N lần trước OCR (1 = không)")
    parser.add_argument("--psm", type=int, default=11, help="page segmentation mode của Tesseract (3 auto, 6 một khối, 11 rời rạc)")
    parser.add_argument("--verbose", action="store_true", help="in từng dòng sai (muốn / được)")
    parser.add_argument("--save", default="", help="lưu ảnh thử ra thư mục này (mặc định không lưu)")
    args = parser.parse_args()

    if not os.path.isfile(args.font):
        print(f"DỪNG: không thấy phông {args.font}")
        return 2
    models = [m for m in MODELS
              if all(os.path.isfile(os.path.join(args.tessdata, part + ".traineddata")) for part in m.split("+"))]
    if not models:
        print(f"DỪNG: không thấy tệp traineddata nào trong {args.tessdata}")
        return 2

    print(f"tesserocr {tesserocr.__version__} · {tesserocr.tesseract_version().splitlines()[0]}")
    print(f"ảnh {WIDTH}×{HEIGHT} · phông {os.path.basename(args.font)} · phóng ×{args.scale} · PSM {args.psm}")
    for model in models:
        size_mb = sum(os.path.getsize(os.path.join(args.tessdata, p + ".traineddata")) for p in model.split("+")) / 1e6
        print(f"  dữ liệu {model}: {size_mb:.2f} MB")

    for theme in THEMES:
        image, truth = render(theme, args.font)
        if args.save:
            os.makedirs(args.save, exist_ok=True)
            image.save(os.path.join(args.save, f"xlat_ocr_spike_{'light' if theme == 'sáng' else 'dark'}.png"))
        work = image
        if args.scale > 1:
            work = image.resize((WIDTH * args.scale, HEIGHT * args.scale), Image.LANCZOS)
            truth = [(g, s, t, tuple(v * args.scale for v in b)) for g, s, t, b in truth]
        for model in models:
            found, elapsed = recognise(work, args.tessdata, model, args.psm)
            print(f"\n== nền {theme} · model {model} · {elapsed * 1000:.0f} ms · {len(found)} dòng OCR ==")
            table = score(truth, found, args.verbose)
            print("   nhóm  " + "  ".join(f"{s:>2}px CER/đúng/IoU " for s in SIZES))
            for group in LINES:
                cells = []
                for size in SIZES:
                    c = table[(group, size)]
                    cells.append(f"{100 * c['err'] / c['len']:5.1f}% {int(c['exact'])}/{int(c['n'])} {c['iou'] / c['n']:.2f}")
                print(f"   {group:>4}  " + "   ".join(cells))
    print("\nXong. Script chỉ ĐO, không phán đạt/không đạt.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

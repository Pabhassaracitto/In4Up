#!/usr/bin/env python3
"""ICONIZE-001a — Build tool sinh core asset cho Iconize Engine.

Sinh 4 file vào assets/iconize/ (format đặc tả trong tool/iconize/README.md,
loader Dart ở lane ICONIZE-001b phải đọc đúng format này):

  concreteness.bin   — bảng word → (concreteness, POS), sorted, binary-search
  icon_index.bin     — bảng "lemma|POS" → iconId, sorted, binary-search
  icons_bundle.bin   — TOC + SVG bytes (Twemoji), iconId = chỉ số TOC
  irregular_lemmas.json — copy từ tool/iconize/data/irregular_lemmas.json

Nguồn dữ liệu (tải thủ công / git sparse clone — KHÔNG commit vào repo):
  --lancaster  Lancaster Sensorimotor Norms (Lynott, Connell, Brysbaert,
               Brand & Carney 2020, Behavior Research Methods 52) — CSV
               39.707 từ, CC BY 4.0, phát hành chính thức tại osf.io/7emr6.
               Thay cho Brysbaert et al. 2014 (CC BY-NC-ND 3.0 — điều khoản
               ND không cho phân phối bản dẫn xuất; xem ATTRIBUTION.md).
  --wordnet    thư mục WordNet 3.0 chứa index.noun / index.verb / index.adj
               (Princeton WordNet — giấy phép WordNet 3.0 License, cho phép
               phân phối lại kèm ghi chú bản quyền). Dùng để gán từ loại.
  --cldr       cldr-annotations-full/annotations/en/annotations.json
               (unicode-org/cldr-json)
  --twemoji    thư mục assets/svg của github.com/jdecked/twemoji
  Xếp hạng tần suất: thư viện `wordfreq` (pip install wordfreq) — chỉ dùng
  THỨ TỰ lúc build để cắt --max-icons, không đóng gói giá trị nào vào app.

Điểm "concreteness" từ Lancaster = max cường độ 5 giác quan NGOẠI CẢM
(Visual/Haptic/Auditory/Gustatory/Olfactory .mean, thang 0–5). Loại
Interoceptive vì nó đẩy từ cảm xúc/trạng thái (happy, love, sleep) lên cao
dù chúng phải giữ chữ. Điểm thô được map affine về thang lưu trữ sao cho
ngưỡng chọn danh từ (raw 3.6) rơi đúng ngưỡng engine 4.0 và 5.0 giữ nguyên:
  stored = 4.0 + (raw − 3.6) × (5.0 − 4.0) / (5.0 − 3.6)
Engine Dart (iconize_engine.dart) giữ nguyên ngưỡng 4.0/4.5 — không đổi code.

Từ loại: WordNet tagsense_cnt (tần suất sense gắn thẻ trong SemCor) quyết
định POS trội; hòa → synset_cnt → ưu tiên NOUN > ADJ > VERB. Một bảng hiệu
chỉnh biên tập nhỏ (tool/iconize/data/concreteness_overrides.json — tự soạn,
không trích từ dataset nào) sửa các ca proxy/POS sai rõ ràng, có ghi lý do.

Luật chọn từ vào icon_index (cập nhật theo nguồn mới):
  - CHỈ danh từ: POS=NOUN và raw >= 3.6 (tương đương stored >= 4.0).
  - Tính từ KHÔNG vào index v2-nguồn: thang ngoại cảm Lancaster không tách
    được màu sắc/thuộc tính nên giữ chữ toàn bộ (ADR-0101 ngưỡng 4.5 giữ
    nguyên phía engine — index không cấp key ADJ nên không kích hoạt).
  - Động từ: KHÔNG vào index v1 (chốt #1 — default giữ chữ; Action Pack v2).
  - Xếp hạng: điểm match → tần suất wordfreq giảm dần → alphabet, cắt tại
    --max-icons (mặc định 2000).

Mọi file .bin mở đầu bằng Magic Header 8 byte ASCII "ICNB0001" + u32 version.
Little-endian toàn bộ. Chạy: python3 tool/iconize/build_icon_assets.py --help
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import struct
import sys
from pathlib import Path

MAGIC = b"ICNB0001"
VERSION = 1

POS_NOUN, POS_VERB, POS_ADJ, POS_OTHER = 0, 1, 2, 3
POS_LABEL = {POS_NOUN: "NOUN"}  # chỉ NOUN vào icon_index (xem docstring)
POS_NAME_TO_CODE = {"NOUN": POS_NOUN, "VERB": POS_VERB, "ADJ": POS_ADJ,
                    "OTHER": POS_OTHER}

# Ngưỡng trên thang RAW Lancaster (0–5, max 5 giác quan ngoại cảm).
RAW_KEEP_MIN = 3.5   # chỉ giữ trong concreteness.bin từ raw >= 3.5
RAW_NOUN_MIN = 3.6   # danh từ vào index khi raw >= 3.6 (stored = 4.0)


def rescale(raw: float) -> float:
    """Map thang raw Lancaster → thang stored khớp ngưỡng engine 4.0."""
    return 4.0 + (raw - 3.6) * (5.0 - 4.0) / (5.0 - 3.6)


SKIN_TONES = set(range(0x1F3FB, 0x1F400))
REGIONAL = set(range(0x1F1E6, 0x1F200))
FE0F = 0xFE0F

# 5 cột giác quan ngoại cảm của Lancaster (loại Interoceptive.mean).
LANCASTER_EXTERNAL = [
    "Visual.mean", "Haptic.mean", "Auditory.mean",
    "Gustatory.mean", "Olfactory.mean",
]


def load_overrides(path: Path):
    """→ (pos_override: dict word->int, conc_override: dict word->float)."""
    data = json.loads(path.read_text(encoding="utf-8"))
    pos = {w: POS_NAME_TO_CODE[p] for w, p in data.get("pos", {}).items()}
    conc = {w: float(v) for w, v in data.get("conc_raw", {}).items()}
    return pos, conc


def load_wordnet(wn_dir: Path):
    """→ dict pos_letter -> {lemma: (tagsense_cnt, synset_cnt)}."""
    out = {}
    for letter, fname in (("n", "index.noun"), ("v", "index.verb"),
                          ("a", "index.adj")):
        table = {}
        with (wn_dir / fname).open(encoding="utf-8") as f:
            for line in f:
                if line.startswith(" "):  # phần license đầu file
                    continue
                parts = line.split()
                lemma = parts[0]
                if "_" in lemma:  # cụm nhiều từ — ngoài phạm vi
                    continue
                p_cnt = int(parts[3])
                tagsense = int(parts[5 + p_cnt])
                synsets = int(parts[2])
                table[lemma] = (tagsense, synsets)
        out[letter] = table
    return out


def dominant_pos(word: str, wn, pos_override) -> int:
    """POS trội theo WordNet tagsense; hòa → synset; ưu tiên N > ADJ > V."""
    forced = pos_override.get(word)
    if forced is not None:
        return forced
    cands = []
    for letter, code, prio in (("n", POS_NOUN, 0), ("a", POS_ADJ, 1),
                               ("v", POS_VERB, 2)):
        entry = wn[letter].get(word)
        if entry is not None:
            cands.append((-entry[0], -entry[1], prio, code))
    if not cands:
        return POS_OTHER
    cands.sort()
    return cands[0][3]


def parse_lancaster(path: Path, wn, pos_override, conc_override):
    """→ dict word -> (raw_conc: float, pos: int, freq: int). Chỉ từ đơn."""
    try:
        from wordfreq import zipf_frequency
    except ImportError:
        sys.exit("Thiếu thư viện wordfreq — chạy: pip install wordfreq")
    import csv

    out = {}
    with path.open(newline="", encoding="utf-8", errors="replace") as f:
        for row in csv.DictReader(f):
            word = row["Word"].strip().lower()
            if not re.fullmatch(r"[a-z][a-z'-]*", word):
                continue
            try:
                raw = max(float(row[c]) for c in LANCASTER_EXTERNAL)
            except (ValueError, KeyError):
                continue
            raw = conc_override.get(word, raw)
            if word in out:  # Lancaster không trùng từ; phòng hộ tất định
                continue
            pos = dominant_pos(word, wn, pos_override)
            freq = int(zipf_frequency(word, "en") * 1000)
            out[word] = (raw, pos, freq)
    return out


def parse_cldr(path: Path):
    """→ dict emoji -> (tts: str, keywords: set[str])."""
    data = json.loads(path.read_text(encoding="utf-8"))
    ann = data["annotations"]["annotations"]
    out = {}
    for emoji, entry in ann.items():
        cps = [ord(c) for c in emoji]
        if any(cp in SKIN_TONES or cp in REGIONAL for cp in cps):
            continue
        tts = (entry.get("tts") or [""])[0].strip().lower()
        kws = {k.strip().lower() for k in entry.get("default") or []}
        if tts or kws:
            out[emoji] = (tts, kws)
    return out


def twemoji_file(twemoji_dir: Path, emoji: str) -> Path | None:
    """Tìm file SVG theo quy ước tên của Twemoji (thử có & không FE0F)."""
    cps = [ord(c) for c in emoji]
    cand = [cps, [c for c in cps if c != FE0F]]
    for seq in cand:
        if not seq:
            continue
        p = twemoji_dir / ("-".join(f"{c:x}" for c in seq) + ".svg")
        if p.is_file():
            return p
    return None


def score(word: str, tts: str, kws: set[str]) -> int:
    if tts == word:
        return 100
    if tts == f"{word} face":
        return 90
    if word in kws:
        return 60
    return 0


def apply_supplement(index, bundle, src, supplement: dict,
                     twemoji_dir: Path):
    """Merge bảng bổ trợ biên tập (icon_supplement.json) vào index/bundle.

    Luật (xem _ghi_chu trong file data): match trực tiếp CLDR thắng; từ
    bổ trợ phải qua ĐÚNG cổng engine (NOUN + raw >= RAW_NOUN_MIN) và stem
    phải có file SVG — vi phạm là LỖI BUILD, không bỏ qua im lặng.
    """
    added = 0
    for word in sorted(supplement):
        stem = supplement[word]
        key = f"{word}|NOUN"
        if key in index:
            continue  # match trực tiếp thắng — bổ trợ chỉ lấp chỗ trống
        entry = src.get(word)
        if entry is None:
            sys.exit(f"icon_supplement: '{word}' không có trong Lancaster")
        raw, pos, _f = entry
        if pos != POS_NOUN or raw < RAW_NOUN_MIN:
            sys.exit(
                f"icon_supplement: '{word}' không qua cổng NOUN/raw>=3.6 "
                f"(pos={pos}, raw={raw:.2f}) — bỏ khỏi bảng bổ trợ")
        svg = twemoji_dir / f"{stem}.svg"
        if not svg.is_file():
            sys.exit(f"icon_supplement: '{word}' → '{stem}.svg' không tồn tại")
        index[key] = stem
        bundle.setdefault(stem, svg)
        added += 1
    return added


def pick_icons(src, cldr, twemoji_dir: Path, max_icons: int):
    """→ (index: dict key->icon_name, bundle: dict icon_name->svg_path)."""
    # ứng viên: (−score, −freq, số codepoint, tên file) để sort tất định
    candidates = []
    for word, (raw, pos, freq) in src.items():
        if pos != POS_NOUN or raw < RAW_NOUN_MIN:
            continue
        best = None
        for emoji, (tts, kws) in cldr.items():
            s = score(word, tts, kws)
            if s == 0:
                continue
            svg = twemoji_file(twemoji_dir, emoji)
            if svg is None:
                continue
            # tie-break: tts ít từ hơn = emoji generic hơn ("automobile"
            # thắng "racing car" cho keyword "car"), rồi ít codepoint, rồi tên
            key = (-s, len(tts.split()), len(emoji), svg.stem)
            if best is None or key < best[0]:
                best = (key, svg)
        if best is not None:
            candidates.append((-best[0][0], freq, word, pos, best[1]))
    # ưu tiên: score cao → tần suất wordfreq cao → chữ cái (tất định)
    candidates.sort(key=lambda t: (-t[0], -t[1], t[2]))
    index: dict[str, str] = {}
    bundle: dict[str, Path] = {}
    for _s, _f, word, pos, svg in candidates:
        if len(index) >= max_icons:
            break
        index[f"{word}|{POS_LABEL[pos]}"] = svg.stem
        bundle.setdefault(svg.stem, svg)
    return index, bundle


# ---------- writers (format: xem tool/iconize/README.md) ----------

def _header(count: int) -> bytes:
    return MAGIC + struct.pack("<II", VERSION, count)


def write_concreteness(path: Path, src):
    rows = sorted(
        (w, rescale(raw), pos)
        for w, (raw, pos, _f) in src.items()
        if raw >= RAW_KEEP_MIN
    )
    blob = bytearray()
    offsets = []
    for w, conc, pos in rows:
        offsets.append(len(blob))
        wb = w.encode("utf-8")
        blob += struct.pack("<H", len(wb)) + wb
        blob += struct.pack("<BB", min(50, round(conc * 10)), pos)
    out = _header(len(rows)) + struct.pack(f"<{len(rows)}I", *offsets) + blob
    path.write_bytes(out)
    return len(rows)


def write_icon_index(path: Path, index: dict[str, str], icon_ids: dict[str, int]):
    rows = sorted(index.items())
    blob = bytearray()
    offsets = []
    for key, icon_name in rows:
        offsets.append(len(blob))
        kb = key.encode("utf-8")
        blob += struct.pack("<H", len(kb)) + kb
        blob += struct.pack("<H", icon_ids[icon_name])
    out = _header(len(rows)) + struct.pack(f"<{len(rows)}I", *offsets) + blob
    path.write_bytes(out)
    return len(rows)


def write_icons_bundle(path: Path, bundle: dict[str, Path]):
    names = sorted(bundle)  # iconId = chỉ số trong danh sách sorted này
    toc = bytearray()
    name_blob = bytearray()
    data_blob = bytearray()
    for name in names:
        data = bundle[name].read_bytes()
        nb = name.encode("ascii")
        toc += struct.pack(
            "<IIIH", len(data_blob), len(data), len(name_blob), len(nb)
        )
        name_blob += nb
        data_blob += data
    out = _header(len(names)) + bytes(toc) + bytes(name_blob) + bytes(data_blob)
    path.write_bytes(out)
    return {n: i for i, n in enumerate(names)}


# ---------- verify (đọc lại chính file vừa ghi) ----------

def _read_header(b: bytes, label: str) -> int:
    assert b[:8] == MAGIC, f"{label}: magic sai"
    version, count = struct.unpack_from("<II", b, 8)
    assert version == VERSION, f"{label}: version {version}"
    return count


def _lookup_sorted(b: bytes, key: bytes):
    """Binary search chung cho concreteness.bin / icon_index.bin."""
    count = struct.unpack_from("<I", b, 12)[0]
    off0 = 16
    blob0 = off0 + 4 * count
    lo, hi = 0, count - 1
    while lo <= hi:
        mid = (lo + hi) // 2
        rec = blob0 + struct.unpack_from("<I", b, off0 + 4 * mid)[0]
        klen = struct.unpack_from("<H", b, rec)[0]
        k = b[rec + 2 : rec + 2 + klen]
        if k == key:
            return rec + 2 + klen
        if k < key:
            lo = mid + 1
        else:
            hi = mid - 1
    return None


def _all_keys(b: bytes):
    count = struct.unpack_from("<I", b, 12)[0]
    blob0 = 16 + 4 * count
    for i in range(count):
        rec = blob0 + struct.unpack_from("<I", b, 16 + 4 * i)[0]
        klen = struct.unpack_from("<H", b, rec)[0]
        yield b[rec + 2 : rec + 2 + klen].decode("utf-8")


def verify(out_dir: Path):
    conc = (out_dir / "concreteness.bin").read_bytes()
    idx = (out_dir / "icon_index.bin").read_bytes()
    pack = (out_dir / "icons_bundle.bin").read_bytes()
    n_conc = _read_header(conc, "concreteness")
    n_idx = _read_header(idx, "icon_index")
    n_icons = _read_header(pack, "icons_bundle")

    p = _lookup_sorted(conc, b"cat")
    assert p is not None, "concreteness: thiếu 'cat'"
    c10, pos = struct.unpack_from("<BB", conc, p)
    assert c10 >= 40 and pos == POS_NOUN, f"cat: conc={c10/10} pos={pos}"
    assert _lookup_sorted(conc, b"freedom") is None, "'freedom' phải bị loại"
    # kiss: hợp đồng test bridge — POS=VERB (giữ chữ khi không hint) nhưng
    # stored >= 4.0 để posHint NOUN mở đường cho icon user.
    p = _lookup_sorted(conc, b"kiss")
    assert p is not None, "concreteness: thiếu 'kiss'"
    c10, pos = struct.unpack_from("<BB", conc, p)
    assert pos == POS_VERB and c10 >= 40, f"kiss: conc={c10/10} pos={pos}"

    p = _lookup_sorted(idx, b"cat|NOUN")
    assert p is not None, "icon_index: thiếu 'cat|NOUN'"
    # bảng bổ trợ đã merge (song = entry bổ trợ tần suất cao nhất nhì).
    assert _lookup_sorted(idx, b"song|NOUN") is not None, \
        "icon_index: thiếu 'song|NOUN' (bảng bổ trợ chưa merge?)"
    # 'street|NOUN' phải VẮNG: bộ vàng golden chốt street giữ chữ — cấm
    # cả match trực tiếp lẫn bảng bổ trợ đưa vào.
    assert _lookup_sorted(idx, b"street|NOUN") is None, \
        "'street|NOUN' phải vắng (hợp đồng bộ vàng)"
    icon_id = struct.unpack_from("<H", idx, p)[0]
    assert icon_id < n_icons
    assert _lookup_sorted(idx, b"taste|NOUN") is not None, "thiếu 'taste|NOUN'"
    assert _lookup_sorted(idx, b"kiss|NOUN") is None, "'kiss|NOUN' phải vắng"
    assert not any(k.endswith("|ADJ") for k in _all_keys(idx)), \
        "index v2-nguồn không được chứa khóa ADJ"
    # đọc SVG của cat từ bundle
    toc_at = 16 + 14 * icon_id
    d_off, d_len, _n_off, _n_len = struct.unpack_from("<IIIH", pack, toc_at)
    name_blob0 = 16 + 14 * n_icons
    # data blob bắt đầu sau toàn bộ name blob
    total_names = sum(
        struct.unpack_from("<IIIH", pack, 16 + 14 * i)[3] for i in range(n_icons)
    )
    svg = pack[name_blob0 + total_names + d_off :][:d_len]
    assert svg.lstrip()[:4] == b"<svg", "bundle: payload không phải SVG"

    lemmas = json.loads((out_dir / "irregular_lemmas.json").read_text("utf-8"))
    assert lemmas.get("mice") == "mouse" and lemmas.get("caught") == "catch"
    print(
        f"VERIFY OK — concreteness={n_conc} từ, index={n_idx} khóa, "
        f"bundle={n_icons} icon, irregular={len(lemmas)} dạng"
    )


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--lancaster", type=Path, required=True,
                    help="CSV Lancaster Sensorimotor Norms (39.707 từ)")
    ap.add_argument("--wordnet", type=Path, required=True,
                    help="thư mục WordNet 3.0 (index.noun/verb/adj)")
    ap.add_argument("--cldr", type=Path, required=True)
    ap.add_argument("--twemoji", type=Path, required=True, help="thư mục assets/svg")
    ap.add_argument("--out", type=Path, default=Path("assets/iconize"))
    ap.add_argument("--max-icons", type=int, default=2000)
    args = ap.parse_args()

    args.out.mkdir(parents=True, exist_ok=True)
    data_dir = Path(__file__).parent / "data"
    pos_override, conc_override = load_overrides(
        data_dir / "concreteness_overrides.json")
    wn = load_wordnet(args.wordnet)
    src = parse_lancaster(args.lancaster, wn, pos_override, conc_override)
    cldr = parse_cldr(args.cldr)
    print(f"Lancaster: {len(src)} từ đơn · CLDR: {len(cldr)} emoji chú giải · "
          f"override: {len(pos_override)} POS + {len(conc_override)} conc")

    index, bundle = pick_icons(src, cldr, args.twemoji, args.max_icons)
    n_direct = len(index)
    supplement = json.loads(
        (data_dir / "icon_supplement.json").read_text(encoding="utf-8"))
    n_sup = apply_supplement(index, bundle, src, supplement["map"],
                             args.twemoji)
    print(f"Match được {n_direct} khóa trực tiếp + {n_sup} khóa bổ trợ "
          f"= {len(index)} khóa lemma|POS → {len(bundle)} icon duy nhất")

    icon_ids = write_icons_bundle(args.out / "icons_bundle.bin", bundle)
    write_icon_index(args.out / "icon_index.bin", index, icon_ids)
    n = write_concreteness(args.out / "concreteness.bin", src)
    print(f"concreteness.bin giữ {n} từ (raw >= {RAW_KEEP_MIN})")

    shutil.copyfile(data_dir / "irregular_lemmas.json",
                    args.out / "irregular_lemmas.json")

    for f in sorted(args.out.iterdir()):
        print(f"  {f.name:24} {f.stat().st_size:>9,} B")
    verify(args.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())

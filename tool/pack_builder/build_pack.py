#!/usr/bin/env python3
"""GLIB-HOST-ANY-001 — công cụ dựng 1 pack `.i4upack` THẬT từ 1 thư mục nội dung.

Dành cho soạn pack bằng tay hoặc bằng AI Agent (xem
docs/great_library/pack_authoring_guide.md — có prompt mẫu dán cho agent).

Cấu trúc thư mục nguồn (vd `mypack/`):

    mypack/
    ├── manifest.meta.json   # metadata KHÔNG cần payloadSha256/sizeBytes/entryCount
    ├── data/
    │   └── entries.json | tracks.json | items.json   (mảng JSON TRẦN)
    └── media/               (tùy chọn: mp3/lrc/ảnh — tên khớp trường data)

Xuất ra:

    dist/<pack_id>.i4upack            # zip: manifest.json + data/* + media/*
    dist/catalog_docs.json            # mảng doc catalog (trải phẳng + fileSha256 + fileBytes)

Chạy:

    python3 tool/pack_builder/build_pack.py --dir mypack/ --out tool/pack_builder/dist

Chuẩn khớp app:
  * payloadSha256 = sha256 theo thứ tự tên entry sorted (chỉ data/ + media/),
    mỗi entry: f"{name}\\n{len}\\n" + bytes — khớp `_hashPayload` (pack_file.dart).
  * data/*.json là MẢNG TRẦN — KHÔNG bọc {"schema": ...}.
  * media phải tồn tại trong zip đúng như trường `audio`/`image`/`file`/`lrc`.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import sys
import zipfile
from pathlib import Path

MANIFEST_REQUIRED = {
    'id': str, 'type': str, 'title': str, 'description': str,
    'srcLang': str, 'dstLang': str, 'tags': list, 'level': str,
    'author': dict, 'license': str, 'version': int,
}
PACK_LICENSES = {'cc0', 'cc-by', 'cc-by-nc', 'self-made', 'permission-granted'}
PACK_LEVELS = {'A1', 'A2', 'B1', 'B2', 'C1', 'C2', 'mixed'}
PACK_TYPES = {'vocab', 'audio', 'image'}
DATA_FILE = {'vocab': 'entries.json', 'audio': 'tracks.json', 'image': 'items.json'}
MEDIA_FIELDS = {'vocab': {'audio'}, 'audio': {'file'}, 'image': {'image'}}


def payload_sha256(files: dict[str, bytes]) -> str:
    h = hashlib.sha256()
    for name in sorted(k for k in files if k != 'manifest.json'):
        blob = files[name]
        h.update(f'{name}\n{len(blob)}\n'.encode('utf-8'))
        h.update(blob)
    return h.hexdigest()


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def die(msg: str) -> None:
    print(f'✗ {msg}')
    raise SystemExit(1)


def load_source(src: Path) -> tuple[dict, dict[str, bytes], list[dict]]:
    if not src.is_dir():
        die(f'không phải thư mục: {src}')
    meta_path = src / 'manifest.meta.json'
    if not meta_path.exists():
        die('thiếu manifest.meta.json')
    meta = json.loads(meta_path.read_text(encoding='utf-8'))

    for key, typ in MANIFEST_REQUIRED.items():
        if key not in meta:
            die(f'manifest.meta.json thiếu trường bắt buộc: {key}')
        if not isinstance(meta[key], typ):
            die(f'trường {key} sai kiểu (cần {typ.__name__})')
    if meta['type'] not in PACK_TYPES:
        die(f"type phải là một trong {sorted(PACK_TYPES)}")
    if meta['license'] not in PACK_LICENSES:
        die(f"license phải là một trong {sorted(PACK_LICENSES)}")
    if meta['level'] not in PACK_LEVELS:
        die(f"level phải là một trong {sorted(PACK_LEVELS)}")
    if meta.get('status') is None:
        meta['status'] = 'published'
    if meta.get('stats') is None:
        meta['stats'] = {'downloads': 0, 'rating': 0, 'ratings': 0}
    if meta.get('schemaVersion') is None:
        meta['schemaVersion'] = 1
    if not str(meta['id']).replace('_', '').replace('-', '').isalnum():
        die("id chỉ được dùng chữ/số/_/- (vd 'vocab_toeic_day1')")

    files: dict[str, bytes] = {}
    data_dir = src / 'data'
    if not data_dir.is_dir():
        die('thiếu thư mục data/')
    rows = json.loads((data_dir / DATA_FILE[meta['type']]).read_text(encoding='utf-8'))
    if not isinstance(rows, list):
        die(f"{DATA_FILE[meta['type']]} phải là MẢNG JSON TRẦN [...], không bọc object")
    if not rows:
        die('data rỗng — pack phải có ít nhất 1 mục')
    for name in sorted(p.relative_to(src).as_posix() for p in data_dir.rglob('*') if p.is_file()):
        files[name] = (src / name).read_bytes()

    media_dir = src / 'media'
    if media_dir.is_dir():
        for name in sorted(p.relative_to(src).as_posix() for p in media_dir.rglob('*') if p.is_file()):
            files[name] = (src / name).read_bytes()

    # Kiểm tra media tham chiếu trong data phải tồn tại trong media/
    fields = MEDIA_FIELDS[meta['type']]
    lrc_ok = meta['type'] == 'audio'
    for i, row in enumerate(rows):
        if not isinstance(row, dict):
            die(f'mục #{i} trong data không phải object')
        for field in fields:
            ref = row.get(field)
            if ref and f'media/{ref}' not in files:
                die(f'mục #{i}: media/{ref} không tồn tại trong media/')
        if lrc_ok and row.get('lrc') and f'data/{row["lrc"]}' not in files:
            die(f'mục #{i}: data/{row["lrc"]} không tồn tại trong data/')
    return meta, files, rows


def build(src: Path, out: Path) -> Path:
    meta, files, rows = load_source(src)
    payload_bytes = sum(len(v) for k, v in files.items() if k != 'manifest.json')
    meta['payloadSha256'] = payload_sha256(files)
    meta['sizeBytes'] = payload_bytes
    meta['entryCount'] = len(rows)
    files['manifest.json'] = json.dumps(meta, ensure_ascii=False, indent=1).encode('utf-8')

    buf = io.BytesIO()
    with zipfile.ZipFile(buf, 'w', zipfile.ZIP_DEFLATED) as zf:
        for name in sorted(files, key=lambda n: n != 'manifest.json'):
            zf.writestr(name, files[name])
    out.mkdir(parents=True, exist_ok=True)
    pack_path = out / f"{meta['id']}.i4upack"
    pack_path.write_bytes(buf.getvalue())

    # Doc catalog trải phẳng (gl_packs/<id> / catalog_seed.json) — storage do
    # người publish điền (host bất kỳ hỗ trợ GET+Range: GitHub Releases,
    # HuggingFace `resolve/main/...`, CDN...).
    doc = {k: v for k, v in meta.items() if k != 'payloadSha256' or True}
    doc['storage'] = meta.get('storage') or {'backend': 'https', 'path': ''}
    doc['fileSha256'] = sha256_file(pack_path)
    doc['fileBytes'] = pack_path.stat().st_size
    doc['authorUid'] = (meta.get('author') or {}).get('uid', '')
    catalog_path = out / 'catalog_docs.json'
    docs = []
    if catalog_path.exists():
        try:
            docs = json.loads(catalog_path.read_text(encoding='utf-8'))
        except Exception:
            docs = []
    docs = [d for d in docs if d.get('id') != meta['id']]
    docs.append(doc)
    catalog_path.write_text(
        json.dumps(docs, ensure_ascii=False, indent=1), encoding='utf-8')

    print(f'[OK] {meta["id"]}.i4upack  ({meta["entryCount"]} mục, '
          f'{pack_path.stat().st_size:,} bytes)')
    print(f'     payloadSha256 = {meta["payloadSha256"]}')
    print(f'     fileSha256    = {doc["fileSha256"]}')
    print(f'     → cập nhật catalog: {catalog_path}')
    return pack_path


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--dir', required=True, help='thư mục nguồn (data/ media/ manifest.meta.json)')
    ap.add_argument('--out', default='tool/pack_builder/dist', help='thư mục xuất .i4upack')
    args = ap.parse_args()
    build(Path(args.dir), Path(args.out))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())

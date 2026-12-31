#!/usr/bin/env python3
"""PLAN-065 §13 Tier 2 — dựng gói `.i4upack` native-engine từ thư viện đã build.

Đầu vào là file thư viện native của shim `in4up-doc-ffi` (bản đã strip ở
CI), đầu ra là gói đúng định dạng app kiểm chứng lúc nhập cục bộ:

    <id>.i4upack        # zip: manifest.json + data/<tên thư viện>
    SHA256SUMS.txt      # sha256 của nguyên file .i4upack (để QA xác minh)

Chuẩn khớp app (đọc từ mã nguồn, đừng đoán):
  * manifest theo `PackManifest.toJson` với type `native-engine`
    (pack_manifest.dart) — các khoá tương thích platform/abi/
    engineVersion/apiVersion là bắt buộc (validate()).
  * thư viện nằm ở `data/<DocumentEngine.libraryFileNameFor(platform)>`
    (engine_pack_installer.dart: verifyEnginePackBytes đọc đúng entry đó).
  * payloadSha256 theo `PackFile._hashPayload` (pack_file.dart): tên
    entry đầy đủ đã sắp xếp, mỗi entry: bytes của f"{name}\\n{len}\\n"
    rồi tới nội dung thô. manifest.json không vào hash.
  * engineVersion phải qua `isSafeEngineVersionSegment`
    (^[A-Za-z0-9][A-Za-z0-9._-]*$, không '..', dài <= 64).

Ví dụ:
    python3 tool/pack_builder/build_engine_pack.py \\
        --so libin4up_doc_ffi-stripped.so --out dist-engine-pack \\
        --platform android --abi arm64-v8a \\
        --engine-version 0.14.0 --api-version 1
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
import zipfile
from pathlib import Path

ENTRY_BY_PLATFORM = {
    'android': 'libin4up_doc_ffi.so',
    'linux': 'libin4up_doc_ffi.so',
    'windows': 'in4up_doc_ffi.dll',
    'macos': 'libin4up_doc_ffi.dylib',
    'ios': 'libin4up_doc_ffi.dylib',
}
SAFE_VERSION = re.compile(r'^[A-Za-z0-9][A-Za-z0-9._-]*$')
ID_PATTERN = re.compile(r'^[A-Za-z0-9_-]+$')
TITLE_MAX = 120
ID_MAX = 64
HARD_CEILING = 200 * 1024 * 1024


def payload_sha256(entries: dict[str, bytes]) -> str:
    """Khớp từng byte với PackFile._hashPayload trong pack_file.dart."""
    h = hashlib.sha256()
    for name in sorted(entries):
        blob = entries[name]
        h.update(f'{name}\n{len(blob)}\n'.encode('utf-8'))
        h.update(blob)
    return h.hexdigest()


def fail(msg: str) -> 'SystemExit':
    print(f'build_engine_pack: lỗi: {msg}', file=sys.stderr)
    return SystemExit(1)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument('--so', required=True, help='file thư viện native (đã strip)')
    ap.add_argument('--out', required=True, help='thư mục xuất gói')
    ap.add_argument('--platform', default='android')
    ap.add_argument('--abi', default='arm64-v8a')
    ap.add_argument('--engine-version', required=True,
                    help='vd 0.14.0 (version workspace của Artefact)')
    ap.add_argument('--api-version', required=True, type=int,
                    help='IN4UP_DOC_API_VERSION của shim (hiện tại 1)')
    ap.add_argument('--min-app-version', default=None,
                    help='tuỳ chọn: phiên bản app tối thiểu đọc được gói')
    ap.add_argument('--id', default=None,
                    help='mặc định in4up-doc-engine-<platform>-<abi>')
    ap.add_argument('--title', default='Document Engine (Artefact) cho In4Up')
    args = ap.parse_args()

    so_path = Path(args.so)
    if not so_path.is_file() or so_path.stat().st_size == 0:
        raise fail(f'không thấy thư viện đầu vào: {so_path}')
    lib_bytes = so_path.read_bytes()
    if len(lib_bytes) > HARD_CEILING:
        raise fail('thư viện vượt trần 200MB của pack')

    entry_name = ENTRY_BY_PLATFORM.get(args.platform)
    if entry_name is None:
        raise fail(f'platform lạ: {args.platform!r} '
                   f'(chấp nhận: {sorted(ENTRY_BY_PLATFORM)})')
    ev = args.engine_version
    if not ev or len(ev) > 64 or '..' in ev or not SAFE_VERSION.match(ev):
        raise fail(f'engine-version không qua isSafeEngineVersionSegment: {ev!r}')
    if args.api_version < 1:
        raise fail('api-version phải >= 1')
    if not args.platform.strip() or not args.abi.strip():
        raise fail('platform/abi không được rỗng')
    pack_id = args.id or f'in4up-doc-engine-{args.platform}-{args.abi}'
    if len(pack_id) > ID_MAX or not ID_PATTERN.match(pack_id):
        raise fail(f'id không hợp lệ (pack_manifest): {pack_id!r}')
    if not args.title.strip() or len(args.title) > TITLE_MAX:
        raise fail('title rỗng hoặc quá 120 ký tự')

    entry = f'data/{entry_name}'
    sha = payload_sha256({entry: lib_bytes})
    manifest = {
        'schemaVersion': 1,
        'id': pack_id,
        'type': 'native-engine',
        'title': args.title,
        'description': (
            'Thư viện native in4up-doc-ffi (Document Engine Artefact/PdfCraft) '
            'cho In4Up theo PLAN-065 Tier 2. Giấy phép MIT OR Apache-2.0; '
            'văn bản đầy đủ nằm trong app tại mục license của gói engine và '
            'trong mã nguồn In4Up (third_party/artefact).'
        ),
        'srcLang': '',
        'dstLang': '',
        'tags': [],
        'level': 'mixed',
        'author': {'uid': '', 'displayName': 'In4Up', 'verified': False},
        'license': None,
        'version': 1,
        'sizeBytes': len(lib_bytes),
        'entryCount': 1,
        'stats': {'downloads': 0, 'rating': 0, 'ratings': 0},
        'status': 'published',
        'payloadSha256': sha,
        'platform': args.platform,
        'abi': args.abi,
        'engineVersion': ev,
        'apiVersion': args.api_version,
    }
    if args.min_app_version:
        manifest['minAppVersion'] = args.min_app_version

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    pack_name = f'{pack_id}-{ev}.i4upack'
    pack_path = out_dir / pack_name
    # Zip xác định (date cố định) để cùng đầu vào cho cùng file gói.
    with zipfile.ZipFile(pack_path, 'w', zipfile.ZIP_DEFLATED) as zf:
        for name, blob in (
            ('manifest.json', json.dumps(manifest, ensure_ascii=False, indent=2).encode('utf-8')),
            (entry, lib_bytes),
        ):
            info = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            zf.writestr(info, blob)

    # Tự kiểm: đọc lại gói, tính lại payloadSha256 như PackFile.verify.
    with zipfile.ZipFile(pack_path) as zf:
        names = [n for n in zf.namelist() if n != 'manifest.json']
        recomputed = payload_sha256({n: zf.read(n) for n in names})
    if recomputed != sha:
        raise fail('tự kiểm payloadSha256 sau khi ghi gói THẤT BẠI')

    pack_bytes = pack_path.read_bytes()
    file_sha = hashlib.sha256(pack_bytes).hexdigest()
    (out_dir / 'SHA256SUMS.txt').write_text(
        f'{file_sha}  {pack_name}\n', encoding='utf-8')

    print(f'PACK={pack_path}')
    print(f'PACK_BYTES={len(pack_bytes)}')
    print(f'PACK_SHA256={file_sha}')
    print(f'PAYLOAD_SHA256={sha}')
    return 0


if __name__ == '__main__':
    sys.exit(main())

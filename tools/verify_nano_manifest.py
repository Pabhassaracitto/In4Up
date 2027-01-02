#!/usr/bin/env python3
"""Check the pinned VieNeu Nano release manifest and downloaded files.

Pure verification; never downloads or executes model content.
"""
import argparse
import hashlib
from pathlib import Path
import re
import sys

REV = '58743fbdfbc6675cfdbe7b6f6d75489660cb16d9'
BASE = f'https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Nano/resolve/{REV}/'
# Source: Hugging Face model tree at REV; SHA-256 is the LFS object oid.
FILES = {
    'text_encoder.onnx': ('204f02cccae1f16ccb2d3840f05721a37fe250b82cbd456337a0ccb49615e4bf', 26519943),
    'duration_predictor.onnx': ('20fd7fa60006d0a48ee82e0451b3f920d2052588c083c756cce669f3947c0a68', 727809),
    'vector_estimator.onnx': ('c6c1d4398ca35d3ad1bd3f0459413d1b975d09e7f2f3a2b4493a7b92bbf6ce93', 155132418),
    'codec_decoder.onnx': ('b0ab15e7828a39d53679e25b1ba4ba415a61311307202a6323130b9e1cc3029d', 99319941),
    'constants.npz': ('7c011938effe41687a9af85107a31a040dfcf0fb3d0f048ec10f4fb65c1a8829', 53448),
}
CONFIG_GIT_BLOB = '28775f73b90821ca586215eedc7c20be83d02ee3'
CONFIG_SIZE = 2927


def parse_manifest(text, expected=FILES, base=BASE):
    """Reject duplicates, unexpected URLs, filenames or changed digest pins."""
    rows = {}
    for num, line in enumerate(text.splitlines(), 1):
        line = line.strip()
        if not line or line.startswith('#'):
            continue
        parts = line.split()
        if len(parts) != 3:
            raise ValueError(f'line {num}: expected digest, name and URL')
        digest, name, url = parts
        if name in rows or name not in expected:
            raise ValueError(f'line {num}: duplicate or unexpected filename')
        if not re.fullmatch(r'[0-9a-f]{64}', digest) or digest != expected[name][0]:
            raise ValueError(f'line {num}: SHA-256 pin differs')
        if url != base + name:
            raise ValueError(f'line {num}: URL differs from pinned source')
        rows[name] = (digest, url)
    if set(rows) != set(expected):
        raise ValueError('manifest is incomplete')
    return rows


def digest_file(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()


def verify_files(directory, expected=FILES, config_blob=CONFIG_GIT_BLOB,
                 config_size=CONFIG_SIZE):
    for name, (digest, size) in expected.items():
        path = directory / name
        if not path.is_file() or path.stat().st_size != size:
            raise ValueError(f'{name}: missing or incorrect size')
        if digest_file(path) != digest:
            raise ValueError(f'{name}: SHA-256 mismatch')
        print(f'{name}: SHA-256 OK ({size} bytes)')
    path = directory / 'config.json'
    if not path.is_file() or path.stat().st_size != config_size:
        raise ValueError('config.json: missing or incorrect size')
    content = path.read_bytes()
    # Git object ID = SHA-1 over "blob <length>\0" + bytes; not SHA-256.
    blob = hashlib.sha1(b'blob ' + str(len(content)).encode('ascii') + b'\0' + content).hexdigest()
    if blob != config_blob:
        raise ValueError('config.json: Git blob ID mismatch')
    print('config.json: pinned Git blob ID OK; measured SHA-256:', hashlib.sha256(content).hexdigest())


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--manifest', type=Path, default=Path('tools/nano_graphs.txt'))
    parser.add_argument('--dir', type=Path, help='Directory of downloaded files to verify')
    args = parser.parse_args(argv)
    try:
        parse_manifest(args.manifest.read_text(encoding='utf-8'))
        print('Manifest matches pinned source and revision.')
        if args.dir:
            verify_files(args.dir)
    except (OSError, ValueError) as exc:
        print('Nano verification failed:', exc, file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())

#!/usr/bin/env python3
"""Offline catalog append planner. Never publishes or mutates its inputs.

The caller must obtain and verify the actual catalog separately. This program
cannot make an existing app consume its output, validate a license, or prove the
availability of existing assets/mirrors. Output is a new file created once.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
from pathlib import Path

ID = re.compile(r'^[A-Za-z0-9_-]+$')
SHA = re.compile(r'^[0-9a-f]{64}$')


def load_docs(raw: bytes, label: str) -> list[dict]:
    try:
        docs = json.loads(raw.decode('utf-8'))
    except (ValueError, UnicodeDecodeError) as error:
        raise ValueError(f'{label}: invalid JSON') from error
    if not isinstance(docs, list) or not docs:
        raise ValueError(f'{label}: expected nonempty array')
    if not all(isinstance(doc, dict) for doc in docs):
        raise ValueError(f'{label}: invalid document')
    return docs


def identity(doc: dict) -> tuple[str, tuple[str, str]]:
    pack_id = doc.get('id')
    storage = doc.get('storage')
    if not isinstance(pack_id, str) or not ID.fullmatch(pack_id):
        raise ValueError('invalid pack id')
    if not isinstance(storage, dict):
        raise ValueError(f'{pack_id}: missing storage')
    backend, path = storage.get('backend'), storage.get('path')
    if not isinstance(backend, str) or not backend.strip():
        raise ValueError(f'{pack_id}: invalid storage backend')
    if not isinstance(path, str) or not path.strip():
        raise ValueError(f'{pack_id}: invalid storage path')
    return pack_id, (backend, path)


def plan(base_raw: bytes, expected_base_sha256: str, new_raw: bytes,
         packs_dir: Path) -> list[dict]:
    if not SHA.fullmatch(expected_base_sha256):
        raise ValueError('invalid expected base SHA-256')
    if hashlib.sha256(base_raw).hexdigest() != expected_base_sha256:
        raise ValueError('base catalog SHA-256 mismatch')
    base = load_docs(base_raw, 'base')
    additions = load_docs(new_raw, 'additions')
    ids: set[str] = set()
    locations: set[tuple[str, str]] = set()
    for doc in base + additions:
        pack_id, location = identity(doc)
        if pack_id in ids:
            raise ValueError(f'duplicate id: {pack_id}')
        if location in locations:
            raise ValueError(f'duplicate storage location: {pack_id}')
        ids.add(pack_id)
        locations.add(location)
    for doc in additions:
        pack_id = doc['id']
        declared = doc.get('fileSha256')
        if not isinstance(declared, str) or not SHA.fullmatch(declared):
            raise ValueError(f'{pack_id}: invalid file SHA-256')
        try:
            with (packs_dir / f'{pack_id}.i4upack').open('rb') as stream:
                actual = hashlib.file_digest(stream, 'sha256').hexdigest()
        except OSError as error:
            raise ValueError(f'{pack_id}: cannot read pack') from error
        if actual != declared:
            raise ValueError(f'{pack_id}: pack SHA-256 mismatch')
    return base + additions


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--base', type=Path, required=True)
    parser.add_argument('--expected-base-sha256', required=True)
    parser.add_argument('--additions', type=Path, required=True)
    parser.add_argument('--packs-dir', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True,
                        help='new file only; never an existing catalog')
    args = parser.parse_args()
    try:
        docs = plan(args.base.read_bytes(), args.expected_base_sha256,
                    args.additions.read_bytes(), args.packs_dir)
        with args.out.open('x', encoding='utf-8') as output:
            json.dump(docs, output, ensure_ascii=False, indent=2)
            output.write('\n')
    except (OSError, ValueError) as error:
        parser.exit(1, f'catalog plan failed: {error}\n')
    print(f'Offline candidate only: {len(docs)} docs → {args.out}')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())

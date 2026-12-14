#!/usr/bin/env python3
"""Offline fixture tests; no network, no release/catalog updates."""
import hashlib
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from plan_catalog_append import plan


class PlanCatalogAppendTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.addCleanup(self.tmp.cleanup)
        self.pack = b'fixture, not an Owner pack'
        (self.root / 'new.i4upack').write_bytes(self.pack)
        self.old = [{'id': 'old', 'storage': {'backend': 'https', 'path': 'old.i4upack'},
                     'fileSha256': 'f' * 64, 'stats': {'downloads': 123},
                     'arbitrary': {'preserve': [1, 2]}}]
        self.new = [{'id': 'new', 'storage': {'backend': 'https', 'path': 'new.i4upack'},
                     'fileSha256': hashlib.sha256(self.pack).hexdigest()}]
        self.base_raw = json.dumps(self.old).encode()
        self.base_sha = hashlib.sha256(self.base_raw).hexdigest()

    def check(self, additions=None, base_sha=None):
        return plan(self.base_raw, base_sha or self.base_sha,
                    json.dumps(additions if additions is not None else self.new).encode(),
                    self.root)

    def test_preserves_existing_docs_and_appends(self):
        result = self.check()
        self.assertEqual(result, self.old + self.new)
        self.assertEqual(result[0]['stats']['downloads'], 123)
        self.assertEqual(result[0]['arbitrary'], {'preserve': [1, 2]})

    def test_refuses_collisions_and_incorrect_hashes(self):
        with self.assertRaisesRegex(ValueError, 'duplicate id'):
            self.check([dict(self.new[0], id='old')])
        with self.assertRaisesRegex(ValueError, 'duplicate storage location'):
            self.check([dict(self.new[0], storage=self.old[0]['storage'])])
        with self.assertRaisesRegex(ValueError, 'pack SHA-256 mismatch'):
            self.check([dict(self.new[0], fileSha256='0' * 64)])
        with self.assertRaisesRegex(ValueError, 'base catalog SHA-256 mismatch'):
            self.check(base_sha='0' * 64)

    def test_cli_never_overwrites_existing_output_or_base(self):
        base = self.root / 'catalog.json'
        additions = self.root / 'new.json'
        base.write_bytes(self.base_raw)
        additions.write_text(json.dumps(self.new), encoding='utf-8')
        result = subprocess.run([
            sys.executable, str(Path(__file__).with_name('plan_catalog_append.py')),
            '--base', str(base), '--expected-base-sha256', self.base_sha,
            '--additions', str(additions), '--packs-dir', str(self.root),
            '--out', str(base),
        ], capture_output=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(base.read_bytes(), self.base_raw)
        candidate = self.root / 'candidate.json'
        result = subprocess.run([
            sys.executable, str(Path(__file__).with_name('plan_catalog_append.py')),
            '--base', str(base), '--expected-base-sha256', self.base_sha,
            '--additions', str(additions), '--packs-dir', str(self.root),
            '--out', str(candidate),
        ], capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(candidate.read_text()), self.old + self.new)
        self.assertEqual(base.read_bytes(), self.base_raw)
        again = subprocess.run([
            sys.executable, str(Path(__file__).with_name('plan_catalog_append.py')),
            '--base', str(base), '--expected-base-sha256', self.base_sha,
            '--additions', str(additions), '--packs-dir', str(self.root),
            '--out', str(candidate),
        ], capture_output=True)
        self.assertNotEqual(again.returncode, 0)
        self.assertEqual(json.loads(candidate.read_text()), self.old + self.new)


if __name__ == '__main__':
    unittest.main()

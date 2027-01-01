import hashlib
import tempfile
from pathlib import Path
import unittest

import verify_nano_manifest as v


class VerifyNanoManifestTest(unittest.TestCase):
    def setUp(self):
        self.expected = {'a.onnx': (hashlib.sha256(b'graph').hexdigest(), 5)}
        self.url = 'https://example.invalid/pinned/'
        self.row = f"{self.expected['a.onnx'][0]} a.onnx {self.url}a.onnx"

    def test_manifest(self):
        self.assertEqual(set(v.parse_manifest('# test\n' + self.row, self.expected, self.url)), {'a.onnx'})
        for invalid in ('', self.row + '\n' + self.row, self.row.replace('a.onnx', '../a.onnx'),
                        self.row.replace(self.url, 'https://example.invalid/other/'),
                        '0' * 64 + self.row[64:]):
            with self.subTest(value=invalid), self.assertRaises(ValueError):
                v.parse_manifest(invalid, self.expected, self.url)

    def test_files_and_blob(self):
        with tempfile.TemporaryDirectory() as tmp:
            d = Path(tmp)
            (d / 'a.onnx').write_bytes(b'graph')
            (d / 'config.json').write_bytes(b'{}')
            blob = hashlib.sha1(b'blob 2\0{}').hexdigest()
            v.verify_files(d, self.expected, blob, 2)
            (d / 'a.onnx').write_bytes(b'wrong')
            with self.assertRaisesRegex(ValueError, 'SHA-256 mismatch'):
                v.verify_files(d, self.expected, blob, 2)
            (d / 'a.onnx').write_bytes(b'graph')
            (d / 'config.json').write_bytes(b'[]')
            with self.assertRaisesRegex(ValueError, 'Git blob ID mismatch'):
                v.verify_files(d, self.expected, blob, 2)


if __name__ == '__main__':
    unittest.main()

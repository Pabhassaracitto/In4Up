"""Kiểm thử script vieneu_nano_verify.py bằng tệp tổng hợp (không phải model thật)."""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import vieneu_nano_verify as v  # noqa: E402


class VerifyNanoTest(unittest.TestCase):
    def _fake_manifest(self, d, payloads):
        manifest = []
        for name, data in payloads.items():
            with open(os.path.join(d, name), "wb") as f:
                f.write(data)
            manifest.append((name, len(data), v.sha256_of(os.path.join(d, name))))
        return manifest

    def test_khop_tat_ca(self):
        with tempfile.TemporaryDirectory() as d:
            m = self._fake_manifest(d, {"a.json": b"abc", "b.onnx": b"xyz"})
            rows = v.check_dir(d, m)
            self.assertEqual([r[1] for r in rows], ["OK", "OK"])

    def test_thieu_tep(self):
        with tempfile.TemporaryDirectory() as d:
            m = self._fake_manifest(d, {"a.json": b"abc"})
            m.append(("khong_co.onnx", 1, "0" * 64))
            rows = dict((r[0], r[1]) for r in v.check_dir(d, m))
            self.assertEqual(rows["khong_co.onnx"], "THIẾU")
            self.assertEqual(rows["a.json"], "OK")

    def test_sai_kich_thuoc(self):
        with tempfile.TemporaryDirectory() as d:
            m = self._fake_manifest(d, {"a.json": b"abc"})
            m = [(n, s + 1, h) for n, s, h in m]
            self.assertEqual(v.check_dir(d, m)[0][1], "SAI_KÍCH_THƯỚC")

    def test_sai_sha_cung_kich_thuoc(self):
        with tempfile.TemporaryDirectory() as d:
            m = self._fake_manifest(d, {"a.json": b"abc"})
            m = [(n, s, "0" * 64) for n, s, _ in m]
            self.assertEqual(v.check_dir(d, m)[0][1], "SAI_SHA")

    def test_manifest_du_7_tep(self):
        self.assertEqual(len(v.MANIFEST), 7)
        self.assertEqual(sum(s for _, s, _ in v.MANIFEST), 284154990)


if __name__ == "__main__":
    unittest.main()

import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import types
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('nano_spike', Path(__file__).with_name('spike.py'))
spike = importlib.util.module_from_spec(spec)
spec.loader.exec_module(spike)


class SpikeTest(unittest.TestCase):
    def test_missing_model_fails_before_engine(self):
        with tempfile.TemporaryDirectory() as d:
            with self.assertRaisesRegex(ValueError, 'Thiếu hoặc rỗng'):
                spike.check_model(Path(d))

    def test_mock_engine_reports_real_parameters(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            model = root / 'model'
            model.mkdir()
            for name in spike.REQUIRED:
                (model / name).write_bytes(b'fixture')
            catalog = root / 'catalog.json'
            catalog.write_text('{}')
            calls = []
            class FakeEngine:
                sample_rate = 24000
                def __init__(self, **kwargs): calls.append(kwargs)
                def list_preset_voices(self): return [('Adam', 'Adam')]
                def infer(self, text, **kwargs):
                    calls.append((text, kwargs))
                    return [0.0] * 24000
                def close(self): calls.append('closed')
            package = types.ModuleType('vieneu')
            module = types.ModuleType('vieneu.v3nano')
            module.V3NanoVieNeuTTS = FakeEngine
            sf = types.ModuleType('soundfile')
            sf.write = lambda path, samples, rate, subtype: Path(path).write_bytes(b'wav fixture')
            with patch.object(spike, 'check_source', return_value=catalog), patch.dict(sys.modules, {'vieneu': package, 'vieneu.v3nano': module, 'soundfile': sf}):
                result = spike.run(root, model, root / 'sample.wav', 'Xin chào', 'Adam')
            self.assertEqual(result['audio_seconds'], 1.0)
            self.assertEqual(result['sample_rate'], 24000)
            self.assertEqual(calls[1][1]['steps'], 16)
            self.assertEqual(calls[-1], 'closed')
            self.assertEqual(json.loads((root / 'sample.json').read_text())['platform'], 'host (not Android)')
            with patch.object(spike, 'check_source', return_value=catalog):
                with self.assertRaisesRegex(ValueError, 'đã tồn tại'):
                    spike.run(root, model, root / 'sample.wav', 'Xin chào', 'Adam')

    def test_invalid_text_or_steps_fails(self):
        with self.assertRaises(ValueError):
            spike.run(Path('.'), Path('.'), Path('out.wav'), ' ', 'Adam')
        with self.assertRaises(ValueError):
            spike.run(Path('.'), Path('.'), Path('out.wav'), 'xin chào', 'Adam', steps=12)


if __name__ == '__main__': unittest.main()

#!/usr/bin/env python3
"""Local-only VieNeu Nano host spike. Not the Android/app integration."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import time

UPSTREAM_REV = '63aead5deb7b21c1301c6e4dcd6be1edf19a1bbb'
REQUIRED = ('text_encoder.onnx', 'duration_predictor.onnx',
            'vector_estimator.onnx', 'codec_decoder.onnx', 'config.json', 'constants.npz')


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(block)
    return digest.hexdigest()


def check_source(source: Path) -> Path:
    source = source.resolve(strict=True)
    try:
        result = subprocess.run(['git', '-C', str(source), 'rev-parse', 'HEAD'],
                                check=True, capture_output=True, text=True)
        root = subprocess.run(['git', '-C', str(source), 'rev-parse', '--show-toplevel'],
                              check=True, capture_output=True, text=True)
        dirty = subprocess.run(['git', '-C', str(source), 'status', '--porcelain',
                                '--untracked-files=no'], check=True, capture_output=True, text=True)
    except (OSError, subprocess.CalledProcessError) as exc:
        raise ValueError('Nguồn VieNeu phải là checkout Git đã ghim.') from exc
    if Path(root.stdout.strip()).resolve() != source or result.stdout.strip() != UPSTREAM_REV or dirty.stdout.strip():
        raise ValueError('Nguồn VieNeu phải sạch và đúng revision ' + UPSTREAM_REV)
    catalog = source / 'src/vieneu/assets/voices_v3_nano.json'
    if not catalog.is_file():
        raise ValueError('Nguồn thiếu catalog Nano.')
    return catalog


def check_model(model_dir: Path) -> dict[str, str]:
    result = {}
    for name in REQUIRED:
        path = model_dir / name
        if not path.is_file() or path.stat().st_size == 0:
            raise ValueError(f'Thiếu hoặc rỗng: {path}')
        result[name] = sha256_file(path)
    return result


def run(source: Path, model_dir: Path, output: Path, text: str, voice: str,
        steps: int = 16, sway: float = 0.0) -> dict:
    if not text.strip() or not voice.strip() or steps not in (8, 16) or not math.isfinite(sway):
        raise ValueError('Cần văn bản, giọng và steps 8 hoặc 16.')
    catalog = check_source(source)
    model_dir = model_dir.resolve(strict=True)
    hashes = check_model(model_dir)
    if output.exists() or output.with_suffix('.json').exists():
        raise ValueError('Đầu ra WAV hoặc JSON đã tồn tại; chọn đường dẫn khác.')
    # No network fetch from upstream: local_dir is mandatory and HF is offline.
    os.environ['HF_HUB_OFFLINE'] = '1'
    os.environ['TRANSFORMERS_OFFLINE'] = '1'
    sys.path.insert(0, str(source.resolve() / 'src'))
    from vieneu.v3nano import V3NanoVieNeuTTS
    import soundfile as sf

    start = time.perf_counter()
    tts = V3NanoVieNeuTTS(onnx_dir=str(model_dir), steps=steps, cfg=3.0)
    load_sec = time.perf_counter() - start
    try:
        voices = [item[1] for item in tts.list_preset_voices()]
        if voice not in voices:
            raise ValueError(f'Không có giọng {voice!r} trong catalog đã ghim.')
        start = time.perf_counter()
        samples = tts.infer(text, voice=voice, steps=steps, cfg=3.0, sway=sway,
                            apply_watermark=False)
        synth_sec = time.perf_counter() - start
        if tts.sample_rate != 24000 or len(samples) == 0:
            raise ValueError('Âm thanh rỗng hoặc sample rate khác 24 kHz.')
        output.parent.mkdir(parents=True, exist_ok=True)
        sf.write(str(output), samples, tts.sample_rate, subtype='PCM_16')
        duration = len(samples) / tts.sample_rate
        report = {'upstream_revision': UPSTREAM_REV, 'model_sha256': hashes,
                  'catalog_sha256': sha256_file(catalog), 'voice': voice,
                  'steps': steps, 'cfg': 3.0, 'sway': sway,
                  'sample_rate': tts.sample_rate, 'samples': len(samples),
                  'load_seconds': load_sec, 'synthesis_seconds': synth_sec,
                  'audio_seconds': duration, 'rtf': synth_sec / duration,
                  'wav_sha256': sha256_file(output), 'platform': 'host (not Android)'}
        output.with_suffix('.json').write_text(json.dumps(report, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
        return report
    finally:
        tts.close()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', required=True, type=Path, help='Checkout VieNeu-TTS đã ghim')
    parser.add_argument('--model-dir', required=True, type=Path, help='Thư mục graph/config/constants đã có sẵn')
    parser.add_argument('--output', required=True, type=Path, help='Đường dẫn WAV mới')
    parser.add_argument('--text', required=True)
    parser.add_argument('--voice', default='Adam')
    parser.add_argument('--steps', type=int, choices=(8, 16), default=16)
    parser.add_argument('--sway', type=float, default=0.0)
    args = parser.parse_args()
    if args.output.suffix.lower() != '.wav':
        parser.error('Đầu ra phải là .wav')
    try:
        report = run(args.source, args.model_dir, args.output, args.text, args.voice, args.steps, args.sway)
    except (ValueError, OSError, ImportError, RuntimeError) as exc:
        print(f'Không chạy được Nano: {exc}', file=sys.stderr)
        return 1
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())

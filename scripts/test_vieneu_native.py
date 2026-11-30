#!/usr/bin/env python3
"""Compile/run VieNeu's actual wrapper with a recording C API backend.

Requires g++, and `git submodule update --init --depth 1 third_party/audio.cpp`.
No GGUF, GPU, Python TTS runtime or model download is used. This checks the
native request contract, NOT the sound of a real device/model.
"""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="in4up_vieneu_test_") as tmp:
    work = Path(tmp)
    (work / "vieneu_model_spec.inc").write_text(
        'namespace in4up_vieneu_spec { constexpr bool kEmbedded = false; '
        'constexpr const char * kJson = ""; }\n'
    )
    binary = work / "vieneu_request_test"
    subprocess.run([
        "g++", "-std=c++17", "-O1", "-ffunction-sections", "-fdata-sections",
        f"-I{ROOT / 'third_party/audio.cpp/include'}", f"-I{work}",
        str(ROOT / "test/tts/native/vieneu_request_test.cpp"),
        "-Wl,--gc-sections", "-o", str(binary),
    ], check=True)
    subprocess.run([str(binary), str(work / "voice")], check=True)

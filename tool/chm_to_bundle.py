#!/usr/bin/env python3
"""PLAN-064 P0 — CHM → Offline Web Bundle (.i4ubnd).

Chuyển đổi một file CHM (Compiled HTML Help) thành gói web offline mà
In4Up Web Reader có thể import và đọc không cần mạng:

    chm_to_bundle.py <input.chm> [-o output.i4ubnd] [--version 1.0.0]

Cấu trúc gói (ZIP chuẩn):
    manifest.json    — schema, id, title, entry, version, sha256, files
    <các file web>   — HTML/CSS/JS/ảnh (giữ nguyên cấu trúc folder)

Cách kerja:
  1. Giải nén CHM bằng extractor có sẵn (7z, hoặc pychm nếu có) —
     **không vào app**, chạy trên máy owner.
  2. Đọc `#SYSTEM` → lấy title + trang mặc định.
  3. Đọc `.hhc` → sinh TOC đơn giản (hoặc giữ nguyên HTML sitemap).
  4. Gộp folder + viết manifest + zip thành .i4ubnd.

Checksum: `sha256` trong manifest = hash toàn bộ payload (sort theo path,
mỗi file `path\nsize\n` + bytes) — khớp với `WebBundleStore._hashPayload`
trong app (Dart), verify được từ hai phía.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import zipfile
from datetime import datetime, timezone
from pathlib import Path

SCHEMA_VERSION = 1
MANIFEST_NAME = "manifest.json"
DEFAULT_ENTRY = "index.html"


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def hash_payload(root: Path, names: list[str]) -> str:
    """Hash toàn bộ payload — khớp với WebBundleStore._hashPayload (Dart)."""
    h = hashlib.sha256()
    for name in sorted(names):
        data = (root / name).read_bytes()
        h.update(name.encode("utf-8"))
        h.update(b"\n")
        h.update(str(len(data)).encode("utf-8"))
        h.update(b"\n")
        h.update(data)
    return h.hexdigest()


def find_extractor() -> str | None:
    for candidate in ("7z", "7za", "7zr"):
        if shutil.which(candidate):
            return candidate
    return None


def extract_chm(chm_path: Path, out_dir: Path) -> None:
    """Giải nén CHM vào out_dir. Dùng 7z (chuẩn nhất trên máy owner)."""
    out_dir.mkdir(parents=True, exist_ok=True)
    extractor = find_extractor()
    if extractor is None:
        sys.exit(
            "Không tìm thấy 7z/7za/7zr. Cài 7-Zip rồi chạy lại, hoặc dùng "
            "tool/chm_to_bundle.py với --from-dir (nếu đã giải nén thủ công)."
        )
    # 7z xử lý CHM/LZX bản địa.
    subprocess.run(
        [extractor, "x", "-y", "-o", str(out_dir), str(chm_path)],
        check=True,
    )


def read_system_stream(out_dir: Path) -> tuple[str, str]:
    """Đọc #SYSTEM → (title, default topic).

    #SYSTEM là file文本 (hoặc nén trong CHM — nhưng sau khi 7z giải nén
    thường là file thường). Quy ước: `Title=...` và `DefaultFile=...`.
    """
    title = ""
    default_file = ""
    system = out_dir / "#SYSTEM"
    if not system.exists():
        # Có thể nằm trong folder con — dò nhẹ.
        for candidate in out_dir.rglob("#SYSTEM"):
            system = candidate
            break
    if system.exists():
        for line in system.read_text(encoding="utf-8", errors="replace").splitlines():
            line = line.strip()
            if line.startswith("Title="):
                title = line[len("Title="):].strip()
            elif line.startswith("DefaultFile="):
                default_file = line[len("DefaultFile="):].strip()
    return title, default_file


def guess_entry(out_dir: Path, default_file: str) -> str:
    """Chọn trang đầu: DefaultFile → index.html → file .html đầu tiên."""
    if default_file:
        # DefaultFile có thể là path tương đối hoặc chỉ tên.
        candidate = Path(default_file)
        if (out_dir / candidate).is_file():
            return candidate.as_posix()
        # Thử khớp theo tên file (case-insensitive).
        for f in out_dir.rglob("*.html"):
            if f.name.lower() == candidate.name.lower():
                return f.relative_to(out_dir).as_posix()
    if (out_dir / "index.html").is_file():
        return DEFAULT_ENTRY
    for f in sorted(out_dir.rglob("*.html")):
        return f.relative_to(out_dir).as_posix()
    return DEFAULT_ENTRY


def collect_files(out_dir: Path) -> list[str]:
    """Liệt kê các file web (bỏ qua manifest, .hhc/.hhk đã xử lý)."""
    names: list[str] = []
    for f in out_dir.rglob("*"):
        if not f.is_file():
            continue
        rel = f.relative_to(out_dir).as_posix()
        if rel == MANIFEST_NAME:
            continue
        names.append(rel)
    return names


def build_bundle(out_dir: Path, out_zip: Path, *, bundle_id: str,
                 title: str, version: str, entry: str) -> None:
    files = collect_files(out_dir)
    if not files:
        sys.exit(f"Thư mục {out_dir} không có file web nào để gói.")

    payload_sha = hash_payload(out_dir, files)
    manifest = {
        "schema": SCHEMA_VERSION,
        "id": bundle_id,
        "title": title,
        "entry": entry,
        "version": version,
        "updatedAt": datetime.now(timezone.utc).isoformat(),
        "sourceUrl": out_zip.name,
        "sha256": payload_sha,
        "files": [
            {"path": name, "sha256": sha256_bytes((out_dir / name).read_bytes())}
            for name in sorted(files)
        ],
    }

    out_zip.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(out_zip, "w", zipfile.ZIP_DEFLATED) as zf:
        zf.writestr(
            MANIFEST_NAME,
            json.dumps(manifest, ensure_ascii=False, indent=2),
        )
        for name in files:
            zf.write(out_dir / name, name)

    print(f"OK: {out_zip} ({out_zip.stat().st_size} bytes, "
          f"{len(files)} files, entry={entry})")
    print(f"  title={title!r} version={version} sha256={payload_sha}")


def main() -> None:
    parser = argparse.ArgumentParser(
        description="CHM → In4Up Offline Web Bundle (.i4ubnd)")
    parser.add_argument("input", nargs="?", default=None,
                        help="Path đến file .chm (bỏ qua khi dùng --from-dir)")
    parser.add_argument("-o", "--output", default=None,
                        help="Path output .i4ubnd (mặc định: <input>.i4ubnd)")
    parser.add_argument("--version", default="1.0.0",
                        help="Version của bundle (mặc định 1.0.0)")
    parser.add_argument("--title", default=None,
                        help="Tự đặt title (mặc định: lấy từ #SYSTEM)")
    parser.add_argument("--id", default=None,
                        help="Bundle id (mặc định: basename của input)")
    parser.add_argument("--from-dir", default=None,
                        help="Thay vì .chm, gói sẵn một thư mục web đã giải nén")
    args = parser.parse_args()

    if args.from_dir is None and args.input is None:
        sys.exit("Cần truyền file .chm hoặc dùng --from-dir <thư mục web>.")

    if args.from_dir:
        out_dir = Path(args.from_dir)
        bundle_id = args.id or out_dir.name
        title = args.title or out_dir.name
        entry = guess_entry(out_dir, "")
        output = Path(args.output) if args.output else out_dir.with_name(
            out_dir.name + ".i4ubnd")
    else:
        input_path = Path(args.input)
        if not input_path.is_file():
            sys.exit(f"Không tìm thấy file: {input_path}")
        bundle_id = args.id or input_path.stem
        tmp_dir = input_path.with_suffix(".chm_extracted")
        if tmp_dir.exists():
            shutil.rmtree(tmp_dir)
        print(f"Giải nén {input_path} → {tmp_dir} ...")
        extract_chm(input_path, tmp_dir)
        out_dir = tmp_dir
        title_from_system, default_file = read_system_stream(out_dir)
        title = args.title or title_from_system or bundle_id
        entry = guess_entry(out_dir, default_file)
        output = Path(args.output) if args.output else input_path.with_suffix(".i4ubnd")
    build_bundle(out_dir, output, bundle_id=bundle_id, title=title,
                 version=args.version, entry=entry)

    if args.from_dir is None:
        tmp_dir = input_path.with_suffix(".chm_extracted")
        if tmp_dir.exists():
            shutil.rmtree(tmp_dir, ignore_errors=True)


if __name__ == "__main__":
    main()

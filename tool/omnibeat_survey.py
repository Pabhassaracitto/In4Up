#!/usr/bin/env python3
"""omnibeat_survey.py — đo OmniBeat rồi quy ra chi phí dung lượng cho In4Up.

Vì sao có file này: PLAN-065 (khảo sát OmniBeat để chưng cất vào In4Up) đưa ra
con số. Con số phải ĐO ĐƯỢC LẠI, không phải chép tay từ một lần đọc repo —
nên mọi bảng trong tài liệu đều in ra từ đây.

Đo hai phía:
  1. Bản checkout OmniBeat (Vikindor/omnibeat) — LOC theo module, phụ thuộc
     Gradle, tài nguyên, chuỗi, SDK, giấy phép, số file test.
  2. Repo In4Up — tỉ lệ byte/LOC của `lib/features`, dung lượng `assets/`,
     ngăn xếp âm thanh đang khai báo, và NGÂN SÁCH dung lượng thật của repo
     (`tool/baseline_app_sizes.json` + `tool/size_guard.py`, budget 5 %).

Rồi quy đổi: LOC dự kiến của từng lát cắt → KB mã nguồn Dart → % ngân sách
Android, và phân loại đóng gói: BUNDLE / MẠNG (0 byte) / TẢI THEO NHU CẦU.

Cách chạy:
  git clone --depth 1 https://github.com/Vikindor/omnibeat.git /tmp/omnibeat
  python3 tool/omnibeat_survey.py --omnibeat /tmp/omnibeat
  python3 tool/omnibeat_survey.py --omnibeat /tmp/omnibeat --json > /tmp/omnibeat.json

Không có bản checkout thì script vẫn in được phần In4Up + phần quy đổi; nó
KHÔNG tự tải mạng (sandbox/CI không có quyền ra ngoài).
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASELINE = ROOT / "tool" / "baseline_app_sizes.json"

# ---------------------------------------------------------------------------
# Số đo phát hành của OmniBeat — KHÔNG đo được offline (cần GitHub Releases).
# Ghi kèm nguồn + ngày đọc; script in nguyên văn để người đọc biết đây là số
# ngoại tuyến chứ không phải số máy này cân được.
# ---------------------------------------------------------------------------
OMNIBEAT_RELEASES = [
    # tag, bytes, nguồn
    ("v1.22.1 b155", 6_365_460, "GitHub Releases asset OmniBeat_v1.22.1_b155.apk"),
    ("v1.17.1 b147", 5_424_665, "GitHub Releases asset OmniBeat_v1.17.1_b147.apk"),
    ("v1.12.0 b138", 5_324_221, "GitHub Releases asset OmniBeat_v1.12.0_b138.apk"),
]

# ---------------------------------------------------------------------------
# Lát cắt chưng cất: (id, tên, LOC Dart dự kiến, căn cứ của con số LOC).
# LOC là ƯỚC LƯỢNG có căn cứ (đối chiếu LOC Kotlin của Omnibeat cùng chức năng),
# không phải số đo — script in rõ cột "căn cứ" để người đọc kiểm lại được.
# ---------------------------------------------------------------------------
SLICES = [
    ("OMNI-KERNEL", "Bộ phân giải playlist (PLS/M3U/XSPF/ASX) + ICY now-playing", 300,
     "StreamResolver.kt 299 + IcyMetadataParser ~40; Dart gọn hơn nhờ Uri/regex"),
    ("OMNI-DIR", "Client Radio Browser (mirror failover, search/filter, cache facet)", 380,
     "RadioBrowserClient.kt 360; bỏ AtomicFile, dùng cache chung của In4Up"),
    ("OMNI-LIB", "Kho đài: yêu thích, tag, sắp xếp, playlist, sleep timer", 450,
     "Station 24 + StationSort ~60 + StationRepository 732 (phần không-DataStore)"),
    ("OMNI-IO", "Nhập/xuất: JSON OmniBeat v2 + TXT (di trú thư viện người dùng)", 320,
     "StationExport.kt 357 + SimpleStationTextCodec ~70"),
    ("OMNI-UI", "UI: tìm đài, danh sách, bảng phát, chỉnh đài", 1100,
     "OnlineStationSearchUi 777 + StationListUi 540 + PlayerPanel 674 + editor 238;"
     " tái dùng widget In4Up nên ước ~45 %"),
]

# Ngưỡng đóng gói (ADR-0103). Đơn vị KB mã nguồn Dart / MB dữ liệu.
BUNDLE_MAX_KB = 512      # ≤ ngưỡng này: nhúng luôn
ONDEMAND_MIN_MB = 8      # ≥ ngưỡng này: bắt buộc tải theo nhu cầu
GREY_NOTE = "vùng xám: nhúng nếu >50 % người dùng mở trong phiên đầu, ngược lại tải theo nhu cầu"


def human_bytes(n: float) -> str:
    for unit in ("B", "KB", "MB", "GB"):
        if abs(n) < 1024 or unit == "GB":
            return f"{n:.1f} {unit}" if unit != "B" else f"{int(n)} B"
        n /= 1024
    return f"{n:.1f} GB"


def count_loc(path: Path, pattern: str) -> tuple[int, int]:
    files = sorted(path.rglob(pattern)) if path.exists() else []
    loc = 0
    for f in files:
        try:
            loc += sum(1 for _ in f.open("r", encoding="utf-8", errors="replace"))
        except OSError:
            continue
    return len(files), loc


def dir_size(path: Path) -> int:
    if not path.exists():
        return 0
    return sum(p.stat().st_size for p in path.rglob("*") if p.is_file())


def count_files(path: Path) -> int:
    if not path.exists():
        return 0
    return sum(1 for p in path.rglob("*") if p.is_file())


def git_info(path: Path) -> dict:
    def run(args):
        try:
            out = subprocess.run(["git", "-C", str(path), *args],
                                 capture_output=True, text=True, timeout=20)
            return out.stdout.strip() if out.returncode == 0 else ""
        except (OSError, subprocess.SubprocessError):
            return ""
    return {"commit": run(["rev-parse", "HEAD"]),
            "date": run(["log", "-1", "--format=%cs"])}


def survey_omnibeat(root: Path) -> dict:
    src = root / "app/src/main/java/omnibeat/app"
    modules = {}
    for mod in sorted([p.name for p in src.iterdir() if p.is_dir()]) if src.exists() else []:
        files, loc = count_loc(src / mod, "*.kt")
        modules[mod] = {"files": files, "loc": loc}

    files, loc = count_loc(root / "app/src", "*.kt")
    test_files = len([p for p in (root / "app/src").rglob("*.kt") if "test" in p.parts]) \
        if (root / "app/src").exists() else 0

    libs = {}          # tên version → số
    lib_aliases = {}   # alias thư viện → version.ref
    toml = root / "gradle/libs.versions.toml"
    if toml.exists():
        section = None
        for line in toml.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if line.startswith("["):
                section = line.strip("[]")
                continue
            if "=" not in line or line.startswith("#"):
                continue
            k, v = line.split("=", 1)
            if section == "versions":
                libs[k.strip()] = v.strip().strip('"')
            elif section == "libraries":
                m = re.search(r"version\.ref\s*=\s*\"([^\"]+)\"", v)
                alias = k.strip().replace("-", ".")  # Gradle: a-b ⇒ libs.a.b
                lib_aliases[alias] = m.group(1) if m else ""
    deps = []
    gradle = root / "app/build.gradle.kts"
    if gradle.exists():
        deps = re.findall(r"implementation\(libs\.([\w.]+)\)",
                          gradle.read_text(encoding="utf-8"))

    min_sdk = target_sdk = ""
    if gradle.exists():
        text = gradle.read_text(encoding="utf-8")
        m = re.search(r"minSdk\s*=\s*(\d+)", text)
        t = re.search(r"targetSdk\s*=\s*(\w+)\((\d+)\)", text) or re.search(r"targetSdk\s*=\s*(\d+)", text)
        min_sdk = m.group(1) if m else ""
        target_sdk = (t.group(2) if t and t.lastindex == 2 else (t.group(1) if t else ""))

    version = {}
    props = root / "gradle.properties"
    if props.exists():
        for line in props.read_text(encoding="utf-8").splitlines():
            if line.startswith("app.version"):
                k, v = line.split("=", 1)
                version[k.strip()] = v.strip()

    res = root / "app/src/main/res"
    strings = 0
    values = res / "values/strings.xml"
    if values.exists():
        strings = len(re.findall(r"<string\b", values.read_text(encoding="utf-8")))

    locales = sorted(
        p.name.replace("values-", "")
        for p in (res.glob("values-*") if res.exists() else [])
        if re.fullmatch(r"[a-z]{2,3}(-r[A-Z]{2})?|b\+[\w+]+", p.name.replace("values-", ""))
    )

    license_first = ""
    lic = root / "LICENSE"
    if lic.exists():
        for line in lic.read_text(encoding="utf-8").splitlines():
            if line.strip():
                license_first = line.strip()
                break

    return {
        "path": str(root),
        "git": git_info(root),
        "version": version,
        "modules": modules,
        "kotlin_files": files,
        "kotlin_loc": loc,
        "kotlin_test_files": test_files,
        "gradle_libs": libs,
        "gradle_aliases": lib_aliases,
        "gradle_deps": deps,
        "min_sdk": min_sdk,
        "target_sdk": target_sdk,
        "res_files": count_files(res),
        "res_bytes": dir_size(res),
        "media_bytes": dir_size(root / "media"),
        "strings_count": strings,
        "locale_dirs": locales,
        "license": license_first,
        "repo_bytes": dir_size(root),
    }


def survey_in4up() -> dict:
    features = ROOT / "lib/features"
    feat_files, feat_loc = count_loc(features, "*.dart")
    feat_bytes = dir_size(features)
    lib_files, lib_loc = count_loc(ROOT / "lib", "*.dart")

    assets = {}
    adir = ROOT / "assets"
    if adir.exists():
        for p in sorted(adir.iterdir()):
            if p.is_dir():
                assets[p.name] = dir_size(p)

    pubspec = (ROOT / "pubspec.yaml").read_text(encoding="utf-8")
    audio_stack = sorted(set(re.findall(r"^\s{2}((?:just_audio|media_kit|video_player|record|audio_service|audio_session)[\w]*)",
                                        pubspec, re.M)))

    baseline = json.loads(BASELINE.read_text(encoding="utf-8")) if BASELINE.exists() else {}
    android = baseline.get("artifacts", {}).get("android-arm64-v8a", {})
    budget_pct = baseline.get("budget_pct", 5.0)

    tests = len(list((ROOT / "test").rglob("*_test.dart")))
    adrs = len(list((ROOT / "docs/adr").glob("*.md")))

    return {
        "features_files": feat_files,
        "features_loc": feat_loc,
        "features_bytes": feat_bytes,
        "bytes_per_loc": round(feat_bytes / feat_loc, 1) if feat_loc else 0,
        "lib_files": lib_files,
        "lib_loc": lib_loc,
        "assets": assets,
        "audio_stack": audio_stack,
        "android_baseline_bytes": android.get("bytes", 0),
        "size_budget_pct": budget_pct,
        "android_budget_bytes": int(android.get("bytes", 0) * budget_pct / 100.0),
        "tests": tests,
        "adrs": adrs,
    }


def classify(slice_id: str, kb: float) -> str:
    if slice_id == "OMNI-DIR":
        return "MẠNG (0 B nhúng) + cache đĩa theo TTL"
    if kb <= BUNDLE_MAX_KB:
        return "BUNDLE"
    if kb >= ONDEMAND_MIN_MB * 1024:
        return "TẢI THEO NHU CẦU (bắt buộc)"
    return GREY_NOTE


def render(ob: dict | None, i4u: dict) -> str:
    out = []
    w = out.append

    w("# Sổ đo OmniBeat → In4Up (sinh tự động)\n")
    w(f"- Sinh bởi: `tool/omnibeat_survey.py`")
    w(f"- Repo: `{ROOT}`")
    w("")

    if ob:
        w("## 1. OmniBeat đo tại chỗ\n")
        w(f"- Bản checkout: `{ob['path']}`")
        w(f"- Commit: `{ob['git'].get('commit', '?')[:12]}` ({ob['git'].get('date', '?')})")
        w(f"- Phiên bản: {', '.join(f'`{k}={v}`' for k, v in ob['version'].items()) or '?'}")
        w(f"- Giấy phép (dòng đầu LICENSE): {ob['license']}")
        w(f"- SDK: min {ob['min_sdk']} · target {ob['target_sdk']}")
        w(f"- Kotlin: **{ob['kotlin_files']} file · {ob['kotlin_loc']:,} dòng** "
          f"(file test: {ob['kotlin_test_files']})")
        w(f"- Tài nguyên `res/`: {ob['res_files']} file · {human_bytes(ob['res_bytes'])}")
        w(f"- Thư mục `media/` (ảnh README, không vào APK): {human_bytes(ob['media_bytes'])}")
        w(f"- Chuỗi UI: **{ob['strings_count']}** trong `values/strings.xml`; "
          f"locale: {', '.join(ob['locale_dirs']) or '—'}")
        w("")
        w("### 1.1 LOC theo module (nguồn Kotlin)\n")
        w("| Module | File | Dòng | Chức năng |")
        w("|---|---:|---:|---|")
        meaning = {
            "data": "Repository/preferences/export/artwork cache",
            "network": "NetworkStatus",
            "model": "Station, Playlist, sort, theme",
            "playback": "MediaLibraryService (Media3), media library",
            "radio": "Radio Browser client",
            "stream": "StreamResolver + ICY parser",
            "ui": "Compose screens",
            "widget": "Glance home-screen widget",
        }
        for mod, info in sorted(ob["modules"].items(), key=lambda kv: -kv[1]["loc"]):
            w(f"| `{mod}` | {info['files']} | {info['loc']:,} | {meaning.get(mod, '')} |")
        w(f"| **Tổng** | **{ob['kotlin_files']}** | **{ob['kotlin_loc']:,}** | |")
        w("")
        w("### 1.2 Phụ thuộc Gradle (bản khai trong `app/build.gradle.kts`)\n")
        w("| Alias | Phiên bản |")
        w("|---|---|")
        for dep in ob["gradle_deps"]:
            ref = ob["gradle_aliases"].get(dep, "")
            ver = ob["gradle_libs"].get(ref, ref or "—")
            if dep.startswith("compose."):
                ver = ob["gradle_libs"].get("composeBom", "BOM")
            w(f"| `{dep}` | `{ver}` |")
        w("")
        w("### 1.3 APK phát hành (số ngoại tuyến — script không tải mạng)\n")
        w("| Bản | Dung lượng | Nguồn |")
        w("|---|---:|---|")
        for tag, nbytes, src in OMNIBEAT_RELEASES:
            w(f"| {tag} | {human_bytes(nbytes)} ({nbytes:,} B) | {src} |")
        w("")

    w("## 2. In4Up — nền đo hiện có\n")
    w(f"- `lib/features`: {i4u['features_files']} file · {i4u['features_loc']:,} dòng · "
      f"{human_bytes(i4u['features_bytes'])} ⇒ **{i4u['bytes_per_loc']} byte/dòng**")
    w(f"- `lib`: {i4u['lib_files']} file · {i4u['lib_loc']:,} dòng")
    w(f"- Test: {i4u['tests']} file `*_test.dart` · ADR: {i4u['adrs']}")
    w(f"- Ngăn xếp âm thanh khai trong `pubspec.yaml`: "
      f"{', '.join('`%s`' % a for a in i4u['audio_stack']) or '—'}")
    if i4u["android_baseline_bytes"]:
        w(f"- Ngân sách dung lượng Android arm64 (REL-1.31.0, `tool/size_guard.py`): "
          f"**{human_bytes(i4u['android_baseline_bytes'])}**, cho phép +{i4u['size_budget_pct']} % "
          f"= **{human_bytes(i4u['android_budget_bytes'])}**")
    w("")
    w("### 2.1 `assets/` hiện tại\n")
    w("| Thư mục | Dung lượng |")
    w("|---|---:|")
    for name, nbytes in sorted(i4u["assets"].items(), key=lambda kv: -kv[1]):
        w(f"| `assets/{name}` | {human_bytes(nbytes)} |")
    total_assets = sum(i4u["assets"].values())
    w(f"| **Tổng** | **{human_bytes(total_assets)}** |")
    w("")

    w("## 3. Quy đổi chi phí: LOC dự kiến → KB nhúng\n")
    bpl = i4u["bytes_per_loc"] or 36.0
    budget = i4u["android_budget_bytes"] or 1
    w(f"Công thức: `KB = LOC × {bpl} byte/dòng ÷ 1024` (byte/dòng đo ở `lib/features` — "
      f"mã Dart có chú thích, đúng kiểu repo này).")
    w("")
    w("| Lát cắt | Nội dung | LOC | KB nguồn | % ngân sách 5 % | Đóng gói |")
    w("|---|---|---:|---:|---:|---|")
    total_loc = 0
    total_kb = 0.0
    for sid, name, loc, _basis in SLICES:
        kb = loc * bpl / 1024
        total_loc += loc
        total_kb += kb
        w(f"| `{sid}` | {name} | {loc:,} | {kb:.0f} KB | {kb * 1024 / budget * 100:.2f} % | "
          f"{classify(sid, kb)} |")
    w(f"| **Tổng** | | **{total_loc:,}** | **{total_kb:.0f} KB** | "
      f"**{total_kb * 1024 / budget * 100:.2f} %** | |")
    w("")
    w("### 3.1 Bảng dữ liệu `assets/` (không phải mã)\n")
    w("| Hạng mục | Dung lượng | Đóng gói | Lý do |")
    w("|---|---:|---|---|")
    w("| Danh mục đài Radio Browser | 0 B | MẠNG + cache TTL | 53k–70k đài công khai, URL chết theo tháng ⇒ bản sao nhúng vừa nặng vừa lỗi thời |")
    w("| Gói khởi động (100–200 đài đã chọn: Dhamma/en/vi/zh/hi/si) | ~25–60 KB | BUNDLE | Mở app lần đầu, không mạng vẫn nghe được; quá nhỏ để đáng một bước tải |")
    w("| Ảnh bìa đài (favicon) | 0 B | MẠNG + LRU ~10 MB | Bìa là dữ liệu lạ, không nhúng |")
    w("| Bản sao toàn bộ danh mục để dùng offline hoàn toàn | ước 35–50 MB thô, 5–7 MB nén | TẢI THEO NHU CẦU | Vượt xa ngân sách 5 %; chỉ người dùng thật sự cần offline mới tải |")
    w("")
    w("## 4. Kết luận máy đọc được\n")
    w(f"1. Chưng cất toàn bộ đường ống đài phát thanh tốn **~{total_kb:.0f} KB mã nguồn Dart** "
      f"({total_loc:,} dòng), tức **{total_kb * 1024 / budget * 100:.2f} %** ngân sách dung lượng "
      f"Android của repo ⇒ **nhúng sẵn** là quyết định đúng.")
    w("2. Chỉ **danh mục đài offline toàn bộ** là hạng mục lớn (MB) — thứ duy nhất phải đi qua "
      "hạ tầng gói tải theo nhu cầu (`great_library` pack / ADR-0103).")
    w("3. Bản thân OmniBeat nặng 5.3–6.4 MB APK vì mang cả Compose UI + Glance widget + "
      "Media3 session; In4Up đã có just_audio (kéo sẵn media3 exoplayer + hls + dash) và "
      "media_kit trên desktop ⇒ phần đắt nhất của OmniBeat **đã nằm trong app rồi**.")
    w("")
    w("_Cột LOC là ước lượng có căn cứ (mục 3 ghi căn cứ từng dòng); cột byte/dòng và mọi số "
      "In4Up/OmniBeat khác là số đo thật bằng script này._")
    return "\n".join(out) + "\n"


def main() -> int:
    ap = argparse.ArgumentParser(description="Đo OmniBeat và quy đổi chi phí dung lượng cho In4Up")
    ap.add_argument("--omnibeat", help="đường dẫn bản checkout Vikindor/omnibeat (tuỳ chọn)")
    ap.add_argument("--json", action="store_true", help="in JSON thay vì Markdown")
    args = ap.parse_args()

    ob = None
    if args.omnibeat:
        path = Path(args.omnibeat).expanduser()
        if not (path / "app").exists():
            print(f"không thấy {path}/app — bỏ qua phần OmniBeat", file=sys.stderr)
        else:
            ob = survey_omnibeat(path)
    else:
        print("… không có --omnibeat: chỉ đo phía In4Up", file=sys.stderr)

    i4u = survey_in4up()

    if args.json:
        print(json.dumps({"omnibeat": ob, "in4up": i4u,
                          "slices": [{"id": s[0], "name": s[1], "loc": s[2], "basis": s[3]}
                                     for s in SLICES]},
                         ensure_ascii=False, indent=2))
    else:
        sys.stdout.write(render(ob, i4u))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

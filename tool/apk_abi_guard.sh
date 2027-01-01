#!/usr/bin/env bash
# =============================================================================
# ABI-001 — CỔNG KIỂM FILE .APK (kiểm ARTIFACT, không kiểm cấu hình).
#
#   bash tool/apk_abi_guard.sh <file.apk> [tuỳ chọn]
#
# Vì sao phải kiểm artifact: APK beta 1.41.1-beta.1 (commit dcdd448f) được
# build bằng `--target-platform android-arm64` VÀ có `abiFilters += arm64-v8a`,
# nhưng vẫn chứa armeabi-v7a + x86_64 (đo ở run 53171030519). Tên tệp và cấu
# hình KHÔNG chứng minh nội dung — chỉ ZIP của APK mới chứng minh.
#
# Tuỳ chọn:
#   --require lib/arm64-v8a/libX.so   bắt buộc phải có (lặp lại được nhiều lần)
#   --baseline <file>                 danh sách thư viện arm64 bắt buộc, mỗi
#                                     dòng 1 đường dẫn (mặc định:
#                                     tool/apk_abi_baseline.txt nếu có)
#   --capture-baseline <file>         GHI danh sách thư viện arm64 đọc từ APK
#                                     này ra <file> (dùng 1 lần sau build xanh)
#   --expect-abi <abi>                ABI duy nhất được phép (mặc định arm64-v8a)
#   --allow-empty-lib                 chấp nhận APK không có lib/ (không khuyến
#                                     khích; mặc định là LỖI)
#   --strict-align                    fail nếu .so lưu STORED mà không căn 16 KB
#                                     (Android 15); mặc định chỉ cảnh báo
#   --quiet                           chỉ in kết luận
#   --selftest                        tự kiểm cổng bằng 4 APK dựng giả
#
# Mã thoát: 0 = đạt · 1 = vi phạm · 2 = dùng sai/tệp hỏng.
# Script KHÔNG sửa APK: không đổi tên, không nén lại, không ký lại.
# =============================================================================
set -uo pipefail

SELFTEST=0
APK=""
QUIET=0
STRICT_ALIGN=0
ALLOW_EMPTY_LIB=0
EXPECT_ABI="arm64-v8a"
BASELINE=""
CAPTURE=""
REQUIRES=()

usage() { sed -n '2,35p' "$0" | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
  case "$1" in
    --selftest) SELFTEST=1; shift ;;
    --require) REQUIRES+=("${2:-}"); shift 2 ;;
    --baseline) BASELINE="${2:-}"; shift 2 ;;
    --capture-baseline) CAPTURE="${2:-}"; shift 2 ;;
    --expect-abi) EXPECT_ABI="${2:-arm64-v8a}"; shift 2 ;;
    --allow-empty-lib) ALLOW_EMPTY_LIB=1; shift ;;
    --strict-align) STRICT_ALIGN=1; shift ;;
    --quiet) QUIET=1; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "Tham số lạ: $1" >&2; exit 2 ;;
    *) APK="$1"; shift ;;
  esac
done

if ! command -v python3 >/dev/null 2>&1; then
  echo "Cần python3 (Termux: pkg install python)" >&2
  exit 2
fi

# ---------------------------------------------------------------------------
# Nhân kiểm tra: nhận (apk, expect_abi, baseline, capture, strict, allow_empty,
# require...) và in báo cáo; exit theo mã.
# ---------------------------------------------------------------------------
check_apk() {
  python3 - "$@" <<'PY'
import json, os, sys, zipfile

argv = sys.argv[1:]
apk = argv[0]
rest = argv[1:]
expect_abi = "arm64-v8a"
baseline = ""
capture = ""
strict = False
allow_empty = False
quiet = False
requires = []
i = 0
while i < len(rest):
    a = rest[i]
    if a == "--expect-abi":
        expect_abi = rest[i + 1]; i += 2
    elif a == "--baseline":
        baseline = rest[i + 1]; i += 2
    elif a == "--capture-baseline":
        capture = rest[i + 1]; i += 2
    elif a == "--strict-align":
        strict = True; i += 1
    elif a == "--allow-empty-lib":
        allow_empty = True; i += 1
    elif a == "--quiet":
        quiet = True; i += 1
    elif a == "--require":
        requires.append(rest[i + 1]); i += 2
    else:
        print("Tham số lạ cho phần kiểm: %s" % a, file=sys.stderr); sys.exit(2)

def say(*a):
    if not quiet:
        print(*a)

say("=" * 74)
say("ABI-001 — kiểm %s" % os.path.basename(apk))
say("=" * 74)

if not os.path.isfile(apk):
    print("LỖI: không thấy tệp %s" % apk, file=sys.stderr); sys.exit(2)
if os.path.getsize(apk) < 22:
    print("LỖI: tệp quá nhỏ để là APK (%d byte)" % os.path.getsize(apk), file=sys.stderr); sys.exit(2)

try:
    z = zipfile.ZipFile(apk)
    infos = z.infolist()
except Exception as e:  # tệp hỏng / không phải ZIP
    print("LỖI: không đọc được APK (ZIP hỏng/không phải APK): %s" % e, file=sys.stderr)
    sys.exit(2)

names = [i.filename for i in infos]
lib_entries = [i for i in infos if i.filename.startswith("lib/")]

problems = []
warnings = []

# --- 1. ABI có mặt trong lib/ ---
abis = {}
for e in lib_entries:
    parts = e.filename.split("/")
    if len(parts) >= 3:
        abis.setdefault(parts[1], []).append(e)
    else:
        warnings.append("entry lib/ lạ (không có thư mục ABI): %s" % e.filename)

say("")
say("ABI đọc từ chính APK (không đoán theo tên tệp):")
if not abis:
    if allow_empty:
        warnings.append("APK không có thư mục lib/ (đã cho phép bằng --allow-empty-lib)")
    else:
        problems.append("APK KHÔNG có thư mục lib/ — thiếu toàn bộ thư viện native")
else:
    for abi in sorted(abis, key=lambda a: -sum(e.compress_size for e in abis[a])):
        raw = sum(e.file_size for e in abis[abi])
        comp = sum(e.compress_size for e in abis[abi])
        mark = "OK " if abi == expect_abi else "LẠ "
        say("  %s %-14s %3d entry · nén %10.1f KiB · giải nén %10.1f KiB"
            % (mark, abi, len(abis[abi]), comp / 1024.0, raw / 1024.0))

# --- 2. chỉ được có đúng 1 ABI ---
extra = [a for a in abis if a != expect_abi]
if extra:
    n_extra = sum(len(abis[a]) for a in extra)
    b_extra = sum(e.compress_size for a in extra for e in abis[a])
    problems.append(
        "có %d ABI ngoài '%s': %s (%d entry, %.1f KiB nén)"
        % (len(extra), expect_abi, ", ".join(sorted(extra)), n_extra, b_extra / 1024.0))

# --- 3. thư viện arm64 bắt buộc ---
expect_libs = [r for r in requires if r]
if baseline:
    if os.path.isfile(baseline):
        with open(baseline, "r", encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line and not line.startswith("#"):
                    expect_libs.append(line)
    else:
        warnings.append("không thấy tệp baseline %s — bỏ qua phần thư viện bắt buộc" % baseline)

missing = [lib for lib in sorted(set(expect_libs)) if lib not in names]
if missing:
    problems.append("thiếu thư viện bắt buộc: " + ", ".join(missing))
elif expect_libs:
    say("")
    say("Thư viện bắt buộc: đủ %d/%d" % (len(set(expect_libs)), len(set(expect_libs))))

arm64 = sorted(e.filename for e in lib_entries
               if e.filename.split("/")[1:2] == [expect_abi])
if arm64 and not expect_libs and not capture:
    warnings.append("chưa có baseline/--require: chỉ kiểm ABI, chưa kiểm ĐỦ thư viện "
                    "(dùng --capture-baseline sau một build xanh)")

# --- 4. chữ ký (không bắt buộc phải có, nhưng phải nói ra) ---
try:
    with open(apk, "rb") as f:
        blob = f.read()
    signed = b"APK Sig Block 42" in blob
except Exception:
    signed = False
say("")
say("Chữ ký: %s" % ("có APK Signing Block (v2/v3)" if signed
                     else "KHÔNG thấy APK Signing Block (v1-only hoặc chưa ký) — kiểm bằng apksigner"))
if not signed:
    warnings.append("không thấy APK Signing Block — xác nhận chữ ký bằng `apksigner verify` "
                    "trước khi công bố (script này không thay cổng chữ ký hiện có)")

# --- 5. căn 16 KB cho .so lưu STORED (Android 15) ---
stored = [e for e in lib_entries if e.compress_type == zipfile.ZIP_STORED]
if stored:
    bad = []
    with open(apk, "rb") as f:
        for e in stored:
            offset = e.header_offset + 30 + len(e.filename.encode("utf-8")) + len(e.extra)
            f.seek(offset - 8)
            # đọc thô: tính offset dữ liệu rồi kiểm % 16384
            if offset % 16384 != 0:
                bad.append(e.filename)
    if bad:
        msg = "%d/%d .so lưu STORED nhưng KHÔNG căn 16 KB (Android 15 cần)" % (len(bad), len(stored))
        (problems if strict else warnings).append(msg)
    else:
        say("Alignment: .so STORED đều căn 16 KB")
else:
    say("Alignment: mọi .so đang NÉN (useLegacyPackaging=true) ⇒ không áp dụng kiểm căn 16 KB")

# --- 6. ghi baseline ---
if capture:
    with open(capture, "w", encoding="utf-8") as f:
        f.write("# ABI-001 baseline — thư viện %s bắt buộc trong APK (sinh bằng\n" % expect_abi)
        f.write("# `bash tool/apk_abi_guard.sh <apk> --capture-baseline <file>`)\n")
        for n in arm64:
            f.write(n + "\n")
    say("")
    say("Đã ghi baseline: %s (%d thư viện)" % (capture, len(arm64)))

# --- kết luận ---
say("")
for w in warnings:
    print("CẢNH BÁO: %s" % w)
if problems:
    for p in problems:
        print("VI PHẠM: %s" % p, file=sys.stderr)
    print("KẾT LUẬN: KHÔNG ĐẠT (~ABI gate)", file=sys.stderr)
    sys.exit(1)
print("KẾT LUẬN: ĐẠT — chỉ có ABI '%s'%s"
      % (expect_abi, (", đủ %d thư viện bắt buộc" % len(set(expect_libs)))
         if expect_libs else ""))
sys.exit(0)
PY
}

run_check() { # $1 = apk, $2.. = tuỳ chọn
  local apk="$1"; shift
  check_apk "$apk" "$@"
}

# ---------------------------------------------------------------------------
# SELFTEST — dựng 4 APK giả rồi khẳng định đúng hành vi của cổng.
#   (1) APK hợp lệ  : chỉ arm64 + đủ lib bắt buộc      ⇒ ĐẠT
#   (2) APK lẫn ABI : arm64 + armeabi-v7a              ⇒ KHÔNG ĐẠT
#   (3) thiếu lib   : arm64 nhưng không có libapp.so   ⇒ KHÔNG ĐẠT
#   (4) APK hỏng    : tệp rác, không phải ZIP          ⇒ mã 2
# ---------------------------------------------------------------------------
if [ "$SELFTEST" = "1" ]; then
  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  python3 - "$TMP" <<'PY'
import os, sys, zipfile
d = sys.argv[1]
def mk(name, entries, corrupt=False):
    p = os.path.join(d, name)
    if corrupt:
        with open(p, "wb") as f:
            f.write(b"day khong phai la zip" * 40)
        return p
    with zipfile.ZipFile(p, "w", zipfile.ZIP_DEFLATED) as z:
        for path in entries:
            z.writestr(path, b"\x7fELF" + b"\0" * 2048)
        z.writestr("AndroidManifest.xml", b"\0" * 128)
        z.writestr("classes.dex", b"\0" * 512)
    return p
ok = ["lib/arm64-v8a/libflutter.so", "lib/arm64-v8a/libapp.so",
      "lib/arm64-v8a/libsherpa-onnx-jni.so"]
mk("valid.apk", ok)
mk("mixed.apk", ok + ["lib/armeabi-v7a/libflutter.so",
                      "lib/armeabi-v7a/libapp.so",
                      "lib/x86_64/libapp.so"])
mk("missing.apk", ["lib/arm64-v8a/libflutter.so"])
mk("broken.apk", [], corrupt=True)
print("dựng xong 4 APK giả trong", d)
PY

  fail=0
  note() { printf '%-42s %s\n' "$1" "$2"; }

  run_check "$TMP/valid.apk" --require lib/arm64-v8a/libflutter.so \
      --require lib/arm64-v8a/libapp.so --quiet >/dev/null 2>&1
  rc=$?; [ $rc -eq 0 ] && note "APK hợp lệ (chỉ arm64, đủ lib)" "ĐẠT (đúng)" || { note "APK hợp lệ (chỉ arm64, đủ lib)" "SAI: exit=$rc"; fail=1; }

  out=$(run_check "$TMP/mixed.apk" --require lib/arm64-v8a/libflutter.so 2>&1); rc=$?
  if [ $rc -eq 1 ] && printf '%s' "$out" | grep -q "armeabi-v7a"; then
    note "APK lẫn ABI (có armeabi-v7a)" "CHẶN đúng (nêu tên ABI)"
  else
    note "APK lẫn ABI (có armeabi-v7a)" "SAI: exit=$rc"; fail=1
  fi

  out=$(run_check "$TMP/mixed.apk" --require lib/arm64-v8a/libflutter.so --quiet 2>&1); rc=$?
  [ $rc -eq 1 ] && note "APK lẫn ABI (chế độ --quiet)" "CHẶN đúng" || { note "APK lẫn ABI (--quiet)" "SAI: exit=$rc"; fail=1; }

  out=$(run_check "$TMP/missing.apk" --require lib/arm64-v8a/libapp.so 2>&1); rc=$?
  if [ $rc -eq 1 ] && printf '%s' "$out" | grep -q "libapp.so"; then
    note "APK thiếu thư viện bắt buộc" "CHẶN đúng (nêu tên lib)"
  else
    note "APK thiếu thư viện bắt buộc" "SAI: exit=$rc"; fail=1
  fi

  run_check "$TMP/broken.apk" --quiet >/dev/null 2>&1; rc=$?
  [ $rc -eq 2 ] && note "APK hỏng (không phải ZIP)" "BÁO LỖI ĐỌC đúng (exit 2)" || { note "APK hỏng (không phải ZIP)" "SAI: exit=$rc"; fail=1; }

  run_check "$TMP/khong-ton-tai.apk" --quiet >/dev/null 2>&1; rc=$?
  [ $rc -eq 2 ] && note "Tệp không tồn tại" "BÁO LỖI ĐỌC đúng (exit 2)" || { note "Tệp không tồn tại" "SAI: exit=$rc"; fail=1; }

  echo
  if [ "$fail" = "0" ]; then
    echo "SELFTEST: ĐẠT — cổng chặn đúng cả 5 ca (hợp lệ / lẫn ABI / thiếu lib / ZIP hỏng / thiếu tệp)."
    exit 0
  fi
  echo "SELFTEST: KHÔNG ĐẠT — xem các dòng SAI ở trên." >&2
  exit 1
fi

if [ -z "$APK" ]; then
  usage
  echo
  echo "Thiếu đường dẫn APK." >&2
  exit 2
fi

ARGS=("--expect-abi" "$EXPECT_ABI")
[ -n "$BASELINE" ] && ARGS+=("--baseline" "$BASELINE")
[ -z "$BASELINE" ] && [ -f "tool/apk_abi_baseline.txt" ] && \
  ARGS+=("--baseline" "tool/apk_abi_baseline.txt")
[ -n "$CAPTURE" ] && ARGS+=("--capture-baseline" "$CAPTURE")
[ "$STRICT_ALIGN" = "1" ] && ARGS+=("--strict-align")
[ "$ALLOW_EMPTY_LIB" = "1" ] && ARGS+=("--allow-empty-lib")
[ "$QUIET" = "1" ] && ARGS+=("--quiet")
for r in "${REQUIRES[@]:-}"; do [ -n "$r" ] && ARGS+=("--require" "$r"); done

run_check "$APK" "${ARGS[@]}"
exit $?

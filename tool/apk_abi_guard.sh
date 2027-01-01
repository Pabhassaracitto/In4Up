#!/usr/bin/env bash
# =============================================================================
# CI-BUILD-ABI-001 — CỔNG KIỂM FILE .APK (kiểm ARTIFACT, không kiểm cấu hình).
#
#   bash tool/apk_abi_guard.sh <file.apk> [tuỳ chọn]
#
# Vì sao phải kiểm artifact: APK beta 1.41.1-beta.1 (commit dcdd448f) được
# build bằng `--target-platform android-arm64` VÀ có `abiFilters += arm64-v8a`,
# nhưng vẫn chứa armeabi-v7a + x86_64 (đo ở run 53171030519). Tên tệp và cấu
# hình KHÔNG chứng minh nội dung — chỉ ZIP của APK mới chứng minh.
#
# Tuỳ chọn:
#   --require <lib/...so>    bắt buộc phải có (lặp lại được nhiều lần)
#   --baseline <file>        danh sách thư viện bắt buộc (mỗi dòng 1 đường dẫn).
#                            Thiếu/không đọc được/rỗng ⇒ FAIL-CLOSED (exit 2).
#                            Không truyền ⇒ tự dùng tool/apk_abi_baseline.txt
#                            nếu có; không có thì chỉ kiểm ABI (có cảnh báo).
#   --capture-baseline <f>   GHI danh sách thư viện arm64 — CHỈ khi mọi kiểm
#                            bắt buộc đã ĐẠT; ghi atomic (tmp + rename); không
#                            ghi đè baseline cũ trừ khi có --force-capture.
#   --force-capture          cho phép ghi đè baseline đã có
#   --expect-abi <abi>       ABI duy nhất được phép (mặc định arm64-v8a)
#   --skip-crc               bỏ kiểm CRC/độ dài payload (nhanh; KHÔNG khuyến nghị)
#   --allow-empty-lib        chấp nhận APK không có lib/ (mặc định là LỖI)
#   --strict-align           fail nếu .so lưu STORED mà data offset không căn 16 KiB
#   --quiet                  chỉ in kết luận
#   --selftest               tự kiểm cổng bằng APK giả (11 ca)
#
# Mã thoát: 0 = đạt · 1 = vi phạm · 2 = dùng sai / tệp hỏng / không kiểm được.
# Script KHÔNG sửa APK: không đổi tên, không nén lại, không ký lại.
#
# GIỚI HẠN ĐÃ BIẾT (nói thẳng): script KHÔNG thay các cổng đang có.
#   * Chữ ký: chỉ báo "có/không thấy APK Signing Block" — cổng thật là
#     `scripts/ci/android_verify_apk_signed.sh` / `apksigner verify`.
#   * Căn 16 KiB của **ELF PT_LOAD** bên trong .so KHÔNG kiểm được ở đây (nhất
#     là khi .so bị nén). Việc đó thuộc cổng native/zipalign hiện có.
# =============================================================================
set -uo pipefail

SELFTEST=0
APK=""
QUIET=0
STRICT_ALIGN=0
ALLOW_EMPTY_LIB=0
SKIP_CRC=0
FORCE_CAPTURE=0
EXPECT_ABI="arm64-v8a"
BASELINE=""
CAPTURE=""
REQUIRES=()

usage() { sed -n '2,40p' "$0" | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
  case "$1" in
    --selftest) SELFTEST=1; shift ;;
    --require) REQUIRES+=("${2:-}"); shift 2 ;;
    --baseline) BASELINE="${2:-}"; shift 2 ;;
    --capture-baseline) CAPTURE="${2:-}"; shift 2 ;;
    --force-capture) FORCE_CAPTURE=1; shift ;;
    --expect-abi) EXPECT_ABI="${2:-arm64-v8a}"; shift 2 ;;
    --skip-crc) SKIP_CRC=1; shift ;;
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

check_apk() { # $1 = apk, phần còn lại là tuỳ chọn đã chuẩn hoá
  python3 - "$@" <<'PY'
import os, sys, zipfile, zlib

argv = sys.argv[1:]
apk = argv[0]
rest = argv[1:]
expect_abi = "arm64-v8a"
baseline = ""
capture = ""
strict = False
force_capture = False
allow_empty = False
skip_crc = False
quiet = False
requires = []
i = 0
while i < len(rest):
    a = rest[i]
    if a == "--expect-abi": expect_abi = rest[i + 1]; i += 2
    elif a == "--baseline": baseline = rest[i + 1]; i += 2
    elif a == "--capture-baseline": capture = rest[i + 1]; i += 2
    elif a == "--force-capture": force_capture = True; i += 1
    elif a == "--strict-align": strict = True; i += 1
    elif a == "--allow-empty-lib": allow_empty = True; i += 1
    elif a == "--skip-crc": skip_crc = True; i += 1
    elif a == "--quiet": quiet = True; i += 1
    elif a == "--require": requires.append(rest[i + 1]); i += 2
    else: print("Tham số lạ: %s" % a, file=sys.stderr); sys.exit(2)

def say(*a):
    if not quiet: print(*a)

def die(msg, code=2):
    print(msg, file=sys.stderr)
    print("KẾT LUẬN: KHÔNG KIỂM ĐƯỢC (exit %d)" % code, file=sys.stderr)
    sys.exit(code)

say("=" * 74)
say("CI-BUILD-ABI-001 — kiểm %s" % os.path.basename(apk))
say("=" * 74)

if not os.path.isfile(apk):
    die("LỖI: không thấy tệp %s" % apk)
if os.path.getsize(apk) < 22:
    die("LỖI: tệp quá nhỏ để là APK (%d byte)" % os.path.getsize(apk))

try:
    z = zipfile.ZipFile(apk)
    infos = z.infolist()
except Exception as e:
    die("LỖI: không đọc được APK (ZIP hỏng/không phải APK): %s" % e)

names = [i.filename for i in infos]
lib_entries = [i for i in infos if i.filename.startswith("lib/")]
problems = []
warnings = []

# ---------- 1. ABI có mặt trong lib/ ----------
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

# ---------- 2. chỉ được có đúng 1 ABI ----------
extra = [a for a in abis if a != expect_abi]
if extra:
    n_extra = sum(len(abis[a]) for a in extra)
    b_extra = sum(e.compress_size for a in extra for e in abis[a])
    problems.append("có %d ABI ngoài '%s': %s (%d entry, %.1f KiB nén)"
                    % (len(extra), expect_abi, ", ".join(sorted(extra)),
                       n_extra, b_extra / 1024.0))

# ---------- 3. payload .so: CRC + độ dài thật (central directory chỉ là lời khai) ----------
if lib_entries and not skip_crc:
    bad = []
    verified = 0
    total = 0
    for e in lib_entries:
        try:
            crc = 0
            n = 0
            with z.open(e) as f:
                while True:
                    chunk = f.read(1 << 20)
                    if not chunk:
                        break
                    n += len(chunk)
                    total += len(chunk)
                    crc = zlib.crc32(chunk, crc)
            verified += 1
            if n != e.file_size:
                bad.append("%s: độ dài thật %d ≠ khai báo %d (entry bị cắt?)"
                           % (e.filename, n, e.file_size))
            elif (crc & 0xFFFFFFFF) != (e.CRC & 0xFFFFFFFF):
                bad.append("%s: CRC sai (payload hỏng)" % e.filename)
        except Exception as ex:
            bad.append("%s: đọc payload lỗi (%s)" % (e.filename, ex))
    if bad:
        print("LỖI: payload .so trong APK bị hỏng/cắt cụt — APK không dùng được:",
              file=sys.stderr)
        for b in bad:
            print("  - %s" % b, file=sys.stderr)
        print("KẾT LUẬN: KHÔNG KIỂM ĐƯỢC (exit 2)", file=sys.stderr)
        sys.exit(2)
    say("")
    say("Payload .so: đã đọc hết %d/%d entry (%.1f MiB), CRC + độ dài khớp khai báo"
        % (verified, len(lib_entries), total / (1024.0 * 1024.0)))
elif lib_entries:
    warnings.append("bỏ kiểm CRC/độ dài payload bằng --skip-crc")

# ---------- 4. thư viện bắt buộc (fail-closed khi baseline không đọc được) ----------
expect_libs = [r for r in requires if r]
if baseline:
    if not os.path.isfile(baseline):
        die("LỖI: --baseline '%s' không tồn tại — cổng FAIL-CLOSED (không bỏ qua "
            "âm thầm). Sửa đường dẫn hoặc bỏ --baseline." % baseline)
    try:
        with open(baseline, "r", encoding="utf-8") as f:
            lines = [l.strip() for l in f]
    except OSError as ex:
        die("LỖI: không đọc được --baseline '%s': %s — cổng FAIL-CLOSED" % (baseline, ex))
    bl = [l for l in lines if l and not l.startswith("#")]
    if not bl:
        die("LỖI: --baseline '%s' rỗng (không có dòng thư viện nào) — cổng "
            "FAIL-CLOSED" % baseline)
    expect_libs.extend(bl)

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
                    "(dùng --capture-baseline sau một build ĐÃ xác minh)")

# ---------- 5. chữ ký: chỉ là THÔNG TIN, không thay apksigner ----------
try:
    with open(apk, "rb") as f:
        signed = b"APK Sig Block 42" in f.read()
except Exception:
    signed = False
say("")
say("Chữ ký (thông tin): %s" % ("thấy APK Signing Block (v2/v3)" if signed
                                else "KHÔNG thấy APK Signing Block (v1-only hoặc chưa ký)"))
say("  → cổng chữ ký thật: `apksigner verify` / scripts/ci/android_verify_apk_signed.sh")

# ---------- 6. căn dữ liệu 16 KiB — đọc LOCAL HEADER thật ----------
stored = [e for e in lib_entries if e.compress_type == zipfile.ZIP_STORED]
if not stored:
    say("")
    say("Căn 16 KiB: mọi .so đang NÉN (useLegacyPackaging=true).")
    say("  → KHÔNG kết luận 'đạt': yêu cầu căn 16 KiB là của ELF PT_LOAD bên trong")
    say("    .so + của zipalign; khi entry bị nén thì phải để cổng native/zipalign")
    say("    hiện có kiểm. Script này không thay cổng đó.")
else:
    bad_align = []
    try:
        with open(apk, "rb") as f:
            for e in stored:
                f.seek(e.header_offset)
                lh = f.read(30)
                if len(lh) < 30 or lh[0:4] != b"PK\x03\x04":
                    bad_align.append("%s: local header hỏng" % e.filename)
                    continue
                fn_len = int.from_bytes(lh[26:28], "little")
                ex_len = int.from_bytes(lh[28:30], "little")
                data_off = e.header_offset + 30 + fn_len + ex_len
                if data_off % 16384 != 0:
                    bad_align.append("%s: data offset %d không chia hết 16384"
                                     % (e.filename, data_off))
    except OSError as ex:
        bad_align.append("không đọc được tệp: %s" % ex)
    say("")
    if bad_align:
        msg = "%d/%d .so STORED không căn 16 KiB (data offset thật)" % (len(bad_align), len(stored))
        (problems if strict else warnings).append(msg)
        if not quiet:
            for b in bad_align[:10]:
                say("  - %s" % b)
    else:
        say("Căn 16 KiB: mọi .so STORED có data offset chia hết 16384 (local header)")

# ---------- 7. kết luận TRƯỚC, ghi baseline SAU ----------
say("")
for w in warnings:
    print("CẢNH BÁO: %s" % w)
if problems:
    for p in problems:
        print("VI PHẠM: %s" % p, file=sys.stderr)
    if capture:
        print("KHÔNG ghi baseline: APK chưa đạt cổng (baseline chỉ ghi sau khi ĐẠT).",
              file=sys.stderr)
    print("KẾT LUẬN: KHÔNG ĐẠT (ABI gate)", file=sys.stderr)
    sys.exit(1)

if capture:
    if os.path.exists(capture) and not force_capture:
        die("LỖI: baseline '%s' đã tồn tại — không tự ghi đè. Dùng --force-capture "
            "nếu thật sự muốn thay." % capture, 2)
    tmp = capture + ".tmp"
    try:
        with open(tmp, "w", encoding="utf-8") as f:
            f.write("# CI-BUILD-ABI-001 baseline — thư viện %s bắt buộc trong APK\n"
                    % expect_abi)
            f.write("# Sinh bằng: bash tool/apk_abi_guard.sh <apk> --capture-baseline <file>\n")
            for n in arm64:
                f.write(n + "\n")
        os.replace(tmp, capture)  # atomic
    except OSError as ex:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        die("LỖI: không ghi được baseline '%s': %s" % (capture, ex), 2)
    say("Đã ghi baseline: %s (%d thư viện)" % (capture, len(arm64)))

print("KẾT LUẬN: ĐẠT — chỉ có ABI '%s'%s"
      % (expect_abi, (", đủ %d thư viện bắt buộc" % len(set(expect_libs)))
         if expect_libs else ""))
sys.exit(0)
PY
}

run_check() { local apk="$1"; shift; check_apk "$apk" "$@"; }

# ---------------------------------------------------------------------------
# SELFTEST — APK giả + khẳng định đúng hành vi (không cần thiết bị/mạng).
# ---------------------------------------------------------------------------
if [ "$SELFTEST" = "1" ]; then
  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  python3 - "$TMP" <<'PY'
import os, sys, zipfile
d = sys.argv[1]

def mk(name, entries, corrupt=False, compress=zipfile.ZIP_DEFLATED):
    p = os.path.join(d, name)
    if corrupt:
        with open(p, "wb") as f:
            f.write(b"day khong phai la zip" * 40)
        return p
    with zipfile.ZipFile(p, "w", compress) as z:
        for path in entries:
            z.writestr(path, b"\x7fELF" + b"\0" * 2048)
        z.writestr("AndroidManifest.xml", b"\0" * 128)
        z.writestr("classes.dex", b"\0" * 512)
    return p

ok = ["lib/arm64-v8a/libflutter.so", "lib/arm64-v8a/libapp.so",
      "lib/arm64-v8a/libsherpa-onnx-jni.so"]
mk("valid.apk", ok, compress=zipfile.ZIP_STORED)      # STORED để kiểm nhánh căn
mk("mixed.apk", ok + ["lib/armeabi-v7a/libflutter.so",
                      "lib/armeabi-v7a/libapp.so", "lib/x86_64/libapp.so"])
mk("missing.apk", ["lib/arm64-v8a/libflutter.so"])
mk("broken.apk", [], corrupt=True)

# APK có central directory HỢP LỆ nhưng payload 1 entry bị hỏng (CRC sai)
p = os.path.join(d, "crc.apk")
with zipfile.ZipFile(p, "w", zipfile.ZIP_STORED) as z:
    z.writestr("lib/arm64-v8a/libflutter.so", b"\x7fELF" + b"\0" * 4096)
    z.writestr("lib/arm64-v8a/libapp.so", b"\x7fELF" + b"\0" * 4096)
with open(p, "r+b") as f:
    data = bytearray(f.read())
    target = data.find(b"lib/arm64-v8a/libapp.so")
    # đổi 1 byte ngay sau local header của entry đó (vùng payload)
    off = target + len("lib/arm64-v8a/libapp.so") + 30
    data[off] = (data[off] + 1) % 256
    f.seek(0); f.write(data)
print("dựng xong APK giả trong", d)
PY

  fail=0
  note() { printf '%-46s %s\n' "$1" "$2"; }

  run_check "$TMP/valid.apk" --require lib/arm64-v8a/libflutter.so \
      --require lib/arm64-v8a/libapp.so --quiet >/dev/null 2>&1
  rc=$?; [ $rc -eq 0 ] && note "APK hợp lệ (chỉ arm64, đủ lib)" "ĐẠT (đúng)" || { note "APK hợp lệ" "SAI: exit=$rc"; fail=1; }

  out=$(run_check "$TMP/mixed.apk" --require lib/arm64-v8a/libflutter.so 2>&1); rc=$?
  if [ $rc -eq 1 ] && printf '%s' "$out" | grep -q "armeabi-v7a"; then
    note "APK lẫn ABI (arm64 + v7a + x86_64)" "CHẶN đúng (nêu tên ABI)"
  else note "APK lẫn ABI" "SAI: exit=$rc"; fail=1; fi

  out=$(run_check "$TMP/mixed.apk" --require lib/arm64-v8a/libflutter.so --quiet 2>&1); rc=$?
  [ $rc -eq 1 ] && note "APK lẫn ABI (--quiet)" "CHẶN đúng" || { note "APK lẫn ABI (--quiet)" "SAI: exit=$rc"; fail=1; }

  out=$(run_check "$TMP/missing.apk" --require lib/arm64-v8a/libapp.so 2>&1); rc=$?
  if [ $rc -eq 1 ] && printf '%s' "$out" | grep -q "libapp.so"; then
    note "APK thiếu thư viện bắt buộc" "CHẶN đúng (nêu tên lib)"
  else note "APK thiếu thư viện bắt buộc" "SAI: exit=$rc"; fail=1; fi

  # (5) payload hỏng CRC nhưng central directory hợp lệ
  out=$(run_check "$TMP/crc.apk" --require lib/arm64-v8a/libapp.so 2>&1); rc=$?
  if [ $rc -eq 2 ] && printf '%s' "$out" | grep -qi "CRC\|hỏng\|cắt"; then
    note "ZIP hợp lệ nhưng payload .so hỏng CRC" "KHÔNG KIỂM ĐƯỢC (exit 2) đúng"
  else note "ZIP hợp lệ nhưng payload hỏng CRC" "SAI: exit=$rc"; fail=1; fi

  # (6) --baseline không tồn tại ⇒ fail-closed
  out=$(run_check "$TMP/valid.apk" --baseline "$TMP/khong-co.txt" 2>&1); rc=$?
  [ $rc -eq 2 ] && note "--baseline KHÔNG tồn tại" "FAIL-CLOSED (exit 2) đúng" || { note "--baseline KHÔNG tồn tại" "SAI: exit=$rc"; fail=1; }

  # (7) --baseline rỗng (chỉ comment) ⇒ fail-closed
  printf '# chỉ comment\n\n' > "$TMP/rong.txt"
  out=$(run_check "$TMP/valid.apk" --baseline "$TMP/rong.txt" 2>&1); rc=$?
  [ $rc -eq 2 ] && note "--baseline RỖNG" "FAIL-CLOSED (exit 2) đúng" || { note "--baseline RỖNG" "SAI: exit=$rc"; fail=1; }

  # (8) --capture-baseline trên APK lẫn ABI ⇒ exit 1 và KHÔNG tạo tệp
  cp "$TMP/mixed.apk" "$TMP/mixed2.apk"
  out=$(run_check "$TMP/mixed.apk" --capture-baseline "$TMP/base_fail.txt" 2>&1); rc=$?
  if [ $rc -eq 1 ] && [ ! -f "$TMP/base_fail.txt" ]; then
    note "--capture-baseline trên APK lẫn ABI" "từ chối ghi + exit 1 (đúng)"
  else note "--capture-baseline trên APK lẫn ABI" "SAI: exit=$rc · tệp=$( [ -f "$TMP/base_fail.txt" ] && echo CÓ || echo KHÔNG )"; fail=1; fi

  # (9) --capture-baseline hợp lệ ⇒ ghi tệp, và lần 2 bị từ chối ghi đè
  run_check "$TMP/valid.apk" --capture-baseline "$TMP/base_ok.txt" --quiet >/dev/null 2>&1; rc=$?
  if [ $rc -eq 0 ] && [ -s "$TMP/base_ok.txt" ]; then
    note "--capture-baseline trên APK ĐẠT" "ghi được baseline (đúng)"
  else note "--capture-baseline trên APK ĐẠT" "SAI: exit=$rc"; fail=1; fi
  out=$(run_check "$TMP/valid.apk" --capture-baseline "$TMP/base_ok.txt" 2>&1); rc=$?
  [ $rc -eq 2 ] && note "ghi đè baseline (không --force-capture)" "TỪ CHỐI (exit 2) đúng" || { note "ghi đè baseline" "SAI: exit=$rc"; fail=1; }
  run_check "$TMP/valid.apk" --capture-baseline "$TMP/base_ok.txt" --force-capture --quiet >/dev/null 2>&1; rc=$?
  [ $rc -eq 0 ] && note "ghi đè baseline (--force-capture)" "cho phép (đúng)" || { note "ghi đè baseline --force-capture" "SAI: exit=$rc"; fail=1; }

  # (10) APK hỏng hẳn + tệp không tồn tại ⇒ exit 2
  run_check "$TMP/broken.apk" --quiet >/dev/null 2>&1; rc=$?
  [ $rc -eq 2 ] && note "APK hỏng (không phải ZIP)" "BÁO LỖI ĐỌC đúng (exit 2)" || { note "APK hỏng" "SAI: exit=$rc"; fail=1; }
  run_check "$TMP/khong-ton-tai.apk" --quiet >/dev/null 2>&1; rc=$?
  [ $rc -eq 2 ] && note "Tệp không tồn tại" "BÁO LỖI ĐỌC đúng (exit 2)" || { note "Tệp không tồn tại" "SAI: exit=$rc"; fail=1; }

  echo
  if [ "$fail" = "0" ]; then
    echo "SELFTEST: ĐẠT — 11/11 ca (hợp lệ · lẫn ABI · --quiet · thiếu lib · CRC hỏng ·"
    echo "          baseline thiếu · baseline rỗng · capture bị từ chối · capture hợp lệ ·"
    echo "          ghi đè · ZIP hỏng/thiếu tệp)."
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
[ "$FORCE_CAPTURE" = "1" ] && ARGS+=("--force-capture")
[ "$STRICT_ALIGN" = "1" ] && ARGS+=("--strict-align")
[ "$SKIP_CRC" = "1" ] && ARGS+=("--skip-crc")
[ "$ALLOW_EMPTY_LIB" = "1" ] && ARGS+=("--allow-empty-lib")
[ "$QUIET" = "1" ] && ARGS+=("--quiet")
for r in "${REQUIRES[@]:-}"; do [ -n "$r" ] && ARGS+=("--require" "$r"); done

run_check "$APK" "${ARGS[@]}"
exit $?

#!/usr/bin/env bash
# tool/perf_001_measure.sh
#
# PERF-001 — đo RAM & khựng trên MÁY THẬT, một lần chạy ra đủ số để owner
# điền bảng "TRƯỚC / SAU" trong docs/project/PERF_001_MEASUREMENT.md.
#
# Vì sao có script này: agent làm việc trong sandbox KHÔNG có adb/thiết bị ⇒
# mọi con số phải do owner đo. Script gom đúng 5 mốc M1–M5 (mục §3 của tài
# liệu đo) thành 5 lần bấm Enter, tự ghi CSV + log watchdog, để không phải
# nhớ lệnh và không đo lệch mốc.
#
# CÁCH DÙNG (máy tính có adb, điện thoại bật USB debugging):
#   1. Cài bản CẦN ĐO (profile/release, KHÔNG debug — debug làm số RAM sai):
#        flutter build apk --profile --flavor stable
#        adb install -r build/app/outputs/flutter-apk/app-profile-stable.apk
#   2. Mở app, để yên ở tab Đọc rồi chạy:
#        bash tool/perf_001_measure.sh
#   3. Làm đúng việc script in ra ở mỗi mốc, bấm Enter.
#   4. Xong: script in bảng Markdown + tạo 3 file trong thư mục perf-out/:
#        <tên>-table.md   ← dán nguyên khối này cho agent
#        <tên>-raw.txt    ← dumpsys nguyên văn (để đối chiếu nếu số lạ)
#        <tên>-perf.log   ← log `[in4up-perf]` (bằng chứng watchdog nhả model)
#
# Đo "TRƯỚC" (baseline) nếu muốn biết % giảm: chạy lại đúng script này trên
# bản build từ commit nền (`b4a64258`), rồi đổi tên file thành -truoc-*.md.
# KHÔNG cần TRƯỚC vẫn kết luận được: M1→M4 tụt = watchdog chạy; M3 không leo
# dốc = trần ảnh 48 MB đúng; Dalvik không vọt = parse đã ra khỏi luồng UI.

set -uo pipefail

PKG="${PKG:-com.in4up}"           # stable = com.in4up, dev = com.in4up.dev
OUT_DIR="${OUT_DIR:-perf-out}"
STAMP="$(date +%Y%m%d_%H%M%S)"
CASE="${CASE:-sau}"               # sau | truoc  (chỉ là tên file)
PREFIX="$OUT_DIR/${CASE}-$STAMP"

mkdir -p "$OUT_DIR"

die() { printf 'LỖI: %s\n' "$*" >&2; exit 1; }

command -v adb >/dev/null 2>&1 || die "không thấy \`adb\` trong PATH (cài Android platform-tools)."
adb get-state >/dev/null 2>&1 || die "không thấy thiết bị: bật USB debugging rồi \`adb devices\` phải thấy \`device\`."
adb shell pm list packages 2>/dev/null | grep -qx "package:$PKG" \
  || die "máy chưa cài package '$PKG'. Đổi package bằng: PKG=com.in4up.dev bash tool/perf_001_measure.sh"

DEVICE="$(adb shell getprop ro.product.model 2>/dev/null | tr -d '\r')"
ANDROID_VER="$(adb shell getprop ro.build.version.release 2>/dev/null | tr -d '\r')"
VERSION_NAME="$(adb shell dumpsys package "$PKG" 2>/dev/null | grep -m1 versionName | tr -d '\r' | awk '{print $NF}')"

printf '\n=== PERF-001 · đo RAM ===\n'
printf 'Thiết bị : %s (Android %s)\n' "$DEVICE" "$ANDROID_VER"
printf 'Package  : %s (versionName %s)\n' "$PKG" "${VERSION_NAME:-?}"
printf 'Ghi vào  : %s-{table.md,raw.txt,perf.log}\n\n' "$PREFIX"

# Log watchdog chạy nền suốt phiên đo (bằng chứng "unload ... sau N s rảnh").
adb logcat -c >/dev/null 2>&1
( adb logcat -v time 2>/dev/null | grep --line-buffered -E "in4up-perf|in4up_perf" ) > "$PREFIX-perf.log" &
LOG_PID=$!
cleanup() { kill "$LOG_PID" >/dev/null 2>&1; wait "$LOG_PID" 2>/dev/null; }
trap cleanup EXIT INT TERM

: > "$PREFIX-raw.txt"

# snap <mốc> <việc cần làm>
snap() {
  local label="$1" action="$2"
  printf '\n────────────────────────────────────────────────────────\n'
  printf '  %s — %s\n' "$label" "$action"
  printf '────────────────────────────────────────────────────────\n'
  printf 'Bấm Enter khi đã ở đúng trạng thái đó (Ctrl+C để dừng): '
  read -r _
  # 2 giây để số liệu ổn định sau thao tác cuối (cuộn/đóng sheet)
  sleep 2
  {
    printf '\n===== %s — %s =====\n' "$label" "$(date '+%H:%M:%S')"
    adb shell dumpsys meminfo "$PKG" 2>/dev/null | tr -d '\r' \
      | grep -E "TOTAL PSS|TOTAL RSS|Native Heap|Dalvik Heap|Graphics|GL mtrack|App Summary" || true
  } | tee -a "$PREFIX-raw.txt"
}

# Đo "khựng": reset bộ đếm frame, cuộn, rồi đọc % frame trượt.
gfx_reset() { adb shell dumpsys gfxinfo "$PKG" reset >/dev/null 2>&1 || true; }
gfx_summary() {
  local label="$1"
  {
    printf '\n===== %s — gfxinfo =====\n' "$label"
    adb shell dumpsys gfxinfo "$PKG" 2>/dev/null | tr -d '\r' \
      | grep -E "Total frames rendered|Janky frames|50th percentile|90th percentile|95th percentile|99th percentile|Number Missed Vsync|Number Slow UI thread" || true
  } | tee -a "$PREFIX-raw.txt"
}

printf '\nChuẩn bị: mở app, đóng mọi app khác, rồi để app đứng ở tab Đọc.\n'
snap "M1" "app vừa mở, đứng ở tab Đọc (chưa mở tài liệu nào)"

snap "M2" "mở 1 PDF ~50 trang → cuộn HẾT → bấm quay lại tab Đọc"

gfx_reset
snap "M3" "mở sheet chọn ảnh của 1 từ → cuộn ~200 ảnh từ vựng → ĐÓNG sheet"
gfx_summary "M3 (sau khi cuộn 200 ảnh)"

printf '\nM4: giờ DỊCH 1 đoạn bằng Hy-MT offline, rồi ĐỂ YÊN máy 5–6 phút.\n'
printf '     (đừng chạm màn hình, đừng thoát app — watchdog nhả sau 300 s rảnh)\n'
snap "M4" "đã dịch xong và đã để yên ≥5 phút"

snap "M5" "dịch LẠI 1 đoạn (kiểm tra nạp lại model được, không báo 'chưa import model')"

cleanup
trap - EXIT INT TERM

# ── Bảng Markdown để dán cho agent ─────────────────────────────────────────
python3 - "$PREFIX-raw.txt" > "$PREFIX-table.md" <<'PY'
import re, sys, pathlib

raw = pathlib.Path(sys.argv[1]).read_text(encoding='utf-8', errors='replace')
FIELDS = ['TOTAL PSS', 'Native Heap', 'Dalvik Heap', 'Graphics', 'GL mtrack']
blocks = re.split(r'^===== ', raw, flags=re.M)
rows, gfx = [], {}
for b in blocks[1:]:
    name = b.split(' — ')[0].strip()
    # Chỉ nhận M1..M5 (bỏ block "M3 (sau khi cuộn…)" của gfxinfo).
    if re.fullmatch(r'M\d', name):
        vals = {}
        for key in FIELDS:
            for line in b.splitlines():
                # `dumpsys meminfo` in "TOTAL PSS: 412 "TOTAL RSS: 612" CÙNG dòng,
                # và bảng heap để Pss Total ở CỘT ĐẦU ⇒ luôn lấy số ĐẦU TIÊN.
                if line.strip().startswith(key):
                    nums = re.findall(r'(\d[\d,]*)', line)
                    if nums:
                        vals[key] = nums[0].replace(',', '')
                    break
        rows.append((name, vals))
    elif 'gfxinfo' in b:
        gfx[name] = {k: v for k, v in re.findall(r'(Janky frames|Total frames rendered):? *([\d.]+%?)', b)}

def mb(v):
    try:
        return f"{int(v)/1024:.0f} MB"
    except Exception:
        return '—'

print('| Mốc | TOTAL PSS | Native Heap | Dalvik Heap | Graphics | GL mtrack |')
print('|---|---|---|---|---|---|')
for name, vals in rows:
    print('| ' + name + ' | ' + ' | '.join(mb(vals.get(f, '')) for f in FIELDS) + ' |')

if gfx:
    print()
    print('| Mốc (gfxinfo) | Tổng frame | Janky (%) |')
    print('|---|---|---|')
    for name, g in gfx.items():
        total = g.get('Total frames rendered', '—')
        jank = g.get('Janky frames', '—')
        print(f'| {name} | {total} | {jank} |')
PY

printf '\n════════════════════════════════════════════════════════\n'
cat "$PREFIX-table.md"
printf '════════════════════════════════════════════════════════\n'
printf '\nDán khối bảng trên cho agent. Kèm theo (nếu có):\n'
printf '  • dòng %s-perf.log có chữ "unload" (bằng chứng watchdog nhả model)\n' "$(basename "$PREFIX")"
printf '  • cảm giác khựng: màn nào, khựng bao lâu, có lặp lại không\n'
printf '\nFile đã ghi:\n  %s\n  %s\n  %s\n' "$PREFIX-table.md" "$PREFIX-raw.txt" "$PREFIX-perf.log"

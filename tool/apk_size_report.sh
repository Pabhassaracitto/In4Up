#!/usr/bin/env bash
# =============================================================================
# SIZE-001 — "APK này nặng ở đâu?" — đọc THẲNG file .apk, không cần build lại.
#
#   bash tool/apk_size_report.sh <file.apk> [--top 25]
#
# Máy cần: bash + python3. Trên điện thoại (Termux):  pkg install python
# Không cần Flutter SDK, không cần Android Studio, không cần adb.
#
# Vì sao cần: con số "APK hơn 200 MB" chỉ là TỔNG. Muốn cắt thì phải biết
# từng phần tử chiếm bao nhiêu. Script này in:
#   §1 tổng quan (dung lượng file, tổng giải nén, tỉ lệ nén)
#   §2 bảng NHÓM  — lib/<abi>/<tên>.so, classes*.dex, assets/flutter_assets/<mục>,
#                   res/, META-INF/, còn lại
#   §3 top N phần tử nặng nhất
#   §4 riêng `lib/` — thư viện native nào nặng nhất (thường là thủ phạm chính)
#
# Không bịa số: mọi số in ra đều đọc từ chính file APK được đưa vào.
# =============================================================================
set -euo pipefail

APK="${1:-}"
TOP=25
if [ -z "${APK}" ] || [ ! -f "${APK}" ]; then
  sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'
  echo
  echo "Không thấy file APK: '${APK}'"
  exit 2
fi
shift || true
while [ $# -gt 0 ]; do
  case "$1" in
    --top) TOP="${2:-25}"; shift 2 ;;
    *) echo "Tham số lạ: $1"; exit 2 ;;
  esac
done

python3 - "${APK}" "${TOP}" <<'PY'
import sys, zipfile, collections, os

apk, top = sys.argv[1], int(sys.argv[2])
z = zipfile.ZipFile(apk)

def mb(n):
    return n / (1024.0 * 1024.0)

rows = []
for i in z.infolist():
    rows.append((i.filename, i.file_size, i.compress_size))

raw = sum(r[1] for r in rows)
comp = sum(r[2] for r in rows)
n = len(rows)

print("=" * 78)
print("SIZE-001 — %s" % os.path.basename(apk))
print("=" * 78)
print("  file trên đĩa (đúng thứ người dùng tải) : %8.1f MB" % mb(os.path.getsize(apk)))
print("  tổng sau khi giải nén                     : %8.1f MB" % mb(raw))
print("  tổng phần đã nén trong zip                : %8.1f MB" % mb(comp))
print("  số phần tử                                : %8d" % n)
print("  ghi chú: phần đã nén KHÔNG phải \"phần cắt được\" — .so/.ttf gần như")
print("           không nén được nữa, text/db thì nén rất tốt.")
print()

def group(name):
    """Nhóm theo (nhóm chính, tên nhóm con) để bảng đọc được."""
    p = name.split("/")
    if name.startswith("lib/") and len(p) >= 3:
        # lib/arm64-v8a/libllama.so -> ("lib/ARM64", "libllama.so")
        return ("lib/ (native " + p[1] + ")", p[-1])
    if name.startswith("classes") and name.endswith(".dex"):
        return ("dex (mã Java/Kotlin)", name)
    if name.startswith("assets/flutter_assets/"):
        rest = name[len("assets/flutter_assets/"):].split("/")
        if rest[0] == "assets" and len(rest) > 1:
            return ("assets/flutter_assets/assets", rest[1])
        if rest[0] == "packages" and len(rest) > 1:
            return ("assets/flutter_assets/packages", rest[1])
        return ("assets/flutter_assets", rest[0])
    if name.startswith("assets/"):
        p2 = name.split("/")
        return ("assets/ (khác)", p2[1] if len(p2) > 1 else name)
    if name.startswith("res/"):
        return ("res/ (tài nguyên)", "-")
    if name.startswith("META-INF/"):
        return ("META-INF/ (chữ ký)", "-")
    if name in ("AndroidManifest.xml", "resources.arsc"):
        return ("bắt buộc của APK", name)
    return ("còn lại", "-")

# gộp theo (nhóm chính, nhóm con)
agg = collections.defaultdict(lambda: [0, 0, 0])  # raw, comp, count
for name, r, c in rows:
    g, sub = group(name)
    k = "%s :: %s" % (g, sub)
    a = agg[k]
    a[0] += r
    a[1] += c
    a[2] += 1

print("-" * 78)
print("§2 — NHÓM (xếp theo dung lượng giải nén). 'nén' = phần thực sự nằm trong file tải về")
print("-" * 78)
print("%-46s %10s %8s %10s %6s" % ("nhóm :: thành phần", "giải nén", "%tổng", "nén", "số"))
for k in sorted(agg, key=lambda x: -agg[x][0])[:28]:
    r, c, cnt = agg[k]
    print("%-46s %9.1fM %7.1f%% %9.1fM %6d" % (k[:46], mb(r), 100.0 * r / raw, mb(c), cnt))
print()

print("-" * 78)
print("§3 — top %d phần tử nặng nhất" % top)
print("-" * 78)
print("%-58s %10s %10s" % ("phần tử", "giải nén", "nén"))
for name, r, c in sorted(rows, key=lambda x: -x[1])[:top]:
    print("%-58s %9.1fM %9.1fM" % (name[:58], mb(r), mb(c)))
print()

libs = [(nm, r, c) for nm, r, c in rows if nm.startswith("lib/")]
if libs:
    print("-" * 78)
    print("§4 — thư viện native (thường chiếm nhiều nhất; nén gần như = 0)")
    print("-" * 78)
    per = collections.defaultdict(lambda: [0, 0])
    for nm, r, c in libs:
        per[nm.split("/")[-1]][0] += r
        per[nm.split("/")[-1]][1] += c
    for k in sorted(per, key=lambda x: -per[x][0]):
        r, c = per[k]
        print("  %-40s %9.1fM giải nén / %8.1fM trong file" % (k[:40], mb(r), mb(c)))
    print()
    print("  → Thủ phạm thường gặp: libllama.so (llama.cpp + ggml CPU kernels),")
    print("    libpdfium.so (PDF), libavcodec*.so (FFmpeg), ONNX Runtime, MLKit,")
    print("    libsherpa*/libwhisper*. .so KHÔNG cắt được bằng R8/shrinkResources.")
    print()
    # ABI: KẾT LUẬN LẤY TỪ CHÍNH APK NÀY, không in câu cố định nào.
    per_abi = collections.defaultdict(lambda: [0, 0, 0])
    for nm, r, c in libs:
        parts = nm.split("/")
        abi = parts[1] if len(parts) >= 3 else "(không rõ)"
        per_abi[abi][0] += r
        per_abi[abi][1] += c
        per_abi[abi][2] += 1
    print("-" * 78)
    print("§5 — ABI ĐỌC TỪ CHÍNH TỆP APK NÀY (tên tệp không chứng minh nội dung)")
    print("-" * 78)
    for abi in sorted(per_abi, key=lambda a: -per_abi[a][1]):
        r, c, cnt = per_abi[abi]
        print("  %-14s %3d entry · giải nén %9.1fM · trong file tải về %9.1fM"
              % (abi, cnt, mb(r), mb(c)))
    print()
    extra = [a for a in per_abi if a != "arm64-v8a"]
    if not extra:
        print("  ⇒ APK này CHỈ có arm64-v8a. Đây là kết luận đọc từ dữ liệu, không")
        print("    phải từ tên tệp hay từ cấu hình Gradle/Flutter.")
    else:
        b_extra = sum(per_abi[a][1] for a in extra)
        print("  ⇒ APK này CÓ %d ABI ngoài arm64-v8a (%s) — chiếm %.1fM trong"
              % (len(extra), ", ".join(sorted(extra)), mb(b_extra)))
        print("    phần tải về, tức %.1f%% dung lượng tệp. Tên tệp/cấu hình không"
              % (100.0 * b_extra / max(1, os.path.getsize(apk))))
        print("    làm điều này sai đi: phải kiểm bằng ZIP của artifact.")
        print("    Kiểm tự động + chặn:  bash tool/apk_abi_guard.sh <apk>")
    print()
print("Xong. Dán nguyên output này vào báo cáo là có số THẬT của bản APK đó.")
PY

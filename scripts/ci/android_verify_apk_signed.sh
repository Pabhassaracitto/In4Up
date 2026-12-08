#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Kiểm tra MỌI APK truyền vào đều CÓ CHỮ KÝ — fail sớm thay vì đẩy APK không cài
# được lên GitHub Release (card CI-ANDROID-03).
#
# Bối cảnh: build.gradle.kts từng thiếu `signingConfig` cho release ⇒ AGP xuất
# `*-release-unsigned.apk`, Flutter plugin đổi tên thành `app-*-release.apk` nên
# nhìn tên file KHÔNG phân biệt được. Người dùng tải về mới biết "App not installed".
# Script này là lưới an toàn: chạy sau bước build/rename, trước upload/release.
#
# Cách kiểm:
#   1. Có apksigner (Android SDK build-tools) ⇒ `apksigner verify --print-certs`
#      (kiểm thật sự v1/v2/v3 + in SHA-256 cert để đối chiếu giữa các release).
#   2. Không có apksigner (máy dev thiếu build-tools) ⇒ fallback python: tìm
#      "APK Sig Block 42" (v2/v3) hoặc META-INF/*.RSA|*.DSA|*.EC (v1) trong zip.
#
# Dùng:  scripts/ci/android_verify_apk_signed.sh build/app/outputs/flutter-apk/*.apk
# Exit 0 = tất cả đã ký; 1 = có APK unsigned / không đọc được / không có file.
# ---------------------------------------------------------------------------
set -uo pipefail

if [ "$#" -eq 0 ]; then
  echo "::error::[in4up-sign] Không có APK nào để kiểm (glob không khớp file?)."
  exit 1
fi

find_apksigner() {
  if command -v apksigner >/dev/null 2>&1; then
    command -v apksigner
    return 0
  fi
  local sdk
  for sdk in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}"; do
    [ -n "$sdk" ] && [ -d "$sdk/build-tools" ] || continue
    # build-tools mới nhất trước
    local cand
    cand="$(ls -1d "$sdk"/build-tools/*/ 2>/dev/null | sort -V | tail -n1)"
    if [ -n "$cand" ] && [ -x "${cand}apksigner" ]; then
      echo "${cand}apksigner"
      return 0
    fi
  done
  return 1
}

APKSIGNER="$(find_apksigner || true)"
fail=0

for apk in "$@"; do
  if [ ! -f "$apk" ]; then
    echo "::error::[in4up-sign] Không thấy file: $apk"
    fail=1
    continue
  fi

  if [ -n "$APKSIGNER" ]; then
    # --min-sdk-version 24 khớp minSdk của app (apksigner cần để chọn scheme cần kiểm).
    if out="$("$APKSIGNER" verify --verbose --print-certs --min-sdk-version 24 "$apk" 2>&1)"; then
      echo "✅ $(basename "$apk"): đã ký"
      echo "$out" | grep -E "Verified using v[123].*true|Signer #1 certificate SHA-256|Signer #1 certificate DN" | sed 's/^/     /'
    else
      echo "::error::[in4up-sign] $(basename "$apk") KHÔNG có chữ ký hợp lệ (Android sẽ từ chối cài):"
      echo "$out" | tail -n 5 | sed 's/^/     /'
      fail=1
    fi
  else
    # Fallback không cần SDK: đọc cấu trúc file.
    if python3 - "$apk" <<'PY'
import sys, zipfile
p = sys.argv[1]
ok_v2 = False
with open(p, "rb") as f:
    f.seek(0, 2)
    size = f.tell()
    # Tìm magic của APK Signing Block trong 8 MB cuối (nằm ngay trước Central Directory).
    f.seek(max(0, size - 8 * 1024 * 1024))
    ok_v2 = b"APK Sig Block 42" in f.read()
ok_v1 = False
try:
    with zipfile.ZipFile(p) as z:
        ok_v1 = any(n.startswith("META-INF/") and n.upper().endswith((".RSA", ".DSA", ".EC"))
                    for n in z.namelist())
except zipfile.BadZipFile:
    print("     (không phải file zip hợp lệ)")
    sys.exit(2)
print(f"     v1(JAR)={'có' if ok_v1 else 'không'}  v2/v3(APK Signing Block)={'có' if ok_v2 else 'không'}")
sys.exit(0 if (ok_v1 or ok_v2) else 1)
PY
    then
      echo "✅ $(basename "$apk"): đã ký (kiểm bằng cấu trúc file — không có apksigner)"
    else
      echo "::error::[in4up-sign] $(basename "$apk") KHÔNG có chữ ký (unsigned) — Android sẽ từ chối cài."
      fail=1
    fi
  fi
done

# ---------------------------------------------------------------------------
# Cổng thứ hai (SIGN-KEY-001, owner 2026-08-21): APK phải ký bằng KEY RELEASE,
# KHÔNG được là chữ ký DEBUG.
#
# Vì sao cần: bước trên chỉ hỏi "có chữ ký chưa". APK ký debug keystore VẪN
# "đã ký" và VẪN cài được trên máy trống — nên lọt qua. Nhưng Android coi mỗi
# chữ ký là một "identity" riêng: cài APK ký DEBUG đè lên bản ký RELEASE (hoặc
# ngược lại) sẽ báo "App not installed" / lỗi gói, buộc người dùng GỠ app cũ.
# Đó đúng là triệu chứng owner gặp khi trộn bản GitHub Actions với bản build
# local (local không có android/key.properties ⇒ Gradle fallback ký debug).
#
# Cách kiểm: `apksigner verify --print-certs` → nếu cert DN chứa "Android Debug"
# hoặc CN là "Android Debug" ⇒ ĐỎ. Không có apksigner thì BỎ QUA (chỉ cảnh báo),
# vì thà không kiểm còn hơn chặn nhầm build hợp lệ.
# ---------------------------------------------------------------------------
for apk in "$@"; do
  [ -f "$apk" ] || continue
  signer="$(find_apksigner || true)"
  if [ -z "$signer" ]; then
    echo "::warning::[in4up-sign] Không có apksigner ⇒ bỏ qua kiểm 'chữ ký debug' cho $(basename "$apk")."
    continue
  fi
  certs="$("$signer" verify --print-certs "$apk" 2>/dev/null || true)"
  if [ -z "$certs" ]; then
    echo "::warning::[in4up-sign] apksigner không đọc được cert của $(basename "$apk") ⇒ bỏ qua kiểm debug."
    continue
  fi
  if printf '%s' "$certs" | grep -qi "Android Debug"; then
    echo "::error::[in4up-sign] $(basename "$apk") ký bằng **DEBUG KEYSTORE**, không phải key phát hành."
    echo "   Hậu quả: người dùng đã cài bản ký key thật sẽ KHÔNG update đè được — phải gỡ app cũ."
    printf '%s\n' "$certs" | sed 's/^/     /'
    echo "   Cách sửa: đặt file android/key.properties + file .jks (xem android/key.properties.example),"
    echo "   rồi build lại. Trên CI: kiểm 4 secret ANDROID_KEYSTORE_BASE64/_PASSWORD/_KEY_ALIAS/_KEY_PASSWORD."
    fail=1
  else
    echo "✅ $(basename "$apk"): ký bằng key KHÔNG phải debug."
  fi
done

if [ "$fail" -ne 0 ]; then
  echo "::error::[in4up-sign] Có APK chưa ký hoặc ký bằng debug key. Kiểm tra android/app/build.gradle.kts (signingConfig) và bước 'Prepare Android release signing'."
  exit 1
fi
echo "[in4up-sign] Tất cả $# APK đều đã ký bằng key hợp lệ."

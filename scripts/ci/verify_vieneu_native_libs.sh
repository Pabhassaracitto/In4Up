#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# PSRC-G2P-LOAD — CHẶN phát hành APK thiếu/hỏng engine VieNeu-TTS.
#
# Bối cảnh (beta 1.34.0, máy thật): import đủ model + sea_g2p.bin + 25 giọng
# nhưng engine chết ở
#   "vieneu_tts_create: tạo session thất bại: could not load the sea-g2p
#    library by name; set vieneu_v3_turbo.g2p_library"
# ⇒ `libsea_g2p_rs.so` không nạp được trên máy. `vieneu_engine_build.yml` có
# kiểm .so trong APK debug, nhưng workflow PHÁT HÀNH (build_final_complete.yml)
# thì KHÔNG kiểm gì — APK vẫn "build xanh" và được đẩy lên Release.
#
# Script này chạy sau bước build/rename, trước upload/release, và fail nếu:
#   1. thiếu một trong lib/arm64-v8a/{libvieneu_tts,libaudiocpp,libsea_g2p_rs}.so;
#   2. libsea_g2p_rs.so thiếu một symbol C ABI mà audio.cpp `dlsym` (bản build
#      PyO3 mặc định không có — phải `--no-default-features --features capi`);
#   3. một trong 3 lib có segment LOAD căn < 16 KB (Android 15+ máy trang 16 KB
#      từ chối nạp ⇒ đúng triệu chứng "could not load").
#
# Dùng:  scripts/ci/verify_vieneu_native_libs.sh <apk> [<apk> ...]
# Exit 0 = đạt; 1 = có lỗi (mỗi lỗi một annotation ::error).
# ---------------------------------------------------------------------------
set -uo pipefail

LIBS=(libvieneu_tts.so libaudiocpp.so libsea_g2p_rs.so)
# Đúng danh sách `impl_->bind(...)` trong
# third_party/audio.cpp/src/community_models/vieneu_v3_turbo/text_frontend.cpp
G2P_SYMBOLS=(
  sea_g2p_abi_version
  sea_g2p_last_error
  sea_g2p_open
  sea_g2p_close
  sea_g2p_string_free
  sea_g2p_phonemize
  sea_g2p_normalize
)
MIN_ALIGN=16384

READELF="${READELF:-}"
if [ -z "$READELF" ]; then
  for c in llvm-readelf readelf; do
    if command -v "$c" > /dev/null 2>&1; then READELF="$c"; break; fi
  done
fi
if [ -z "$READELF" ]; then
  echo "::error title=VieNeu native libs::không có readelf/llvm-readelf để kiểm ELF"
  exit 1
fi

if [ "$#" -eq 0 ]; then
  echo "::error title=VieNeu native libs::không có APK nào được truyền vào"
  exit 1
fi

fail=0
err() {
  echo "::error title=VieNeu native libs::$1"
  fail=1
}

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

for apk in "$@"; do
  if [ ! -f "$apk" ]; then
    err "không thấy APK: $apk"
    continue
  fi
  echo "== $(basename "$apk")"
  listing="$(unzip -l "$apk")"
  for lib in "${LIBS[@]}"; do
    entry="lib/arm64-v8a/$lib"
    if ! grep -q " $entry\$" <<< "$listing"; then
      err "$(basename "$apk") THIẾU $entry — engine VieNeu sẽ không chạy trên máy"
      continue
    fi
    out="$tmp/$lib"
    unzip -p "$apk" "$entry" > "$out"
    size=$(stat -c%s "$out")
    # Align = cột cuối của mỗi dòng LOAD trong `readelf -lW` (hex).
    min_load=""
    while read -r a; do
      v=$((a))
      if [ -z "$min_load" ] || [ "$v" -lt "$min_load" ]; then min_load=$v; fi
    done < <("$READELF" -lW "$out" 2> /dev/null | awk '$1 == "LOAD" { print $NF }')
    if [ -z "$min_load" ]; then
      err "$entry không phải ELF hợp lệ (readelf không thấy segment LOAD)"
      continue
    fi
    if [ "$min_load" -lt "$MIN_ALIGN" ]; then
      err "$entry căn trang $min_load B < $MIN_ALIGN B — máy Android trang 16 KB sẽ không nạp được"
      continue
    fi
    echo "   OK $entry  $((size / 1024)) KiB  align=$min_load"
  done

  g2p="$tmp/libsea_g2p_rs.so"
  if [ -s "$g2p" ]; then
    syms="$("$READELF" --dyn-syms -W "$g2p" 2> /dev/null)"
    for s in "${G2P_SYMBOLS[@]}"; do
      if ! grep -qE "[[:space:]]$s\$" <<< "$syms"; then
        err "libsea_g2p_rs.so thiếu symbol $s — phải build '--no-default-features --features capi'"
      fi
    done
  fi
  rm -f "$tmp"/*.so
done

if [ "$fail" -ne 0 ]; then
  echo "VieNeu native libs: KHÔNG ĐẠT — xem annotation ở trên"
  exit 1
fi
echo "VieNeu native libs: ĐẠT (${LIBS[*]}; ${#G2P_SYMBOLS[@]} symbol SEA-G2P; align ≥ $MIN_ALIGN)"

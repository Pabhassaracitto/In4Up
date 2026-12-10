#!/usr/bin/env bash
# XLAT-SCR-WIN-001 - W0 spike, Linux part S1 (no build needed).
#
# WHAT IT DOES
#   Prints the facts the W0 ADR draft still marks "chua do" for the Linux lane:
#     1. distro, session type (Wayland / X11), desktop environment
#     2. xdg-desktop-portal: is it running, which Screenshot / ScreenCast
#        interface versions it offers, which portal backends are installed
#     3. PipeWire presence (needed only for the ScreenCast path)
#     4. Tesseract: installed? version? which languages (is "vie" there)?
#     5. monitors + scale + text scaling
#     6. optional: runs Tesseract on ONE image you pass in, both from a file
#        and from stdin (the ADR draft assumes stdin works, so no temp file
#        is ever written by the app)
#
# WHAT IT DOES NOT DO
#   - It does NOT capture the screen. Pass a PNG you saved yourself.
#   - It does NOT use the network and does NOT install anything.
#   - It writes exactly one file: the text report.
#
# HOW TO RUN
#   bash scripts/qa/screen_translate_linux_spike.sh [-i image.png] [-l eng+vie] [-o report.txt]
#
# STATUS
#   Executed only in a headless container (no desktop session, no D-Bus
#   session bus, no tesseract binary):
#     * as-is: every probe took its "not available" branch, exit 0;
#     * with STUBS on PATH (a fake gdbus, and a "tesseract" wrapper around the
#       real engine via tesserocr): the "available" branches of sections 2, 4
#       and 6 ran and parsed real TSV output, exit 0.
#   It has NOT been run on a real desktop. xrandr / gsettings / pipewire
#   branches are untested. A failing probe prints [FAIL]; please paste it.

set -u

IMAGE=""
LANGS="eng+vie"
OUT=""
while getopts "i:l:o:h" opt; do
  case "$opt" in
    i) IMAGE="$OPTARG" ;;
    l) LANGS="$OPTARG" ;;
    o) OUT="$OPTARG" ;;
    h) sed -n '2,32p' "$0"; exit 0 ;;
    *) echo "usage: $0 [-i image.png] [-l eng+vie] [-o report.txt]"; exit 2 ;;
  esac
done
[ -n "$OUT" ] || OUT="./xlat_scr_linux_spike_$(date -u +%Y%m%d-%H%M).txt"

REPORT="$(mktemp)"
trap 'rm -f "$REPORT"' EXIT
FAILURES=0

say() { printf '%s\n' "$*" | tee -a "$REPORT"; }
have() { command -v "$1" >/dev/null 2>&1; }
fail() { FAILURES=$((FAILURES + 1)); say "  [FAIL] $*"; }

PORTAL_DEST="org.freedesktop.portal.Desktop"
PORTAL_PATH="/org/freedesktop/portal/desktop"

portal_prop() { # interface property -> prints the raw gdbus reply, or nothing
  gdbus call --session --dest "$PORTAL_DEST" --object-path "$PORTAL_PATH" \
    --method org.freedesktop.DBus.Properties.Get "$1" "$2" 2>/dev/null
}

say "=== XLAT-SCR-WIN-001 W0 spike S1 (Linux) ==="
say "date_utc=$(date -u '+%Y-%m-%d %H:%M')"

# ------------------------------------------------------------------ 1. system
say ""
say "--- 1. System and session"
if [ -r /etc/os-release ]; then
  say "  distro=$(. /etc/os-release && printf '%s' "${PRETTY_NAME:-unknown}")"
else
  say "  distro=unknown (/etc/os-release missing)"
fi
say "  kernel=$(uname -r) arch=$(uname -m)"
say "  XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-<unset>}"
say "  XDG_CURRENT_DESKTOP=${XDG_CURRENT_DESKTOP:-<unset>}"
say "  WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-<unset>}  DISPLAY=${DISPLAY:-<unset>}"
if [ -n "${WAYLAND_DISPLAY:-}" ]; then say "  session=wayland"
elif [ -n "${DISPLAY:-}" ]; then say "  session=x11"
else say "  session=NONE (no graphical session visible to this shell)"; fi

# ------------------------------------------------------------------ 2. portal
say ""
say "--- 2. xdg-desktop-portal (nothing is captured)"
if ! have gdbus; then
  say "  gdbus=MISSING (package libglib2.0-bin) - cannot probe the portal"
elif [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ ! -S "${XDG_RUNTIME_DIR:-/nonexistent}/bus" ]; then
  say "  session_bus=NONE - portal cannot be reached from this shell"
else
  INTROSPECT="$(gdbus introspect --session --dest "$PORTAL_DEST" --object-path "$PORTAL_PATH" 2>&1)"
  if [ $? -ne 0 ]; then
    say "  portal=NOT RUNNING ($(printf '%s' "$INTROSPECT" | head -n 1))"
  else
    say "  portal=running"
    for iface in Screenshot ScreenCast RemoteDesktop GlobalShortcuts; do
      if printf '%s' "$INTROSPECT" | grep -q "interface org.freedesktop.portal.$iface "; then
        say "  interface $iface=present version=$(portal_prop "org.freedesktop.portal.$iface" version)"
      else
        say "  interface $iface=ABSENT"
      fi
    done
    # ScreenCast: 1=monitor 2=window 4=virtual ; cursor modes: 1=hidden 2=embedded 4=metadata
    say "  ScreenCast.AvailableSourceTypes=$(portal_prop org.freedesktop.portal.ScreenCast AvailableSourceTypes)"
    say "  ScreenCast.AvailableCursorModes=$(portal_prop org.freedesktop.portal.ScreenCast AvailableCursorModes)"
  fi
fi
if ls /usr/share/xdg-desktop-portal/portals/*.portal >/dev/null 2>&1; then
  say "  portal_backends=$(ls /usr/share/xdg-desktop-portal/portals/*.portal | xargs -n1 basename | tr '\n' ' ')"
else
  say "  portal_backends=NONE installed in /usr/share/xdg-desktop-portal/portals"
fi

# ---------------------------------------------------------------- 3. pipewire
say ""
say "--- 3. PipeWire (only needed for the ScreenCast path)"
if have pipewire; then say "  pipewire=$(pipewire --version 2>/dev/null | tr '\n' ' ')"
else say "  pipewire=MISSING"; fi
if have pkg-config && pkg-config --exists libpipewire-0.3 2>/dev/null; then
  say "  libpipewire-0.3 dev files=$(pkg-config --modversion libpipewire-0.3)"
else
  say "  libpipewire-0.3 dev files=not installed (only matters on a build machine)"
fi

# --------------------------------------------------------------- 4. tesseract
say ""
say "--- 4. Tesseract"
if have tesseract; then
  say "  tesseract=$(tesseract --version 2>&1 | head -n 1)"
  TESS_LANGS="$(tesseract --list-langs 2>&1 | tail -n +2 | tr '\n' ' ')"
  say "  languages=$TESS_LANGS"
  for want in eng vie; do
    case " $TESS_LANGS " in
      *" $want "*) say "  language $want=installed" ;;
      *) say "  language $want=MISSING (Debian/Ubuntu: sudo apt install tesseract-ocr-$want)" ;;
    esac
  done
else
  say "  tesseract=MISSING (Debian/Ubuntu: sudo apt install tesseract-ocr tesseract-ocr-vie)"
fi

# ---------------------------------------------------------------- 5. monitors
say ""
say "--- 5. Monitors and scaling"
if have xrandr && [ -n "${DISPLAY:-}" ]; then
  xrandr --listmonitors 2>/dev/null | while IFS= read -r line; do say "  xrandr: $line"; done
  say "  note: under Wayland, xrandr shows the XWayland view, which can differ from the real layout."
else
  say "  xrandr=not usable here (missing, or no DISPLAY)"
fi
if have gsettings; then
  say "  gnome text-scaling-factor=$(gsettings get org.gnome.desktop.interface text-scaling-factor 2>/dev/null || echo '?')"
  say "  gnome scaling-factor=$(gsettings get org.gnome.desktop.interface scaling-factor 2>/dev/null || echo '?')"
else
  say "  gsettings=MISSING (not a GNOME-family desktop, or no schemas)"
fi
say "  GDK_SCALE=${GDK_SCALE:-<unset>} GDK_DPI_SCALE=${GDK_DPI_SCALE:-<unset>} QT_SCALE_FACTOR=${QT_SCALE_FACTOR:-<unset>}"
say "  CHECK BY EYE: write down the scale of each monitor from the desktop's Display settings."

# ---------------------------------------------------------- 6. OCR on an image
say ""
say "--- 6. Tesseract on the image you passed (-i)"
if [ -z "$IMAGE" ]; then
  say "  SKIPPED: no -i image given."
elif [ ! -r "$IMAGE" ]; then
  fail "image not readable: $IMAGE"
elif ! have tesseract; then
  say "  SKIPPED: tesseract is not installed (see section 4)."
else
  say "  image=$(basename "$IMAGE") languages=$LANGS psm=11"
  START=$(date +%s%N)
  FROM_FILE="$(tesseract "$IMAGE" stdout --psm 11 -l "$LANGS" tsv 2>/dev/null)"
  RC=$?
  END=$(date +%s%N)
  if [ $RC -ne 0 ]; then
    fail "tesseract <file> exited $RC"
  else
    say "  from_file: elapsed_ms=$(( (END - START) / 1000000 )) tsv_rows=$(printf '%s\n' "$FROM_FILE" | wc -l)"
    # TSV columns: level page block par line word left top width height conf text ; level 5 = word
    printf '%s\n' "$FROM_FILE" | awk -F'\t' '$1 == 5 && $12 != "" { printf "    [%s,%s,%s,%s] conf=%s %s\n", $7, $8, $7 + $9, $8 + $10, $11, $12 }' \
      | head -n 40 | while IFS= read -r line; do say "$line"; done
    say "    (only the first 40 words are printed)"
  fi
  # The app design feeds the frame through stdin so that no image file is written.
  FROM_STDIN="$(tesseract stdin stdout --psm 11 -l "$LANGS" tsv < "$IMAGE" 2>/dev/null)"
  RC=$?
  if [ $RC -ne 0 ]; then
    fail "tesseract stdin exited $RC - the no-temp-file design does NOT work with this build"
  elif [ "$FROM_STDIN" = "$FROM_FILE" ]; then
    say "  from_stdin: OK, output identical to from_file"
  else
    say "  from_stdin: ran, but output DIFFERS from from_file (rows=$(printf '%s\n' "$FROM_STDIN" | wc -l))"
  fi
  say "  CHECK BY EYE: are Vietnamese diacritics correct in the words above?"
fi

# -------------------------------------------------------------------- report
say ""
say "=== done. probes_failed=$FAILURES ==="
if cp "$REPORT" "$OUT" 2>/dev/null; then
  echo "Report written to: $OUT"
  echo "Send that file back (or paste it). It contains no image, only the text above."
else
  echo "Could not write $OUT - copy the console output instead."
fi
[ "$FAILURES" -eq 0 ] || exit 1
exit 0

#!/usr/bin/env bash
# Render the power menu (quickshell/PowerMenu.qml) to a PNG, without showing a
# window or touching the running bar.
#
# Usage: preview-power-menu.sh OUTPUT.png [SELECTED]
# SELECTED is the highlighted button, 0 to 3.
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

case "${1:-}" in
  -h | --help) show_help && exit ;;
  "" | -*) die "expected an output file (see --help)" ;;
esac

output="$(realpath -- "$1")"
runtime="$(mktemp -d)"
trap 'rm -rf -- "$runtime"' EXIT
rm -f -- "$output"

# Without the display and session variables it can't reach the desktop
env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS \
  XDG_RUNTIME_DIR="$runtime" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  PREVIEW_OUTPUT="$output" PREVIEW_SELECTED="${2:-0}" \
  timeout 15 qs -p "$repo/quickshell/preview.qml" > "$runtime/log" 2>&1 || true

[[ -s "$output" ]] || { cat "$runtime/log" >&2; die "nothing was rendered"; }
echo "Saved $output"

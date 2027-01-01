#!/usr/bin/env bash
# Render part of the desktop shell (quickshell/) or hyprlauncher to a PNG, without
# showing a window or touching the running bar or launcher.
#
# Usage: preview.sh OUTPUT.png [power-menu [SELECTED] | capture [STATE] | mic | services | usage | addresses | controls [SECTION] | cpu | calendar [MONTHS] | tailscale [off | exit]]
# SELECTED is the highlighted button, 0 to 4. "capture" shows the screenshot interface;
# STATE is drag, window, monitor, screen, delay, countdown, flash, record or recording. "mic" shows the bar's microphone
# indicator, on and muted. "services" shows the service indicators and panel, with
# made-up states. "usage" shows the system usage with different amounts of room.
# "addresses" shows the right half of the bar on a 1920 pixel wide monitor, with made-up
# drives: connected, not connected, and with the full addresses of wider monitors.
# "controls" shows the control panel with made-up values; SECTION is wifi, password, bluetooth,
# output, input or off. "cpu" shows the panel with the processor cores, with
# made-up values. "calendar" shows the calendar on 31 December 2026, moved by MONTHS, such as
# 2 or -1. "tailscale" shows the panel with the Tailscale hosts, made-up ones too:
# also while Tailscale is off, or with an exit node.
#
#        preview.sh OUTPUT.png launcher [QUERY [KEYS]]
# Uses the configuration in this repository and a copy of your launch history.
# KEYS are pressed after typing QUERY, for example "F2,Down".
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

case "${1:-}" in
  -h | --help) show_help && exit ;;
  "" | -*) die "expected an output file (see --help)" ;;
esac

view="${2:-power-menu}"
[[ "$view" == power-menu || "$view" == capture || "$view" == mic || "$view" == services || "$view" == usage || "$view" == addresses || "$view" == controls || "$view" == cpu || "$view" == calendar || "$view" == tailscale || "$view" == launcher ]] || die "unknown view '$view' (see --help)"

output="$(realpath -- "$1")"
runtime="$(mktemp -d)"
trap 'rm -rf -- "$runtime"' EXIT
rm -f -- "$output"

if [[ "$view" == launcher ]]; then
  launcher="$(nix build --no-link --print-out-paths "$repo#hyprlauncher-preview")"
  files="$(nix build --no-link --print-out-paths \
    "$repo#nixosConfigurations.nixos.config.home-manager.users.$USER.home-files")"
  data="${XDG_DATA_HOME:-$HOME/.local/share}"
  mkdir -p "$runtime/data/hyprlauncher"
  for name in applications icons; do
    [[ ! -e "$data/$name" ]] || ln -s "$data/$name" "$runtime/data/$name"
  done
  [[ ! -e "$data/hyprlauncher/desktop.cache" ]] ||
    cp -- "$data/hyprlauncher/desktop.cache" "$runtime/data/hyprlauncher/"

  # Draws with the CPU
  env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS \
    XDG_RUNTIME_DIR="$runtime" XDG_CONFIG_HOME="$files/.config" XDG_DATA_HOME="$runtime/data" \
    LIBGL_ALWAYS_SOFTWARE=1 __EGL_VENDOR_LIBRARY_FILENAMES=/run/opengl-driver/share/glvnd/egl_vendor.d/50_mesa.json \
    timeout 30 "$launcher/bin/hyprlauncher" --render "$output" --query "${3:-}" --keys "${4:-}" \
    > "$runtime/log" 2>&1 || true

  [[ -s "$output" ]] || { cat "$runtime/log" >&2; die "nothing was rendered"; }
  echo "Saved $output"
  exit
fi

# Without the display and session variables it can't reach the desktop
env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS \
  XDG_RUNTIME_DIR="$runtime" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  PREVIEW_OUTPUT="$output" PREVIEW_VIEW="$view" PREVIEW_SELECTED="${3:-}" \
  timeout 15 qs -p "$repo/quickshell/preview.qml" > "$runtime/log" 2>&1 || true

[[ -s "$output" ]] || { cat "$runtime/log" >&2; die "nothing was rendered"; }
echo "Saved $output"

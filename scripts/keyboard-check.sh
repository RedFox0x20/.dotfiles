#!/usr/bin/env bash
# Find out why a Keychron keyboard doesn't work over its USB cable. Changes no
# settings. Saves a report to ~/keyboard-report.txt, without what you type.
#
# Usage: keyboard-check.sh
# Start it with the keyboard on 2.4G; it tells you when to switch to Cable.
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

case "${1:-}" in
  "") ;;
  -h | --help) show_help && exit ;;
  *) die "unknown argument '$1' (see --help)" ;;
esac

# Only changed by tests
sys="${KEYBOARD_CHECK_ROOT:-}/sys/bus/usb/devices"
inputs="${KEYBOARD_CHECK_ROOT:-}/proc/bus/input/devices"
devices="${KEYBOARD_CHECK_ROOT:-}/dev/input"
report="${KEYBOARD_CHECK_REPORT:-$HOME/keyboard-report.txt}"
wait_seconds="${KEYBOARD_CHECK_WAIT:-60}"
type_seconds="${KEYBOARD_CHECK_TYPE:-15}"

# Prints "path product-id name" for Keychron USB devices, leaving out the
# wireless receivers (product IDs d0xx)
find_keyboard() {
  local dir product
  for dir in "$sys"/*/; do
    [[ "$(cat "$dir/idVendor" 2> /dev/null)" == 3434 ]] || continue
    product="$(cat "$dir/idProduct")"
    [[ "$product" == d0* ]] && continue
    echo "${dir%/} $product $(cat "$dir/product" 2> /dev/null)"
    return
  done
}

# Prints the event devices that Linux treats as a keyboard for a product ID
find_events() {
  awk -v product="$1" '
    /^I:/ { match_id = tolower($0) ~ "vendor=3434 product=" product }
    /^H:/ && match_id && / kbd/ {
      for (i = 1; i <= NF; i++) { sub(/^Handlers=/, "", $i); if ($i ~ /^event/) print $i }
    }' "$inputs"
}

kernel_log() {
  journalctl --dmesg --boot --no-pager --output short-iso --since "$started" 2> /dev/null || true
}

finish() {
  echo
  echo "RESULT: $1"
  echo "NEXT: $2"
  echo
  echo "Kernel messages about USB and input since the check started:"
  kernel_log | grep -iE 'usb|hid|input|keychron' | tail -n 60 || true
  exit 0
}

# Ask for the password now, while the keyboard still works
echo "Reading key events needs administrator rights."
sudo -v

started="$(date '+%Y-%m-%d %H:%M:%S')"
exec > >(tee "$report") 2>&1
echo "Keyboard check, $started, kernel $(uname -r)"
echo
echo "Now set the switch on the keyboard to Cable and plug in the USB cable."
echo "Waiting up to $wait_seconds seconds..."

keyboard=""
for ((i = 0; i <= wait_seconds; i++)); do
  keyboard="$(find_keyboard)"
  [[ -n "$keyboard" ]] && break
  sleep 1
done

if [[ -z "$keyboard" ]]; then
  if kernel_log | grep -qiE 'usb.*(descriptor read|not accepting address|unable to enumerate|not responding|over-current)'; then
    finish "USB errors: the computer notices the keyboard but can't set it up." \
      "Try another port and cable, then update the keyboard's firmware. If it still fails, send this report."
  fi
  finish "Not on the USB bus: the computer doesn't see the keyboard at all." \
    "Try a cable that you know carries data (many only charge), in a USB port on the back of the computer, without a hub."
fi

read -r path product name <<< "$keyboard"
echo "Found: $name (3434:$product)"
sleep "${KEYBOARD_CHECK_SETTLE:-3}"
for interface in "$path":*/ "$path"/*:*/; do
  [[ -e "$interface/bInterfaceNumber" ]] || continue
  driver="none"
  [[ -e "$interface/driver" ]] && driver="$(basename "$(readlink -f "$interface/driver")")"
  echo "  interface $(cat "$interface/bInterfaceNumber"): driver $driver"
done

mapfile -t events < <(find_events "$product")
if ((${#events[@]} == 0)); then
  finish "No keyboard driver: Linux sees the device but doesn't use it as a keyboard." \
    "Send this report; it probably needs a setting for this exact device (usbhid.quirks)."
fi
echo "Keyboard devices: ${events[*]}"
echo
echo "Press some keys on the keyboard for $type_seconds seconds..."

# One input event is 24 bytes. The contents are thrown away.
seen="$(
  for event in "${events[@]}"; do
    {
      bytes="$(sudo -n timeout "$type_seconds" head -c 24 "$devices/$event" 2> /dev/null | wc -c)"
      ((bytes == 0)) || echo "$event"
    } &
  done
  wait
)"

if [[ -z "$seen" ]]; then
  finish "No key presses: the driver is ready but the keyboard sends nothing." \
    "Open Keychron Launcher in Brave with the cable connected, and update or reset the firmware."
fi
finish "USB works: key presses arrive from the keyboard." \
  "If typing still fails in Hyprland, run 'hyprctl devices' and send the output with this report."

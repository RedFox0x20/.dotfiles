"""Read or set the brightness of the monitors over DDC/CI, with ddcutil.

  brightness.py list            prints one line of JSON:
      {"monitors": [{"bus": 4, "name": "DP-1", "brightness": 70}], "error": ""}
  brightness.py set BUS VALUE   VALUE is in percent

Needs access to /dev/i2c-* (modules/nixos/monitor-brightness.nix). Used by Brightness.qml.
"""

import glob
import json
import re
import subprocess
import sys

BRIGHTNESS = "10"  # the number of the setting in the MCCS standard


def ddcutil(*arguments):
    try:
        return subprocess.run(["ddcutil", *arguments], capture_output=True, text=True, timeout=20).stdout
    except subprocess.TimeoutExpired:
        return ""


def parse_monitors(text):
    """The bus and name of each monitor in the output of `ddcutil detect --terse`"""
    found = []
    for block in re.split(r"\n\s*\n", text):
        bus = re.search(r"I2C bus:\s*/dev/i2c-(\d+)", block)
        if not re.match(r"\s*Display \d+", block) or not bus:
            continue  # "Invalid display": can't be controlled
        connector = re.search(r"DRM[ _]connector:\s*card\d+-(\S+)", block)
        model = re.search(r"Monitor:\s*[^:\n]*:([^:\n]*)", block)
        name = connector[1] if connector else model[1].strip() if model else ""
        found.append((int(bus[1]), name or f"Monitor {bus[1]}"))
    return found


def parse_brightness(text):
    """The current and highest value in the output of `ddcutil getvcp 10 --terse`"""
    values = re.search(r"^VCP 10 C (\d+) (\d+)", text, re.MULTILINE)
    return (int(values[1]), int(values[2])) if values and int(values[2]) > 0 else None


def read(bus):
    return parse_brightness(ddcutil("--bus", str(bus), "getvcp", BRIGHTNESS, "--terse"))


def list_monitors():
    if not glob.glob("/dev/i2c-*"):
        return {"monitors": [], "error": "Available after a rebuild"}
    monitors = []
    for bus, name in parse_monitors(ddcutil("detect", "--terse")):
        values = read(bus)
        if values:
            monitors.append({"bus": bus, "name": name, "brightness": round(100 * values[0] / values[1])})
    return {
        "monitors": sorted(monitors, key=lambda monitor: monitor["name"]),
        "error": "" if monitors else "No monitor allows it",
    }


def set_brightness(bus, percent):
    values = read(bus)
    if values:
        value = round(values[1] * max(0, min(100, percent)) / 100)
        ddcutil("--bus", str(bus), "setvcp", BRIGHTNESS, str(value))


def main():
    try:
        if sys.argv[1:] == ["list"]:
            print(json.dumps(list_monitors()))
        elif len(sys.argv) == 4 and sys.argv[1] == "set":
            set_brightness(int(sys.argv[2]), int(sys.argv[3]))
        else:
            sys.exit(__doc__)
    except FileNotFoundError:
        print(json.dumps({"monitors": [], "error": "ddcutil is not installed"}))


if __name__ == "__main__":
    main()

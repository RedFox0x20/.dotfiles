"""Print how busy this computer is every few seconds, as one line of JSON:

  {"cpu": {"usage": 12, "temperature": 60}, "gpu": {"usage": 5, "temperature": 50},
   "memory": {"usage": 48}, "drives": [{"name": "/", "usage": 70, "temperature": 40}]}

Usage is in percent, temperatures in degrees Celsius. Values that can't be read are
null. Only NVIDIA graphics cards are supported. Used by SystemUsage.qml.
"""

import glob
import json
import os
import re
import subprocess
import time

INTERVAL = 2  # seconds

CPU_SENSORS = ("k10temp", "coretemp")
DRIVE_SENSORS = ("nvme", "drivetemp")
BOOT_PARTITIONS = ("/boot", "/boot/efi", "/efi")


def read(path):
    try:
        with open(path) as file:
            return file.read().strip()
    except (OSError, UnicodeDecodeError):
        return ""


def sensors(names):
    """The directory and device of each sensor chip with one of these names"""
    for directory in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
        if read(f"{directory}/name") in names:
            yield directory, os.path.realpath(f"{directory}/device")


def temperature(directory):
    # The first sensor is the main one: Tctl, Package or Composite
    value = read(f"{directory}/temp1_input")
    return round(int(value) / 1000) if value else None


def cpu_times():
    """The idle and total time since startup"""
    times = [int(value) for value in read("/proc/stat").split("\n")[0].split()[1:9]]
    return times[3] + times[4], sum(times)


def cpu(before, after):
    idle, total = after[0] - before[0], after[1] - before[1]
    return {
        "usage": max(0, min(100, round(100 * (1 - idle / total)))) if total > 0 else None,
        "temperature": next((temperature(path) for path, _ in sensors(CPU_SENSORS)), None),
    }


def gpu():
    query = ["nvidia-smi", "--query-gpu=utilization.gpu,temperature.gpu", "--format=csv,noheader,nounits"]
    try:
        text = subprocess.run(query, capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.TimeoutExpired):
        text = ""
    values = re.match(r"(\d+), (\d+)", text)
    return {
        "usage": int(values[1]) if values else None,
        "temperature": int(values[2]) if values else None,
    }


def memory():
    sizes = dict(re.findall(r"^(\w+):\s+(\d+)", read("/proc/meminfo"), re.MULTILINE))
    return {"usage": round(100 * (1 - int(sizes["MemAvailable"]) / int(sizes["MemTotal"])))}


def mounts():
    """The shortest mount point of each mounted partition, by device number"""
    found = {}
    for line in read("/proc/self/mountinfo").split("\n"):
        fields, _, source = line.partition(" - ")
        device, _, path = fields.split()[2:5]
        # Spaces and such are written as octal numbers
        path = re.sub(r"\\(\d{3})", lambda match: chr(int(match[1], 8)), path)
        if not source.split()[1].startswith("/dev/") or source.startswith("squashfs"):
            continue
        if path not in BOOT_PARTITIONS and (device not in found or len(path) < len(found[device])):
            found[device] = path
    return found


def drives():
    chips = list(sensors(DRIVE_SENSORS))
    result = []
    for device, path in sorted(mounts().items(), key=lambda mount: mount[1]):
        try:
            space = os.statvfs(path)
        except OSError:
            continue  # just unmounted
        used = space.f_blocks - space.f_bfree
        if used + space.f_bavail == 0:
            continue
        block = os.path.realpath(f"/sys/dev/block/{device}")
        result.append({
            # Removable drives are in /run/media/<user>
            "name": os.path.basename(path) if path.startswith("/run/media/") else path,
            "usage": round(100 * used / (used + space.f_bavail)),
            "temperature": next((temperature(chip) for chip, drive in chips if block.startswith(f"{drive}/")), None),
        })
    return result


def main():
    before = cpu_times()
    time.sleep(0.2)  # for a first measurement right away
    while True:
        after = cpu_times()
        print(json.dumps({"cpu": cpu(before, after), "gpu": gpu(), "memory": memory(), "drives": drives()}), flush=True)
        before = after
        time.sleep(INTERVAL)


if __name__ == "__main__":
    try:
        main()
    except (BrokenPipeError, KeyboardInterrupt):
        pass  # the bar has stopped

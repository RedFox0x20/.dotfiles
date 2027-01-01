"""Print how busy this computer is every few seconds, as one line of JSON:

  {"cpu": {"usage": 12, "temperature": 60, "cores": [{"usage": 15, "threads": [30, 0]}]},
   "gpu": {"usage": 5, "temperature": 50, "memory": {"usage": 25, "used": 3221225472, "total": 12884901888}},
   "memory": {"usage": 50, "used": 17179869184, "total": 34359738368},
   "drives": [{"name": "/", "path": "/", "usage": 70, "size": 2000000000, "free": 600000000}]}

Usage is in percent, temperatures in degrees Celsius, sizes in bytes. Values that can't be read are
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
BOOT_PARTITIONS = ("/boot", "/boot/efi", "/efi")


def read(path):
    try:
        with open(path) as file:
            return file.read().strip()
    except (OSError, UnicodeDecodeError):
        return ""


def cpu_temperature():
    for directory in glob.glob("/sys/class/hwmon/hwmon*"):
        if read(f"{directory}/name") in CPU_SENSORS:
            # The first sensor is the main one: Tctl or Package
            value = read(f"{directory}/temp1_input")
            return round(int(value) / 1000) if value else None
    return None


def cpu_times():
    """The idle and total time since startup, of all threads ("cpu") and each ("cpu0")"""
    result = {}
    for line in read("/proc/stat").split("\n"):
        name, *values = line.split()
        if name.startswith("cpu"):
            times = [int(value) for value in values[:8]]
            result[name] = times[3] + times[4], sum(times)
    return result


def cpu_cores():
    """The threads of each core, such as [["cpu0", "cpu6"], ["cpu1", "cpu7"]]"""
    cores = {}
    for directory in glob.glob("/sys/devices/system/cpu/cpu[0-9]*"):
        package = read(f"{directory}/topology/physical_package_id")
        core = read(f"{directory}/topology/core_id")
        if package and core:  # missing when turned off
            cores.setdefault((int(package), int(core)), []).append(os.path.basename(directory))
    return [sorted(cores[key], key=lambda name: int(name[3:])) for key in sorted(cores)]


def cpu_usage(before, after, names):
    """The average usage of these threads"""
    names = [name for name in names if name in before and name in after]
    idle = sum(after[name][0] - before[name][0] for name in names)
    total = sum(after[name][1] - before[name][1] for name in names)
    return max(0, min(100, round(100 * (1 - idle / total)))) if total > 0 else None


def cpu(before, after, cores):
    return {
        "usage": cpu_usage(before, after, ["cpu"]),
        "temperature": cpu_temperature(),
        "cores": [{
            "usage": cpu_usage(before, after, threads),
            "threads": [cpu_usage(before, after, [thread]) for thread in threads],
        } for threads in cores],
    }


def amount(used, total):
    return {"usage": round(100 * used / total), "used": used, "total": total}


def gpu():
    fields = "utilization.gpu,temperature.gpu,memory.used,memory.total"
    query = ["nvidia-smi", f"--query-gpu={fields}", "--format=csv,noheader,nounits"]
    try:
        text = subprocess.run(query, capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.TimeoutExpired):
        text = ""
    values = re.match(r"(\d+), (\d+)(?:\.\d+)?, (\d+), (\d+)", text)  # the temperature can have decimals
    return {
        "usage": int(values[1]) if values else None,
        "temperature": int(values[2]) if values else None,
        "memory": amount(int(values[3]) * 1024**2, int(values[4]) * 1024**2) if values else None,
    }


def memory():
    sizes = dict(re.findall(r"^(\w+):\s+(\d+)", read("/proc/meminfo"), re.MULTILINE))
    total = int(sizes["MemTotal"])
    return amount((total - int(sizes["MemAvailable"])) * 1024, total * 1024)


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
    result = []
    for path in sorted(mounts().values()):
        try:
            space = os.statvfs(path)
        except OSError:
            continue  # just unmounted
        used = space.f_blocks - space.f_bfree
        if used + space.f_bavail == 0:
            continue
        result.append({
            # Removable drives are in /run/media/<user>
            "name": os.path.basename(path) if path.startswith("/run/media/") else path,
            "path": path,
            "usage": round(100 * used / (used + space.f_bavail)),
            "size": space.f_blocks * space.f_frsize,
            "free": space.f_bavail * space.f_frsize,
        })
    return result


def main():
    cores = cpu_cores()
    before = cpu_times()
    time.sleep(0.2)  # for a first measurement right away
    while True:
        after = cpu_times()
        print(json.dumps({
            "cpu": cpu(before, after, cores),
            "gpu": gpu(),
            "memory": memory(),
            "drives": drives(),
        }), flush=True)
        before = after
        time.sleep(INTERVAL)


if __name__ == "__main__":
    try:
        main()
    except (BrokenPipeError, KeyboardInterrupt):
        pass  # the bar has stopped

"""Keep the graphics card in the mode "Prefer Maximum Performance".

Usage: nvidia-performance.py /path/to/libnvidia-ml.so.1

The driver goes back to its default when the program that chose the mode exits, so this
keeps running. Doesn't need root. Used by nvidia.nix.
"""

import ctypes
import sys
import time

MAXIMUM_PERFORMANCE = 1  # NVML_POWER_MIZER_MODE_PREFER_MAXIMUM_PERFORMANCE


class Modes(ctypes.Structure):
    """nvmlDevicePowerMizerModes_v1_t in nvml.h"""

    _fields_ = [("current", ctypes.c_uint), ("mode", ctypes.c_uint), ("supported", ctypes.c_uint)]


def main():
    nvml = ctypes.CDLL(sys.argv[1])
    nvml.nvmlErrorString.restype = ctypes.c_char_p

    def check(result):
        if result != 0:
            raise RuntimeError(nvml.nvmlErrorString(result).decode())

    def apply():
        """Returns whether the mode had to be changed"""
        check(nvml.nvmlInit_v2())
        try:
            device = ctypes.c_void_p()
            check(nvml.nvmlDeviceGetHandleByIndex_v2(0, ctypes.byref(device)))
            modes = Modes()
            check(nvml.nvmlDeviceGetPowerMizerMode_v1(device, ctypes.byref(modes)))
            if modes.current == MAXIMUM_PERFORMANCE:
                return False
            modes.mode = MAXIMUM_PERFORMANCE
            check(nvml.nvmlDeviceSetPowerMizerMode_v1(device, ctypes.byref(modes)))
            return True
        except RuntimeError:
            nvml.nvmlShutdown()
            raise

    # Again every minute, in case the driver forgets it, for example after sleep. Fails
    # while the driver starts, and from a driver update until the next restart.
    last = ""
    while True:
        try:
            message = "Maximum performance is on" if apply() else last
        except RuntimeError as error:
            message = f"Could not set it, trying again every minute: {error}"
        if message != last:
            print(message, flush=True)
            last = message
        time.sleep(60)


if __name__ == "__main__":
    main()

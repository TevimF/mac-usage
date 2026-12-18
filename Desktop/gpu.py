"""Optional GPU counters. Never convert a missing provider to a zero reading."""

import ctypes as ct
import sys
from pathlib import Path


def busiest_engine(readings):
    totals = {}
    for name, percent in readings:
        _, separator, engine = name.partition("_luid_")
        if separator and percent >= 0:
            totals[engine] = totals.get(engine, 0) + percent
    return min(100, max(totals.values())) if totals else None


class CounterValue(ct.Structure):
    _fields_ = [("status", ct.c_uint32), ("value", ct.c_double)]


class CounterItem(ct.Structure):
    _fields_ = [("name", ct.c_wchar_p), ("reading", CounterValue)]


class WindowsGPU:
    def __init__(self):
        self.query = ct.c_void_p()
        self.counter = ct.c_void_p()
        self.pdh = ct.WinDLL("pdh.dll")
        if self.pdh.PdhOpenQueryW(None, 0, ct.byref(self.query)):
            return
        if self.pdh.PdhAddEnglishCounterW(
            self.query,
            r"\GPU Engine(*)\Utilization Percentage",
            0,
            ct.byref(self.counter),
        ):
            self.close()
            return
        self.pdh.PdhCollectQueryData(self.query)

    def close(self):
        if self.query:
            self.pdh.PdhCloseQuery(self.query)
            self.query = ct.c_void_p()

    def sample(self):
        if not self.query or self.pdh.PdhCollectQueryData(self.query):
            return None
        size, count = ct.c_uint32(), ct.c_uint32()
        # PDH_FMT_DOUBLE. A wildcard counter first reports the required bytes.
        args = self.counter, 0x200, ct.byref(size), ct.byref(count)
        read = self.pdh.PdhGetFormattedCounterArrayW
        read(*args, None)
        if not size.value:
            return None
        buffer = ct.create_string_buffer(size.value)
        if read(*args, buffer):
            return None
        items = ct.cast(buffer, ct.POINTER(CounterItem))
        return busiest_engine(
            (items[i].name, items[i].reading.value)
            for i in range(count.value)
            if items[i].reading.status in (0, 1) and items[i].name
        )


class LinuxGPU:
    def __init__(self):
        self.paths = list(
            Path("/sys/class/drm").glob("card[0-9]*/device/gpu_busy_percent")
        )
        self.nv = None
        if Path("/dev/nvidiactl").exists():
            try:
                import pynvml
            except ImportError:
                return
            try:
                pynvml.nvmlInit()
                self.nv = pynvml
            except pynvml.NVMLError:
                pass

    def close(self):
        if self.nv:
            self.nv.nvmlShutdown()
            self.nv = None

    def sample(self):
        values = []
        for path in self.paths:
            try:
                values.append(int(path.read_text()))
            except (ValueError, OSError):
                continue
        if self.nv:
            try:
                for i in range(self.nv.nvmlDeviceGetCount()):
                    device = self.nv.nvmlDeviceGetHandleByIndex(i)
                    values.append(self.nv.nvmlDeviceGetUtilizationRates(device).gpu)
            except self.nv.NVMLError:
                pass
        return max((v for v in values if 0 <= v <= 100), default=None)


def create_gpu():
    try:
        if sys.platform == "win32":
            return WindowsGPU()
        if sys.platform == "linux":
            return LinuxGPU()
    except (AttributeError, OSError):
        return None
    return None

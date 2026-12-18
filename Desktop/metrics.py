import time
from collections import deque
from dataclasses import dataclass
from pathlib import Path

import psutil as ps


def optional(reader):
    try:
        return reader()
    except (OSError, ps.Error, NotImplementedError):
        return None


def temperature():
    sensors = getattr(ps, "sensors_temperatures", dict)()
    values = [
        item.current
        for chip, items in sensors.items()
        if chip in ("coretemp", "k10temp", "zenpower", "cpu_thermal")
        for item in items
        if item.current is not None
    ]
    return max(values, default=None)


def rates(previous, current, seconds):
    if previous is None or current is None or seconds <= 0:
        return None
    return tuple(max(0, new - old) / seconds for old, new in zip(previous, current))


@dataclass
class Sample:
    cpu: float
    history: tuple
    critical: bool
    ram: object
    swap: object
    disk: object
    io: tuple | None
    network: tuple | None
    battery: object
    temperature: float | None
    processes: list


class Monitor:
    def __init__(self):
        self.history = deque(maxlen=60)
        self.hot_since = None
        self.previous = {}
        self.volume = Path.home().anchor
        ps.cpu_percent()

    def throughput(self, key, now, counters):
        then, old = self.previous.get(key, (now, None))
        self.previous[key] = now, counters
        return rates(old, counters, now - then)

    def processes(self):
        rows = []
        for proc in ps.process_iter():
            if not proc.pid:
                continue
            try:
                with proc.oneshot():
                    rows.append(
                        (proc.name(), proc.cpu_percent(), proc.memory_info().rss)
                    )
            except (ps.Error, OSError):
                continue
        return rows

    def read(self, visible):
        now = time.monotonic()
        cpu = ps.cpu_percent()
        self.history.append(cpu)
        if cpu <= 90:
            self.hot_since = None
        elif self.hot_since is None:
            self.hot_since = now
        disk = optional(ps.disk_io_counters)
        net = optional(ps.net_io_counters)
        return Sample(
            cpu,
            tuple(self.history),
            self.hot_since is not None and now - self.hot_since >= 10,
            ps.virtual_memory(),
            optional(ps.swap_memory),
            optional(lambda: ps.disk_usage(self.volume)),
            self.throughput(
                "io", now, (disk.read_bytes, disk.write_bytes) if disk else None
            ),
            self.throughput(
                "net", now, (net.bytes_recv, net.bytes_sent) if net else None
            ),
            optional(ps.sensors_battery),
            optional(temperature),
            self.processes() if visible else [],
        )

import sys
import time
from collections import deque
from dataclasses import dataclass
from pathlib import Path

import psutil as ps
from gpu import create_gpu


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


def physical(name):
    if sys.platform == "linux":
        return (Path("/sys/class/net") / name / "device").exists()
    return not name.lower().startswith(
        (
            "loopback",
            "utun",
            "tun",
            "tap",
            "wg",
            "vethernet",
            "vpn",
            "tailscale",
            "wireguard",
            "zerotier",
            "virtualbox",
            "vmware",
        )
    )


def network_delta(old, new, elapsed):
    pairs = [
        rates(old[key], value, elapsed) for key, value in new.items() if key in old
    ]
    return tuple(map(sum, zip(*pairs))) if pairs and elapsed > 0 else None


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
    gpu: float | None


class Monitor:
    def __init__(self):
        self.history = deque(maxlen=60)
        self.hot_since = None
        self.previous = {}
        self.volume = Path.home().anchor
        self.cores = ps.cpu_count() or 1
        self.gpu = None
        self.interfaces = {}
        self.last_net = None
        self.was_visible = False
        ps.cpu_percent()

    def throughput(self, key, now, counters):
        then, old = self.previous.get(key, (now, None))
        self.previous[key] = now, counters
        return rates(old, counters, now - then)

    def network(self, now):
        net = optional(lambda: ps.net_io_counters(pernic=True, nowrap=False))
        if net is None:
            return None
        if self.interfaces.keys() != net.keys():
            self.interfaces = {name: physical(name) for name in net}
        current = {
            k: (v.bytes_recv, v.bytes_sent)
            for k, v in net.items()
            if self.interfaces[k]
        }
        previous = self.last_net
        self.last_net = now, current
        return (
            network_delta(previous[1], current, now - previous[0]) if previous else None
        )

    def processes(self):
        groups = {}
        for proc in ps.process_iter():
            if not proc.pid:
                continue
            try:
                with proc.oneshot():
                    name = proc.name()
                    path = optional(proc.exe) or name
                    cpu = proc.cpu_percent() / self.cores
                    info = proc.memory_info()
                    memory = getattr(info, "private", info.rss)
            except (ps.Error, OSError):
                continue
            key = path.casefold() if sys.platform == "win32" else path
            _, used, size = groups.get(key, (name, 0, 0))
            groups[key] = name, min(100, used + cpu), size + memory
        return list(groups.values())

    def close(self):
        if self.gpu:
            self.gpu.close()
            self.gpu = None

    def read(self, visible):
        now = time.monotonic()
        cpu = ps.cpu_percent()
        self.history.append((now, cpu))
        if cpu < 90:
            self.hot_since = None
        elif self.hot_since is None:
            self.hot_since = now
        if visible and not self.was_visible:
            self.gpu = create_gpu()
        elif not visible and self.was_visible:
            self.close()
            self.last_net = None
        self.was_visible = visible
        disk = optional(ps.disk_io_counters) if visible else None
        return Sample(
            cpu,
            tuple(self.history),
            self.hot_since is not None and now - self.hot_since >= 10,
            ps.virtual_memory(),
            optional(ps.swap_memory) if visible else None,
            optional(lambda: ps.disk_usage(self.volume)) if visible else None,
            self.throughput(
                "io", now, (disk.read_bytes, disk.write_bytes) if disk else None
            ),
            self.network(now) if visible else None,
            optional(ps.sensors_battery),
            optional(temperature) if visible else None,
            self.processes() if visible else [],
            optional(self.gpu.sample) if self.gpu and visible else None,
        )

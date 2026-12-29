#!/usr/bin/env python3
"""Read-only telemetry stream. Runs only while the calendar is visible."""
import json
import math
from pathlib import Path
import shutil
import subprocess
import time


def cpu_counters(text):
    fields = text.splitlines()[0].split()
    if not fields or fields[0] != 'cpu' or len(fields) < 5:
        raise ValueError('No aggregate CPU counters')
    # Linux guest counters are already included in user/nice; do not add them twice.
    values = [int(v) for v in fields[1:9]]
    return sum(values), values[3] + (values[4] if len(values) > 4 else 0)


def cpu_percent(before, after):
    total, idle = after[0] - before[0], after[1] - before[1]
    if total <= 0 or idle < 0 or idle > total:
        return None
    return round(100 * (total - idle) / total, 1)


def frequency(text):
    values = [float(line.split(':', 1)[1]) for line in text.splitlines()
              if line.startswith('cpu MHz')]
    return round(sum(values) / len(values)) if values else None


def sysfs_frequency(paths):
    values = []
    for path in paths:
        try:
            values.append(int(path.read_text()) / 1000)
        except (OSError, ValueError):
            pass
    return round(sum(values) / len(values)) if values else None


def gpu_percent():
    # NVIDIA is queried only for the selected GPU view. A missing device is unknown, not 0%.
    try:
        result = subprocess.run(
            ['nvidia-smi', '--query-gpu=utilization.gpu', '--format=csv,noheader,nounits', '--id=0'],
            capture_output=True, text=True, timeout=0.7, check=True)
        value = float(result.stdout.strip())
        if math.isfinite(value) and 0 <= value <= 100:
            return value
    except (OSError, ValueError, subprocess.SubprocessError):
        pass
    for path in sorted(Path('/sys/class/drm').glob('card[0-9]*/device/gpu_busy_percent')):
        try:
            value = float(path.read_text())
            if math.isfinite(value) and 0 <= value <= 100:
                return value
        except (OSError, ValueError):
            pass
    return None


def maximum_frequency():
    values = []
    for path in Path('/sys/devices/system/cpu').glob('cpu[0-9]*/cpufreq/cpuinfo_max_freq'):
        try:
            values.append(int(path.read_text()) / 1000)
        except (OSError, ValueError):
            pass
    return max(values) if values else None


def memory_usage(text):
    values = {line.split(':')[0]: int(line.split()[1]) for line in text.splitlines() if ':' in line}
    total, available = values.get('MemTotal', 0), values.get('MemAvailable')
    if total <= 0 or available is None or not 0 <= available <= total:
        return None
    return {'used': (total - available) * 1024, 'total': total * 1024}


def memory_percent(text):
    usage = memory_usage(text)
    if usage is None:
        return None
    return round(100 * usage['used'] / usage['total'], 1)


def storage_usage(path=None):
    try:
        disk = shutil.disk_usage(Path.home() if path is None else path)
    except OSError:
        return None
    if disk.total <= 0 or not 0 <= disk.used <= disk.total:
        return None
    return {'used': disk.used, 'total': disk.total}


def stream_all():
    ceiling = maximum_frequency()
    # Reading the per-core cpufreq files avoids parsing all of /proc/cpuinfo
    # every second; the text parser remains the fallback for older kernels.
    frequency_paths = sorted(Path('/sys/devices/system/cpu').glob('cpu[0-9]*/cpufreq/scaling_cur_freq'))
    # A short first interval, so the first line already carries a CPU reading.
    try:
        previous = cpu_counters(Path('/proc/stat').read_text())
        time.sleep(.2)
    except (OSError, ValueError):
        previous = None
    while True:
        started = time.monotonic()
        data = {'cpu': None, 'gpu': None, 'memory': None, 'processor': None, 'maximum': ceiling,
                'memoryUsed': None, 'memoryTotal': None, 'storageUsed': None, 'storageTotal': None}
        try:
            current = cpu_counters(Path('/proc/stat').read_text())
            data['cpu'] = cpu_percent(previous, current) if previous else None
            previous = current
        except (OSError, ValueError):
            pass
        try:
            data['processor'] = sysfs_frequency(frequency_paths)
            if data['processor'] is None:
                data['processor'] = frequency(Path('/proc/cpuinfo').read_text())
        except (OSError, ValueError):
            pass
        try:
            usage = memory_usage(Path('/proc/meminfo').read_text())
            if usage:
                data['memory'] = round(100 * usage['used'] / usage['total'], 1)
                data['memoryUsed'], data['memoryTotal'] = usage['used'], usage['total']
        except (OSError, ValueError):
            pass
        data['gpu'] = gpu_percent()
        disk = storage_usage()
        if disk:
            data['storageUsed'], data['storageTotal'] = disk['used'], disk['total']
        print(json.dumps(data), flush=True)
        time.sleep(max(.05, 1 - (time.monotonic() - started)))


if __name__ == '__main__':
    try:
        stream_all()
    except BrokenPipeError:
        pass

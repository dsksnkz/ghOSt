import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch
import subprocess

spec = importlib.util.spec_from_file_location('metrics', Path(__file__).parents[1] / 'config/quickshell/ghost-bar/metrics.py')
metrics = importlib.util.module_from_spec(spec)
spec.loader.exec_module(metrics)


class Telemetry(unittest.TestCase):
    def test_memory_uses_available_not_free(self):
        self.assertEqual(metrics.memory_percent('MemTotal: 1000 kB\nMemAvailable: 750 kB\nMemFree: 100 kB'), 25)
        for sample in ['MemTotal: 0 kB', 'MemTotal: 100 kB', 'MemTotal: 100 kB\nMemAvailable: 101 kB']:
            self.assertIsNone(metrics.memory_percent(sample))

    def test_memory_usage_reports_used_and_total_bytes(self):
        self.assertEqual(metrics.memory_usage('MemTotal: 1000 kB\nMemAvailable: 750 kB\n'),
                         {'used': 250 * 1024, 'total': 1000 * 1024})
        self.assertIsNone(metrics.memory_usage('MemTotal: 100 kB\nMemAvailable: 101 kB'))

    def test_storage_usage_from_disk_usage(self):
        disk = subprocess.CompletedProcess([], 0)
        disk.used, disk.total = 500, 1000
        with patch.object(metrics.shutil, 'disk_usage', return_value=disk):
            self.assertEqual(metrics.storage_usage(), {'used': 500, 'total': 1000})
        with patch.object(metrics.shutil, 'disk_usage', side_effect=OSError):
            self.assertIsNone(metrics.storage_usage())
        empty = subprocess.CompletedProcess([], 0)
        empty.used, empty.total = 0, 0
        with patch.object(metrics.shutil, 'disk_usage', return_value=empty):
            self.assertIsNone(metrics.storage_usage())

    def test_guest_is_not_counted_twice(self):
        self.assertEqual(metrics.cpu_counters('cpu 10 2 3 80 5 0 0 0 7 1\ncpu0 0'), (100, 85))

    def test_utilization_uses_counter_delta(self):
        self.assertEqual(metrics.cpu_percent((100, 85), (200, 110)), 75)
        self.assertEqual(metrics.cpu_percent((100, 85), (200, 185)), 0)

    def test_reset_or_bad_counters_are_unknown(self):
        for after in [(100, 85), (99, 85), (200, 84), (200, 300)]:
            self.assertIsNone(metrics.cpu_percent((100, 85), after))

    def test_average_clock(self):
        self.assertEqual(metrics.frequency('cpu MHz : 1000\ncpu MHz : 3000\n'), 2000)
        self.assertIsNone(metrics.frequency('processor : 0'))

    def test_sysfs_clock_ignores_unreadable_cores(self):
        class File:
            def __init__(self, value):
                self.value = value
            def read_text(self):
                if self.value is None:
                    raise OSError('gone')
                return self.value
        self.assertEqual(metrics.sysfs_frequency([File('1000000\n'), File('3000000\n'), File(None), File('bad')]), 2000)
        self.assertIsNone(metrics.sysfs_frequency([File(None)]))

    def test_missing_gpu_is_unknown(self):
        with patch.object(metrics.subprocess, 'run', side_effect=FileNotFoundError), patch.object(metrics.Path, 'glob', return_value=[]):
            self.assertIsNone(metrics.gpu_percent())

    def test_gpu_timeout_and_real_zero(self):
        with patch.object(metrics.subprocess, 'run', side_effect=subprocess.TimeoutExpired('nvidia-smi', .7)), patch.object(metrics.Path, 'glob', return_value=[]):
            self.assertIsNone(metrics.gpu_percent())
        with patch.object(metrics.subprocess, 'run', return_value=subprocess.CompletedProcess([], 0, '0\n')):
            self.assertEqual(metrics.gpu_percent(), 0)


if __name__ == '__main__':
    unittest.main()

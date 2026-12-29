#!/usr/bin/env python3
"""Verify the rail's right tray offscreen; no dispatch, no panel surfaces."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

root = Path(__file__).resolve().parents[1]
environment = dict(os.environ, QT_QPA_PLATFORM="offscreen",
                   GHOST_CALENDAR_FIXTURE="1", GHOST_SETTINGS_FIXTURE="1",
                   DBUS_SESSION_BUS_ADDRESS="unix:path=/nonexistent-ghost-test-bus")
environment.pop("WAYLAND_DISPLAY", None)
environment.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
captures = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else None
if captures:
    captures.mkdir(parents=True, exist_ok=True)
    environment["GHOST_RAIL_HOVER_DIR"] = str(captures)

with tempfile.TemporaryDirectory(prefix="ghost-rail-hover-") as directory:
    runtime = Path(directory) / "runtime"
    shutil.copytree(root / "config/quickshell/ghost-bar", runtime)
    entry = runtime / "rail-hover-test.qml"
    shutil.copyfile(root / "tests/rail-hover.qml", entry)
    result = subprocess.run(["quickshell", "-p", str(entry)], env=environment,
                            capture_output=True, text=True, timeout=25)
output = result.stdout + result.stderr
assert result.returncode == 0, output
assert "PASS: right tray plates, pill and hover states paint and settle" in output, output
assert not any(error in output for error in ("FAIL!", "ReferenceError", "TypeError", "Binding loop")), output

if captures:
    def image(name):
        with Image.open(captures / (name + ".png")) as shot:
            return shot.convert("RGB")

    def near(actual, expected, tolerance=6):
        return all(abs(a - e) <= tolerance for a, e in zip(actual, expected))

    def has_color(shot, box, expected, tolerance=6):
        return any(near(pixel, expected, tolerance)
                   for pixel in shot.crop(box).get_flattened_data())

    # The design plane is 1920 wide: the tray spans x 1740-1908, with Wi-Fi's
    # 22px plate at 1747-1769 and the volume key at 1800-1828.
    rest = image("rail-hover-rest")
    assert has_color(rest, (1747, 6, 1770, 29), (200, 200, 200), 8), "rest Wi-Fi plate"
    assert not has_color(rest, (1747, 6, 1770, 29), (255, 255, 255), 4), "rest plate should not be white"
    assert near(rest.getpixel((1742, 17)), (38, 38, 38), 4), "tray background"
    assert near(rest.getpixel((1720, 17)), (25, 25, 25), 4), "bar outside tray"

    hovered = image("rail-hover-network")
    assert has_color(hovered, (1745, 4, 1773, 32), (255, 255, 255), 6), "hovered Wi-Fi plate is white"
    pressed = image("rail-hover-pressed")
    assert has_color(pressed, (1747, 6, 1770, 29), (255, 255, 255), 6), "pressed Wi-Fi plate"

    volume = image("rail-hover-volume")
    assert has_color(volume, (1802, 5, 1826, 29), (62, 62, 62), 4), "volume hover plate"

    battery = image("rail-hover-battery")
    assert has_color(battery, (1829, 6, 1876, 28), (61, 61, 61), 5), "battery pill hover"

print("PASS: rail right tray plates, pill and hover states paint")

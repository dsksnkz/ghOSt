#!/usr/bin/env python3
"""Verify the calendar system column offscreen, including its painted bars."""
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

with tempfile.TemporaryDirectory(prefix="ghost-calendar-system-") as directory:
    work = Path(directory)
    runtime = work / "runtime"
    captures = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else work / "captures"
    captures.mkdir(parents=True, exist_ok=True)
    shutil.copytree(root / "config/quickshell/ghost-bar", runtime)
    entry = runtime / "calendar-system-test.qml"
    shutil.copyfile(root / "tests/calendar-system.qml", entry)
    environment["GHOST_CALENDAR_SYSTEM_DIR"] = str(captures)
    result = subprocess.run(["quickshell", "-p", str(entry)], env=environment,
                            capture_output=True, text=True, timeout=25)
    output = result.stdout + result.stderr
    assert result.returncode == 0, output
    assert "PASS: calendar system rows show telemetry, bars and service labels" in output, output
    assert not any(error in output for error in ("FAIL!", "ReferenceError", "TypeError", "Binding loop")), output

    with Image.open(captures / "calendar-system.png") as shot:
        image = shot.convert("RGB")

        def near(x, y, expected, tolerance=8):
            actual = image.getpixel((x, y))
            return all(abs(a - e) <= tolerance for a, e in zip(actual, expected))
        # Plane is 820 × 380: middle column x 300–520 starts at y 112.
        # Service rows sit on top: Wi-Fi 112–142, Bluetooth 144–174, Battery 176–216.
        for box in ((300, 112, 520, 142), (300, 144, 520, 174), (300, 176, 520, 216)):
            brightest = max(channel[1] for channel in image.crop(box).getextrema())
            assert brightest > 180, brightest
        # Rule at y 226; meters below: Memory 238, Storage 282, CPU 326.
        # Memory 62%: white fill at x 350, grey track at x 500, y 257–259.
        assert near(350, 258, (244, 244, 244)), image.getpixel((350, 258))
        assert near(500, 258, (46, 46, 46)), image.getpixel((500, 258))
        # Storage 47%: fill at x 393, track at x 500, y 301–303.
        assert near(393, 302, (244, 244, 244)), image.getpixel((393, 302))
        assert near(500, 302, (46, 46, 46)), image.getpixel((500, 302))
        # CPU 23%: fill at x 350, track at x 420, y 345–347.
        assert near(350, 346, (244, 244, 244)), image.getpixel((350, 346))
        assert near(420, 346, (46, 46, 46)), image.getpixel((420, 346))
        # Meter icons and labels paint in the rows below the rule.
        for box in ((300, 238, 520, 262), (300, 282, 520, 306), (300, 326, 520, 350)):
            brightest = max(channel[1] for channel in image.crop(box).getextrema())
            assert brightest > 180, brightest
print("PASS: calendar system rows lay out, draw bars and read telemetry")

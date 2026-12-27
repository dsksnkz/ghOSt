#!/usr/bin/env python3
"""Verify the calendar right-column sound panel offscreen, including painted levels."""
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

with tempfile.TemporaryDirectory(prefix="ghost-calendar-sound-") as directory:
    work = Path(directory)
    runtime = work / "runtime"
    captures = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else work / "captures"
    captures.mkdir(parents=True, exist_ok=True)
    shutil.copytree(root / "config/quickshell/ghost-bar", runtime)
    entry = runtime / "calendar-sound-test.qml"
    shutil.copyfile(root / "tests/calendar-sound.qml", entry)
    environment["GHOST_CALENDAR_SOUND_DIR"] = str(captures)
    result = subprocess.run(["quickshell", "-p", str(entry)], env=environment,
                            capture_output=True, text=True, timeout=25)
    output = result.stdout + result.stderr
    assert result.returncode == 0, output
    assert "PASS: calendar sound panel controls output, microphone, devices and EasyEffects" in output, output
    assert not any(error in output for error in ("FAIL!", "ReferenceError", "TypeError", "Binding loop")), output

    with Image.open(captures / "calendar-sound.png") as shot:
        image = shot.convert("RGB")

        def near(x, y, expected, tolerance=8):
            actual = image.getpixel((x, y))
            return all(abs(a - e) <= tolerance for a, e in zip(actual, expected))
        # Plane 820 × 380; sound column x 552–788 starts at y 112.
        # Output level 62%: white fill at x 680, grey track at x 772, y 149.
        assert near(680, 149, (244, 244, 244)), image.getpixel((680, 149))
        assert near(772, 149, (46, 46, 46)), image.getpixel((772, 149))
        # Microphone level 80%: white fill at x 680, grey track at x 772, y 227.
        assert near(680, 227, (244, 244, 244)), image.getpixel((680, 227))
        assert near(772, 227, (46, 46, 46)), image.getpixel((772, 227))
        # EasyEffects switch on: the square rotates to a white diamond, global y 273–299.
        assert near(774, 286, (242, 242, 242)), image.getpixel((774, 286))
        assert near(755, 286, (15, 15, 15)), image.getpixel((755, 286))
        # Header, selectors and open button paint text in every block.
        for box in ((552, 112, 788, 136), (552, 140, 788, 162),
                    (552, 190, 788, 214), (552, 302, 788, 326),
                    (552, 328, 788, 352)):
            brightest = max(channel[1] for channel in image.crop(box).getextrema())
            assert brightest > 170, (box, brightest)
print("PASS: calendar sound panel lays out, paints levels and drives EasyEffects controls")

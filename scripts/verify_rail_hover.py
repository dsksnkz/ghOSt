#!/usr/bin/env python3
"""Verify the rail's hover plates offscreen; no dispatch, no panel surfaces."""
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
assert "PASS: hover plates fade, lift, press and hold open panels" in output, output
assert not any(error in output for error in ("FAIL!", "ReferenceError", "TypeError", "Binding loop")), output

if captures:
    def pixel(name, x, y):
        with Image.open(captures / (name + ".png")) as shot:
            return shot.convert("RGB").getpixel((x, y))

    def near(actual, expected, tolerance=6):
        return all(abs(a - e) <= tolerance for a, e in zip(actual, expected))

    # Design plane is 1920 wide: Wi-Fi's key spans x 1691-1719, volume's 1770-1798.
    # With only volume hovered the bar is untouched around Wi-Fi.
    assert near(pixel("rail-hover-volume", 1705, 2), (25, 25, 25), 2)
    # Hovering Wi-Fi swells its disc past y=2 and lifts it to pure white.
    assert near(pixel("rail-hover-network", 1705, 2), (255, 255, 255), 8)
    # Hovering swells the disc up to the bar's edge; holding it down pulls it back.
    assert pixel("rail-hover-network", 1705, 1)[0] > 200
    assert pixel("rail-hover-pressed", 1705, 1)[0] < 60
    # Volume has no disc, so the flat plate carries its hover: one grey step above
    # the bar, well below the disc, with no blur or gradient at its edge.
    assert near(pixel("rail-hover-volume", 1774, 16), (50, 50, 50), 4)
    assert near(pixel("rail-hover-volume", 1774, 4), (25, 25, 25), 4)
print("PASS: rail hover plates paint, lift and recede")

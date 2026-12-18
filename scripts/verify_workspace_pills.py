#!/usr/bin/env python3
"""Verify both rail desktop styles offscreen, including the painted drop; no dispatch."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

root = Path(__file__).resolve().parents[1]
environment = dict(os.environ, QT_QPA_PLATFORM="offscreen", GHOST_SETTINGS_FIXTURE="1",
                   DBUS_SESSION_BUS_ADDRESS="unix:path=/nonexistent-ghost-test-bus")
environment.pop("WAYLAND_DISPLAY", None)
environment.pop("HYPRLAND_INSTANCE_SIGNATURE", None)

with tempfile.TemporaryDirectory(prefix="ghost-pills-") as directory:
    work = Path(directory)
    runtime = work / "runtime"
    captures = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else work / "captures"
    captures.mkdir(parents=True, exist_ok=True)
    shutil.copytree(root / "config/quickshell/ghost-bar", runtime)
    entry = runtime / "pills-test.qml"
    shutil.copyfile(root / "tests/workspace-pills.qml", entry)
    environment["GHOST_PILLS_CAPTURE_DIR"] = str(captures)
    result = subprocess.run(["quickshell", "-p", str(entry)], env=environment,
                            capture_output=True, text=True, timeout=25)
    output = result.stdout + result.stderr
    assert result.returncode == 0, output
    assert "PASS: pills style" in output, output
    assert not any(error in output for error in ("FAIL!", "ReferenceError", "TypeError", "Binding loop")), output

    def pixel(name, x, y):
        with Image.open(captures / (name + ".png")) as shot:
            return shot.convert("RGBA").getpixel((x, y))

    def near(actual, expected, tolerance=16):
        return all(abs(a - e) <= tolerance for a, e in zip(actual, expected))

    # Five dots at 9.5 + 20n on the rail's centre line; desktop 3 is the white one.
    assert near(pixel("pills-rest", 49, 14), (255, 255, 255, 255)), pixel("pills-rest", 49, 14)
    assert near(pixel("pills-rest", 10, 14), (93, 93, 93, 255)), pixel("pills-rest", 17, 14)
    assert pixel("pills-rest", 59, 14)[3] == 0, pixel("pills-rest", 59, 14)
    # Halfway through a step the drop spans the gap: head on 59 and neck back to 49.
    assert near(pixel("pills-mid", 59, 14), (255, 255, 255, 255)), pixel("pills-mid", 59, 14)
    assert near(pixel("pills-mid", 54, 14), (255, 255, 255, 255)), pixel("pills-mid", 54, 14)
    # The number drum still paints its own white digit in the same slot.
    with Image.open(captures / "numbers-rest.png") as shot:
        extrema = shot.convert("RGBA").crop((38, 14, 62, 33)).getextrema()
        assert extrema[3][1] == 255, extrema
        assert extrema[0][1] > 200, extrema
print("PASS: rail desktop styles switch, paint dots and stretch one drop between them")

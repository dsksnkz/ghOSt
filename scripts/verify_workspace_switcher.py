#!/usr/bin/env python3
"""Verify the workspace switcher offscreen with fixture workspaces; no dispatch or capture."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
environment = dict(os.environ, QT_QPA_PLATFORM="offscreen", GHOST_SETTINGS_FIXTURE="1",
                   DBUS_SESSION_BUS_ADDRESS="unix:path=/nonexistent-ghost-test-bus")
environment.pop("WAYLAND_DISPLAY", None)
environment.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
if len(sys.argv) > 1:
    captures = Path(sys.argv[1]).resolve()
    captures.mkdir(parents=True, exist_ok=True)
    environment["GHOST_SWITCHER_CAPTURE_DIR"] = str(captures)
with tempfile.TemporaryDirectory(prefix="ghost-switcher-") as directory:
    work = Path(directory)
    # A bold synthetic desktop makes the animated blur visible in the capture.
    wallpaper = work / "wallpaper.png"
    from PIL import Image, ImageDraw
    art = Image.new("RGB", (1920, 1080), (28, 32, 38))
    draw = ImageDraw.Draw(art)
    draw.rectangle((120, 120, 760, 720), fill=(232, 232, 226))
    draw.ellipse((980, 160, 1710, 890), fill=(80, 86, 96))
    draw.polygon([(480, 1040), (920, 520), (1360, 1040)], fill=(190, 190, 184))
    art.save(wallpaper)
    environment["GHOST_SWITCHER_WALLPAPER"] = str(wallpaper)
    runtime = work / "runtime"
    shutil.copytree(root / "config/quickshell/ghost-bar", runtime)
    entry = runtime / "switcher-test.qml"
    shutil.copyfile(root / "tests/workspace-switcher.qml", entry)
    result = subprocess.run(["quickshell", "-p", str(entry)], env=environment,
                            capture_output=True, text=True, timeout=25)
output = result.stdout + result.stderr
assert result.returncode == 0, output
assert "PASS: blurred switcher, smaller side cards" in output, output
assert not any(error in output for error in ("FAIL!", "ReferenceError", "TypeError", "Binding loop")), output
print("PASS: workspace switcher geometry and input")

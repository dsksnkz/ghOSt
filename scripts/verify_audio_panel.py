#!/usr/bin/env python3
"""Offscreen standalone sound popup check with fixture controls only."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
environment = dict(os.environ, QT_QPA_PLATFORM="offscreen",
                   GHOST_SETTINGS_FIXTURE="1", GHOST_CALENDAR_FIXTURE="1",
                   DBUS_SESSION_BUS_ADDRESS="unix:path=/nonexistent-ghost-test-bus")
environment.pop("WAYLAND_DISPLAY", None)
environment.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
if len(sys.argv) > 1:
    captures = Path(sys.argv[1]).resolve()
    captures.mkdir(parents=True, exist_ok=True)
    environment["GHOST_AUDIO_PANEL_DIR"] = str(captures)
with tempfile.TemporaryDirectory(prefix="ghost-audio-panel-") as directory:
    runtime = Path(directory) / "runtime"
    shutil.copytree(root / "config/quickshell/ghost-bar", runtime)
    entry = runtime / "audio-panel-test.qml"
    shutil.copyfile(root / "tests/audio-panel.qml", entry)
    result = subprocess.run(["quickshell", "-p", str(entry)], env=environment,
                            capture_output=True, text=True, timeout=20)
output = result.stdout + result.stderr
assert result.returncode == 0, output
assert "PASS: standalone sound popup reuses calendar audio controls with mixer and settings actions" in output, output
assert not any(error in output for error in ("FAIL!", "ReferenceError", "TypeError", "Binding loop")), output
print("PASS: standalone sound popup reuses calendar audio controls with mixer and settings actions")

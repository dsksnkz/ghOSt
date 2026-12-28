#!/usr/bin/env python3
"""Offscreen Wi-Fi row and connecting animation check using preview data only."""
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
    environment["GHOST_NETWORK_CAPTURE_DIR"] = str(captures)
with tempfile.TemporaryDirectory(prefix="ghost-network-menu-") as directory:
    runtime = Path(directory) / "runtime"
    shutil.copytree(root / "config/quickshell/ghost-bar", runtime)
    entry = runtime / "network-menu-test.qml"
    shutil.copyfile(root / "tests/network-menu.qml", entry)
    result = subprocess.run(["quickshell", "-p", str(entry)], env=environment,
                            capture_output=True, text=True, timeout=20)
output = result.stdout + result.stderr
assert result.returncode == 0, output
assert "PASS: connected Wi-Fi row is black on a white disc and connecting animates" in output, output
assert not any(error in output for error in ("FAIL!", "ReferenceError", "TypeError", "Binding loop")), output
print("PASS: Wi-Fi connected ink/disc and connecting animation")

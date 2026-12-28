#!/usr/bin/env python3
"""Offscreen checks for the clockwise rotating SettingsToggle."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
environment = dict(os.environ, QT_QPA_PLATFORM="offscreen")
environment.pop("WAYLAND_DISPLAY", None)
environment.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
with tempfile.TemporaryDirectory(prefix="ghost-toggle-test-") as directory:
    runtime = Path(directory) / "runtime"
    shutil.copytree(root / "config/quickshell/ghost-bar", runtime)
    entry = runtime / "toggle-test.qml"
    shutil.copyfile(root / "tests/toggle-fixture.qml", entry)
    result = subprocess.run(["quickshell", "-p", str(entry)], env=environment,
                            capture_output=True, text=True, timeout=15)
output = result.stdout + result.stderr
assert result.returncode == 0, output
assert "PASS: toggle rotates clockwise with bezier curve, whitens and keeps its grey outline" in output, output
assert not any(error in output for error in ("FAIL!", "ReferenceError", "TypeError", "Binding loop")), output
print("PASS: toggle fixture rotation, color and click")
